# TF2Items

If TF2 crashes when players spawn after you install TF2Items:

1. Download `tf2.items.txt` and `tf2.items.nosoop.txt` from the [TF2Items page](https://github.com/nosoop/SMExt-TF2Items). The ones in its newest download (r7) are too old.
2. Put them in your server's `tf/addons/sourcemod/gamedata` folder.
3. If you have old FF2 plugins in `tf/addons/sourcemod/plugins/freaks`, delete `tf/addons/sourcemod/extensions/tf2items.autoload`. Those plugins load TF2Items themselves, and loading it twice crashes TF2.
4. Restart the server.
