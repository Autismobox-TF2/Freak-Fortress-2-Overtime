# Surprises in TF2 and SourceMod

Behavior that isn't ours to fix and that nobody expects. Only add something here when our own code, a check or a comment next to the code can't take care of it.

## Damage and projectiles

- **`SDKHooks_TakeDamage` skips the hooks on `SDKHook_OnTakeDamage`** unless its last argument is `false`. Hooks on `SDKHook_OnTakeDamageAlive` always run.
- **`m_vecAbsVelocity` of pipes and jars isn't their real speed**, because the physics engine moves them.

## Players

- **Collision groups 2 and 11** let rockets and flares through, and not only players. Group 17 lets players through and still stops shots.
- **The class preview next to the health** always shows the normal class. The player's own game draws it.

## SourceMod

- **The value and limits of a setting stay until the server restarts**, also after a new build of the plugin is loaded.
- **A new build is only loaded by itself when its file is newer** than the one that runs.
- **`GetEngineTime()` gets less exact as the server runs**, because it is a float. `GetSysTickCount()` doesn't.

## Bots

- **Bots get no menus**, because SourceMod doesn't send those to them.
- **A bot with a full Rage Meter uses its rage by itself**, so the rage can start in the middle of a test of something else.
