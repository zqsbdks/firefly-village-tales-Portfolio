# -*- coding: utf-8 -*-
"""找带字的图·第三步（2026-11-11，美术会话）：把 ocr_run.ps1 认出来的词按位置对回原图，写 <目录>/hits.json：{文件: [认出的词…]}。
只留像字的：含汉字或假名、连着两个以上的拉丁字母、连着两个以上的数字。识别器会把花纹、木纹认成字，结果只是“可疑名单”，要人眼看过才算。
用法：python -X utf8 tools/art/audit/ocr_hits.py <目录> [语言=zh-Hans-CN]"""
import json, os, re, sys, collections

D = sys.argv[1]
LANG = sys.argv[2] if len(sys.argv) > 2 else "zh-Hans-CN"
TILE, COLS = 512, 10
index = json.load(open(os.path.join(D, "index.json"), encoding="utf8"))
ocr = json.load(open(os.path.join(D, "ocr_%s.json" % LANG), encoding="utf-8-sig"))
if isinstance(ocr, dict):
    ocr = [ocr]
by_sheet = {s["sheet"]: s for s in index["sheets"]}
big = {b["sheet"]: b["file"] for b in index["big"]}
LIKE = re.compile(r"[\u4e00-\u9fff\u3040-\u30ff]|[A-Za-z]{2,}|[0-9]{2,}")
hits = collections.defaultdict(list)
for row in ocr:
    words = row.get("words") or []
    if isinstance(words, dict):
        words = [words]
    for w in words:
        t = str(w["t"])
        if not LIKE.search(t):
            continue
        if row["sheet"] in big:
            hits[big[row["sheet"]]].append(t)
        else:
            cx, cy = w["x"] + w["w"] / 2, w["y"] + w["h"] / 2
            i = int(cy // TILE) * COLS + int(cx // TILE)
            files = by_sheet[row["sheet"]]["files"]
            if i < len(files):
                hits[files[i]].append(t)
json.dump(hits, open(os.path.join(D, "hits_%s.json" % LANG), "w", encoding="utf8"), ensure_ascii=False, indent=0)
groups = collections.Counter("/".join(f.split("/")[:3]) for f in hits)
print("可疑", len(hits), "张")
for g, n in groups.most_common(60):
    print(n, g)
