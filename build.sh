#!/bin/bash
# Builds main and every fix branch into smx/
cd ~/ff2-staging/codecheck; S=~/ff2-staging/sm/addons/sourcemod/scripting; I=~/ff2-staging/src/addons/sourcemod/scripting/include
[ -d src ] || git clone -q https://github.com/Autismobox-TF2/Freak-Fortress-2-Rewrite src
git -C src fetch -q origin; mkdir -p smx tree log
one(){ # tree ref plugin name patch
 rm -rf tree/$4; mkdir -p tree/$4; git -C src archive $2 addons/sourcemod/scripting | tar x -C tree/$4
 cd tree/$4/addons/sourcemod/scripting; cp -n $I/*.inc include/
 [ "$5" = n ] && sed -i 's/if(!IsFakeClient(client))/if(!IsClientSourceTV(client))/' freak_fortress_2/core/filenetwork.sp
 [ "$5" = s ] && sed -i 's/EmitGameSound(targets, count, \("Announcer[^"]*"\));/& PrintToServer("[TEST] plays %s", \1);/' freak_fortress_2/abilities/robots.sp && sed -i 's/Bosses_PlaySoundToAll(victim, "sound_full_rage".*;/& PrintToServer("[TEST] plays sound_full_rage at %.0f%% rage", rage);/' freak_fortress_2/core/events.sp
 [ "$5" = p ] && sed -i 's/if(IsClientInGame(target) \&\& !IsFakeClient(target))/if(IsClientInGame(target))/' freak_fortress_2/abilities/robots.sp && sed -i 's/^\(\t*\)VFormat(message, sizeof(message), buffer, 5);/&PrintToServer("[TEST] text for %d: %s", client, message);/' freak_fortress_2/core/stocks.sp freak_fortress_2/abilities/robots.sp && sed -i 's/!IsFakeClient(i)/!IsClientSourceTV(i)/; s/^\(\t*\)VFormat(message, sizeof(message), buffer, 5);/&PrintToServer("[TEST] text for %d: %s", client, message);/' freak_fortress_2/abilities/danmaku_soul.sp && python3 - <<'P'
p='freak_fortress_2/core/preference.sp'; r=open(p,newline='').read(); a='if(IsFakeClient(target))'; j=r.index(a,r.index('static int PartyInviteH')); open(p,'w',newline='').write(r[:j]+'if(IsClientSourceTV(target))'+r[j+len(a):])
P
 $S/spcomp64 -E -O2 -v0 -i include -i $S/include -o ~/ff2-staging/codecheck/smx/$4.smx $3.sp && echo "ok $4" || echo "FAILED $4"; }
export -f one; export S I; F=freak_fortress_2; D=ff2r_default_abilities; o=origin/claude/fix-
{ echo x origin/main $F main; echo x origin/main $D main-def; echo x origin/main $F bots-main p; echo x origin/main ff2r_minion_abilities robot-main p
for b in modifier-by-name party-leader-left new-player-settings weapon-attribute-list boss-name-language modifier-chance health-bar-new-map companion-whitelist ending-music remove-500-points database-leftovers full-rage-sound spy-boss-voice boss-commands folder-handle normal-map-settings dome-next-map; do echo x $o$b $F $b; done
for b in many-buildings multimelee unlisted-models remove-only-weapon; do echo x $o$b $D $b; done
for p in attack status; do echo x ${o}heal-over-lives ff2r_${p}_abilities heal-over-lives-$p; done; for p in weapon minion menu spellmenu trigger attack status; do echo x origin/main ff2r_${p}_abilities main-$p; done; echo x origin/main ff2r_weapon_abilities text-main p; echo x ${o}danmaku-difficulty-text ff2r_weapon_abilities text-danmaku-difficulty-text p
for b in stolen-weapon-body weapon-swap-leftovers danmaku-old-hats danmaku-rank-loss; do echo x $o$b ff2r_weapon_abilities $b; done
for b in medic-revives revive-in-hazard minion-refund bomb-return engineer-robot-teleporter announcer-another; do echo x $o$b ff2r_minion_abilities $b; done
echo x ${o}partner-spells ff2r_menu_abilities partner-spells; for p in menu spellmenu trigger; do echo x ${o}player-count-formula ff2r_${p}_abilities player-count-formula-$p; done
echo x origin/main $F files-main n; for b in filenet-command-twice filenet-retry filenet-custom-folder; do echo x $o$b $F files-$b n; done
echo x origin/main $F sound-core-main s; echo x ${o}full-rage-sound $F sound-core-full-rage-sound s; echo x origin/main ff2r_minion_abilities sound-main s; for b in engineer-robot-teleporter announcer-another; do echo x $o$b ff2r_minion_abilities sound-$b s; done
for b in party-invite-boss old-party-invites; do echo x $o$b $F bots-$b p; done; echo x ${o}boss-name-language ff2r_minion_abilities robot-boss-name-language p; echo x ${o}boss-name-language $F bots-boss-name-language p; } | xargs -P 6 -L 1 bash -c 'one "$@"' _ > log/build.txt 2>&1
rm -rf tree; $S/spcomp64 -E -v0 -i $I -i $S/include -o cc_test.smx cc_test.sp && $S/spcomp64 -E -v0 -i $I -i $S/include -o smx/cc_files.smx cc_files.sp || echo FAILED test; grep -c ^ok log/build.txt; grep -v ^ok log/build.txt | head; python3 names.py; ls smx | wc -l
