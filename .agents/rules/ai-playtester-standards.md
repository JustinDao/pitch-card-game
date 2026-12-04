---
trigger: model_decision
description: Standards for maintaining DuelAI as a skilled-player simulator for balance telemetry and live opponent play. Apply whenever editing DuelAI, adding card mechanics/ops, or interpreting Monte Carlo balance audit results.
---

# AI Playtester Standards (`DuelAI`)

Balance telemetry is only trustworthy if `DuelAI` plays like a skilled human player. Follow these rules whenever adding mechanics or auditing balance:

## 1. Full-Turn Line Planning (No Single-Card Myopia)
- **Never revert to greedy 1-card-at-a-time Main Phase scoring.** `DuelAI` must evaluate complete multi-card turn lines over valid Channel subsets (`<= 2^n_hand`):
  - Channeling a `+2`/`+3` battery to fund multiple plays (`2-Cost Attack + 1-Cost Attack/Signature`) with minimal wasted floating Charge.
  - Proper sequencing: **Draw** → **Shield Strip / Buffs / Spell-Weave Techniques** → **Attacks** → **Signature** (e.g., *Piston Jab* after an Attack, *Arcane Volley* after Channels, *Flicker Cut* only when it breaks Shield for On-Hit Peek).
  - Reserving strong **Counter** traps or **`Chambered:`** payoffs for an empty Chamber at End of Turn instead of burning them for weak main-phase value.
  - Recognizing lethal pressure against the opponent's maximum possible guard (`opp.hand.size() * 3 + chamber + shield`).

## 2. Guard Evaluation Must Mirror Real Player Defense
- **Complete On-Hit Awareness:** Every `on_hit` op in `CardCatalog` (`draw`, `bonus_damage` with `max_enemy_hp` condition, `scrap_enemy_chamber`, `flush_enemy_chamber`, `queue_enemy_discard`, `tax_enemy_signature`, `shield`, `buff_next_attack`, and `flicker_cut`) must be scored in `_evaluate_on_hit_threat()`. Never leave a new `on_hit` op unscored (it causes false `[OP OUTLIER]` readings).
- **Hand-Synergy Keep Values:** Protect unique `+3` fuel batteries when holding `2–3 Cost` payoffs, protect Overclocked bombs, and do not blindly dump ephemeral *Surge Cell*'s `3 Guard` for `+1 Charge` when its Guard value is higher.

## 3. Mechanic-to-AI Parity Rule
- Whenever adding a new field to `CardDef` (e.g., `overclock_*`, `chambered_*`, `chamber_counter_*`) or a new `op` to `DuelEngine._resolve_ops()`:
  1. Wire it into `DuelAI._simulate_turn_line()` and `_eval_sim_card_play()`.
  2. Wire any defensive/on-hit impact into `_decide_guard()` / `_evaluate_on_hit_threat()`.
  3. Check the balance auditor's `Play% / Chan% / Grd%` column — a `[DEAD PLAY]` (`Play% < 5%`) on a non-Counter card is an immediate red flag that `DuelAI` is failing to evaluate that card's mechanic!
