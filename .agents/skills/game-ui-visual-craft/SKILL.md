---
name: game-ui-visual-craft
description: >
  Visual design craft for video game HUDs, menus, and tactical card games: Squint Test hierarchy,
  Gestalt proximity grouping, 4px/8px spacing grids, uniform control heights, asymmetric pill
  padding, CTA state contrast, and semantic color-channel separation. Synthesizes open-source
  patterns from `game-ui-design`, `designer-skills/visual-hierarchy`, `ui-ux-pro-max`, and
  tactical CCG standards (Slay the Spire / Legends of Runeterra).
---

# Game UI Visual Craft

Pair with `game-ui-ux` (layout/focus/accessibility) and `godot-ui-control` (Control-node API).
This skill owns **visual polish**: making HUDs and menus look intentional, calm, and readable in
under 200ms.

## 1. The Squint Test & Visual Hierarchy
Blur your eyes at any screen. You should immediately distinguish 3 tiers:
1. **Primary (Brightest / Highest Contrast):** Active threat, HP/Shield state, playable cards, and
   the single primary CTA (e.g., glowing **End Turn** when out of Actions, or **Start Duel**).
2. **Secondary (Medium Contrast):** Active resources (Action gem, Charge orbs, Signature button).
3. **Tertiary Chrome (Low Noise / Recessed):** Utility buttons (`Scrap`, `Log`, `Codex`, `Menu`),
   passive counters (`Deck`, `Turn`), and inactive dividers. **Never give utility chrome the same
   bright accent border as gameplay CTAs.**

## 2. Uniform Control-Height Rhythm & 4px/8px Grid
- **One control height per bar:** Every button, stat chip, and resource pill in a horizontal HUD
  bar must share one exact height (e.g., `36px`) and `SIZE_SHRINK_CENTER` vertical alignment.
  Never let buttons stretch to `54px` while adjacent pills float at `26px`.
- **Asymmetric pill padding:** Text-bearing pills and buttons need more horizontal breathing room
  than vertical padding (`pad_x = 12–14px`, `pad_y = 4–6px`). Never use equal `4px` padding on
  all sides of a pill.
- **Gestalt proximity grouping:** Use tight spacing (`4–6px`) *inside* a cluster (e.g., HP bar +
  Shield badge, Charge count + Charge orbs) and wider spacing (`12–16px`) or a subtle `1px`
  divider *between* distinct functional groups (`Hero Identity` | `Turn Economy` | `Turn Actions`).

## 3. Tactical Card-Game HUD Standards
- **HP & Shield Layering:** Render HP as an animated `ProgressBar` with a 3-step health ramp
  (Emerald `>55%`, Amber `31–55%`, Crimson `≤30%`). Layer Shield directly onto the HP bar (cyan
  outer rim on the HP bar + docked `🛡 X` badge matching the bar's exact height).
- **Binary Resource Legibility:** Available Actions and playable Signatures glow with clear fill
  + border contrast; spent/unplayable states desaturate cleanly.
- **Smart End-Turn Signifier:** Keep `End Turn` calm while the player still has Actions; light it
  up as the primary green CTA once `0 Actions` remain.

## 4. Semantic Color-Channel Separation
Every gameplay channel on a dark (`#101522`–`#182032`) surface must stay `>= 4.5:1` WCAG contrast
and at least `45°` apart in hue from adjacent channels:
- **Attack / Power:** Coral-Orange (`#fb923c`, ~27°)
- **Guard / Shield:** Sky Cyan-Blue (`#38bdf8`, ~199°)
- **Technique:** Luminous Orchid (`#f0abfc`, ~292°)
- **+1 Action / Ready:** Emerald Mint (`#34d399` / `#6ee7b7`, ~158°)
- **Overclock / Gold Accent:** Amber-Gold (`#ffbe0b`, ~44°)
- **Danger / Low HP:** Crimson (`#ef4444`, ~0°)
