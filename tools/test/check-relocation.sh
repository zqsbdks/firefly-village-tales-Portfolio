#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
LOG_DIR="${GG_TEST_REPORT_DIR:-.test_runs/relocation}"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/gg-relocation.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/addons/gg_systems" "$STAGE/home" "$STAGE/data" "$STAGE/cache" "$STAGE/state" "$STAGE/runtime" "$LOG_DIR"
chmod 700 "$STAGE/runtime"
cp -R core config examples "$STAGE/addons/gg_systems/"
printf 'config_version=5\n[application]\nconfig/name="Relocation QA"\n' > "$STAGE/project.godot"
printf 'extends SceneTree\nfunc _initialize():\n var failed=0\n var count=0\n' > "$STAGE/check.gd"
for file in core/*.gd; do
  name="${file##*/}"
  printf ' count+=1\n if load("res://addons/gg_systems/core/%s")==null: failed+=1\n' "$name" >> "$STAGE/check.gd"
done
printf ' print("RELOCATION checks=",count," failures=",failed)\n quit(1 if failed else 0)\n' >> "$STAGE/check.gd"
HOME="$STAGE/home" XDG_DATA_HOME="$STAGE/data" XDG_CACHE_HOME="$STAGE/cache" XDG_CONFIG_HOME="$STAGE/home" \
  XDG_STATE_HOME="$STAGE/state" XDG_RUNTIME_DIR="$STAGE/runtime" \
  "$GODOT_BIN" --headless --path "$STAGE" --script res://check.gd 2>&1 | tee "$LOG_DIR/relocation_tests.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|^WARNING:|^Leaked instance:|FAIL:|Parse Error:' "$LOG_DIR/relocation_tests.log"; then exit 1; fi
