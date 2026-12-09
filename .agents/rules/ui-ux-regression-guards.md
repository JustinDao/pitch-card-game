---
trigger: glob
globs: src/ui/**/*.gd, src/core/**/*.gd, tests/**/*.gd
description: Mandatory UI/UX, drag-and-drop, grid stability, stat-plate, and symbol-purity invariants for OVERCLOCK. Apply whenever editing UI widgets, DuelScreen, CardWidget, Gallery, Deckbuilder, or Tutorial.
---

# OVERCLOCK UI/UX Regression Guards

Whenever modifying card rendering, drag-and-drop, Arena layout, Gallery, Deckbuilder, or Tutorial flows, enforce these invariants and verify with `bash tools/check_build.sh`:

1. **Dragged Cards MUST Escape Ancestor Clipping (`top_level = true`):**
   - `HandScroll` (`ScrollContainer`) and `arena_panel` enforce `clip_contents = true` in Godot 4.
   - Any draggable `CardWidget` MUST set `top_level = true` (capturing `global_position` and `size`) and `z_index >= 90` in `_begin_drag()`, interpolate in global viewport coordinates while dragging, and restore `top_level = false` in `_finish_drag()` and `animate_snap_to_slot()`.
2. **Unplayable Drag Zone Stability:**
   - When a dragged card can be Channeled but NOT Played, keep `drag_play_zone.visible = true` with `modulate.a = 0.0` so `drag_chan_zone` never stretches across the Arena.
3. **Static Grid Cards (`allow_hover_tilt = false`):**
   - Cards rendered inside `HFlowContainer` or `GridContainer` (Card Gallery, Deckbuilder) MUST set `allow_hover_tilt = false` so hovering never shifts or jumps grid rows.
4. **Uniform Card & Chamber Sizing:**
   - Every `CardWidget` at `1.0` scale MUST measure `228×356` with `0` clipped rules text across all 136 cards.
   - `chamber_holder` and its Empty / Populated / Staged-to-Guard states MUST stay locked to `228×356` (`228×378` including header).
5. **Buffed/Discounted Stat Plate Parity:**
   - Discounted Cost, Buffed Power, and Buffed Guard MUST turn emerald green with a delta badge (`-N` / `+N`), and persist on cards shown in the Arena (`COMBAT_GUARD` and post-combat spotlight).
6. **Strict 1-to-1 Symbol Vocabulary:**
   - `⚡` = **Actions / Chain** only.
   - `●` = **Charge / Channel** only (never `⚡`, never `◆`).
   - `★` = **Overclock** only.
   - `⚔` = **Attack / Power** · `🛡` = **Guard / Shield**.
7. **Mandatory Verification Gate:**
   - Run `bash tools/check_build.sh` (which runs `test_runner.gd`, `test_ui_smoke.gd`, `test_ux_regressions.gd`, `test_tutorial.gd`, and `test_online_relay.gd`) and require `0` failures and `0` script/shader errors before shipping.
