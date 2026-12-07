---
trigger: model_decision
description: Tactile button craft, semantic CTA tiers, and consistency rules for OVERCLOCK. Apply whenever adding, restyling, or reviewing buttons across any UI screen, modal, or HUD.
---

# Tactile Button Craft & Consistency Standards

OVERCLOCK's buttons must feel like **physical arcane-punk game switches** — never flat desktop-app or "Magic Online" rectangles.

## 1. Single Source of Truth (`DuelTheme`)
- Never hand-roll ad-hoc flat `StyleBoxFlat` overrides for standard buttons.
- All default `Button`s inherit tactile 3D beveled styles (`border_width_bottom = 3` normal/hover → `1` on press) from `DuelTheme.build_theme()`.
- Use `DuelTheme.style_action_button(btn, variant, use_display_font, corner_radius)` for every semantic action button, or `DuelTheme.make_beveled_box(...)` for Hero-accented Signature medallions.

## 2. Five Semantic Button Tiers
Keep color-to-intent 100% consistent across `SplashMenu`, `BattleSetupScreen`, `DeckbuilderScreen`, `DuelScreen`, and all modals:
- **`&"primary"` (Emerald Glow + Display Font):** Forward/confirm primary CTAs (`⚔ BATTLE`, `⚔ START DUEL`, `END TURN ▸` when out of Actions, `Confirm Guard`, `Save Deck`).
- **`&"accent"` (Arcane Gold/Brass + Display Font):** Special/progression or secondary positive actions (`✦ DECKBUILDER`, `👑 GAUNTLET`, `END TURN` with Actions left, `↺ Undo`, `👑 Next Rival →`).
- **`&"info"` (Sapphire Glow):** Learning, defensive, or reference actions (`? TUTORIAL`, Guard toggles).
- **`&"danger"` (Crimson Glow):** Destructive or high-stakes actions (`Take Damage`, `Concede`, `Delete Deck`).
- **`&"neutral"` (Beveled Slate-Brass):** Utility/navigation controls (`Scrap`, `Log`, `Codex`, `Panel`, `Menu`, `Settings`, `Back`, `Quit`).

## 3. Physical Press Feedback & Honesty
- **3D Press Depress:** Every interactive game button uses a thicker bottom border lip (`3–4px`) that depresses to `1–2px` on `pressed` (`pad_y + 1`) so clicks feel tactile.
- **No Misleading Caps or Flat Disabled States:** Disabled buttons should look recessed (`1px` muted border, dark slate fill, `#56617a` label) and never glow. Resource meters (like Charge) must never show a fixed number of empty slots if the mechanic has no cap.
- **Card Size Contract:** Inside `CardWidget`, keep compact `Play` / `Chan +X` buttons within the `228 × 356` card budget verified by `tests/test_ui_smoke.gd`.

## 4. Unified Tooltip & HUD Symmetry Standards
- **Never Use Long Single-Line Native `tooltip_text`:** Native Godot `tooltip_text` does not word-wrap and stretches across the screen over other controls. Always use `_wire_hud_tooltip(ctrl, title, body, accent_col)` (which renders the unified `248px` word-wrapped obsidian-glass reminder card above/below the hovered HUD control) so card keyword reminders and HUD tooltips look 100% identical.
- **Mirrored Player / Rival HUD Bars:** The top Rival bar and bottom Player bar must mirror the exact same structure, icon language, order, and sizing (`50×50` Portrait + Nameplate/Deck/Revenge/HP → Divider → Signature Medallion + Action Gem + Charge Core Rail → Divider → Utility buttons).

## 5. Readable Typography Scale & Line Measure (`better-typography`)
- **Size Floors:** Long-form reading prose (Hero lore, playstyles, Signature rules, modal/tutorial copy) starts at **`17px`** (`16px` global theme default); compact UI controls/badges stay at `13–15px` (never sub-`12px` for readable labels).
- **Line-Height:** Multi-line body copy uses generous breathing room (`line_spacing = 5–6` on `Label`, `line_separation = 5` on `RichTextLabel`, targeting `~1.45–1.55×` line-height).
- **Measure Cap (`60–75 chars/line`):** Never stretch prose across a full 1000px panel; split wide dossier/description panels into 2 columns or cap container width so lines stay comfortably scannable.


