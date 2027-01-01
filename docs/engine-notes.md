# Notes for changing the engine

What earlier changes taught us about TF2, SourceMod and our own code, and how to test with bots. Look here before you write or test an ability. Add a note only when the next change is likely to need it, and say how you know it if it wasn't seen on a server.

## Abilities

- **Abilities of one slot run in no fixed order**, and not in the order of the config.
- **End everything in `FF2R_OnBossRemoved`**, also what an ability did to other players. Otherwise it goes on in the next round.
- **In `OnPluginEnd`, use `Subplugin_GetBossData`** instead of `FF2R_GetBossData`, because the core can already be gone.
- **A setting that is left out keeps the old behavior.** When new bosses should get something else, the boss creator website writes that value into their config.
- **An ability that starts slots can start slot 0, 10 or 20 when it has no slot setting.** Tell the website about such an ability (`NEVER_BARE` in its `js/boss.js`). Abilities that use `DoSlots` start nothing then.
- **The place where the boss looks** is the spot on the map behind the crosshair. Someone who looks at an enemy gets the wall behind them. Use the group `aimed enemy` to hit who is under the crosshair.
- **`flags` of spells are decimal numbers.** `0x0003` is read as 0.
- **To turn a boss back into a player**, call `FF2R_CreateBoss` with `null` one frame later. It removes the boss whose abilities are still running.
- **Write an ability new.** Read what an old plugin did, close it, and then write your own code from that description.

## Damage and kills

- **Never hurt players or start slots inside `TF2_OnTakeDamage`**, the forward of the optional plugin tf_ontakedamage. The server crashes as soon as the first hit goes on. `SDKHook_OnTakeDamage` and `SDKHook_OnTakeDamageAlive` are safe.
- **An ability that starts slots on a hit needs a flag while it does that.** Otherwise its own damage counts as new hits, without end.
- **During `player_death` the victim still counts as alive.** `IsPlayerAlive` says yes, and only their health is 0.
- **`SDKHooks_TakeDamage` skips the hooks on `SDKHook_OnTakeDamage`** unless its last argument is `false`. Hooks on `SDKHook_OnTakeDamageAlive` always run.
- **A boss can't hurt themselves** unless `"knockback"` in their config is above 0. The description of `ff2_boss_knockback` says that only 2 allows the damage, but `core/sdkhooks.sp` treats 1 the same. This was read in the code, not tested.

## Projectiles

- **`object_deflected` comes before the projectile gets its new direction.** Change its speed one frame later.
- **`m_vecAbsVelocity` of pipes and jars isn't their real speed**, because the physics engine moves them (move type 6). Measure how far they go in one frame. For rockets, flares and arrows it is right.
- **An airblasted projectile belongs to the Pyro.** Check that its owner is still a boss before you start slots for them.
- **Enemy rockets fly through each other**, unless they start at the same place or have a custom model.
- **A trace from the place of a new projectile** hits that projectile. Filter on the world only.

## Players, models and weapons

- **To lift someone off the ground**, setting `m_hGroundEntity` to -1 isn't enough. Clear `FL_ONGROUND` too, or they count as standing until they land.
- **Don't attach a model to a player with `SetParent`.** TF2 doesn't draw it, unless it is an item. `FollowPlayer` in `parts.sp` moves it along.
- **Some particle effects spread over a model**, such as `burningplayer_red` and the `utaunt_` hazes. An `info_particle_system` shows them at one point only. They need an entity with the player's model, such as an unseen copy that follows the player's bones. Give it `FL_EDICT_ALWAYS` while it runs, or players who don't know the entity yet miss the effect. At the end, take that flag off and move the copy out of sight, or the effect stays on screens. `AttachBodyParticle` in `parts.sp` does this, once pull request 423 is merged.
- **An effect that is sent without an entity can't be ended.** Only use ones that end by themselves.
- **A weapon that is taken off but not deleted** still shows in the player's hands. `LookHolstered` in `ff2r_power_abilities.sp` prevents that. Bots can't show this, only a real player.
- **Condition 74 (giant)** sets a boss's health to ten times that of the class, and to the class's own when it ends.
- **Condition 17 (shield charge)** only makes a Demoman faster, and a stun halves that.
- **Stuns are shorter for players with much health.** In a test, 3 seconds became 1.9, and 8 became about 6.
- **Collision groups:** with 2 or 11, players walk through something and rockets and flares miss it. With 17, players walk through and shots still hit.
- **A respawn clears all conditions.**
- **A model that is shown before a player has its files** stays an ERROR for that player until the map changes.

## Menus, commands and texts

- **TF2 shows 511 bytes of a menu**, title and buttons together, and a Russian letter is two bytes. So count in Russian after you add an item. `Menu_FitPages` and `Menu_SetLongTitle` in `core/menu.sp` split a menu over pages.
- **FF2 reads at most 511 bytes of a value in a config.**
- **A new command for players** is registered with `RegFreakCmd`. Its callback starts with `CanUseCommand`. Every menu that shows it checks `HasCommandAccess`, and so does the place where a choice is carried out. SourceMod only checks the exact name that someone types, so without this a menu or a second name gets around a lock. All three are in `core/stocks.sp`.
- **Places on the screen:** a line is about 0.0375 high. The rage text is at 0.82 to 0.855, the jump text at 0.88, a second `special_mobility` at 0.67, and TF2's own item meters at 0.72 to 0.81.
- **The class preview next to the health** always shows the normal class. The player's own game draws it, and a server can't change it.

## SourceMod

- **Compile with 1.12 and 1.13 before you push.** 1.13 is stricter: it refuses `ArrayList x = a ? null : b` and `view_as<BossData>(null)`. Version 1.13.0.7531 also refuses `break` inside a `switch` (error 255).
- **Rebuild the ability plugins after a change in shared files** such as `parts.sp`. They have that code compiled in.
- **A swapped plugin is only loaded again by itself when its file is newer.** Reload it by hand, and check which version runs.
- **SourceMod keeps the value and limits of a setting until the server restarts**, so a new limit doesn't count after a reload.
- **Don't keep times of a long running server in `GetEngineTime()`.** It is a float and gets less exact as the server runs. `GetSysTickCount()` doesn't.
- **Gamedata files need every bracket on a line of its own.**

## Testing with bots

- **Turn SourceTV on.** Without it or a real player, SourceMod never notices that a condition starts or ends, so a boss stays invulnerable after an ÜberCharge.
- **Set `tf_allow_server_hibernation 0`.** Otherwise the game stands still without people. `tf_bot_join_after_player 0` keeps `tf_bot_add` bots from being kicked.
- **Set `sv_log_onefile 1`.** At every map change, TF2 tries each log file number of that day for a free one. With hundreds of files that takes longer than the watchdog allows, and the server stops.
- **Bots of the `bot` command stand still**, which makes results repeatable. TFBots (`tf_bot_add`) fight.
- **A bot with a full Rage Meter calls for a Medic by itself.** Test other slots at 99% or less, or you see two things at once.
- **Bots get no menus and no texts**, and have no rank or screen. Menus, pictures, models and sounds need a real player.
- **Bots get their own weapons back when the round starts.** Wait about 12 seconds before you give them a test weapon.
- **Give a bot full health before each try or film.** A test that keeps hurting the same bot can bring it down to the lowest health the test allows. Later hits then do nothing, which looks like a fault in the plugin.
- **The first round after a map change lasts about 5 seconds**, and the next one picks a new boss. Set the boss after that, and check that it stayed.
- **`ff2_makeboss PLAYER "NAME"`** takes the name from the config, and `name_en` too, so change both in a copy. A boss made in the middle of a round gets no music.
- **FF2 reads the bosses and `characters.cfg` at a map change**, or after `ff2_reloadcharset`.
- **A test plugin loads before the ability plugins**, or it doesn't see the buttons. An ability for a test plugin needs that plugin in `"plugin_name"`.
- **An airblast happens at once when the button goes down**, and then every 0.75 seconds while it is held. Press it when the projectile is within about 250 units.
- **An arrow of `rage_projectiles` falls** and reaches the ground after about 0.37 seconds, at any speed. Put the target close enough.
- **A busy machine makes times wrong.** With more than two or three games at once, commands arrive one or two seconds late. Repeat a failed time check alone.
- **Look at a failed check before you change the plugin.** Most of the first failures were faults in the test. Look at a passed one too, and compare the number that was measured with the config.
- **All branches share the boss of the automated tests.** Before you give it an ability, check which slots other open pull requests use in `tests/configs/ff2_test_boss.cfg`.
- **Show that a new automated test works** with a branch that has only the test. `tests.yml` can be started by hand on any branch.

## Builds and releases

- **`503 Backend.max_conn reached` or missing `attrib` symbols** mean that a download failed. Run the failed jobs again.
- **A pull request on top of another one** gets `main` as its base as soon as the lower one is merged. Otherwise its changes go into the old branch and never reach `main`.
- **Update-Existing-Server-Files has no `addons/sourcemod/data` and no configs**. So a change in there, such as in `weapons_rewrite.cfg`, doesn't reach servers that update.
