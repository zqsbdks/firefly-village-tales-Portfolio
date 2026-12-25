# 生成 config/npc_mail.json：村民来信，照原件 V1.4 的 data/mail_runtime_index.json 列的两份目录加载（不读撤回的 sources/历史邮件方案_V1.3/）。
# V1.4 已寄旧信长期可查。新版 JSON 可由 --input 指定，--output 指定验稿输出。
# 不传参数按 05 的约定生成正式表，--check 校验生成结果。
import json
import sys
import re
import argparse
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "docs" / "design_source" / "festival_mail_v1_4"
OUT = ROOT / "config" / "npc_mail.json"
OVERLAY = ROOT / "data" / "dialogue_polish" / "mail_text.json"  # 2026-11-19 活人感改写覆盖层，原件不改
sys.path.insert(0, str(Path(__file__).resolve().parent))
import text_overlay  # noqa: E402
INDEX = json.loads((SOURCE / "data" / "mail_runtime_index.json").read_text(encoding="utf-8"))
WISH_SOURCE = json.loads((ROOT / "docs/design_source/npc_v4_1/all_npc_odd_heart_wishes_v4_1.json").read_text(encoding="utf-8"))
SKIP_KINDS = {"invitation", "story_invitation"}
SKIP_TRIGGERS = {"invitation_tip", "migration_tip"}
DAILY_PRIORITY = 15  # 原件没写；季节信过季就不寄，排在它后面
WISH_STAR = {w["id"]: int(w["required_heart"]) for pack in WISH_SOURCE["characters"] for w in pack["wishes"]}
# 2026-11-09 新物品总表（config/items_v2.json）没有的 9 道旧料理：来信附的菜谱换成最接近的新料理菜谱；2026-11-10 正文也改成新菜（见 RECIPE_TEXT）。
ITEMS_V2 = json.loads((ROOT / "config" / "items_v2.json").read_text(encoding="utf-8"))["items"]
RID_BY_NAME = {e["name"]: e["rid"] for e in ITEMS_V2.values()}
RECIPE_SWAP = {"recipe_apple_pie": "水果三明治", "recipe_cabbage_stew": "奶油炖菜", "recipe_fish_steak": "照烧鰤鱼", "recipe_fruit_icecream": "布丁",
               "recipe_melon_smoothie": "梅子汁", "recipe_pumpkin_pie": "南瓜炖菜", "recipe_strawberry_jam": "大福", "recipe_strawberry_roll": "铜锣烧",
               "recipe_tomato_egg": "蛋包饭"}


# 菜谱来信的正文（2026-11-10 开发定，用户 2026-11-09 授权）：附件换成新料理后，原件正文里的旧菜名、材料和厨具跟着改成新菜谱
# （材料照总表 recipes，厨具照 runtime/game_config.gd 的 COOKWARE_WORDS 按菜名定）；语气和其余句子照原件。
# 什锦砂锅、蒸蛋羹两封的附件编号没变，但新表里改叫什锦锅、茶碗蒸，正文也一起改。标题写 None 的照原件。
RECIPE_TEXT = {
    "mail.daily.recipe.apple_pie": ("水果三明治，我自己挑的", ["今天想起水果三明治，索性把做法抄给你。我挑点心可不只是看好不好做，想吃才是正经理由。面粉、牛奶、草莓各一份，不用厨具。", "配方留着，等你有心情再试。别因为是我寄的，就把它当作什么养身方子；这是一份我喜欢的点心，喜欢就够了。"]),
    "mail.daily.recipe.cabbage_stew": ("给牛奶换个去处", ["牛奶分来分去，我都快能闭着眼认出哪瓶该送到哪家了。送你一份奶油炖菜的做法，给它换个去处，也给饭桌换个味道。", "牛奶、土豆、胡萝卜、洋葱、面粉各一份，用砂锅做。厨具和菜都备齐再开火，没齐就把配方收着。我这封信可不是来催你干活的。"]),
    "mail.daily.recipe.fish_steak": (None, ["本来想先讲一段当年收工后的好饭，写了几行，又怕你翻半天找不到做法。行，照烧鰤鱼的配方先放前头！一条鰤鱼，配上酱油和味醂各一份，不用厨具。", "没有鰤鱼就等有了再做，别把手边什么鱼都往里算。我的故事可以有点声势，配方上的材料还是得写准。"]),
    "mail.daily.recipe.fruit_icecream": ("给点心留一个凉位置", ["布丁的配方给你。鸡蛋、牛奶、糖各一份，再加上甜品台，听起来就有个很凉快的位置可以坐了——我是说，嘴里的位置。", "材料和甜品台不一定一下子都齐，别急着今天就凑。把配方留好，等材料齐了再做，我们的点心又不赶着开会。"]),
    "mail.daily.recipe.melon_smoothie": ("慢慢喝的凉饮", ["梅子汁的做法在这里。一颗梅子、一份糖就能备齐，也用不着厨具，不急。", "我挺喜欢冰凉的东西。喝的时候可以慢一点，别的事也可以先放一小会儿。至于要不要边喝边聊……等你有空再说。"]),
    "mail.daily.recipe.pumpkin_pie": ("南瓜也可以炖一锅", ["平时看南瓜，我总先估它有多重。这回换个想法，写份南瓜炖菜的做法给你，免得满脑子只有收成数字。日本南瓜一颗，酱油和糖各一份，得用砂锅。", "等手边有材料再试。田里忙的时候，先把这张纸留好也行。炖得软些硬些都不影响我想尝点新口味的兴致。"]),
    "mail.daily.recipe.strawberry_jam": ("听广播时想起的大福", ["整理东西时，我把大福的做法也抄了一份。原本想顺手给你把一周点心都安排好，写到一半才觉得——你的口味还是该由你来定。", "这份先收着。年糕、红豆、糖各一份，要用甜品台，等你想吃的时候再做。我听广播那会儿通常不想忙别的，提前准备好一点甜的，正合适。"]),
    "mail.daily.recipe.strawberry_roll": ("把红豆夹进去", ["我在想，铜锣烧咬开以后，像不像两片小月亮把红豆藏在中间？先不管比喻，做法我写清楚了：面粉、鸡蛋、红豆、糖各一份，要用甜品台。", "配方附在后面，想做时再取。没有红豆就先等一等，可别为了我的一封信，把今天本来要做的事全改了。"]),
    "mail.daily.recipe.tomato_egg": ("先从这一盘试试", ["蛋包饭的做法给你抄好了。稻穗一份、鸡蛋两个、番茄一颗、洋葱一颗，不用厨具，东西不算多，做出来却很下饭。别看是家常菜，我还挺喜欢这一口！", "配方纸收好，想做时再学。口味合不合适，吃过才知道；不用为了交作业特意端来，我可没开考试。"]),
    "mail.daily.recipe.mixed_casserole": (None, ["给你添一道什锦锅。白菜、鳕鱼、豆腐、香菇各一份，材料来自不同地方，手边没凑齐也正常。先学会做法，什么时候做由你。", "锅要用砂锅，别一看名字里有个“什锦”，就觉得什么都能随手替换。等你试过，愿意的话再来聊味道，我也听听你的办法。"]),
    "mail.daily.recipe.steamed_egg": (None, ["我写信是不是也像在桌边说话，一不留神就说多了？这回先讲正事：送你茶碗蒸的配方，鸡蛋、香菇、鲣节各一份，用蒸笼做。", "这道菜安安静静的，正好替我少说几句。你先把配方纸收好，哪天想吃再做；不用回信夸我，否则我又要多说一页。"]),
}

def attachment_id(item_id):
    return "recipe_" + RID_BY_NAME[RECIPE_SWAP[item_id]] if item_id in RECIPE_SWAP else item_id
# 配方补买的价格（原件 data/daily_mail_catalog.json 的 recipe_recovery；补买价不低于出货价）
REBUY = {r["mail_id"]: max(int(r["price_gold"]), int(r["known_shipping_price_gold_snapshot"])) for r in json.loads((SOURCE / "data" / "daily_mail_catalog.json").read_text(encoding="utf-8"))["recipe_recovery"]}


def conds(letter):
    return (letter.get("conditions") or letter.get("qualification") or {}).get("all", [])


def build():
    out = []
    for rel in INDEX["load_files"]:
        data = json.loads((SOURCE / rel).read_text(encoding="utf-8"))
        for l in data["letters"]:
            if l["kind"] in SKIP_KINDS:
                continue
            row = {"id": l["id"], "npc": l["npc_id"], "kind": l["kind"], "subject": (RECIPE_TEXT[l["id"]][0] or l["subject"]) if l["id"] in RECIPE_TEXT else l["subject"],
                   "body": "\n".join(RECIPE_TEXT[l["id"]][1] if l["id"] in RECIPE_TEXT else l["body"]),
                   "signoff": l.get("signoff") or "", "attachments": {}, "priority": int((l.get("scheduling") or {}).get("priority") or DAILY_PRIORITY)}
            for a in l.get("attachments") or []:
                item_id = attachment_id(a["item_id"])
                row["attachments"][item_id] = row["attachments"].get(item_id, 0) + int(a.get("quantity") or 1)
            for c in conds(l):
                op = c["op"]
                if op == "hearts_at_least":
                    row["hearts"] = int(c["value"])
                elif op == "current_season_is":
                    row["season"] = c["season"]
                elif op == "farm_residency_year_is":
                    row["year"] = int(c["year"])
                elif op == "source_wish_state":
                    row["star"] = WISH_STAR[c["wish_id"]]
                elif op == "original_wish_active_days_at_least":
                    row["days"] = int(c["days"])
                elif op == "actual_sender_relationship":
                    row["rel"] = c["value"]
                elif op == "relationship_age_days_at_least":
                    row["rel_days"] = int(c["value"])
                elif op == "previous_mail_delivered_days_at_least":
                    row["after"] = c["mail_id"]
                    row["after_days"] = int(c["days"])
                elif op == "service_trigger":
                    row["trigger"] = c["trigger"]
            if row.get("trigger") in SKIP_TRIGGERS:
                continue
            if row["kind"] in ("social", "gift", "recipe", "service_notice"):
                row["hearts"] = int(l.get("minimum_hearts") or 0)
            # 配方补买（原件 recipe_recovery，2026-11-07 接上）：误出货后可以从原信付费补买一张配方纸，价格照原件。
            if l["id"] in REBUY:
                row["rebuy"] = REBUY[l["id"]]
            out.append(row)
    out.sort(key=lambda r: (-r["priority"], r["id"]))
    return out


# 新稿独立导入，旧索引供存档回看。
RETIRED = {"wish_offer", "wish_progress", "wish_thanks"}
PRIORITY = {"unlock": 100, "story_invite": 95, "shop_notice": 90, "story_followup": 85,
            "rescue": 80, "anniversary": 75, "spouse_away": 55, "dating": 50, "family": 45,
            "recipe": 40, "news": 15, "random_gift": 10}
SYSTEM = {"ahu_intro", "ahu_net", "hamano_rod", "mayor_welcome", "mira_hours", "priest_welcome",
          "matsubara_cooking", "kuze_quartz", "mayor_chronicle", "catalog_cafe", "catalog_iron",
          "catalog_retro", "ahu_summer", "suhe_autumn", "laozhou_winter", "birthday"}
NOTICES = set("""seed_bag pet_adopt old_mine kitchen_tip wish_tip insect_team tool_upgrade gold_tools
platinum_tools bait_rod old_barn first_animal barn_expanded house_1 house_lv2 house_lv3 house_2 house_3
greenhouse_key greenhouse_repaired craft_recipe talent_5 talent_10 cedar_log crater_rocks boat_needed
boat_repaired aoba_bridge stream_door dojo_challenge dojo_arena fish_shop_weather museum_visit tool_discount
barn_repaired sheep winter_seeds saturday_market village_discount spring_stock mail_howto""".split())
NOTICES.update("ruin_%02d" % n for n in range(1, 12))
# 同夜要去办的事项先于纯回执。博物馆档位、展厅信使用同一个回执档。
NOTICE_PRIORITY = {"tool_upgrade":65,"barn_expanded":65,"house_1":65,"house_2":65,"house_3":65,
                   "welcome":70,"mayor_welcome":70,"mira_hours":70,"mail_howto":70,"wish_tip":70}
RECEIPT_PRIORITY = 60
DEFAULT_TABLE = ROOT / "data" / "villager_mail" / "letters.json"


def new_rows(path, legacy_ids):
    doc = json.loads(path.read_text(encoding="utf-8-sig"))
    if not isinstance(doc, dict) or doc.get("version") != 2 or not isinstance(doc.get("letters"), list) or not doc["letters"]:
        raise ValueError("需要 version=2 和非空 letters 数组")
    people = json.loads((ROOT / "config/villagers.json").read_text(encoding="utf-8"))["people"]
    events = json.loads((ROOT / "config/heart_events.json").read_text(encoding="utf-8"))["events"]
    book = json.loads((ROOT / "config/items_v2.json").read_text(encoding="utf-8"))
    dishes = {"recipe_" + book["items"][k]["rid"] for k,v in book["recipes"].items() if v["learn"] == "shop"}
    items = set(RID_BY_NAME.values()) | dishes
    museum = json.loads((ROOT / "config/story_rules.json").read_text(encoding="utf-8"))["museum"]
    notices = NOTICES | {"museum_" + str(r[0]) for r in museum["TOTAL_REWARDS"]} | {"hall_" + k for k in museum["HALL_REWARDS"]}
    ids = set(legacy_ids)
    slots = set()
    for row in doc["letters"]:
        kind = row.get("kind")
        def require(ok, reason):
            if not ok:
                raise ValueError(f"{row.get('id')}: {reason}")
        require(kind in PRIORITY, "未知类别")
        require(all(isinstance(row.get(k), str) and row[k].strip() for k in ("id","npc","subject","body","signoff")), "缺少必填文字")
        require(re.fullmatch(r"v2\.[a-z0-9_.-]+", row["id"]) and row["id"] not in ids, "编号需唯一且以 v2. 开头")
        ids.add(row["id"])
        npc = row["npc"]
        require(npc in people or (kind == "family" and npc in {"parent","mother","father"}) or (kind in {"shop_notice","rescue"} and npc in {"office","clinic"}), "未知寄件人")
        optional = {"random_gift":"hearts pool", "recipe":"hearts rebuy", "news":"hearts season weather match",
                    "story_invite":"event", "story_followup":"event", "dating":"rel_days", "spouse_away":"rel_days",
                    "anniversary":"", "unlock":"trigger skill", "shop_notice":"trigger", "rescue":"reason areas finder",
                    "family":"milestone"}[kind].split()
        require(not set(row)-set("id npc kind subject body signoff attachments priority".split())-set(optional), "未知字段")
        require(isinstance(row.get("attachments"),dict) and all(k in items and type(n) is int and 0<n<=99 for k,n in row["attachments"].items()), "附件物品或数量无效")
        if "priority" in row: require(type(row["priority"]) is int and 0 <= row["priority"] <= 100, "priority 取 0 到 100")
        trigger = row.get("trigger","")
        default_priority = RECEIPT_PRIORITY if str(trigger).startswith(("museum_","hall_")) and trigger != "museum_visit" else NOTICE_PRIORITY.get(trigger, PRIORITY[kind])
        row.setdefault("priority", default_priority)
        if kind in {"dating","anniversary","spouse_away"}:
            require(people[npc].get("spouse") is not None and type(row.get("rel_days",0)) is int and row.get("rel_days",0)>=0, "恋爱对象或持续天数无效")
        if "hearts" in row: require(type(row["hearts"]) is int and 0<=row["hearts"]<=20, "最低心级取 0～20 的整数")
        if kind == "recipe":
            require(row.get("hearts") in (3,7) and len(row["attachments"])==1 and next(iter(row["attachments"])) in dishes and list(row["attachments"].values())==[1] and type(row.get("rebuy")) is int and row["rebuy"]>0, "食谱需要 3 或 7 心、一张可学配方纸及补买价")
        if kind == "random_gift":
            require(row.get("hearts") in (0,6) and isinstance(row.get("pool"),list) and row["pool"], "需要 0 或 6 心和附件池")
            for entry in row["pool"]:
                require(isinstance(entry,dict) and set(entry)=={"item","quantity","weight"} and entry["item"] in items and all(type(entry[k]) is int and 0<entry[k]<=999 for k in ("quantity","weight")), "附件池条目无效")
        if kind.startswith("story_"):
            require(row.get("event") in events and events[row["event"]]["npc"] == npc, "剧情编号或归属错误")
        if kind=="news":
            require(row.get("season") or row.get("weather"), "需要季节或天气")
            require(row.get("match","all") in {"all","any"} and row.get("season","spring") in {"spring","summer","autumn","winter"} and row.get("weather","sun") in {"sun","rain","storm","snow","fog","wind","hail"}, "季节天气条件无效")
        if kind in {"unlock","shop_notice"}:
            require(row.get("trigger") in notices | SYSTEM, "未知通知事实")
            if "skill" in row:
                require(row["trigger"] in {"talent_5","talent_10"} and row["skill"] in {"farming","foraging","fishing","ranching","catching","raising","mining"}, "天赋通知的技能编号无效")
            slot = (row["trigger"],row.get("skill"))
            require(slot not in slots, "通知触发条件重复")
            slots.add(slot)
            if row["trigger"] in SYSTEM: require(not row["attachments"], "系统槽沿用原附件，交稿填空对象")
            require(row["trigger"] != "ruin_02", "第二处修复沿用 kuze_quartz")
        if kind=="family": require(type(row.get("milestone")) is int and 1<=row["milestone"]<=8, "存钱档位为 1 到 8")
        if kind=="rescue":
            require(not row["attachments"], "救援仅通知既有结算，不附赔偿")
            require(row.get("reason","any") in {"any","faint","timeout"} and isinstance(row.get("areas",[]),list) and all(isinstance(k,str) and k for k in row.get("areas",[])) and row.get("finder",npc) in people.keys() | {"clinic"}, "救援筛选条件无效")
        row["new_format"] = True
    return doc["letters"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, default=DEFAULT_TABLE)
    parser.add_argument("--output", type=Path, default=OUT)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    legacy = text_overlay.apply({"letters": build()}, OVERLAY)["letters"]
    replacing = args.input.exists()
    if not replacing and args.input != DEFAULT_TABLE:
        parser.error("找不到新稿表")
    active = new_rows(args.input, {r["id"] for r in legacy}) if replacing else [r for r in legacy if r["kind"] not in RETIRED]
    archive = legacy if replacing else [r for r in legacy if r["kind"] in RETIRED]
    data = {"version": 2, "per_day": 2, "per_sender": 1, "season_cap": 5,
            "timely": ["service_notice","unlock","shop_notice","story_invite","story_followup","rescue","anniversary","spouse_away"],
            "system_priority": {**dict.fromkeys(sorted(SYSTEM), 100), **NOTICE_PRIORITY, "birthday": 85, "festival": 90, "other": 35},
            "notice_priority": NOTICE_PRIORITY, "receipt_priority": RECEIPT_PRIORITY,
            "priority": PRIORITY, "gift_roll": {"base_percent": 3, "per_heart": 1, "cooldown": 14},
            "kinds": dict(sorted(Counter(r["kind"] for r in active).items())), "letters": active, "archive": archive}
    text = json.dumps(data, ensure_ascii=False, indent=1) + "\n"
    if args.check:
        if not args.output.exists() or args.output.read_text(encoding="utf-8") != text:
            raise SystemExit("生成表不同步")
    else:
        args.output.write_text(text, encoding="utf-8", newline="\n")
    print("可投递", len(active), "旧档索引", len(archive))


if __name__ == "__main__":
    main()
