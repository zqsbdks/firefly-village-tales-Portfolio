# v11: conservative gifts and identifiable mutation diary

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

This is a cloud prototype slice, not final narrative or a complete gift catalogue. Source is `farm_game/docs/游戏档案.md`, SHA256 `1d439ce10a53ffdf10470a42d25485090237016002374035c9418f362b3aee61`.

## Source and deliberate limits

- Line 973 lists the mayor's likes including carp and cabbage, and dislikes fiber and insect jelly. Those four currently implemented identities now use like/like/hate/hate. Unknown/unimplemented food/mineral identities are not invented. Other two villagers retain their explicitly provisional preference settings. Unknown birthdays remain bonus-disabled.
- Current gift subset: crop, known crop variant, fruit, fish, animal product; plus actual wood, fiber, hay, insect jelly and the already-provisional generic meal. Other items are **not currently opened for gifting**, not asserted to be forbidden by source. All four existing quality multipliers and exact one-item payment remain unchanged.
- Source line 1228 includes mutation among diary events. Future actual mutations now record the known specific variant name and purple quality. No new XP or economic reward is added. Existing mutation observation already awards 24 farming XP for quality 3 (5 + 3×3 + 10); that stays unchanged. Event identity, score 50, harvest category, daily deduplication and diary page selection are unchanged.
- Source lines 92–102: default mutation 1%; strange fertilizer 10%; one purple mutant item. Actual engine roll occurs at harvest. Current normal fertilizer acquisition/crafting is unchanged. Strange fertilizer has no ordinary acquisition route in this slice because required source materials are not all implemented; this does not block the default 1% route.
- Eleven named variants exist; 23 source variant names are unspecified. Unknown name is **not** a claim that the crop cannot mutate in the design. No new speculative item identity is manufactured. Runtime effective chance for those unavailable identities remains zero, explicitly distinct from source default 1%.

## Pure host APIs

`gift_candidates(npc_id)` returns `{ok,npc_id,day,save_id,available,blocked_reason,items,quantity_per_gift:1,policy_status}`. Each item has `item_id,name,content_id,quality,quantity,can_gift,blocked_reason,provisional_item`. Actual held same-ID/same-quality stacks are summed; no stock is created. Day-end pending state, active activity, fractional-time NPC location/availability, reach and that NPC's daily quota are authoritative. Returned data is defensive and the query never commits. UI must refresh and bind farm/day/NPC/item/quality before confirmation. Command remains `gift {npc_id,item_id,quality}` and independently rechecks eligibility, context and exact debit. Exact historical receipt replay happens before new policy validation.

`mutation_info(crop_id,fertilizer_id="none")` returns source-name knowledge separately from runtime-variant availability; exact mutant item/name/content IDs (null/empty when absent); source default, actual fertilizer and effective runtime chances; quantity 1, quality 3; harvest roll timing; and strange-fertilizer availability explanation. `view.crop_choices[].mutation` and planted `view.plots[].mutation` carry the same projection. It does not sample RNG or unlock content. Future named diary entries expose `mutated,item_id,name,quality,content_id` alongside text/category; old generic records are not retrospectively classified.

## Save version 11 and historical truth

Only fixed project-owned, hash-pinned validator/config assets are used. No save-selected script or policy path is loaded.

1. v6–v9 fully validate through their pinned chain into exact fixed v10.
2. Every v10 document, including that intermediate, undergoes complete pinned-v10 validation (header, checksum, identity, receipts, resources, domains, sequences, activity/report/provenance constraints).
3. Conversion changes only the progression wrapper config hash, progression core config hash and village config fingerprint to compatible v11 configuration. It does not recalculate old social points, gift quotas, diary events/pages, receipts, rewards, RNG or item identities.
4. Normal v11 external-load validation runs fully before publishing the candidate. Warm internal caches do not waive external validation. Failed load leaves active live session objects and ledger intact; the input file is never overwritten.

Old generic diary templates remain in v11. Old successfully committed water/fiber gifts remain their original historical results, including old neutral fiber +20; replay does not debit/reaward. New water requests are outside this slice's subset; new mayor fiber gifts use the source hate preference. A historical receipt is not repriced under new policy.

`GameProgression` accepts an optional strict `mutation_templates` map. Each named entry maps a configured crop item to an existing, unique, non-generic template and integer quality 0–3. Current config uses quality 3. Malformed, unknown or aliased entries reject. Absence remains absent in canonical configuration, preserving the exact hash of pinned old three-field bridge configurations. New mutations require the exact configured quality and quantity 1; known mapped mutant IDs cannot be reported as non-mutated.

## Verification status

Owner focused checkpoint: 35 headless `--verbose` suites / **64,065 checks / 0 failures**, including new host 999, migration 1,584, pinned v10 2,163, original bridge 2,206, and unchanged mutation rollback/full-bag tests. No engine/script errors, runtime warnings, `Leaked instance` or `Orphan StringName` output. Separate optional genuine aged-file migration run passed 1,630 checks (overlaps the default 1,584; not additive). The pinned-reader differential run additionally compared old v6–v9 conversion bytes with the actual frozen v10 implementation.

Original first-pass failures are retained: four old tests assumed an unchanged village fingerprint or hardcoded envelope v10; they now compare every historical field unchanged, verify the exact current village fingerprint, and retain explicit fixed-v10 validation. An initial new test incorrectly placed summer/winter crops in a spring fixture; only the fixture was corrected to use all-variant pure observer tests plus actual spring host harvests. No runtime rule was changed to pass those tests.

The expanded host test rejects old saves whose nested hashes are merely replaced with current ones, and bad/type-invalid current-v11 nested hashes, preserving the active Fishing object and ledger. It also distinguishes an ordinary purple crop (generic diary, original XP14) from an actual named mutant (purple, one item, original XP24).

Artifacts: `/tmp/gg_v11_final_scoped/` and runtime allowlist `/tmp/gg_v11_runtime_owned_files.txt`. Independent audit, cold UI and whole-project acceptance are separate gates; these focused results are not their substitute.
