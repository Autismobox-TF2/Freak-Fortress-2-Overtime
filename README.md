# Ｆｒｅａｋ　Ｆｏｒｔｒｅｓｓ　２：　Ｒｅｗｒｉｔｅ

### A base for making custom bosses in Team Fortress 2 and another generation of the Vs. Saxton Hale gamemode.

## Installation:

**[View Releases](https://github.com/Autismobox-TF2/Freak-Fortress-2-Rewrite/releases)**  
`New-Server` has everything for a server without Freak Fortress 2  
`Update-Existing-Server` updates a server that already has it. Your bosses and settings stay

1. Download the zip that fits your server.
2. Copy everything inside the folder of the zip to your server's `tf` folder.
3. Restart the server.

Coming from Batfoxkid's version? See [Switching from FF2R to Freak Fortress 2: Overtime](docs/switching-from-ff2r-to-overtime.md)  
Want to keep it? See [Our bosses and abilities on Batfoxkid's version](docs/bosses-on-the-original.md)

Recommended:

- **[SM-TFEconData](https://github.com/nosoop/SM-TFEconData)**
- [TF2Attributes](https://github.com/FlaminSarge/tf2attributes)
- [SMExt-TFEconDynamic](https://github.com/nosoop/SMExt-TFEconDynamic) or [SM-TFCustAttr](https://github.com/nosoop/SM-TFCustAttr)
- [VScript-Ext](https://github.com/Mikusch/vscript-ext) (VScript Support)
- [SM-TFUtils](https://github.com/nosoop/SM-TFUtils) (Ability Lag Compensation)

Supported:

- [TF2Items](https://github.com/nosoop/SMExt-TF2Items) (Improved Weapon Generation), read [the notes below](#tf2items) first
- [TFOnTakeDamage](https://github.com/nosoop/SM-TFOnTakeDamage) (Native Mini-Crits)
- [SteamWorks](https://github.com/ExperimentFailed/SteamWorks) (Server Game Description)
- [File Network](https://github.com/Batfoxkid/File-Network) (Late Download Support)
- [SM-TFCustomWeaponsX](https://github.com/nosoop/SM-TFCustomWeaponsX) (Weapon Config Section)
- [Custom Weapons 3](https://forums.alliedmods.net/showthread.php?t=285258) (Weapon Config Section)
- [Goomba](https://github.com/Flyflo/SM-Goomba-Stomp-Addons) (Boss Supported)

### TF2Items

If TF2 crashes when players spawn after you install TF2Items:

1. Download `tf2.items.txt` and `tf2.items.nosoop.txt` from the [TF2Items page](https://github.com/nosoop/SMExt-TF2Items). The ones in its newest download (r7) are too old.
2. Put them in your server's `tf/addons/sourcemod/gamedata` folder.
3. If you have old FF2 plugins in `tf/addons/sourcemod/plugins/freaks`, delete `tf/addons/sourcemod/extensions/tf2items.autoload`. Those plugins load TF2Items themselves, and loading it twice crashes TF2.
4. Restart the server.

## Credits

- [Batfoxkid](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite) - The original Freak Fortress 2 Rewrite, which this is a fork of
- [VSH2](https://github.com/VSH2-Devs/Vs-Saxton-Hale-2) - ConfigMap system
- [Artvin](https://github.com/artvin01) - Boss vs Boss testing and support
- [Marxvee](https://github.com/Marxvee) - HUDs, scores, disguises, menu abilities
- [Kirillian](https://github.com/KirillianAmu) - Dome model from [VSH Rewrite](https://github.com/redsunservers/VSH-Rewrite)
- Contributors to the [classic](https://github.com/Steell/Freak-Fortress-2), [better](https://github.com/50DKP/FF2-Official), [spicy](https://github.com/shadow93/FreakFortressBBG), and [crazy](https://github.com/Batfoxkid/FreakFortressBat) versions of FF2.
