# Card mechanics: implementation

**Updated:** 2026-12-03 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

Cards and Heroes are modeled as `CardDef` and `HeroDef` resources registered in `CardCatalog`. Runtime copies use lightweight `CardInstance` objects so per-match **Overclock** mutations never leak back into static card templates. Card effects execute through a single declarative `ops` interpreter in `DuelEngine._resolve_ops()`.

## Code map

| File / module | Role in this feature |
|---|---|
| `src/core/card_def.gd` | Static card schema, Sync/Overclock/Chamber fields, and declarative `ops` array |
| `src/core/hero_def.gd` | Hero schema, Signature parameters, and 12-card starter deck list |
| `src/core/card_instance.gd` | Mutable `overclock_stacks`, `get_effective_cost()`, `get_base_power()`, and `get_effective_guard()` |
| `src/core/card_catalog.gd` | Registers all 56 deck cards (`4 × 12` Hero-style + `8` `Common`), *Surge Cell*, 4 Heroes, and `is_card_legal_for_hero()` |
| `tools/balance_profiler.gd` | Headless round-robin balance & problematic-card telemetry (`OH IWD`, `Play Lift`, `[DEAD PLAY]`) |

## Data and config

- **Config constants (`DuelTypes`):** `MAX_OVERCLOCK_STACKS` (`2`).
- **Persistence:** None in M1.

## Deviations from design

Empty — matches `design.md`.

## History

- 2026-12-02: implemented in M1.
