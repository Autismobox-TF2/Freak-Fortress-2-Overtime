# Freak Fortress 2: Overtime

A boss fighting gamemode as a plugin for Team Fortress 2.

## AI Disclaimer

Humans created the art, balance, and design decisions for this project.  
AI is used to write and review code, and for automated testing.

## Migrating

Don't have Freak Fortress on your server yet? See the [installation](https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime#installation) instructions.  
Already have FF2Rewrite and want to install FF2: Overtime? Your bosses and (sub)plugins should work in FF2 Overtime. See [Switching from FF2R to FF2OT](docs/switching-from-ff2r-to-overtime.md)  
Want to use our bosses and abilities in FF2Rewrite? See [Our bosses and abilities on Batfoxkid's version](docs/bosses-on-the-original.md)


## Installation:

### With SourceMod already installed:

You need SourceMod 1.12 or newer.

1. Download `New-Server-Files` from the [releases](https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime/releases)
2. Copy the `addons`, `materials`, `models`, `scripts` and `sound` folders from the ZIP to your server's `tf` folder.
3. Restart the server.

### Starting from a vanilla TF2 server

A guide on how to get from a TF2 server without any plugins to your first boss round.

1. Install a normal tf2 server and stop it. [Testing in the game](docs/testing-in-game.md#1-make-a-server) has the commands.
2. Download the latest build of [Metamod:Source](https://www.sourcemm.net/downloads.php) for your server's system
3. Copy the `addons` folder from the download to your server's `tf` folder.
4. Download the latest stable build of [SourceMod](https://www.sourcemod.net/downloads.php?branch=stable) for the same system.
5. Copy the `addons` and `cfg` folders from the download to your server's `tf` folder.
6. Download `New-Server-Files` from the [releases](https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime/releases).
7. Copy the `addons`, `materials`, `models`, `scripts` and `sound` folders from the ZIP to your server's `tf` folder.
8. Start the server.
9. Type `sm plugins list` in the server console. The list shows `Freak Fortress 2: Overtime`.
10. Type `map arena_lumberyard` in the server console. Boss rounds need an `arena_` or `vsh_` map.
11. Join the server and pick a team and a class.
12. Let a friend join too, or type `tf_bot_add` in the server console. A round needs at least two players.

The first round starts after about a minute and a half. One player is then the boss.

## Updating:

1. Download `Update-Existing-Server-Files` from the [releases](https://github.com/Autismobox-TF2/Freak-Fortress-2-Overtime/releases)
2. Copy the `addons` and `scripts` folders from the ZIP to your server's `tf` folder.
3. (OPTIONAL) In your server, open the folder `tf/addons/sourcemod/data/freak_fortress_2`. There are some optional updated files with "_new" in their name such as `weapons_rewrite_new.cfg`. If you never changed the non-new versions of these files, simply delete your old file and remove the `_new` from the updated file's name to update. If you've ever changed these files yourself, you can copy over the changes from the new file to your own.
4. Restart the server.

## Other plugins:

Recommended:

- [SM-TFEconData](https://github.com/nosoop/SM-TFEconData)
- [TF2Attributes](https://github.com/FlaminSarge/tf2attributes)
- [SMExt-TFEconDynamic](https://github.com/nosoop/SMExt-TFEconDynamic) or [SM-TFCustAttr](https://github.com/nosoop/SM-TFCustAttr)
- [VScript-Ext](https://github.com/Mikusch/vscript-ext) (VScript Support)
- [SM-TFUtils](https://github.com/nosoop/SM-TFUtils) (Ability Lag Compensation)

Supported:

- [TF2Items](https://github.com/nosoop/SMExt-TF2Items) (Improved Weapon Generation), read [the notes](docs/tf2items.md) first
- [TFOnTakeDamage](https://github.com/nosoop/SM-TFOnTakeDamage) (Native Mini-Crits)
- [SteamWorks](https://github.com/ExperimentFailed/SteamWorks) (Server Game Description)
- [File Network](https://github.com/Batfoxkid/File-Network) (Late Download Support)
- [SM-TFCustomWeaponsX](https://github.com/nosoop/SM-TFCustomWeaponsX) (Weapon Config Section)
- [Custom Weapons 3](https://forums.alliedmods.net/showthread.php?t=285258) (Weapon Config Section)
- [Goomba](https://github.com/Flyflo/SM-Goomba-Stomp-Addons) (Boss Supported)

## Bots:

TF2's own bots (`tf_bot_add` or `tf_bot_quota`) go after the nearest enemy, as the boss and against it. They need a navigation file of the map to find the way. TF2 has none for `arena_` and `vsh_` maps, so make one for each map you play with bots:

1. Load the map on a server without players.
2. Type `sv_cheats 1` and then `nav_generate` in the server console.
3. Wait until the map changes, which takes from 15 seconds to twelve minutes. `maps/MAPNAME.nav` is then ready. Type `sv_cheats 0` and then `map MAPNAME`.

Without the file, bots only walk straight at an enemy. `ff2_boss_bots` is the setting: `0` leaves everything to TF2's own bots, `1` helps only bosses and their minions, and `2` helps all bots.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to report a bug, suggest something or make a change.

## Credits

- [Batfoxkid](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite) - The original Freak Fortress 2 Rewrite, which this is a fork of
- [VSH2](https://github.com/VSH2-Devs/Vs-Saxton-Hale-2) - ConfigMap system
- [Artvin](https://github.com/artvin01) - Boss vs Boss testing and support
- [Marxvee](https://github.com/Marxvee) - HUDs, scores, disguises, menu abilities
- [Kirillian](https://github.com/KirillianAmu) - Dome model from [VSH Rewrite](https://github.com/redsunservers/VSH-Rewrite)
- Authors of the older ability plugins that many of our abilities were based on. They are named in [Old plugins behind our abilities](docs/old-plugin-credits.md)
- Contributors to the [classic](https://github.com/Steell/Freak-Fortress-2), [better](https://github.com/50DKP/FF2-Official), [spicy](https://github.com/shadow93/FreakFortressBBG), and [crazy](https://github.com/Batfoxkid/FreakFortressBat) versions of FF2.
