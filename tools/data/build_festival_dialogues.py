"""生成 config/festival_dialogues.json：节日逐年变化用的台词与年度小节目（2026-11-09，M2-07）。

流程来源：docs/design_source/festival_mail_v1_4/data/ 的 dialogues.json（节前节后、年度主题、
交往婚后同行、修复前后、主持欢迎）、annual_variants.json（18 个 B/C 小节目）、festivals/*.json（核心开始时间、主持）。
原件没有的“去年成绩”“逐年变化提示”“第三年”主持句写在下面 DEV_LINES，开发定（用户 2026-11-09 授权），
口吻照 data/dialogue_polish/ 新版。设计见 docs/gameplay/节日逐年变化.md。

用法：python -X utf8 tools/data/build_festival_dialogues.py --check
需要从原件重新生成旧稿时，传 --rebuild-placeholder。
"""
import json
import re
import sys
import argparse
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "docs" / "design_source" / "festival_mail_v1_4" / "data"
OUT = ROOT / "config" / "festival_dialogues.json"
OVERLAY = ROOT / "data" / "dialogue_polish" / "festival_text.json"  # 2026-11-19 活人感改写覆盖层，原件不改
sys.path.insert(0, str(Path(__file__).resolve().parent))
import text_overlay  # noqa: E402
DEV = "开发定（用户 2026-11-09 授权）"
# 春山巡游盖章赛的主持台词（2026-11-11 主管定接上）：原样板 sources/春山巡游盖章赛_原对话样板_原文.md 里藤野宗平的 SPR01～SPR15，
# 原样板提供台词编号和时机。文字可随新稿替换。
# 名次句 SPR10～12 先存着：原件补充规则写明 NPC 基准时间待补，游戏还没有名次（runtime/festival_games.gd 的 stamp_npc_times）。
STAMP_SOURCE = ROOT / "docs" / "design_source" / "festival_mail_v1_4" / "sources" / "春山巡游盖章赛_原对话样板_原文.md"
STAMP_USE = {"welcome": ["SPR01", "SPR02"], "repeat_year": ["SPR03"], "sign_up": ["SPR04"], "not_ready": ["SPR05"], "ready": ["SPR06", "SPR07"],
             "incomplete": ["SPR08"], "submit": ["SPR09"], "place_1": ["SPR10"], "place_2": ["SPR11"], "place_3": ["SPR12"], "finish": ["SPR13"],
             "prize": ["SPR14"], "decline": ["SPR15"]}


def stamp_host_lines():
    rows = dict(re.findall(r"^\| `(SPR\d\d)` \| [^|]+ \| “(.+)” \|\s*$", STAMP_SOURCE.read_text(encoding="utf-8"), re.M))
    assert sorted(rows) == ["SPR%02d" % i for i in range(1, 16)], sorted(rows)
    assert sorted(i for ids in STAMP_USE.values() for i in ids) == sorted(rows)
    return {"host": "npc.fujino_sohei", "source": STAMP_SOURCE.relative_to(ROOT).as_posix() + "（藤野宗平 SPR01～SPR15）",
            "ids": STAMP_USE, "lines": {k: [rows[i] for i in ids] for k, ids in STAMP_USE.items()}}

# 主持人在节日窗口里说的话（开发定）。只在存档里有真实记录时才用 last_year*；{占位} 由 runtime/festival_years.gd 填。
DEV_LINES = {
    "festival.spring_circus": {
        "host": "npc.fujino_sohei",
        "last_year": "去年你的正式成绩是 {total} 分。今年还是三项，练习随便来，正式一年一次。",
        "third_year": "你来村里第三个春天了。节目单我每年都存一张，今年这张字写得最清楚——春枝帮我看过。",
    },
    "festival.spring_stamp_rally": {
        "host": "npc.fujino_sohei",
        "last_year": "去年你从出发到交卡，用了 {time}。五个章还在老地方，顺序随你。",
        "third_year": "第三年了，这条路你怕是比我还熟。盖章卡还是五格，一格不多。",
    },
    "festival.summer_insect_tournament": {
        "host": "npc.fujino_sohei",
        "last_year_win": "去年的冠军是你。今年还是三场连胜才算数，对手可不会因为这个让着你。",
        "third_year": "第三年的斗虫大会。赛程照旧，报名的虫倒是一年比一年精神。",
    },
    "festival.spring_water_fireworks": {
        "host": "npc.asakura_masaomi",
        "last_year": "去年你在花笺上写的是“{wish}”。今年的花笺照样随你写，二十点放花火。",
        "third_year": "第三个夏天的花火了。花笺挂在老地方，二十点放，不会提前。",
    },
    "festival.sea_boat_banquet": {
        "host": "npc.hamano_shokichi",
        "last_year_with": "去年你和{name}坐一条船。今年坐哪条、跟谁坐，还是你自己定。",
        "last_year_alone": "去年你一个人坐的公共席。今年也一样，想坐哪儿坐哪儿。",
        "third_year": "第三年的舟宴！我年年说今年的夕阳最大，今年也照这么说。",
    },
    "festival.autumn_harvest": {
        "host": "npc.fujino_sohei",
        "last_year": "去年你那份收成得了 {score} 分，排第 {place}。今年摆什么来，还是你自己挑。",
        "third_year": "第三个秋天了。今年地里长得怎么样，摆上来大家一看就知道。",
    },
    "festival.autumn_fishing": {
        "host": "npc.hamano_shokichi",
        "last_year": "去年你最好的三条加起来 {score} 分，排第 {place}。",
        "year_change": {
            "2": "今年报名的几位都憋着劲，头名的分数线比去年高了一截。",
            "3": "今年大家的竿都换过了，分数线又往上走了，别拿去年的数算。",
        },
        "third_year": "第三回钓鱼大会了吧？规矩没变，最好的三条算分，钓到一条大的别急着收竿。",
    },
    "festival.autumn_night_parade": {
        "host": "npc.katayama_tatsuo",
        "year_change": {
            "2": "灯还是那三盏，灯上的图案今年换着挂了。去年记住的，今年未必对得上！",
            "3": "图案今年又换了一轮。认灯别凭印象，凑近看清楚再说！",
        },
        "third_year": "第三年的夜行！灯还是三盏，队伍还是从竹林边过——我的开场白倒是又长了一句。",
    },
    "festival.winter_craft_exhibition": {
        "host": "npc.takahashi_yuki",
        "last_year": "去年你那件得了 {score} 分，排第 {place}。",
        "year_change": {
            "2": "今年报名的展品比去年多，好东西也多，分数线不会比去年低。",
            "3": "今年的展品又多了几件精细的，评分还是那三项，分数线再高一点。",
        },
        "third_year": "第三年的冬展。评分还是三项，报名表我已经按今年的日期改好了。",
    },
    "festival.year_end_prayer": {
        "host": "npc.asakura_masaomi",
        "last_year": "去年你抽到的是{fortune}。签一年一张，今年的跟去年的不相干。",
        "third_year": "这是你在村里的第三个岁末。年签照旧一年一张，愿写什么都行，空着也行。",
    },
}


def minute(hhmm):
    h, m = hhmm.split(":")
    return int(h) * 60 + int(m)

NOTICE = "2026-11-21 起，村民台词、主持词和节日信以新稿为准。节日流程、小节目、玩法、时机及编号以原件和现行规则为准。设计见 docs/gameplay/节日逐年变化.md。"


def other_mail(festivals):
    def letter(sender, when, subject, body, signoff="", attachments=None):
        return {"sender": sender, "when": when, "subject": subject, "body": body,
                "signoff": signoff, "attachments": attachments or {}}

    out = {
        "festival_spring_stamp_rally_y{year}": letter("村务所", "节日前一天", "明天是{festival_name}", ""),
        "festival_autumn_harvest_prep_y{year}": letter(festivals["festival.autumn_harvest"]["mail"]["sender"], "节日前七天", "丰收祭要备展了",
            "{date_label}在{venue_label}办丰收祭，{cutoff_time}截止送展。想参展的，带一件自家田里种的作物来：品质越好分越高，这一季收的、自己种的各加一份。快熟的作物现在下种还赶得上。没有展品也欢迎来看看展台、吃顿饭。"),
        "festival_winter_craft_exhibition_prep_y{year}": letter(festivals["festival.winter_craft_exhibition"]["mail"]["sender"], "节日前七天", "工艺展可以准备展品了",
            "{date_label}在{venue_label}办物产与工艺展，{cutoff_time}截止送展。可以带一件料理或加工品来：自己做的多一份分，店里买的也能交，花井餐馆就有。没有展品，也可以来看三台演示。"),
    }
    items = json.loads((ROOT / "config/items_v2.json").read_text(encoding="utf-8"))["items"]
    for item in items.values():
        prize = item.get("prize", "")
        if prize.startswith("festival:"):
            season = prize.split(":")[1]
            out[f"festival_prize_{season}_y{{year}}"] = letter(
                "村务所", "当季首次完成节日玩法的次日", "节日纪念品",
                "谢谢你来参加{festival_name}。这是今年的纪念品，摆在家里留个念想。", "村务所", {item["rid"]: 1})
    rows = json.loads((ROOT / "config/story_rules.json").read_text(encoding="utf-8"))["achievements"]["LIST"]
    for key, name, condition, _, _, attachments in rows:
        out[f"achievement_{key}"] = letter("村务所", "达成成就次日", f"「{name}」的贺礼",
            f"听说你做到了「{name}」（{condition}）。村里大家凑了一点心意，请收下。", "流萤村村务所　藤野宗平", attachments)
    return out


def build():
    entries = json.loads((SRC / "dialogues.json").read_text(encoding="utf-8"))["entries"]
    by_id = {e["id"]: e for e in entries}
    programs = json.loads((SRC / "annual_variants.json").read_text(encoding="utf-8"))["programs"]
    festivals = {}
    for path in sorted((SRC / "festivals").glob("*.json")):
        f = json.loads(path.read_text(encoding="utf-8"))
        fid = f["festival_id"]
        mail = f["mail"]
        festivals[fid] = {"name": f["name"], "host": f["host_npc_id"], "core": minute(f["calendar"]["show_time_candidate"]),
                          # 报名截止（2026-11-10 主管定照原件候选）：截止后没开始参加的不能再报。
                          "cutoff": minute(f["calendar"]["registration_cutoff_candidate"]),
                          # 预告信（原件各场第 8 节）：前一天早上寄；{date_label} 等占位由 runtime/game_letters.gd 按游戏里实际的日期、会场、时间填。
                          "mail": {"sender": mail["sender_npc_id"], "subject": mail["subject"], "body": mail["body"],
                                   "change_subject": "{festival_name}换了地方", "change_notice": mail["change_notice"], "attachments": {}},
                          "host_lines": {}, "npc": {}, "programs": {}}
    for e in entries:
        fid, who, trig, cond = e["festival_id"], e["speaker_npc_id"], e["trigger"], e["conditions"]
        f = festivals[fid]
        if trig in ("welcome", "repeat_year"):
            f["host_lines"][trig] = e["text"]
            continue
        if not who:
            continue
        row = f["npc"].setdefault(who, {})
        if trig == "festival_npc_pre":
            row["pre"] = e["text"]
        elif trig == "festival_npc_post":
            row["post"] = e["text"]
        elif trig == "festival_annual_talk":
            row[cond["annual_variant"]] = e["text"]
        elif trig in ("festival_companion_dating", "festival_companion_married"):
            row[trig.rsplit("_", 1)[1]] = {"text": e["text"], "phase": cond.get("festival_phase", "")}
        elif trig in ("ruined", "restored"):
            row[trig] = e["text"]
    for p in programs:
        f = festivals[p["festival_id"]]
        options = [{"id": o["id"], "label": o["label"], "response": by_id[o["response_dialogue_id"]]["text"]} for o in p["options"]]
        if p.get("quiet_story_option"):
            q = p["quiet_story_option"]
            options.append({"id": q["id"], "label": q["label"], "response": []})
        blank = p["skip_choice"]
        options.append({"id": blank["id"], "label": blank["label"], "response": by_id[blank["response_dialogue_id"]]["text"]})
        f["programs"][p["variant"]] = {"title": p["title"], "ui_label": p["entry"]["ui_label"], "host": p["host_npc_id"],
                                       "intro": by_id[p["host_intro_dialogue_id"]]["text"], "close": by_id[p["host_close_dialogue_id"]]["text"],
                                       "steps": [s["direction"] for s in p["steps"] if s["kind"] == "visual"],
                                       "choice_prompt": next(s["direction"] for s in p["steps"] if s["kind"] == "choice"),
                                       "options": options, "mail_appendix": p["mail_appendix"]}
    # 核对：九场 × 56 人节前节后、两套年度句；18 个小节目。
    assert len(festivals) == 9, len(festivals)
    for fid, f in festivals.items():
        assert len(f["npc"]) == 56, (fid, len(f["npc"]))
        for who, row in f["npc"].items():
            assert all(row.get(k) for k in ("pre", "post", "B", "C")), (fid, who)
        assert set(f["programs"]) == {"B", "C"}, fid
        assert f["host_lines"].get("welcome") and f["host_lines"].get("repeat_year"), fid
        assert f["mail"]["subject"] and f["mail"]["body"] and all(f["programs"][v]["mail_appendix"] for v in "BC"), fid
    for fid, d in DEV_LINES.items():
        assert fid in festivals or fid == "festival.spring_stamp_rally", fid
    return {
        "version": 1,
        "content_notice": NOTICE,
        "cycle": ["A", "B", "C"],
        "festivals": festivals,
        "dev_lines": DEV_LINES,
        "extra_host_lines": {"festival.spring_stamp_rally": stamp_host_lines()},
        "other_mail": other_mail(festivals),
        "dev_status": DEV,
    }


def main():
    parser = argparse.ArgumentParser(description="核对当前节日表，或从来源重建旧稿占位表。")
    operation = parser.add_mutually_exclusive_group(required=True)
    operation.add_argument("--check", action="store_true", help="检查当前配置的结构和文字")
    operation.add_argument("--rebuild-placeholder", action="store_true", help="从原件与旧覆盖层重建占位表")
    args = parser.parse_args()
    if args.check:
        from check_festival_text import report
        raise SystemExit(report(OUT))
    text = json.dumps(text_overlay.apply(build(), OVERLAY), ensure_ascii=False, indent=1) + "\n"
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print("已生成", OUT.relative_to(ROOT).as_posix())


if __name__ == "__main__":
    main()
