#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT_BIN="${GODOT_BIN:-godot}"
TEST_TIMEOUT="${GODOT_TEST_TIMEOUT_SECONDS:-600}"
if [[ ! "$TEST_TIMEOUT" =~ ^[1-9][0-9]*$ ]]; then
  echo 'GODOT_TEST_TIMEOUT_SECONDS must be a positive integer.' >&2
  exit 1
fi
TEST_HOME="$(mktemp -d "${TMPDIR:-/tmp}/gg-systems-tests.XXXXXX")"
trap 'rm -rf "$TEST_HOME"' EXIT
export HOME="$TEST_HOME"
export XDG_CONFIG_HOME="$TEST_HOME/config"
export XDG_DATA_HOME="$TEST_HOME/data"
export XDG_CACHE_HOME="$TEST_HOME/cache"
export XDG_STATE_HOME="$TEST_HOME/state"
export XDG_RUNTIME_DIR="$TEST_HOME/runtime"
mkdir -p .test_runs
RUN_REPORTS="$(mktemp -d .test_runs/cli.XXXXXX)"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
source_fingerprint() {
  find core runtime ui examples tests config assets tools -type f \
    \( -name '*.gd' -o -name '*.tscn' -o -name '*.json' -o -name '*.ttc' -o -name '*.py' -o -name '*.sh' -o -name '*.ps1' \) \
    -print0 | sort -z | xargs -0 sha256sum
  sha256sum project.godot clear_farm.tscn
}
source_fingerprint > "$TEST_HOME/source_before.sha256"
# A clean checkout has no imported font/resource cache. Import before tests
# instantiate the playable world.
timeout "${TEST_TIMEOUT}s" "$GODOT_BIN" --headless --path . --editor --quit 2>&1 | tee "$RUN_REPORTS/editor_import.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|^WARNING:|^Leaked instance:' "$RUN_REPORTS/editor_import.log"; then exit 1; fi
declare -A seen_suites=()
while IFS= read -r -d '' test_file; do
  suite="${test_file##*/test_}"
  suite="${suite%.gd}"
  if [[ -n "${seen_suites[$suite]:-}" ]]; then echo "Duplicate test suite: $suite" >&2; exit 1; fi
  seen_suites[$suite]=1
  timeout "${TEST_TIMEOUT}s" "$GODOT_BIN" --headless --path . --script "res://${test_file}" 2>&1 | tee "$RUN_REPORTS/${suite}_tests.log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|^WARNING:|^Leaked instance:|FAIL:|FAILURE' "$RUN_REPORTS/${suite}_tests.log"; then
    echo "Runtime diagnostic detected in ${suite}; rejecting false-positive exit code." >&2
    exit 1
  fi
done < <(find tests -type f -name 'test_*.gd' -print0 | sort -z)
timeout "${TEST_TIMEOUT}s" "$GODOT_BIN" --headless --path . --quit-after 120 2>&1 | tee "$RUN_REPORTS/startup.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|^WARNING:|^Leaked instance:' "$RUN_REPORTS/editor_import.log" "$RUN_REPORTS/startup.log"; then exit 1; fi
# Ordinary headless startup does not emit GDScript's static compiler warnings.
# Keep a separate debug diagnostic pass: retain warnings verbatim for review,
# while still rejecting real engine/script errors (including false exit-zero).
timeout "${TEST_TIMEOUT}s" "$GODOT_BIN" --headless --debug --path . --quit-after 120 2>&1 | tee "$RUN_REPORTS/debug_static_diagnostics.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|^Leaked instance:' "$RUN_REPORTS/debug_static_diagnostics.log"; then exit 1; fi
# Only compiler warnings immediately attributed to a resource reload are allowed
# here. Audio/ObjectDB/runtime warnings must not inherit this narrow exception.
if ! awk '
  /^WARNING:/ {
    if (getline <= 0 || $0 !~ /^[[:space:]]+at: GDScript::reload \(res:\/\/[^[:cntrl:]]+:[0-9]+\)$/) invalid = 1
  }
  END { exit invalid ? 1 : 0 }
' "$RUN_REPORTS/debug_static_diagnostics.log"; then
  echo 'Non-static warning in debug startup; rejecting false-positive exit code.' >&2
  exit 1
fi
debug_warnings="$(grep -c '^WARNING:' "$RUN_REPORTS/debug_static_diagnostics.log" || true)"
printf 'Additional debug startup: %s warning(s); retained in %s, not a zero-static-warning gate.\n' "$debug_warnings" "$RUN_REPORTS/debug_static_diagnostics.log"
GG_TEST_REPORT_DIR="$RUN_REPORTS" bash tools/test/check-relocation.sh
source_fingerprint > "$TEST_HOME/source_after.sha256"
if ! cmp -s "$TEST_HOME/source_before.sha256" "$TEST_HOME/source_after.sha256"; then
  echo 'ERROR: Source files changed during validation; rerun against a stable checkpoint.' >&2
  exit 1
fi
cp "$TEST_HOME/source_after.sha256" "$RUN_REPORTS/validated_sources.sha256"
echo 'All automated suites, clean editor import, and 120-frame headless startup passed.'
