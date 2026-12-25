# -*- coding: utf-8 -*-
"""旧图删除前复查（2026-11-14）：把 reports/old_art_audit_20261114/旧批次图片清查明细.tsv 里待删的三档
（无引用、素材表条目无人取、只有工具或测试引用）逐张在仓库里再搜一遍，有一处引用就留下。
搜的范围：git 里所有文本文件（代码、场景、.tres、各个 json 和 catalog.json、配置、工具、测试），
不搜 docs/、reports/、art_work/（历史出图记录）、.godot/，不算这张图自己的 .import 和同目录 catalog.json 里它自己的条目。
认的写法（先把每个文件里的词一次抽出来建索引，再逐张查）：
- 带 .png 的路径或文件名（res:// 完整路径、相对路径、只写文件名都算）；
- 带引号的图名 "图名"（素材表、登记表、存档按名字取，standard_v1、placeholders、village_v1 都查）；
- 图名去掉尾部 _数字、_季节、_h数字 后的前缀拼接写法（如 "decor_" + ...、"tree_%s" 之类）。
另把按目录名拼路径的文件列出来（如 "village_v1/" + 名字），人工看过再定。
输出：reports/old_art_audit_20261114/删除复查.tsv（复查结论 删/留、还在引用它的文件）。
用法：uv run --offline --no-project python -X utf8 tools/art/audit/verify_old_art_delete.py
"""
import csv
import json
import re
import subprocess
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
TSV = ROOT / "reports/old_art_audit_20261114/旧批次图片清查明细.tsv"
OUT = ROOT / "reports/old_art_audit_20261114/删除复查.tsv"
CANDIDATE = {"无引用", "素材表条目无人取", "只有工具或测试引用"}
TEXT_EXT = {".gd", ".tscn", ".tres", ".json", ".cfg", ".godot", ".py", ".gdshader", ".csv", ".txt", ".ini", ".ps1", ".cs", ".import"}
SKIP_DIRS = ("docs/", "reports/", "art_work/", ".godot/")
RX_PNG = re.compile(r"[\w./:\-]*\.png")
RX_QUOTED = re.compile(r"[\"']([\w./\-]{2,80})[\"']")
RX_PREFIX = re.compile(r"[\"']([\w\-]{2,60})[\"']\s*(?:\+|%)")
OLD_DIRS = ("village_v1", "samples", "placeholders", "tiles_v1", "standard_v1", "ground_v2")


def files():
    out = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True).stdout.decode("utf-8").split("\0")
    return [f for f in out if f and not f.startswith(SKIP_DIRS) and Path(f).suffix.lower() in TEXT_EXT and not f.endswith("verify_old_art_delete.py")]


def main():
    rows = list(csv.reader(TSV.open(encoding="utf-8"), delimiter="\t"))[1:]
    cands = [(r[0], r[1]) for r in rows if r[0] in CANDIDATE]
    index = defaultdict(set)   # 词 → 文件
    prefix = defaultdict(set)  # 前缀拼接 → 文件
    dir_users = defaultdict(set)
    own_entries = {}
    for f in files():
        t = (ROOT / f).read_text(encoding="utf-8", errors="ignore")
        if f.endswith(".png.import"):
            # .import 里只有自己的源路径和缓存路径，不算引用别人；但记下它指向谁，删图时一起删
            continue
        if f.endswith("catalog.json"):
            try:
                data = json.loads(t)
                for k, v in (data.get("assets", data) if isinstance(data, dict) else {}).items():
                    if isinstance(v, dict):
                        p = str(v.get("path", v.get("file", "")))
                        own_entries[(f, k)] = p
            except Exception:
                pass
        for m in RX_PNG.findall(t):
            m = m[6:] if m.startswith("res://") else m
            index[m].add(f)
            if "/" not in m:
                index["bare:" + m].add(f)  # 只写了文件名（前面目录是变量拼的）
            else:
                # 写了部分目录（如 village_v1/stump.png）：按末两段、末三段记，和候选的同样后缀比
                parts = m.split("/")
                for k in (2, 3):
                    if len(parts) >= k:
                        index["tail:" + "/".join(parts[-k:])].add(f)
        for m in RX_QUOTED.findall(t):
            index['"' + m + '"'].add(f)
        for m in RX_PREFIX.findall(t):
            prefix[m].add(f)
        for d in OLD_DIRS:
            # 把这个旧目录写成字符串常量（之后拿目录 + 名字拼路径，或读它的 catalog.json 按名字取）的文件
            if re.search(r"[\"'][^\"'\n]*" + d + r"/?[\"']", t):
                dir_users[d].add(f)
    result = []
    for cat, path in cands:
        p = Path(path)
        stem, name = p.stem, p.name
        d = str(p.parent).replace("\\", "/")
        own_cat = d + "/catalog.json"
        hits = set()
        parts = path.split("/")
        for key in (path, "bare:" + name, "tail:" + "/".join(parts[-2:]), "tail:" + "/".join(parts[-3:])):
            hits |= index.get(key, set())
        # 按名字取图：standard_v1 游戏里按名字查 catalog.json，全仓库认带引号的图名和前缀拼接
        if d.endswith("standard_v1"):
            hits |= index.get('"' + stem + '"', set())
            base = re.sub(r"(_(spring|summer|autumn|winter|h\d+|\d+))+$", "", stem)
            for k in {base + "_", stem + "_"}:
                hits |= prefix.get(k, set())
        # 其余旧目录：只在把这个目录写成常量的文件里（工具拿“目录 + 名字”拼路径、或读这个目录的 catalog.json 按条目名取）认图名和条目名
        dname = d.rsplit("/", 1)[-1] if "/" in d else d
        users = set()
        for od in OLD_DIRS:
            if dname == od or d.endswith("/" + od) or ("/" + od + "/") in ("/" + d + "/"):
                users |= dir_users[od]
        keys = {stem} | {k for (cf, k), pth in own_entries.items() if cf == own_cat and str(pth).rsplit("/", 1)[-1] == name}
        for k in keys:
            hits |= index.get('"' + k + '"', set()) & users
        # 同目录素材表只是登记处：它列着这张图不算引用（谁按条目名去取，上面已经按条目名查过）
        hits.discard(own_cat)
        result.append((cat, path, "留" if hits else "删", "；".join(sorted(hits))))
    with OUT.open("w", encoding="utf-8", newline="") as fp:
        w = csv.writer(fp, delimiter="\t", lineterminator="\n")
        w.writerow(["原分类", "图片", "复查结论", "还在引用它的文件"])
        w.writerows(result)
    print(Counter((r[0], r[2]) for r in result))
    users = Counter()
    for r in result:
        for f in (r[3].split("；") if r[3] else []):
            users[f] += 1
    print("引用最多的文件：")
    for f, n in users.most_common(30):
        print(" ", n, f)
    print("按目录拼路径的文件（人工核对）：")
    for d, fs in dir_users.items():
        print(" ", d, sorted(fs))


if __name__ == "__main__":
    main()
