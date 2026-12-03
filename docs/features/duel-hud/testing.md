# Duel HUD: testing

**Updated:** 2026-12-03 · [Design](design.md) · [Implementation](implementation.md)

## Acceptance criteria

- [x] Every visible non-scroll `Control` (including the 4-Hero selector, live board, Combat Log modal, and Card Codex modal) fits inside viewport bounds at `1920×1080`, `2560×1080`, and `1920×1200` with 0 off-screen overflows. *(`tests/test_runner.gd` › `test_ui_layout_and_focus_multi_res`)*
- [x] Combat Log is hidden by default (`not ui.log_modal.visible`) and toggles cleanly via the top-bar `Combat Log (N)` button. *(`tests/test_runner.gd` › `test_ui_layout_and_focus_multi_res`)*
- [x] Keyboard/gamepad focus (`gui_get_focus_owner()`) is non-null on Hero Select open and preserved across card channel rebuilds on the live board. *(`tests/test_runner.gd` › `test_ui_layout_and_focus_multi_res`)*
- [x] Rival Channel Stack Sections (`§1`, `§2`, …), Hero portraits, vector card emblems, and Personal Cycle Tracker render cleanly without clipping or shader/polygon errors (`208/208` headless checks). *(`tests/test_runner.gd` › `test_art_assets_shaders_and_game_feel`; visual frame check 2026-12-03 via Godot `--write-movie` at `1440×810`)*

## Playtest checks

1. Open `Overclock` in Godot 4.3, test switching Heroes, inspecting Scrap piles, undoing a pitch, reordering 2 distinct pitched cards at End of Turn, and conceding via `Menu / Concede` (`Esc`).

## History

- 2026-12-02: criteria written and verified via headless runner + Vulkan frame capture.
