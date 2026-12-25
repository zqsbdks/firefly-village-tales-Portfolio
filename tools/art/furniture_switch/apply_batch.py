"""家具开关第二批接图（2026-11-16）：按 batch.json 从各组 raw/ 找 GPT 原图，用 make_switch_art.py 做成另一个样子，
存到地图版旁边（文件名加 _off／_on，游戏按这个名字找），母版存 art_work/furniture_switch_20261116/master/，原图拷进 raw_batch/。
用法：uv run --offline --with pillow --with numpy python tools/art/furniture_switch/apply_batch.py <组目录1> [<组目录2> ...]
"""
import json, os, shutil, subprocess, sys

SHAPE = {"furn_14_2": "top", "furn_14_1": "left"}  # 形状会变的：竹帘卷起贴上沿、障子拉开贴左沿
W = "art_work/furniture_switch_20261116"
os.makedirs(W + "/master", exist_ok=True); os.makedirs(W + "/raw_batch", exist_ok=True)
batch = json.load(open("tools/art/furniture_switch/batch.json", encoding="utf-8"))["items"]
dirs = sys.argv[1:]
missing = []
for it in batch:
    name = "%s_%s.png" % (it["id"], it["state"])
    raw = next((os.path.join(d, "raw", name) for d in dirs if os.path.exists(os.path.join(d, "raw", name))), None)
    if raw is None:
        missing.append(name); continue
    shutil.copy(raw, os.path.join(W, "raw_batch", name))
    base, ext = os.path.splitext(it["map"])
    out = base + "_" + it["state"] + ext
    cmd = [sys.executable, "tools/art/furniture_switch/make_switch_art.py", it["master"], it["map"], raw, out, "--master-out", os.path.join(W, "master", name)]
    if it["id"] in SHAPE: cmd += ["--shape", "--align", SHAPE[it["id"]]]
    r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8")
    print(it["id"], (r.stdout or r.stderr).strip().splitlines()[-1] if (r.stdout or r.stderr) else "")
print("缺：", missing)
