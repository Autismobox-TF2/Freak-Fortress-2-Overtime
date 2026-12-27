# Switching from Batfoxkid's version

For servers that already run [Batfoxkid's Freak Fortress 2 Rewrite](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite). Your bosses, boss list and settings stay as they are.

You need SourceMod 1.12 or newer.

## Install

1. Stop the server and make a copy of `tf/addons/sourcemod`.
2. Download `Update-Package` from the [latest release](https://github.com/Autismobox-TF2/Freak-Fortress-2-Rewrite/releases/latest).
3. Copy everything inside the `Update-Package` folder of the zip to your `tf` folder. Overwrite the files that are there.
4. Delete these files from `tf/addons/sourcemod/plugins`, if you have them:
   - `ff2r_epic_abilities.smx`
   - `ff2r_gray_abilities.smx`
   - `ff2r_danmaku_abilities.smx`
5. Start the server.

Bosses that use those three plugins still work. Their abilities are in other plugins now.

## Check

Type `sm plugins list` in the server console. `Freak Fortress 2: Rewrite` shows the version you downloaded, and there is no `<Failed>` or `<Error>` that wasn't there before.

## Difficulties

The update leaves `tf/addons/sourcemod/data/freak_fortress_2/modifiers.cfg` alone. The new one also slows down the mana of bosses with a spell menu. If you never changed yours, take the one from `New-Install-Package`.

## Going back

1. Stop the server.
2. Delete all `ff2r_*_abilities.smx` files that came with `Update-Package` from `tf/addons/sourcemod/plugins`.
3. Copy the `Update-Package` of [Batfoxkid's version](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite/releases/latest) to your `tf` folder.
4. Start the server.

## Crashes

If TF2 crashes when players spawn, look at [TF2Items](../README.md#tf2items) first.
