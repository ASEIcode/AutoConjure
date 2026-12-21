# How AutoConjure was built

AutoConjure went from idea to a CurseForge submission in a series of short build, test and fix loops. It was built in a Claude project with Claude Code: Claude wrote the Lua, and I (ASEIcode) set the requirements, made the design calls, tested every build in game and reported what broke.

This page covers how we worked, a version timeline, and the bugs worth learning from.

## The test tooling I asked for

Before test mode, every test meant recreating the starting conditions by hand, turning logging on, and screenshotting chat to show what happened. That cost time on every loop and made results hard to compare.

I specified tooling to remove that cost, and Claude built it in 1.13 and 1.14:

- **`/conjure test`** sets a known starting state (Empty or Partly stocked) one scroll at a time, guides the run with clickable prompts, and logs each step.
- **`/conjure report`** opens a copyable report with settings, spells, bag contents and the log.

Every test since then starts from the same state and ends with a report I can paste back. The game still needs a real key press for every cast and every item deletion, so this is guided, repeatable testing, not unattended automated testing.

## How we worked

1. **I described the problem or feature** in plain words: what a mage should be able to do and how it should feel.
2. **Claude wrote the build** and a short note on what to test.
3. **I tested it in game** on WoW Forever, usually with `/conjure log` or `/conjure test` running, and reported back what I saw, with screenshots or the copyable report.
4. **We found the cause together**, Claude fixed it, and the changelog was updated for every version.

Two rules came out of this early on and shaped the whole project:

- **Test in the real game, not the docs.** WoW Forever runs a modern addon API on a classic-era game, and several things behave differently from both Retail and Classic. Most bugs below were only visible in game.
- **The user is never stuck.** Every window can be closed, the mouse wheel always comes back, and every feature can be switched off.


## Version timeline

| Version | What changed |
|---|---|
| 1.0 | First version: `/conjure` binds the mouse wheel to conjure water, food and mana gems, with Evocation when out of mana. |
| 1.1 | Fixed scrolling casting nothing: wheel bound directly to the spell instead of a secure button. |
| 1.2 | The wheel is always given back (done, stop, 45 s idle, combat, reload). |
| 1.3–1.5 | Errors shown in chat. Fixed a crash because Forever hides mana from addons. Counting by item name. `/conjure debug`. |
| 1.6–1.7 | Buff check: Arcane Intellect and chosen armor at best rank. Stock counts at start. |
| 1.8 | **Fixed the counter freezing** (case study 5). Two-line on-screen prompt. Logging tools. |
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
| 1.16.2 | Minimap left-click toggles start and stop. Submitted to CurseForge. |
| 1.16.3 | Bug-report messages point to GitHub issues. |

The full list is in [CHANGELOG.md](../CHANGELOG.md).

## Debugging case studies

### 1. The setup window that locked every keybind (1.15.0 → 1.15.1)

- **Symptom:** after the new setup window had been open, keybinds stopped working in combat, even movement. Pressing Escape showed *"AutoConjure has been blocked from an action only available to the Blizzard UI"*.
- **How it was found:** I logged in, was attacked, and found my keyboard wasn't responding. I suggested the setup window had taken over keyboard input from the rest of the game, which was dangerous because it left the player with no control. Trying to log out through the Escape menu, I saw the error. It didn't appear when I closed the window with the X, only when I pressed Escape, even with the window gone. That pointed to the addon hooking the Escape key and competing with Blizzard's own handling, which the game blocked. I suggested this to Claude, which confirmed and fixed it.
- **Cause:** "taint". To let Escape close the window, the addon added it to Blizzard's list of Escape-closable windows, and it used Blizzard's shared pop-up system. Writing to those Blizzard tables marked them as touched by an addon, so in combat the game refused protected actions that went through them, including the Escape menu and keybinds.
- **Fix:** AutoConjure no longer touches any Blizzard list or global. It builds its own windows and pop-ups, and closes all of them when combat starts. Escape no longer closes AutoConjure windows, on purpose.
- **Lesson:** a small convenience (Escape to close) wasn't worth a risk to the whole game UI. It became a standing rule for the project: own frames only, never write Blizzard globals.

### 2. Buffs landing on NPCs (1.16.0 → 1.16.1)

- **Symptom:** with a friendly player or NPC targeted, Arcane Intellect and armor were cast on the target instead of the mage, over and over, because the mage still didn't have the buff.
- **How it was found:** I noticed I wasn't getting the buff, even though the cast animation and sound played. My theory was that it was buffing something else nearby that I hadn't targeted, so I moved away from anything friendly. The buff then landed on me. A buff normally goes on yourself when nothing is targeted, so I suggested the code wasn't forcing a self-cast. I asked for buffs to go on the player first, then party or raid members, and never NPCs. Claude found the cause in the code and fixed it, and I retested with test mode to confirm.
- **Cause:** binding the wheel straight to a spell casts it on your current target when that target is a valid one. A friendly NPC counts.
- **Fix:** buffs are now cast through a one-line character macro, `/cast [@player] <spell>`, which AutoConjure creates and updates itself out of combat. If no macro slot is free, it asks you to clear your target rather than buff someone else.
- **Lesson:** "works when I test it alone" isn't enough. Test with the things players really have selected.

### 3. The setup screen that thought it was finished (1.15.0 → 1.15.2)

- **Symptom:** closing the setup window with the X meant it never opened again, even though setup hadn't been completed.
- **How it was found:** I closed the setup window without finishing, then logged in again. Setup didn't come back. I suggested it was treating a dismissed window as completed, and confirmed it by logging out and in once more.
- **Cause:** the "setup done" flag was set when the window closed, whatever the reason.
- **Fix:** only **Finish** or **Use recommended settings** mark setup as done. Closing early, or a fight starting, shows a message on screen and in chat saying how to carry on (`/conjure setup`), and it asks again at the next login in an inn or city. Players who had already closed it with X in 1.15.0 or 1.15.1 were told to run `/conjure setup` once.
- **Lesson:** "closed" and "completed" are different states and need different flags.

### 4. Food quietly resetting to 20 (1.15.2 → 1.15.3)

- **Symptom:** after updating, a character's food target dropped from 30 to 20, even though the default had been put back to 30.
- **How it was found:** after asking for the default food amount to change, I noticed the tooltip describing the defaults still said 20. I tested, and the run still stopped at 20 food. I ran test mode and took the report back to Claude, which had missed this bug. Claude then found two causes: an older copy of the files was still loaded, and the old migration below. The fix also added the version number to the setup title and `/conjure status`, so the loaded version can be checked in game.
- **Cause:** an old settings migration from the 1.7/1.8 era, written when the default was lowered to 20, still ran on a character's first login with the new per-character settings and overwrote the value.
- **Fix:** the old migration was removed.
- **Lesson:** migrations outlive the reason they were written. Remove or version them once their job is done.

### 5. Conjuring past the target (1.4 to 1.8.x)

- **Symptom:** the addon didn't top up to the target. It ignored food already in my bags and ended with 60 food. Later, with a target of 40, the on-screen counter stuck at 20 / 40 while it kept casting.
- **How it was found:** I spotted the overshoot pattern and described it as the addon not re-checking stock after each cast. I asked for a check after every cast, live progress on screen and a hard stop at the target. When the counter then stuck, I turned on logging and sent screenshots of the logged runs.
- **Cause:** the addon did recount after each cast, but Forever reports the food cast under a different spell ID from the spellbook, so it was counting the wrong food item. My logged test data pinned this down.
- **Fix:** 1.5 matched items by name, 1.7 added the live "12 / 30" counter, and 1.8 credited each cast to the spell bound to the wheel. Logging (`/conjure log`) was added in 1.8.1, and the logged runs drove the remaining fixes in 1.8.x and 1.9.
- **Lesson:** a target is a ceiling, not a batch size. And when the numbers look wrong, log what the game actually reports before trusting what the docs say it should.

### Forever-specific discoveries

Some fixes came from finding out how WoW Forever really behaves:

- **Mana is hidden from addons**, even out of combat (1.4). The addon can't decide by mana percentage, so it detects "Not enough mana" from the game instead.
- **Secure button clicks from a wheel binding do nothing** (1.1). Binding the wheel straight to the spell or item works.
- **The "bags changed" event can arrive before the new stack appears** (1.11), which caused overshooting. The addon now waits until the count really rises.
- **Deleting items needs a real key or mouse press**, so exact mode and `/conjure bagspace` work one stack per scroll.

## What I'd do differently

- **Build the test mode first.** It paid for itself straight away, and the first twelve versions were tested the slow way.
- **Keep one source for the version number.** It's written in four places (the TOC, a Lua comment, the code and the README badge), and they can drift apart.
- **Never touch Blizzard's tables, from day one.** The keybind lock-up came from a small convenience. Owning every window from the start would have avoided it.

## What's next

See [Planned](../README.md#planned) in the README. Everything there is planned, not built.
