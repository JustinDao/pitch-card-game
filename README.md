# Tactical Card Game Prototype (Godot 4.3)

A 1v1 magitech/martial tactical card battler prototype in **Godot 4.3** where every card can **Play**, **Guard**, or **Channel** to fuel Charge while stacking deterministically to the bottom of your deck with permanent **Overclock** upgrades.

## Quick Start

```bash
# Open in Godot 4.3
/Applications/Godot.app/Contents/MacOS/Godot --path .

# Run full headless test suite (rules, determinism, 10k-action fuzz, UI layout)
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_runner.gd

# Run 4-Hero round-robin balance & problematic-card telemetry profiler
bash .agents/skills/balance-auditor/scripts/run_audit.sh --pair-games=600
```

## Documentation

- [Game Design Document](docs/GDD.md)
- [Architecture](docs/ARCHITECTURE.md)
- Feature Specs: [Duel Loop](docs/features/duel-loop/design.md) · [Card Mechanics](docs/features/card-mechanics/design.md) · [Duel HUD](docs/features/duel-hud/design.md)
