# Who can choose bosses

Which players can opt out of being a boss, and which can use a whitelist or a blacklist.  
The settings are in `tf/cfg/sourcemod/FF2Rewrite.cfg`. If you change none of them, everyone can opt out and use a whitelist.

| Menu | Command | What it's for |
| --- | --- | --- |
| Boss listing | `/ff2boss` | Look at the bosses, and put them in a whitelist or a blacklist |
| Boss toggle | `/ff2toggle` | Opt out of being a boss |

## Settings

| Setting | What it does |
| --- | --- |
| `ff2_pref_toggle_flags` | [Admin flags](https://wiki.alliedmods.net/Adding_Admins_(SourceMod)#Levels) needed to opt out. Blank allows everyone who can use `/ff2boss` |
| `ff2_pref_whitelist_flags` | Admin flags needed for a whitelist. Blank allows everyone if `ff2_pref_blacklist` is `-1`, and otherwise nobody |
| `ff2_pref_blacklist_flags` | Admin flags needed for a blacklist. Blank allows everyone |
| `ff2_pref_blacklist_limits` | Max blacklisted bosses per boss pack for each admin flag. A number without a flag is for everyone |

- **A player has one of the two lists.** Who can use both gets the whitelist.
- **The highest limit counts** when a player has several flags. `ff2_pref_blacklist` counts too if it is above 0.
- **A player who loses a flag** keeps their choices, but they don't count until the flag is back. With a lower limit, the bosses they added first still count.

## Example

Everyone can blacklist 1 boss, players with flag `a` can blacklist 5 and opt out, and players with flag `o` get a whitelist:

```
ff2_pref_blacklist "-1"
ff2_pref_toggle_flags "a"
ff2_pref_whitelist_flags "o"
ff2_pref_blacklist_limits "1 a:5"
```

Leave `ff2_pref_blacklist` as it was, because it says what the lists are that players already made.

## With admin_overrides.cfg

Overrides on `ff2_toggle`, `ff2_whitelist` and `ff2_blacklist` in `tf/addons/sourcemod/configs/admin_overrides.cfg` do the same as the flags above, and go before them.
