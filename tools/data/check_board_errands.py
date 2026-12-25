"""核对告示板委托和街坊小事稿，报告缺项和无法在游戏里解析的引用。"""

import argparse
import json
import math
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
SEASONS = {"spring", "summer", "autumn", "winter"}
WEATHER = {"sun", "rain", "storm", "snow", "hail", "wind", "fog"}
STABLE_ID = re.compile(r"[a-z0-9_]{1,100}")
TOKEN = re.compile(r"\{[^{}]*\}")


def unique_fields(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"JSON 键重复：{key}")
        result[key] = value
    return result


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_fields)


def text(value):
    return isinstance(value, str) and bool(value.strip())


def quantity(value):
    return type(value) is int and 0 < value <= 1_000_000_000


def filter_ok(value, choices):
    return isinstance(value, list) and all(isinstance(v, str) and v in choices for v in value) and len(set(value)) == len(value)


def fields(row, required, optional=()):
    for name in sorted(set(required) - row.keys()):
        yield f"缺少字段 {name}"
    for name in sorted(row.keys() - set(required) - set(optional)):
        yield f"多出字段 {name}"


def check_board(row, items):
    yield from fields(row, ("id", "npc", "text", "items", "amounts"))
    phrase = row.get("text")
    amounts = row.get("amounts")
    placeholder = (row.get("id"), row.get("npc"), phrase, amounts) == (
        "fisher_food", "npc.hamano_shokichi", "……想吃{item}了。", [1])
    if not placeholder:
        if not text(phrase) or set(TOKEN.findall(phrase)) != {"{n}", "{item}"}:
            yield "text 必须包含 {n} 和 {item}，只能使用这两个占位符"
        if not isinstance(amounts, list) or len(amounts) != 3 or not all(map(quantity, amounts)) or not amounts[0] < amounts[1] < amounts[2]:
            yield "amounts 必须是从小到大的三档正整数"
    picks = row.get("items")
    if not isinstance(picks, list) or not picks:
        yield "items 必须是非空数组"
        return
    for i, pick in enumerate(picks):
        if not isinstance(pick, dict) or set(pick) != {"item", "seasons"}:
            yield f"items[{i}] 必须包含 item 和 seasons"
            continue
        if not isinstance(pick["item"], str) or pick["item"] not in items:
            yield f"items[{i}].item 找不到：{pick['item']!r}"
        if not filter_ok(pick["seasons"], SEASONS):
            yield f"items[{i}].seasons 必须是无重复的季节编号数组"


def check_errand(row, items, places, shops, areas):
    kind = row.get("kind")
    if kind not in ("find", "deliver"):
        yield "kind 必须是 find 或 deliver"
    yield from fields(row, ("id", "npc", "title", "clue", "kind", "hand_in", "place" if kind == "find" else "items"), ("weather", "seasons"))
    for key in ("title", "clue"):
        if not text(row.get(key)):
            yield f"{key} 必须是非空文字"
    hand = row.get("hand_in")
    if not isinstance(hand, str) or (hand not in shops and hand not in places):
        yield f"hand_in 找不到店铺或点位：{hand!r}"
    if kind == "find":
        place = row.get("place")
        named = isinstance(place, str) and place in places
        coordinates = (isinstance(place, list) and len(place) == 3 and isinstance(place[0], str) and place[0] in areas
                       and all(type(n) in (int, float) and 0 <= n < 1_000_000 and math.isfinite(n) for n in place[1:]))
        if not named and not coordinates:
            yield f"place 必须是完整点位键或 [地图, x, y]：{place!r}"
    if kind == "deliver":
        bundle = row.get("items")
        if not isinstance(bundle, dict) or not bundle:
            yield "items 必须是非空的物品到数量对象"
        else:
            for item, amount in bundle.items():
                if item not in items or not quantity(amount):
                    yield f"items 的物品或数量无效：{item!r} × {amount!r}"
    for key, allowed in (("weather", WEATHER), ("seasons", SEASONS)):
        if key in row and not filter_ok(row[key], allowed):
            yield f"{key} 必须是无重复的有效编号数组"


def report(directory):
    villagers = read(ROOT / "config/villagers.json")
    places = {key for key, place in villagers["places"].items() if place["area"]}
    regions = (ROOT / "runtime/clear_world.gd").read_text(encoding="utf-8")
    area_table = regions.split("const AREAS = {", 1)[1].split("\n}", 1)[0]
    areas = set(re.findall(r'^\s*"([^"]+)":', area_table, re.M)) | {p["area"] for p in villagers["places"].values() if p["area"]}
    areas.update(("farm", "home"))
    catalogue = read(ROOT / "config/items_v2.json")["items"]
    items = {value[k] for value in catalogue.values() for k in ("rid", "name")}
    errors = []
    for filename, key in (("board_requests.json", "requests"), ("street_errands.json", "errands")):
        try:
            draft = read(directory / filename)
        except (ValueError, OSError) as exc:
            errors.append(f"{filename} 无法读取：{exc}")
            continue
        if not isinstance(draft, dict) or set(draft) != {"version", key} or type(draft["version"]) is not int or draft["version"] != 1 or not isinstance(draft[key], list) or not draft[key]:
            errors.append(f"{filename} 必须有 version=1 及非空 {key} 数组")
            continue
        ids, npcs = set(), set()
        for index, row in enumerate(draft[key]):
            prefix = f"{filename} 第 {index + 1} 条"
            if not isinstance(row, dict):
                errors.append(f"{prefix} 必须是对象")
                continue
            id_, npc = row.get("id"), row.get("npc")
            if not isinstance(id_, str) or not STABLE_ID.fullmatch(id_) or id_ in ids:
                errors.append(f"{prefix} 的 id 无效或重复：{id_!r}")
            else:
                ids.add(id_)
            if not isinstance(npc, str) or npc not in villagers["people"]:
                errors.append(f"{prefix} 的 npc 不在名册：{npc!r}")
            else:
                npcs.add(npc)
            issues = check_board(row, items) if key == "requests" else check_errand(row, items, places, villagers["shops"], areas)
            errors.extend(f"{prefix}（{id_}）：{issue}" for issue in issues)
        print(f"{filename} 共 {len(draft[key])} 条，涉及 {len(npcs)} 位村民")
    for error in errors:
        print(f"- {error}")
    print(f"验稿{'通过' if not errors else '未通过'}，共 {len(errors)} 项问题。")
    return int(bool(errors))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="检查同一个目录里的告示板委托和街坊小事两张稿表。")
    parser.add_argument("--input", type=Path, required=True, help="稿件所在目录")
    raise SystemExit(report(parser.parse_args().input))
