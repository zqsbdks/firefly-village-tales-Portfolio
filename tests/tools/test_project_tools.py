"""Regression checks for recursive suite discovery and source archive boundaries."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]


def load_tool(relative):
    path = ROOT / relative
    spec = importlib.util.spec_from_file_location(path.stem, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class ProjectToolsTests(unittest.TestCase):
    def test_nested_suites_include_each_category_but_not_helpers(self):
        runner = load_tool('tools/test/run_windows_tests.py')
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            expected = set()
            for category in ['core', 'session', 'ui', 'clear_farm']:
                path = root / 'tests' / category / f'test_{category}.gd'
                path.parent.mkdir(parents=True)
                path.touch()
                expected.add(path)
            support = root / 'tests/support/helper.gd'
            support.parent.mkdir()
            support.touch()
            self.assertEqual(set(runner.discover_suites(root)), expected)
            (support.parent / 'test_ui.gd').touch()
            with self.assertRaises(ValueError):
                runner.discover_suites(root)

    def test_archive_keeps_sources_and_evidence_excludes_local_outputs(self):
        packager = load_tool('tools/build/package_game.py')
        runner = load_tool('tools/test/run_windows_tests.py')
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            keep = ['project.godot', 'clear_farm.tscn', 'ui/components/activity_canvas.gd',
                    'tests/fixtures/old_save.json', 'docs/PROJECT_STRUCTURE.md',
                    'tools/build/launch-game.ps1', 'tools/build/package_game.py',
                    'reports/accepted/RESULTS.md', 'art_work/batch/generation_records.json']
            omit = ['.test_runs/old/project.godot', '.godot/imported/cache.ctex', '.git/config',
                    'build/game.pck', 'user_data/save.json', 'tools/godot/godot.exe',
                    'tools/__pycache__/cached.pyc', 'farm_natural_terrain_old/project.godot',
                    'farm_tile_density_comparison_old/a.png', 'backup.tmp', 'backup.bak']
            for name in keep + omit:
                path = root / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text('fixture', encoding='utf-8')
            actual = {p.relative_to(root).as_posix() for p in packager.source_files(root)}
            self.assertEqual(actual, set(keep))
            frozen = {p.relative_to(root).as_posix() for p in runner.source_files(root)}
            self.assertEqual(frozen, set(keep))

    def test_repository_has_no_nested_godot_project_and_ignores_evidence_folders(self):
        # 子目录里的 project.godot 会让完整回归的冷导入失败；工具用的小工程要放到仓库外或改名停用。
        runner = load_tool('tools/test/run_windows_tests.py')
        self.assertEqual(runner.nested_projects(ROOT), [])
        for folder in ['docs', 'reports']:
            self.assertTrue((ROOT / folder / '.gdignore').is_file(), folder + '/.gdignore')


if __name__ == '__main__':
    unittest.main()
