# How AutoConjure was built

AutoConjure went from idea to a public CurseForge release in a series of short build, test and fix loops. It was built in a Claude project with Claude Code: Claude wrote the Lua, and I (ASEIcode) set the requirements, made the design calls, tested every build in game and reported what broke.

This page covers how we worked, a version timeline, and the bugs worth learning from.

## How we worked

1. **I described the problem or feature** in plain words: what a mage should be able to do and how it should feel.
2. **Claude wrote the build** and a short note on what to test.
3. **I tested it in game** on WoW Forever, usually with `/conjure log` or `/conjure test` running, and reported back what I saw, with screenshots or the copyable report.
4. **We found the cause together**, Claude fixed it, and the changelog was updated for every version.

Two rules came out of this early on and shaped the whole project:

- **Test in the real game, not the docs.** WoW Forever runs a modern addon API on a classic-era game, and several things behave differently from both Retail and Classic. Most bugs below were only visible in game.
- **The user is never stuck.** Every window can be closed, the mouse wheel always comes back, and every feature can be switched off.

Building the debugging tools into the addon itself (`/conjure log`, `/conjure debug`, `/conjure test`, `/conjure report`) made each loop faster: a test run ends with a report I can paste straight back.

## Version timeline

| Version | What changed |
|---|---|
| 1.0 | First version: `/conjure` binds the mouse wheel to conjure water, food and mana gems, with Evocation when out of mana. |
| 1.1 | Fixed scrolling casting nothing: wheel bound directly to the spell instead of a secure button. |
| 1.2 | The wheel is always given back (done, stop, 45 s idle, combat, reload). |
| 1.3–1.5 | Errors shown in chat. Fixed a crash because Forever hides mana from addons. Counting by item name. `/conjure debug`. |
| 1.6–1.7 | Buff check: Arcane Intellect and chosen armor at best rank. Stock counts at start. |
| 1.8 | Fixed the counter freezing. Two-line on-screen prompt. Logging tools. |
| 1.9–1.10 | Final drink step, Evocation on wheel-up, out-of-mana warning and pause. |
| 1.11 | Fixed overshooting food and gems (bag event timing on Forever). |
| 1.12 | Waits out the global cooldown after instant buffs. Quiet by default. |
| 1.13–1.14 | Guided test mode, copyable reports, exact mode, `/conjure bagspace`. |
| 1.15.0 | First-time setup window, gem choice, login reminder, per-character settings. |
| 1.15.1 | **Fixed the keybind lock-up** (case study 1). Own windows only, all close in combat. |
| 1.15.2 | **Setup closed with X no longer counts as done** (case study 3). Dungeon/raid Evocation reminder. |
| 1.15.3 | **Fixed food resetting to 20** (case study 4). Version shown in setup and status. |
| 1.16.0 | Minimap button, options window, group settings, Arcane Brilliance in groups. |
| 1.16.1 | **Buffs always go on you** (case study 2). Options window redesigned with side and top tabs. |
| 1.16.2 | Minimap left-click toggles start and stop. Released on CurseForge. |

The full list is in [CHANGELOG.md](../CHANGELOG.md).

## Debugging case studies

### 1. The setup window that locked every keybind (1.15.0 → 1.15.1)

- **Symptom:** after the new setup window had been open, keybinds stopped working in combat, even movement. Pressing Escape showed *"AutoConjure has been blocked from an action only available to the Blizzard UI"*.
- **How it was found:** it appeared in normal play after testing the new setup window, and the in-game error named AutoConjure.
- **Cause:** "taint". To let Escape close the window, the addon added it to Blizzard's list of Escape-closable windows, and it used Blizzard's shared pop-up system. Writing to those Blizzard tables marked them as touched by an addon, so in combat the game refused protected actions that went through them, including the Escape menu and keybinds.
- **Fix:** AutoConjure no longer touches any Blizzard list or global. It builds its own windows and pop-ups, and closes all of them when combat starts. Escape no longer closes AutoConjure windows, on purpose.
- **Lesson:** a small convenience (Escape to close) wasn't worth a risk to the whole game UI. It became a standing rule for the project: own frames only, never write Blizzard globals.

### 2. Buffs landing on NPCs (1.16.0 → 1.16.1)

- **Symptom:** with a friendly player or NPC targeted, Arcane Intellect and armor were cast on the target instead of the mage, over and over, because the mage still didn't have the buff.
- **How it was found:** in-game testing of 1.16.0. The minimap button and options worked, but buffs kept going on the target.
- **Cause:** binding the wheel straight to a spell casts it on your current target when that target is a valid one. A friendly NPC counts.
- **Fix:** buffs are now cast through a one-line character macro, `/cast [@player] <spell>`, which AutoConjure creates and updates itself out of combat. If no macro slot is free, it asks you to clear your target rather than buff someone else.
- **Lesson:** "works when I test it alone" isn't enough. Test with the things players really have selected.

### 3. The setup screen that thought it was finished (1.15.0 → 1.15.2)

- **Symptom:** closing the setup window with the X meant it never opened again, even though setup hadn't been completed.
- **How it was found:** in testing, setup didn't come back after being closed early.
- **Cause:** the "setup done" flag was set when the window closed, whatever the reason.
- **Fix:** only **Finish** or **Use recommended settings** mark setup as done. Closing early, or a fight starting, shows a message on screen and in chat saying how to carry on (`/conjure setup`), and it asks again at the next login in an inn or city. Players who had already closed it with X in 1.15.0 or 1.15.1 were told to run `/conjure setup` once.
- **Lesson:** "closed" and "completed" are different states and need different flags.

### 4. Food quietly resetting to 20 (1.15.2 → 1.15.3)

- **Symptom:** after updating, a character's food target dropped from 30 to 20, even though the default had been put back to 30.
- **How it was found:** I noticed the food target in game didn't match the new default. The version number wasn't visible anywhere, so the fix also added it to the setup title and `/conjure status`.
- **Cause:** an old settings migration from the 1.7/1.8 era, written when the default was lowered to 20, still ran on a character's first login with the new per-character settings and overwrote the value.
- **Fix:** the old migration was removed.
- **Lesson:** migrations outlive the reason they were written. Remove or version them once their job is done.

### Forever-specific discoveries

Some fixes came from finding out how WoW Forever really behaves:

- **Mana is hidden from addons**, even out of combat (1.4). The addon can't decide by mana percentage, so it detects "Not enough mana" from the game instead.
- **Secure button clicks from a wheel binding do nothing** (1.1). Binding the wheel straight to the spell or item works.
- **The "bags changed" event can arrive before the new stack appears** (1.11), which caused overshooting. The addon now waits until the count really rises.
- **Deleting items needs a real key or mouse press**, so exact mode and `/conjure bagspace` work one stack per scroll.

## What's next

See the [Roadmap](../README.md#roadmap) in the README.
