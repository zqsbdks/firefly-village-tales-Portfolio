#!/usr/bin/env python3
"""Package a verified game checkout without local cache/save/editor directories."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import zipfile

EXCLUDE_DIRS = {'.godot', '.git', '.test_runs', 'user_data', '__pycache__', 'export_templates', 'feature_profiles', 'script_templates', 'text_editor_themes'}
EXCLUDE_TOP_PREFIXES = ('farm_natural_terrain_', 'farm_tile_density_comparison_')


def source_files(root):
    for directory, dirs, names in os.walk(root):
        relative = Path(directory).relative_to(root)
        dirs[:] = sorted(name for name in dirs if name not in EXCLUDE_DIRS
                         and (relative / name).as_posix() != 'tools/godot'
                         and not (relative == Path('.') and (name == 'build' or name.startswith(EXCLUDE_TOP_PREFIXES))))
        for name in sorted(names):
            if Path(name).suffix not in {'.pyc', '.tmp', '.bak'} and name != 'SOURCE_MANIFEST.json':
                yield Path(directory) / name

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', required=True)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    output = Path(args.output).resolve()
    if output == root or root in output.parents:
        raise SystemExit('Delivery archive must be outside source directory.')
    paths = sorted(source_files(root))
    hashes = {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}
    if not {'project.godot', 'clear_farm.tscn', 'runtime/game_session.gd', 'README.md'} <= hashes.keys():
        raise SystemExit('Required game files missing.')
    manifest = {'format': 1, 'description': 'Cloud game body source archive; hashes cover archived files, not external test execution.', 'sha256': hashes}
    output.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(output, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for path in paths:
            z.write(path, 'gg_game_cloud/' + path.relative_to(root).as_posix())
        z.writestr('gg_game_cloud/SOURCE_MANIFEST.json', json.dumps(manifest, ensure_ascii=False, indent=2))
    with zipfile.ZipFile(output) as z:
        if z.testzip() is not None:
            raise SystemExit('Archive CRC failure.')
        for relative, expected in hashes.items():
            if hashlib.sha256(z.read('gg_game_cloud/' + relative)).hexdigest() != expected:
                raise SystemExit('Archive mismatch: ' + relative)
    print(json.dumps({'path': str(output), 'files': len(hashes) + 1, 'bytes': output.stat().st_size, 'sha256': hashlib.sha256(output.read_bytes()).hexdigest()}, ensure_ascii=False))

if __name__ == '__main__':
    main()
