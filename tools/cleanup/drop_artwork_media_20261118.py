# 大整理：art_work 里进了版本库的图片、音视频先拷到备份，再从版本库删（2026-11-18）
# 游戏代码、配置、测试用 res://art_work/<目录>/ 读的目录整个保留；文字记录（脚本、提示词、生成记录）都保留。
import os, re, shutil, subprocess
from pathlib import Path

BACKUP = Path("F:/gg_api/美术原图备份_20261118/版本库里的")
MEDIA = {".png", ".jpg", ".jpeg", ".webp", ".mp4", ".avi", ".psd", ".gif", ".wav", ".ogg", ".mp3"}

keep_dirs = set()
pat = re.compile(r"res://art_work/([^/\"'\s)]+)")
for root in ["ui", "runtime", "core", "config", "tests", "data", "examples"]:
    if not Path(root).exists(): continue
    for f in Path(root).rglob("*"):
        if f.is_file() and f.suffix in (".gd", ".json", ".tscn", ".tres", ".cfg"):
            for m in pat.finditer(f.read_text(encoding="utf-8", errors="ignore")):
                keep_dirs.add(m.group(1))
for f in Path(".").glob("*.tscn"):
    for m in pat.finditer(f.read_text(encoding="utf-8", errors="ignore")): keep_dirs.add(m.group(1))
print("游戏会读、整个保留的目录：", sorted(keep_dirs))

out = subprocess.run(["git", "ls-files", "-z", "art_work"], capture_output=True).stdout.decode("utf-8")
files = [f for f in out.split("\0") if f]
drop = [f for f in files if os.path.splitext(f)[1].lower() in MEDIA and f.split("/")[1] not in keep_dirs]
size = 0
for f in drop:
    if not os.path.exists(f): continue
    d = BACKUP / f
    d.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(f, d)
    size += os.path.getsize(f)
# 分批 git rm（命令行不能太长）
for i in range(0, len(drop), 300):
    subprocess.run(["git", "rm", "-q", "--cached", "--ignore-unmatch", "--"] + drop[i:i + 300], check=True)
for f in drop:
    for x in (f, f + ".import"):
        if os.path.exists(x): os.remove(x)
print("备份并删除", len(drop), "个，", round(size / 2**30, 2), "GB")
