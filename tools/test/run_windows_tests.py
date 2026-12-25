#!/usr/bin/env python3
"""Run Godot gates in a frozen copy with one isolated user directory per process.

Default: all recursively discovered suites, cold import, 120-frame game startup, separate
debug diagnostics, and relocation. --suite limits suites and is reported as a
partial run. Only the selected child's process tree is killed after a timeout.
"""
from __future__ import annotations

import argparse
import collections
import ctypes
from contextlib import ExitStack, contextmanager
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
import fnmatch
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import threading
import time
import uuid


# .claude 里是各会话的工作树（每个都是整份仓库）和本机设置，不是游戏源码。
EXCLUDED_DIRS = {".git", ".godot", ".test_runs", ".claude", "__pycache__", "user_data"}
# 独立美术实验工程只留磁盘、不入库，也不进入冻结副本。
EXCLUDED_TOP_PREFIXES = ("farm_natural_terrain_", "farm_tile_density_comparison_")
QA_OVERLAYS = {"override.cfg", "_qa_userdata_probe.gd"}
# 不进游戏的目录（美术草稿、验收证据、文档）：只有被游戏代码、配置、场景或测试按路径引用到的文件
# 才进冻结副本并参与源码比对；其余文件不复制、不比对，也不会被 Godot 冷导入。
# 这样后台往 art_work/ 存图、往 reports/ 写报告时完整回归照常跑完。
NON_GAME_ROOTS = ("art_work", "reports", "docs")
REFERENCE_SUFFIXES = {".gd", ".tscn", ".tres", ".json", ".cfg", ".godot", ".gdshader"}
RESOURCE_SUFFIXES = {".gd", ".tscn", ".tres", ".gdshader"}
# tools/ 里既有正式地图（游戏会载入），也有出图流水线脚本：照常全部复制，但只有被游戏按路径引用到的才继续追引用。
FOLLOW_WHEN_REFERENCED = ("tools",)
# 路径在占位符、拼接处和中英文标点处截断，截出的前缀按“以此开头”匹配。
# 代码里写成 "res://art_work/" + 变量 时整个根目录都算被引用（保守）；注释里随口提到的“art_work/ 里……”不算。
REFERENCE = re.compile(r"(res://|(?<![\w./\\-]))((?:art_work|reports|docs|tools)/[^\s\"'`<>|*?%{}$+\\(),;\[\]#:=（）：，。、；！？“”‘’「」【】《》…]*)")
# 冷导入坏图：Godot 会先打出图片解码器的报错，再报出具体文件。
IMPORT_FAILURE = re.compile(r"^ERROR: (?:Error importing|Error loading image:)\s*'(res://[^']+)'")
IMPORT_NOISE_LOCATION = re.compile(
    r"^\s+at: .*\((?:drivers/(?:png|jpeg|jpg|webp)|modules/(?:jpg|webp|svg|bmp|tga|hdr|tinyexr|ktx|dds)/|"
    r"core/io/image_loader\.cpp|core/io/image\.cpp|editor/import/)")
STATIC_LOCATION = re.compile(r"\s+at: GDScript::reload \(res://.+:\d+\)\s*$")
ERROR_LINE = re.compile(r"SCRIPT ERROR:|Parse Error:|^ERROR:|^Leaked instance:|\bFAIL:|\bFAILURE\b")
CHECK_COUNTS = [
    re.compile(r"\bchecks\s*[=:]\s*(\d+)", re.I),
    re.compile(r"\b(\d+)\s+checks\b", re.I),
    re.compile(r"\b(\d+)\s+passed,\s*(\d+)\s+failed\b", re.I),
]
FAILURE_COUNTS = re.compile(r"\bfailures\s*[=:]\s*(\d+)|\b(\d+)\s+(?:failures|failed)\b(?!\s*[=:])", re.I)


def source_files(root: Path):
    for directory, dirs, names in os.walk(root):
        relative = Path(directory).relative_to(root)
        dirs[:] = sorted(
            name for name in dirs
            # art_work/items_20261108/raw：2026-11-08 起后台一直往里存网页出的原图（clip_watch.ps1），不进冻结副本也不算源码变动
            if name not in EXCLUDED_DIRS and (relative / name).as_posix() not in ("tools/godot", "art_work/items_20261108/raw")
            and not (relative == Path(".") and (name == "build" or name.startswith(EXCLUDED_TOP_PREFIXES)))
        )
        for name in sorted(names):
            if Path(name).suffix not in {".pyc", ".tmp", ".bak"}:
                yield Path(directory) / name


def non_game(relative: str) -> bool:
    return relative.split("/", 1)[0] in NON_GAME_ROOTS


def strip_gd_comments(text: str) -> str:
    """去掉 GDScript 行内 # 注释（不在字符串里的部分）；注释里提到的路径不是真引用。"""
    kept = []
    for line in text.splitlines():
        quote, escaped = None, False
        for index, char in enumerate(line):
            if quote:
                if escaped:
                    escaped = False
                elif char == "\\":
                    escaped = True
                elif char == quote:
                    quote = None
            elif char in "\"'":
                quote = char
            elif char == "#":
                line = line[:index]
                break
        kept.append(line)
    return "\n".join(kept)


def references(data: bytes, gdscript: bool = False) -> set[str]:
    found = set()
    text = data.decode("utf-8", errors="ignore")
    for match in REFERENCE.finditer(strip_gd_comments(text) if gdscript else text):
        prefix = match.group(2).rstrip(".")
        root, _, rest = prefix.partition("/")
        if rest:
            found.add(prefix)
        elif match.group(1):
            found.add(root + "/")
    return found


class HashCache:
    """按相对路径记下 [大小, 修改时间(纳秒), 哈希, 引用]：大小和修改时间都没变的文件不再读、不再算哈希（2026-11-16）。

    以前每轮要把几万个文件读三遍算哈希（冻结前、复制后、源码复查），一轮光这一步就十几分钟。
    文件一改，修改时间必变，下一次就会重新读；中途被改也会因为修改时间对不上而重读，不会误判。
    """

    def __init__(self, path: Path | None = None):
        self.path, self.entries, self.lock = path, {}, threading.Lock()
        if path is not None and path.is_file():
            try:
                loaded = json.loads(path.read_text(encoding="utf-8"))
                self.entries = loaded if isinstance(loaded, dict) else {}
            except (OSError, ValueError):
                self.entries = {}

    def lookup(self, relative: str, info: os.stat_result):
        entry = self.entries.get(relative)
        if isinstance(entry, list) and len(entry) == 4 and entry[0] == info.st_size and entry[1] == info.st_mtime_ns:
            return entry[2], (set(entry[3]) if entry[3] is not None else None)
        return None

    def store(self, relative: str, info: os.stat_result, digest: str, refs) -> None:
        with self.lock:
            self.entries[relative] = [info.st_size, info.st_mtime_ns, digest, sorted(refs) if refs is not None else None]

    def save(self) -> None:
        if self.path is None:
            return
        self.path.parent.mkdir(parents=True, exist_ok=True)
        temporary = self.path.with_name(self.path.name + f".{os.getpid()}.tmp")
        temporary.write_text(json.dumps(self.entries, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        temporary.replace(self.path)


def freeze_selection(root: Path, cache: HashCache | None = None) -> tuple[dict[str, str], list[str], int]:
    """返回 (要冻结和比对的文件哈希, 被引用的路径前缀, 跳过的非游戏文件数)。

    游戏目录（含 tools/）的文件全部收录；非游戏目录的文件只在被引用时收录。追引用的范围：
    游戏代码、配置、测试一律追；tools/ 下的文件被游戏按路径引用到才追（地图场景、map_defs 追，
    出图流水线脚本里写的草稿目录不追）；非游戏目录里被收录的场景、资源、脚本追，JSON 只有被精确
    点名时才追，按目录前缀带进来的出图记录、任务单不追。没被引用的文件不读取，后台正在写的半张图不会被读到。
    """
    hashes, prefixes, pending, unfollowed = {}, set(), {}, {}

    def follow(relative: str, refs: set) -> None:
        prefixes.update(refs)

    def take(relative: str, path: Path) -> None:
        info = path.stat()
        hit = cache.lookup(relative, info) if cache is not None else None
        if hit is not None:
            digest, refs = hit
        else:
            data = path.read_bytes()
            digest = hashlib.sha256(data).hexdigest()
            refs = references(data, relative.endswith(".gd")) if path.suffix in REFERENCE_SUFFIXES else None
            if cache is not None:
                cache.store(relative, info, digest, refs)
        hashes[relative] = digest
        if path.suffix not in REFERENCE_SUFFIXES:
            return
        refs = refs or set()
        top = relative.split("/", 1)[0]
        if top in NON_GAME_ROOTS and path.suffix in RESOURCE_SUFFIXES or top not in NON_GAME_ROOTS + FOLLOW_WHEN_REFERENCED:
            follow(relative, refs)
        else:
            unfollowed[relative] = refs

    for path in source_files(root):
        relative = path.relative_to(root).as_posix()
        # 被点名的报告仍可由 FileAccess 读取；冻结副本保留忽略标记，冷导入同样跳过历史证据。
        if non_game(relative) and relative != "reports/.gdignore":
            pending[relative] = path
        else:
            take(relative, path)
    while True:
        wanted = tuple(prefixes)
        found = [relative for relative in pending if relative.startswith(wanted)] if wanted else []
        named = [relative for relative in unfollowed if relative in prefixes
                 or (not non_game(relative) and wanted and relative.startswith(wanted))]
        if not found and not named:
            break
        for relative in found:
            take(relative, pending.pop(relative))
        for relative in named:
            follow(relative, unfollowed.pop(relative))
    return dict(sorted(hashes.items())), sorted(prefixes), len(pending)


def fingerprint(root: Path, cache: HashCache | None = None) -> dict[str, str]:
    return freeze_selection(root, cache)[0]


def nested_projects(root: Path) -> list[str]:
    """仓库子目录里的 project.godot：Godot 冷导入会报“Detected another project.godot”，必须开跑前拦下。"""
    return sorted(relative for relative in (path.relative_to(root).as_posix() for path in source_files(root))
                  if relative.endswith("/project.godot"))


def write_json(path: Path, value) -> None:
    """先写同目录临时文件，避免中断留下半份 JSON。"""
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    temporary.replace(path)


@contextmanager
def runner_lock(source: Path):
    """同源互斥覆盖清理、冻结、执行和结果落盘。"""
    import msvcrt
    path = source / ".test_runs" / "runner.lock"
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a+b") as handle:
        if handle.seek(0, os.SEEK_END) == 0:
            handle.write(b"\0")
            handle.flush()
        handle.seek(0)
        try:
            msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError as error:
            raise RuntimeError("当前工程已有测试运行器，未启动新一轮。") from error
        try:
            yield
        finally:
            handle.seek(0)
            msvcrt.locking(handle.fileno(), msvcrt.LK_UNLCK, 1)



# 常驻测试副本和全机排队（2026-11-16，用户：测试太慢）：
# 以前每一轮都把整份源码复制进 .test_runs、从零冷导入上千张图、再给每个并行进程各复制一整份，
# 一轮 20～25 分钟，真正跑测试只占一两分钟；几个会话同时跑时互相抢磁盘和 CPU，更慢。
# 现在默认：全机共用一份常驻副本（主仓库旁边的 <仓库名>_test_cache），每轮只同步改动过的文件，
# 冷导入只重导改动过的素材，并行进程的副本也常驻、只镜像改动；全机同一时间只跑一轮，其余排队。
# --fresh 回到以前每轮从零复制、从零导入的做法（怀疑缓存坏了时用）。
def default_cache_dir(source: Path) -> Path:
    try:
        common = subprocess.run(["git", "-C", str(source), "rev-parse", "--path-format=absolute", "--git-common-dir"],
                                capture_output=True, text=True, check=True).stdout.strip()
        main_repo = Path(common).resolve().parent
    except (OSError, subprocess.CalledProcessError):
        main_repo = source
    return main_repo.parent / (main_repo.name + "_test_cache")


QUEUE_POLL_SECONDS = 5.0


CACHE_SLOTS = 2  # 2026-11-17 晚用户定：恢复两份常驻副本（每份约 110 GB），两轮测试可同时跑


def slot_dirs(base: Path, slots: int) -> list:
    """第 1 份就是原来的常驻副本目录，后面的在旁边加 _2、_3。"""
    return [base] + [base.parent / f"{base.name}_{i + 1}" for i in range(1, slots)]


def _try_lock(handle) -> bool:
    import msvcrt
    handle.seek(0)
    try:
        msvcrt.locking(handle.fileno(), msvcrt.LK_NBLCK, 1)
        return True
    except OSError:
        return False


@contextmanager
def claim_slot(base: Path, source: Path, slots: int = CACHE_SLOTS, poll: float = QUEUE_POLL_SECONDS):
    """全机排队：常驻副本有 slots 份，每份同一时间只给一轮测试用；都占着就等。
    优先用这个工作目录上次用的那份（要同步的改动最少）。yield (排队秒数, 用到的副本目录)。"""
    import msvcrt
    dirs = slot_dirs(base, max(1, slots))
    base.mkdir(parents=True, exist_ok=True)
    affinity_path = base / "slot_affinity.json"
    try:
        affinity = json.loads(affinity_path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        affinity = {}
    key = str(source).lower()
    preferred = int(affinity.get(key, 0))
    order = sorted(range(len(dirs)), key=lambda i: (i != preferred, i))
    handles = []
    for d in dirs:
        d.mkdir(parents=True, exist_ok=True)
        h = (d / "queue.lock").open("a+b")
        if h.seek(0, os.SEEK_END) == 0:
            h.write(b"\0")
            h.flush()
        handles.append(h)
    started = time.monotonic()
    chosen = None
    announced = False
    try:
        while chosen is None:
            for i in order:
                if _try_lock(handles[i]):
                    chosen = i
                    break
            if chosen is None:
                if not announced:
                    owners = []
                    for d in dirs:
                        try:
                            owners.append(json.loads((d / "queue_owner.json").read_text(encoding="utf-8")).get("source", "另一轮测试"))
                        except (OSError, ValueError):
                            owners.append("另一轮测试")
                    print(f"排队中：{len(dirs)} 份常驻副本都在用（{'、'.join(owners)}），空出来再跑。", flush=True)
                    announced = True
                time.sleep(poll)
        waited = round(time.monotonic() - started, 1)
        slot = dirs[chosen]
        owner = slot / "queue_owner.json"
        write_json(owner, {"source": str(source), "pid": os.getpid(), "started_utc": datetime.now(timezone.utc).isoformat()})
        affinity[key] = chosen
        try:
            write_json(affinity_path, affinity)
        except OSError:
            pass
        if chosen != 0 and not (slot / "project").exists():
            print(f"第 {chosen + 1} 份常驻副本第一次用，要整份复制并冷导入，这一轮会慢。", flush=True)
        try:
            yield waited, slot
        finally:
            try:
                owner.unlink()
            except OSError:
                pass
            handles[chosen].seek(0)
            msvcrt.locking(handles[chosen].fileno(), msvcrt.LK_UNLCK, 1)
    finally:
        for h in handles:
            h.close()


@contextmanager
def machine_queue(cache_dir: Path, source: Path, poll: float = QUEUE_POLL_SECONDS):
    """只有一份副本时的排队（旧接口，测试在用）。yield 排队等了多少秒。"""
    with claim_slot(cache_dir, source, 1, poll) as (waited, _slot):
        yield waited


def _replace_file(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    try:
        shutil.copy2(source, destination)
    except PermissionError:
        os.chmod(destination, stat.S_IWRITE)
        shutil.copy2(source, destination)


def sync_tree(source: Path, before: dict, target: Path, manifest_path: Path) -> dict:
    """把源码里要冻结的文件同步进常驻副本：只复制哈希变了的，删掉源码里已经没有的（连同它的 .import、.uid）。"""
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8")) if target.is_dir() else {}
    except (OSError, ValueError):
        manifest = {}
    target.mkdir(parents=True, exist_ok=True)
    removed = 0
    for relative in [name for name in manifest if name not in before]:
        for name in (relative, relative + ".import", relative + ".uid"):
            if name != relative and name in before:
                continue
            path = target / name
            try:
                path.unlink()
            except FileNotFoundError:
                continue
            except PermissionError:
                os.chmod(path, stat.S_IWRITE)
                path.unlink()
            removed += name == relative
    copied = 0
    for relative, digest in before.items():
        destination = target / relative
        if manifest.get(relative) == digest and destination.is_file():
            continue
        _replace_file(source / relative, destination)
        copied += 1
    write_json(manifest_path, before)
    return {"copied": copied, "removed": removed, "unchanged": len(before) - copied}


def repair_tree(origin: Path, target: Path, before: dict, cache: HashCache | None) -> tuple[dict, int]:
    """核对常驻副本里要冻结的文件；对不上的从 origin 重新复制一次再核对。返回 (只含要冻结文件的哈希, 修了几个)。"""
    seen = fingerprint(target, cache)
    bad = [relative for relative in before if seen.get(relative) != before[relative]]
    for relative in bad:
        _replace_file(origin / relative, target / relative)
    # 上一轮中途被打断、或别的分支留下的源码文件（不是导入生成的 .import、.uid，也不是测试覆盖文件）：删掉，免得混进本轮。
    extras = [relative for relative in seen if relative not in before and relative not in QA_OVERLAYS
              and not relative.endswith((".import", ".uid"))]
    for relative in extras:
        path = target / relative
        try:
            path.unlink()
        except PermissionError:
            os.chmod(path, stat.S_IWRITE)
            path.unlink()
        except FileNotFoundError:
            pass
    if bad or extras:
        seen = fingerprint(target, cache)
    return {relative: seen.get(relative) for relative in before}, len(bad)


def mirror_tree(origin: Path, target: Path) -> None:
    """常驻的并行进程副本：用 robocopy 镜像（含 .godot 导入缓存），只复制改动过的文件。"""
    target.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(["robocopy", str(origin), str(target), "/MIR", "/NFL", "/NDL", "/NJH", "/NJS", "/NP",
                             "/R:2", "/W:1", "/MT:8"], capture_output=True,
                            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    if result.returncode >= 8:
        raise RuntimeError(f"镜像并行副本失败（robocopy 返回 {result.returncode}）：{target}")


def differences(before: dict, after: dict) -> dict:
    return {
        "missing": sorted(before.keys() - after.keys()),
        "changed": sorted(name for name in before.keys() & after.keys() if before[name] != after[name]),
        "added": sorted(after.keys() - before.keys()),
    }


def inspect_output(text: str, stage: str, debug: bool = False) -> dict:
    lines = text.splitlines()
    errors, allowed_warnings, import_failures, import_noise = [], [], [], set()
    checks = None
    for index, line in enumerate(lines):
        if stage == "cold_import":
            failed = IMPORT_FAILURE.match(line)
            if failed:
                import_failures.append(failed.group(1))
                import_noise.add(line)
            elif line.startswith(("ERROR:", "WARNING:")) and index + 1 < len(lines) and IMPORT_NOISE_LOCATION.match(lines[index + 1]):
                import_noise.add(line)
        if ERROR_LINE.search(line): errors.append(line)
        if line.startswith("WARNING:"):
            static = debug and index + 1 < len(lines) and bool(STATIC_LOCATION.fullmatch(lines[index + 1]))
            if static:
                allowed_warnings.append({"kind": "static_compiler", "text": line})
            else:
                errors.append(line)
        for pattern in CHECK_COUNTS:
            match = pattern.search(line)
            if match:
                checks = sum(int(group) for group in match.groups())
                break
        for match in FAILURE_COUNTS.finditer(line):
            if any(int(group) > 0 for group in match.groups() if group): errors.append(line)
    diagnostics = list(dict.fromkeys(errors))
    result = {"diagnostics": diagnostics, "allowed_warnings": allowed_warnings, "checks": checks}
    if stage == "cold_import":
        failures = list(dict.fromkeys(import_failures))
        # 图片解码器的报错只在同一份日志里确有点名的坏文件时才归到“导入失败”，否则照常算阻断性错误。
        blocking = [line for line in diagnostics if not (failures and line in import_noise)]
        if failures:
            diagnostics.insert(0, f"冷导入有 {len(failures)} 个文件导入失败（坏图或格式不对）：" + "、".join(failures))
        result.update(import_failures=failures, blocking_diagnostics=blocking)
    return result


FUSION_REPLAYS = {"suite_insect_fusion_demo", "suite_insect_fusion_harmony"}


def prepare_replay_python(run_dir: Path) -> Path:
    """Prepare Pillow before HOME and the package caches are isolated per suite."""
    if subprocess.run([sys.executable, "-I", "-c", "from PIL import Image"],
                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
        return Path(sys.executable)
    uv = shutil.which("uv")
    if not uv:
        raise RuntimeError("融合回放需要 Pillow，请给测试 Python 安装 Pillow 或安装 uv。")
    venv = run_dir / "fusion_python"
    subprocess.run([uv, "venv", "--python", sys.executable, str(venv)], check=True)
    python = venv / "Scripts" / "python.exe"
    install = [uv, "pip", "install", "--python", str(python), "pillow"]
    if subprocess.run([*install, "--offline"]).returncode != 0:
        subprocess.run(install, check=True)
    return python


class Runner:
    def __init__(self, engine: Path, run_dir: Path, timeout: int, on_result=None):
        self.engine, self.run_dir, self.timeout = engine, run_dir, timeout
        self.on_result = on_result
        self.replay_python: Path | None = None
        self.active: dict[int, subprocess.Popen] = {}
        self.lock = threading.Lock()
        self.cancelled = threading.Event()
        (run_dir / "logs").mkdir(exist_ok=True)
        (run_dir / "results").mkdir(exist_ok=True)
        # Godot's Windows KnownFolder lookup ignores APPDATA overrides. Use an
        # explicit custom namespace, then prove the actual engine path per stage.
        buffer = ctypes.create_unicode_buffer(32768)
        if ctypes.windll.shell32.SHGetFolderPathW(None, 26, None, 0, buffer) != 0:
            raise RuntimeError("Cannot resolve the Windows roaming application-data folder.")
        self.qa_root = Path(buffer.value) / "CodexFarmQA" / run_dir.name

    def environment(self, stage: str) -> dict[str, str]:
        base = self.run_dir / "userdata" / stage
        env = os.environ.copy()
        locations = {
            "APPDATA": base / "roaming", "LOCALAPPDATA": base / "local",
            "HOME": base / "home", "USERPROFILE": base / "home",
            "TEMP": base / "tmp", "TMP": base / "tmp",
            "XDG_DATA_HOME": base / "xdg_data", "XDG_CONFIG_HOME": base / "xdg_config",
            "XDG_CACHE_HOME": base / "xdg_cache", "XDG_STATE_HOME": base / "xdg_state",
            "XDG_RUNTIME_DIR": base / "xdg_runtime",
        }
        for name, path in locations.items():
            path.mkdir(parents=True, exist_ok=True)
            env[name] = str(path)
        if stage in FUSION_REPLAYS and self.replay_python is not None:
            env["PATH"] = str(self.replay_python.parent) + os.pathsep + env.get("PATH", "")
        env["GG_TEST_USERDATA_ROOT"] = str(self.qa_root)
        env["GG_TEST_EXPECTED_USERDATA"] = str(self.qa_root / stage)
        env["GG_TEST_REDIRECTED_USERDATA"] = str(base / "roaming" / "CodexFarmQA" / self.run_dir.name / stage)
        return env

    def isolate_project(self, project: Path, stage: str) -> None:
        custom_name = "CodexFarmQA/" + self.run_dir.name + "/" + stage
        (project / "override.cfg").write_text(
            '[application]\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name='
            + json.dumps(custom_name) + "\n", encoding="utf-8")
        (project / "_qa_userdata_probe.gd").write_text(
            'extends SceneTree\nfunc _initialize():\n'
            ' var actual = OS.get_user_data_dir().replace("\\\\", "/").trim_suffix("/")\n'
            ' var expected = OS.get_environment("GG_TEST_EXPECTED_USERDATA").replace("\\\\", "/").trim_suffix("/")\n'
            ' var redirected = OS.get_environment("GG_TEST_REDIRECTED_USERDATA").replace("\\\\", "/").trim_suffix("/")\n'
            ' print("QA_USERDATA=", actual)\n'
            ' if actual.to_lower() != expected.to_lower() and actual.to_lower() != redirected.to_lower():\n'
            '  push_error("Actual Godot user directory is not isolated: " + actual)\n'
            '  quit(1)\n else:\n  quit(0)\n', encoding="utf-8")

    @staticmethod
    def kill_tree(process: subprocess.Popen) -> None:
        if process.poll() is not None: return
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/PID", str(process.pid), "/T", "/F"],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                creationflags=subprocess.CREATE_NO_WINDOW, check=False,
            )
        else:
            process.kill()
        try:
            process.wait(timeout=10)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=10)

    def cancel(self) -> None:
        with self.lock:
            self.cancelled.set()
            running = list(self.active.values())
        for process in running: self.kill_tree(process)

    def run_python(self, stage: str, args: list[str], cwd: Path, timeout: int = 600) -> dict:
        """不是 Godot 的阶段（2026-11-23：tests/tools 的 Python 自检）：在 cwd 里跑 python，退出码 0 算过，日志和结果同 Godot 阶段。"""
        log = self.run_dir / "logs" / f"{stage}.log"
        command = [sys.executable, "-X", "utf8", *args]
        start = time.monotonic()
        started = datetime.now(timezone.utc).isoformat()
        returncode, timed_out, launch_error = None, False, None
        try:
            with log.open("w", encoding="utf-8") as out:
                done = subprocess.run(command, cwd=str(cwd), stdout=out, stderr=subprocess.STDOUT, timeout=timeout,
                                      env={**os.environ, "PYTHONIOENCODING": "utf-8"})
            returncode = done.returncode
        except subprocess.TimeoutExpired:
            timed_out = True
        except OSError as error:
            launch_error = str(error)
        text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
        ran = re.search(r"^Ran (\d+) tests?", text, re.M)
        failed = [line for line in text.splitlines() if line.startswith(("FAIL:", "ERROR:"))]
        passed = returncode == 0 and not timed_out and launch_error is None
        result = {"stage": stage, "passed": passed, "exit_code": returncode, "timed_out": timed_out,
                  "launch_error": launch_error, "elapsed_seconds": round(time.monotonic() - start, 3),
                  "command": command, "log": str(log), "user_root": None, "isolation_probe": None,
                  "started_utc": started, "timeout_seconds": timeout,
                  "stop_reason": "launch_failed" if launch_error else "timeout" if timed_out else "completed",
                  "checks": int(ran.group(1)) if ran else None, "diagnostics": failed[:20], "allowed_warnings": []}
        print(f"{'PASS' if passed else 'FAIL'} {stage} ({result['elapsed_seconds']}s)", flush=True)
        return self.record(result)

    def cancelled_result(self, stage: str) -> dict:
        return {"stage": stage, "passed": False, "exit_code": None, "timed_out": False,
                "cancelled": True, "launch_error": None, "elapsed_seconds": 0,
                "command": [], "log": None, "user_root": None, "isolation_probe": None,
                "diagnostics": ["Run cancelled before launching another process."],
                "allowed_warnings": [], "checks": None}

    def record(self, result: dict) -> dict:
        result.setdefault("timeout_seconds", self.timeout)
        result.setdefault("finished_utc", datetime.now(timezone.utc).isoformat())
        write_json(self.run_dir / "results" / (result["stage"] + ".json"), result)
        if self.on_result is not None:
            self.on_result(result)
        return result

    def run(self, stage: str, args: list[str], project: Path, **kwargs) -> dict:
        started = datetime.now(timezone.utc).isoformat()
        try:
            result = self._run(stage, args, project, **kwargs)
        except KeyboardInterrupt:
            result = self.cancelled_result(stage)
            result.update(started_utc=started, stop_reason="interrupted")
            self.record(result)
            raise
        except Exception as error:
            result = self.cancelled_result(stage)
            result.update(cancelled=False, launch_error=str(error), stop_reason="stage_setup_error",
                          command=[str(self.engine), *args],
                          diagnostics=[f"{type(error).__name__}: {error}"])
        result.setdefault("started_utc", started)
        result.setdefault("stop_reason", "cancelled" if result.get("cancelled") else "isolation_failed")
        return self.record(result)

    def _run(self, stage: str, args: list[str], project: Path, *, debug: bool = False, suite: bool = False,
            isolate: bool = True, environment_stage: str | None = None, timeout: int | None = None) -> dict:
        # timeout：这一阶段单独的时限（冷导入用，素材多了以后比各测试组慢得多）；不给就用总时限。
        limit = self.timeout if timeout is None else timeout
        if self.cancelled.is_set(): return self.cancelled_result(stage)
        proof = None
        verified_user_root = None
        if isolate and stage != "engine_version":
            self.isolate_project(project, stage)
            proof = self.run("userdata_probe_" + stage,
                             ["--headless", "--path", str(project), "--script", "res://_qa_userdata_probe.gd"],
                             project, isolate=False, environment_stage=stage)
            if not proof["passed"]:
                return {**proof, "stage": stage, "passed": False, "isolation_probe": proof,
                        "stop_reason": "isolation_failed", "diagnostics": ["User-directory isolation probe failed; requested stage was not executed."]}
            probe_text = Path(proof["log"]).read_text(encoding="utf-8", errors="replace")
            paths = [line.removeprefix("QA_USERDATA=") for line in probe_text.splitlines() if line.startswith("QA_USERDATA=")]
            if len(paths) != 1:
                return {**proof, "stage": stage, "passed": False, "isolation_probe": proof,
                        "stop_reason": "isolation_failed", "diagnostics": ["User-directory probe did not emit one unambiguous path."]}
            verified_user_root = paths[0]
        log = self.run_dir / "logs" / (stage + ".log")
        command = [str(self.engine), *args]
        start = time.monotonic()
        timed_out, launch_error, returncode, hung_after_error = False, None, None, False
        flags = subprocess.CREATE_NO_WINDOW | subprocess.CREATE_NEW_PROCESS_GROUP if os.name == "nt" else 0
        try:
            with log.open("wb") as output:
                environment = self.environment(environment_stage or stage)
                if verified_user_root:
                    environment["GG_TEST_USERDATA_ROOT"] = str(Path(verified_user_root).parent)
                # Cancellation and process registration share this lock: once
                # cancelled is set, no worker can pass the final launch gate.
                with self.lock:
                    if self.cancelled.is_set(): return self.cancelled_result(stage)
                    process = subprocess.Popen(command, cwd=project, env=environment, stdout=output,
                                               stderr=subprocess.STDOUT, creationflags=flags)
                    self.active[process.pid] = process
                try:
                    deadline = time.monotonic() + limit
                    last_size, last_growth = -1, time.monotonic()
                    while True:
                        try:
                            returncode = process.wait(timeout=1)
                            break
                        except subprocess.TimeoutExpired:
                            pass
                        now = time.monotonic()
                        if now >= deadline: raise subprocess.TimeoutExpired(command, limit)
                        size = log.stat().st_size if log.exists() else 0
                        if size != last_size: last_size, last_growth = size, now
                        elif now - last_growth >= SCRIPT_ERROR_IDLE and b"SCRIPT ERROR" in log.read_bytes():
                            hung_after_error = True
                            self.kill_tree(process)
                            returncode = process.returncode
                            break
                except subprocess.TimeoutExpired:
                    timed_out = True
                    self.kill_tree(process)
                    returncode = process.returncode
                except KeyboardInterrupt:
                    self.kill_tree(process)
                    raise
                finally:
                    with self.lock: self.active.pop(process.pid, None)
        except OSError as error:
            launch_error = str(error)
        parsed = inspect_output(log.read_text(encoding="utf-8", errors="replace") if log.exists() else "", stage, debug)
        if suite and parsed["checks"] is None: parsed["diagnostics"].append("No test check-count summary was emitted.")
        if hung_after_error: parsed["diagnostics"].append(f"Script error left the process idle for {SCRIPT_ERROR_IDLE}s; stopped early.")
        passed = returncode == 0 and not timed_out and launch_error is None and not parsed["diagnostics"] and not self.cancelled.is_set()
        result = {"stage": stage, "passed": passed, "exit_code": returncode, "timed_out": timed_out,
                  "launch_error": launch_error, "elapsed_seconds": round(time.monotonic() - start, 3),
                  "command": command, "log": str(log), "user_root": verified_user_root or str(self.qa_root / (environment_stage or stage)),
                  "isolation_probe": proof,
                  "stop_reason": ("launch_failed" if launch_error else "timeout" if timed_out else
                                  "script_error_idle" if hung_after_error else "cancelled" if self.cancelled.is_set() else "completed"),
                  "timeout_seconds": limit,
                  **parsed}
        if isolate: print(f"{'PASS' if passed else 'FAIL'} {stage} ({result['elapsed_seconds']}s)", flush=True)
        return result


def relocation_project(frozen: Path, run_dir: Path) -> tuple[Path, int]:
    target = run_dir / "relocation"
    destination = target / "addons" / "gg_systems"
    destination.mkdir(parents=True)
    for folder in ("core", "config", "examples"):
        shutil.copytree(frozen / folder, destination / folder, ignore=shutil.ignore_patterns(".godot", "__pycache__"))
    (target / "project.godot").write_text('config_version=5\n[application]\nconfig/name="Relocation QA"\n', encoding="utf-8")
    scripts = sorted((destination / "core").glob("*.gd")) + sorted((destination / "examples").glob("*.gd"))
    lines = ["extends SceneTree", "func _initialize():", " var failures = 0", " var checks = 0"]
    for path in scripts:
        lines += [" checks += 1", f' if load("res://addons/gg_systems/{path.relative_to(destination).as_posix()}") == null: failures += 1']
    configs = sorted((destination / "config").glob("*.json"))
    for path in configs:
        lines += [" checks += 1", f' if JSON.parse_string(FileAccess.get_file_as_string("res://addons/gg_systems/config/{path.name}")) == null: failures += 1']
    lines += [' print("RELOCATION checks=", checks, " failures=", failures)', " quit(1 if failures else 0)"]
    (target / "check.gd").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return target, len(scripts) + len(configs)


def discover_suites(source: Path) -> list[Path]:
    suites = sorted((source / "tests").rglob("test_*.gd"))
    names = [path.stem for path in suites]
    if len(names) != len(set(names)):
        raise ValueError("Test suite basenames must be unique for --suite selection and logs.")
    return suites


# 冷导入单独的时限（2026-11-11）：素材加到几万个文件后，600 秒导不完（机器忙时导到 64% 被杀，测试一项没跑）。
# 各测试组仍用 --timeout（默认 600 秒）。
COLD_IMPORT_TIMEOUT = 1800


def import_timeout(args) -> int:
    """冷导入的时限：--import-timeout（默认 COLD_IMPORT_TIMEOUT），不比 --timeout 短。"""
    return max(int(getattr(args, "import_timeout", COLD_IMPORT_TIMEOUT)), int(args.timeout))


def arguments():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--source", type=Path, default=Path(__file__).resolve().parents[2])
    parser.add_argument("--godot", type=Path, help="Defaults to source/tools/godot/Godot_v4.6.3-stable_win64_console.exe")
    parser.add_argument("--suite", action="append", default=[], metavar="NAME_OR_GLOB", help="Repeat to select suites; omission runs all suites")
    threads = os.cpu_count() or 4
    parser.add_argument("--jobs", type=int, default=max(1, threads - 2), choices=range(1, threads + 1), metavar=f"1..{threads}",
                        help="并行进程数，默认为本机线程数减 2（留给日常使用）")
    parser.add_argument("--timeout", type=int, default=600, help="Per-process timeout in seconds (default: 600)")
    parser.add_argument("--import-timeout", type=int, default=COLD_IMPORT_TIMEOUT,
                        help=f"冷导入单独的时限（秒，默认 {COLD_IMPORT_TIMEOUT}；不会比 --timeout 短）")
    parser.add_argument("--fresh", action="store_true",
                        help="不用常驻副本，照以前每轮从零复制、从零导入（怀疑常驻副本坏了时用）")
    parser.add_argument("--cache-slots", type=int, default=CACHE_SLOTS, help="常驻副本份数，全机最多这么多轮同时跑（默认 2）")
    parser.add_argument("--cache-dir", type=Path, default=None,
                        help="常驻副本放哪（默认主仓库旁边的 <仓库名>_test_cache，全机各工作树共用、排队）")
    return parser.parse_args()


# 2026-11-23：clear_farm_view_cost 按墙钟量每帧耗时（_process 平均 < 3 毫秒、空闲预备 < 16 毫秒），--jobs 8 时别的组抢 CPU 会偶发超标；
# 单跑实测离阈值很远（_process 约 2 毫秒、空闲预备最慢约 9～12 毫秒），不是性能退化，所以不放宽阈值，改成并行队列结束后单独跑。
SERIAL_SUITES = {"test_clear_farm_talent_choice", "test_clear_farm_view_cost"}
DURATIONS_FILE = "suite_durations.json"
# 测试脚本运行报错后常常不再调用 quit()，进程会一直挂到超时：发现 SCRIPT ERROR 后若日志 SCRIPT_ERROR_IDLE 秒没有新输出，就提前结束这一组。
SCRIPT_ERROR_IDLE = 15


def read_durations(root: Path) -> dict:
    try:
        return {str(k): float(v) for k, v in json.loads((root / DURATIONS_FILE).read_text(encoding="utf-8")).items()}
    except (OSError, ValueError, AttributeError):
        return {}


def record_durations(root: Path, stages: list) -> None:
    known = read_durations(root)
    for stage in stages:
        if stage["stage"].startswith("suite_") and stage.get("elapsed_seconds") is not None and stage.get("passed"):
            known[stage["stage"]] = float(stage["elapsed_seconds"])
    write_json(root / DURATIONS_FILE, dict(sorted(known.items())))


def _clear_read_only_and_retry(function, path, _excinfo) -> None:
    """删除遇到只读文件（Godot 导入缓存、git 对象常见）就去掉只读再删一次；还不行就抛给上面记错误。"""
    os.chmod(path, stat.S_IWRITE)
    function(path)


def cleanup_copies(run_dir: Path) -> list[str]:
    """只清理可重建副本，保留证据及未完成运行。"""
    errors = []
    base = run_dir.resolve()
    for name in ("project", "workers", "relocation", "fusion_python"):
        target = run_dir / name
        if not target.exists():
            continue
        try:
            resolved = target.resolve(strict=True)
            if resolved.parent != base or target.is_symlink() or bool(getattr(target.lstat(), "st_file_attributes", 0) & 0x400):
                raise ValueError(f"拒绝清理越界或链接目录：{target}")
            shutil.rmtree(resolved, onerror=_clear_read_only_and_retry)
        except (OSError, ValueError) as error:
            errors.append(f"清理 {target} 失败：{error}")
    return errors


# 没有结束标记的运行（被强杀、崩溃、断电）超过这么久没动静就当作已经死了（2026-11-12：几百份没清的冻结副本占满 F 盘）。
# 同一工程同时只有一个运行器（runner_lock），开跑前本轮之外的运行不可能还在跑；这个时限是再加一道保险。
STALE_RUN_HOURS = 6


def prune_runs(root: Path, stale_hours: float = STALE_RUN_HOURS, now: float | None = None) -> list[str]:
    errors = []
    now = time.time() if now is None else now
    for stale in sorted(root.glob("windows_*")):
        if not stale.is_dir() or stale.is_symlink() or bool(getattr(stale.lstat(), "st_file_attributes", 0) & 0x400):
            continue
        try:
            summary = json.loads((stale / "summary.json").read_text(encoding="utf-8"))
        except (OSError, ValueError):
            summary = None
        finished = isinstance(summary, dict) and bool(summary.get("finished_utc"))
        if not finished:
            # 没结束的：看最近一次动静（运行目录、汇总文件改动时间的较新者），超过时限才清。
            try:
                touched = max(stale.stat().st_mtime, (stale / "summary.json").stat().st_mtime if (stale / "summary.json").exists() else 0)
            except OSError:
                continue
            if now - touched < stale_hours * 3600:
                continue
        errors.extend(cleanup_copies(stale))
    return errors


def source_identity(source: Path, run_dir: Path, before: dict) -> dict:
    """保留 HEAD、工作树补丁和未跟踪源码，支持重建测试输入。"""
    def git(*args):
        return subprocess.run(["git", *args], cwd=source, capture_output=True, check=True).stdout
    try:
        head = git("rev-parse", "HEAD").decode().strip()
        patch = git("diff", "--binary", "HEAD", "--", ".")
        (run_dir / "source.patch").write_bytes(patch)
        untracked = []
        for raw in git("ls-files", "--others", "--exclude-standard", "-z").split(b"\0"):
            if not raw:
                continue
            relative = os.fsdecode(raw).replace("\\", "/")
            if relative not in before:
                continue
            destination = run_dir / "source_untracked" / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source / relative, destination)
            untracked.append(relative)
        return {"head": head, "patch": "source.patch", "patch_sha256": hashlib.sha256(patch).hexdigest(),
                "untracked_sources": untracked}
    except (OSError, subprocess.CalledProcessError) as error:
        return {"error": str(error)}


def main() -> int:
    if hasattr(sys.stdout, "reconfigure"): sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    args = arguments()
    if os.name != "nt": raise SystemExit("This runner verifies Windows KnownFolder isolation and must run on Windows.")
    source = args.source.resolve()
    engine = (args.godot or source / "tools/godot/Godot_v4.6.3-stable_win64_console.exe").resolve()
    if not (source / "project.godot").is_file(): raise SystemExit("Source project.godot not found.")
    if not engine.is_file(): raise SystemExit(f"Godot executable not found: {engine}")
    if args.timeout < 1 or args.import_timeout < 1: raise SystemExit("Timeout must be positive.")
    if not args.fresh and args.cache_dir is None:
        args.cache_dir = default_cache_dir(source)
    discovered = discover_suites(source)
    patterns = [name.removesuffix(".gd").removeprefix("test_") for name in args.suite]
    selected = [path for path in discovered if not patterns or any(fnmatch.fnmatchcase(path.stem[5:], pattern) for pattern in patterns)]
    if not selected: raise SystemExit("No suites matched the requested names.")
    for pattern in patterns:
        if not any(fnmatch.fnmatchcase(path.stem[5:], pattern) for path in selected):
            raise SystemExit(f"Suite pattern matched nothing: {pattern}")
    try:
        with runner_lock(source):
            return execute_run(args, source, engine, discovered, selected, patterns)
    except RuntimeError as error:
        print(str(error), file=sys.stderr, flush=True)
        return 1


def execute_run(args, source: Path, engine: Path, discovered: list, selected: list, patterns: list) -> int:
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    run_dir = source / ".test_runs" / f"windows_{stamp}_{uuid.uuid4().hex[:8]}"
    run_dir.mkdir(parents=True)
    # 常驻副本模式（命令行默认）；测试里直接调本函数、不给 cache_dir 时照旧每轮从零复制。
    cache_dir = None if getattr(args, "fresh", False) else getattr(args, "cache_dir", None)
    cache_dir = Path(cache_dir).resolve() if cache_dir is not None else None
    frozen = cache_dir / "project" if cache_dir is not None else run_dir / "project"
    source_key = hashlib.sha1(str(source).lower().encode("utf-8")).hexdigest()[:12]
    source_cache = HashCache(cache_dir / "hashes" / f"source_{source_key}.json") if cache_dir is not None else None
    frozen_cache = HashCache(cache_dir / "hashes" / "project.json") if cache_dir is not None else None
    worker_caches: dict = {}
    stack = ExitStack()
    summary = {
        "format": 2, "started_utc": datetime.now(timezone.utc).isoformat(),
        "source": str(source), "frozen_project": str(frozen), "engine": str(engine),
        "scope": "full" if not patterns else "selected_suites", "requested_suites": patterns,
        "discovered_suites": len(discovered), "selected_suites": len(selected),
        "jobs": args.jobs, "timeout_seconds": args.timeout, "import_timeout_seconds": import_timeout(args),
        "serial_suites": sorted(path.stem[5:] for path in selected if path.stem in SERIAL_SUITES),
        "stages": [], "passed": False, "stop_reason": "preparing",
        "cache_dir": str(cache_dir) if cache_dir is not None else None,
    }
    write_json(run_dir / "summary.json", summary)
    print(f"Frozen run: {run_dir}", flush=True)
    runner, before, workers = None, None, []
    interrupted = False
    preparing = True
    summary_lock = threading.Lock()

    def accept_result(result):
        if result["stage"].startswith("userdata_probe_"):
            return
        with summary_lock:
            summary["stages"] = [stage for stage in summary["stages"] if stage["stage"] != result["stage"]]
            summary["stages"].append(result)
            write_json(run_dir / "summary.json", summary)

    try:
        summary["cleanup_errors"] = prune_runs(source / ".test_runs")
        if cache_dir is not None:
            summary["stop_reason"] = "queued"
            write_json(run_dir / "summary.json", summary)
            summary["queue_wait_seconds"], cache_dir = stack.enter_context(
                claim_slot(cache_dir, source, getattr(args, "cache_slots", CACHE_SLOTS)))
            frozen = cache_dir / "project"
            source_cache = HashCache(cache_dir / "hashes" / f"source_{source_key}.json")
            frozen_cache = HashCache(cache_dir / "hashes" / "project.json")
            summary["cache_dir"], summary["frozen_project"] = str(cache_dir), str(frozen)
            summary["stop_reason"] = "preparing"
        summary["engine_sha256"] = hashlib.sha256(engine.read_bytes()).hexdigest()
        frozen.mkdir(parents=cache_dir is not None, exist_ok=cache_dir is not None)
        summary["nested_projects"] = nested_projects(source)
        if summary["nested_projects"]:
            for path in summary["nested_projects"]:
                print(f"发现嵌套工程：{path}", flush=True)
            raise RuntimeError("仓库子目录里有 project.godot，Godot 冷导入会报“Detected another project.godot”，本轮不运行："
                               + "、".join(summary["nested_projects"])
                               + "。工具用的小工程不能带 project.godot 放在仓库里：移到仓库外，或把文件改名停用。")
        freeze_started = time.monotonic()
        before, kept_prefixes, skipped = freeze_selection(source, source_cache)
        summary["freeze_seconds"] = round(time.monotonic() - freeze_started, 1)
        if QA_OVERLAYS & before.keys():
            raise RuntimeError("源码包含保留的测试覆盖文件名，拒绝覆盖。")
        write_json(run_dir / "source_before.json", before)
        write_json(run_dir / "freeze_references.json", kept_prefixes)
        summary.update(non_game_roots=list(NON_GAME_ROOTS), non_game_skipped_files=skipped,
                       non_game_kept_files=sum(non_game(name) for name in before),
                       freeze_references=str(run_dir / "freeze_references.json"))
        summary.update(source_file_count=len(before), source_manifest=str(run_dir / "source_before.json"),
                       source_manifest_sha256=hashlib.sha256(json.dumps(before, sort_keys=True, separators=(",", ":")).encode()).hexdigest(),
                       source_identity=source_identity(source, run_dir, before))
        write_json(run_dir / "summary.json", summary)
        copy_started = time.monotonic()
        if cache_dir is None:
            for relative in before:
                destination = frozen / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(source / relative, destination)
            copied, after_copy = fingerprint(frozen), fingerprint(source)
        else:
            sync = sync_tree(source, before, frozen, cache_dir / "project_manifest.json")
            copied, sync["repaired"] = repair_tree(source, frozen, before, frozen_cache)
            after_copy = fingerprint(source, source_cache)
            summary["cache_sync"] = sync
            print(f"常驻副本同步：复制 {sync['copied']} 个、删除 {sync['removed']} 个、没变 {sync['unchanged']} 个、修复 {sync['repaired']} 个", flush=True)
        summary["copy_seconds"] = round(time.monotonic() - copy_started, 1)
        summary.update(copy_differences=differences(before, copied), source_changes_during_copy=differences(before, after_copy))
        if copied != before or after_copy != before:
            raise RuntimeError("冻结期间源码发生变化或副本不一致；本轮不运行测试。")
        runner = Runner(engine, run_dir, args.timeout, accept_result)
        if any("suite_" + path.stem[5:] in FUSION_REPLAYS for path in selected):
            runner.replay_python = prepare_replay_python(run_dir)
        summary.update(actual_qa_user_root=str(runner.qa_root), qa_overlays=sorted(QA_OVERLAYS), stop_reason="running")
        # 工具自检（2026-11-23）：tests/tools 的 Python 检查（物品汇总表新旧、规则别写回代码、测试工具本身……）原来不在完整回归里，坏了没人发现。
        # 完整回归时在主目录跑（只读、不改文件）：这些检查查的是整个仓库（reports/ 的全物品总览、docs/ 的 .gdignore），冻结副本按设计只带游戏用到的文件；
        # 放在开头、刚冻结完就跑，读到的和冻结时是同一个状态，跑测试期间主目录有没有被改照旧由 main_source_unchanged 核对。只跑部分组时不跑。
        if not patterns and (source / "tests/tools").is_dir():
            runner.run_python("tools_selftest", ["-m", "unittest", "discover", "-s", "tests/tools"], source)
        version = runner.run("engine_version", ["--version"], frozen)
        version_text = Path(version["log"]).read_text(encoding="utf-8", errors="replace").strip() if version.get("log") else ""
        if not version_text.startswith("4.6.3."):
            version["passed"] = False
            version["diagnostics"].append("Expected Godot 4.6.3; got " + version_text)
            runner.record(version)
        summary["engine_version"] = version_text
        if version["passed"]:
            imported = runner.run("cold_import", ["--headless", "--path", str(frozen), "--editor", "--quit"], frozen,
                                  timeout=import_timeout(args))
            # 只有点名的文件导入失败（坏图）时：冷导入记失败并列出文件，其余各组照常跑，不让一张图拖垮整轮。
            import_only = (not imported["passed"] and bool(imported.get("import_failures"))
                           and not imported.get("blocking_diagnostics") and imported.get("exit_code") == 0
                           and imported.get("stop_reason") == "completed")
            if import_only:
                summary["import_failures"] = imported["import_failures"]
                print("冷导入有文件导入失败，其余各组照常跑：" + "、".join(imported["import_failures"]), flush=True)
            if imported["passed"] or import_only:
                workers_started = time.monotonic()
                for index in range(min(args.jobs, len(selected))):
                    if cache_dir is None:
                        worker = run_dir / "workers" / str(index) / "project"
                        shutil.copytree(frozen, worker)
                    else:
                        worker = cache_dir / "workers" / str(index) / "project"
                        mirror_tree(frozen, worker)
                        worker_caches[worker] = HashCache(cache_dir / "hashes" / f"worker_{index}.json")
                        repair_tree(frozen, worker, before, worker_caches[worker])
                    workers.append(worker)
                summary["workers_seconds"] = round(time.monotonic() - workers_started, 1)
                preparing = False
                known = read_durations(source / ".test_runs")
                parallel = [path for path in selected if path.stem not in SERIAL_SUITES]
                serial = [path for path in selected if path.stem in SERIAL_SUITES]
                queue = collections.deque(sorted(parallel, key=lambda path: -known.get("suite_" + path.stem[5:], 0.0)))
                queue_lock = threading.Lock()

                def run_suite(path, project):
                    runner.run("suite_" + path.stem[5:],
                               ["--headless", "--path", str(project), "--script", "res://" + path.relative_to(source).as_posix()],
                               project, suite=True)

                def worker_suites(index):
                    while not runner.cancelled.is_set():
                        with queue_lock:
                            if not queue:
                                break
                            path = queue.popleft()
                        run_suite(path, workers[index])

                with ThreadPoolExecutor(max_workers=args.jobs) as pool:
                    futures = [pool.submit(worker_suites, index) for index in range(len(workers))]
                    try:
                        for future in as_completed(futures):
                            future.result()
                    except BaseException:
                        runner.cancel()
                        for future in futures:
                            future.cancel()
                        raise
                # 真实挖矿保留原 600 秒预算，在本轮并行队列结束后单独执行。
                for path in serial:
                    run_suite(path, workers[0])
                for debug in (False, True):
                    name = ("debug_" if debug else "startup_") + "clear_farm"
                    command = ["--headless", "--path", str(frozen), "--quit-after", "120"]
                    if debug:
                        command.append("--debug")
                    runner.run(name, command + ["res://clear_farm.tscn"], frozen, debug=debug)
                relocated, count = relocation_project(frozen, run_dir)
                summary["relocation_expected_checks"] = count
                runner.run("relocation", ["--headless", "--path", str(relocated), "--script", "res://check.gd"], relocated, suite=True)
        summary["stop_reason"] = "completed"
    except KeyboardInterrupt:
        interrupted = True
        summary.update(stop_reason="interrupted", error="运行中断；只终止本轮启动的 Godot 进程树。")
    except Exception as error:
        summary.update(stop_reason="preparation_failed" if preparing else "runner_error",
                       error=f"{type(error).__name__}: {error}")
    finally:
        if runner is not None:
            runner.cancel()
        summary.setdefault("main_source_unchanged", False)
        summary.setdefault("frozen_source_unchanged", False)
        summary["worker_source_integrity"] = []
        try:
            if before is not None:
                main_after, frozen_after = fingerprint(source, source_cache), fingerprint(frozen, frozen_cache)
                write_json(run_dir / "source_after.json", main_after)
                write_json(run_dir / "frozen_after.json", frozen_after)
                summary["main_source_differences"] = differences(before, main_after)
                final_diff = differences(before, frozen_after)
                summary["frozen_source_differences"] = final_diff
                generated = final_diff["added"]
                summary["generated_resource_files"] = [name for name in generated if name.endswith((".uid", ".import")) and name != "_qa_userdata_probe.gd.uid"]
                allowed_extras = QA_OVERLAYS | {"_qa_userdata_probe.gd.uid"} | set(summary["generated_resource_files"])
                summary["unexpected_generated_files"] = sorted(set(generated) - allowed_extras)
                for worker in workers:
                    worker_diff = differences(before, fingerprint(worker, worker_caches.get(worker)))
                    unknown = [name for name in worker_diff["added"] if name not in QA_OVERLAYS and not name.endswith((".uid", ".import"))]
                    summary["worker_source_integrity"].append({"project": str(worker), "differences": worker_diff,
                        "unexpected_generated_files": unknown,
                        "passed": not worker_diff["changed"] and not worker_diff["missing"] and not unknown})
                summary["main_source_unchanged"] = before == main_after
                summary["frozen_source_unchanged"] = not final_diff["changed"] and not final_diff["missing"] and not summary["unexpected_generated_files"]
        except Exception as error:
            summary["integrity_error"] = f"{type(error).__name__}: {error}"
        suites = [stage for stage in summary["stages"] if stage["stage"].startswith("suite_")]
        summary["completed_suites"] = len(suites)
        summary["suite_checks"] = sum(stage["checks"] or 0 for stage in suites)
        summary["failed_stages"] = [stage["stage"] for stage in summary["stages"] if not stage["passed"]]
        summary["static_warning_count"] = sum(sum(warning["kind"] == "static_compiler" for warning in stage["allowed_warnings"]) for stage in summary["stages"])
        summary["passed"] = (
            not summary.get("error") and not summary.get("integrity_error") and not summary["failed_stages"] and len(suites) == len(selected)
            and summary["main_source_unchanged"] and summary["frozen_source_unchanged"]
            and all(worker["passed"] for worker in summary["worker_source_integrity"])
        )
        summary["finished_utc"] = datetime.now(timezone.utc).isoformat()
        write_json(run_dir / "summary.json", summary)
        try:
            record_durations(source / ".test_runs", summary["stages"])
        except OSError as error:
            summary["duration_record_error"] = str(error)
        summary.setdefault("cleanup_errors", []).extend(cleanup_copies(run_dir))
        for hash_cache in (source_cache, frozen_cache, *worker_caches.values()):
            if hash_cache is not None:
                try:
                    hash_cache.save()
                except OSError as error:
                    summary.setdefault("cleanup_errors", []).append(f"保存哈希缓存失败：{error}")
        stack.close()
        write_json(run_dir / "summary.json", summary)
    print(json.dumps({key: summary[key] for key in ("passed", "scope", "completed_suites", "suite_checks", "failed_stages", "main_source_unchanged", "frozen_source_unchanged", "nested_projects", "import_failures", "error") if summary.get(key) is not None}, ensure_ascii=False), flush=True)
    for error in summary.get("cleanup_errors", []):
        print(error, file=sys.stderr, flush=True)
    print(f"Summary: {run_dir / 'summary.json'}", flush=True)
    return 130 if interrupted else 0 if summary["passed"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
