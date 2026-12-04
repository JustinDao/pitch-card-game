---
trigger: model_decision
description: Audio sourcing, RMS loudness calibration, and mix-hierarchy rules for OVERCLOCK. Apply whenever adding, replacing, or tuning sound effects, DuelAudio, or audio settings.
---

# Audio Mixing & Sound Design Standards

## 1. Real Foley First (No 8-Bit Synth Beeps)
- Prefer real studio-recorded **CC0 Public Domain Foley** (`.ogg`, e.g., Kenney Casino/RPG/UI/Impact packs) over procedural sine-wave or raw white-noise synthesis.
- Use **multi-take round-robin variations** (2–3 takes + `±4–8%` pitch jitter) for frequent repeated actions (e.g., `card_shuffle_1..3.ogg` when rearranging hand).

## 2. Never Guess Volume Trims — Always Measure Active RMS
Different asset packs are mastered up to **15–20 dB apart**. Whenever adding or swapping an SFX file:
1. Measure its **Active RMS** (RMS over samples above `-40 dBFS`, ignoring leading/trailing silence).
2. Set its `DuelAudio.SFX_TRIM_DB` entry mathematically: `trim_db = target_dBFS - measured_rms_dBFS`.
3. Apply an extra **`-1.5 to -2.0 dB`** perceptual trim on bright/harsh high-frequency transients (`3–5 kHz` metallic scrapes, glass shatters) per the Fletcher-Munson equal-loudness curve.

## 3. Target Loudness Tiers (Effective Active RMS)
Keep the entire game within a calm, cohesive **13 dB dynamic window**:
- **Tier 1 — Subtle Hover (`-34 dBFS`):** `card_hover`
- **Tier 2 — UI & Card Foley (`-26 to -25 dBFS`):** `ui_click`, `card_shuffle`, `card_deal`, `turn_start`, `attack_swing`
- **Tier 3 — Resources, Blocks & Stingers (`-23 dBFS`):** `channel`, `shield_block`, `victory`, `defeat`
- **Tier 4 — Hero Impacts (`-22 to -21 dBFS`):** `shield_break`, `hit_impact` (never more than `+5 dB` above Tier 2)

## 4. Verification Gate
After adding or modifying any file in `assets/audio/sfx/` or editing `DuelAudio.SFX_TRIM_DB`:
1. Run `python3 scripts/audit_sfx_loudness.py` — every sound must sit within `±2.0 dB` of its tier target with **0 outliers**.
2. Re-import audio (`Godot --headless --editor --quit --path .`) and run `tests/test_runner.gd`.
