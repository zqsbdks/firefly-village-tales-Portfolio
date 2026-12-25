"""界面文字静态统计（2026-11-15 全面检查·界面）。

1. 代码里写死的中文：ui/、runtime/ 下每个 .gd 文件里含中文的字符串字面量，分“经 Loc 取”（同一行有 Loc.）和“写死”两类计数。
2. 文本表缺译：config/localization/*.json 每张表 en、ja 空着的条数。
3. 叫法不一致：一组组同义词在界面代码和文本表里各出现几次（只数，不判断对错）。

用法：python -X utf8 tools/qa/ui_audit/text_stats.py [输出 json 路径]
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CJK = re.compile(r"[一-鿿]")
LIT = re.compile(r'"((?:[^"\\]|\\.)*)"')

# 同一个东西可能的几种叫法
SYNONYMS = {
    "手记/手账/手册/笔记本": ["手记", "手账", "手册", "笔记本"],
    "虫箱/虫盒/虫笼": ["虫箱", "虫盒", "虫笼"],
    "金币/钱/铜钱/块钱": ["金币", "铜钱", "块钱"],
    "委托/任务/订单": ["委托", "任务", "订单"],
    "村广播/电视": ["村广播", "电视"],
    "出货箱/出货台/出货口": ["出货箱", "出货台", "出货口"],
    "斗虫馆/斗虫塔/斗虫场": ["斗虫馆", "斗虫塔", "斗虫场"],
    "惊蛰宫/虫神庙": ["惊蛰宫", "虫神庙"],
    "试炼之窟/矿洞/矿井": ["试炼之窟", "矿洞", "矿井"],
    "背包/包裹/行囊": ["背包", "包裹", "行囊"],
    "体力/精力/耐力": ["体力", "精力", "耐力"],
    "流萤村/萤火村": ["流萤村", "萤火村"],
    "清透农场/清澈农场": ["清透农场", "清澈农场"],
    "随手记/便签/备忘": ["随手记", "备忘"],
    "木工坊/木匠铺/木工房": ["木工坊", "木匠铺", "木工房"],
    "斗虫用品店/虫具店/虫店": ["斗虫用品店", "虫具店", "虫店"],
}


def code_literals():
    out = {}
    for base in ["ui", "runtime", "core"]:
        for f in sorted((ROOT / base).rglob("*.gd")):
            fixed = viaLoc = 0
            for line in f.read_text(encoding="utf-8").splitlines():
                s = line.strip()
                if s.startswith("#") or s.startswith("##"):
                    continue
                code = line.split(" # ")[0]
                lits = [m for m in LIT.findall(code) if CJK.search(m)]
                if not lits:
                    continue
                if "Loc." in code:
                    viaLoc += len(lits)
                else:
                    fixed += len(lits)
            if fixed or viaLoc:
                out[str(f.relative_to(ROOT)).replace("\\", "/")] = {"写死": fixed, "经Loc": viaLoc}
    return out


def loc_tables():
    out = {}
    for f in sorted((ROOT / "config/localization").glob("*.json")):
        if f.name == "index.json":
            continue
        data = json.loads(f.read_text(encoding="utf-8"))
        entries = data.get("entries", {})
        live = {k: v for k, v in entries.items() if not v.get("retired")}
        en = sum(1 for v in live.values() if not str(v.get("en", "")).strip())
        ja = sum(1 for v in live.values() if not str(v.get("ja", "")).strip())
        draft = sum(1 for v in live.values() if v.get("status", {}).get("en") in ("draft", "machine"))
        out[f.name] = {"条数": len(live), "缺英": en, "缺日": ja, "英文仍是初稿或机翻": draft}
    return out


def synonyms():
    texts = []
    for f in (ROOT / "ui").rglob("*.gd"):
        for line in f.read_text(encoding="utf-8").splitlines():
            if line.strip().startswith("#"):
                continue
            texts.extend(m for m in LIT.findall(line.split(" # ")[0]) if CJK.search(m))
    for f in (ROOT / "config/localization").glob("*.json"):
        data = json.loads(f.read_text(encoding="utf-8"))
        for v in data.get("entries", {}).values():
            texts.append(str(v.get("zh", "")))
    blob = "\n".join(texts)
    return {k: {w: blob.count(w) for w in ws} for k, ws in SYNONYMS.items()}


def main():
    res = {"代码里的中文": code_literals(), "文本表": loc_tables(), "叫法": synonyms()}
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    if out:
        out.write_text(json.dumps(res, ensure_ascii=False, indent=1), encoding="utf-8")
    lits = res["代码里的中文"]
    ui_fixed = sum(v["写死"] for k, v in lits.items() if k.startswith("ui/"))
    ui_loc = sum(v["经Loc"] for k, v in lits.items() if k.startswith("ui/"))
    print(f"ui/ 写死中文字面量 {ui_fixed}，经 Loc {ui_loc}")
    for k, v in sorted(lits.items(), key=lambda kv: -kv[1]["写死"])[:25]:
        print(f"  {k}: 写死 {v['写死']} 经Loc {v['经Loc']}")
    rt = sum(v["写死"] for k, v in lits.items() if not k.startswith("ui/"))
    print(f"runtime/core 写死中文字面量 {rt}")
    for k, v in res["文本表"].items():
        print(f"  表 {k}: {v}")
    for k, v in res["叫法"].items():
        print(f"  叫法 {k}: {v}")


if __name__ == "__main__":
    main()
