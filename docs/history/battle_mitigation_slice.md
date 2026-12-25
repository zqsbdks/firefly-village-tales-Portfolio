# Bounded hard-shell observation module — original delivery boundary

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

The original pure-module evidence below predates host wiring. The subsequent isolated host integration is documented in [BATTLE_PRACTICE.md](BATTLE_PRACTICE.md); original numbers are not the combined host/UI gate.

## Authority and source
Source: game_design_source_20261027/originals/farm_game/docs/游戏档案.md,
SHA256 1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61.
Line 871: 硬壳 reduces incoming physical damage 15%, including 瓢虫 among its species.
Lines 917–918: basic power 30 and damage formula; no post-passive minimum or rounding policy.
Line 878 (ambush bonus) versus 914 (short wording): existing 1.6 interpretation retained.
Lines 921, 925–934 describe actual green trainer opponents, not this practice mirror.
Line 1220 marks balance nonfinal. World/story reference: 世界观与主线剧情.md,
SHA256 92414a8d5df6ec26b52b2c753fb33fd44fdaac5e05907f3583f227916a776c70,
lines 189–203 establish raising/battle intent, not extra numerical rules.

## Contract
Existing damage(), RNG draws, damage ordering/types and simultaneous resolution are unchanged.
Only physical hard_shell hit events gain a fresh transient mitigation dictionary:
- passive: hard_shell
- multiplier: 0.85
- damage_before: computed damage with only hard_shell removed
- prevented_damage: damage_before minus existing computed hit damage

No clamp/rounding: zero attack neutral basic gives 1 before, .85 after.
These are computed amounts, NOT actual HP loss or guaranteed HP saved: overkill,
simultaneous poison and net healing can differ. No extra damage is deducted.
No event history, totals, receipts or save fields are introduced. Result remains the exact
four keys reason/winner/seconds/remaining_ratios; last_battle schema remains unchanged.

Adapter runtime/battle_passive_adapter.gd resolve(canonical_species_id) derives capability
from Life metadata and Catalog.species_id("瓢虫"). Caller must use current validated
Domain bug.species after stats(uid) succeeds, not UI/request species/passive or capture origin.
Only this canonical species gets hard_shell. The other five farm species retain their
authored passive labels but remain unsupported. Unknown IDs fail closed.
A fresh return dictionary prevents consumer mutation from altering capability.

## Provisional integration policy, not implemented here
Future host retains same-species practice mirror with the same mapped passive on both sides,
empty skills, no new rewards/XP/persistent HP loss; this is implementation_provisional,
not a source trainer or authored campaign. Recompute capability after selection/metamorphosis.
Do not include this derived adapter in saved insect schema/config fingerprint.
Host must forward terminal-step events once before transitioning result. UI should compose
critical/back/reduction labels, show 硬壳 · 物理减伤15%, bound display queues during skip,
and never describe computed damage as actual HP loss. Host/UI ownership is external.
No skills, breeding, trial, fusion, campaign, economics or save migration is added.

## Verification scope
Focused test covers basic/physical skill, magic unchanged, .85 low endpoint, all back/crit
products with STAB, source-only mapping, defensive copies, terminal/cancel/pause, and exact
normal/split/skip event/actor/result equivalence. Existing suites remain applicable.
A separate evidence-only baseline harness compares the frozen v9 arena against this arena
for every pure supported passive, basic/physical/magic, three seeds, and three time chunk sizes:
full snapshots, legacy event fields, outcomes and RNG state must match exactly.
The frozen oracle and comparison harness are evidence files, not production additions.
No UI/host behavior change or visual QA is claimed by this pure slice.
