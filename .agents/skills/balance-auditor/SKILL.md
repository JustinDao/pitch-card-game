---
name: balance-auditor
description: >-
  Audits Hero matchup balance and detects problematic outlier cards (overpowered carries,
  weak traps, or dead-play Channel fodder) using headless Monte Carlo AI simulations and
  17Lands-style Improvement-When-Drawn (IWD) telemetry. Activate whenever adding new cards
  or Heroes, tuning card numbers, investigating winrate skew, or verifying game balance.
---

# Balance Auditor & Problematic-Card Detector

Runs large-sample headless AI-vs-AI round-robin tournaments against `DuelEngine` and computes per-Hero matchup matrices plus per-card **Opening-Hand Improvement When Drawn (`OH IWD`, centered)**, **Play Lift**, and **Play / Channel / Guard** usage splits.

> **Why `OH IWD` instead of whole-match `Drawn WR`?** In a `24-card` deck where matches average `~6.4` rounds, players draw `21–23` cards per game (`~99%` whole-match draw rate, diluting full-match `Drawn WR`), and mid-game draws are confounded by `Draw 2` velocity. Recording strictly **Opening-Hand presence (`start_match`)** gives an unconfounded pre-action split (`~28%` Seen vs `~72%` Unseen), centered to `0.0pp` per Hero.

## Target Balance Guidelines

1. **Overall Hero Winrate (`48.0%–52.0%` Ideal Band):** Aim for each Hero's aggregate winrate across all non-mirror matchups (alternating Going 1st and Going 2nd) to sit inside **`48.0%–52.0%`** at `>= 600` games per pair (`3,600+` total matches; standard error `~1.1%`). As the roster and card pool expand, hitting `48%–52%` simultaneously for every Hero may not always be strictly achievable — treat drift outside `48.0%–52.0%` as an actionable signal highlighting where to target the next balance pass rather than an unbreakable rule.
2. **Turn-Order Fairness:** Overall Going 1st vs. Going 2nd winrate should stay within **`47.0%–53.0%`**.
3. **Pairwise Polarization:** Individual Hero-vs-Hero matchups should avoid extreme rock-paper-scissors skew (`> 62%` / `< 38%` flags `!`).
4. **Card-Level Problematic Detectors:**
   - **`[OP OUTLIER]` (`OH IWD >= +4.5pp`):** Opening with this card spikes the Hero's winrate well above matches where it starts in deck. Check whether its Cost-to-Power rate, `On-Hit` disruption, or `Overclock` scaling exceeds the power budget in `docs/features/card-mechanics/design.md`.
   - **`[WEAK/TRAP]` (`OH IWD <= -4.5pp`):** Opening with this card significantly drags down winrate, indicating clunky cost or under-statted Play/Guard utility.
   - **`[DEAD PLAY]` (`Play% < 5%`, excluding `Chamber Counter` traps):** Players/bots almost exclusively Channel or Guard with this card and rarely Play it. Give its Play mode a sharper situational payoff or lower cost.

## Workflow

1. **Run the profiler** using [run_audit.sh](./scripts/run_audit.sh) (pass `--pair-games=600` or `--pair-games=800` for high-precision tuning; optionally pass `--strict` to exit `1` if any Hero falls outside `48.0%–52.0%`):
   ```bash
   bash .agents/skills/balance-auditor/scripts/run_audit.sh --pair-games=600
   ```
2. **Diagnose before changing stats:**
   - If a Hero is **above `52.0%`**, inspect their top `IWD` cards (or Hero Signature) and trim `1` point of Power/Shield/bonus on the highest-`IWD` outlier rather than nerfing random cards.
   - If a Hero is **below `48.0%`**, inspect their bottom `IWD` or `[DEAD PLAY]` cards (or Signature breakpoint vs. standard `3 Guard`) and buff the weakest card by `+1` Power/Guard/effect.
3. **Nudge by 1 unit at a time:** In a `20 HP`, `3 Guard` breakpoint system, `+1 Power` (`3 → 4` or `5 → 6`) is a major threshold change. Re-run `run_audit.sh --pair-games=800 --strict` after each pass.
4. **Sync docs:** After locking card or Hero stat changes, update `docs/features/card-mechanics/design.md` so documentation matches `src/core/card_catalog.gd` (`check_docs.py --strict`).
