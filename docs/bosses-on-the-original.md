# Our bosses and abilities on Batfoxkid's version

A guide on how to use Freak Fortress 2: Overtime (FF2OT) bosses and abilities in Batfoxkid's FF2 Rewrite.  
This is NOT how to install FF2OT. For that, see the [install guide](../README.md#installation).  
Tested on 1.3.320.

You need SourceMod 1.12 or newer.

## Install the ability plugins

1. Install [TF Econ Data](https://github.com/nosoop/SM-TFEconData). `ff2r_epic_abilities` of Batfoxkid's version doesn't load without it, and many bosses use that plugin.
2. Install [VScript-Ext](https://github.com/Mikusch/vscript-ext). Without it, the rockets of sentry guns fill the server console with errors.
3. Download `Ability-Plugins` from the [latest release](https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime/releases/latest).
4. Copy everything inside the `Ability-Plugins` folder of the zip to your `tf` folder.
5. Restart the server.

`sm plugins list` in the server console now shows ten new plugins, such as `Freak Fortress 2: Overtime - Movement Abilities`.

## Add a boss

1. Download your boss.
2. In your server's `tf` folder, put the boss' `addons`, `materials`, `models` and `sound` folders.
3. If you have FastDL, put the boss' `materials`, `models` and `sound` folders there too.
4. In your server, open the file `tf/addons/sourcemod/data/freak_fortress_2/characters.cfg`. Add the file name of the boss without `.cfg` under `"bosses"`:

   ```
   "bosses"
   {
   	"saxtonhale"	""
   	"new_boss_name"	""
   }
   ```
5. Change the map.

The boss is now in the `/ff2` menu.  
An admin can test the boss by becoming it with the command `ff2_makeboss @me "Boss Name"`. Use the name from the `/ff2` menu.

## Settings that do nothing there

Batfoxkid's version ignores these settings of a boss:

| Setting | What happens instead |
| --- | --- |
| `"ragefromdamage" "0"` | The boss still gains rage from taking damage |

## Crashes

If TF2 crashes when players spawn, look at [TF2Items](tf2items.md) first.
