"""文本表检查器（路线图 M0-03）：仓库本身通过；漏键、占位符错配、和动作 ID 重名、残留硬编码、中文漂移都能查出来。"""
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


def load_checker():
    spec = importlib.util.spec_from_file_location("check_localization", ROOT / "tools/data/check_localization.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


CHECK = load_checker()

BINDINGS = 'const ACTIONS := [\n\t["interact", "查看互动", "操作", "world"], ["menu", "手账 / 返回", "操作", "global"]]\n'


def entry(zh, en="", ja="", placeholders=None):
    return {"zh": zh, "en": en, "ja": ja, "context": "测试", "source": "测试", "placeholders": placeholders or [],
            "status": {"en": "draft" if en else "missing", "ja": "draft" if ja else "missing"}}


class CheckLocalization(unittest.TestCase):
    def make(self, root: Path, entries: dict, code: str, migrated=None):
        (root / "config/localization").mkdir(parents=True)
        (root / "ui/clear_farm").mkdir(parents=True)
        (root / "runtime").mkdir()
        (root / "core").mkdir()
        index = {"format": 1, "languages": [{"id": "zh"}, {"id": "en"}, {"id": "ja"}], "tables": ["ui.json"],
                 "migrated": migrated or []}
        (root / "config/localization/index.json").write_text(json.dumps(index, ensure_ascii=False), encoding="utf-8")
        (root / "config/localization/ui.json").write_text(json.dumps({"format": 1, "entries": entries}, ensure_ascii=False), encoding="utf-8")
        (root / "ui/clear_farm/input_bindings.gd").write_text(BINDINGS, encoding="utf-8")
        (root / "ui/clear_farm/view.gd").write_text(code, encoding="utf-8")

    def test_repository_tables_pass(self):
        errors, stats = CHECK.run(ROOT)
        self.assertEqual(errors, [])
        self.assertGreater(stats["entries"], 100)
        self.assertGreater(stats["migrated_functions"], 5)

    def test_detects_each_kind_of_problem(self):
        entries = {
            "ui.ok.title": entry("开始", "Start", "はじめる"),
            "ui.bad.args": entry("{item}不能用", "{thing} can't be used", "", ["item"]),
            "ui.bad.input": entry("按 {interact} 说话", "Press to talk", "", []),
            "ui.bad.name": entry("{menu}打开", "", "", ["menu"]),
            "ui.drift.text": entry("旧的说法"),
        }
        code = ('func shown() -> void:\n'
                '\tvar a = Loc.t("ui.ok.title")\n'
                '\tvar b = Loc.t("ui.no.such")\n'
                '\tvar c = Loc.wrap("ui.drift.text", "新的说法")\n'
                '\tvar d = "还写死的中文"\n'
                '\tvar e = Loc.wrap("ui.ok.title", "开始")  # 迁移中的写法不算残留\n'
                '\tvar g = Loc.t("ui.%s.title" % "ok")\n'
                '\tvar h = Loc.t("ui.day.%d" % 3)\n'
                'func other() -> void:\n'
                '\tvar f = "没登记迁移的函数不查"\n')
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.make(root, entries, code, [{"file": "ui/clear_farm/view.gd", "functions": ["shown"]}])
            errors, stats = CHECK.run(root)
        text = "\n".join(errors)
        self.assertIn("漏键", text)
        self.assertIn("ui.no.such", text)
        self.assertNotIn("ui.%s.title", text)  # "ui.%s.title" % 值 对得上 ui.ok.title
        self.assertIn("格式化的键 ui.day.%d 表里一条也对不上", text)
        self.assertIn("en 译文的占位符和简中不一致：ui.bad.args", text)
        self.assertIn("en 译文的占位符和简中不一致：ui.bad.input", text)
        self.assertIn("命名参数和动作 ID 重名：{menu}", text)
        self.assertIn("中文漂移", text)
        self.assertIn("残留硬编码", text)
        self.assertIn("还写死的中文", text)
        self.assertNotIn("没登记迁移的函数不查", text)
        self.assertNotIn("“开始”", text)
        self.assertEqual(stats["untranslated"]["ja"].count("ui.ok.title"), 0)
        self.assertIn("ui.drift.text", stats["untranslated"]["en"])

    def test_strict_counts_missing_translations(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            self.make(root, {"ui.only.zh": entry("只有中文")}, "func shown() -> void:\n\tpass\n")
            self.assertEqual(CHECK.run(root)[0], [])
            strict = CHECK.run(root, strict=True)[0]
        self.assertEqual(len(strict), 2)

    def test_inventory_counts_player_text(self):
        groups = CHECK.inventory(ROOT)
        self.assertGreater(groups["物品"]["strings"], 100)
        self.assertGreater(groups["界面与提示（ui/）"]["dynamic"], 0)
        self.assertNotIn("config/reference_catalog.json", json.dumps(groups, ensure_ascii=False))

    def test_battle_skill_names_translated_in_all_languages(self):
        spec = importlib.util.spec_from_file_location("build_battle_text", ROOT / "tools/data/build_battle_text.py")
        bbt = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(bbt)
        index, entries = CHECK.load_tables(ROOT, [])
        langs = [str(l["id"]) for l in index["languages"]]
        battle_rules = json.loads((ROOT / "config/battle_rules.json").read_text(encoding="utf-8"))
        insect_rules = json.loads((ROOT / "config/insect_rules.json").read_text(encoding="utf-8"))
        skills = list(dict.fromkeys(list(battle_rules["skills"]["SKILLS"]) + list(insect_rules["SKILLS"]) + ["长腿断足"]))
        for name in skills:
            key = "battle.skill.u" + bbt.hexkey(name)
            self.assertIn(key, entries, f"漏登记招名：{name} ({key})")
            self.assertEqual(entries[key].get("zh"), name)
            for lang in langs:
                self.assertTrue(str(entries[key].get(lang, "")).strip(), f"招名缺 {lang} 译文：{name} ({key})")
        body_names = bbt.parse_body_names()
        self.assertGreaterEqual(len(body_names), 20)
        for body_or_sp, mapping in body_names.items():
            for skill_id, zh_name in mapping.items():
                key = bbt.body_key(body_or_sp, skill_id)
                self.assertIn(key, entries, f"漏登记按体形/虫名的招名：{body_or_sp}.{skill_id} ({key})")
                self.assertEqual(entries[key].get("zh"), zh_name)
                for lang in langs:
                    self.assertTrue(str(entries[key].get(lang, "")).strip(), f"按体形/虫名招名缺 {lang} 译文：{body_or_sp}.{skill_id} ({key})")


if __name__ == "__main__":
    unittest.main()
