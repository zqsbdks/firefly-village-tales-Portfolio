"""玩家可见文本自查（文本会话，2026-11-11）。

只读：扫配置、润色稿、文本表和 ui/、runtime/、core/ 代码里的中文字符串，查旧地名旧人名、
占位与待办字样、英文残留、半角标点与重复标点、繁体和日文字形、常见错别字、人名写法不一致。
用法：python -X utf8 tools/data/audit_text.py [--json 输出路径] [--limit 每类示例数]
结果是“待人工看”的清单，不是失败判定：命中里有正常用法（比如“竹林”泛指），报告里逐条判断。
"""
import argparse
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CJK = re.compile(r"[぀-ヿ㐀-鿿]")
STRING = re.compile(r'"((?:[^"\\\n]|\\.)*)"')

# 玩家看得到的资料（设定原件引用、审计表、美术登记不算）
DATA_FILES = [
    "config/npc_dialogues.json", "config/heart_events.json", "config/npc_mail.json",
    "config/festival_dialogues.json", "data/dialogue_polish/story_text.json", "data/battle_commentary.json",
    "config/items_v2.json", "config/villagers.json", "config/npc_roster.json",
    "config/npc_places.json", "config/spouse_rooms.json", "config/festival_booths.json", "config/home_layouts.json",
    "config/localization/ui.json", "config/localization/input.json", "config/localization/errors.json",
    "config/localization/guide.json",
]
# 资料里不给玩家看的字段（来源、备注、校验）
SKIP_KEYS = {"source", "sources", "content_notice", "status", "_说明", "note", "notes", "context", "editorial_rules",
             "rules", "dev_status", "origin", "basis", "why", "comment", "remark", "audit", "review", "en", "ja",
             "placeholders", "source_title", "source_id", "design", "reason"}
CODE_DIRS = ("ui", "runtime", "core")
# 旧存档校验器、《游戏档案》旧版原文快照（带哈希，采集规则还在读它）：玩家看不到，不扫。
# （不加载的旧模块 2026-11-12 已删，见 reports/text_audit_20261111/报告.md 第六节。）
LEGACY = ("runtime/gathering_catalog.gd", "runtime/save_validators/")
# 代码里不给玩家看的行
CODE_SKIP = re.compile(r"\b(push_error|push_warning|printerr|print|prints|print_debug|assert)\s*\(")

OLD_NAMES = {
    "青叶村": "流萤村", "青叶风物志": "流萤风物志", "青叶": "流萤", "泉水神社": "清源神社", "虫神庙": "惊蛰宫",
    "公共生活区": "樱坂", "居民巷": "风铃巷", "田所牧场与稻田": "田所牧场", "虫鸣森林": "蝉时雨森林",
    "海岸渔港": "汐见港", "礁石海滩": "潮音滩", "果林与山坡": "日向坡", "山间温泉": "云隐温泉", "巴士站": "终点站",
    "海边坡道": "潮风坂", "山麓小径": "地藏小路", "登山步道": "九曲山道", "湖边栈道": "芦花栈道", "深杉森林": "千年杉林",
    "山中湖泊": "天镜湖", "村中心": "流萤商店街", "竹林": "月影竹林（泛指竹林可保留）",
    # 2026-11-02 删除的旧暂定角色和旧店主
    "白村长": "藤野宗平", "老神官": "久世守一", "米拉": "（旧店主，已删）", "老铁": "（旧店主，已删）",
    "阿虎": "（旧店主，已删）", "苏禾": "（旧店主，已删）", "阿竹": "（旧店主，已删）", "老周": "（旧店主，已删）",
}
PLACEHOLDER_WORDS = re.compile(r"TODO|TBD|FIXME|XXX|待补|待定|占位|暂无|示例文字|lorem|\?\?\?|？？？|未命名|测试用", re.I)
LEAK = re.compile(r"\{[^{}]{1,30}\}|%[sdfi0-9.]|\$\{|\bnpc\.[a-z_]+|\bitem_[a-z0-9_]+|\bnull\b|\bnil\b|<null>|\[object|\bundefined\b")
ASCII_WORD = re.compile(r"(?<![A-Za-z{_.:/\\])[A-Za-z]{3,}(?![A-Za-z}_(])")
ASCII_OK = {"HP", "MP", "BGM", "UI", "CPU", "OK", "Steam", "WASD", "Shift", "Ctrl", "Alt", "Tab", "Esc", "Enter", "Space",
            "Home", "End", "PageUp", "PageDown", "Delete", "Backspace", "Insert", "Caps", "Lock", "Num", "Pad", "Xbox",
            "PlayStation", "Switch", "Nintendo", "Joy", "LB", "RB", "LT", "RT", "Start", "Select", "Back", "Menu",
            "Kenney", "CC0", "Godot", "PNG", "ESC", "DLC", "FPS", "VSync", "MSAA", "FXAA", "TAA", "HDR", "Up", "Down",
            "Left", "Right", "Wheel", "Mouse", "Button", "Stick", "Trigger", "Bumper", "View", "Guide"}
HALF_PUNCT = re.compile(r"(?<=[㐀-鿿])[,;!?](?=[㐀-鿿\s]|$)|(?<=[㐀-鿿])\.(?=[㐀-鿿]|$)|(?<=[㐀-鿿]):(?=[㐀-鿿])")
DOUBLE_PUNCT = re.compile(r"[。，、；：]{2,}|[，、；：][。！？]|。[，、]|！。|？。|……{2,}(?!…)")
CJK_SPACE = re.compile(r"[㐀-鿿] +[㐀-鿿]")
# 繁体或日文字形（简中里不该出现；人名地名按名册用简体）
VARIANT_CHARS = set("這們會說時對東門長開關點體學國過還來為無與從後裡麼邊樣處經發現實當應覺讓見親話聽語頭錢買賣讀寫車馬鳥魚風雲電氣場島龍鐵銅銀蟲澤濱瀨織藝靈貓獸醫鄉園徑橋鍋漁網飯麵臺灣沢浜黒瀬穂桜辺斎広気歩駅鉄楽図県栄恵渓様円帰売読竜亀滝絵粋巻戦継続緑")
CJK_JA = re.compile(r"[぀-ヿ]")
TYPOS = {
    "再接再励": "再接再厉", "一股作气": "一鼓作气", "迫不急待": "迫不及待", "按步就班": "按部就班", "默守成规": "墨守成规",
    "美仑美奂": "美轮美奂", "走头无路": "走投无路", "出奇不意": "出其不意", "不径而走": "不胫而走", "谈笑风声": "谈笑风生",
    "座落": "坐落", "部份": "部分", "因该": "应该", "以经": "已经", "在一次": "再一次", "既使": "即使", "不防": "不妨",
    "安祥": "安详", "竞然": "竟然", "时侯": "时候", "气侯": "气候", "嘻戏": "嬉戏", "松驰": "松弛", "震憾": "震撼",
    "寒喧": "寒暄", "烦燥": "烦躁", "提心掉胆": "提心吊胆", "一愁莫展": "一筹莫展", "穿流不息": "川流不息",
    "直接了当": "直截了当", "心喜若狂": "欣喜若狂", "粗制烂造": "粗制滥造", "攻城掠地": "攻城略地", "罄竹难书": "（用法存疑）",
    "做为": "作为", "那怕": "哪怕", "那里知道": "哪里知道", "那儿知道": "哪儿知道", "一但": "一旦", "莫明其妙": "莫名其妙",
    "精减": "精简", "通辑": "通缉", "辩认": "辨认", "辨论": "辩论", "幅射": "辐射", "暇想": "遐想", "渲泄": "宣泄",
    "相形见拙": "相形见绌", "甘败下风": "甘拜下风", "仗义直言": "仗义执言", "人才倍出": "人才辈出", "金榜提名": "金榜题名",
    "洁白无暇": "洁白无瑕", "完壁归赵": "完璧归赵", "关怀倍至": "关怀备至", "声名雀起": "声名鹊起", "惹事生非": "惹是生非",
    "不加思索": "不假思索", "唉声叹息": "唉声叹气", "饮鸠止渴": "饮鸩止渴", "鬼鬼崇崇": "鬼鬼祟祟", "破斧沉舟": "破釜沉舟",
    "蛛丝蚂迹": "蛛丝马迹", "既往不究": "既往不咎", "明查秋毫": "明察秋毫", "养尊处忧": "养尊处优", "原形必露": "原形毕露",
    "秘而不宜": "秘而不宣", "陈词烂调": "陈词滥调", "滥竽充数": None, "眼花缭乱": None, "一诺千斤": "一诺千金",
    "黄梁": "黄粱", "株连": None, "晴天霹雳": None, "迭起": None, "重迭": "重叠", "丰富多采": "丰富多彩",
    "其它": None, "想像": None, "账号": None, "帐篷": None, "帐号": "账号", "帐本": "账本", "记帐": "记账", "算帐": "算账",
    "像征": "象征", "好象": "好像", "象是": "像是", "就象": "就像", "不象": "不像", "很象": "很像", "真象": "真像",
    "撒手锏": None, "杀手锏": None, "赢弱": "羸弱", "一张一驰": "一张一弛", "既然如此": None, "竟管": "尽管",
    "必竟": "毕竟", "毕竞": "毕竟", "急燥": "急躁", "暴燥": "暴躁", "干躁": "干燥", "枯躁": "枯燥", "燥热": None,
    "蜇伏": "蛰伏", "惊蜇": "惊蛰", "蛰人": "蜇人", "蝉翼": None, "萤火": None, "荧火虫": "萤火虫", "萤光": "荧光",
    "流荧": "流萤", "清原神社": "清源神社", "惊蛰宮": "惊蛰宫", "御嶽": "御岳", "御岳山": None,
}
TYPOS = {k: v for k, v in TYPOS.items() if v}


def load(rel):
    return json.loads((ROOT / rel).read_text(encoding="utf-8"))


def walk(value, path, out):
    if isinstance(value, dict):
        for k, v in value.items():
            if isinstance(k, str) and k in SKIP_KEYS:
                continue
            walk(v, path + [k], out)
    elif isinstance(value, list):
        for i, v in enumerate(value):
            walk(v, path + [i], out)
    elif isinstance(value, str) and CJK.search(value):
        out.append((".".join(str(p) for p in path), value))


def strip_comment(line):
    quote = False
    for i, ch in enumerate(line):
        if ch == '"' and (i == 0 or line[i - 1] != "\\"):
            quote = not quote
        elif ch == "#" and not quote:
            return line[:i]
    return line


def collect():
    """[(来源, 位置, 文字)]"""
    rows = []
    for rel in DATA_FILES:
        if not (ROOT / rel).exists():
            continue
        out = []
        walk(load(rel), [], out)
        rows += [(rel, p, s) for p, s in out]
    for folder in CODE_DIRS:
        for path in sorted((ROOT / folder).rglob("*.gd")):
            rel = path.relative_to(ROOT).as_posix()
            if rel.startswith(LEGACY):
                continue
            for n, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                body = strip_comment(line)
                if body.lstrip().startswith("##") or CODE_SKIP.search(body):
                    continue
                for m in STRING.finditer(body):
                    if CJK.search(m.group(1)):
                        rows.append((rel, str(n), m.group(1)))
    return rows


def is_code(src):
    return src.endswith(".gd")


def audit(rows):
    hits = defaultdict(list)
    roster = load("config/npc_roster.json")["people"]
    names = {p["name"] for p in roster}
    surnames = Counter(p["name"][:2] for p in roster)
    givens = {p["name"][2:] for p in roster}
    for src, where, text in rows:
        loc = f"{src}:{where}"
        for old, new in OLD_NAMES.items():
            if old in text:
                if old == "竹林" and "月影竹林" in text and text.count("竹林") == text.count("月影竹林"):
                    continue
                if old == "青叶" and ("青叶村" in text or "青叶风物志" in text or text.count("青叶") == text.count("青叶峡")):
                    continue  # 青叶峡是新名（原“青叶溪谷”）
                if old == "老铁" and text.count("老铁") == text.count("老铁匠"):
                    continue
                if old == "巴士站" and text.count("巴士站") == text.count("巴士站牌"):
                    continue  # 终点站那张图上的站牌
                hits["旧名残留"].append((loc, f"{old}→{new}", text))
        m = PLACEHOLDER_WORDS.search(text)
        if m:
            hits["占位与待办字样"].append((loc, m.group(0), text))
        if not is_code(src):
            for m in LEAK.finditer(text):
                hits["程序变量和占位符"].append((loc, m.group(0), text))
            for m in ASCII_WORD.finditer(text):
                if m.group(0) not in ASCII_OK:
                    hits["英文残留"].append((loc, m.group(0), text))
        else:
            for m in re.finditer(r"\b(npc|item|err|ui)\.[a-z_]+", text):
                hits["程序变量和占位符"].append((loc, m.group(0), text))
        for m in HALF_PUNCT.finditer(text):
            hits["半角标点"].append((loc, repr(m.group(0)), text))
        for m in DOUBLE_PUNCT.finditer(text):
            hits["重复或叠用标点"].append((loc, m.group(0), text))
        if CJK_SPACE.search(text) and not is_code(src):
            hits["汉字间多余空格"].append((loc, CJK_SPACE.search(text).group(0), text))
        bad = sorted({c for c in text if c in VARIANT_CHARS})
        if bad:
            hits["繁体或日文字形"].append((loc, "".join(bad), text))
        if CJK_JA.search(text):
            hits["日文假名"].append((loc, CJK_JA.search(text).group(0), text))
        for typo, fix in TYPOS.items():
            if typo in text:
                hits["常见错别字"].append((loc, f"{typo}→{fix}", text))
        for pair in ("“”", "「」", "（）", "《》", "『』"):
            if text.count(pair[0]) != text.count(pair[1]):
                hits["引号括号不成对"].append((loc, pair, text))
                break
        # 姓氏后面跟着不在名册里的名字（可能写错名）
        for sur in surnames:
            for m in re.finditer(re.escape(sur) + r"([㐀-鿿]{1,2})", text):
                full = sur + m.group(1)
                if any(full.startswith(n) or n.startswith(full) for n in names):
                    continue
                g = m.group(1)
                if any(g.startswith(x[:1]) and g != x and len(x) == len(g) and x[:1] == g[:1] for x in givens if sur + x in names):
                    hits["人名写法存疑"].append((loc, full, text))
    return hits


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    ap.add_argument("--limit", type=int, default=6)
    args = ap.parse_args(argv)
    rows = collect()
    hits = audit(rows)
    print(f"扫了 {len(rows)} 条含中文的字符串")
    for kind in sorted(hits, key=lambda k: -len(hits[k])):
        items = hits[kind]
        by_file = Counter(loc.split(":")[0] for loc, _, _ in items)
        print(f"\n## {kind}：{len(items)} 处  " + "，".join(f"{f} {n}" for f, n in by_file.most_common(6)))
        what = Counter(w for _, w, _ in items)
        print("   " + "，".join(f"{w}×{n}" for w, n in what.most_common(12)))
        for loc, w, text in items[: args.limit]:
            print(f"   - {loc} [{w}] {text[:90]}")
    if args.json:
        Path(args.json).write_text(json.dumps({k: [list(x) for x in v] for k, v in hits.items()}, ensure_ascii=False, indent=1), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
