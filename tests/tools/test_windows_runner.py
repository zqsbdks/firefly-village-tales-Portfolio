"""运行器互斥、证据保留和失败阶段落盘回归；不启动 Godot。"""
import importlib.util
import itertools
import json
import os
from pathlib import Path
import tempfile
import threading
import time
import stat
import subprocess
import sys
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from unittest.mock import Mock


ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("windows_runner", ROOT / "tools/test/run_windows_tests.py")
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)


class WindowsRunnerTests(unittest.TestCase):
    def setUp(self):
        temporary_root = ROOT / ".test_runs"
        temporary_root.mkdir(exist_ok=True)
        self.folder = tempfile.TemporaryDirectory(dir=temporary_root)
        self.addCleanup(self.folder.cleanup)
        self.root = Path(self.folder.name)

    def bare_runner(self):
        result = runner.Runner.__new__(runner.Runner)
        result.engine = self.root / "engine.exe"
        result.run_dir = self.root
        result.timeout = 600
        result.qa_root = self.root / "userdata"
        result.on_result = None
        result.cancelled = threading.Event()
        result.active = {}
        result.lock = threading.Lock()
        result.environment = lambda stage: {}
        (self.root / "results").mkdir(exist_ok=True)
        (self.root / "logs").mkdir(exist_ok=True)
        return result

    @unittest.skipUnless(os.name == "nt", "互斥使用 Windows 文件锁")
    def test_same_source_lock_rejects_overlap_and_releases_after_failure(self):
        with runner.runner_lock(self.root):
            with self.assertRaisesRegex(RuntimeError, "已有测试运行器"):
                with runner.runner_lock(self.root):
                    self.fail("不应获得第二把锁")
        with self.assertRaises(ValueError):
            with runner.runner_lock(self.root):
                raise ValueError("模拟异常退出")
        with runner.runner_lock(self.root):
            pass

    def test_prune_preserves_evidence_and_unfinished_runs(self):
        finished = self.root / "windows_finished"
        active = self.root / "windows_active"
        missing = self.root / "windows_missing_summary"
        for run in [finished, active, missing]:
            for name in ["project", "workers", "relocation", "fusion_python", "logs", "results", "source_untracked"]:
                (run / name).mkdir(parents=True)
                (run / name / "kept.txt").write_text(name, encoding="utf-8")
            (run / "source_before.json").write_text("{}", encoding="utf-8")
        runner.write_json(finished / "summary.json", {"finished_utc": "2026-11-09"})
        runner.write_json(active / "summary.json", {"started_utc": "2026-11-09"})
        self.assertEqual(runner.prune_runs(self.root), [])
        for name in ["project", "workers", "relocation", "fusion_python"]:
            self.assertFalse((finished / name).exists())
            self.assertTrue((active / name / "kept.txt").exists())
            self.assertTrue((missing / name / "kept.txt").exists())
        for name in ["logs", "results", "source_untracked"]:
            self.assertTrue((finished / name / "kept.txt").exists())
        self.assertTrue((finished / "source_before.json").exists())
        self.assertTrue((finished / "summary.json").exists())

    # 2026-11-12：F 盘被几百份没清掉的冻结副本占满（被强杀、崩溃的运行没有结束标记，旧逻辑永远不清）。
    # 开跑前把 6 小时以前的未结束运行的副本也清掉，6 小时以内的当作还在跑、不碰；日志和结果一律保留。
    def test_prune_removes_old_unfinished_copies_but_not_recent_ones(self):
        old = self.root / "windows_old_killed"
        recent = self.root / "windows_recent_running"
        broken = self.root / "windows_old_broken_summary"
        for run in [old, recent, broken]:
            for name in ["project", "workers", "relocation", "logs", "results"]:
                (run / name).mkdir(parents=True)
                (run / name / "kept.txt").write_text(name, encoding="utf-8")
        runner.write_json(old / "summary.json", {"started_utc": "2026-11-09"})
        runner.write_json(recent / "summary.json", {"started_utc": "2026-11-09"})
        (broken / "summary.json").write_text("{坏了", encoding="utf-8")
        long_ago = time.time() - 7 * 3600
        for run in [old, broken]:
            for path in [run / "summary.json", run]:
                os.utime(path, (long_ago, long_ago))
        self.assertEqual(runner.prune_runs(self.root), [])
        for run in [old, broken]:
            for name in ["project", "workers", "relocation"]:
                self.assertFalse((run / name).exists(), f"{run.name}/{name} 应清掉")
            for name in ["logs", "results"]:
                self.assertTrue((run / name / "kept.txt").exists())
        for name in ["project", "workers", "relocation"]:
            self.assertTrue((recent / name / "kept.txt").exists(), "6 小时以内的未结束运行不能碰")

    def test_cleanup_removes_read_only_files(self):
        target = self.root / "project"
        target.mkdir()
        locked = target / "readonly.txt"
        locked.write_text("x", encoding="utf-8")
        os.chmod(locked, stat.S_IREAD)
        self.assertEqual(runner.cleanup_copies(self.root), [])
        self.assertFalse(target.exists())

    def test_copies_are_removed_even_when_the_run_is_interrupted(self):
        (self.root / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        (self.root / "tests").mkdir()
        suite = self.root / "tests/test_fixture.gd"
        suite.write_text("extends SceneTree\n", encoding="utf-8")
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")

        def fake_run(this, stage, args, project, **options):
            if stage == "cold_import": raise KeyboardInterrupt()
            log = this.run_dir / "logs" / (stage + ".log")
            log.write_text("4.6.3.stable.official\n", encoding="utf-8")
            parsed = runner.inspect_output("4.6.3.stable.official\n", stage)
            return this.record({"stage": stage, "passed": True, "exit_code": 0, "timed_out": False, "launch_error": None,
                                "elapsed_seconds": 0.1, "command": args, "log": str(log), "stop_reason": "completed", **parsed})

        before = set((self.root / ".test_runs").glob("windows_*")) if (self.root / ".test_runs").exists() else set()
        with patch.object(runner.Runner, "run", fake_run), patch.object(runner, "source_identity", return_value={"head": "test"}):
            code = runner.execute_run(SimpleNamespace(jobs=1, timeout=600), self.root, engine, [suite], [suite], ["fixture"])
        self.assertEqual(code, 130)
        created = set((self.root / ".test_runs").glob("windows_*")) - before
        self.assertEqual(len(created), 1)
        run = created.pop()
        for name in ["project", "workers", "relocation"]:
            self.assertFalse((run / name).exists(), f"中断后 {name} 副本应已删除")
        self.assertTrue((run / "summary.json").exists())

    def test_cleanup_failure_keeps_path_and_reason(self):
        (self.root / "project").mkdir()
        with patch.object(runner.shutil, "rmtree", side_effect=PermissionError("locked")):
            errors = runner.cleanup_copies(self.root)
        self.assertEqual(len(errors), 1)
        self.assertIn(str(self.root / "project"), errors[0])
        self.assertIn("locked", errors[0])

    def test_cancelled_and_setup_failed_stages_are_persisted_immediately(self):
        instance = self.bare_runner()
        instance.cancelled.set()
        result = instance.run("suite_cancelled", [], self.root)
        stored = json.loads((self.root / "results/suite_cancelled.json").read_text(encoding="utf-8"))
        self.assertEqual(result, stored)
        self.assertEqual(stored["stop_reason"], "cancelled")
        self.assertIn("started_utc", stored)
        self.assertIn("finished_utc", stored)
        self.assertEqual(stored["timeout_seconds"], 600)
        instance.cancelled.clear()
        with patch.object(instance, "_run", side_effect=OSError("copy failed")):
            result = instance.run("suite_setup", ["--headless"], self.root)
        self.assertEqual(result["stop_reason"], "stage_setup_error")
        self.assertIn("copy failed", result["diagnostics"][0])
        self.assertTrue((self.root / "results/suite_setup.json").exists())
        self.assertFalse(list((self.root / "results").glob("*.tmp")))

    def test_interrupted_stage_is_persisted_before_exception_propagates(self):
        instance = self.bare_runner()
        with patch.object(instance, "_run", side_effect=KeyboardInterrupt):
            with self.assertRaises(KeyboardInterrupt):
                instance.run("suite_interrupted", [], self.root)
        stored = json.loads((self.root / "results/suite_interrupted.json").read_text(encoding="utf-8"))
        self.assertEqual(stored["stop_reason"], "interrupted")
        self.assertFalse(stored["passed"])

    def test_timeout_and_idle_script_error_keep_distinct_stop_reasons(self):
        for label, timeout, body in [("timeout", 1, b""), ("script_error_idle", 600, b"SCRIPT ERROR: fixture\n")]:
            with self.subTest(label=label):
                instance = self.bare_runner()
                instance.timeout = timeout
                process = Mock(pid=123, returncode=None)
                process.wait.side_effect = subprocess.TimeoutExpired("fixture", 1)

                def launch(*args, **kwargs):
                    kwargs["stdout"].write(body)
                    kwargs["stdout"].flush()
                    return process

                def kill(child):
                    self.assertIs(child, process)
                    child.returncode = -9

                with patch.object(runner.subprocess, "Popen", side_effect=launch), \
                        patch.object(instance, "kill_tree", side_effect=kill), \
                        patch.object(runner.time, "monotonic", side_effect=itertools.count()), \
                        patch.object(runner, "SCRIPT_ERROR_IDLE", 0):
                    result = instance.run("suite_" + label, [], self.root, isolate=False)
                self.assertFalse(result["passed"])
                self.assertEqual(result["stop_reason"], label)
                self.assertEqual(result["timed_out"], label == "timeout")
                self.assertEqual(instance.active, {})
                self.assertTrue((self.root / "results" / ("suite_" + label + ".json")).exists())

    # 2026-11-11：素材多了以后冷导入 600 秒不够（main 完整回归卡在冷导入 64% 被杀，一项测试没跑）。
    # 冷导入单独给更长的时限，其余阶段照旧。
    def test_stage_timeout_override_is_enforced_and_recorded(self):
        instance = self.bare_runner()
        instance.timeout = 600
        process = Mock(pid=123, returncode=None)
        process.wait.side_effect = subprocess.TimeoutExpired("fixture", 1)

        def kill(child):
            child.returncode = -9

        with patch.object(runner.subprocess, "Popen", return_value=process),                 patch.object(instance, "kill_tree", side_effect=kill),                 patch.object(runner.time, "monotonic", side_effect=itertools.count()):
            result = instance.run("cold_import", [], self.root, isolate=False, timeout=3)
        self.assertEqual(result["stop_reason"], "timeout")
        self.assertEqual(result["timeout_seconds"], 3)
        stored = json.loads((self.root / "results/cold_import.json").read_text(encoding="utf-8"))
        self.assertEqual(stored["timeout_seconds"], 3)

    @unittest.skipUnless(os.name == "nt", "运行器使用 Windows 文件锁和 KnownFolder")
    def test_cold_import_gets_its_own_longer_timeout(self):
        (self.root / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        (self.root / "tests").mkdir()
        suite = self.root / "tests/test_fixture.gd"
        suite.write_text("extends SceneTree\n", encoding="utf-8")
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")
        self.assertEqual(runner.COLD_IMPORT_TIMEOUT, 1800)
        for label, namespace, expected in [
                ("默认", SimpleNamespace(jobs=1, timeout=600), 1800),
                ("另外指定", SimpleNamespace(jobs=1, timeout=600, import_timeout=2400), 2400),
                ("总时限更长时不缩短", SimpleNamespace(jobs=1, timeout=3000, import_timeout=1800), 3000)]:
            with self.subTest(label=label):
                seen = {}

                def fake_run(this, stage, args, project, **options):
                    seen[stage] = options.get("timeout")
                    log = this.run_dir / "logs" / (stage + ".log")
                    text = "4.6.3.stable.official\n" if stage == "engine_version" else "checks=3\n"
                    log.write_text(text, encoding="utf-8")
                    parsed = runner.inspect_output(text, stage)
                    return this.record({"stage": stage, "passed": True, "exit_code": 0, "timed_out": False,
                                        "launch_error": None, "elapsed_seconds": 0.1, "command": args, "log": str(log),
                                        "stop_reason": "completed", **parsed})

                before = set((self.root / ".test_runs").glob("windows_*")) if (self.root / ".test_runs").exists() else set()
                with patch.object(runner.Runner, "run", fake_run), patch.object(runner, "source_identity", return_value={"head": "test"}):
                    runner.execute_run(namespace, self.root, engine, [suite], [suite], ["fixture"])
                self.assertEqual(seen.get("cold_import"), expected)
                self.assertIsNone(seen.get("suite_fixture"))
                created = set((self.root / ".test_runs").glob("windows_*")) - before
                self.assertEqual(len(created), 1)
                stored = json.loads((created.pop() / "summary.json").read_text(encoding="utf-8"))
                self.assertEqual(stored["import_timeout_seconds"], expected)
                self.assertEqual(stored["timeout_seconds"], namespace.timeout)

    def test_import_timeout_argument_defaults_to_the_longer_limit(self):
        with patch.object(sys, "argv", ["run_windows_tests.py"]):
            parsed = runner.arguments()
        self.assertEqual(parsed.timeout, 600)
        self.assertEqual(parsed.import_timeout, 1800)
        with patch.object(sys, "argv", ["run_windows_tests.py", "--import-timeout", "2400"]):
            self.assertEqual(runner.arguments().import_timeout, 2400)

    def test_first_copy_failure_still_writes_finished_summary_and_manifests(self):
        (self.root / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")
        args = SimpleNamespace(jobs=4, timeout=600)
        suite = self.root / "tests/test_fixture.gd"
        with patch.object(runner.shutil, "copy2", side_effect=OSError("freeze copy failed")), \
                patch.object(runner, "source_identity", return_value={"head": "test"}):
            code = runner.execute_run(args, self.root, engine, [suite], [suite], ["fixture"])
        self.assertEqual(code, 1)
        runs = list((self.root / ".test_runs").glob("windows_*"))
        self.assertEqual(len(runs), 1)
        stored = json.loads((runs[0] / "summary.json").read_text(encoding="utf-8"))
        self.assertEqual(stored["stop_reason"], "preparation_failed")
        self.assertEqual(stored["completed_suites"], 0)
        self.assertEqual(stored["jobs"], 4)
        self.assertEqual(stored["timeout_seconds"], 600)
        self.assertIn("freeze copy failed", stored["error"])
        self.assertIn("finished_utc", stored)
        for name in ["source_before.json", "source_after.json", "frozen_after.json"]:
            self.assertTrue((runs[0] / name).exists())

    def write(self, relative, text="fixture"):
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def art_fixture(self):
        """游戏引用了一部分 art_work/reports，其余是草稿、出图记录、坏图和文档。"""
        self.write("project.godot", "config_version=5\n")
        self.write("core/rule.gd", "extends RefCounted\n")
        self.write("config/balance.json", "{}")
        self.write("examples/example.gd", "extends RefCounted\n")
        self.write("ui/look.gd", 'const ROOT = "res://art_work/used/"\n'
                   '# 注释里提到 art_work/ 和 res://art_work/comment_only/x.png 不算引用\n'
                   'var map = "res://tools/art/map/scene.tscn" # 行尾注释 res://art_work/comment_only/\n'
                   'var hash_in_string = "#res://art_work/hash_string/"\n')
        self.write("tests/test_fixture.gd", 'var s = FileAccess.get_file_as_string("res://reports/stats/改后统计.json")\n')
        self.write("art_work/used/a.png")
        self.write("art_work/used/scene.tscn", '[ext_resource path="res://art_work/shared/b.png"]\n')
        self.write("art_work/used/generation_records.json", '{"raw": "art_work/raw_batch/（原图）"}')
        self.write("art_work/shared/b.png")
        self.write("art_work/shared/other.png")
        self.write("art_work/hash_string/c.png")
        self.write("art_work/raw_batch/x.png")
        self.write("art_work/comment_only/x.png")
        self.write("reports/stats/改后统计.json", "{}")
        self.write("reports/other/bad.png", "not a png")
        self.write("docs/note.md", "res://art_work/raw_batch/")
        self.write("tools/art/map/scene.tscn", '[ext_resource path="res://art_work/map_tiles/t.png"]\n')
        self.write("art_work/map_tiles/t.png")
        self.write("tools/art/pipeline/process.gd", 'const RAW = "res://art_work/pipeline_raw/"\n')
        self.write("art_work/pipeline_raw/p.png")

    def test_non_game_files_are_frozen_only_when_game_references_them(self):
        self.art_fixture()
        kept = set(runner.fingerprint(self.root))
        self.assertEqual({name for name in kept if runner.non_game(name)}, {
            "art_work/used/a.png", "art_work/used/scene.tscn", "art_work/used/generation_records.json",
            "art_work/shared/b.png", "art_work/hash_string/c.png", "art_work/map_tiles/t.png",
            "reports/stats/改后统计.json"})
        self.assertTrue({"ui/look.gd", "tests/test_fixture.gd", "tools/art/map/scene.tscn",
                         "tools/art/pipeline/process.gd", "project.godot"} <= kept)

    def test_background_writes_to_unreferenced_drafts_do_not_count_as_source_changes(self):
        self.art_fixture()
        before = runner.fingerprint(self.root)
        self.write("art_work/raw_batch/new.png", "half")
        self.write("art_work/comment_only/x.png", "changed")
        self.write("art_work/new_batch_20261109/s2_raw/new.png", "half")
        self.write("reports/other/new.png", "half")
        self.write("docs/note.md", "changed")
        self.assertEqual(runner.differences(before, runner.fingerprint(self.root)), {"missing": [], "changed": [], "added": []})
        self.write("art_work/used/new.png")
        self.write("art_work/shared/b.png", "changed")
        with (self.root / "ui/look.gd").open("a", encoding="utf-8") as script:
            script.write("var added = 1\n")
        self.assertEqual(runner.differences(before, runner.fingerprint(self.root)),
                         {"missing": [], "changed": ["art_work/shared/b.png", "ui/look.gd"], "added": ["art_work/used/new.png"]})

    @unittest.skipUnless(os.name == "nt", "运行器使用 Windows 文件锁和 KnownFolder")
    def test_art_saved_while_freezing_does_not_abort_run(self):
        self.art_fixture()
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")
        real_copy = runner.shutil.copy2

        def copy_while_art_arrives(source, destination, *rest, **options):
            self.write("art_work/raw_batch/late.png", "half-written")
            return real_copy(source, destination, *rest, **options)

        suite = self.root / "tests/test_fixture.gd"
        with patch.object(runner.shutil, "copy2", side_effect=copy_while_art_arrives), \
                patch.object(runner, "source_identity", return_value={"head": "test"}):
            runner.execute_run(SimpleNamespace(jobs=1, timeout=600), self.root, engine, [suite], [suite], ["fixture"])
        stored = json.loads(next((self.root / ".test_runs").glob("windows_*/summary.json")).read_text(encoding="utf-8"))
        self.assertNotIn("error", stored)
        self.assertEqual(stored["stop_reason"], "completed")
        self.assertTrue(stored["main_source_unchanged"])
        self.assertEqual(stored["source_changes_during_copy"], {"missing": [], "changed": [], "added": []})
        self.assertGreater(stored["non_game_skipped_files"], 0)
        manifest = json.loads(Path(stored["source_manifest"]).read_text(encoding="utf-8"))
        self.assertFalse(any(name.startswith("art_work/raw_batch/") for name in manifest))

    @unittest.skipUnless(os.name == "nt", "运行器使用 Windows 文件锁和 KnownFolder")
    def test_nested_project_is_reported_before_freezing(self):
        self.art_fixture()
        self.write("tools/art/tool_project/project.godot", "config_version=5\n")
        self.write("tools/art/old_tool/project.godot.停用", "config_version=5\n")
        self.write(".claude/worktrees/other/project.godot", "config_version=5\n")
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")
        suite = self.root / "tests/test_fixture.gd"
        copy = Mock()
        with patch.object(runner.shutil, "copy2", copy), patch.object(runner, "source_identity", return_value={"head": "test"}):
            code = runner.execute_run(SimpleNamespace(jobs=1, timeout=600), self.root, engine, [suite], [suite], ["fixture"])
        self.assertEqual(code, 1)
        copy.assert_not_called()
        run = next((self.root / ".test_runs").glob("windows_*"))
        stored = json.loads((run / "summary.json").read_text(encoding="utf-8"))
        self.assertEqual(stored["stop_reason"], "preparation_failed")
        self.assertEqual(stored["nested_projects"], ["tools/art/tool_project/project.godot"])
        self.assertIn("tools/art/tool_project/project.godot", stored["error"])
        self.assertFalse((run / "results" / "cold_import.json").exists())

    BROKEN_IMPORT_LOG = (
        "[  29% ] reimport | insect_65192095c42b4be44722.png\n"
        "WARNING: read beyond end of data\n"
        "   at: check_error (drivers/png/png_driver_common.cpp:55)\n"
        "[  29% ] reimport | insect_84881a3b78d2132d5123.png\n"
        'ERROR: Condition "!success" is true. Returning: ERR_FILE_CORRUPT\n'
        "   at: png_to_image (drivers/png/png_driver_common.cpp:118)\n"
        "ERROR: Error loading image: 'res://art_work/x/broken.png'.\n"
        "   at: load_image (core/io/image_loader.cpp:100)\n"
        "ERROR: Error importing 'res://art_work/x/broken.png'.\n"
        "   at: _reimport_file (editor/file_system/editor_file_system.cpp:3065)\n"
    )

    def test_cold_import_names_broken_images_and_keeps_other_errors_blocking(self):
        parsed = runner.inspect_output(self.BROKEN_IMPORT_LOG, "cold_import")
        self.assertEqual(parsed["import_failures"], ["res://art_work/x/broken.png"])
        self.assertEqual(parsed["blocking_diagnostics"], [])
        self.assertIn("导入失败", parsed["diagnostics"][0])
        self.assertIn("res://art_work/x/broken.png", parsed["diagnostics"][0])
        nested = ("WARNING: Detected another project.godot at res://tools/art/x. The folder will be ignored.\n"
                  "   at: _should_skip_directory (editor/file_system/editor_file_system.cpp:3469)\n")
        script = "SCRIPT ERROR: Parse Error: Unexpected token\n"
        for extra in (nested, script):
            parsed = runner.inspect_output(self.BROKEN_IMPORT_LOG + extra, "cold_import")
            self.assertEqual(parsed["blocking_diagnostics"], [extra.splitlines()[0]])
        unnamed = runner.inspect_output(self.BROKEN_IMPORT_LOG.split("ERROR: Error loading")[0], "cold_import")
        self.assertEqual(unnamed["import_failures"], [])
        self.assertEqual(len(unnamed["blocking_diagnostics"]), 2)

    @unittest.skipUnless(os.name == "nt", "运行器使用 Windows 文件锁和 KnownFolder")
    def test_broken_image_fails_cold_import_but_suites_still_run(self):
        self.art_fixture()
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")
        suite = self.root / "tests/test_fixture.gd"

        def fake_run(this, stage, args, project, **options):
            log = this.run_dir / "logs" / (stage + ".log")
            text = {"engine_version": "4.6.3.stable.official\n", "cold_import": self.BROKEN_IMPORT_LOG}.get(stage, "checks=3\n")
            log.write_text(text, encoding="utf-8")
            parsed = runner.inspect_output(text, stage)
            result = {"stage": stage, "passed": not parsed["diagnostics"], "exit_code": 0, "timed_out": False,
                      "launch_error": None, "elapsed_seconds": 0.1, "command": args, "log": str(log),
                      "stop_reason": "completed", **parsed}
            return this.record(result)

        with patch.object(runner.Runner, "run", fake_run), patch.object(runner, "source_identity", return_value={"head": "test"}):
            code = runner.execute_run(SimpleNamespace(jobs=1, timeout=600), self.root, engine, [suite], [suite], ["fixture"])
        self.assertEqual(code, 1)
        stored = json.loads(next((self.root / ".test_runs").glob("windows_*/summary.json")).read_text(encoding="utf-8"))
        self.assertEqual(stored["import_failures"], ["res://art_work/x/broken.png"])
        self.assertEqual(stored["failed_stages"], ["cold_import"])
        self.assertEqual(stored["completed_suites"], 1)
        self.assertIn("startup_clear_farm", [stage["stage"] for stage in stored["stages"]])

    def test_hash_cache_skips_unchanged_files_and_rereads_changed_ones(self):
        (self.root / "core").mkdir()
        script = self.root / "core/a.gd"
        script.write_text('var x = "res://art_work/a.png"\n', encoding="utf-8")
        cache = runner.HashCache(self.root / "cache.json")
        first = runner.freeze_selection(self.root, cache)
        with patch.object(Path, "read_bytes", side_effect=AssertionError("没改过的文件不该再读")):
            self.assertEqual(runner.freeze_selection(self.root, cache), first)
        time.sleep(0.01)
        script.write_text('var x = "res://art_work/b.png"\n', encoding="utf-8")
        changed = runner.freeze_selection(self.root, cache)
        self.assertNotEqual(changed[0]["core/a.gd"], first[0]["core/a.gd"])
        self.assertIn("art_work/b.png", changed[1])
        cache.save()
        self.assertEqual(runner.HashCache(self.root / "cache.json").entries, cache.entries)

    def test_sync_tree_copies_only_changes_and_removes_deleted_files(self):
        source, target = self.root / "src", self.root / "cache/project"
        (source / "core").mkdir(parents=True)
        (source / "core/a.gd").write_text("a\n", encoding="utf-8")
        (source / "core/b.png").write_bytes(b"png")
        manifest = self.root / "cache/manifest.json"
        before = runner.fingerprint(source)
        self.assertEqual(runner.sync_tree(source, before, target, manifest)["copied"], 2)
        (target / "core/b.png.import").write_text("generated\n", encoding="utf-8")
        self.assertEqual(runner.sync_tree(source, before, target, manifest)["copied"], 0)
        (source / "core/b.png").unlink()
        (source / "core/a.gd").write_text("a2\n", encoding="utf-8")
        before = runner.fingerprint(source)
        stats = runner.sync_tree(source, before, target, manifest)
        self.assertEqual((stats["copied"], stats["removed"]), (1, 1))
        self.assertFalse((target / "core/b.png").exists())
        self.assertFalse((target / "core/b.png.import").exists(), "删掉的图连同导入生成的 .import 一起删")
        self.assertEqual((target / "core/a.gd").read_text(encoding="utf-8"), "a2\n")

    def test_repair_tree_fixes_tampered_files_and_drops_stray_sources(self):
        source, target = self.root / "src", self.root / "cache/project"
        (source / "core").mkdir(parents=True)
        (source / "core/a.gd").write_text("a\n", encoding="utf-8")
        before = runner.fingerprint(source)
        runner.sync_tree(source, before, target, self.root / "cache/manifest.json")
        (target / "core/a.gd").write_text("tampered\n", encoding="utf-8")
        (target / "core/stray.gd").write_text("old branch\n", encoding="utf-8")
        (target / "core/a.gd.uid").write_text("uid://x\n", encoding="utf-8")
        seen, repaired = runner.repair_tree(source, target, before, runner.HashCache())
        self.assertEqual((seen, repaired), (before, 1))
        self.assertFalse((target / "core/stray.gd").exists())
        self.assertTrue((target / "core/a.gd.uid").exists(), "导入生成的 .uid 留着")

    @unittest.skipUnless(os.name == "nt", "排队使用 Windows 文件锁")
    def test_queue_lock_makes_second_run_wait_until_first_finishes(self):
        cache = self.root / "cache"
        order, ready = [], threading.Event()

        def second():
            ready.wait(5)
            with runner.machine_queue(cache, self.root / "b", poll=0.05) as waited:
                order.append(("second", waited))

        thread = threading.Thread(target=second)
        thread.start()
        with runner.machine_queue(cache, self.root / "a", poll=0.05):
            ready.set()
            time.sleep(0.3)
            order.append(("first", 0))
        thread.join(5)
        self.assertEqual([name for name, _ in order], ["first", "second"])
        self.assertGreater(order[1][1], 0.1)
        self.assertFalse((cache / "queue_owner.json").exists())

    @unittest.skipUnless(os.name == "nt", "排队使用 Windows 文件锁")
    def test_two_slots_run_side_by_side_and_remember_each_source(self):
        cache = self.root / "cache"
        with runner.claim_slot(cache, self.root / "a", 2, poll=0.05) as (wait_a, slot_a):
            with runner.claim_slot(cache, self.root / "b", 2, poll=0.05) as (wait_b, slot_b):
                self.assertLess(wait_b, 0.1, "第二轮不用等第一轮")
                self.assertNotEqual(slot_a, slot_b)
        self.assertEqual(slot_b, self.root / "cache_2")
        with runner.claim_slot(cache, self.root / "b", 2, poll=0.05) as (_w, again):
            self.assertEqual(again, slot_b, "同一工作目录优先回到上次那份")

    @unittest.skipUnless(os.name == "nt", "排队使用 Windows 文件锁")
    def test_cached_runs_reuse_the_persistent_copy(self):
        (self.root / "project.godot").write_text("config_version=5\n", encoding="utf-8")
        (self.root / "tests").mkdir()
        suite = self.root / "tests/test_fixture.gd"
        suite.write_text("extends SceneTree\n", encoding="utf-8")
        engine = self.root / "engine.exe"
        engine.write_bytes(b"fixture")
        cache = self.root.parent / (self.root.name + "_cache")
        self.addCleanup(lambda: runner.shutil.rmtree(cache, ignore_errors=True))

        def fake_run(this, stage, args, project, **options):
            log = this.run_dir / "logs" / (stage + ".log")
            text = "4.6.3.stable.official\n" if stage == "engine_version" else "checks=1\n"
            log.write_text(text, encoding="utf-8")
            parsed = runner.inspect_output(text, stage)
            return this.record({"stage": stage, "passed": True, "exit_code": 0, "timed_out": False, "launch_error": None,
                                "elapsed_seconds": 0.1, "command": args, "log": str(log), "stop_reason": "completed", **parsed})

        args = SimpleNamespace(jobs=1, timeout=600, cache_dir=cache)
        summaries = []
        with patch.object(runner.Runner, "run", fake_run), patch.object(runner, "source_identity", return_value={"head": "test"}):
            for _ in range(2):
                runner.execute_run(args, self.root, engine, [suite], [suite], ["fixture"])
                newest = max((self.root / ".test_runs").glob("windows_*/summary.json"), key=lambda p: p.stat().st_mtime_ns)
                summaries.append(json.loads(newest.read_text(encoding="utf-8")))
                time.sleep(0.02)
        self.assertGreater(summaries[0]["cache_sync"]["copied"], 0)
        self.assertEqual(summaries[1]["cache_sync"]["copied"], 0, "第二轮源码没改，一个文件都不用再复制")
        self.assertTrue(summaries[1]["main_source_unchanged"] and summaries[1]["frozen_source_unchanged"])
        self.assertTrue((cache / "project/project.godot").exists())
        self.assertTrue((cache / "workers/0/project/project.godot").exists())

    def test_only_successful_suite_durations_replace_known_timings(self):
        runner.write_json(self.root / runner.DURATIONS_FILE, {"suite_failed": 42.0})
        runner.record_durations(self.root, [
            {"stage": "suite_failed", "elapsed_seconds": 0.0, "passed": False},
            {"stage": "suite_ok", "elapsed_seconds": 15.0, "passed": True},
        ])
        self.assertEqual(runner.read_durations(self.root), {"suite_failed": 42.0, "suite_ok": 15.0})


if __name__ == "__main__":
    unittest.main()
