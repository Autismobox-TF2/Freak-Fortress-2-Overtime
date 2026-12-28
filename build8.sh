cd ~/ff2-staging/codecheck; sed -n '/^one()/,/^ \$S/p' build.sh > /dev/null
S=~/ff2-staging/sm/addons/sourcemod/scripting; I=~/ff2-staging/src/addons/sourcemod/scripting/include; git -C src fetch -q origin
for b in before:origin/main after:origin/claude/fix-long-boss-page lang:origin/claude/fix-description-fallback both:MERGE; do n=${b%%:*}; rm -rf tree/early; mkdir -p tree/early; R=${b#*:}; [ $R = MERGE ] && R=$(git -C src merge-tree --write-tree origin/claude/fix-long-boss-page origin/claude/fix-description-fallback | head -1); git -C src archive $R addons/sourcemod/scripting | tar x -C tree/early
 (cd tree/early/addons/sourcemod/scripting; cp -n $I/*.inc include/; for p in core:freak_fortress_2 ; do $S/spcomp64 -E -O2 -v0 -i include -i $S/include -o ~/ff2-staging/codecheck/smx/page-$n-${p%%:*}.smx ${p#*:}.sp && echo ok $n $p; done); done; rm -rf tree/early
$S/spcomp64 -E -v0 -i $S/include -o smx/page_test.smx page_test.sp && echo ok test
