# Overclock — Architecture

**Updated:** 2026-12-03 · [GDD](GDD.md)

## 1. Stack

| | |
|---|---|
| Engine / framework | Godot 4.3.stable (`Forward Plus`) |
| Language | Strictly typed GDScript 2.0 (`untyped_declaration` & `inferred_declaration` warnings enabled) |
| Target runtime | macOS / Windows desktop (`1920×1080` base viewport, `canvas_items` / `expand` stretch) |

## 2. Structure

```text
scenes/main.tscn (DuelScreen Control)
  ├── Hero Select Modal ──► DuelEngine.start_match(hero_0, hero_1, seed)
  ├── Active 1v1 Duel Loop (event-driven via DuelEngine.state_changed & log_added)
  │     ├── Human Input (Play / Pitch / Undo / Guard / Chamber / Concede)
  │     └── DuelAI.step(engine, AI_IDX) on 0.42s SceneTreeTimer cadence
  └── Scrap Inspector & Match Menu / Results Overlay
```

`DuelEngine` is a pure `RefCounted` simulation object with zero `Node` or rendering dependencies so headless tests, balance bots, and future authoritative PvP servers run the exact same code as the UI.

## 3. Module map

| Module / folder | Responsibility | Used by features |
|---|---|---|
| `src/core/duel_types.gd` | Enums (`Zone`, `Style`, `CardType`, `TurnPhase`), match constants, palette helpers | [duel-loop](features/duel-loop/implementation.md), [card-mechanics](features/card-mechanics/implementation.md), [duel-hud](features/duel-hud/implementation.md) |
| `src/core/card_def.gd`, `hero_def.gd` | Static `Resource` schemas for cards and Heroes | [card-mechanics](features/card-mechanics/implementation.md) |
| `src/core/card_catalog.gd` | Registry building all 56 deck cards (`4 × 12` Hero-style + `8` `Common`), *Surge Cell*, and 4 Hero kits | [card-mechanics](features/card-mechanics/implementation.md) |
| `src/core/card_instance.gd`, `player_state.gd` | Per-match mutable card & Hero zone/charge/cycle state (including `public_channel_batches`) | [duel-loop](features/duel-loop/implementation.md), [card-mechanics](features/card-mechanics/implementation.md) |
| `src/core/duel_engine.gd` | Deterministic turn/combat state machine, single effect interpreter, invariant & state-hash checks | [duel-loop](features/duel-loop/implementation.md), [card-mechanics](features/card-mechanics/implementation.md) |
| `src/ai/duel_ai.gd` | Utility-scored rival evaluating all `2^N` Guard subsets, On-Hit threats, Sync/Spell-Weave/Revenge, and Overclock scaling | [duel-loop](features/duel-loop/testing.md) |
| `src/ui/duel_theme.gd`, `duel_icon.gd`, `card_emblem.gd`, `card_widget.gd`, `duel_screen.gd` | *Arcane*-punk `Theme`, Syndicate Style & Card Type iconography, `512×288` card-art frames (with vector emblem fallback), `.gdshader` foil/backdrop/ward VFX, hover/deal tweens, trauma shake, Rival Channel Sections, and modals | [duel-hud](features/duel-hud/implementation.md) |
| `assets/art/`, `assets/shaders/` | `512×512` Hero portraits, `512×288` Card illustrations (`asset-manifest.json`, `art-direction-brief.md`), and Godot 4 `canvas_item` shaders (`overclock_foil`, `arena_backdrop`, `portrait_frame`) | [duel-hud](features/duel-hud/implementation.md) |
| `tools/balance_profiler.gd` | Headless round-robin balance & problematic-card telemetry runner (`OH IWD`, `Play Lift`, `[DEAD PLAY]`) | [card-mechanics](features/card-mechanics/testing.md) |

## 4. Cross-cutting conventions

- **Events / messaging:** `DuelEngine` emits `state_changed`, `log_added(entry)`, and `match_ended(winner_idx, reason)`. `DuelScreen` refreshes only on signal emissions (never polling in `_process()`).
- **Config and tuning:** Match-level constants live in `DuelTypes`; per-card stats and operations live in `CardCatalog`.
- **Randomness:** Each `DuelEngine` owns an isolated `RandomNumberGenerator` seeded in `start_match()`. Shuffles use unbiased inclusive Fisher–Yates (`rng.randi_range(0, i)`), never global `Array.shuffle()`.
- **Rendering / UI layering:** 100% `Control` + `Container` layout (`HBoxContainer`, `VBoxContainer`, `MarginContainer`, `ScrollContainer`); focus is restored via `_restore_default_focus.call_deferred()` after container rebuilds.

## 5. File layout

```text
project.godot          # Godot 4.3 config (1920x1080 canvas_items/expand)
scenes/main.tscn       # Entry scene mounting DuelScreen
src/core/              # Headless deterministic rules, card data, and zones
src/ai/                # Utility-scored AI opponent
src/ui/                # Theme, CardWidget, and DuelScreen HUD
tools/                 # Headless balance & problematic-card telemetry profiler
tests/test_runner.gd   # Headless SceneTree test & balance simulation runner
docs/                  # GDD, ARCHITECTURE, and feature specs
```

## 6. Testing and tooling

Run all static, rule, fuzz, balance, and multi-resolution UI checks headlessly:

```bash
GODOT="/Applications/Godot.app/Contents/MacOS/Godot"
"$GODOT" --headless --path . --import
python3 .agents/skills/godot-nodes-scenes/scripts/check_godot_project.py .
"$GODOT" --headless --path . --script res://tests/test_runner.gd
bash .agents/skills/balance-auditor/scripts/run_audit.sh --pair-games=600
```
