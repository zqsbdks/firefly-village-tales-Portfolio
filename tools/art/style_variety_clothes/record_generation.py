"""保存内置出图的原图与本次真实输入；不处理图像、不伪造验收结果。"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import struct

ROOT = Path(__file__).resolve().parents[3]
BATCH = ROOT / "art_work/style_variety_formal_20261109/clothes"


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--attempt", required=True, help="本工作树内、调用前保存的本次任务JSON")
    p.add_argument("--source", required=True, help="内置出图返回的原文件路径")
    args = p.parse_args()
    attempt = (ROOT / args.attempt).resolve()
    attempt.relative_to(BATCH)
    record = json.loads(attempt.read_text(encoding="utf-8-sig"))
    source = Path(args.source)
    raw = BATCH / "raw" / (record["id"] + ".png")
    if source.resolve() != raw.resolve():
        if raw.exists() and sha(raw) != sha(source):
            raise SystemExit("拒绝覆盖不同原图；请建立新的生成轮次编号")
        shutil.copyfile(source, raw)
    header = raw.read_bytes()[:24]
    if header[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit("输出不是PNG，不能冒充原图入库")
    refs = []
    for entry in record["inputs"]:
        rel = entry if isinstance(entry, str) else entry["path"]
        file = (ROOT / rel).resolve()
        file.relative_to(ROOT)
        refs.append({"path": rel, "sha256": sha(file)})
    record.update({"status": "已生成，待切层与验收", "tool": "内置imagegen", "conversation": None,
                   "conversation_note": "内置工具调用，没有网页版对话地址", "inputs": refs,
                   "raw_file": raw.relative_to(ROOT).as_posix(), "raw_sha256": sha(raw),
                   "raw_pixels": list(struct.unpack(">II", header[16:24])),
                   "download_source": str(source), "processing": [], "outputs": [],
                   "adoption": "待验收", "style_check": "待逐张查看", "technical_check": "待处理与叠穿检查"})
    attempt.write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"id": record["id"], "raw_file": record["raw_file"], "raw_pixels": record["raw_pixels"]}, ensure_ascii=False))


if __name__ == "__main__":
    main()
