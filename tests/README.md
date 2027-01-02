# Automated tests

These tests run the plugins of this repository on a real TF2 server, with bots. GitHub runs them for every pull request, and every Saturday to notice TF2 updates that break something. Nobody can join the server, and it stops by itself after the tests.

They run twice: once with the plugins and extensions that the README recommends, and once without them.

## What is tested

| File in `scripting/tests/` | What it checks |
| --- | --- |
| `server.sp` | Every plugin runs, and every boss config in the repository loads |
| `formulas.sp` | Health and damage formulas |
| `configs.sp` | Reading and changing boss configs, moved abilities, and which maps FF2 runs on |
| `helpers.sp` | Small functions that many parts of the core use |
| `rounds.sp` | A whole round for every boss: health, class, model, weapons, damage, rage, kills and the end of the round |
| `rounds/` | One thing in a round with a boss of its own from `configs/bosses/`, such as several lives |
| `targets.sp` | Every setting of the `"targets"` section of abilities and of `rage_target_each`, also with a delay, with the bots of a round as targets |
| `targets_random.sp` | 10,000 random combinations of those settings, compared with a second calculation made from `docs/targets.md`. The ones about the enemy under the crosshair run after everyone has been still for a moment |
| `projectiles.sp` | The time of grenades and the damage of rockets and pipes, which a TF2 update can move |

`scripting/ff2_test_abilities.sp` tests what ability plugins share in `parts.sp`, `free_spot.sp` and `projectiles.sp`. It also counts how often the abilities of a boss are used, for `rounds.sp`.

SourceMod's error log has to stay empty too. A test run fails when any plugin logs an error, even if every check passes.

## What isn't tested

Passing tests don't replace "Testing on a server" in [CONTRIBUTING.md](../CONTRIBUTING.md).

- **What an ability does.** The tests check that the core uses an ability at the right moment, not that a stun stuns.
- **Anything a player sees or hears**, such as models, menus, texts and sounds. Bots don't have a screen.
- **Bosses from other repositories**, and old FF2 plugins that run through the compatibility layer.

## Targets

`effects/run.py` uses every ability that has `"targets"` or `"only if"` with every kind of target and every condition, and checks in the game **who was really affected**: who lost health, was moved, got the condition or the overlay, whose sentry gun stopped, where the rocket came out. It compares that with what [docs/targets.md](../docs/targets.md) says. On GitHub, the check is called "Targets".

The abilities come from `docs/parts.json`, and the settings and choices from `freak_fortress_2/targets.sp`. So a new ability with `"targets"` is tested without doing anything, and a new setting or choice makes the test fail until `effects/cases.py` has a section with it. When the test can't see what a new ability does, it says so. Then give it a line in `ABILITIES`, which says what to look for and what the players have to do.

| When | What runs |
| --- | --- |
| A pull request that changes an ability plugin | Every section on each ability of that plugin, about 68 per ability |
| A pull request that changes something all of them use, such as `targets.sp` or `parts.sp` | Everything, which is about 9,800 cases on ten servers |
| A pull request that changes only the core | Six sections on every ability |
| Every Saturday, and by hand | Everything |

```bash
python3 tests/effects/run.py ~/ff2-tests --since origin/main
python3 tests/effects/run.py ~/ff2-tests --only rage_stun,rage_bombs --variants "cooldown,around look"
```

Most of these cases look where something starts, such as a bomb. One more case for each ability with a damage, in `HURTING` in `effects/cases.py`, waits until it is over. It checks that the chosen players were really hurt, and nobody far away. A new ability with a damage makes the test fail until it is in that list.

It leaves this out:

- **Every combination of settings.** Each section tries one setting, and four others per ability have several at random. `targets_random.sp` tries 10,000 random combinations of the chooser itself.
- **Other settings of the ability**, such as its damage. They have a value that makes the effect easy to see.
- **The abilities of other plugins for a pull request that changes one plugin.** They run on Saturday.
- **`special_stabbed` with each condition**, because it needs a real backstab. `rounds/ff2_test_only_if.sp` tries one Spy who fits and one who doesn't.
- **What a player sees.** An overlay or text counts when the server sends it.

The map is [`map/arena_bosstest.bsp`](map/README.md), which was made for these tests. Its README says how to change it. The test needs the open floor: it puts everyone in place around the middle.

## Running them yourself

You need Linux with Docker and Python 3.12 or newer, and about 5 GB of disk space.

```bash
python3 tests/run.py ~/ff2-tests
```

The first time, it downloads a TF2 server into that folder. After that it only downloads SourceMod and the other plugins again. Add `--minimal` to test without the recommended plugins, or `--compile` to only check if the tests compile, which needs no Docker.

Never put these plugins on a server where people play: the core with the tests in it starts the tests by itself, and stops the server when it is done.

## Testing with bots on your own server

[`bots.cfg`](bots.cfg) has the settings that a server needs to run without players, and why. These tests use it too. Copy it to `tf/cfg`, and put `exec bots.cfg` in `server.cfg`.

## When a test fails

The end of the output lists what failed, such as `FAIL round: demopan: team that won: expected 2, found 3`. On GitHub, the logs of the server are under "Artifacts" on the page of the test run.

Is the test wrong, or the plugin? Read what the code is meant to do before you change a test. Don't change or remove a test only to make it pass.

## Adding a test

When you fix a bug that these tests could have found, add a test for it. Check that it fails without your fix.

A test is a function with checks. Add it to the file it fits in, and to the list at the top of that file:

```sourcepawn
Test_Run("helpers: limits", Helpers_Limits);

static void Helpers_Limits()
{
	CheckInt(Clamp(50, 1, 10), 10, "a value above the highest");
}
```

The text says what is checked, and only shows up when the check fails. `Check`, `CheckInt`, `CheckFloat` and `CheckString` are in `harness.sp`.

- **Core functions and variables** can be used in a test, unless they are `static`. The core and the tests are compiled as one plugin.
- **Something that takes a while**, such as a round, is a list of steps in `rounds.sp`. A step is called every frame until it returns `true`.
- **A boss that comes with FF2** is tested as soon as its config is in `configs/freak_fortress_2/`. You don't have to add anything.
- **Something that needs its own boss**, such as one ability, is two new files with the same name: the boss in `configs/bosses/` and its steps in `scripting/tests/rounds/`. Copy `ff2_test_ammo`. Nothing else has to change, so tests of different branches don't get in each other's way, also not with their slots.
