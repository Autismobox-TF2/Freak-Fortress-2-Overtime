# Contributing to the engine

This repository is a fork of [Batfoxkid/Freak-Fortress-2-Rewrite](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite). It holds the core plugin and its bundled ability plugins. Ported bosses live in a separate archive repository.

## What belongs here

- Fixes to the core plugin and the bundled ability plugins
- Reusable ability parts and other features that bosses can share, including ones old FF2 versions had
- Bug fixes to the compatibility layer, but not additions to it
- Documentation of the above

A new boss does not belong here. Neither does an ability that does several things for one boss: split it into parts first.

## Making a change

1. Look in [docs/porting-todo.md](docs/porting-todo.md) for an existing item.
2. Branch from `main` and keep the pull request to one change.
3. Do not break existing bosses. New config keys need a default that keeps today's behavior. Do not rename or remove natives or forwards.
4. Update the documentation the change affects: the comments in `include/ff2r.inc` for the API, the comment at the top of the `.sp` file for ability arguments, and `docs/` for the compatibility layer.
5. Compile, then test on a server.
6. In the pull request, say what changed, which boss needed it, and what you tested. If you could not test on a server, say so.

## Titles

Start every issue and pull request title with one tag in brackets, for example `[Porting] Rewrite Demopan`:

| Tag | Use it for |
| --- | --- |
| `[Fix]` | Something broken that now works |
| `[Feature]` | New functionality or a reusable ability part |
| `[Porting]` | Rewriting an old boss or plugin for FF2R |
| `[Compatibility]` | The compatibility layer, or keeping up with game and SourceMod updates |
| `[Docs]` | Documentation only |
| `[Extras]` | Anything else, such as tools and workflows |

## Working with agents

Agents are welcome, under these rules. They apply to everyone.

- **Label it.** Anything an agent writes on GitHub, such as a pull request, issue or comment, starts its text with 🤖 and says an agent wrote it. Do not put the emoji in the title.
- **A human reviews everything.** Nothing an agent wrote is merged until a person has read it and understands it. Say "Reviewed by" only when that has happened, and name the person.
- **People talk to people.** Do not use a bot to answer someone, argue a review or hold a discussion for you. An agent may give you facts or a draft. The reply is yours to write.
- **You are responsible** for what your agent submits.

Once a person has read the text, it starts with this line, written by that person or with their approval:

> 🤖 Written by an agent, but I (human) reviewed it before posting.

Only pull requests in our own repositories may open before that. Until the review, they start with:

> 🤖 Written by an agent. Not yet reviewed by a human.

## Sending changes to the original project

Work is merged into this fork's `main` first. An agent posts nothing on [Batfoxkid's repository](https://github.com/Batfoxkid/Freak-Fortress-2-Rewrite) without the project owner's approval of that exact text.

For a bug report:

1. Reproduce the bug on a server. Do not report a bug found only by reading the code.
2. The agent writes the whole issue, using that repository's bug report template, and shows it to the owner.
3. The owner reads it and approves it, or asks for changes. Each issue is approved separately.
4. Only then is it posted, with this opening:

> 🤖 Written by an agent, but I (human) reviewed it before posting.

The owner answers any replies. Pull requests to that repository wait until its maintainer has said that agent-written code is welcome.

To keep changes easy to send, keep each one small and do not reformat code you are not changing.

## Documenting an ability

Every ability and every setting has a description in the comment at the top of its plugin. `tools/list_parts.py` turns those comments into [docs/parts.json](docs/parts.json), the list that the boss creator website reads.

When you add or change an ability:

1. Add it to the comment at the top of its plugin, with every setting the code reads. Give each setting an example value and a description:

   ```
   "rage_example"	// Heals players
   {
   	"slot"		"0"		// Ability slot
   	"amount"	"100.0"	// Health to give
   	"distance"	""		// Max distance of enemies and allies

   	"plugin_name"	"ff2r_status_abilities"
   }
   ```
2. Run `python3 tools/list_parts.py`, and commit `docs/parts.json` with your change.
3. Run `python3 tools/check_parts.py`. Every pull request runs it too, and it fails when:
   - an ability in the code isn't in the comment, or the other way around
   - the code reads a setting that the ability doesn't list
   - an ability or setting has no description, or one of more than 200 characters
   - `docs/parts.json` is out of date

The check reads the code as text, so it can miss a setting. When it can't tell which ability a setting belongs to, it accepts the setting if the comment has it anywhere. It also can't tell if a description is right or reads well. The reviewer looks at both.

A setting that works for every ability of a plugin can be explained once, above the first ability. The check then accepts that name for all abilities of that plugin, so still list it at an ability where it matters. An old name that still works gets a line of its own that starts with `//`.

### Writing a description

Say directly what happens in the game, as short as you can.

- **Start an ability with what it does**, such as "Damages players" or "Pulls players to the boss". Don't go through its steps.
- **Keep a simple setting to a few words**, such as "Duration", "Explosion radius" or "Amount of clones to summon".
- **Use the words players use**, such as cooldown, multiplier, radius, crosshair and respawn.
- **Start a setting that is true or false with "If"**, such as "If to pull allies". Say what false does only when it isn't clear.
- **Put a limit, default or special value last, in its own short sentence.** The result comes before the condition: "No max range if left blank", "0 means no limit", "Below 0 pushes away".
- **Write a default from another setting as** `Uses "high" if left blank`. `tools/list_parts.py` finds the default by those words.
- **Don't explain after a colon**, and leave out what the names of the ability and the setting already say.
- **Write "sentry gun"** in small letters.

For more examples, read the descriptions in [docs/parts.json](docs/parts.json).

| Instead of | Write | Why |
| --- | --- | --- |
| Sentry Guns lose control: they turn around and fire rockets | Sentry guns start spinning around and firing rockets | Say what happens. Don't announce it and then explain it after a colon |
| Lightning that hits the closest enemy, then the closest one to them, and so on | Lightning that chains between enemies near each other | Name the effect instead of going through its steps |
| Damage of every jump, compared to the one before | Damage multiplier of consecutive jumps | Use the usual gaming word |
| The boss attacks by itself | The boss attacks automatically | Use the usual gaming word |
| If every second attack uses the other fist, with fists | If every second attack uses the other fist | Leave out what is already clear |
| Max distance from the boss. If left blank, there is no limit | Max distance from the boss. No max range if left blank | Put the result first, then the condition |
| If the rockets count as the boss's and hurt the Engineer's team. If false, they hurt the boss and the Engineer | If the rockets count as the boss's and hurt the Engineer's team. Hurt the boss and the engineer if false | Put the result first, then the condition |
| Most enemies it can hit, 0 for no limit | Most enemies it can hit. 0 means no limit | Give a special value its own short sentence |

These are descriptions for people who make bosses. An agent may write them, but not the texts that players see in the game.

## Compiling

Continuous integration compiles every pull request to `main` with SourceMod 1.12 and 1.13, first without the optional includes and then with them. Both must pass, so code that uses an optional plugin must sit behind the same `#if defined` checks as the code around it. `.github/workflows/compile.yml` has the exact commands, and `.github/setup.sh` and `.github/optional.sh` fetch the includes.

To compile on your own Linux machine, download SourceMod from [sourcemod.net](https://www.sourcemod.net/downloads.php) and work in a copy of the repository, because the setup scripts edit version numbers in the source:

```bash
SM=/path/to/sourcemod/addons/sourcemod/scripting
export GITHUB_ENV=/dev/null PLUGIN_VERSION_REVISION=local
bash .github/setup.sh
bash .github/optional.sh
cd addons/sourcemod/scripting
$SM/spcomp64 -E -O2 -v2 -i include -i $SM/include freak_fortress_2.sp
```

Skip `optional.sh` to check the build without the optional includes.

Merging to `main` runs the packaging workflow, which publishes a release. Put `[skip]` in the merge commit message when a change needs no release, such as a documentation change.

## Testing on a server

- Turn on `ff2_debug 1` and check SourceMod's error log after each round.
- Play at least one full round with a boss that uses the change, and one with a default boss.
- For compatibility layer changes, test with an unmodified old plugin.

## Style

Match the file you are editing: tabs, braces on their own line, `if(` without a space, and `#pragma newdecls required`.
