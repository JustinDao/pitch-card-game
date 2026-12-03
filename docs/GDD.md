# Overclock (Working Title) — Game Design Document

**Version:** 0.5 · **Updated:** 2026-12-03 · [Features](#feature-index) · [Decisions](#decisions) · [Change log](#change-log) · [Architecture](ARCHITECTURE.md)

## Summary

*Overclock* is a fast-paced 1v1 tactical card battler set in an *Arcane*-inspired magitech martial underworld where street-pit brawlers, hex-engineers, and shadow-blade syndicates clash. Every card in your hand has three uses—**Play** it as an attack or technique, **Guard** with it on the enemy's turn, or **Channel** it to fuel Charge while sending it to the bottom of your deck in a known order. Matches run 5–10 minutes and climax in a deterministic "Second Cycle" powered up by digital-native **Overclock** upgrades. Single-player launches first as a **Challenger Collection Campaign** (defeating regional rival duelists to earn booster packs and build a permanent binder), built on a symmetric ruleset ready for 1v1 PvP.

| | |
|---|---|
| Genre and camera | 2D 1v1 tactical CCG / Challenger Collection RPG; front-facing duel table + node map |
| Audience | Core card & tactics players (*Flesh and Blood*, *Hearthstone*, *Magic*, *Slay the Spire*) |
| Platforms and input | Desktop first (macOS / Windows), Mouse + Keyboard; expandable to Web / Mobile `[ASSUMPTION]` |
| Session | 5–10 min per duel; persistent collection across sessions |
| Engine | Godot 4 (GDScript, with a headless decoupled rules engine for AI tests & future PvP) |
| Scope | V1 Single-Player Challenger Campaign + AI Skirmish; architected for V2 1v1 PvP |
| References | *Flesh and Blood* (Play/Guard/Pitch-to-bottom), *Hearthstone* (5–10 min pace, Hero Powers), *Inscryption Act 2* / *Pokémon TCG GBC* (regional rivals, booster packs, collection binder), *Arcane* (magitech martial tone) |

## Pillars

1. **Every Card Is Three Decisions.** Every card can strike, guard, or channel for fuel—and blocking on their turn directly spends next turn's offense. Avoid passive mana growth or single-purpose filler cards.
2. **Skill Over Memory Tax.** Channeling stacks the bottom of your deck deterministically, and the UI tracks your channeled sequence openly. Reward planning your Second Cycle rather than memorizing hidden paper notes.
3. **Hearthstone Speed, Martial Tension.** Free-flow channel costs (no "Go Again" tax) and a single clean Guard step per attack keep duels snappy (5–10 minutes) without nested priority stalls.
4. **Escalating Endgame, Not Wet-Noodle Fatigue.** Digital-only **Overclock** upgrades mutate channeled cards permanently for the match so Cycle 2 hits harder and closes games decisively.
5. **Symmetric Rules from Day One.** Campaign rivals play by the same Hero, deck, and zone rules as the player so single-player content and future 1v1 PvP share one combat engine.

## Core loop

```text
Challenge Rival on Map → 5–10 Min Tactical Duel (Channel / Strike / Guard / Overclock) → Win Gold & Booster Packs → Upgrade Deck in Binder → Challenge Next Syndicate Master
```

- **Seconds:** Weigh channeling cards into Charge vs. firing attacks ([duel-loop](features/duel-loop/design.md)), chaining **Sync** tags and **Overclock** upgrades ([card-mechanics](features/card-mechanics/design.md)), or spending hand/Chamber cards to deny enemy **On-Hit** effects ([duel-hud](features/duel-hud/design.md)).
- **Minutes:** Sculpt a 5-card power turn using your face-down **Chamber** while stacking Overclocked finishers to the bottom of your deck for your Turn 5+ Second Cycle.
- **Session and between sessions:** Crack faction booster packs, browse your **Collection Binder**, tune 24-card Hero decks, and clear regional Syndicate ladders.

## Feature index

| Feature | Status | Scope | Summary | Docs |
|---|---|---|---|---|
| Duel loop | implemented | MVP | Turn structure, zones, free-flow channel costs, single Guard step, flexible Chamber, Hero Signature | [design](features/duel-loop/design.md) · [impl](features/duel-loop/implementation.md) · [test](features/duel-loop/testing.md) |
| Card mechanics | implemented | MVP | Power budget, Overclock, Sync, Spell-Weave, Revenge, Common pool, and 4 Hero kits | [design](features/card-mechanics/design.md) · [impl](features/card-mechanics/implementation.md) · [test](features/card-mechanics/testing.md) |
| Duel HUD | implemented | MVP | Board zones, Rival Channel Sections, hover card inspect, hidden Combat Log, Card Codex | [design](features/duel-hud/design.md) · [impl](features/duel-hud/implementation.md) · [test](features/duel-hud/testing.md) |
| AI duelist | idea | MVP | Utility-scored AI rival (`DuelAI` M1 baseline live; archetype tuning in M2) | — |
| Collection binder | idea | MVP | Persistent card collection, 24-card deck builder (max 2 copies), starter deck selection | — |
| Campaign map | idea | MVP | Node-based Syndicate regions with disciples, bosses, and repeatable skirmishes | — |
| Pack shop | idea | MVP | Gold rewards and faction booster pack opening flow | — |
| Online PvP | idea | later | 1v1 friend lobbies & turn timers powered by the shared deterministic rules engine | — |

## Milestones

1. **M1, greybox core loop:** [duel-loop](features/duel-loop/design.md), [card-mechanics](features/card-mechanics/design.md), [duel-hud](features/duel-hud/design.md) (with basic AI bot) · done when: a full 1v1 duel between the 2 starter Heroes plays start-to-finish in Godot 4 with working Pitch, Guard, Chamber, Overclock, Cycle Tracker, and headless rule tests passing.
2. **M2, playable skirmish & smart AI:** AI duelist + polished card feel · done when: playtests hit 5–10 min match length and Cycle 2 triggers in >70% of non-aggro games.
3. **M3, collection & campaign slice:** Collection binder, Pack shop, Campaign map (1 region, 4 rivals) · done when: player picks a starter Hero, wins packs, edits their deck, and defeats the region boss.

## Decisions

| ID | Date | Decision | Alternatives considered | Why | Affects |
|---|---|---|---|---|---|
| D-001 | 2026-12-02 | Symmetric Duelist Campaign (CCG-RPG) for V1 | *Slay the Spire* asymmetric monster roguelike; PvP-only prototype | Avoids FaB PvE "block-lock" against high-HP monsters and shares 100% of combat rules with future PvP | [duel-loop](features/duel-loop/design.md) |
| D-002 | 2026-12-02 | Free-flow actions gated by Pitch Cost (no Action Points / "Go Again") | FaB 1 Action Point + "Go Again" | Distinguishes ruleset from FaB and removes keyword tax while keeping pitch economy intact | [duel-loop](features/duel-loop/design.md), [card-mechanics](features/card-mechanics/design.md) |
| D-003 | 2026-12-02 | Single Clean Guard Step per attack (Flow A) | Nested Attack/Defense Reaction priority windows; end-of-turn batch blocking | Hits 5–10 min Hearthstone pacing and simplifies online timers while keeping per-hit On-Hit tension | [duel-loop](features/duel-loop/design.md) |
| D-004 | 2026-12-02 | Standard 4-card hand + 1 universal Chamber; unspent Charge clears each turn | Draw +4 / Hand Cap 6 without Chamber; Capacitor banking Charge across turns; multi-Chamber heroes | Preserves the 5-card setup turn and face-down bluffing, cures bricked Arsenal blocks, and avoids broken mana banking | [duel-loop](features/duel-loop/design.md) |
| D-005 | 2026-12-02 | Unique cards with Overclock & Sync instead of Red/Yellow/Blue pitch clones | FaB 1/2/3 color-shifted triplicates | Cuts filler duplicates and uses digital card mutation (Overclock) so late-game Cycle 2 speeds matches up | [card-mechanics](features/card-mechanics/design.md) |
| D-006 | 2026-12-02 | Godot 4 with decoupled deterministic GDScript rules engine | TypeScript + React/Phaser; Unity | Native desktop feel, clean Control/Resource workflow, and headless simulation support | [duel-hud](features/duel-hud/design.md) |
| D-007 | 2026-12-02 | Player 2 opens with 2 Turn-1 Guard cards, then both refill to 4 at end of Turn 1 → superseded by D-008 | Both open at 4 + double refill (31% P1 WR); no T1 defender refill + Shield 3 (81% P1 WR) | 300-match bot sim showed 2 Turn-1 Guard cards + end-of-T1 refill balances P1/P2 at 42% / 58% | [duel-loop](features/duel-loop/design.md) |
| D-008 | 2026-12-03 | Hearthstone-style opener: P1 draws 3, P2 draws 4 + ephemeral *Surge Cell* (`+1 Common Charge` [no Sync] / `3 Guard`), no T1 defender refill | 2-card T1 Guard + refill; 4v4 + Coin (`75%–86%` P1 WR); `+2 Wild Charge` Coin (`84.5%` P2 WR when held for Turn 2) | Balances Turn-1 defense (`49.7% / 50.3%` P1/P2 WR across 4,800 matches) while requiring real deck cards for Sync | [duel-loop](features/duel-loop/design.md), [card-mechanics](features/card-mechanics/design.md) |
| D-009 | 2026-12-03 | Rename resource action **Pitch** → **Channel** across rules, code, and UI | *Pitch* (FaB brand overlap); *Burn* (implies permanent Exhaust); *Cycle* (MTG draw-1 collision) | Clean trademark-safe verb fitting both *Arcane* hex-cores and martial focus | [duel-loop](features/duel-loop/design.md), [card-mechanics](features/card-mechanics/design.md), [duel-hud](features/duel-hud/design.md) |
| D-010 | 2026-12-03 | Expand roster to 4 dual-style Heroes (*Sera*, *Kade*, *Lyra*, *Vane*) + universal **Common** card pool | Hero-locked cards only; naming universal cards *Freelance* or *Neutral* | Covers diverse dual-style archetypes (`Spell-Weave`, `Revenge`) and gives collection building shared **Common** staples | [card-mechanics](features/card-mechanics/design.md), [duel-hud](features/duel-hud/design.md) |
| D-011 | 2026-12-03 | Rival Channel Stack Sections + hidden Combat Log + hover inspect + `balance-auditor` telemetry (`OH IWD` / `Play Lift`) | Always-open log clutter; hiding rival channeled history completely; whole-match `Drawn WR` (diluted in 24-card decks) | Preserves skill testing without memory tax while keeping intra-turn channel ordering secret, and flags outlier cards toward a `48%–52%` target band | [duel-hud](features/duel-hud/design.md), [ARCHITECTURE](ARCHITECTURE.md) |

## Open questions

- **Assumptions to confirm:** Turn-1 first-player balancing (`[ASSUMPTION]` both players draw at end of Turn 1, with Player 1 taxed +1 Charge on their very first attack or starting at 3 cards—specified in [duel-loop](features/duel-loop/design.md)); exact deck size (`24` vs `26–30` cards); final game title (currently *Overclock*).
- **Risks:**
  - *Does single-step Guarding feel deep enough without instant-speed combat tricks?* → Test in M1 greybox using **On-Hit** threats and **Chamber Counter** parry traps before adding extra priority windows.
  - *Does free-flow pitching create Turn-1 blowouts?* → Measure turn count and damage per turn with a 1,000-match headless bot script in M1.

## Change log

**0.5 (2026-12-03):** Added Heroes 3 & 4 (*Lyra, Spark Alchemist* & *Vane, Pit Sovereign*), universal **Common** card pool, Rival Channel Stack Sections, hover card preview, hidden-by-default Combat Log, Card Codex, and `balance-auditor` profiler; tuned all 4 Heroes into `48.5%–50.7%` WR over 4,800 matches (D-010, D-011).
**0.4 (2026-12-03):** Renamed **Pitch** → **Channel** across codebase, HUD, and docs; tuned *Surge Cell* to `+1 Common Charge` (no Sync) / `3 Guard` (D-008, D-009).
**0.3 (2026-12-03):** Switched Turn-1 fairness to Hearthstone-style `3v4 + ephemeral Surge Cell` after playtest & 6,000-match sweep ([duel-loop](features/duel-loop/design.md), D-008).
**0.2 (2026-12-02):** M1 implemented & verified in Godot 4.3 ([ARCHITECTURE](ARCHITECTURE.md), [duel-loop](features/duel-loop/design.md), [card-mechanics](features/card-mechanics/design.md), [duel-hud](features/duel-hud/design.md)); D-007 logged from 300-match bot simulation.
**0.1 (2026-12-02):** first draft ([duel-loop](features/duel-loop/design.md), [card-mechanics](features/card-mechanics/design.md), [duel-hud](features/duel-hud/design.md)); D-001 through D-006 logged.
