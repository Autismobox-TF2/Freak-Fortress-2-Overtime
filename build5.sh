cd ~/ff2-staging/codecheck; sed -n '/^one()/,/^ \$S/p' build.sh > /dev/null
S=~/ff2-staging/sm/addons/sourcemod/scripting; I=~/ff2-staging/src/addons/sourcemod/scripting/include; git -C src fetch -q origin
for b in before:origin/main after:origin/claude/fix-early-team-command; do n=${b%%:*}; rm -rf tree/early; mkdir -p tree/early; git -C src archive ${b#*:} addons/sourcemod/scripting | tar x -C tree/early
 (cd tree/early/addons/sourcemod/scripting; cp -n $I/*.inc include/; for p in core:freak_fortress_2 minion:ff2r_minion_abilities weapon:ff2r_weapon_abilities; do $S/spcomp64 -E -O2 -v0 -i include -i $S/include -o ~/ff2-staging/codecheck/smx/early-$n-${p%%:*}.smx ${p#*:}.sp && echo ok $n $p; done); done; rm -rf tree/early
$S/spcomp64 -E -v0 -i $S/include -o smx/early_test.smx early_test.sp && echo ok test
