# v12 acquisition history and committed presentation

> 历史记录：本文保留原阶段的接口、决策与验证结论，其中“当前”“尚未”等状态指当时版本。当前玩法以 [项目进度](../PROGRESS.md) 和实际代码为准；模块位置见 [项目结构](../PROJECT_STRUCTURE.md)。

User requests (2026-10-28): the first successful acquisition of an item/fish/insect gets an overhead display, then an item-to-waist shrinking/stowing action; repeated acquisitions get a short stow. Pixel placeholders are acceptable. **No audio is added in this slice.** This is presentation bookkeeping, not a new reward/XP/quest system.

## Authority and exact event shape

The single existing game-domain snapshot adds `acquisition_history`:

```
{version:1, known_items:{id:true}, known_insects:{species:true},
 uncertain_items:{id:true}, uncertain_insects:{species:true},
 first_sequences:{items:{id:seq}, insects:{species:seq}}}
```

Known/uncertain maps contain configured stable IDs and strict booleans `true`; these sets are disjoint. Bounded `first_sequences` contains only real new-first commits, keyed by the same stable IDs, with a positive host sequence. Starting/legacy/silent metamorphosis facts have no first sequence; absence is not a claim about their unknown past. A first sequence must reference a known ID, not exceed committed sequence, and match its retained event when inside the receipt window. Retirement preserves the sequence provenance. First identity is item ID or insect species, **not quality, stack, individual UID or display name**. New-game actual starting items are silently known. Starting a game or loading/migrating a save emits no acquisition event.

Every actual successful positive acquisition may add `result.acquisitions`:

```
[{event_id, kind:"item"|"insect", item_id OR species,
  name, content_id:String|null, quantity,
  qualities:[{quality,quantity}], first:bool}]
```

Event IDs bind save identity, host command sequence, kind and stable ID. Names/content bindings are actual configured metadata. Item qualities are 0–3; insects can be 0–4, including orange. Counts are positive finite whole numbers, and quality groups are unique and sum exactly to the event quantity. JSON-restored whole floats are accepted as integers, never bool/string coercion.

The top response already carries `ok`, `applied_now`, `request_seq`, `save_id`. UI may animate only a successful newly applied receipt in the currently active load lease. A replay may return its original `first:true` result, but always has `applied_now:false`; it must not animate or re-grant. No event is attached to ordinary unrelated results. Strict `last_fish` and four-field `last_battle` summaries remain separate from presentation events. There are no new sounds or combat rewards.

## Resource transaction boundary

`SessionLedger.preview_resources` is a disposable resource-only dry run using the **same InventoryLedger implementation, definitions and limits** as the final transaction. It never adopts live state or persists a second resource ledger. The final complete SequencedLedger commit still validates identity, revision, domains, resource capacity, receipt windows and save limits.

Item presentation uses total **net positive item-ID count** between real pre/post resource snapshots. A pure same-ID quality replacement emits nothing. Same-ID quantities are grouped, not one animation per unit. If a future transaction both removes and adds different qualities of the same ID, the net positive count budget is attributed to positive quality changes highest-first. This is an explicitly provisional **presentation-only** convention, not a source economic rule or a change to actual inventory. Existing recipes consume different IDs from their outputs.

Actual new insect registration emits a separate species event, never a fake inventory item. A paid miss, zero gathering drop, canceled/discarded activity, insufficient resources or full bag emits nothing and does not mark first. Candidate history and receipt are in the **same atomic domain/resource commit**. Failed command/capacity/required-autosave validation publishes neither history nor presentation. A later paid capacity repair retains deterministic drop/RNG; its successful retry can still be first.

Explicit metamorphosis keeps the same individual. It silently records the actual resulting species as known and retains existing metamorphosis feedback; it is not another capture or acquisition event and adds no new reward/XP.

A failed manual save does not undo an already-successful item transaction: live resource and history remain together, and the old target file is preserved. Loading an intentionally older save restores both resources and history to that timeline. Normal command receipt retirement does not erase the bounded known-ID sets.

## Honest old-save migration

The new full v11 reader/profile is fixed and hash-pinned. Earlier v6–v10 documents are fully validated through the pinned chain into exact fixed v11; native v11 is fully validated directly. Only then is acquisition history added. Old resources, RNG, insect lineage, social history, named/generic diary pages and original receipts are untouched. Input files are never overwritten, and current v12 full external validation runs before publishing the load.

Known facts come from actual held inventory, catalog, existing insects and validated source lineage, valid last-day losses, and strictly recognized retained physical trade/harvest/gather/craft/feed records. Unrecognized or already-retired records are not guessed. Remaining IDs in the frozen v11 baseline (111 items / six insect species) are **uncertain, not known**. This intentionally uniform pre-feature baseline also keeps equivalent older conversion chains equivalent.

When a legacy-uncertain ID is next genuinely acquired, it receives short stow (`first:false`) and only then moves into known. This avoids falsely claiming a historical first for an old sold/eaten item. The tradeoff is that old saves may miss an overhead celebration for an existing-baseline item they truly never owned; this limitation is explicit. Truly new IDs introduced after that baseline can celebrate normally. New games have no uncertainty restriction.

External current saves validate map types, identities, overlap, consistency with current positive facts and acquisition receipts (farm/sequence binding, quantity/quality totals, metadata). `first` is checked against durable first-sequence provenance, not inferred from today’s known set. Event counts and quality groups must exactly match independently derived physical host outcomes: actual trade, harvest, fruit/animal product, gather, crafting/quest reward, or deterministic captured insect. Returned animal tools are excluded. Refill records its actual refill quantity; cooking uses the unchanged configured recipe. These checks also run before publishing new acquisition-bearing commands. A malformed load leaves active Fishing/Arena objects and the current ledger untouched. Internal save preparation can silently preserve directly observable current facts, never invent an unknown historical acquisition or animation.

## Tests and scope

Focused planner, application and migration tests live in `tests/test_game_acquisition*.gd`; genuine frozen v11 fixtures and fixed reader tests are separate. Explicit inventory fixtures are labeled; natural farm/fishing/net/paid-shop/crafting routes are distinguished from those boundary fixtures. Final scoped/independent/UI/whole-gate results will be recorded at the frozen handoff, not inferred from prototype tests.

An initial independent probe found that shape-only event validation accepted contradictory quantity/quality and flipped first flags without changing resources. The original failing evidence is retained; the unpublished v12 format was strengthened with the above provenance and physical-outcome checks rather than treating contradictory metadata as acceptable. This does not make an offline checksum an anti-cheat signature: coordinated rewriting of an entire save is a separate threat model.

### Owner checkpoint (2026-10-28, before independent whole gate)

- Repaired receipt semantics: 16 affected runtime suites, **7,239 checks / 0 failures**, verbose diagnostic scan clean. This includes actual shopping, farming, fruit/animal collection, source mutation, capture, fishing, craft/cooking, quests, failure recovery and retained older migrations.
- Final pure-planner boundary extension: **115 / 0**, including rejecting reserved initial sequence 1; this supersedes the earlier 113-check unit within those 16 suites and is not a second aggregate.
- Acquisition migration: **4,971 / 0** focused; **5,266 / 0** including real aged day337 v6/v10 routes (inclusive, not additive). Fixed v11 reader: **1,399 / 0**, including private relocation/integrity checks and a completion sentinel.
- Earlier 39-suite owner run had three outdated v11-only test expectations and one temporary-reader global-class relocation error; it was **not** a whole pass. Exact history/version assertions and the private relocation fixture were corrected without loosening resource/history comparisons. Original failure logs remain available. One later append-indentation parse error was corrected before the affected reruns.
- Independent runtime audit, UI cold gate and whole-project/actual-GUI acceptance are separately owned and reported; none is inferred from these owner results. Parent alone performs selective main/checkpoint publication.

The private planner accepts command sequences ≥2: sequence 1 belongs to silent initial state. Its own successful result therefore always satisfies the same first-provenance validator. This is an internal consistency guard, not an extra gameplay restriction.
