#!/usr/bin/env bash
set -euo pipefail

# Strict GUT Runner for Army Adventure:
# 1. Protects user's real save_thi.json unconditionally via EXIT trap.
# 2. Runs GUT tests in headless mode.
# 3. Fails immediately if ANY GDScript runtime/compile/parse SCRIPT ERROR occurs anywhere in log!

SAVE_FILE="/home/ba-thi/.local/share/godot/app_userdata/Army Adventure/save_thi.json"
BACKUP_FILE="/tmp/save_thi_strict_guard_$$.json"
LOG_FILE="/tmp/gut_strict_log_$$.txt"

if [ -f "$SAVE_FILE" ]; then
  cp "$SAVE_FILE" "$BACKUP_FILE"
fi

cleanup() {
  if [ -f "$BACKUP_FILE" ]; then
    cp "$BACKUP_FILE" "$SAVE_FILE"
    rm -f "$BACKUP_FILE"
  fi
}
trap cleanup EXIT

cd /home/ba-thi/Documents/Game

if [ "$#" -gt 0 ]; then
  GUT_ARGS=("$@")
else
  GUT_ARGS=("-gdir=res://tests/unit,res://tests/integration" "-ginclude_subdirs")
fi

set +e
godot --headless -s addons/gut/gut_cmdln.gd "${GUT_ARGS[@]}" -gexit >"$LOG_FILE" 2>&1
GUT_EXIT=$?
set -e

# Filter out harmless headless dummy renderer noise ("mesh_get_surface_count") when displaying summary
grep -v -E 'Parameter "m" is null\.|mesh_get_surface_count' "$LOG_FILE" | tail -n 65 || true

# Strict Zero-Script-Error Check (catches errors hidden inside Callables / signals!)
if grep -n -E "SCRIPT ERROR:|Parse Error:|Compile Error:|Invalid call\.|Invalid get index|Invalid access to property|Out of bounds get index|Division by zero" "$LOG_FILE" >/tmp/gut_script_errors_$$.txt 2>/dev/null; then
  echo ""
  echo "❌ [STRICT CHECK FAILED] Detected GDScript runtime/compile errors in Godot log:"
  cat "/tmp/gut_script_errors_$$.txt"
  rm -f "/tmp/gut_script_errors_$$.txt" "$LOG_FILE"
  exit 2
fi
rm -f "/tmp/gut_script_errors_$$.txt" "$LOG_FILE"

if [ "$GUT_EXIT" -ne 0 ]; then
  echo ""
  echo "❌ [GUT FAILED] Exit code: $GUT_EXIT"
  exit "$GUT_EXIT"
fi

echo ""
echo "✅ [STRICT CHECK PASSED] 100% assertions passed & 0 SCRIPT ERRORs!"
