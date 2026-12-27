# Ｆｒｅａｋ　Ｆｏｒｔｒｅｓｓ　２：　Ｒｅｗｒｉｔｅ

### A base for making custom bosses in Team Fortress 2 and another generation of the Vs. Saxton Hale gamemode.

## Installation:

**[View Releases](https://github.com/Autismobox-TF2/Freak-Fortress-2-Rewrite/releases)**  
Use `New Install Package` for installing for the first time  
Use `Update Package` to update your current version of Rewrite

Coming from Batfoxkid's version? See [Switching from Batfoxkid's version](docs/switching.md)  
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

TF2 crashes when players spawn if TF2Items is set up wrong. Two things cause it:

- **Old game data.** The files in the newest download (r7) are outdated. Replace `tf2.items.txt` and `tf2.items.nosoop.txt` in `addons/sourcemod/gamedata` with the ones from the [main page of the repository](https://github.com/nosoop/SMExt-TF2Items).
- **Old FF2 plugins.** Many plugins in `addons/sourcemod/plugins/freaks` load TF2Items a second time. Delete `addons/sourcemod/extensions/tf2items.autoload` if you have any of them. Keep it if you don't.

## Credits

- [Batfoxkid](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite) - The original Freak Fortress 2 Rewrite, which this is a fork of
- [VSH2](https://github.com/VSH2-Devs/Vs-Saxton-Hale-2) - ConfigMap system
- [Artvin](https://github.com/artvin01) - Boss vs Boss testing and support
- [Marxvee](https://github.com/Marxvee) - HUDs, scores, disguises, menu abilities
- [Kirillian](https://github.com/KirillianAmu) - Dome model from [VSH Rewrite](https://github.com/redsunservers/VSH-Rewrite)
- Contributors to the [classic](https://github.com/Steell/Freak-Fortress-2), [better](https://github.com/50DKP/FF2-Official), [spicy](https://github.com/shadow93/FreakFortressBBG), and [crazy](https://github.com/Batfoxkid/FreakFortressBat) versions of FF2.
