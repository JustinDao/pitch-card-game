# Duel HUD: implementation

**Updated:** 2026-12-03 · [Design](design.md) · [Testing](testing.md) · [Architecture](../../ARCHITECTURE.md)

## Approach

Built with responsive `Control` containers (`HBoxContainer`, `VBoxContainer`, `MarginContainer`, `ScrollContainer`, `GridContainer`) under `scenes/main.tscn` so the layout adapts across 16:9, 16:10, and 21:9 aspect ratios. `CardWidget` exposes explicit `Play` and `Channel +N` context buttons (plus Right-Click channel and Guard toggle) so all three card actions are discoverable without hidden gestures.

## Code map

| File / module | Role in this feature |
|---|---|
| `scenes/main.tscn` | Root Full-Rect `Control` mounting `DuelScreen` |
| `src/ui/duel_theme.gd` | Dark *Arcane*-punk `Theme`, `StyleBoxFlat` builders, and high-contrast focus borders |
| `src/ui/duel_icon.gd` | Crisp vector Syndicate Style crests (`Hex`, `Brawl`, `Shadow`, `Chem`, `Common`) and Card Type / Combat glyphs (`Attack`, `Technique`, `Chamber Counter`, `Guard`, `Signature`) plus cached `Button.icon` textures |
| `src/ui/card_emblem.gd` | Procedural multi-layered vector art plate fallback rendering Syndicate crests and 11 weapon/spell silhouettes |
| `src/ui/card_widget.gd` | Reusable multi-use card widget with widescreen `512×288` painterly art frame (`CardEmblem` fallback), `DuelIcon` Style/Type/Sync/Guard badges, Overclock holographic foil shader, and `create_tween()` hover/deal animations |
| `src/ui/duel_screen.gd` | Event-driven board layout, Hero portraits, Combat Clash arena display, trauma screen shake, floating damage/shield/block popups, Rival Channel Sections, hover preview, hidden Combat Log, and Card Codex |
| `assets/art/`, `assets/shaders/` | `512×512` Hero portraits + `asset-manifest.json` + `overclock_foil.gdshader`, `arena_backdrop.gdshader`, and `portrait_frame.gdshader` |

## Data and config

- **Config constants:** `project.godot` `[display]` `viewport_width = 1920`, `viewport_height = 1080`, `stretch/mode = "canvas_items"`, `stretch/aspect = "expand"`; `AI_STEP_DELAY_SEC = 0.42`.
- **Persistence:** None in M1.

## Deviations from design

- Card actions use 1-click `Play` / `Chan +N` buttons (plus Left-Click / Right-Click), while **click + hold (`160ms` or `7px` drag)** on any hand card lifts and smoothly reorders your hand with FLIP neighbor slide tweens.

## History

- 2026-12-02: implemented in M1.
