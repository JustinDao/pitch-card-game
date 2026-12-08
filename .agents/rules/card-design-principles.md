---
trigger: model_decision
description: Card design, power-curve, terminology, visual hierarchy, and Syndicate art-style rules for this 1v1 tactical card game. Apply whenever adding, reworking, auditing, or balancing cards, Heroes, or card UI.
---

# Card Design Principles (20-HP Tactical Baseline)

## 1. Core Resource & Value Economy (20-HP, 1-Action Baseline)
- **Action Economy (`1 Action` per turn + `⚡ Chain`):**
  - Each player starts their turn with **1 Action**. Playing a card or Signature spends 1 Action unless it carries **`⚡ Chain`** (gains `+1 Action` after resolving).
  - `⚡ Chain` is worth **`~1` Power/value** on Attacks. Most Techniques and 0-Cost Attacks grant `⚡ Chain`, while 2–3 Cost finishers are turn-ending closers.
  - **Hero Signatures (`1/turn`):** Turn-ending closers by default (`Cost 2: 3–4P` or `Cost 1: 1–2P`). Putting `⚡ Chain` on a Signature is a huge tempo multiplier (`+15–25pp` WR) and must be restricted to low-Power `1 Power` pokes (e.g., Kade's *Flicker Cut*: `Cost 1, 1 Power, ⚡ Chain`).
- **Turn-1 Fairness Rule:** P1 starts with 4 cards (0 Charge); P2 starts with 4 cards + *Surge Cell* (Ephemeral `4G`, `+1 Common Charge`).
- **Baseline (`0 Cost`, `+1 Channel` — Red Payoff):**
  - Vanilla benchmark is **3 value**: `3 Guard`, OR `3 Power` Attack, OR `~2–3` Technique value (e.g., `Shield 2` + small upside, or `Next Attack +2 Power`).
  - Conditional/setup payoffs (`Sync`, `Chambered`, `Overclock`, `Revenge`, `Spell-Weave`) may push `+1` (or `+2` for risky setup) above baseline.
- **Cost Curve (`+1 Channel` baseline):**
  - `0 Cost`: `3 Power` baseline (`4P` conditional).
  - `1 Cost`: `4 Power` + effect (or `5 Power` vanilla).
  - `2 Cost`: `5–6 Power` baseline (cap total burst around `6–7 Power` — avoid `8–10P` spikes in a 20-HP game).
  - `3 Cost`: `7 Power` baseline (or `7P` with `-1 Cost` Sync).
- **High-Profit Attack Guard Tax:** Attacks with above-rate offense, `Chain` + On-Hit upside, or strong disruption/Shield-piercing effects should carry **`2 Guard`** (instead of `3 Guard`) so aggressive decks pay a real defensive tradeoff for packing high-profit threats.
- **Channel (Pitch) Tax — Higher Channel = Weaker On-Board Stats:**
  - **`+1` Channel (Ember `● +1` — Payoff):** Full baseline stats (`3G` standard, full Power/Effect).
  - **`+2` Channel (Amber-Gold `●● +2` — Hybrid):** `-1` value vs `+1` Channel (typically `2G`, `-1 Power`, or `-1` effect).
  - **`+3` Channel (Cyan-Blue `●●● +3` — Battery):** `-2` value vs `+1` Channel (`2G` + modest play effect like `0C 1–2P`, `1C 2P`, `2C 3P`, or `Shield 1`). Every Hero starter deck should carry ~3 `+3` Channel cards (25% batteries) to fuel `2–3 Cost` plays and Signatures.
- **Card Draw Valuation:**
  - Drawing 1 card is worth **`~3` value** (`Draw 2` = `6` value → must cost `2 Charge`).
- **No Strictly-Worse-Than-Channeling Cards:**
  - Never print a card whose un-Overclocked `on_play` effect simply gains less Charge than Channeling that same card (e.g., do not put `Gain +1 Charge` on a `+2`/`+3` Channel card without a distinct non-Charge effect). Playing a card must always do something meaningfully different from Channeling it.

## 2. Counter & Interaction Rules
- **No Direct HP Damage or Flush Chamber on Counter:** Counter triggers are unpreventable by the attacker and must **never** deal direct HP damage or **Flush enemy Chamber** (non-interactable blowout).
- **Draw-1 Counter Tax:** Any card with `Counter: Draw 1` must carry **`2 Guard`** (no `+1 Guard` bonus) and a deliberately weak non-Counter play mode (e.g., `0 Cost, 2 Power, 2 Guard` Attack or `0 Cost, Gain Shield 1`).
- **Approved Counter Payoffs:** Extra Guard (`+1`/`+2 Guard`), telegraphed next-turn riposte (`Next Attack +1/+2 Power` via `pending_next_attack_bonus_power`), card draw (`Draw 1`, subject to the Draw-1 Counter Tax), or tempo tax (`Enemy Signature costs +1 next turn`).
- **Chamber & Flush Restrictions:** Ephemeral tokens (e.g., *Surge Cell*) cannot be Chambered. Players cannot Channel directly from Chamber. **Flushing** moves a Chambered card to the bottom of its deck and **never** triggers `Overclock` (only **Channeling** triggers `Overclock`).

## 3. Uniqueness & Name-to-Effect Flavor
- **Mechanically Unique First:** Avoid same-Style mechanical duplicates; every card in a Syndicate should have a distinct tactical role.
- **Flavor Alignment:** Card name, art subject, and mechanical effect must reinforce each other (e.g., an evasive *Step* gives Shield, a *Siphon* draws a card, a *Vent* releases a Shield/Charge burst).

## 4. Card UI & Visual Hierarchy Rules
- **Terminology:** Always use **`Channel`** (never `"Pitch"`) and **`Common`** (never `"Freelance"` or `"Neutral"`). Shorten `Chamber Counter` to **`Counter`**.
- **Uniform Card Height:** All cards must share the exact same fixed height (`272px` at `1.0×` scale, `0` text overflows). Simplify text rather than letting cards grow unevenly.
- **Static Color Channels (No Dynamic Color Flicker):**
  - **Card Outer Border:** Always the card's **Syndicate Style color** (never turns green for playability or gold for Overclock). Indicate playability subtly via a soft outer drop-shadow halo.
  - **Cost Orb (Top-Left):** Static 4-step Heat Ramp (`0` Silver-Slate, `1` Warm Gold, `2` Burnt Orange, `3+` Crimson) — never changes color based on current Charge/playability.
  - **Top Pitch Strip & Pip Pill (Top-Right):** Dedicated 3-tier Channel indicator (`+1` Ember `●`, `+2` Amber-Gold `●●`, `+3` Cyan `●●●`), decoupled from Syndicate Style.
- **Single Source of Truth (Hero & Style Data):** Never hardcode Hero accent colors, names, styles, or Signature text in UI screens (`BattleSetupScreen`, `DuelScreen`, `DeckbuilderScreen`, `SplashMenu`). Always read directly from `CardCatalog.get_hero_def()` / `CardCatalog.get_all_heroes()` and `DuelTypes.style_color()`. Every Hero's `accent_color` must be visually distinct (enforced by `tests/test_runner.gd`).
- **Keyword Readability:** Start mid-card keywords (`Overclock:`, `On-Hit:`, `Counter:`, `Chambered:`, `Spell-Weave:`, `Revenge:`) on a new line with subtle tinting, and provide Hearthstone-style hover reminder cards.

## 5. Distinct Syndicate Art Styles (`512×288` 16:9 PNGs)
- **HEX:** Art-Deco celestial magitech — ivory porcelain, polished gold filigree, sapphire crystals, crisp sky-blue light shafts.
- **BRAWL:** Gritty comic-ink pit-fighter — heavy black ink brushwork, kinetic speed-lines, harsh furnace-orange overhead spotlight, cloth-taped fists & iron chains.
- **SHADOW:** Graphic noir sumi-e ink-wash — stark black silhouettes, high negative space, moonlit rain-slicked rooftops, neon-violet rim-light & razor-thin silver monowire.
- **CHEM:** Bioluminescent alchemy grunge — glowing neon-emerald & chartreuse acid splatters, violet-green toxic vapor, shattering glass ampoules on damp mossy stone.
- **NULL:** Stark brutalist industrial anti-magic — matte obsidian & brushed gunmetal monoliths, signal-crimson (`#ef4444`) laser grids & warning strobes, copper Faraday mesh, static-interference glitch bars.
- **COMMON:** Mercenary field-scrap — warm sunlit dusty sepia bazaar, weathered wood, stitched canvas leather, matte galvanized steel.

## 6. Verification Gate
- After any card or Hero change, verify:
  1. `bash .agents/skills/balance-auditor/scripts/run_audit.sh --pair-games=800 --strict` (all 4 Heroes within `48.0%–52.0%`).
  2. Headless unit & fuzz suite (`tests/test_runner.gd`) passes with `0` failures.
  3. Re-import textures (`Godot --headless --editor --quit --path .`) whenever PNG assets are updated on disk.
