# Duel loop

**Status:** implemented · **Updated:** 2026-12-03 · [GDD](../../GDD.md) · [Implementation](implementation.md) · [Testing](testing.md)

Owns the rules of a 1v1 match: zones, turn structure, channeling for Charge, free-flow action resolution, single-step Guarding, the flexible Chamber, Hero Signatures, and win/loss conditions. Serves **Every Card Is Three Decisions** and **Hearthstone Speed, Martial Tension**.

## Rules

1. **Zones:** Each player owns seven zones: **Hero**, **Deck** (ordered top-to-bottom), **Hand**, **Chamber** (1 face-down slot), **Channel Zone** (temporary staging during the active turn), **Active Chain / Limbo** (card currently resolving), **Scrap** (graveyard), and **Exiled / Vanished** (removed ephemeral tokens). Every card instance has a unique ID and resides in exactly one zone at all times.
2. **Match start (Hearthstone-style Coin opener, D-008):** Both Heroes start at Starting HP with an empty Chamber and Scrap. Decks are shuffled using a seeded Fisher–Yates RNG.
   - **Going 1st** draws `3` cards (`Hand Size - 1`).
   - **Going 2nd** draws `4` cards (`Hand Size`) **plus** an ephemeral **Surge Cell** token (`0 Cost Common Technique`, `+1 Common Charge` [does *not* trigger Sync], `3 Guard`). Whenever *Surge Cell* is channeled, played, guarded with, or discarded, it **vanishes** (`Zone.EXILED`) instead of entering Deck or Scrap, and ephemeral tokens **cannot be placed in the Chamber**. Only the active player refills their hand at the end of each turn (no Turn-1 defender refill exception).
3. **Turn phases (Active Player):**
   - **Start Phase:** Reset temporary turn modifiers and refresh the Hero's once-per-turn **Signature**.
   - **Main Phase (Free-Flow):** The active player may take any number of the following actions in any order, as long as costs are paid:
     - **Channel a card from Hand:** Move the card to the Channel Zone and add its **Charge** value (`1` or `2`) to your unspent Charge pool.
     - **Play a Non-Attack Technique** (from Hand or Chamber): Pay its Charge cost, resolve its operations via the effect queue (FIFO), then move it to Scrap.
     - **Play an Attack** (from Hand or Chamber): Pay its Charge cost and enter the **Combat Step** (Rule 4) before taking further Main Phase actions.
     - **Activate Hero Signature** (once per turn): Pay its Charge cost and resolve it (if it is an Attack Signature, run Rule 4).
   - **End Phase:**
     1. **Clear Charge:** Unspent Charge resets to `0`.
     2. **Stack Channel:** Move all non-ephemeral cards in the Channel Zone to the **bottom of your Deck** in the order chosen by the player (triggering any **Overclock** effects on those cards).
     3. **Chamber Step:** If your Chamber is occupied, you may **Flush** that card to the bottom of your Deck (does *not* generate Charge or trigger Overclock `[ASSUMPTION]`). Then, if your Chamber is empty, you may place 1 non-ephemeral card from Hand face-down into your Chamber (cards in Chamber can be **Played** or **Guarded** with, never **Channeled**).
     4. **Refill Hand:** Draw from the top of your Deck until you have Hand Size cards in Hand (if you already hold >= Hand Size due to card-draw effects, draw 0).
4. **Combat Step (Flow A — Single Clean Guard Step):**
   1. **Declare:** Active player pays Charge and puts the Attack on the Active Chain (calculating upfront buffs such as **Sync** or **Chambered**).
   2. **Guard Window:** Defending player gets a single confirmation step to commit any number of cards from **Hand** and/or flip their face-down **Chamber** card to Guard. Sum their **Guard** values (triggering any **Chamber Counter** abilities when flipped from Chamber).
   3. **Damage & On-Hit:** `Unblocked Damage = max(0, Attack Power - Total Guard)`. Subtract Unblocked Damage from Defender HP. If `Unblocked Damage > 0`, resolve the Attack's **On-Hit** effects.
   4. **Cleanup:** Move the Attack and all committed Guard cards to their owners' **Scrap**. Active player returns to Main Phase.
5. **Empty Deck (No Auto-Fatigue Loss):** When a player needs to draw and their Deck has 0 cards, they simply stop drawing (Scrap is **never** reshuffled into Deck). Play continues with remaining Hand/Chamber/Signature resources until a Hero hits `<= 0` HP (or both players pass 2 consecutive empty turns `[ASSUMPTION]` → higher HP wins).
6. **Victory & Concede:** A Hero reduced to `<= 0` HP loses immediately. Either player may **Concede** at any moment, even mid-Guard step or while a timer is expiring.

## Numbers

| Name | Value | Unit | What to watch in playtests |
|---|---|---|---|
| Starting HP | 20 | HP | Match duration (target 5–10 min / 6–9 turns per player) |
| Deck size `[ASSUMPTION]` | 24 | cards | Whether Cycle 2 (pitched cards) arrives around Turn 5 |
| Copy limit `[ASSUMPTION]` | 2 | copies/card | Consistency vs. variety across a 24-card deck |
| Hand size | 4 | cards | Frequency of 1-card crippled turns vs. 5-card Chamber turns |
| Chamber capacity | 1 | card | How often players Chamber Counter-Guards vs. Attacks |
| Guard timer (online) `[ASSUMPTION]` | 15 | seconds | Pacing for future PvP without rushing mental math |

## Edge cases

- **Playing a card that draws while Deck has 1 card left:** Draw the 1 card, ignore excess draw; the currently resolving card stays in Limbo until resolution finishes so it cannot interfere with zones.
- **Lethal Chamber Counter damage:** If flipping a Chamber Counter deals lethal damage to the Attacker *before* combat damage, Attacker hits `0` HP and loses immediately before the Attack resolves `[ASSUMPTION]`.
- **Overpaying Charge:** Allowed! If you need 1 Charge and pitch a 2-Charge card, 1 leftover Charge stays in your pool for the rest of the current Main Phase, then clears to `0` at End Phase.

## Open questions

- `[ASSUMPTION]` **Turn-1 smoothing:** Testing whether "both players refill at end of Turn 1" alone is ~50/50 fair, or if Player 1 also needs a 3-card opening hand. Bot simulation in M1 will measure P1 vs. P2 winrate.
- `[ASSUMPTION]` **Flushing Chamber:** Currently Flushing an unwanted Chamber card at End Phase sends it to bottom of Deck *without* triggering Overclock (so Overclock strictly rewards pitching for Charge). Confirm during playtest.

## History

- 2026-12-03: renamed Pitch → Channel (D-009) and tuned *Surge Cell* to `+1 Neutral Charge` (no Sync) / `3 Guard` (D-008).
- 2026-12-03: switched match opener from 2-card Turn-1 Guard + refill to `P1 = 3 cards, P2 = 4 cards + ephemeral Surge Cell`, no Turn-1 defender refill (`54.0% / 46.0%` P1/P2 WR, D-008).
- 2026-12-02: implemented in M1; Player 2 opening hand tuned `4 → 2` cards with end-of-T1 refill (`42.0%` P1 WR over 300 sims, D-007).
- 2026-12-02: designed (D-001, D-002, D-003, D-004).
