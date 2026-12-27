cd ~/ff2-staging/codecheck
S=~/ff2-staging/sm/addons/sourcemod/scripting; I=~/ff2-staging/src/addons/sourcemod/scripting/include; git -C src fetch -q origin
one(){ n=$1; rm -rf tree/end-$n; mkdir -p tree/end-$n smx/end-$n; git -C src archive $2 addons/sourcemod/scripting | tar x -C tree/end-$n
 cd tree/end-$n/addons/sourcemod/scripting; cp --update=none $I/*.inc include/; ls freak_fortress_2.sp ff2r_*_abilities.sp | xargs -P 4 -I{} sh -c "$S/spcomp64 -E -O2 -v0 -i include -i $S/include -o ~/ff2-staging/codecheck/smx/end-$n/\$(basename {} .sp).smx {} && echo ok $n {}"; }
(one before origin/main); (one after origin/claude/fix-shutdown-errors); rm -rf tree/end-*
$S/spcomp64 -E -v0 -i $I -i $S/include -o cc_test.smx cc_test.sp && echo ok test
