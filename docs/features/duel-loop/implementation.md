# Duel loop: implementation

**Updated:** 2026-12-03 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

Implemented as a pure `RefCounted` state machine (`DuelEngine`) decoupled from Godot scene nodes. Auto-skips `END_CHANNEL_STACK` when 0–1 (or identical) non-ephemeral cards were channeled and `END_CHAMBER` when both Hand and Chamber are empty so turns stay fast.

## Code map

| File / module | Role in this feature |
|---|---|
| `src/core/duel_types.gd` | `Zone` and `TurnPhase` enums plus match constants |
| `src/core/player_state.gd` | Per-player zone arrays, Charge pips, Undo Channel stack, `known_bottom_uids`, and `public_channel_batches` |
| `src/core/duel_engine.gd` | Turn phases, Fisher–Yates shuffle, single-pass `submit_guard()`, Chamber Counter preemption, stalemate tiebreaker, and `check_zone_invariants()` |
| `src/ai/duel_ai.gd` | Utility-scored opponent driving `COMBAT_GUARD`, `MAIN`, `FLICKER_PEEK`, `END_CHANNEL_STACK`, and `END_CHAMBER` |

## Data and config

- **Config constants (`DuelTypes`):** `STARTING_HP` (`20`), `DECK_SIZE` (`24`), `COPY_LIMIT` (`2`), `HAND_SIZE` (`4`), `CHAMBER_CAPACITY` (`1`), `MAX_EMPTY_PASS_TURNS` (`4` half-turns).
- **Persistence:** None in M1 skirmish (in-memory match state).

## Deviations from design

Empty — matches `design.md` after D-007 update.

## History

- 2026-12-02: implemented in M1.
