# Switching from FF2R to FF2OT

A guide on how to switch your server from Batfoxkid's FF2 Rewrite (FF2R) to Freak Fortress 2: Overtime (FF2OT).  
You keep your bosses, boss list and settings.  
Tested from 1.3.320.

You need SourceMod 1.12 or newer.

## Switch

1. Stop the server.
2. Make a copy of your `tf/addons/sourcemod` folder.
3. Download `Update-Existing-Server-Files` from the [latest release](https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime/releases/latest).
4. Copy everything inside the `Update-Existing-Server-Files` folder of the zip to your `tf` folder. Overwrite the files that are there.
5. In your server's `tf/addons/sourcemod/plugins` folder, delete `ff2r_epic_abilities.smx`, `ff2r_gray_abilities.smx` and `ff2r_danmaku_abilities.smx`. FF2OT has their abilities in other plugins, so your bosses keep working.
6. (OPTIONAL) In your server, open the folder `tf/addons/sourcemod/data/freak_fortress_2`. There are some optional updated files with "_new" in their name such as `weapons_rewrite_new.cfg`. If you never changed the non-new versions of these files, simply delete your old file and remove the `_new` from the updated file's name to update. If you've ever changed these files yourself, you can copy over the changes from the new file to your own.
7. Start the server.

`sm plugins list` in the server console now shows `Freak Fortress 2: Overtime` with the version you downloaded.

## Crashes

If TF2 crashes when players spawn, look at [TF2Items](tf2items.md) first.
