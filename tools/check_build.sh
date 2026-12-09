#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"

run_godot_test() {
	local script_path="$1"
	local label="$2"
	echo "▶ Running $label ($script_path)..."
	local out
	set +e
	out=$(perl -e 'alarm 30; exec @ARGV' "$GODOT_BIN" --headless --path "$ROOT_DIR" --script "$script_path" 2>&1)
	local rc=$?
	set -e
	echo "$out"
	if echo "$out" | grep -qE "SCRIPT ERROR|SHADER ERROR|Parse Error|Invalid access|Invalid call"; then
		echo "✗ FAILED ($label): Godot emitted a SCRIPT ERROR / SHADER ERROR / Parse Error!"
		return 1
	fi
	if [ "$rc" -ne 0 ]; then
		echo "✗ FAILED ($label): exited with code $rc"
		return "$rc"
	fi
	echo "✓ PASSED ($label)"
	echo ""
}

run_godot_test "tests/test_runner.gd" "Core Engine, Art & Fuzz Suite"
run_godot_test "tests/test_ui_smoke.gd" "UI & Build Smoke Test"
run_godot_test "tests/test_ux_regressions.gd" "UX, Drag & Mechanics Regression Suite"
run_godot_test "tests/test_tutorial.gd" "Tutorial E2E Test"
run_godot_test "tests/test_online_relay.gd" "Online Relay E2E Test"

echo "============================================================"
echo "ALL BUILD & UI SMOKE CHECKS PASSED (0 SCRIPT ERRORS)"
echo "============================================================"
