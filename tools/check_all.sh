#!/usr/bin/env bash
# Runs every offline check. Usage: tools/check_all.sh [TOOLS_DIR]
# TOOLS_DIR holds rojo, luau and luau-lsp (+ globalTypes.d.luau); defaults to whatever is on PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
T="${1:-}"
bin() { if [ -n "$T" ]; then echo "$T/$1"; else echo "$1"; fi; }
fail=0
step() { echo "== $1"; shift; if ! "$@"; then echo "FAILED: $1"; fail=1; fi; }

step "generate maps" python3 tools/gen_town.py
step "generate GUI" python3 tools/gen_gui.py
step "build place" "$(bin rojo)" build default.project.json -o BarishBash.rbxlx
step "fix positions" python3 tools/fix_positions.py BarishBash.rbxlx
step "sourcemap" "$(bin rojo)" sourcemap default.project.json -o sourcemap.json
if [ -n "$T" ] && [ -f "$T/globalTypes.d.luau" ]; then
	echo "== type check"
	out=$("$(bin luau-lsp)" analyze --sourcemap=sourcemap.json --definitions="$T/globalTypes.d.luau" \
		--ignore="**/Vendor/**" src 2>&1 | grep -v -e INFO -e WARN || true)
	if [ -n "$out" ]; then echo "$out"; echo "FAILED: type check"; fail=1; else echo "clean"; fi
fi
step "unit tests" "$(bin luau)" tests/run.luau
step "config tests" python3 tools/test_config.py "$(bin luau)"
step "maps" python3 tools/check_town.py
step "UI" python3 tools/check_ui.py
step "names" python3 tools/check_names.py
if [ $fail -ne 0 ]; then echo "SOME CHECKS FAILED"; exit 1; fi
echo "ALL CHECKS PASSED"
