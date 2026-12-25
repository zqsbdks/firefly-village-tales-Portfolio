# Progression bridge — application integration contract

**旧来源适配契约，仅用于追溯与兼容测试，不是现行玩法总表。** 现行新物品接入已完成（2026-11-09，`280d25329`）；目录与来源闭环见 [内容接入对照表](内容接入对照表.md)、[内容与解锁依赖](内容与解锁依赖.md) 及 `runtime/item_catalog.gd`。本页的旧物种数、旧地图门槛、旧工具等级、旧个体值/性格和 v7/v8 接入建议均不应直接派工；现行设定先查 [最新决定](../最新设定对照表.md)。接口用例仍有价值，不能因不是现行玩法表而删除。

> 系统说明：本文保留模块接口与来源约定，其中版本号、接入范围和“当前”状态是原记录时的情况。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

`runtime/game_progression.gd` is a **standalone, trusted-local-host pure planner**, now consumed by `GameSession` through its existing atomic ledger boundary. The adapter itself creates no live ledger, performs no payment, writes no save, and caches no mutable progression state. The only authority is the progression snapshot inside the host's committed ledger domain.

The current host integration uses the separately authored, explicitly provisional `GameConfig.progression()` (not `sample_configuration()`) and save version **4**. It observes actual farming/orchard, animal, insect, fishing, and battle results; exposes two labeled practice quest flows; and closes the diary with the same transaction as sleep. Fish size remains explicitly unmeasured (`0`). Temple repair, altar/ending, and talent commands are **not exposed**; their nonempty restored state is rejected by the host. Earlier unpublished save versions are rejected explicitly, not silently filled with invented progression. `tests/session/test_game_progression_session.gd` covers that application boundary separately from this module's tests. This paragraph describes the code integration, not a claim that full map/UI acceptance or final content is complete.

## Provenance and limits

Reviewed authoritative inputs: `game_design_source_20261027/originals/farm_game/docs/游戏档案.md` §§18, 22, 25; `待确认.md` §二.3–7; `世界观与主线剧情.md` ending sections. Those documents are design evidence, not proof that their claimed old implementation exists in this new project.

| Source-backed structure | Status in this bridge |
|---|---|
| Seven skills; cumulative thresholds 100/250/450/700/1000/1400/1900/2500/3200/4000; irreversible level-5/10 choices | Core validation reused; threshold table copied into sample. Sample talent IDs have **no implemented gameplay bonuses**. |
| Skill XP actions and amounts | Source explicitly labels these **provisional**. Bridge derives those provisional amounts from successful host actions; no generic UI `award_xp` API. |
| At most three active commissions, partial deliveries, expiry, one-time claim, collection uniqueness, daily one-roll rule | Core validation reused. Sample delivery/collection/daily quests are test data, **not final character requests**. |
| Catalog species counts and best fish-size records | Recorded only from configured host outcomes. Size is a nonnegative integer domain measure; zero means unmeasured and does not establish a size record. Host must choose/document a size unit. |
| Diary same-event daily dedup/highest score; top 1–2 categories; one page/day; quiet page | Core reused. Bridge's scores, event-category mapping, and short `[示例]` templates are **sample presentation policy**, not final narrative. |
| Eleven temple sites in sequence, gates 10/20/30/50 at 4/6/8/11, normal-ending flag next morning | Source marks repair pacing/costs and ending presentation **pending confirmation**. Tiny sample costs (one wood + 1G/site) are deliberately **not source repair prices**. |
| Hidden ending after repair, all chronicle chapters, altar visit | Only an eligibility flag; no invented ending dialogue, cinematics, completed relationships, or new story truth. |

`sample_configuration()` is an executable mechanics fixture, not a default to silently promote to production. It includes `sample_fish`, `sample_insect`, three `sample_*` quests, placeholder talents, sample diary text, and eleven `temple_XX` IDs. The current GameSession already uses its own provisional runtime data and includes that data in its configuration fingerprint; retain that separation when replacing it with reviewed final data. The 3-year/336-day target is not enforced as a repair deadline (source treats it as optional text). Sample collection quest's 336-day lifetime is only fixture policy.

Not implemented here: board/seasonal quest generation, the 34% daily selection RNG/eligibility, popularity/friendship rewards, blessings/unlocks/max-stamina rewards, talent effects, trial gameplay, chronicle completion tracking, migration of released saves, art, audio, or UI. The fixed host fact vocabulary intentionally rejects unsupported arbitrary story flags. Those features must be implemented in their actual domains before feeding this adapter.

## API

```gdscript
var progression = preload("res://runtime/game_progression.gd").new()
progression.configure(reviewed_configuration, save_id, 32) # immutable, tail window 1..2048
var initial = progression.initial_snapshot()
var checked = progression.inspect(saved) # {ok, view, levels}; validates full snapshot
```

- `plan_intent(saved, parent_seq, intent, host)` — strict user **intent**, with host-owned context supplied separately.
- `plan_observation(saved, parent_seq, kind, outcome, host)` — **private host-only** successful domain outcome. Never expose it via an unfiltered UI command or network RPC.
- `plan_sleep(saved, parent_seq, host_before, host_after)` — closes yesterday's diary and advances progression to exactly the next day in **one** parent command, to commit with clock/farm settlement.
- Every successful plan returns `{ok, applied_now: false, candidate, cost, reward, view}`. Nothing has been paid/applied. Cost/reward use inventory-ledger bundles; item costs use lowest-quality-first, rewards use normal quality.
- Every failure returns `{ok: false, error, applied_now: false}`; inputs and live authority remain untouched.

### User intents (exact fields only)

| `action` | Other fields |
|---|---|
| `quest_accept` | `id` (host generates instance `quest:<parent_seq>`; daily quests use the private daily-selection path instead) |
| `quest_deliver` | `instance`, `item`, positive integer `quantity` |
| `quest_claim` | `instance` |
| `choose_talent` | `skill`, string `tier` (`"5"` / `"10"`), `choice` |
| `temple_repair` | `id` |
| `visit_altar` | none; host facts, not the click, establish eligibility |

Any supplied `reward`, `cost`, `xp`, `facts`, `day`, `event_id`, or client-chosen quest instance is rejected. UI selects intent, never completed outcomes.

### Private host observations

Empty outcome `{}`: `till`, `water`, `sow`, `forage`, `turn_stone`, `shake_tree`, `animal_touch`, `animal_product`, `pet_care`, `insect_feed`, `insect_mature`, `insect_breed`, `insect_teach`, `battle_won`, `mine_rock`, `mine_mineral`, `new_floor`, `day_started`, `day_closed`.

- `harvest`, `orchard_harvest`: `{id, quality, quantity, mutated}`; registered crop ID, quality 0..3, quantity 1..1000, boolean mutation. Crop XP is per completed harvest action; orchard XP is per fruit. Host must project these from the farming/orchard candidate result, not requested UI values. Crop catalog count is observed harvest actions, not item-stack quantity.
- `animal_collected`: `{id, touched}` from an actual accepted animal collection result; ID must be catalog category `animal_product`, touched is a strict boolean indicating whether that *same host action* also performed its accepted daily touch. Adds 5 XP + 3 when touched, one product catalog observation, and one animal diary entry when optional `diary_templates.animal` is configured. No product reward is minted here. A separate `animal_touch` observation also writes a sample animal diary entry when that template exists.
- `fish_caught`: `{id, size, perfect}`; size nonnegative integer (`0` = unmeasured/no size record), perfect boolean from the validated fishing result. Config owns difficulty, not caller. No direct fish inventory reward is included; host stages the actual caught item in the **same transaction**.
- `insect_caught`: `{id}`; config owns rarity. First-catalog bonus derives from previously committed catalog. Host stages insect ownership in the same transaction.
- `daily_selected`: `{id}`; host has already performed eligibility/RNG; `""` records no daily event. Core rejects repeat rolls/day <2. This adapter deliberately does not fabricate the source's season/weather/relationship selection system.

Simple outcomes are not evidence on their own. `animal_touch`, `battle_won`, `new_floor`, etc. must only follow the corresponding domain's accepted action, with duplicate daily petting/new-floor/victory consumption enforced by that domain and parent sequence receipts. Calling an observation function twice with two *new* parent commands would describe two host-approved actions. This module is **not** an anti-cheat boundary against malicious host code.

### Trusted host projection

`host` accepts only `day` plus these optional projections, all copied from validated authoritative domains:

```gdscript
{
    "day": int(clock_candidate.day),
    "trial": {"max_depth": 30},
    "chronicle": {"completed_chapters": ["weather", "festivals"]},
    "location": {"map": "temple", "spot": "altar"},
    "battle": {"wins": 7}
}
```

- No raw `facts` dictionary or arbitrary completion booleans is accepted.
- Missing trial, chronicle, location, or battle systems yield **zero/locked** facts, never fictional completion.
- `fish_species`/`insect_species` are derived from the persisted catalog, not inventory counts or client statements.
- Chapter IDs are exactly `weather`, `festivals`, `footprints`, `friendship`, `underground`; duplicates/unknowns fail. Only all five produce `chronicle_complete = 1`.
- Only the host position projection `temple` + `altar` produces `at_altar = 1`. Map/spot identifiers are an integration convention; map them explicitly to real map-position validation.
- This is typed validation of trusted host projections, not cryptographic attestation. Checkpoints/save checksums are likewise integrity checks for a trusted local game, not tamper-proof persistence.

## Same-transaction integration recipe for GameSession owner

1. Add immutable reviewed progression config to GameConfig's fingerprint. Create the bridge using the current save identity. Add its initial snapshot as `s.progression` in the **same** initial game-domain transaction. Do not call `initial_snapshot()` as a fallback for a missing domain in an existing save; reject/migrate explicitly.
2. On each command, perform existing save identity, sequence-gap, retired-sequence, and exact-fingerprint replay checks **first**. Recent repeats return the existing command result without re-entering this planner.
3. Restore/validate all current domains. Stage the originating action on disposable candidate domains. Derive the host projection/outcome only from those results. Never pass raw UI arguments to `plan_observation`.
4. Plan progression using the same host `parent_seq`. If any plan fails, abandon **every** staged domain/resource change. A progression snapshot cannot be applied more than once under the same/older parent sequence; unrelated parent operations may create sequence gaps safely.
5. Set `s.progression = plan.candidate`, merge its **host-generated** cost/reward into the already-staged economic bundles (sum money/stamina, append item entries; don't overwrite unrelated costs), and commit the complete game-domain candidate in the one existing `commit_sequence` operation. Also include all observed farm/capture/fishing/trial/clock changes.
6. For autosave, verify/publish the whole candidate save before swapping the live ledger as usual. Failed item capacity, insufficient funds, save writing, or any other validation must leave progression, inventory, other domains, sequence, and claim flags unchanged. No `adopt_plan` on a live cache after payment is needed or permitted.
7. On load, restore the outer ledger into a fresh instance, call `inspect(s.progression)`, and check `last_parent_seq <= outer.committed_seq` and `view.day <= clock.day` (with the exact equality policy appropriate to event observation). Reject malformed/missing domains/config mismatch. The bridge cannot validate parent ledger clocks/counters it has not been given.

Do not chain two bridge plans with the same parent sequence (the second correctly rejects replay). Common multi-event paths are already bundled: harvest/catch and animal collection add XP+catalog+optional diary; repair adds repair+diary; sleep closes+advances. If a future action requires another combination, add a single typed host planner that assembles the events **before** the one parent commit. Never allocate extra economic commits just to work around this rule.

## Bounded history and replay

The wrapper stores only `version`, config hash, save identity, last parent sequence, and the core checkpoint snapshot. Tail length never exceeds the configured window; full tails are folded into checkpoints on disposable planners, within the same final parent candidate. A multi-event action can cross a checkpoint boundary without splitting its economic transaction.

The outer sequenced ledger owns the bounded exact-retry receipts. The bridge intentionally returns `parent_request_already_applied` rather than resurfacing a reward bundle for a repeated parent sequence. A newly numbered quest claim still fails once claimed. After outer receipt retirement, old requests fail as retired rather than being executed again. Domain history never uses an unbounded event-ID journal.

This bounds **retry/event history**, not all player content: the whole diary book and quest records are intentionally retained, subject to the core save-size limits. Do not advertise constant-size whole-game saves.

## Verification

Run under Godot 4.6.3, with isolated HOME and all XDG paths:

```bash
H=$(mktemp -d /tmp/gg-progression.XXXXXX)
HOME="$H" XDG_CONFIG_HOME="$H/config" XDG_DATA_HOME="$H/data" XDG_CACHE_HOME="$H/cache" \
  /usr/local/bin/godot --headless --path . --script res://tests/session/test_game_progression.gd
rm -rf "$H"
```

The test uses a PID-and-random-nonce `/tmp/test-game-progression-<pid>-<nonce>.json` roundtrip. Coverage includes strict fact/outcome inputs, deterministic pure plans, immutable configured rewards, actual shared-ledger atomic delivery/claim, fullbag harvest and claim rollback, retry after capacity repair, exact/new-ID/retired reward replay, derived catalog facts, rarity/difficulty ownership, eleven repair gates, diary + next-day transaction, daily selection replay, save restore/tampered tail rejection, and 2,100 subsequent actions past the old journal limit. This is module/transaction coverage, not an assertion that progression is playable in the UI.
