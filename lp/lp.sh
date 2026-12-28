#!/bin/bash
# lp.sh [try] : on #5 (take it first with using.py): pictures of the page of a boss with a long description. The normal build first, then after "pf_set 95 after" and leaving, claude/fix-long-boss-page + claude/fix-description-fallback.
# pf_set N after: 95 leave now, new build. 96 English. 97 Russian. 49 done, leave. Puts the server back
cd ~/ff2-staging/client/lp; C=17bac3c9-32e3-425a-a32e-1c4b6277432a; export FF2_SERVER=$C; T=/home/container/tf; S=$T/addons/sourcemod; P=$S/plugins; F=$S/data/test_request.txt; L=$S/data/freak_fortress_2/characters.cfg; K=keep.tgz; rm -f lp.stop
con(){ timeout 40 python3 ~/ff2-staging/con.py "$@" | grep -av "setsteam\|assword\|7656"; }; say(){ echo "$(date -u +%T) $*"; }; empty(){ con 1 status | grep -q "^players : 0 humans"; }
gone(){ local n=0; while [ $n -lt 3 ]; do empty && n=$((n+1)) || n=0; sleep 3; done; }
restart(){ con 1 quit >/dev/null; sleep 60; for i in $(seq 30); do con 1 status | grep -q "^map  " && break; sleep 5; done; sleep 10; bash ../start.sh 5 | tail -1; rules; }
rules(){ con 1 "ff2_pref_blacklist 4" "ff2_game_ranks 2" >/dev/null; con 1 ff2_pref_blacklist ff2_game_ranks | grep '" = "'; }
empty || { say "somebody is on"; exit 1; }
docker exec $C sh -c "cd $T && tar czf - addons/sourcemod/plugins/freak_fortress_2.smx addons/sourcemod/data/freak_fortress_2/characters.cfg cfg/sourcemod/FF2Rewrite.cfg" > $K; [ $(tar tzf $K | wc -l) = 3 ] || { say "no backup"; exit 1; }
put(){ docker exec -i $C sh -c "cat > $P/$2.t && mv $P/$2.t $P/$2" < $1; }
lang(){ ME=$(con 1 status | grep -a "U:1:" | sed -nE 's/^# *([0-9]+) .*/\1/p' | head -1); con 0.7 "lp_lang ${ME:-0} $1" | grep "\[LP\]"; }
back(){ gone; docker exec $C sh -c "rm -f $P/lp_lang.smx $F"; docker exec -i $C tar xzf - -C $T --no-same-owner < $K; restart; con 1 "ff2_pref_blacklist -1" "ff2_game_ranks 0" >/dev/null; [ "$(tar xzOf $K addons/sourcemod/plugins/freak_fortress_2.smx | md5sum)" = "$(docker exec $C cat $P/freak_fortress_2.smx | md5sum)" ] && say "OLD BACK" || say "NOT BACK"; echo LPDONE; }
{ echo '"Freak Fortress 2"'; echo "{"; for b in asuna robosoldier gentlespy asuna_duo $(docker exec $C sed -nE 's/^\s*"?companion"?\s+"([^"]*)".*/\1/p' $S/configs/freak_fortress_2/asuna_duo.cfg | tr -d '\r'); do echo "	\"$b\"	\"\""; done; echo "}"; } | docker exec -i $C sh -c "cat > $L"
put before.smx freak_fortress_2.smx; put lp_lang.smx lp_lang.smx
if [ "$1" = try ]; then put after.smx freak_fortress_2.smx; restart; con 2 "sm plugins info freak_fortress_2" ff2_boss "lp_lang 0 ru" | grep -E "Title|Status|ailed|^#|LP"; docker exec $C md5sum $P/freak_fortress_2.smx; md5sum after.smx; back; exit; fi
restart; docker exec $C rm -f $F; say "waiting, build without the change"
while [ ! -e lp.stop ] && [ $SECONDS -lt 7200 ]; do Q=$(docker exec $C sh -c "[ -e $F ] && cat $F && rm $F"); [ -z "$Q" ] && { sleep 0.5; continue; }; say "asked $Q"; R="FAILED: not in the list"
 case "${Q%% *}" in
 95) con 0.3 "tr_answer READY leave now, and join again in 2 minutes after the usual check" >/dev/null; gone; put after.smx freak_fortress_2.smx; restart; say "new build on"; continue;;
 96) R="READY $(lang en)";;
 97) R="READY $(lang ru)";;
 49) R="READY thank you, leave now"; touch lp.stop;;
 esac; con 0.3 "tr_answer $R" >/dev/null; say "$R"; done
back
