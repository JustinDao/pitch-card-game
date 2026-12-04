#!/usr/bin/env python3
"""Audits active RMS loudness of all OVERCLOCK SFX against DuelAudio.SFX_TRIM_DB."""
import math
import os
import re
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
AUDIO_GD = os.path.join(ROOT, "src", "ui", "duel_audio.gd")

TIER_TARGETS = {
    "card_hover": -34.0,
    "ui_click": -26.0,
    "card_shuffle": -26.0,
    "card_deal": -25.0,
    "turn_start": -26.0,
    "attack_swing": -26.0,
    "channel": -23.0,
    "shield_block": -23.0,
    "victory": -23.0,
    "defeat": -23.0,
    "shield_break": -22.0,
    "hit_impact": -21.0,
}


def parse_duel_audio():
    text = open(AUDIO_GD, "r", encoding="utf-8").read()
    trims = {}
    for m in re.finditer(r'&"([a-z0-9_]+)"\s*:\s*([+-]?\d+(?:\.\d+)?)', text):
        trims[m.group(1)] = float(m.group(2))
    files_map = {}
    for m in re.finditer(r'&"([a-z0-9_]+)"\s*:\s*\[([^\]]+)\]', text):
        files = re.findall(r'"([^"]+)"', m.group(2))
        files_map[m.group(1)] = files
    return trims, files_map


def measure_active_rms_db(path):
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp = tf.name
    try:
        subprocess.run(
            ["afconvert", "-f", "WAVE", "-d", "LEI16@44100", "-c", "1", path, tmp],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=True,
        )
        with wave.open(tmp, "r") as w:
            raw = w.readframes(w.getnframes())
            n = len(raw) // 2
            samples = struct.unpack(f"<{n}h", raw)
        floats = [s / 32768.0 for s in samples]
        active = [x for x in floats if abs(x) > 0.01]
        rms = math.sqrt(sum(x * x for x in active) / max(1, len(active))) if active else 1e-6
        return 20.0 * math.log10(max(rms, 1e-6))
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


def main():
    trims, files_map = parse_duel_audio()
    failures = 0
    print(f"{'SFX ID':15s} | {'Raw RMS':9s} | {'Trim':7s} | {'Eff RMS':9s} | {'Target':8s} | Status")
    print("-" * 74)
    for sfx_id, fnames in files_map.items():
        rms_vals = [measure_active_rms_db(os.path.join(SFX_DIR, fn)) for fn in fnames]
        avg_raw = sum(rms_vals) / len(rms_vals)
        trim = trims.get(sfx_id, 0.0)
        eff = avg_raw + trim
        target = TIER_TARGETS.get(sfx_id, -24.0)
        delta = eff - target
        ok = abs(delta) <= 2.0
        status = "OK" if ok else f"OUTLIER ({delta:+.1f} dB)"
        if not ok:
            failures += 1
        print(f"{sfx_id:15s} | {avg_raw:6.1f} dB | {trim:+5.1f} dB | {eff:6.1f} dB | {target:5.1f} dB | {status}")
    print("-" * 74)
    print(f"Summary: {len(files_map) - failures}/{len(files_map)} balanced, {failures} outliers")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
