# Duel HUD

**Status:** implemented · **Updated:** 2026-12-03 · [GDD](../../GDD.md) · [Implementation](implementation.md) · [Testing](testing.md)

Presents the 1v1 duel table in Godot 4 so multi-use cards, single-step Guarding, and bottom-deck channel order are effortless to read without note-taking or misclicks. Serves **Skill Over Memory Tax** and **Hearthstone Speed, Martial Tension**.

## Rules

1. **Board layout (16:9 baseline, anchored `Control` containers):**
   - **Top strip:** Opponent Hero portrait, HP + Shield badge, Hand count, Chamber status, Deck count, Scrap inspector button, **Combat Log (N)** toggle button (hidden by default), **Card Codex** button, **Switch Hero**, and **Menu / Concede**.
   - **Center arena:** Active Chain / Combat zone showing declared Attack Power, On-Hit warning banner, committed Guard total, and projected Unblocked Damage (`Power - Guard`).
   - **Bottom strip:** Player Hero portrait, HP + Shield badge, clickable **Signature** button, active **Charge Pool** pips (colored by Style for [Sync](../card-mechanics/design.md) clarity), fanned **Hand**, **Chamber** slot, and **End Turn** button.
   - **Right sidebar — Dual Cycle Ribbons:**
     - **Top half — Rival Channel Stack (Sections):** Displays the rival's unchanneled top-deck count above turn-by-turn **Sections** (`§1`, `§2`, …) of cards sent to the bottom of their deck. Face-up channeled cards inside a multi-card turn section are sorted alphabetically so exact player-chosen intra-section order stays hidden (`order hidden`), while face-down Chamber flushes / peeks appear as `Hidden Card` entries.
     - **Bottom half — Personal Cycle Tracker (Exact Order):** Shows your own unchanneled top-deck count above your exact bottom-deck sequence (including live **Overclock** badges).
2. **Card interaction (3 actions from 1 hand without mode-confusion):**
   - **During your Main Phase:**
     - **Click "Play" / Left-click:** Plays the card (validates sufficient Charge first).
     - **Click "Channel +N" / Right-click:** Channels the card, immediately lighting up gained Style Charge pips.
   - **During your End Phase (Chamber prompt):** Click 1 remaining Hand card to Chamber it (or click "Finish Turn & Refill Hand"), and if multiple distinct cards were channeled this turn, reorder them in a quick **Channel Stack tray** (defaults to channel order so 1 click confirms).
   - **During Opponent's Attack (Guard Window):** Hand cards and your Chamber card highlight with their **Guard** shield icon (and **Chamber Counter** badge if applicable). Click cards to toggle committing them to Guard, watching live `Incoming Damage` update in real time, then click **Confirm Guard** (or **Take Hit**).
3. **Inspection & QoL:**
   - **Hover Quick-Inspect:** Hovering any card row in **Rival Channel Stack**, **Personal Cycle Tracker**, the incoming Attack banner, or any underlined `[card]` link inside the **Combat Log** pops up a floating full `CardWidget` preview next to the cursor.
   - **Hidden-by-default Combat Log:** Kept tucked behind the top-bar `Combat Log (N)` button so the right sidebar stays clean for cycle tracking; clicking opens a BBCode log overlay with hoverable card links.
   - **Card Codex:** Browse all Hero-style and universal **Common** cards filtered by style (`All`, `Common`, `Hex`, `Brawl`, `Shadow`, `Chem`).
   - Clicking your own or opponent's **Scrap** opens a scrollable overlay of scrapped cards.
   - **Concede button** in the top-right Esc/Menu overlay resolves defeat immediately with zero action locks ([duel-loop](../duel-loop/design.md)).

## Numbers

| Name | Value | Unit | What to watch in playtests |
|---|---|---|---|
| Base viewport `[ASSUMPTION]` | 1920 × 1080 | px | Card text legibility at 1280 × 720 windowed scale |
| Minimum font size `[ASSUMPTION]` | 16 | px | Readability of Cost / Power / Guard / Charge corners at a glance |
| Channel reorder auto-default | Channel order | — | Players shouldn't need extra clicks unless they care to reorder |

## Edge cases

- **Accidental Channel before Play:** Include a 1-step **Undo Channel** button for cards channeled during the current Main Phase *as long as* no card has been played, drawn, or revealed since channeling `[ASSUMPTION]`. Prevents frustrating misclicks.
- **0 Guard options:** If Defender has 0 cards in Hand and an empty Chamber when attacked, still pause briefly (`0.6 s` `[ASSUMPTION]`) or show a 1-click resolve so the player sees what hit them before damage applies.

## Open questions

- `[ASSUMPTION]` **Undo Channel rule:** Allowing undo on pure unspent channels (before any random/hidden info changes) matches digital TCG best practices (*MTG Arena* auto-tap undo). Confirm feel in M1.

## History

- 2026-12-03: renamed Pitch → Channel across HUD buttons, labels, and Cycle Tracker (D-009).
- 2026-12-02: implemented in M1 (`DuelScreen`, `CardWidget`, `DuelTheme`).
- 2026-12-02: designed (D-003, D-004, D-006).
