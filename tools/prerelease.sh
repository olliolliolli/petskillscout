#!/bin/sh
# Every offline check before a release: whole-addon simulation, behaviour
# tests of each feature, all unit tests, and the RevUI build + simulation.
# Usage (from repo root): sh tools/prerelease.sh
LUA="python ../scripts/lua51.py"
ADDON="$PWD/PetSkillScout"
fails=0
run() { # name, command...
  name=$1; shift
  out=$("$@" 2>&1)
  last=$(printf '%s\n' "$out" | grep -E "passed|errors" | tail -1)
  bad=$(printf '%s\n' "$out" | grep -E "^FAIL|^ERROR" )
  printf '%-22s %s\n' "$name" "$last"
  if [ -n "$bad" ]; then printf '%s\n' "$bad" | sed 's/^/    /'; fails=$((fails + 1)); fi
}
run "escapes" python tools/tests/escapes.py PetSkillScout
# WoW-aware Lua check (wowlua-ls): a warning not in tools/tests/wowlua_baseline.txt fails.
wl=$(python -I tools/tests/wowlua_test.py 2>&1)
printf '%-22s %s\n' "wowlua" "$(printf '%s\n' "$wl" | tail -1)"
if printf '%s\n' "$wl" | grep -q '^!!'; then printf '%s\n' "$wl" | grep '^!!' | sed 's/^/    /'; fails=$((fails + 1)); fi
run "sim (whole addon)" $LUA tools/tests/sim.lua PetSkillScout
run "features" $LUA tools/tests/test_features.lua "$ADDON"
for t in tools/tests/test_*.lua; do
  n=$(basename "$t" .lua)
  [ "$n" = "test_features" ] && continue
  run "$n" $LUA "$t" "$ADDON"
done
PYTHONIOENCODING=utf-8 python tools/revui/build.py ../revui > /dev/null
run "revui sim" $LUA tools/revui/sim.lua ../revui/RevUI
wr=$(python -I tools/tests/wowlua_test.py ../revui/RevUI --base=wowlua_baseline_revui.txt 2>&1)
printf '%-22s %s\n' "revui wowlua" "$(printf '%s\n' "$wr" | tail -1)"
if printf '%s\n' "$wr" | grep -q '^!!'; then printf '%s\n' "$wr" | grep '^!!' | sed 's/^/    /'; fails=$((fails + 1)); fi
# Every window of the Forever UI (tree from the game's XML) under the theme.
# The tree is rebuilt from ../ui-forever when it is newer than the data file.
if [ ../ui-forever/version.txt -nt tools/revui/uitree_data.lua ]; then
  python tools/revui/uitree.py ../ui-forever tools/revui/uitree_data.lua > /dev/null
fi
run "revui windows" $LUA tools/revui/uisim.lua ../revui/RevUI
echo "suites with failures: $fails"
