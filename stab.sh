# stab.sh start|try BOSS [HP]|stop : a Spy bot backstabs a boss, in an extra game (rel1103) on #1 that runs under gdb. BUILD=before|after for start
S=6c8170f6-d398-43ad-897d-2ccbbf0ff261; N=7; R=/home/container/extra$N; M=$R/tf/addons/sourcemod; cd ~/ff2-staging/codecheck
con(){ docker exec $S sh -c "wc -l < $R/out.log" > /tmp/sbn 2>/dev/null; [ -s /tmp/sbn ] || echo 0 > /tmp/sbn; for c in "${@:2}"; do docker exec $S sh -c "timeout 3 sh -c 'echo \"\$1\" > $R/in' _ \"\$0\"" "$c"; sleep .3; done; sleep $1; docker exec $S tail -n +$(( $(cat /tmp/sbn) + 1 )) $R/out.log; }
case $1 in
start) for f in bcfg/b_*.cfg; do docker exec -i $S sh -c "cat > $M/configs/freak_fortress_2/$(basename $f)" < $f; done; docker exec -i $S sh -c "cat > $M/data/freak_fortress_2/characters.cfg" < bcfg/list.cfg; docker exec -i $S sh -c "cat > $M/plugins/stab_test.smx" < smx/stab_test.smx
 for f in ${FILES}; do docker exec -i $S sh -c "cat > $M/plugins/$(echo ${f#*:}).smx" < smx/${f%%:*}.smx; done
 docker exec $S sh -c "cd $R; grep -q gdb run.sh || sed -i 's#exec ./srcds_linux#exec gdb -batch -ex \"set pagination off\" -ex \"handle SIGCHLD SIGPIPE SIGALRM nostop noprint\" -ex run -ex \"bt 45\" -ex \"info registers\" -ex \"x/40i \\\$eip-90\" --args ./srcds_linux#' run.sh; cat run.sh";;
boot) docker exec $S bash -c "cd $R; [ -e out.log ] && mv out.log out.\$(date +%s).log; rm -f in; mkfifo in; export LD_LIBRARY_PATH=$R:$R/bin; (sleep infinity > in) & echo \$! > hold; nohup script -qfc 'bash run.sh' /dev/null < in > out.log 2>&1 & sleep 5; pgrep -f '[s]rcds_linux.*-port 27107' | tail -n1 > $R/pid; cat $R/pid";;
con) con "${@:2}";;
case) # case BOSS [extra console command]: boots when needed, one backstab
 docker exec $S sh -c "pgrep -f '[s]rcds_linux.*-port 27107' > /dev/null" || { bash stab.sh boot > /dev/null; sleep 7; con 3 "sv_cheats 1" "tf_allow_server_hibernation 0" "tf_bot_quota 0" "mp_autoteambalance 0" "mp_teams_unbalance_limit 0" "ff2_game_raids 0" "bot -team red -class soldier" "bot -team red -class soldier" "bot -team red -class heavyweapons" "bot -team blue -class medic" "mp_waitingforplayers_cancel 1" > /dev/null; }
 for i in $(seq 30); do O=$(con 1 sb_who); echo "$O" | grep -q "round 7" && echo "$O" | grep -q "boss 1" && break; sleep 1; done; [ -n "$SHOW" ] && echo "$O" | grep SB
 B=$(echo "$O" | sed -n 's/^\[SB\] \([0-9]*\) .*boss 1.*/\1/p' | head -1); V=$(echo "$O" | sed -n 's/^\[SB\] \([0-9]*\) .*team 2 alive 1.*boss 0.*/\1/p' | head -1)
 echo "=== $2 ${3} (boss $B, spy $V)"; con 6 ${3:+"$3"} "sb_boss $B $2" "cc_class $V 8" "sb_stab $V $B ${HP:-125}" | grep "^\[SB\]\|SIG\|^=>\|^#[0-6] \|rror" | cut -c1-170;;
garden) B=1; echo "=== garden $2"; con 6 "sb_boss 1 $2" "cc_class 2 3" "sb_garden 2" "sb_stab 2 1 200" | grep "^\[SB\]\|SIG\|^=>\|^#[0-6] \|rror" | cut -c1-170;;
hits) echo "=== hits $2"; con 1 "sb_boss 1 $2" "sb_slot 1 20" "cc_hp 2 ${HP:-200}" "cc_hp 3 ${HP:-200}" "cc_hp 4 ${HP:-200}" > /dev/null; con ${3:-6} "sb_hit 2 1" > /tmp/sbh; grep "SIG\|^=>\|^#[0-6] \|rror\|andles" /tmp/sbh | cut -c1-170 | head -20; echo "damage events $(grep -c "\[SB\] hurt" /tmp/sbh), deaths $(grep -c "\[SB\] death" /tmp/sbh), uses $(grep -c "ability rage_test_count" /tmp/sbh)";;
hop) echo "=== hop $2"; con 6 "sb_boss 1 $2" "sb_hop 1" "sb_slot 1 20" | grep "hops in";;
rick) echo "=== $2 of Rick"; con 1 "sb_boss 1 b_rick" "cc_kill 3 1" "cc_kill 4 1" > /dev/null; bash stab.sh ${2} b_rick; con 1 sb_who | grep "SB";;
esac
