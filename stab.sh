# stab.sh start|try BOSS [HP]|stop : a Spy bot backstabs a boss, in an extra game (rel1103) on #1 that runs under gdb. BUILD=before|after for start
S=6c8170f6-d398-43ad-897d-2ccbbf0ff261; N=7; R=/home/container/extra$N; M=$R/tf/addons/sourcemod; cd ~/ff2-staging/codecheck
con(){ docker exec $S sh -c "wc -l < $R/out.log" > /tmp/sbn; for c in "${@:2}"; do docker exec $S sh -c "timeout 3 sh -c 'echo \"\$1\" > $R/in' _ \"\$0\"" "$c"; sleep .3; done; sleep $1; docker exec $S tail -n +$(( $(cat /tmp/sbn) + 1 )) $R/out.log; }
case $1 in
start) for f in bcfg/b_*.cfg; do docker exec -i $S sh -c "cat > $M/configs/freak_fortress_2/$(basename $f)" < $f; done; docker exec -i $S sh -c "cat > $M/data/freak_fortress_2/characters.cfg" < bcfg/list.cfg; docker exec -i $S sh -c "cat > $M/plugins/stab_test.smx" < smx/stab_test.smx
 for f in ${FILES}; do docker exec -i $S sh -c "cat > $M/plugins/$(echo ${f#*:}).smx" < smx/${f%%:*}.smx; done
 docker exec $S sh -c "cd $R; grep -q gdb run.sh || sed -i 's#exec ./srcds_linux#exec gdb -batch -ex \"set pagination off\" -ex \"handle SIGCHLD SIGPIPE SIGALRM nostop noprint\" -ex run -ex \"bt 45\" -ex \"info registers\" --args ./srcds_linux#' run.sh; cat run.sh";;
boot) docker exec $S bash -c "cd $R; [ -e out.log ] && mv out.log out.\$(date +%s).log; rm -f in; mkfifo in; export LD_LIBRARY_PATH=$R:$R/bin; (sleep infinity > in) & echo \$! > hold; nohup script -qfc 'bash run.sh' /dev/null < in > out.log 2>&1 & sleep 5; pgrep -f 'srcds_linux.*-port 27107' | tail -n1 > $R/pid; cat $R/pid";;
con) con "${@:2}";;
esac
