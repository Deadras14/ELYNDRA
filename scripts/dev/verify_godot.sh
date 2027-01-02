#!/usr/bin/env bash
# Headless verification for ELYNDRA (Godot 4.8).
# Usage: scripts/dev/verify_godot.sh
# Optional: GODOT_BIN=/path/to/Godot scripts/dev/verify_godot.sh
set -u

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
status=0

if [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found or not executable: $GODOT_BIN" >&2
  exit 2
fi

run_step() {
  local name="$1"
  shift
  echo "=== $name ==="
  "$@"
  local code=$?
  echo "--- $name exit=$code"
  if [ "$code" -ne 0 ]; then
    status=1
  fi
  return 0
}

run_step "import" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

for script_path in \
  scripts/player/player_controller.gd \
  scripts/player/player_animation_controller.gd \
  scripts/ui/mobile_controls.gd \
  combat/player/player_combat_controller.gd \
  scripts/world/forest_movement_test_runtime.gd; do
  if [ -f "$PROJECT_DIR/$script_path" ]; then
    run_step "parse $script_path" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --check-only --script "res://$script_path"
  fi
done

for test_path in \
  tests/player/test_animation_assets.gd \
  tests/player/test_dodge_repair.gd \
  tests/test_phase2_controller.gd; do
  if [ -f "$PROJECT_DIR/$test_path" ]; then
    run_step "test $test_path" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --script "res://$test_path"
  else
    echo "=== test $test_path SKIPPED (missing) ==="
  fi
done

for scene_path in \
  scenes/player/animation_lab.tscn \
  scenes/world/forest_movement_test.tscn; do
  if [ -f "$PROJECT_DIR/$scene_path" ]; then
    run_step "scene $scene_path" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --quit --scene "res://$scene_path"
  fi
done

if [ "$status" -eq 0 ]; then
  echo "VERIFY_GODOT_RESULT: PASS"
else
  echo "VERIFY_GODOT_RESULT: FAIL"
fi
exit "$status"
