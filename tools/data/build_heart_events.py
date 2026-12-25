# 生成 config/heart_events.json：好感剧情 370 段（docs/gameplay/好感剧情剧本/，一人一个文件），
# 附修订稿（docs/gameplay/好感剧情修订/）里每段的事后对白和节日反应。
# 触发写法是人写的自然语言，这里按关键词对到游戏的地图、地点、季节、天气、星期、日期和时段；
# 对不上的、没法照演的（顺序变体等）记进每段的 notes，都是暂定，以后照用户意见改。
# 用法：python -X utf8 tools/data/build_heart_events.py          生成
#       python -X utf8 tools/data/build_heart_events.py --check  只检查现有文件是不是最新
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPTS = ROOT / "docs" / "gameplay" / "好感剧情剧本"
REVISIONS = ROOT / "docs" / "gameplay" / "好感剧情修订"
OUT = ROOT / "config" / "heart_events.json"
POLISH = ROOT / "data" / "dialogue_polish" / "heart_events.json"
LAYOUTS = ROOT / "tools" / "art" / "map_grid" / "layouts"
VILLAGERS = json.loads((ROOT / "config" / "villagers.json").read_text(encoding="utf-8"))
ROSTER = json.loads((ROOT / "config" / "npc_roster.json").read_text(encoding="utf-8"))
TILE = 16

# ---------------------------------------------------------------- 人名
PEOPLE = {p["id"]: p["name"] for p in ROSTER["people"]}
ONE_CHAR_FAMILY = {"橘", "榊"}


def given(name):
    return name[1:] if name[0] in ONE_CHAR_FAMILY else name[2:]


BY_FULL = {name: pid for pid, name in PEOPLE.items()}
BY_GIVEN = {}
for pid, name in PEOPLE.items():
    BY_GIVEN.setdefault(given(name), []).append(pid)


def resolve(label, cast):
    """台词前的称呼对到人：全名、名字，或以名字开头的叫法（登志婆婆）；同名先取出场的人。"""
    label = label.strip()
    if label in BY_FULL:
        return BY_FULL[label]
    hits = BY_GIVEN.get(label, [])
    if not hits:
        hits = [pid for g, ids in BY_GIVEN.items() if len(g) >= 1 and label.startswith(g) for pid in ids]
    in_cast = [pid for pid in hits if pid in cast]
    if in_cast:
        return in_cast[0]
    if len(hits) == 1:
        return hits[0]
    # 用姓称呼（佐伯）：只认出场的人
    by_family = [pid for pid in cast if PEOPLE[pid].startswith(label) and len(label) < len(PEOPLE[pid])]
    return by_family[0] if len(by_family) == 1 else ""


# ---------------------------------------------------------------- 地点
POINTS = {}
for f in sorted(LAYOUTS.glob("*.json")):
    d = json.loads(f.read_text(encoding="utf-8"))
    w, hgt = d["size"]
    rows = d["rows"]
    walk = {k for k, v in d["codes"].items() if v["walk"]}
    pts = {}
    for name, at in d["spots"].items():
        pts[name] = [at[0] * TILE, at[1] * TILE]
    for e in d["exits"]:
        pts[e.get("arrive_name", "从%s来" % e["text"])] = [e["arrive"][0] * TILE, e["arrive"][1] * TILE]
    for door in d["doors"]:
        fx, fy = door["at"][0], door["at"][1] + 1
        if fy >= hgt or rows[fy][fx] not in walk:
            fy -= 2
        pts.setdefault(door["text"] + "门口", [(fx + 0.5) * TILE, (fy + 0.5) * TILE])
    POINTS[d["id"]] = pts
for key, p in VILLAGERS["places"].items():
    area, name = key.split("/", 1)
    if p["area"]:
        POINTS.setdefault(area, {})[name] = [float(p["at"][0]), float(p["at"][1])]

AREA_BY_NAME = {"玩家农场": "farm", "流萤商店街": "shop_street", "樱坂": "sakurazaka", "风铃巷": "furinkoji", "田所牧场": "tadokoro_ranch",
                "蝉时雨森林": "cicada_forest", "汐见港": "shiomi_harbor", "潮音滩": "shionone_beach", "御岳": "misake", "日向坡": "hinata_slope",
                "月影竹林": "bamboo_grove", "云隐温泉": "cloud_onsen", "终点站": "bus_stop", "潮风坂": "sea_slope", "地藏小路": "jizo_path",
                "九曲山道": "kyokyoku_trail"}
# (地图, 字样, 室内, 门, 室内站位)
BUILDINGS = [
    ("shop_street", ["杂货店"], "room_grocery", "杂货店", "柜台前"),
    ("shop_street", ["斗虫用品店"], "room_bug_shop", "斗虫用品店", "柜台前"),
    ("shop_street", ["餐馆"], "room_restaurant", "餐馆", "餐桌"),
    ("shop_street", ["高桥家"], "room_takahashi", "高桥家", "家里"),
    ("shop_street", ["铁匠铺"], "room_smithy", "铁匠铺", "柜台前"),
    ("shop_street", ["维修铺"], "room_repair", "维修铺", "柜台后"),
    ("shop_street", ["集会所"], "room_hall", "集会所", "大厅"),
    ("shop_street", ["森田家"], "room_carpenter", "木工坊", "家里"),
    ("shop_street", ["木工坊"], "room_carpenter", "木工坊", "柜台前"),
    ("sakurazaka", ["小学校", "学校"], "room_school", "小学校", "讲台旁"),
    ("sakurazaka", ["柏木家"], "room_kashiwagi", "柏木家", "家里"),
    ("sakurazaka", ["水泽家"], "room_clinic", "诊所", "家里"),
    ("sakurazaka", ["诊所"], "room_clinic", "诊所", "柜台前"),
    ("sakurazaka", ["研究住处"], "room_research", "研究住处", "研究桌前"),
    ("sakurazaka", ["村务所"], "room_office", "村务所", "柜台前"),
    ("sakurazaka", ["村长家"], "room_mayor", "村长家", "家里"),
    ("sakurazaka", ["邮务站"], "room_post", "邮务站", "办公桌"),
    ("furinkoji", ["青年合租屋"], "room_shared", "青年合租屋", "家里"),
    ("furinkoji", ["朔的住处", "久野家"], "room_kuno", "久野家", "家里"),
    ("furinkoji", ["片山家"], "room_katayama", "片山家", "家里"),
    ("furinkoji", ["野村家"], "room_nomura", "野村家", "家里"),
    ("furinkoji", ["织部染织工坊", "染织工坊"], "room_dyework", "织部染织工坊", "染缸前"),
    ("hinata_slope", ["三枝家"], "room_saegusa", "三枝家", "家里"),
    ("misake", ["清源神社社务所", "社务所"], "room_shrine_office", "社务所", "办公桌"),
    ("misake", ["清源神社朝仓家", "朝仓家"], "room_asakura", "朝仓家", "家里"),
    ("misake", ["惊蛰宫神官住处", "神官住处"], "room_kuze", "神官住处", "家里"),
    ("shiomi_harbor", ["滨野家"], "room_hamano", "滨野家", "家里"),
    ("shiomi_harbor", ["修船屋"], "room_boat", "修船屋", "船架前"),
    ("tadokoro_ranch", ["干草棚"], "", "干草棚", ""),
    ("tadokoro_ranch", ["家", "主屋"], "room_ranch", "牧场主屋", "家里"),
    ("cicada_forest", ["早濑家", "护林员小屋"], "room_forester", "护林员小屋", "家里"),
    ("cloud_onsen", ["汤屋"], "", "汤屋", ""),
    ("farm", ["家"], "home", "", "家里"),
]
OUTSIDE_WORDS = ["门前", "门口", "后门", "檐下", "后院", "院子", "晒架", "长椅", "台阶", "试吃台", "后的", "外", "边"]
ROOM_SPOTS = {"炉前": "炉子前", "候诊室": "柜台前", "教室": "讲台旁", "教具室": "教室后面", "后屋": "家里", "楼上": "家里", "厨房": "灶台前",
              "房间": "家里"}   # 2026-11-09 新格局：厨房有“灶台前”；卧室按人分开了（床边·<名字>），没写是谁的房间就在客厅
SPOT_WORDS = {
    "shop_street": [("告示板", "告示板前"), ("早市", "早市"), ("广场", "广场"), ("各家店", "广场")],
    "sakurazaka": [("学校门", "学校门口"), ("百叶箱", "学校门口"), ("公园", "公园"), ("诊所", "诊所门口")],
    "furinkoji": [("水井", "共用水井"), ("洗布", "河边洗布处"), ("泉川", "河边洗布处"), ("巷口", "从流萤商店街来"), ("地藏", "地藏小祠")],
    "misake": [("惊蛰宫庭院", "惊蛰宫庭院"), ("钟楼", "钟楼下"), ("泉眼", "泉眼"), ("花火", "花火观赏草坪（神社）"), ("侧院", "神木"),
               ("参道", "拜殿前"), ("惊蛰宫", "惊蛰宫拜殿前"), ("清源神社", "拜殿前")],
    "shiomi_harbor": [("码头", "码头"), ("灯塔", "码头"), ("鱼具摊", "鱼具摊"), ("舟宴", "舟宴"), ("小吃摊", "码头")],
    "tadokoro_ranch": [("水车", "田里"), ("稻田", "田里"), ("畜舍", "畜舍门口")],
    "cicada_forest": [("捕虫草地", "萤火虫溪湾"), ("萤火虫", "萤火虫溪湾"), ("古树", "古树下"), ("苗圃", "苗圃"), ("萤川", "萤火虫溪湾"), ("新河", "萤火虫溪湾"),
                      ("野树", "古树下")],
    "hinata_slope": [("观景台", "观景台"), ("药草", "药草坡")],
    "bus_stop": [("马戏团", "马戏团空地"), ("候车亭", "巴士站牌"), ("站牌", "巴士站牌")],
    "shionone_beach": [("河口", "河口沙洲"), ("潮池", "潮池")],
    "kyokyoku_trail": [("观景点", "观景点")],
    "bamboo_grove": [("湖", "湖边空地")],
    "cloud_onsen": [("温泉", "露天温泉池")],
    "sea_slope": [("长椅", "看海的长椅")],
}
DEFAULT_SPOT = {"shop_street": "广场", "sakurazaka": "公园", "furinkoji": "共用水井", "misake": "拜殿前", "shiomi_harbor": "码头",
                "tadokoro_ranch": "畜舍门口", "cicada_forest": "古树下", "hinata_slope": "观景台", "bus_stop": "巴士站牌",
                "shionone_beach": "潮池", "kyokyoku_trail": "观景点", "jizo_path": "路边地藏", "bamboo_grove": "湖边空地",
                "cloud_onsen": "汤屋门口", "sea_slope": "看海的长椅", "farm": "院子"}


def first_place(text):
    """触发地点写了好几处（“，后到……”“出发，到……”“→”）时取第一处。"""
    for sep in ["，后", "出发", "，晚上", "，次日", "→", "到高桥家"]:
        text = text.split(sep)[0]
    return text.replace("先在", "").strip()


def spot(area, name):
    pts = POINTS.get(area, {})
    if name in pts:
        return name
    for fallback in ["进门", "家里", "柜台前"]:
        if fallback in pts:
            return fallback
    return next(iter(pts), "")


def resolve_place(raw):
    """地点文字 → (区域, 地点名, 备注)。室内做好了，“屋里”“营业时间”一类都进室内。"""
    text = first_place(raw)
    m = re.match(r"^([^·（]+)(.*)$", text)
    area_name, sub = m.group(1).strip(), m.group(2)
    if sub.startswith("·"):
        sub = sub[1:]
    area = AREA_BY_NAME.get(area_name)
    if area is None:
        raise SystemExit("认不出地图：" + raw)
    main, _, note = sub.partition("（")
    note = note.rstrip("）")
    for b_area, words, room, door, inner in BUILDINGS:
        if b_area != area:
            continue
        word = next((w for w in words if main.startswith(w)), None)
        if word is None:
            continue
        rest = main[len(word):]
        if any(w in rest for w in OUTSIDE_WORDS) or (rest.startswith("前") and not rest.startswith("前的")):
            if area == "farm":
                return area, "院子", ""
            return area, spot(area, door + "门口"), ""
        if room:
            name = inner
            for k, v in ROOM_SPOTS.items():
                if k in rest or k in note:
                    name = v
            if room == "room_clinic" and "开门时间" in note:
                name = "诊室"
            # 2026-11-09 新格局：有的家客厅在二楼（餐馆、诊所、铁匠铺、染织工坊），一楼没有这个点就上二楼
            if name not in POINTS.get(room, {}) and name in POINTS.get(room + "_2f", {}):
                return room + "_2f", name, ""
            return room, spot(room, name), ""
        return area, spot(area, door + "门口"), ""
    for word, name in SPOT_WORDS.get(area, []):
        if word in main:
            return area, spot(area, name), ""
    name = DEFAULT_SPOT[area]
    return area, spot(area, name), ("" if main == "" else "地点“%s”游戏里没有对应的点，暂定在%s" % (main, name))


# ---------------------------------------------------------------- 季节、天气、日期、时段
SEASON_CH = {"春": "spring", "夏": "summer", "秋": "autumn", "冬": "winter"}
WEEK_CH = {"一": 0, "二": 1, "三": 2, "四": 3, "五": 4, "六": 5, "日": 6, "天": 6}
FESTIVAL_NAMES = []
for fid, f in VILLAGERS["festivals"].items():
    FESTIVAL_NAMES.append((f["name"], fid, f["season"], int(f["day"])))
    if f["name"][0] in SEASON_CH:
        FESTIVAL_NAMES.append((f["name"][1:], fid, f["season"], int(f["day"])))
FESTIVAL_NAMES.sort(key=lambda x: -len(x[0]))


def festival_offsets(rest):
    for words, span in [(["前后"], (-3, 3)), (["当天", "当晚", "期间", "散场后"], (0, 0)), (["前一天", "前一晚"], (-1, -1)),
                        (["前两天"], (-2, -2)), (["前几天"], (-4, -1)), (["前一周"], (-7, -1)), (["第二天"], (1, 1)), (["前"], (-7, -1))]:
        if any(rest.startswith(w) for w in words):
            return span
    return (0, 0)


def weather_of(text):
    w = set()
    for after in ["雨后", "雨过后", "雪后"]:
        if after in text:
            w.add("sun")
            text = text.replace(after, "")
    if "雷雨" in text:
        w |= {"storm", "rain"}
    elif "雨" in text:
        w |= {"rain", "storm"}
    if "雪" in text:
        w.add("snow")
    if "大风" in text:
        w.add("wind")
    if "雾" in text:
        w.add("fog")
    if "晴" in text or "无风" in text:
        w.add("sun")
    if "阴天" in text or "多云" in text:
        w |= {"sun", "wind", "fog"}
    return sorted(w)


TIME_RE = re.compile(r"(\d{1,2})[:：](\d{2})\s*[～~\-—至到]+\s*(?:次日\s*)?(\d{1,2})[:：](\d{2})")
TIME_WORDS = [("清晨", 330, 480), ("晚饭前", 1020, 1110), ("晚饭", 1080, 1200), ("傍晚", 990, 1140), ("放学后", 900, 1080),
              ("关店后", 1080, 1320), ("打烊后", 1080, 1320), ("关门后", 1080, 1320), ("下工后", 1020, 1200), ("夜", 1110, 1320),
              ("晚上", 1110, 1320), ("当晚", 1110, 1320), ("晚", 1110, 1320)]


def parse_when(sw, tm, npc):
    cond = {"seasons": [], "weather": [], "weekdays": [], "days": [], "rest_day": False, "festival_day": False, "from": 540, "to": 1080}
    notes = []
    text = sw
    for name, fid, season, day in FESTIVAL_NAMES:
        if name in text:
            rest = text.split(name, 1)[1]
            lo, hi = festival_offsets(rest)
            cond["seasons"] = [season]
            cond["days"] = [max(1, day + lo), min(28, day + hi)]
            cond["festival_day"] = lo <= 0 <= hi
            text = text.replace(name, "")
            break
    if not cond["days"]:
        if "岁末" in text:
            cond["seasons"] = ["winter"]
            cond["days"] = [15, 21] if "岁末前" in text else [22, 28]
        elif "早春" in text or "初夏" in text:
            cond["days"] = [1, 14]
        elif "夏末" in text:
            cond["days"] = [15, 28]
    if not cond["seasons"]:
        cond["seasons"] = [SEASON_CH[ch] for ch in "春夏秋冬" if ch in text]
    cond["weekdays"] = sorted({WEEK_CH[m] for m in re.findall(r"周([一二三四五六日天])", text)})
    if "休息日" in text or "店休" in text:
        cond["rest_day"] = True
    if "上学日" in text and not cond["weekdays"]:
        cond["weekdays"] = [0, 1, 2, 3, 4]
    cond["weather"] = weather_of(text)
    # 游戏的天气表冬天不下雨（core/world_clock.gd 的 weights，开发定）：只写冬季、又只要雨天的条件永远凑不齐
    # （社交闭环检查 tools/data/check_social_loop.gd 查出橘悠真 16 心）。2026-11-10 路线图 M1-06，开发定·暂定：
    # 剧本的雨天照演，季节放开成不限；剧本文字不动。
    if cond["seasons"] == ["winter"] and not cond["days"] and cond["weather"] and all(w in ("rain", "storm") for w in cond["weather"]):
        cond["seasons"] = []
        # 主管 2026-11-10 定：剧本正文写明下雨（橘悠真 16 心“雨天，撑旧伞”）就放开成不限季节的雨天；正文只写冬天景色的才改成冬季雪天。
        notes.append("剧本写冬季雨天，游戏里冬天不下雨；正文写明下雨，季节放开成不限季节的雨天（开发定）")
    m = TIME_RE.search(tm) or TIME_RE.search(sw)
    if m:
        a = int(m.group(1)) * 60 + int(m.group(2))
        b = int(m.group(3)) * 60 + int(m.group(4))
        if b <= a:
            b += 1440
        cond["from"], cond["to"] = a, min(b, 1559)
    else:
        for word, a, b in TIME_WORDS:
            if word in sw or word in tm:
                cond["from"], cond["to"] = a, b
                break
        else:
            notes.append("时段没写，暂定 9:00～18:00")
    return cond, notes


# ---------------------------------------------------------------- 台词
HEADER = re.compile(r"^## (\d+)心《(.+?)》\s*`([^`]+)`")
SAY = re.compile(r"^(?P<who>[^：（「」\s]{1,12}?)(?P<tag>（[^）]*）)?：(?P<text>.+)$")
OPTION = re.compile(r"^- 「(.+)」(.*)$")
OPTION_IF_SEEN = re.compile(r"^（看过(\S+?) ?(\d+) ?心才有）$")
SCENE = re.compile(r"^——（换场：(.+)）——$")
IF_CHOSE = re.compile(r"^（如果选了“(.+?)”：?）$")
IF_SEEN = re.compile(r"^（如果(\S+?) ?(\d+) ?心(已发生|没发生)，(\S+?)会补一句：“(.+)”）$")
META = ("（顺序变体", "（这段剧情不自动结婚", "（如果")


def event_id_of(name, heart):
    pid = BY_FULL.get(name)
    return "%s.heart_%02d" % (pid, heart) if pid else ""


def parse_line(s, cast, notes):
    m = SCENE.match(s)
    if m:
        return {"t": "scene", "text": m.group(1)}
    if s.startswith("（") and s.endswith("）"):
        m = IF_SEEN.match(s)
        if m:
            pid = resolve(m.group(4), cast)
            eid = event_id_of(m.group(1), int(m.group(2)))
            if pid and eid:
                key = "if_seen" if m.group(3) == "已发生" else "if_unseen"
                return {"t": "say", "who": pid, "name": PEOPLE[pid], "text": m.group(5), key: eid}
        if s.startswith(META):
            notes.append(s[1:-1])
            return None
        return {"t": "narr", "text": s[1:-1]}
    m = SAY.match(s)
    if m:
        label, tag, text = m.group("who"), m.group("tag") or "", m.group("text").strip()
        names = label.split("、")
        who = resolve(names[0], cast)
        line = {"t": "say", "who": who, "name": PEOPLE[who] if who and len(names) == 1 else label, "text": text}
        if "画外" in tag or "收音机" in tag:
            line["off"] = True
        elif tag:
            line["text"] = tag + text
        if not who:
            line["extra"] = True
        return line
    return {"t": "narr", "text": s}


# ---------------------------------------------------------------- 动作（2026-11-08）
# 旁白里写了动作的，标上谁摆哪个动作（acts），过场里村民照着摆（ui/clear_farm/story_view.gd → npc_sprite.gd）。
# pose：剧情动作表 poses.png 的 16 格（顺序见 tools/art/characters/slice_characters.gd）；prop：专属道具动作 props.png
# （docs/art/人物特殊动作清单.md 第二节）；once 是一下子的动作（这句和下一句摆着），其余摆到站起来、换场或演完。
# 谁做的：动作词前面最近提到的人（出场人的全名、名字，他／她算这段剧情的主角村民，“你”是玩家不摆）。都是按关键词对的，暂定。
POSE_WORDS = [
    (3, ("鞠躬", "鞠了一躬", "弯腰行礼"), True),
    (4, ("挥手", "挥了挥手", "招手", "招了招手", "挥着手"), True),
    (10, ("跳起来", "跳了起来", "蹦起来", "蹦了起来", "欢呼"), True),
    (14, ("击掌",), True),
    (5, ("举起", "举着", "举了起来", "亮出"), True),
    (9, ("写下", "写了几", "在本子上写", "拿起笔", "提笔", "划掉", "记下来", "记了下来", "记在本子上"), True),
    (13, ("牵起你的手", "牵住你的手", "拉住你的手", "握住你的手", "牵着你的手"), False),
    (0, ("蹲下", "蹲了下来", "蹲着", "蹲在", "蹲到"), False),
    (1, ("坐下", "坐了下来", "坐在", "坐着", "坐到", "坐回"), False),
    (2, ("躺下", "躺在", "躺着", "睡着了", "打起了盹", "打盹"), False),
    (6, ("抱着", "抱起", "抱住", "搂着", "捧着", "抱在怀里"), False),
    (7, ("扛着", "扛起", "扛在肩上"), False),
    (8, ("背着手", "背起手", "手背在身后"), False),
    (12, ("背着篮", "背着竹篮", "背篓", "背着包", "背起篮子"), False),
    (7, ("托着腮", "托腮", "托着下巴"), False),  # 2026-11-22 现在第 7 格才是手抵下巴（原来标到第 15 格侧身害羞）
]
# 2026-11-22 补画的通用动作 poses2.png（pose 16 起，排法见 npc_sprite.gd 的 POSES2_BASE）：只给画了这格的人
# （art_work/villager_poses_20261122/needs.json），没画的照上面旧的格子。原来“推着”标到第 11 格（现在是拍手），删了，推车只给画了的人。
NEW_POSE_WORDS = [  # (needs.json 代号, pose, 词, 一下子的动作)
    ("hold", 16, ("捧着", "捧起", "捧来", "端着", "端起", "端来", "端杯", "接过", "托起", "托在", "抿了一口", "喝了一口"), True),
    ("raise", 17, ("举起", "举着", "举到", "对着光", "迎着光", "端详", "亮出"), True),
    ("write", 18, ("写下", "写了几", "在本子上写", "拿起笔", "提笔", "执笔", "落笔", "划掉", "记下来", "记了下来", "记在本子上", "画圈", "画了个圈", "签名", "签下"), True),
    ("work", 19, ("擦拭", "擦着", "擦干", "打磨", "拧紧", "拧开", "系好", "摊开", "摆好", "排好", "拨算盘", "拨着算盘", "整理", "搅动", "叠好", "收拾"), True),
    ("sweep", 20, ("扫帚", "竹帚", "扫地", "扫着", "清扫", "扫落叶", "扫净"), False),
    ("wipe", 21, ("抹泪", "抹眼泪", "抹了抹眼", "擦眼泪", "擦眼角", "揉眼睛", "抽鼻子", "抽了抽鼻子"), True),
    ("cart", 24, ("推车", "推着", "推起", "手推车", "推来"), False),
]
NEEDS = json.loads((ROOT / "art_work" / "villager_poses_20261122" / "needs.json").read_text(encoding="utf-8"))
HAS_POSE = {"npc." + k: set(v) for k, v in NEEDS.items()}
KISS_WORDS = ("吻了", "亲了", "吻在", "亲在")  # 第 15 格对可婚的人是亲吻前前倾闭眼，别人不摆
STAND_WORDS = ("站起来", "站起身", "站了起来", "起身", "直起腰", "爬起来", "放下")
PROP_WORDS = {  # 人 → [(props.png 第几格, 提到的道具, 一下子的动作)]
    "npc.fujino_sohei": [(0, ("拍照", "相机", "照相", "快门"), True), (1, ("木牌", "牌子"), False), (2, ("告示板", "贴通知"), True)],
    "npc.matsubara_haruto": [(0, ("木牌", "牌子"), False), (1, ("试吃", "盘子"), True)],
    "npc.nanjo_ritsu": [(0, ("提灯", "手电", "灯"), False)],
    "npc.hanai_yui": [(0, ("勺子", "汤勺"), True)],
    "npc.katagiri_gaku": [(0, ("镰刀",), False)],
    "npc.kurokawa_genzo": [(0, ("炉子",), False)],
    "npc.takahashi_osamu": [(0, ("竹竿",), False)],
    "npc.sakaki_reiji": [(0, ("纸偶",), False)],
    "npc.tadokoro_hiyori": [(0, ("冰棍", "冰棒"), False), (1, ("筷子",), False)],
    "npc.tadokoro_sumie": [(0, ("鸡蛋", "收音机"), False)],
    "npc.tachibana_yuma": [(0, ("卡牌", "卡片"), False), (1, ("包裹",), True), (2, ("姿势",), True)],
    "npc.hayase_itsuki": [(0, ("哨子", "吹哨"), True)],
    "npc.kuze_kozumi": [(0, ("门帘", "缝补", "针线"), False), (1, ("本子",), False)],
    "npc.kuze_moriichi": [(0, ("木箱", "箱子"), False), (1, ("值日板",), False)],
    "npc.hamano_minato": [(0, ("划船", "船桨", "小船"), False), (1, ("草帽",), False)],
    "npc.morita_maho": [(0, ("树苗",), False), (1, ("晃凳",), False), (2, ("单轮车", "独轮车"), False)],
    # 2026-11-22 补画的专属动作（格号见 art_work/villager_poses_20261122/props_extra.json；跳绳、单轮车是循环，npc_sprite.gd 的 PROP_LOOPS）
    "npc.asakura_nao": [(0, ("折扇", "扇子", "扇骨", "展扇", "摇扇"), True)],
    "npc.asakura_chinatsu": [(0, ("腹语", "布偶", "纸偶", "偶戏"), False)],
    "npc.hayase_seiichi": [(0, ("木笛", "吹笛", "横笛", "笛子"), False)],
    "npc.saeki_shiro": [(0, ("捂住嘴", "挡住嘴", "捂嘴", "挡住嘴巴", "捂着嘴"), True)],
    "npc.katayama_tatsuo": [(0, ("纸偶",), False)],
    "npc.mizusawa_shugo": [(0, ("摘下眼镜", "摘了眼镜", "眼镜"), True)],
}
PROP_WORDS.setdefault("npc.katagiri_gaku", []).append((1, ("跳绳", "甩绳", "甩起麻绳"), False))
PROP_WORDS.setdefault("npc.kurokawa_genzo", []).append((1, ("掂", "掂量", "掂了掂"), True))
MARRY = {p["id"] for p in ROSTER["people"] if p.get("marriage_candidate")}
SUBJECT_NEXT = set("把说看在站蹲坐举抱扛背推跳挥低抬伸拿转笑愣点摇走跑也就又才却一没不还已正先终忽突接从往朝对向跟和被让，。")


def name_spots(text, cast, npc):
    """旁白里每处指人的位置：出场人的全名、名字（单字名后面跟着动词之类才算，免得“树下”当成早濑树），
    他、她算这段剧情的主角村民（“其他”不算），你是玩家（记成空）。"""
    spots = []
    for pid in cast:
        for nm in {PEOPLE[pid], given(PEOPLE[pid])}:
            for m in re.finditer(re.escape(nm), text):
                if len(nm) == 1 and (m.end() >= len(text) or text[m.end()] not in SUBJECT_NEXT):
                    continue
                spots.append((m.start(), pid))
    for m in re.finditer("[你他她]", text):
        if m.group() == "他" and m.start() > 0 and text[m.start() - 1] == "其":
            continue
        spots.append((m.start(), "" if m.group() == "你" else npc))
    return sorted(spots)


def actor_before(spots, pos, npc):
    who = npc  # 前面没提到人：句首省了主语，算主角村民
    for k, pid in spots:
        if k >= pos:
            break
        who = pid
    return who


def real(text, pos, word):
    """动作词是不是真做了：前面紧挨着没、不、别、未的不算；同一小句里有像、仿佛的是比喻；
    后面跟着声、的（欢呼声、会鞠躬的纸模型）不算。"""
    if any(c in text[max(0, pos - 2):pos] for c in "没不别未"):
        return False
    start = max(text.rfind(c, 0, pos) for c in "，。！？；：—")
    if any(w in text[start + 1:pos] for w in ("像", "仿佛", "好似")):
        return False
    end = pos + len(word)
    return not (end < len(text) and text[end] in "声的")


def find(words, text):
    return [(m.start(), w) for w in words for m in re.finditer(re.escape(w), text) if real(text, m.start(), w)]


def line_acts(text, cast, npc):
    spots = name_spots(text, cast, npc)
    hits = []
    for pose, words, once in POSE_WORDS:
        hits += [(pos, {"pose": pose, "once": once}) for pos, _ in find(words, text)]
    hits += [(pos, {"pose": pose, "once": once, "need": code}) for code, pose, words, once in NEW_POSE_WORDS for pos, _ in find(words, text)]
    hits += [(pos, {"pose": 15, "once": True, "kiss": True}) for pos, _ in find(KISS_WORDS, text)]
    hits += [(pos, {"pose": -1}) for pos, _ in find(STAND_WORDS, text)]
    acts = {}
    for pos, act in sorted(hits, key=lambda h: h[0]):
        who = actor_before(spots, pos, npc)
        if not who or who not in cast or (act.pop("kiss", False) and who not in MARRY):
            continue
        if act.get("need") and act.pop("need") not in HAS_POSE.get(who, ()):
            continue  # 这人没画这格：留着同一处旧词标的旧格
        acts[who] = act
    for pid, props in PROP_WORDS.items():  # 自己的专属道具：盖过通用动作；提到之后又放下、挂回的不算
        if pid not in cast:
            continue
        for idx, words, once in props:
            if any(actor_before(spots, pos, npc) == pid and not any(p in text[pos + len(w):] for p in ("放下", "放回", "挂回", "收起"))
                   for pos, w in find(words, text)):
                acts[pid] = {"prop": idx, "once": once}
    out = []
    for pid, act in acts.items():
        a = {"who": pid}
        a.update({"prop": act["prop"]} if "prop" in act else {"pose": act["pose"]})
        if act.get("once"):
            a["once"] = True
        out.append(a)
    return out


HEART_POSES = ROOT / "data" / "villager_text" / "heart_poses.json"
HOLD_ON = {"sweep", "cart", "unicycle", "jumprope", "puppet", "paperdoll", "flute"}  # 摆到站起来、换场的；其余是一下子的动作


def walk_lines(lines):
    for line in lines:
        yield line
        for key in ("lines", "else"):
            yield from walk_lines(line.get(key, []))
        for opt in line.get("options", []):
            yield from walk_lines(opt["lines"])


def place_drawn_acts(events):
    """对照表里要摆补画动作的段（heart_poses.json）：动作词已经标上就不动，没标上的标在这人在这段第一次出场的那句
    （他说的话，或旁白里提到他；优先找他还没动作的句子，都有就换掉第一句的）。"""
    for want in json.loads(HEART_POSES.read_text(encoding="utf-8"))["acts"]:
        e, who = events[want["event"]], want["who"]
        kind = "prop" if "prop" in want else "pose"
        if any(a["who"] == who and a.get(kind) == want[kind] for l in walk_lines(e["lines"]) for a in l.get("acts", [])):
            continue
        names = [n for n in {PEOPLE[who], given(PEOPLE[who])} if len(n) > 1]
        spots = [l for l in walk_lines(e["lines"]) if l.get("t") != "scene" and l.get("t") != "choice"
                 and (l.get("who") == who or (l.get("t") == "narr" and any(n in l.get("text", "") for n in names)))]
        free = [l for l in spots if not any(a["who"] == who for a in l.get("acts", []))]  # 同一段要摆两个动作时别互相盖掉
        line = (free or spots or [None])[0]
        if line is None:
            raise SystemExit("补画动作找不到这人出场的句子：%s %s" % (want["event"], who))
        act = {"who": who, kind: want[kind]}
        if want["code"] not in HOLD_ON:
            act["once"] = True
        line["acts"] = [a for a in line.get("acts", []) if a["who"] != who] + [act]


def tag_acts(lines, cast, npc):
    for line in lines:
        if "if" in line:
            tag_acts(line["lines"], cast, npc)
            tag_acts(line.get("else", []), cast, npc)
            continue
        if line["t"] == "narr":
            acts = line_acts(line["text"], cast, npc)
            if acts:
                line["acts"] = acts
        for opt in line.get("options", []):
            tag_acts(opt["lines"], cast, npc)


def parse_block(items, i, indent, cast, notes):
    out = []
    pending_if = ""
    while i < len(items):
        ind, s = items[i]
        if ind < indent:
            break
        if s.startswith("玩家选"):
            i += 1
            options = []
            while i < len(items) and items[i][0] == ind and OPTION.match(items[i][1]):
                m = OPTION.match(items[i][1])
                i += 1
                sub, i = parse_block(items, i, ind + 1, cast, notes)
                option = {"text": (m.group(1) + m.group(2)).strip(), "lines": sub}
                # 选项后面写“（看过某人 N 心才有）”的（2026-11-11 文本检查）：转成选项条件，剧情界面按它决定排不排这一项，说明不进选项文字。
                cm = OPTION_IF_SEEN.match(m.group(2).strip())
                if cm and event_id_of(cm.group(1), int(cm.group(2))):
                    option = {"text": m.group(1).strip(), "lines": sub, "if_seen": event_id_of(cm.group(1), int(cm.group(2)))}
                options.append(option)
            line = {"t": "choice", "options": options}
        else:
            m = IF_CHOSE.match(s)
            if m:
                pending_if = m.group(1)
                i += 1
                continue
            line = parse_line(s, cast, notes)
            i += 1
            if line is None:
                continue
        if pending_if:
            line["if_chose"] = pending_if
            pending_if = ""
        out.append(line)
    return out, i


def parse_cast(part, npc, notes):
    cast = [npc]
    for raw in part.replace("出场：", "").split("、"):
        name = re.sub(r"（[^）]*）", "", raw).strip()
        if name in ("", "玩家", "……"):
            continue
        pid = BY_FULL.get(name) or resolve(name, cast) or None
        if pid is None:
            notes.append("出场的“%s”不是村民，演出时不出人" % name)
        elif pid not in cast:
            cast.append(pid)
    return cast


def parse_script(path):
    events = {}
    lines = path.read_text(encoding="utf-8").splitlines()
    i = 0
    while i < len(lines):
        m = HEADER.match(lines[i])
        if not m:
            i += 1
            continue
        heart, title, eid = int(m.group(1)), m.group(2), m.group(3)
        npc = eid.rsplit(".", 1)[0]
        if PEOPLE.get(npc) is None:
            raise SystemExit("剧情编号对不上村民：" + eid)
        body = []
        i += 1
        while i < len(lines) and not lines[i].startswith("## "):
            body.append(lines[i])
            i += 1
        trigger = next((b for b in body if b.startswith("> 触发：")), None)
        if trigger is None:
            raise SystemExit("没有触发行：" + eid)
        parts = trigger[len("> 触发："):].strip().split("｜")
        cast_part = next((p for p in parts if p.startswith("出场：")), "")
        others = [p for p in parts if not p.startswith("出场：")]
        place_raw = others[0]
        sw = others[1] if len(others) > 1 else ""
        tm = others[2] if len(others) > 2 else ""
        notes = []
        area, place, note = resolve_place(place_raw)
        if note:
            notes.append(note)
        cond, more = parse_when(sw, tm, npc)
        notes += more
        cast = parse_cast(cast_part, npc, notes)
        items = []
        for raw in body:
            if not raw.strip() or raw.startswith(">") or raw.startswith("---"):
                continue
            items.append((len(raw) - len(raw.lstrip(" ")), raw.strip()))
        script, _ = parse_block(items, 0, 0, cast, notes)
        tag_acts(script, cast, npc)
        trig ={"area": area, "place": place, "at": POINTS[area][place], "text": place_raw, "when": sw, "time": tm}
        trig.update(cond)
        events[eid] = {"npc": npc, "heart": heart, "title": title, "trigger": trig, "cast": cast, "lines": script, "notes": notes,
                       "after": "", "reactions": {}}
    return events


QUOTE = re.compile(r"“(.+)”")
FEST_BY_NAME = {name: fid for name, fid, _, _ in FESTIVAL_NAMES}


def parse_revision(path, events, problems):
    current = None
    for line in path.read_text(encoding="utf-8").splitlines():
        m = HEADER.match(line)
        if m:
            current = events.get(m.group(3))
            continue
        if current is None:
            continue
        s = line.strip()
        q = QUOTE.search(s)
        if s.startswith("- 事后对白：") and q:
            current["after"] = q.group(1)
        elif s.startswith("- 节日反应") and q:
            name = re.search(r"节日反应（(.+?)）", s)
            fid = FEST_BY_NAME.get(name.group(1)) if name else None
            if fid:
                current["reactions"][fid] = q.group(1)
            else:
                problems.append("%s 节日反应认不出节日：%s" % (path.stem, s[:40]))


def apply_polish(events, source=POLISH):
    """叠加已定剧本和逐句润色，逐句修改仍核对原文。"""
    overrides = json.loads(source.read_text(encoding="utf-8"))
    if overrides.get("version") != 1 or set(overrides.get("events", {})) != set(events):
        raise SystemExit("好感剧情润色稿版本或事件清单不匹配")
    for eid, revision in overrides["events"].items():
        event = events[eid]
        if revision.get("title") != event["title"] or not (revision.get("edits") or revision.get("script")):
            raise SystemExit("好感剧情润色稿标题或修改记录不匹配：" + eid)
        seen = set()
        for edit in revision.get("edits", []):
            path = edit.get("path", [])
            key = tuple(path)
            if not path or key in seen:
                raise SystemExit("好感剧情润色稿路径为空或重复：" + eid)
            seen.add(key)
            # 不接受 trigger.text、notes、演员、动作、事件 ID 等结构性改写。
            allowed = path == ["after"] or (
                len(path) == 2 and path[0] == "reactions" and isinstance(path[1], str)
            )
            if path[0] == "lines" and path[-1] == "text":
                allowed = all(
                    isinstance(part, int) or part in ("lines", "options", "text")
                    for part in path
                )
            if not allowed:
                raise SystemExit("好感剧情润色稿试图修改非文案字段：%s %s" % (eid, path))
            try:
                owner = event
                for part in path[:-1]:
                    owner = owner[part]
                before = owner[path[-1]]
            except (KeyError, IndexError, TypeError):
                raise SystemExit("好感剧情润色稿路径失效：%s %s" % (eid, path))
            after = edit.get("after")
            if before != edit.get("before") or not isinstance(after, str) or not after.strip():
                raise SystemExit("好感剧情原句已变或新句为空，请人工复核：%s %s" % (eid, path))
            owner[path[-1]] = after
        if "script" in revision:
            apply_revised_script(eid, event, revision["script"])


def apply_revised_script(eid, event, script):
    fields = {"title", "cast", "lines", "after", "reactions", "location", "trigger"}
    if set(script) - fields or not script.get("lines"):
        raise SystemExit("已定剧本字段或正文无效：" + eid)
    trigger = script.get("trigger", {})
    if not isinstance(trigger, dict) or set(trigger) - {"after_events"} or not isinstance(trigger.get("after_events", []), list):
        raise SystemExit("已定剧本的 trigger 只接受 after_events 数组：" + eid)
    event["trigger"].update(trigger)
    event.update({k: v for k, v in script.items() if k not in ("location", "trigger")})
    if "location" in script:
        raw = script["location"]
        area, place, note = resolve_place(raw)
        if note:
            raise SystemExit("已定剧本地点需要核对：%s %s" % (eid, note))
        event["trigger"].update(area=area, place=place, at=POINTS[area][place], text=raw)
    tag_acts(event["lines"], event["cast"], event["npc"])


RECALLS = ROOT / "data" / "villager_text" / "festival_recalls.json"  # 由 reports/villager_rewrite_20261121/正文/节日/好感回顾.json 拷来
NEW_DRAFT = ROOT / "data" / "villager_text" / "heart_events.json"  # 2026-11-22 村民新稿（由 reports/villager_rewrite_20261121/正文/好感剧情/ 合成）


def split_seen_blocks(lines):
    """新稿的 {"t": "if_seen", "event": 编号, "lines": [...], "else": [...]} 块拆成带 if_seen / if_unseen 的单句（演出只认单句条件）。"""
    out = []
    for line in lines:
        if line.get("t") == "if_seen" and "event" in line:
            for sub in split_seen_blocks(line.get("lines", [])):
                out.append({**sub, "if_seen": line["event"]})
            for sub in split_seen_blocks(line.get("else", [])):
                out.append({**sub, "if_unseen": line["event"]})
            continue
        line = dict(line)
        if "if" in line:
            line.pop("t", None)
            line["lines"] = split_seen_blocks(line.get("lines", []))
            line["else"] = split_seen_blocks(line.get("else", []))
        for opt in line.get("options", []):
            opt["lines"] = split_seen_blocks(opt.get("lines", []))
        out.append(line)
    return out


def from_new_draft():
    events = json.loads(NEW_DRAFT.read_text(encoding="utf-8"))["events"]
    expected = set(ROSTER["event_ids"])
    if set(events) != expected:
        raise SystemExit("新稿剧情编号和名册不一致：多 %s 少 %s" % (sorted(set(events) - expected)[:5], sorted(expected - set(events))[:5]))
    for eid, e in events.items():
        t = e["trigger"]
        area, _, place = str(t["place"]).partition("/")
        if area != t["area"] or place not in POINTS.get(area, {}):
            raise SystemExit("新稿剧情地点不是正式点位：%s %s" % (eid, t["place"]))
        t["place"] = place
        t["at"] = POINTS[area][place]
        # 新稿有几段写“本人休息日”又限定了星期，那天却不是本人的休息日（如学生悠“周二餐馆休”），三年都凑不齐：保留星期，不再要求休息日。
        rest = [int(d) for d in VILLAGERS["people"][e["npc"]].get("rest", [])]
        if t.get("rest_day") and t.get("weekdays") and not set(int(d) for d in t["weekdays"]) & set(rest or [5, 6]):
            t["rest_day"] = False
            e.setdefault("notes", []).append("接入改：新稿要求本人休息日，但限定的星期不是本人休息日，三年凑不齐，只保留星期（2026-11-22）")
        missing = [x for x in t.get("after_events", []) if x not in expected]
        if missing:
            raise SystemExit("新稿剧情跨人前置编号不存在：%s %s" % (eid, missing))
        e["lines"] = split_seen_blocks(e["lines"])
        if not e["lines"] or not str(e.get("after", "")).strip():
            raise SystemExit("新稿剧情缺台词或事后对白：" + eid)
        e.setdefault("notes", [])
        e.setdefault("reactions", {})
        tag_acts(e["lines"], e["cast"], e["npc"])
    place_drawn_acts(events)
    # 节日回顾（2026-11-22 新稿 好感回顾.json）：看过这段后，那场节日上本人说的一句；why 是写作理由，不进游戏。
    recalls = json.loads(RECALLS.read_text(encoding="utf-8"))["recalls"]
    for eid, r in recalls.items():
        if eid not in events or r["speaker"] != events[eid]["npc"] or r["festival"] not in VILLAGERS["festivals"] or not str(r["text"]).strip():
            raise SystemExit("节日回顾对不上：" + eid)
        events[eid]["reactions"] = {r["festival"]: r["text"]}
    return events


def main():
    if NEW_DRAFT.exists():
        events = from_new_draft()
        data = {"version": 1,
                "content_notice": "好感剧情：村民新稿（用户 2026-11-21 定按新人设从零重写，旧稿作废），data/villager_text/heart_events.json 生成；地点换成正式点位坐标，跨人前置写在 trigger.after_events。",
                "events": dict(sorted(events.items()))}
        text = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
        if "--check" in sys.argv:
            if (OUT.read_text(encoding="utf-8") if OUT.exists() else "") != text:
                raise SystemExit("config/heart_events.json 不是最新的，重新运行 tools/data/build_heart_events.py")
            print("ok 最新")
            return
        OUT.write_text(text, encoding="utf-8", newline="\n")
        print("ok", len(events), "段剧情（新稿），", sum(1 for e in events.values() if e["trigger"].get("after_events")), "段有跨人前置")
        return
    events = {}
    for f in sorted(SCRIPTS.glob("*.md")):
        if f.name == "README.md":
            continue
        events.update(parse_script(f))
    problems = []
    for f in sorted(REVISIONS.glob("*.md")):
        if f.name != "README.md":
            parse_revision(f, events, problems)
    expected = set(ROSTER["event_ids"])
    if set(events) != expected:
        raise SystemExit("剧情编号和名册不一致：多 %s 少 %s" % (sorted(set(events) - expected)[:5], sorted(expected - set(events))[:5]))
    for eid, e in events.items():
        if not e["lines"]:
            problems.append(eid + " 没有台词")
        if not e["after"]:
            problems.append(eid + " 没有事后对白")
    if problems:
        raise SystemExit("\n".join(problems[:20]))
    apply_polish(events)
    data = {"version": 1,
            "content_notice": "好感剧情：原剧本与修订稿生成基础数据，data/dialogue_polish/heart_events.json 叠加润色与用户 2026-11-19 确认的剧情修订。明确迁场的剧情重算地点，时段等条件沿用原映射。",
            "events": dict(sorted(events.items()))}
    text = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        old = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        if old != text:
            raise SystemExit("config/heart_events.json 不是最新的，重新运行 tools/data/build_heart_events.py")
        print("ok 最新")
        return
    OUT.write_text(text, encoding="utf-8", newline="\n")
    noted = sum(1 for e in events.values() if e["notes"])
    print("ok", len(events), "段剧情，", sum(len(e["reactions"]) for e in events.values()), "条节日反应，", noted, "段有备注")


if __name__ == "__main__":
    main()
