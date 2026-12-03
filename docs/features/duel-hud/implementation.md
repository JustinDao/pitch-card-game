# Duel HUD: implementation

**Updated:** 2026-12-03 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

Built with responsive `Control` containers (`HBoxContainer`, `VBoxContainer`, `MarginContainer`, `ScrollContainer`, `GridContainer`) under `scenes/main.tscn` so the layout adapts across 16:9, 16:10, and 21:9 aspect ratios. `CardWidget` exposes explicit `Play` and `Channel +N` context buttons (plus Right-Click channel and Guard toggle) so all three card actions are discoverable without hidden gestures.

## Code map

| File / module | Role in this feature |
|---|---|
| `scenes/main.tscn` | Root Full-Rect `Control` mounting `DuelScreen` |
| `src/ui/duel_theme.gd` | Dark *Arcane*-punk `Theme`, `StyleBoxFlat` builders, and high-contrast focus borders |
| `src/ui/card_widget.gd` | Reusable multi-use card widget (Cost, Style, Charge, Overclock badge, Play/Channel/Guard controls, static preview mode) |
| `src/ui/duel_screen.gd` | Event-driven board layout, 4-Hero selector, Rival Channel Stack Sections, Personal Cycle Tracker, floating hover card preview, hidden-by-default BBCode Combat Log modal, Card Codex modal, Scrap modal, and Concede menu |

## Data and config

- **Config constants:** `project.godot` `[display]` `viewport_width = 1920`, `viewport_height = 1080`, `stretch/mode = "canvas_items"`, `stretch/aspect = "expand"`; `AI_STEP_DELAY_SEC = 0.42`.
- **Persistence:** None in M1.

## Deviations from design

- Card interaction uses 1-click `Play` / `Pitch +N` buttons (plus Left-Click / Right-Click) rather than drag-and-drop in M1 for snappy zero-misclick greybox playtesting.

## History

- 2026-12-02: implemented in M1.
