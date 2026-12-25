# Lightweight committed clock presentation — isolated prototype

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

2026-10-27 UTC. **No production port.** Active v8 runtime/core/UI files were not edited. The only main-project deliverable from this task is this new document.

## Decision

The narrow presentation split is feasible on the pinned v7 source **without dropping transaction/load/save validation**, but the guarded prototype is **not recommended for a blind v8 port**. Idle-clock presentation is cheaper; exact-content protection, publication bookkeeping and a required first-post-command full refresh reduce or reverse the benefit during active play. It does not remove the synchronous transaction hitch or meet a 16.667 ms frame budget. Keep this as a measured design/proof artifact for the owner, not an automatic optimization patch.

Root: `/tmp/gg-lightweight-clock-94kuz32c`. Patch: `/tmp/gg-lightweight-clock-94kuz32c/lightweight_clock.patch`.

## Pinned experiment and scope

- Both trees were copied from `/workspace/shared/gg_game_checkpoints/v7_perf_20261027_2242`; `baseline/` is unchanged. `prototype/` modifies only `runtime/game_session.gd`, `runtime/session_ledger.gd`, and `ui/game_world.gd`. No core algorithm or save/config version changes.
- Same audited `day33.json`: 71,870 bytes, SHA-256 `638b3eff54203e370adfd238fbb4b59d958a4eacbc362c2efbab66028c434786`; two animals, eight captured insects, 31 closed pages, 14 progression tail events, persisted four-second remainder. It is **synthetic initial money/food followed by 32 actual settled days**, not natural economy acceptance.
- Shared genuine fresh save: SHA-256 `3b4bd8034b7031c636406a5c782f3971baeeee1f774418cfefd46c807f82f069`.
- One process, alternating variant order, identical reset inputs, two discarded warmups and 40 measured trials per clock fixture. The 80 paired measured rows compare results, exact ledger JSON and full/merged views. Separate full-publication costs use 30 paired trials per operation after two warmups (120 measured rows).
- Final checks include canonical content **and numeric-type-preserving JSON** for views. Full authoritative views remain unchanged. Both branches retain identical results, ledgers, and relevant save/autosave bytes.
- Shared-host Godot 4.6.3 headless wall time, not a desktop SLA. Runtime service streams use virtual 60 Hz deltas; they do not measure rendering FPS. GUI route correctness was exercised separately without a rendering-performance claim.

## Prototype contract

1. A session-owned monotonically increasing publication generation advances once after successful new/load/command/ordinary tick publication. Replays, failed commands/loads, invalid/no-op/paused/activity-held steps and rolled-back day-end autosaves do not advance it. The temporary timed ledger used during day-end settlement is not published separately.
2. Explicit mask bits cover clock, health/stamina/exhaustion/movement, characters, livestock, and capture availability; `FULL` handles commands, new/load/day-end, unknown changes and stale consumers. Ordinary tick metadata is published only after the unchanged complete candidate loader succeeds.
3. Clock/status/livestock/capture fields come from the domain objects that produced that fully validated tick candidate. The validated village/clock/social objects seed the existing live-character cache. No caller receives these mutable objects; returned fields/cursors are defensive values. Inventory/menu/plot/tree/insect/progression sections are retained only when the base is known compatible.
4. The adapter is still publicly mutable. Therefore an object ID, revision or generation alone is **not trusted**: a JSON-safety check plus exact canonical ledger JSON comparison, full configuration fingerprint and session/save identity binding protect reuse. Unknown content/replacement/non-JSON-safe type changes force full fallback and invalidate existing view/time/live-character caches. The adapter helper reads its engine state only to make this presentation guard; it is not a new validation bypass or adoption API.
5. Only the exact immediately preceding cursor can receive the last clock delta. A skipped, changed, foreign-session or old load/new-game cursor receives full fallback. An unchanged copy of a valid cursor is intentionally usable; modifying returned nested data or a copied cursor cannot alter session state or the cached projection.
6. One encoded ledger, one cursor, one small field projection and the existing three-object character cache are retained. The whole-state guard remains proportional to save size. This is bounded by current save limits, not constant-time/constant-space support for arbitrary archives.
7. UI prototype routing uses the publication cursor. An accepted clock delta merges only the dependent fields and synchronizes characters; the normal physics tail updates the HUD/redraw. It does not rebuild insect actor visuals. Commands and all full fallbacks still use the existing complete refresh and day-end/error handling.

### Important numeric-type dependency found during testing

The current command commit path can retain whole-valued **floats** in otherwise unchanged farm/insect/etc. domains. The next existing clock ledger restore canonicalizes them to **ints**. Canonical JSON content matched, but retaining those sections across the first post-command clock failed stronger numeric-type-preserving view equality. This was a prototype test failure, not an excuse to weaken equality or alter ledger validation.

The final prototype marks load/restored bases as compatible and uses **full refresh for the first clock after any command/new-game/day-end publication**. That clock's existing full restore establishes the canonical base for later lightweight ticks. It also projects stamina from the authoritative integer ledger resource, not merely the clock object's numeric representation. Full authoritative `view()` output is not normalized or otherwise changed. Development evidence is retained in `artifacts/correctness_numeric_type_discovery.log` and `types_probe.gd`; final logs below supersede the failing exploratory run.

This conservative fallback is a real performance limitation: frequent actions leave fewer eligible lightweight boundaries. The measured action-cadence trace below exposes it.

## Matched clock costs

Values: p50 / p95 milliseconds. Ratio is the median **paired** prototype/baseline ratio, not a quotient of unrelated medians. Per-trial total is the sum of that trial's two measured service intervals, not a sum of percentiles. All presentation guard and publication work is included in the normal stage timing.

| Stage | Unchanged v7 | Guarded prototype | Paired ratio |
|---|---:|---:|---:|
| Fresh transaction | 16.691 / 21.212 | 17.995 / 24.470 | 1.181 |
| Fresh presentation | 11.620 / 15.515 | 3.862 / 5.135 | 0.340 |
| Fresh tick + presentation | 28.054 / 36.351 | 21.741 / 29.512 | 0.816 |
| Synthetic day33 transaction | 36.769 / 55.110 | 41.347 / 56.206 | 1.102 |
| Synthetic day33 presentation | 18.709 / 28.427 | 8.415 / 12.560 | 0.468 |
| Synthetic day33 tick + presentation | 55.930 / 81.114 | 49.268 / 67.530 | 0.899 |

Guard diagnostics on synthetic day33: exact JSON-safe binding p50/p95 **5.434 / 9.339 ms**, of which serialization alone is **3.859 / 6.318 ms** and JSON-safety scanning **1.420 / 2.345 ms**; full config fingerprint **1.683 / 2.543 ms**. These separate diagnostics overlap and must not be added to already inclusive stage totals. No hash-only equivalence shortcut was used.

### Additional cost of maintaining publication safety

| Operation on synthetic day33 | Unchanged v7 | Guarded prototype | Paired ratio |
|---|---:|---:|---:|
| Load | 54.449 / 74.488 | 62.376 / 85.363 | 1.157 |
| Talk + full view | 127.135 / 148.150 | 140.502 / 155.236 | 1.075 |
| Sleep + full view | 267.921 / 320.994 | 278.580 / 313.505 | 1.023 |
| First clock after capture + full view | 62.235 / 86.762 | 70.266 / 88.776 | 1.088 |

The first-post-command clock case deliberately warms the full view after a real capture outside the timer, then measures the next clock plus required full refresh. It is not eligible for the idle fast path. The added full-publication encoding has a measurable load/command cost; do not advertise only the presentation-stage speedup.

## Idle and action-cadence streams

Idle stream: 7,200 interleaved runtime-service branches per variant, 12 committed clock boundaries; exact authoritative/merged output agreement. The prototype branch uses the publication cursor, including its warm-frame allocation/comparison, rather than benchmarking only the cheaper projection helper.

| Idle branch | p50 ms | p95 ms | p99.9 ms | max ms | >16.667 ms |
|---|---:|---:|---:|---:|---:|
| baseline | 0.511 | 0.709 | 86.422 | 108.705 | 13 / 7,200 |
| prototype | 0.511 | 0.713 | 82.101 | 108.788 | 13 / 7,200 |

Action cadence: **three reset-state repetitions of 120 virtual seconds**, with one supported command every 20 seconds: talk, capture, animal care, till, grazing off, grazing on. NPC approach/setup is outside timers. Variant order alternates for commands and frames. This is a specified representative cadence, **not measured player telemetry** or a rendering/movement benchmark. It produces 18 real commands and 36 clock boundaries: 18 conservative post-command full refreshes, 18 eligible lightweight refreshes. Every command/boundary and each repetition's saved bytes match exactly.

| Mixed-cadence stage | N | Unchanged v7 p50 / p95 ms | Prototype p50 / p95 ms | Paired ratio |
|---|---:|---:|---:|---:|
| Post-command full boundaries | 18 | 77.712 / 101.215 | 76.563 / 124.112 | 1.061 |
| Lightweight boundaries | 18 | 72.853 / 95.134 | 62.063 / 84.192 | 0.868 |
| All boundaries | 36 | 75.492 / 100.042 | 68.650 / 107.344 | 0.944 |
| Command + full refresh (mixed operations) | 18 | 130.175 / 256.931 | 152.744 / 274.692 | 1.100 |

Across the three identical traces, summed runtime frame-service plus command/refresh work is **14305.138 ms baseline / 14539.330 ms prototype**. This sum is elapsed service work over the synthetic traces, not FPS or a player wait-time estimate. Mixed-service frame maximum is **101.215 / 124.112 ms**; over-budget frames **36 / 36** of 21,600 each. Mixed operation percentiles are descriptive only, not a per-command latency guarantee.

## Correctness and focused regression evidence

- Final `correctness.gd`: **172 paired authoritative checkpoints**, no differences; 1543 assertions, zero failures. It compares normal command results, full ledger JSON, canonical and numeric-type-preserving full/merged view content, and manual/autosave bytes where applicable.
- Dependencies: every ten-minute boundary through 26:00; 09:00 outdoors / 18:00 indoors-and-grazed; NPC schedules/availability/fractional interpolation; skipped large ordinary deltas; capture command and later source count/roster retention; real exhaustion onset and daily latch/recovery; actual deterministic hail day and HP damage; separately labeled synthetic low-HP faint fixture.
- Recovery/publication: persisted clock fraction/save/reload, modal/focus-equivalent pause, active fishing and battle, command replay, failures, failed load preserving live fishing, failed timed autosave, repeated failure, held pending save/load, zero-delta successful retry and no double settlement. Successful generations advance once; failures/replays do not.
- Staleness/copy/unknown changes: old and changed cursor, foreign session, load/new-game, nested returned-field/cursor mutation, in-place ledger resource changes, unknown equal-content ledger replacement, changed adapter save identity, wrong config binding and unsupported Variant input. Canonical-content guards are not an authorization boundary for arbitrary writes to all private session caches.
- Current authored v7 net rules contain no hourly restriction. Runtime tests cover actual capture depletion, persistence and day-end reset. Additional **helper-only** synthetic conditional-source tests exercise opening/closing windows and pending-day unavailability; they are not claimed as accepted runtime save/config coverage.
- All **14 focused source suites** pass on final source without engine/script errors: game session, time recovery, survival, performance cache, village session, farm life, activities, progression session, trade quotation, mutation, Variant boundaries, world, survival UI, modal lifecycle. Clean editor import passes. This is **not** the 59-suite aggregate or v8 regression acceptance.
- A separate actual headless controller/HUD probe passes **15 checks**, including accepted delta routing, first-post-command full fallback, later no-roster-rebuild routing, exact snapshot contents, real HUD time text, modal/focus pause, day-end report, and failed autosave error panel. It verifies routing/correctness, not rendered frame rate.

## Handoff boundaries

Do not apply this v7 patch wholesale to current v8. No main runtime/core/UI change was authorized or made here. The adapter remains mutable and exact guard cost is significant. If an owner later wants to remove that cost, first establish sole-writer/immutable publication ownership and a deliberate numeric-type presentation contract, then separately prove invalidation/rollback/save behavior. **Do not replace the guard with object identity or remove validators to recover benchmark speed.** No worker, asynchronous job, cancellation, concurrency, or transaction scheduling implementation was attempted.

Aged natural v8 archives, very large captured-insect rosters, rendered GUI performance and user-desktop acceptance remain unmeasured by this prototype. Its eight-insect synthetic fixture is not a large-roster stress test. No desktop or local Codex was used.

## Reproduction and immutable evidence

Run serially; preserve original `artifacts/` before rerunning because probes write their own outputs. Launchers create distinct isolated HOME/all-XDG directories and use `/usr/local/bin/godot`.

```sh
cd /tmp/gg-lightweight-clock-94kuz32c
./run_probe.sh correctness 300
./run_probe.sh benchmark 240
./run_probe.sh publication_cost 300
./rerun_regressions.sh
./run_probe.sh action_cadence 180
python summarize.py
```

`source_manifest.json` verifies the unchanged copied checkpoint. `final_manifest.json` binds 106 final benchmark/prototype/config files; all were reverified after execution, no mismatches. The source patch contains only the three files below; probes and output data stay isolated in `/tmp`.

| File | Pinned baseline SHA-256 | Prototype SHA-256 |
|---|---|---|
| `runtime/game_session.gd` | `54770390409b900c7897211fca819d7864e5618f51fe9818159525aa582714a0` | `9623d19a9595f261a18fae4857bc6e9b37a113147bbaf5999ce18527a6a089d2` |
| `runtime/session_ledger.gd` | `89a7e5ea29f4ecfb70f28794b355f5eed781e3cabac8dc7a2a9623af60144c90` | `ec2986844015aba3615ab667dccdcdf7fac48d59ef0048f269cd365003ea3bfe` |
| `ui/game_world.gd` | `7a8028d207c6f75aa7155d09a3ccf5da216a87c60c0ad58d2d0b66442fcbc789` | `e1f4a69832e667b662f3258724569c2be55cad1764e2ccaa50355d8cd379a349` |

Artifacts under `/tmp/gg-lightweight-clock-94kuz32c`:

- `lightweight_clock.patch` — SHA-256 `720cb8cb78c3c21381e532097004cf3653cc37c55e2cd06da3049beb4ef4a8ec`.
- `final_manifest.json` — SHA-256 `c9756e2e5cbfe7cfc7c3d2fcd0aaccf6215a26a1ea0ada6472554e81171b2599`.
- `artifacts/benchmark_samples.json` — SHA-256 `e91df2551d4aeda1bf89adab57ad910c5d90bf36343f6aeca5a977b42ff1300e`.
- `artifacts/correctness_results.json` — SHA-256 `122f798a16bb5dcc2a24cbbf3fcb6ad5383d3f399af52328e98eadd9349dbea9`.
- `artifacts/publication_cost_samples.json` — SHA-256 `71bdf316e93685c8af5c50a84a47f2b9f49d000dd88d6c5c79f5e7b7ddfaaaf7`.
- `artifacts/action_cadence_samples.json` — SHA-256 `d46531988b9a48aac4a4ee7950e5ed15d875e7f49b5ac84f7ae8f0867d4204e5`.
- `artifacts/ui_probe_results.json` — SHA-256 `416a4f6c1f943b6655f625f50db29783830bbd7a3cd2bfd5f5114841342d686a`.

Additional readable summaries: `artifacts/benchmark_summary.json`, `publication_cost_summary.json`, `action_cadence_summary.json`. Successful logs: `correctness.log`, `benchmark.log`, `publication_cost.log`, `action_cadence.log`, `ui_probe.log`, and `regression_*.log`. Source and probe hashes are in the manifests; failed exploratory type-discovery evidence is explicitly separate from the final successful logs.
