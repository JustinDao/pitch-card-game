# Duel loop: testing

**Updated:** 2026-12-03 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] Every card UID stays in exactly one valid zone across 10,000 random legal actions across all 4 Heroes with total card count fixed at 49 (48 deck cards + 1 ephemeral *Surge Cell*). *(`tests/test_runner.gd` › `test_random_bot_10000_actions_zone_invariants`)*
- [x] Ephemeral *Surge Cell* vanishes to `Zone.EXILED` both when guarding an attack and when channeled for `+1 Common Charge` (without triggering Sync), never entering Deck or Scrap. *(`tests/test_runner.gd` › `test_overclock_sync_chamber_undo_and_concede`)*
- [x] Public rival channel batches group multi-card channels into turn sections sorted alphabetically so exact intra-turn stack order stays hidden, and partial draws decrement `slot_uids` without leaking which card entered Hand. *(`tests/test_runner.gd` › `test_rival_channel_sections_and_new_heroes`)*
- [x] Fisher–Yates shuffle over 24,000 4-card trials hits all 24 permutations with chi-square `< 41.6`. *(`tests/test_runner.gd` › `test_shuffle_uniformity_chi_square`: chi-square `25.12`)*
- [x] Identical seed and AI inputs replay to identical SHA-256 state hashes on every step. *(`tests/test_runner.gd` › `test_deterministic_seed_replay`)*
- [x] Flipping a lethal Chamber Counter KOs the Attacker before Attack damage resolves. *(`tests/test_runner.gd` › `test_overclock_sync_chamber_undo_and_concede`)*
- [x] Conceding ends the match immediately with zero action locks. *(`tests/test_runner.gd` › `test_overclock_sync_chamber_undo_and_concede`)*
- [x] 300 AI-vs-AI matches complete with 0 hangs, average ~7.8 rounds (`15.5` half-turns), `60.0%` P1 winrate (`54.0%` across 400-game sweep), and `100.0%` Cycle 2 reach rate. *(`tests/test_runner.gd` › `test_ai_balance_simulation`)*

## Playtest checks

1. Launch the game, play a full match as Sera (Going 1st) and Kade (Going 2nd), and verify Turn-1 hand refill, single-step Guarding, Chamber Flush/Set, and Cycle 2 draws feel clear and responsive.

## History

- 2026-12-02: criteria written and verified via headless Godot 4.3 runner.
