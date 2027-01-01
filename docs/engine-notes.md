# Surprises in TF2 and SourceMod

Behavior that isn't ours to fix and that nobody expects. Only add something here when our own code, a check or a comment next to the code can't take care of it.

## Damage and projectiles

- **Damage inside `TF2_OnTakeDamage` crashes the server.** That is the forward of the optional plugin tf_ontakedamage. Starting slots there is just as dangerous, because their abilities can do damage. `SDKHook_OnTakeDamage` and `SDKHook_OnTakeDamageAlive` are safe.
- **`SDKHooks_TakeDamage` skips the hooks on `SDKHook_OnTakeDamage`** unless its last argument is `false`. Hooks on `SDKHook_OnTakeDamageAlive` always run.
- **`object_deflected` comes before the projectile gets its new direction.** Change its speed one frame later.
- **`m_vecAbsVelocity` of pipes and jars isn't their real speed**, because the physics engine moves them.
- **Enemy rockets fly through each other**, unless they start at the same place or have a custom model.

## Players

- **Condition 74 (giant)** sets a boss's health to ten times that of the class, and to the class's own when it ends.
- **Stuns are shorter for players with much health.** In a test, 3 seconds became 1.9.
- **Collision groups 2 and 11** let rockets and flares through, and not only players. Group 17 lets players through and still stops shots.
- **A model that is shown before a player has its files** stays an ERROR for that player until the map changes.
- **The class preview next to the health** always shows the normal class. The player's own game draws it.

## SourceMod

- **The value and limits of a setting stay until the server restarts**, also after a new build of the plugin is loaded.
- **A new build is only loaded by itself when its file is newer** than the one that runs.
- **`GetEngineTime()` gets less exact as the server runs**, because it is a float. `GetSysTickCount()` doesn't.
- **Gamedata files need every bracket on a line of its own.**

## Bots

- **Bots get no menus and no texts.** Nothing is wrong when those don't arrive.
- **A bot with a full Rage Meter calls for a Medic by itself**, so the rage can start in the middle of a test of something else.
- **Bots get their own weapons back when the round starts.** Give them a test weapon after that.
- **The first round after a map change lasts about 5 seconds**, and the next one picks a new boss.
