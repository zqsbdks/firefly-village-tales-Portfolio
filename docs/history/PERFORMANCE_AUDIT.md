# Performance audit — frozen v6 and pinned v7 runtime

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

**Measured 2026-10-27 UTC; v6 comparisons, limited 336-day diary supplement, and pinned v7 paired timing complete.**

This is a runtime latency audit, not a GUI/FPS acceptance report or a claim that the full game is complete. This audit did not edit production runtime/core files or the frozen checkpoint. It changed isolated `/tmp` prototypes and this report only. The runtime owner subsequently performed the approved manual v7 port; its pinned pre/post versions are measured below.

## Principal findings

1. **Natural aged-state actions are visibly expensive.** Day 57 animal collection takes **369 ms p50 / 451 ms p95** before UI refresh; its command + `view()` path takes **423 / 532 ms** in a separate alternating-order sample. Talk grows from **22 / 33 ms** fresh to **113 / 155 ms** on day 57.
2. **Average frame time conceals regular hitches.** The runtime part of the actual world controller's 60 Hz service branch has day-57 p50 **0.526 ms**, but the 10-real-second clock boundaries produce **12 hitches in 7,200 virtual frames**, p99.9 **156 ms**, maximum **167 ms**. This excludes drawing and HUD work.
3. **Repeated progression validation, not tiny scalar configuration work, dominates aged observation actions.** One day-57 animal collection invokes **9 checkpoint rebuilds, 9 full-view validations, and 714 progression event applications**. Its observation planner is 67% of instrumented total time.
4. **Load rebuilds the same domains twice.** In the instrumented day-57 load, these two calls account for 63.5% of total time. The already validated candidate can potentially be reused without removing validation.

## Scope, provenance, and method

- Frozen source: `/workspace/shared/gg_game_checkpoints/v6_gui_20261027_2152`.
- Baseline copy: `/tmp/gg-perf-v6-elj8rlp7`; `core/`, `runtime/`, and `config/` were copied and **all 57 copied files matched SHA-256 before and after baseline runs**. No original source file changed.
- Engine: `/usr/local/bin/godot`, **4.6.3.stable.official.7d41c59c4**, headless, Linux x86_64. Shared cloud host; CPU model/quota unavailable. Timings are environment-specific, not a prediction of a user's desktop.
- Every process uses a random-nonce, separate HOME and all XDG data/config/cache/state/runtime paths. No user-local save, GUI, CUA, aggregate importer, or known-bad UI test was used.
- “Fresh” means fresh game state in a warmed engine/script/config cache, not full application cold startup. Initial parsing/import, font/assets and GUI startup are excluded.
- Timer: `Time.get_ticks_usec()`, wall-clock, synchronous service boundaries. Forty measured reset-state samples after two uncounted warmups for each service; 100 for new-game; 2,000 for warm read paths; 7,200 frames at `delta=1/60` (120 virtual seconds); 1,000 for configuration microbenchmarks. Percentiles use nearest rank. p95 at n=40 is descriptive; p99 equals the maximum and is not a statistically strong tail estimate.
- Setup loads, approach-to-NPC positioning, and fixture preparation are **outside** command timers. Every expected action is checked for success; failures are not silently counted as fast operations. Fresh harvest fixture was grown by four genuine water/sleep cycles, not injected mature state.
- Fresh saved fixture: 13,824 bytes, day 1, no animals/trees/diary pages. Day-57 input: a **sealed copy** from the independent natural journey, 72,945 bytes, 729 completed host commands, 8 naturally purchased animals, 1 tree, 56 closed diary pages, 39 diary days in checkpoint, 22 tail events, 64 command receipts. The live journey was never modified or paused.
- Day-57 save SHA-256: `b9c756966f6eda8a332e0b0d44ba0a03c9f7e68ad9798738d8be7c2710254132`.
- Exact configuration fingerprint in both the frozen runtime and saved envelope: `5a9612f65671f529acb52cb97223f5e3dbbeb8c65915d6334ad63dd4916a6043`. Full `load_game` succeeds without relaxing any validation. The save-producing bridge predates a header-type hardening change; the configuration/schema are identical and the hardened frozen loader was used for **both** fresh and aged measurements.

## Service latency (milliseconds)

| Operation | n | p50 | p95 | Maximum |
|---|---:|---:|---:|---:|
| new_game | 100 | 18.418 | 24.744 | 28.293 |
| talk | 40 | 22.032 | 33.182 | 38.282 |
| till | 40 | 27.279 | 40.982 | 124.566 |
| sow | 40 | 28.713 | 39.760 | 40.509 |
| tree_plant | 40 | 22.082 | 32.491 | 33.364 |
| harvest (natural day 5) | 40 | 62.143 | 85.273 | 89.222 |
| buy | 40 | 22.335 | 31.581 | 33.964 |
| sleep + autosave | 40 | 39.776 | 51.631 | 57.322 |
| talk, day 57 | 40 | 113.489 | 154.550 | 162.707 |
| animal_care, day 57 | 40 | 305.751 | 413.928 | 432.063 |
| animal_collect, day 57 | 40 | 369.364 | 451.428 | 481.886 |
| buy, day 57 | 40 | 106.107 | 143.639 | 156.701 |
| sleep + autosave, day 57 | 40 | 337.542 | 403.902 | 458.935 |

| Read/persistence service | Fresh p50 / p95 (ms) | Day 57 p50 / p95 (ms) |
|---|---:|---:|
| Load | 34.364 / 36.560 | 122.221 / 148.816 |
| Cold view | 14.369 / 15.683 | 48.198 / 63.176 |
| Warm view | 0.448 / 0.729 | 0.835 / 0.991 |
| Live character projection | 0.350 / 0.578 | 0.523 / 0.605 |
| Buy quotation | 24.456 / 27.306 | 101.021 / 124.575 |
| 10-second clock tick | 20.678 / 22.422 | 89.544 / 102.750 |
| Save, no pending fraction | 11.826 / 12.601 | 43.905 / 50.994 |
| Save, 1.5 seconds pending | 21.137 / 26.757 | 92.472 / 107.383 |
| All-domain reconstruction/validation | 9.909 / 14.506 | 38.362 / 46.179 |
| Progression inspect only | 1.810 / 2.539 | 30.347 / 40.999 |
| Ledger serialization | 1.118 / 1.515 | 5.174 / 7.681 |
| Ledger JSON restore | 4.089 / 6.193 | 15.716 / 23.230 |

A separate 30-sample alternating-order command-then-view run (same loaded fixtures; prior view warmed) measured:

| Combined runtime interaction | p50 ms | p95 ms |
|---|---:|---:|
| Fresh talk + view | 39.872 | 54.744 |
| Day-57 talk + view | 154.847 | 232.306 |
| Fresh till + view | 40.367 | 59.340 |
| Day-57 animal collection + view | 422.964 | 531.673 |

The combined measurement is actual elapsed time, not the sum of two separately measured percentiles.

## 60 Hz service path and clock-boundary hitches

The measured branch mirrors `ui/game_world.gd:88–91`: call `advance_time(delta)`; when ledger identity changes call `view()`, otherwise call `live_characters()`. It does **not** instantiate any GUI. Rendering, movement, HUD formatting, and drawing are excluded.

| Runtime service stream | p50 ms | p95 ms | p99 ms | p99.9 ms | Max ms | Frames >16.667 ms |
|---|---:|---:|---:|---:|---:|---:|
| Fresh advance_time alone | 0.003 | 0.005 | 0.021 | 16.860 | 22.823 | 8 / 7,200 |
| Fresh actual runtime UI branch | 0.364 | 0.574 | 0.969 | 29.583 | 39.337 | 12 / 7,200 |
| Day-57 advance_time alone | 0.004 | 0.005 | 0.020 | 89.396 | 99.852 | 12 / 7,200 |
| Day-57 actual runtime UI branch | 0.526 | 0.678 | 1.502 | 156.183 | 166.867 | 12 / 7,200 |

The p99 looks excellent because one boundary occurs only every 600 frames. The maximum and boundary-specific latency are therefore essential acceptance metrics. Virtual delta stepping is not a wall-paced or rendered FPS measurement.

## Instrumented attribution

A **separate copy**, `/tmp/gg-perf-instrumented-1mkivcui`, wraps selected methods with entry/exit timers; it does not change algorithms, checks, snapshots, or outputs. Ten reset-state samples per operation. Times below are **inclusive** and overlap; never add nested rows. Instrumented absolute timings are not directly interchangeable with baseline timings under shared-host load.

| Operation | Instrumented mean | Significant inclusive work |
|---|---:|---|
| Day-57 collect | 332.5 ms | observation planner 222.9 ms (67%); 9 rebuilds 197.1 ms; 9 valid_view calls 105.8 ms; 714 apply_event calls 70.7 ms |
| Day-57 sleep | 343.6 ms | progression sleep plan 182.2 ms (53%); 7 rebuilds; 551 apply_event calls; save write path 38.0 ms |
| Day-57 talk | 108.0 ms | ledger commit 36.0 ms; domains 33.9 ms, including inspect 26.5 ms; ledger restore 14.2 ms |
| Day-57 load | 115.7 ms | **two** domains calls 73.5 ms (63.5%); two progression inspections 56.3 ms |
| Day-57 cold view | 53.4 ms | domains 43.1 ms (80.7%); progression inspect 33.5 ms |
| Day-57 clock tick | 72.3 ms | domains 38.6 ms (53.4%); ledger restore 14.8 ms |
| Day-57 quote | 105.1 ms | domains 44.0 ms; candidate commit 28.4 ms; ledger restore 18.6 ms |

Code-derived explanation, not an extrapolated benchmark:

- `runtime/game_session.gd:38–79`: every command/cold view reconstructs all domains and inspects progression, including unchanged progression during ordinary clock ticks.
- `core/progression_checkpoint.gd:193–198`: for **every archived page**, `valid_view` deep-copies the **whole diary** into a temporary base; `ProgressionDomain.apply_event` deep-copies the current view again. The page selection itself uses only that day's entries. This archive-validation section grows with the product of page count and diary size.
- `runtime/game_progression.gd:208–232`: three observation events (XP, catalog, diary) are planned and adopted separately; adoption recomputes planning, and the final wrapped snapshot is fully reloaded again. This preserves safety but multiplies whole-history work.
- `runtime/game_session.gd:522–531`: load builds `validated_domains`, performs read-only history checks, then builds the same domains a second time.
- `runtime/game_session.gd:456–468`: even zero-elapsed saves clone/restore the ledger through JSON; fractional saves additionally rebuild every domain. Disk write speed alone does not explain the latency.

`Config.fingerprint()` baseline p50/p95 is **1.388 / 2.092 ms**; `Config.progression()` **0.302 / 0.489 ms**. Caching small scalar/config construction may help, but it is not the main explanation of 300–900 ms aged actions.

## Prioritized recommendations and invariants

1. **Preserve exact archive validation while eliminating unrelated full-diary copies per page.** Validate every entry and page; feed `close_diary` only the already validated entries for the page's day. Do not delete player diary content or skip page checks.
2. **Reuse validated, unchanged progression projections on trusted runtime paths.** Key by exact canonical snapshot content plus current config/save identity, bound cache size, return defensive copies. A mutable-object identity or day number alone is insufficient. Every untrusted load must still perform full validation.
3. **Reuse the already validated domain candidate inside a single load.** Keep all later history/stamina/activity checks and publish only after success; failed loading must retain the old live session/activity.
4. **Then reduce repeated planner/adopter passes and ledger JSON cloning**, only with explicit immutable candidate provenance/atomicity proofs and byte-equivalence tests. Do not simply drop validation to obtain smaller timings.
5. Keep archive-size growth in performance acceptance: fresh + realistic day57/day85/later checkpoints; p95 action-plus-refresh, p99.9 clock branch/max tick, full load, fractional save. A warm-view-only benchmark or inflated check count is not an adequate substitute.

Parent authorized an isolated-copy prototype after the baseline. The dated sections below preserve the progression from prototype to approved owner port. The independent full-system 336-day journey remains separately owned; the limited diary supplement in this report is not its terminal acceptance.

## Reproduction and evidence

All scripts and raw microsecond samples remain in `/tmp`, as authorized. Run serially to avoid self-contention:

```sh
p=/tmp/gg-perf-v6-elj8rlp7
home=$(mktemp -d /tmp/gg-perf-home.XXXXXXXX)
mkdir -p "$home"/{data,config,cache,state,runtime}
set -o pipefail
timeout 600 env HOME="$home" \
  XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" \
  XDG_CACHE_HOME="$home/cache" XDG_STATE_HOME="$home/state" \
  XDG_RUNTIME_DIR="$home/runtime" GODOT_SILENCE_ROOT_WARNING=1 \
  /usr/local/bin/godot --headless --path "$p" --script res://benchmark.gd \
  2>&1 | tee "$p/artifacts/baseline-rerun.log"
# Additional real interaction: substitute res://composite.gd.
# Day85 scaling: substitute res://day85_benchmark.gd.
# Instrumented attribution: same isolated env, --path /tmp/gg-perf-instrumented-1mkivcui
# and --script res://profile.gd (never substitute this for baseline timing).
```

Artifacts:

- Baseline executable probe: `/tmp/gg-perf-v6-elj8rlp7/benchmark.gd`.
- Raw baseline: `artifacts/baseline_samples.json`; human-readable percentiles: `artifacts/baseline.log`. Baseline duration 152.65 seconds, successful exit, no script errors.
- Composite interactions: `composite.gd`, `artifacts/composite_samples.json`, `artifacts/composite.log`.
- Attribution: `/tmp/gg-perf-instrumented-1mkivcui/artifacts/profile.json`, `profile.log`, and `instrumentation_manifest.json`.
- Source manifest: `/tmp/gg-perf-v6-elj8rlp7/source_manifest.json` (57 files); SHA-256 `da7bccbac1af175ffa2a5219dcf8daa0d7c1235f170346b1d58b86042569b3cb`.
- Baseline probe SHA-256: `5e39fbec66c66e1922f9aad447b8ef91de070b180ba80bd0275db4cce660fe0f`.
- Raw baseline SHA-256: `aa13462fc948d58c52880217a10a6bc69a8ed8ecde693b5de52b65e815482370`.
- Frozen Session SHA-256: `a057a42e3ea410c730b0e239551016470c116c02580df15d9182afe76ae5e7b0`.
- Frozen Config SHA-256: `44e1d6139d2c3b42338337ac7535d343bd66cd570fdd1cf548740b749eed402a`.
- Frozen ProgressionCheckpoint SHA-256: `1a69434e034ec7f197f0905385b8e45f1a831c740cffc14d630525c6d6f6323f`.


## Isolated prototype update — 2026-10-27 22:19 UTC

### Natural day-85 baseline and first prototype

The independent journey supplied a sealed day-85 input (93,446 bytes, 84 closed days, six trees/eight animals, 1,227 completed host commands), SHA-256 `7fa9c5988cf34aaecb1b2fcf2926c23042c1a006a6390d3c44231991520da698`. Configuration is exactly the same. **Its progression tail contains 30 events**, versus day57's 22: collection crosses a checkpoint-compaction boundary, so cross-day action ratios are representative workload comparisons, not an isolated experiment holding all content/tail variables fixed.

Prototype 1 at `/tmp/gg-perf-prototype-ko6og9a8` contains only: per-day diary page projection, one-entry exact-content/config/save-identity inspection reuse on trusted paths, and reuse of the already validated domain candidate within load. Patch: `prototype.patch`; it has **not been applied to main**.

| Day85 service | Baseline p50 / p95 ms | Prototype 1 p50 / p95 ms |
|---|---:|---:|
| talk | 202.987 / 240.144 | 129.080 / 140.860 |
| animal_care | 652.827 / 743.676 | 364.709 / 401.483 |
| animal_collect | 909.845 / 1037.862 | 424.514 / 475.086 |
| sleep | 701.305 / 784.492 | 410.505 / 460.591 |
| load | 229.676 / 264.411 | 101.914 / 118.308 |
| view_cold | 106.338 / 128.060 | 28.542 / 35.768 |
| save_fractional | 141.254 / 161.176 | 74.411 / 91.562 |
| clock_tick_10s | 141.948 / 170.378 | 66.482 / 77.928 |

The day85 7,200-frame service branch p99.9/max improves from **233.932 / 304.081 ms** to **76.119 / 98.984 ms**. This is meaningful but **not a 60 FPS acceptance pass**: all 12 clock boundaries still exceed 16.667 ms. Fresh-state tick hitches remain around 29 ms p99.9. Separate runs have shared-host variation; the later same-process rotating-order comparison below supersedes this preliminary comparison for paired effect estimates.

### Correctness evidence for prototype 1

- All 11 focused source suites pass without script errors: progression domain, progression checkpoint, progression bridge, game progression session, game session, time recovery, trade quotation/malformed headers, mutation, farm life, village session, and Variant boundaries. This is scoped regression coverage, **not** the full aggregate or GUI acceptance.
- A 211-entry integration trace is **byte-identical** between the baseline and prototype. Inputs are identical fresh/day5/day57/day85 saves. It compares action results, ledger/view hashes, save-file bytes, receipt replay immutability, three-day aged care/collection/feed/sleep continuations, fractional clock save/reload, failed transactions/autosaves, and invalid external loads while preserving the active fishing object. Trace SHA-256: `3b687b271f8c5d2db67947b321223190737c0087b30ce732f7942bf985aaaeec`.
- Instrumented cache-contract checks confirm every external load/reload performs one full progression inspection, even when bytes equal the cache; unchanged trusted clock/view projections reuse it; altered config, snapshot bytes, unsupported Variant values, and save identity cannot reuse it; returned projections are defensive copies; cache holds only one key/result; failed loads retain live ledger and active activity.
- Logs/results: prototype `artifacts/test_*.log`, `artifacts/equivalence_results.json`, and `/tmp/gg-perf-cache-contract-ekwawek3/artifacts/cache_contract.json`.
- No save schema/config fingerprint changed. No diary content was removed; every page is still validated. No candidate ledger/resource validation, atomic save verification, replay identity, or error recovery was disabled.

At this preliminary stage, a second isolated variant was prepared to memoize **exact already-validated internal checkpoint candidates** between plan and adopt. Full direct/untrusted rebuild/load remains mandatory. Its subsequently completed tests and rotating-order comparison follow below.

The natural day113 snapshot has now arrived (108,357 bytes; SHA-256 `c895e28353b51fa7ea62617e3b3922d2d9d4b84fd8800d4bf733f566ece11461`, 112 settled days/1,787 host commands, tail14), and has been copied/hash-verified for the comparison. The natural 336-day terminal fixture is **not yet available** and is not claimed as covered.


## Variant 2 handoff and rotating-order comparison — 22:33 UTC

**Recommendation:** the isolated variant 2 is ready for the source owner's careful manual port and current-v7 regression, not a blind v6 patch application or a claim of completed GUI performance acceptance. Parent authorized that handoff. Main code was not changed by this audit.

### Fairer matched comparison

`/tmp/gg-perf-paired-bl4du8wt/paired.gd` loads baseline, prototype 1, and prototype 2 as separate relative-code trees in **one Godot process**, using identical immutable input saves/configuration. Order rotates among the three variants. Each operation/fixture has two discarded warmups and **30 measured trials**; 600 matched trial rows total. Setup load and prior view are outside action timers. Each trial compares result, ledger, view and (where applicable) saved-byte hashes, with **no differences**. This is stronger evidence than comparing differently loaded hosts/runs. It is still shared-host wall time, not a desktop SLA.

Values below are **p50 / p95 milliseconds**. Ratio is the median of each matched trial's variant2/baseline ratio, not a ratio of unrelated averages.

| Fixture | Operation | Baseline | Prototype 1 | Prototype 2 | Median V2/base |
|---|---|---:|---:|---:|---:|
| fresh | load | 25.433/36.429 | 16.337/24.700 | 16.520/24.844 | 0.662 |
| fresh | talk_plus_view | 32.855/38.260 | 30.963/46.487 | 30.892/44.147 | 0.931 |
| fresh | till_plus_view | 37.631/55.044 | 36.925/52.644 | 36.527/51.928 | 0.966 |
| fresh | tick_plus_view | 23.558/30.802 | 20.901/24.919 | 21.313/27.850 | 0.907 |
| fresh | save_fractional | 17.324/26.430 | 16.460/24.228 | 15.702/24.048 | 0.924 |
| day57 | load | 97.222/117.324 | 56.911/72.695 | 57.067/76.516 | 0.586 |
| day57 | talk_plus_view | 146.530/220.460 | 96.232/140.059 | 94.152/126.283 | 0.634 |
| day57 | collect_plus_view | 385.497/479.554 | 268.163/344.123 | 250.116/321.962 | 0.610 |
| day57 | tick_plus_view | 116.813/158.922 | 61.665/83.552 | 58.728/82.969 | 0.506 |
| day57 | save_fractional | 76.155/103.961 | 50.968/70.939 | 50.444/67.841 | 0.649 |
| day85 | load | 181.265/271.173 | 93.195/131.250 | 86.111/125.833 | 0.468 |
| day85 | talk_plus_view | 265.185/334.806 | 131.703/164.413 | 127.703/182.345 | 0.484 |
| day85 | collect_plus_view | 780.333/957.613 | 374.660/450.976 | 351.498/439.050 | 0.451 |
| day85 | tick_plus_view | 220.676/300.260 | 82.788/116.230 | 79.979/109.550 | 0.369 |
| day85 | save_fractional | 112.320/156.675 | 55.718/86.650 | 55.932/86.099 | 0.506 |
| day113 | load | 291.405/337.269 | 91.979/104.064 | 93.261/112.525 | 0.316 |
| day113 | talk_plus_view | 405.657/480.059 | 146.240/174.963 | 146.476/179.976 | 0.363 |
| day113 | collect_plus_view | 1381.930/1609.476 | 505.224/652.130 | 440.099/547.990 | 0.320 |
| day113 | tick_plus_view | 332.514/398.279 | 86.676/123.412 | 85.113/129.083 | 0.256 |
| day113 | save_fractional | 179.698/247.980 | 66.560/98.281 | 65.109/96.287 | 0.360 |

The extra internal-plan memoization gives a further improvement for progression-heavy actions (e.g. day113 collect+view median 505 → 440 ms after the first prototype's larger improvement). Most non-progression operations remain similar between prototypes 1 and 2, as expected. Fresh workloads show only small/no consistent gains; fresh talk's p95 is noisier/worse in this sample. **Neither variant meets a 16.7 ms frame budget** on clock boundaries.

All natural day57/day85/day113 benchmark fixtures contain **zero captured insects**. Large-roster `actor_visuals`/GUI refresh cost is therefore **unmeasured** and cannot explain these already-observed runtime hitches. No GUI/roster optimization is claimed.

### Exact patch/source conditions

- Variant2 root: `/tmp/gg-perf-prototype2-k2spor4h`.
- Patch: `prototype2.patch`, SHA-256 `92d054d962c0d2c939ece293ddda5d18f40d061aa9e413adb9528dbf94018920`.
- Candidate `runtime/game_session.gd`: `fb35104edaa81ba6513d8c400eb04aec95cc4859abc266c6e0be5a5ddf282a6d`.
- Candidate `core/progression_checkpoint.gd`: `0cdf70170d397fb8a795bacc09ef39760abafc3b331c821998cf94fc65dfd7c6`.
- CP base: `1a69434e034ec7f197f0905385b8e45f1a831c740cffc14d630525c6d6f6323f`; this matched current main when checked at 22:26 UTC.
- Session base: `a057a42e3ea410c730b0e239551016470c116c02580df15d9182afe76ae5e7b0`; **not** current v7 Session `139b2730e1d5cb45f8e819f3896e7b7d88db7b23151f095c9a102daaaaebd221`.
- Current/frozen `game_progression.gd` remained `1589898524b62bd81a07be5f88815fe82a67f64106deb29b3c0a5b465bad4b68`.
- Do not replace current v7 Config or Session wholesale. Preserve survival, calendar, held-elapsed, stamina, `last_day_end`, history, activity and final-publication gates. Recheck source hashes before any port.

### Cache contract and lifetime review

1. **Session projection cache:** private per Session, exactly one `{key,result}` entry. Key includes configured bridge hash, expected save identity and the full exact canonical snapshot string. `_json_safe` runs before encoding, preventing unsupported Variant aliases. Hits return deep copies. `load_game` supplies a nonempty candidate identity and **always calls the complete inspector**, even for identical bytes. Calendar/unreleased-state/diary-day and all other domain gates still run. A failed full-game load may learn a valid pure progression projection, but cannot publish resources, state, or activity; future reuse still requires identical content/config/identity.
2. **Checkpoint candidate cache:** private per Checkpoint object, exactly one `{key,result}` entry, nonserialized. Shape, JSON-safe types, config/save identity, epoch/window/version, counters and size are checked before any hit. Key is the entire exact encoded candidate (including checkpoint, digest, tail, facts, cost and reward). Only internal `plan_sequenced` and `prepare_checkpoint` opt into `rebuild(..., true)`. Public/default `rebuild(s)` and `load_v2_snapshot` **always fully rebuild**. Cached results are deep copies; altered input misses; failures never populate a valid cache.
3. No request, diary, catalog, quest or player content is removed. No save version/config change. No unchecked public candidate-adoption API. The event still gets recomputed by adoption; only revalidating the identical already-validated candidate is reused.
4. Memory tradeoff: one encoded snapshot plus one full projection per relevant object, not an unbounded history of keys. Runtime work remains proportional to saved content and existing snapshot limits. This does not make the whole game constant-space or promise infinite-history latency.

### Additional evidence and remaining gates

- Variant2 passes the same 11 focused suites, plus the supplementary **checkpoint transaction-host suite** (replay/receipt/checkpoint/atomic integration); no failures or engine errors. Logs remain in its `artifacts/` directory.
- Variant2 produces the same exact 211-entry integration trace hash as baseline and prototype1: `3b687b271f8c5d2db67947b321223190737c0087b30ce732f7942bf985aaaeec`.
- Explicit internal cache contract: `/tmp/gg-perf-cache2-contract-svfjavic/artifacts/cache2_contract.json` proves full default/external rebuilds, exact internal reuse, defensive copies, changed-tail/checkpoint/config rejection, and one-entry storage.
- Independent review by the regression agent passes hot-cache alias mutation, exact warm hit versus forced inspector counts, wrong-type alias rejection, foreign identity, deliberately poisoned private memo bypass on external loads, live-generation conflict, recomputed-digest invalid diary/page rejection, failed load preserving active fishing, and new-game identity separation. Evidence: `/tmp/gg-perf-cache-independent-probe.gd`, `.log`, independent copy `/tmp/gg-perf-independent-audit.XtLklj`. One initial probe incorrectly attempted forbidden live generation replacement; it was corrected to assert that conflict and test restoration through a fresh loader. No product defect was found.
- Raw matched measurements: `/tmp/gg-perf-paired-bl4du8wt/artifacts/paired_samples.json`; summary: `paired_summary.json`; successful log: `paired.log`.
- The v7 port and its pinned measurements are reported separately below. GUI acceptance, large insect collections, and the parent's full multisystem endurance replacement remain outside this isolated v6 result.

### Approved 336-day supplement — completed to day 337

`/tmp/gg-perf-paired-bl4du8wt/diary_336.gd` is a **separate coupled natural diary stress route**, not a duplicate full-systems journey. Both baseline and prototype2 start from the same genuine fresh save, sell the granted peach sapling, buy one chicken, then perform actual supported daily care/sleep actions. No resources, dates, diary entries or configuration are injected. Every action result/ledger and every sleep's autosave bytes must match; monthly checkpoints additionally compare saved bytes/views and fully reload both branches. The stop condition was day337 after 336 naturally settled days, or the first divergence. It reached day337 with **no divergence**, after 1,007.453 seconds of wall time.

This specifically exercises archive growth, exact candidate reuse, replay-window/checkpoint cycling and repeated full loads. It does **not** cover adequate animal feeding, all farm systems, economy balance, paid full-bag interactions or the parent's original multisystem 336-day journey. Log: `artifacts/diary336.log`; checkpoint saves and `diary336_results.json` remain in the same directory. This supplement did not hold the already authorized v7 handoff.

- All **674 action comparisons**, each sleep autosave, and **12 monthly saved-state/view/full-reload checkpoints** matched exactly.
- Final saved files `diary_day337_baseline.json` and `diary_day337_prototype.json` are both 118,418 bytes, SHA-256 `93918ea24a9878af263781c6a174e876d5bb9703f7a2057209616ddd08c9ed79`. The final state contains 336 closed pages/diary days, bounded 64-entry receipt windows, and one tail event.
- Results `diary336_results.json`: `failed=false`; SHA-256 `9d7ce7bdb2958e658d58ec62f349b9df63aed1b3f3df998b305d599783154cc1`. Log ends `DIARY_336_COMPLETE`.
- Remaining latency is important: the final single care/sleep observations were baseline **2,637.500 / 3,119.052 ms**, prototype2 **782.096 / 933.632 ms**. These are single observations, not percentiles. The optimization reduces growth cost but does not make archived-state commands constant-time or fast enough for frame-budget acceptance.


## Owner-ported v7: direct matched timing — completed 22:53 UTC

The runtime owner manually ported the approved changes while retaining the v7 survival/calendar, effective held-elapsed sleep handling, `last_day_end` checks, and atomic publication gates. The owner separately reported all 14 focused suites passing and a 302-entry pre/post trace identical, including survival failure/report/recovery. This audit does not substitute the earlier v6 timing for a v7 measurement: the following experiment directly runs both pinned v7 versions.

### Pinned inputs and method

- Root: `/tmp/gg-perf-v7-paired-wgmrwlp_`; source trees `baseline/` and `optimized/`, probe `v7_paired.gd`.
- Baseline Session: `139b2730e1d5cb45f8e819f3896e7b7d88db7b23151f095c9a102daaaaebd221`; optimized Session: `54770390409b900c7897211fca819d7864e5618f51fe9818159525aa582714a0`.
- Both Config files: `c0d947f835e856941f8e16cfe7cc3f382439cd5957c8c2ae891c4c52ff426f11`; all configuration bytes match. Runtime/save fingerprint: `d77d9a7223dc7b0e14393a1b8097e57314daad4b3c688c53df9107fcbad2173a`. Optimized CP is the exact variant2 hash recorded above.
- Fixture `day33_synthetic.json`, 71,870 bytes, SHA-256 `638b3eff54203e370adfd238fbb4b59d958a4eacbc362c2efbab66028c434786`. It has two animals, 31 closed pages and 14 tail events, plus a persisted four-second clock remainder. **This is a synthetic initial-money/food fixture followed by 32 actual settled days, not natural economy evidence.**
- One process, alternating variant order, two warmups then **40 reset-state measurements per operation**, with setup load/view/NPC approach outside timing. Exact result, ledger, full view and applicable save/autosave bytes compared on every trial; **240 measured paired rows, zero differences/failures**. Fractional save and sleep retain the original persisted fraction.
- Then 3,600 interleaved 60 Hz runtime branches per variant (60 virtual seconds), alternating order each frame. `advance_time(1/60)` is followed by full `view()` only if the ledger changed, otherwise `live_characters()`. All six clock-boundary ledgers/views match. GUI rendering and HUD widget work remain excluded.

### Results

Values are **p50 / p95 milliseconds**; ratio is the median paired optimized/baseline ratio.

| Operation | Pre-port v7 | Optimized v7 | Median ratio |
|---|---:|---:|---:|
| load | 97.604 / 108.743 | 63.154 / 71.303 | 0.651 |
| talk + view | 148.818 / 174.808 | 114.779 / 139.042 | 0.771 |
| animal collect + view | 329.990 / 371.371 | 241.174 / 271.296 | 0.748 |
| clock tick + view | 106.441 / 119.744 | 70.293 / 82.806 | 0.667 |
| sleep + view | 361.511 / 396.323 | 288.368 / 319.400 | 0.796 |
| fractional save | 73.145 / 90.311 | 55.736 / 66.037 | 0.768 |

| 3,600-frame service branch | p50 ms | p95 ms | p99 ms | p99.9 ms | Maximum ms | >16.667 ms |
|---|---:|---:|---:|---:|---:|---:|
| Pre-port v7 | 0.430 | 0.578 | 0.735 | 115.263 | 127.203 | 6 |
| Optimized v7 | 0.421 | 0.571 | 0.765 | 80.478 | 95.415 | 6 |

The port produces a reproducible improvement on this pinned workload. **Every clock boundary still exceeds one 60 Hz frame budget**; warm-frame percentiles alone would conceal that. Additional clock transaction/projection profiling is warranted before selecting another optimization. No 60 FPS or desktop responsiveness acceptance is claimed.

### Evidence and reproduction

- Raw: `artifacts/v7_paired_samples.json`, SHA-256 `f8830e1e7cbe1b73e6aa3aa4a5a565977485bf7bec82e1bfa3065a27a39ccada`; summary: `artifacts/v7_paired_summary.json`; log: `artifacts/v7_paired.log` ends `V7_PAIRED_COMPLETE`, no engine errors.
- Probe SHA-256: `40ee58ec2dc7b002934b5174a8ce248c3cfe5a338ae8c3af19fe5ce24f0207ed`.
- Manifest: `manifest.json`, SHA-256 `afd0a815cad6718a4e9fa2f72174a22b0afb09f9e7fb68f51e5a7fc8a3f2d194`. All **61 files in each pinned v7 tree** were reverified after measurements; zero mismatches. All 57 original frozen-v6 and baseline-copy files were also reverified at 23:00 UTC; zero mismatches.
- Reproduce with the isolated HOME/all-XDG shell command above, substituting `p=/tmp/gg-perf-v7-paired-wgmrwlp_`, `--script res://v7_paired.gd` and a distinct rerun log. The v6 rotating-order comparison similarly uses `/tmp/gg-perf-paired-bl4du8wt` and `res://paired.gd`; the finite diary supplement uses `res://diary_336.gd` (allow 1,800 seconds rather than 600). Scripts write only their isolated artifact directories. Run serially and preserve original raw measurements before rerunning.

## Clock-boundary follow-up — read/profile only, 23:04 UTC

**Decision:** prioritize separating lightweight committed HUD/world presentation from the full menu/archive view. This removes redundant work after a clock publication, but **cannot by itself eliminate the synchronous boundary hitch**: the transaction is the larger remaining component. No v8/runtime/UI source edits or candidate optimization were made for this follow-up.

### Split-cost evidence

Isolated root `/tmp/gg-perf-clock-readonly-qoma4v_a` contains a hash-asserted plain copy of the measured optimized v7 and a separate instrumentation-only copy. Both use its exact configuration and the same synthetic day33 fixture, plus one genuine shared fresh save. Thirty plain reset-state trials follow two warmups per fixture. Load and initial full view are outside timers. Three instrumented trials per fixture compare exact action results, ledger bytes and full views against the plain version: no differences, failures or engine errors. Inclusive wrapper times overlap and must not be added.

| Stage | Fresh p50 / p95 ms | Synthetic day33 p50 / p95 ms |
|---|---:|---:|
| `advance_time(10)` transaction | 13.996 / 19.500 | 40.825 / 57.359 |
| Subsequent cold `view()` | 9.913 / 14.449 | 19.931 / 26.948 |
| Subsequent warm `view()` | 0.311 / 0.487 | 0.530 / 0.829 |
| Full `_snapshot()` alone | 0.233 / 0.370 | 1.984 / 2.691 |
| Parse already-fetched clock JSON | 0.016 / 0.050 | 0.021 / 0.035 |
| Warm `live_characters()` | 0.195 / 0.328 | 0.236 / 0.378 |

These split samples were collected later on the shared host; do not subtract their totals from the earlier paired measurements to invent an effect estimate. The table measures existing methods, **not an implemented lightweight replacement**. Only `minute` changed in these particular 06:00→06:10 full-view comparisons; that is not proof all ticks are minute-only.

Median inclusive attribution on the instrumented day33 transaction (41.003 ms total):

- `SessionLedger.load_json` / `SequencedLedger.restore_json`: **13.415 / 13.405 ms**, one call. It fully validates the candidate envelope, protocol window, resources and JSON safety. Its resource-engine subpass is 7.257 ms; included, not additional.
- `_domains`: **11.246 ms**, one call. This reconstructs/configures/restores all domains even though the ordinary tick changes only clock/livestock. Progression inspection is a safe exact-key hit but still costs 2.146 ms inside this call.
- Whole-ledger `to_json`: **4.498 ms**, one call; two full domain snapshots cost 2.909 ms inclusive.
- Clock advancement and livestock advancement themselves are small relative to these passes; `_advance_livestock` is 0.153 ms.

Median cold view (20.325 ms total):

- Another `_domains`: **11.444 ms**. Reconfiguration includes village 1.998 ms and progression 1.618 ms; no full diary inspection is removed by this observation.
- **Six** full ledger snapshots cost 3.764 ms, including four `_quantity()` scans for fertilizer quantities (2.264 ms). The full view is recomputing inventory/menu information that a clock tick did not change.
- `_progression_view` reformats all diary pages/quests/catalog: 0.758 ms at this fixture size. Archive/roster construction grows with content; it is not a necessary top-bar operation.

Current UI source read-only inspection (`game_world.gd`, `_physics_process` and `refresh`) confirms any ledger-object change triggers full `session.view()`, actor-visual roster construction, character sync and HUD update. The physics callback then also performs its normal HUD update. Rendering/widget timings were not measured. Duplicated label work is secondary to the runtime costs above, not a demonstrated main bottleneck.

### Recommended architecture, in order

1. **Split full detail views from the committed realtime presentation.** Introduce an internal `presentation_frame`/`clock_delta` read model containing the clock/status fields, character projection and clock-dependent livestock/capture state. Keep inventories, food/fertilizer menus, plots, orchard data, insect stats and diary/quest pages in separately invalidated sections. Full `view()` remains available for explicit menus, authoritative testing, new/load/command/day-end refreshes. A normal tick should not enumerate diary pages or rebuild every item label merely to update time.
2. **Build that small projection from the already validated tick candidate, not by calling `_domains` again.** On ordinary successful clock publication, the host already holds validated clock/livestock/domain objects. Create defensive presentation data there, or provide a pure projection helper using immutable committed snapshots; publish it together with the candidate. Do not add a caller-controlled “skip validation” flag. Do not expose the mutable planning objects to UI. This preserves all current candidate validation and save logic, while avoiding the measured ~20 ms cold-view path; the actual replacement's cost still needs benchmarking.
3. **Use a real publication generation and explicit change mask.** Ordinary clock copies retain the economic ledger revision and request sequence, so neither is an adequate UI cache key. Bind a host-owned monotonic publication token to save/config identity and the exact committed immutable state. Successful new/load/commands/ticks publish; failed transactions and rolled-back day-end autosaves do not. Cache only the last committed sections, return defensive copies, and invalidate the dependent sections from the host's actual mutation result. A mutable-object ID or UI-maintained counter alone is not proof of unchanged content. If the existing publicly exposed adapter remains externally mutable, enforce sole writer ownership or retain exact-content verification/fallback before trusting such a token.
4. **Update the world narrowly on ordinary clock deltas.** Patch clock/status, characters, capture availability and affected livestock visuals; do not call full `refresh()` or rebuild insect actor visuals. Retain full refresh for day transition, success of a command, new/load, and unknown change reasons. The projection must include health/exhaustion/movement changes from hail, grazing/outdoors changes at 09:00/18:00, NPC availability/position, capture windows, and pending-day-end state—not only the displayed minute. A request/failed-save error still follows existing pause/recovery handling.
5. **Treat transaction scheduling as the separate step needed to remove the remaining periodic stall.** Even a zero-cost HUD leaves the observed ~41 ms day33 transaction. A cooperative staged job or separately reviewed worker could execute the **same complete validators** over an immutable base while the main loop keeps displaying the last committed state. Publish atomically only if save identity, config and base publication token still match; serialize/queue competing mutations or cancel/recompute stale jobs. Retain accrued elapsed time until commit; never let a newer load/new-game receive the old job. Day-end remains pending until its verified temporary save and atomic replacement succeed. On failure, keep the old ledger/activity/position and held elapsed, exactly as now. This is a larger architecture change requiring dedicated concurrency/reentrancy and thread-safety review, not an approved patch or measured speedup.

The low-risk presentation split touches the session read interface and UI refresh routing; it should not require a save-schema or ledger-protocol change. A staged/worker transaction additionally needs job lifecycle, mutation ordering, cancellation and save serialization; it has substantially greater implementation/test cost. A persistent immutable domain tree with branch-local validation could eventually reduce the transaction itself, but changing protocol validation solely to improve timing is **not** recommended in this read-only pass. Keep the current complete untrusted load path and all validation guarantees.

### Required acceptance before any later implementation

- Compare full authoritative views, ledgers, command results and save bytes against the unchanged path for each publication; compare the lightweight fields to the equivalent full-view fields.
- Include tick remainder save/reload, paused/activity/focus cases, 09:00/18:00 grazing, capture/NPC schedule boundaries, hail HP/exhaustion, skipped large deltas, midnight/26:00/day-end, failed autosave and retry, stale asynchronous job after load/new-game, and mutation while a tick job is pending.
- Prove returned-view mutation cannot change caches/state; prove bounded caches and exact invalidation on failure/load/config/save identity changes. Replay sequence/receipt behavior must remain unchanged.
- Measure both transaction and presentation separately, then the actual GUI frame branch. Retain aged natural archives and large insect rosters as distinct workloads. No claim that the measured v7 benefit or this design meets 60 FPS.

Evidence: `clock_probe.gd`, `artifacts/clock_profile.json`, `clock_summary.json`, `clock_probe.log`, and `manifest.json` in the isolated root. Raw SHA-256: `c0f1d07258ad7637919b163b4053082b4424334e5a18d6675124eec7fd7ee580`; probe SHA-256: `d596e85bc990e3076f835502953ffb2896b1d10fe20bb2c88981009f9afeda19`. All 57 plain runtime/core files still match the pinned optimized source after the experiment. Reproduce with the earlier isolated HOME/all-XDG command, `p=/tmp/gg-perf-clock-readonly-qoma4v_a` and `--script res://clock_probe.gd` (240-second timeout is sufficient for this bounded probe).
