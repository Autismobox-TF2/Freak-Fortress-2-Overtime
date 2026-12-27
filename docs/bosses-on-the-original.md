# Our bosses and abilities on Batfoxkid's version

For servers that want to keep [Batfoxkid's Freak Fortress 2 Rewrite](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite). Everything here works on that version without changes to it. Tested on 1.3.320.

You need SourceMod 1.12 or newer.

## Install the ability plugins

1. Install these two, if you don't have them:
   - [TF Econ Data](https://github.com/nosoop/SM-TFEconData). `ff2r_epic_abilities` of Batfoxkid's version doesn't load without it, and many bosses use that plugin.
   - [VScript-Ext](https://github.com/Mikusch/vscript-ext). Without it, the rockets of sentry guns fill the server console with errors.
2. Download `Ability-Plugins` from the [latest release](https://github.com/Autismobox-TF2/Freak-Fortress-2-Rewrite/releases/latest).
3. Copy everything inside the `Ability-Plugins` folder of the zip to your `tf` folder.
4. Restart the server.

`sm plugins list` in the server console now shows ten new plugins, such as `Freak Fortress 2: Rewrite - Movement Abilities`.

Keep `ff2r_epic_abilities`, `ff2r_gray_abilities` and `ff2r_danmaku_abilities` on this version. Bosses use them.

## Add a boss

1. Copy the folders `addons`, `materials`, `models` and `sound` of the boss to your `tf` folder.
2. Install what `BOSS.md` lists under "Needs".
3. Put `materials`, `models` and `sound` on your FastDL too, if you have one.
4. Open `tf/addons/sourcemod/data/freak_fortress_2/characters.cfg`. Add the file name of the boss without `.cfg` under `"bosses"`:

   ```
   "bosses"
   {
   	"saxtonhale"	""
   	"mr_dan"	""
   }
   ```
5. Change the map.

The boss is now in the `/ff2` menu. An admin can test it with `ff2_makeboss`.

The map only loads as many bosses as `"limit"` says, picked at random. Raise it if you have more bosses than that.

## Crashes

If TF2 crashes when players spawn, look at [TF2Items](../README.md#tf2items) first.
