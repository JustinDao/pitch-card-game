# Card mechanics: testing

**Updated:** 2026-12-03 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] All 4 Heroes (*Sera*, *Kade*, *Lyra*, *Vane*), their 24-card starter decks, and universal `Common` card legality rules load cleanly, and mutating `overclock_stacks` on one `CardInstance` leaves other copies untouched. *(`tests/test_runner.gd` › `test_catalog_integrity`)*
- [x] Channeling a `Hex` card discounts *Core Slam* (`Sync [Hex]`) from `3` to `2` Charge, while *Lyra*'s `Spell-Weave` + `Arcane Volley` and *Vane*'s `Revenge` trigger accurately. *(`tests/test_runner.gd` › `test_overclock_sync_chamber_undo_and_concede`, `test_rival_channel_sections_and_new_heroes`)*
- [x] Channel-stacking *Overdrive Meteor* at End Phase increments `overclock_stacks` and permanently increases its base Power from `5` to `8`. *(`tests/test_runner.gd` › `test_overclock_sync_chamber_undo_and_concede`)*
- [x] Full 4,800-match round-robin audit (`800` per pair, alternating Going 1st/2nd) lands all 4 initial Heroes inside the `48%–52%` target band (`Sera 48.3%`, `Kade 49.7%`, `Lyra 51.0%`, `Vane 51.0%`; every pairwise matchup within `45.0%–55.0%`) with flattened internal `OH IWD` spreads and `0` `[DEAD PLAY]` flags. *(`tools/balance_profiler.gd`)*

## Playtest checks

1. Pitch *Volt Uppercut* or *Overdrive Meteor*, reach Cycle 2, and confirm its `[+1 OC]` badge and boosted Power resolve cleanly in combat.

## History

- 2026-12-02: criteria written and verified via headless Godot 4.3 runner.
