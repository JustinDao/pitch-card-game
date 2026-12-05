---
name: card-game-tutorial-ftue
description: Designs and implements interactive First-Time User Experience (FTUE) tutorials for tactical card games and deckbuilders: teach-by-doing micro-scenarios, spotlight focus masks, animated directional arrows/pointers, progressive disclosure, input guardrails, and always-available exit controls. Use when planning, building, or auditing an in-game card game tutorial.
---

# Card Game Tutorial & FTUE Design System

Synthesized from proven digital CCG onboarding standards (*Hearthstone*, *Legends of Runeterra*, *Slay the Spire*, and *Flesh and Blood* learn-to-play decks).

## Core Principles

### 1. Teach by Doing, Never by Reading
- **Anti-Pattern:** Multi-paragraph rulebook modals before the player touches a card.
- **Standard:** Drop the player into a live, scripted trial match within 3 seconds. Every step teaches **one** mechanic through **one** concrete action.
- **Copy Budget:** Maximum **1 short headline (2–5 words)** + **1–2 crisp sentences** per coach mark.

### 2. Progressive Disclosure (One Concept Per Beat)
Unfold systems in the exact order a player naturally encounters them in a turn:
1. **Resource Generation (`Channel` → `Charge`)** — show that cards fuel other cards and aren't lost.
2. **Action Economy (`⚡ +1 Action` / Techniques)** — show chaining a setup card into an Attack.
3. **Core Combat (`Attack` + `Style Sync`)** — land a satisfying first hit early.
4. **End-of-Turn Cycle (`End Turn` → `Your Cycle` + `Overclock`)** — reveal the signature deck-cycling twist.
5. **Tactical Storage (`Chamber`)** — stash 1 card face-down to play or Guard with later.
6. **Defense (`Guard` & `Shield`)** — block an incoming rival Attack using hand/Chamber cards.
7. **Hero Identity (`Signature`)** — fire the Hero's once-per-turn Signature ability.
8. **Training Wheels Off (Free Play to Victory)** — let the player finish a weakened rival using everything they just learned.

### 3. Spotlight Mask + Animated Pointer
- **4-Rect Spotlight Cutout:** Use a **light, subtle scrim (`alpha ~0.20–0.26`)** around the target UI control's global `Rect2` so the player can still read HP bars, Charge, hand cards, and board state clearly, while a crisp glowing gold frame + cutout lets clicks pass straight through.
- **No Unexplained Jargon:** Define every game keyword (`Channel`, `Charge`, `Overclock`, `Sync`, `Chamber`, `Guard`, `Signature`) in plain English the very first time it appears in a coach mark.
- **Directional Arrow / Pointer:** Render an animated, gently bouncing arrow pointing directly at the spotlighted control (or card) so the player's eye snaps to it instantly.
- **Smart Coach-Mark Placement:** Automatically position the tooltip box above/below/beside the target `Rect2` so it **never** covers the spotlighted card or button.

### 4. Guardrails Over Punishment
- During a guided step, softly block unrelated actions (e.g., don't let the player click `End Turn` before they've practiced `Channel` and `Attack`), pulsing the spotlighted target instead of showing harsh error popups.
- Always provide an **Exit Tutorial** button in the top bar (and `Esc` menu) so experienced players can leave at any second with zero friction.

### 5. Deterministic Scripted Deck & First-Win Velocity
- Never rely on random shuffles in a tutorial — stack the top 8–10 cards of both decks so the exact teaching cards are guaranteed in hand on Turns 1–2.
- Set lower starting HP (e.g., `12 HP` vs `12 HP`) and script the rival's first turn so the entire trial match takes **2–3 minutes** and ends in a rewarding player victory.

## Verification Checklist
- [ ] Accessible directly from the Home / Splash screen.
- [ ] Player can quit the tutorial at any time via visible `Exit Tutorial` button or `Esc`.
- [ ] Every guided step highlights a real, visible UI control and advances automatically on the player's action (no deadlocks if a card is missing or phase changes).
- [ ] Automated headless test steps through every tutorial stage from start to Victory with `0` errors.
