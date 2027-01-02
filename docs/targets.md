# Choosing targets

Abilities that affect players, or that happen at a place, can have a `"targets"` section. It says who is affected, around which spot, how many of them and in what order. [parts.json](parts.json) lists the abilities that read it: they have a setting named `targets` of the type `targets`. The `"targets"` of `special_mobility` is something else, a number.

This freezes the two enemies closest to where the boss looks, and the boss too:

```
"rage_freeze"
{
	"slot"		"0"
	"duration"	"5.0"
	"targets"
	{
		"1"
		{
			"who"		"enemies"
			"around"	"look"
			"distance"	"400"
			"count"		"2"
		}
		"2"
		{
			"who"		"boss"
		}
	}

	"plugin_name"	"ff2r_control_abilities"
}
```

- **Number the parts `"1"`, `"2"` and so on**, without gaps. A player who fits in more than one part is affected once, by the first of them. The later part doesn't take somebody else instead.
- **With this section, the older settings don't count**: `"enemies"`, `"target"` and the other groups, their `"distance"` and `"angle"`, and `"where"` with `"where distance"`.
- **Without it, nothing changes.** Bosses that don't have it work as before.
- **When nobody fits, nothing happens.**

## Settings of a part

Every setting can be left out, and they all work together.

| Setting | Default | What it does |
| --- | --- | --- |
| `who` | `enemies` | `enemies`, `allies`, `boss`, `target`, `other bosses`, `minions`, `spot` or `random spot`. Use a comma for more than one, such as `enemies, allies`. The boss is not one of the allies. Other bosses and minions can be from either team |
| `around` | `boss` | The spot that distances are measured from, up to the feet of each player. `look` is where the boss looks, and 30 units in front of it when that is a wall, door or object. It goes through players. Also `boss`, `target`, `enemies`, `allies`, `aimed enemy`, `nearest enemy` and `random enemy`. With several players, it is enough to be near one of them, and the closest one counts for `order` |
| `around distance` | | Max distance between the boss and the players of `around`. `look` stops at this distance from the eyes of the boss. No max range if left blank |
| `forward`, `right`, `up` | `0` | Moves the spot, seen from where the player of the spot looks, or the boss for `look`. Looking up or down makes no difference. Below 0 is the other way. Walls, doors and objects stop it |
| `distance` | | Max distance from the spot. No max range if left blank |
| `min distance` | `0` | Min distance from the spot |
| `height` | `0` | Max height difference with the spot. 0 means no limit |
| `angle` | `0` | Max angle between the boss's crosshair and the eyes of a player, in degrees. 0 means no limit |
| `width` | `0` | Width of a line in front of the boss that the middle of a player's body has to be in, anywhere between their feet and eyes. 0 means no limit |
| `visible` | `false` | If there can't be a wall of the map between the boss and the player. Doors and objects don't count |
| `count` | | Most players to take. `50%` is half of the ones that fit, rounded up. No limit if left blank |
| `order` | `closest` | Who goes first: `closest` to the spot, `farthest`, `crosshair`, `random`, `lowest health`, `highest health` or `most damage` |
| `skip` | `0` | Players to leave out at the start of the order. 1 starts at the second one |
| `keep` | `false` | If an ability that repeats keeps its first players. See "Abilities that take a while" |
| `amount` | | What these players get, for abilities with a value for each group |

### Conditions

These are about the players themselves. All conditions that a part has must be true. They come before `count`, so `"count" "2"` with `"class" "medic"` takes two Medics.

| Setting | Default | What it does |
| --- | --- | --- |
| `class` | | Classes that can be chosen, such as `medic, sniper` |
| `min health` | | Min health. `50%` is half of their max health without overheal |
| `max health` | | Max health, in the same way |
| `state` | | `ground`, `air` or `water`, or more than one, such as `air, water`. Water starts at the waist |
| `condition` | | Numbers of conditions, such as `22, 24`. They need at least one of them |
| `without` | | Numbers of conditions. They can't have any of them |
| `holding` | | What they hold: `primary`, `secondary`, `melee` or `other`, or more than one. `other` is anything else, such as a PDA. The Revolver is `primary` and the Sapper `secondary` |
| `looks at boss` | | `true` for players who look at the boss, `false` for players who don't. Goes through walls unless `visible` is `true`. The boss itself always fits |
| `look angle` | `45` | Max angle between a player's crosshair and the eyes of the boss to count as looking, in degrees |
| `chance` | | Chance for each player, such as `50%` or `0.5` |
| `cooldown` | `0` | Time before this part can choose the same player again, in seconds |

This freezes up to two enemies in midair who are below half health, and nobody twice within 10 seconds:

```
"targets"
{
	"1"
	{
		"state"			"air"
		"max health"	"50%"
		"count"			"2"
		"cooldown"		"10.0"
	}
}
```

A `spot` or `random spot` has no conditions.

### Seen from the boss

`angle`, `width` and `visible` are always seen from the boss, also when `around` is something else. The boss itself always fits them, and goes last with `"order" "crosshair"`. Unlike the older `"angle"`, this one goes through walls unless `visible` is `true`.

## Abilities with a value for each group

`rage_damage`, `rage_speed`, `rage_launch`, `rage_gravity`, `rage_condition` and `rage_scale` have no `"true"` or `"false"` for each group, but a value. There, each part has its own `amount`, written the same way. A part without it does nothing.

```
"targets"
{
	"1"
	{
		"who"		"enemies"
		"around"	"aimed enemy"
		"distance"	"200"
		"amount"	"60.0"
	}
}
```

In `rage_damage`, `"falloff"` is measured from the spot, up to the `distance` of the part. `"share"` doesn't count, use `count` and `order` instead.

## Places

Abilities that happen at a place, such as `rage_strike` and `rage_sentry`, use every spot and every player that the section finds.

- **`spot`** is the place of `around` itself. With `"around" "allies"`, every ally is one.
- **`random spot`** is a place at random within `distance` of it, on the ground. `count` is how many, one if left blank. A wall, door or object in the way stops it earlier. Without `distance`, it is the spot itself.
- **The other choices** are the places of those players.

Abilities that affect players find nobody with `spot`. Abilities that need one place or one player, such as `rage_lunge` and `rage_target_swap`, use the first one that isn't the boss. `rage_teleport_aim` takes the next one when the boss doesn't fit there.

## Buildings and packs

`rage_stunsg`, `rage_sentry_level`, `rage_sentry_hijack`, `rage_sentry_boost`, `rage_sentry_remove` and `rage_bad_dispensers` choose buildings, and `rage_bad_pickups` chooses health and ammo packs. Everything about the area works the same, measured to the building instead of the player.

- **`who`** is whose building it is. Without somebody who built it, it goes by the team. Packs are nobody's, so `who` doesn't count for them.
- **`min health`, `max health`, `chance` and `cooldown`** are those of the building. The other conditions are about players and don't count.
- **`order`** has no `most damage` here, which is the same as `closest`.

This downgrades the two enemy sentry guns that are closest to where the boss looks:

```
"rage_sentry_level"
{
	"slot"		"0"
	"level"		"1"
	"targets"
	{
		"1"
		{
			"around"	"look"
			"count"		"2"
		}
	}
	"plugin_name"	"ff2r_building_abilities"
}
```

## Abilities that take a while

- **Most abilities choose once**, when they start.
- **`rage_damage`, `rage_heal` and `rage_taunt` with `"repeat"`**, `rage_bombs`, `rage_debris`, `rage_explosive_dance`, `rage_attack`, `rage_gaze`, `rage_swallow`, `special_hud_text` and `special_water` look again each time. Random choices are still made only once: the players of a `count` with `"order" "random"`, those of a `chance`, and the `random enemy` of `around`. With `keep`, all players of the part stay the same.
- **`rage_bombs`, `rage_debris`, `rage_explosive_dance`, `rage_attack`, `rage_gaze`, `rage_swallow`, `special_hud_text` and `special_water`** choose again when nobody of them is left. With a `cooldown`, they keep their players until then. With a `chance`, they try again right away when nobody was chosen.
- **`rage_beam`** chooses once, but the beam keeps following its player, or where the boss looks with `"around" "look"`.
- **`rage_rocket_ring` at a player** starts around that player and flies away, so it hits whoever stands near them, and not the player themselves. All rockets at once would kill anybody.
- **`rage_bombs` at a player** start inside that player, and fly off in all directions. They only hurt when they explode.

## The same players for several abilities

Each ability chooses for itself, so two abilities with a random order get different players. `rage_target_each` chooses once and activates its slots for each player it found, who is the target during them. This freezes three random enemies and damages the same three:

```
"rage_target_each"
{
	"slot"		"0"
	"low"		"10"
	"high"		"10"
	"miss_low"	"11"
	"targets"
	{
		"1"
		{
			"distance"	"800"
			"count"		"3"
			"order"		"random"
		}
	}

	"plugin_name"	"ff2r_trigger_abilities"
}
"rage_freeze"
{
	"slot"		"10"
	"target"	"true"

	"plugin_name"	"ff2r_control_abilities"
}
"rage_damage"
{
	"slot"		"10"
	"target"	"50.0"

	"plugin_name"	"ff2r_attack_abilities"
}
```

- **The abilities in its slots need `"target"`**, or `"who" "target"` and `"around" "target"` in a section of their own. Otherwise they affect the same players again for each player it found.
- **Nobody found** activates `"miss_low"` to `"miss_high"`. Without those, nothing happens. The target stays the one from before, so an ability with `"target"` in those slots affects that player. `rage_target_near` and `rage_target_aim` clear it there.
- **A player who dies because of an earlier one is skipped.**
- **Afterwards the boss has the target from before again**, also for abilities that look at the target later.
- **`rage_delay` in these slots remembers the player**, unless another ability in the same slot chose a new target. Give it `"restart" "false"`, or only the delay of the last player runs. When the player died or left during the delay, there is no target. `rage_repeat` remembers the player too.

## Only if

Abilities that a player sets off can have a section `"only if"`, with what that player needs. They are `special_hit`, `special_jar`, `special_airblast`, `special_stabbed`, `special_kill_streak`, `special_sense` and `rage_next_hit`. This activates slot 10 when the boss hits a Medic in midair, and not more than once every 5 seconds for the same Medic:

```
"special_hit"
{
	"low"		"10"
	"high"		"10"
	"only if"
	{
		"class"		"medic"
		"state"		"air"
		"cooldown"	"5.0"
	}
	"plugin_name"	"ff2r_trigger_abilities"
}
```

It is one part without a number, and has the same settings as a part of `"targets"`: the area, `who` and the conditions. `count`, `order`, `skip` and `keep` don't count, as it is about one player. Without `who`, it can be anybody.

- **`special_hit`** looks at the player before the hit, and `rage_next_hit` after it. A hit that doesn't fit isn't used up by `hits` and `every`.
- **`special_kill_streak`** looks at the player who just died, so only settings such as `class` and `distance` are useful there. A kill that doesn't fit doesn't count, and doesn't end the streak.
- **`special_sense`** tries a `chance` once for each time a Sniper aims at the boss, and again when its own `cooldown` is over while they still aim.
- **`special_jar`** also looks at allies and the boss before it activates their slots. A player who doesn't fit gets no slots, and keeps the usual effect of the jar.

For other abilities, `rage_check` with `"who" "target"` in `"targets"` activates slots only when the target fits.

## On Batfoxkid's version

The section is read by our ability plugins, so it also works there with our plugins installed. The exception is everything in `ff2r_default_abilities`, such as `rage_stun`, `rage_overlay` and `rage_tradespam`, because that version has its own copy of that plugin, which doesn't know the section. There they use their normal target and distance.

## In the code

`freak_fortress_2/targets.sp` reads the section. An ability that goes through the groups with `IsChosen` and `GetGroup` from `parts.sp`, or that uses `GetPlaces`, has it without any change: in that loop, `Group_Listed` is one more group, and the only one that counts. An ability with a value for each group uses `HasAmount`, `GetAmountGroup` and `GetAmount`. One that looks for players again and again calls `StartTargets` when it starts.

`FitsConditions` checks the conditions of one player, except `cooldown`. An ability that a player sets off asks `FitsOnlyIf` before it activates and calls `StartOnlyIf` when it does, and lists `"only if"` with an empty value.

An ability about buildings makes a list of those it can use and gives it to `ChooseEntities`, which leaves only the chosen ones.

List the setting in the opening comment of the plugin, as `"targets"` with an empty value.

An ability that starts slots for each player sets `"slot userid"` of the boss while they run, so `rage_delay` remembers the player. It also has to check `FF2R_GetBossData` and get its config again after each of them, because the slots can end the boss. `Rage_TargetEach` in `ff2r_trigger_abilities.sp` shows how.
