"""icons.py ICONS_FOLDER FRAME OUT : the pictures of the cards that have nothing to see, a TF2 icon before the blurred railway (Jojo, 29 December: "looks fine")"""
import subprocess as S,sys,os
src,frame,out=sys.argv[1:4]; os.makedirs(out,exist_ok=True)
CARDS={'speaker':'sound special_action_sounds rage_action_sounds rage_target_sound special_announcer','dec24_battle_music_large':'rage_music','w_toolbox_large':'rage_change_setting chain special_danmaku_changes special_danmaku_soul target-always-listed','backpack_01':'rage_restore_loadout rage_danmaku_resupply',
 'leaderboard_class_heavy_chief':'special_robot target-not-sapped','bomb_carried':'special_bomb_point','hud_obj_status_tele_exit':'special_mvm_teleporter','hud_icon_attack':'special_danmaku_waves','ico_time_none':'rage_slow_time special_round_end','hud_icon_capture':'special_start','leaderboard_class_heavy_giant':'special_danmaku_killtrack','class_sel_sm_random':'rage_nothing rage_no_stairs','ico_reel':'special_noanims','ico_metal':'rage_stunsg-drain'}
HIGH={'dec24_battle_music_large':200,'w_toolbox_large':190,'backpack_01':180,'class_sel_sm_random':150,'ico_time_none':110,'leaderboard_class_heavy_chief':115,'leaderboard_class_heavy_giant':115,'hud_obj_status_tele_exit':150}
BG='[0]crop=iw:trunc(iw*256/960)*2,scale=480:256:flags=lanczos,gblur=sigma=16,eq=brightness=-0.1:saturation=0.9[b]'
run=lambda *a:S.run(['ffmpeg','-v','error','-y',*a],check=True)
for icon,cards in CARDS.items():
    for c in cards.split():
        if icon=='speaker': run('-loop','1','-framerate','25','-i',frame,'-framerate','5','-i',src+'/tf2_speaker_icon-%d.png','-filter_complex',BG+';[1]scale=128:128:flags=lanczos,fps=25[i];[b][i]overlay=(W-w)/2-12:(H-h)/2:shortest=1','-c:v','libvpx-vp9','-crf','34','-b:v','0','-pix_fmt','yuv420p',f'{out}/{c}.webm')
        else: run('-i',frame,'-i',f'{src}/{icon}.png','-filter_complex',f"{BG};[1]format=rgba,scale=-1:{HIGH.get(icon,150)}:flags=lanczos,split[i][s];[s]colorchannelmixer=rr=0:gg=0:bb=0:aa=0.55,pad=iw+40:ih+40:20:20:color=0x00000000,gblur=sigma=5:planes=15[sh];[b][sh]overlay=(W-w)/2:(H-h)/2+5[c];[c][i]overlay=(W-w)/2:(H-h)/2",'-frames:v','1','-q:v','3',f'{out}/{c}.jpg')
