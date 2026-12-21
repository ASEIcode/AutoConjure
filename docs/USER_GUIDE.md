# AutoConjure user guide (WoW Forever)

**Built for World of Warcraft: Forever only.** Not tested on Retail or Classic; it may not work there.

Restock water, food and mana gems, and keep Arcane Intellect and your armor up, by scrolling the mouse wheel.

## Install
1. Close WoW (or log out to the character screen).
2. Delete any old `AutoConjure` folder first. Unzip so you get the folder `AutoConjure` here:
   `World of Warcraft\_forever_\Interface\AddOns\AutoConjure\`
   (inside it: `AutoConjure.toc`, `AutoConjure.lua`). If your Forever folder has a different name, use the one that already has your other addons, such as Auctionator.
3. At the character screen, click AddOns and make sure AutoConjure is ticked. If it says "out of date", tick "Load out of date AddOns".

## First-time setup
The first time each mage logs in with AutoConjure, a setup window opens after a few seconds if you are in an inn or city. Anywhere else it waits until you next enter one (or type `/conjure setup`).
- **Use recommended settings**: hover over it to see what they are (30 water, 30 food, all mana gems, Arcane Intellect + Mage Armor, Evocation on everywhere, dungeon/raid Evocation reminder on, drink at the end, exact mode off, login reminder on, mouse wheel down). Click it and you're done.
- **Customise**: five short pages: Supplies (water, food, which mana gems), Buffs (which buffs, when to recast), Mana (Evocation, drink, exact mode), In a group (with its own "Use group defaults" or "Customise" buttons), Extras (reminders, minimap button, wheel direction). Changes save as you go.
- Amounts: click the number and type one, then press Enter. Or use the - and + buttons (Shift-click for steps of 10).
- Already closed setup with the X in 1.15.0 or 1.15.1? That counted as finished, so type `/conjure setup` once to run it.
- Closing it with the X, or a fight starting, doesn't count as finishing: a message on screen and in chat says what happened and that `/conjure setup` carries on. It also asks again at your next login (in an inn or city). Only **Finish** marks it as done. Any changes you made before closing are kept.
- Once finished, it won't ask again on that character. Run it again any time with `/conjure setup`.
- Drag the window by its title bar; drag the corner grip to make it bigger or smaller. Close it with the X (Escape does not close AutoConjure windows, on purpose: hooking Escape broke the game menu in 1.15.0).
- Every AutoConjure window and pop-up closes by itself when you enter combat. If setup was interrupted, it asks again later.
- Settings are now per character. Your existing settings were copied over to each character the first time it logs in.

## Options window
`/conjure options` (or Shift+right-click the minimap button) opens a large window. Main sections are down the left side (**Myself**, **Group**; Food for friends later), and the tabs along the top switch between the parts of that section (Myself: Supplies, Buffs, Mana, Extras). It also has **Run setup again** and **Recommended settings** buttons. Drag the corner grip to resize it.

## Minimap button
- Left-click: start conjuring (then scroll the mouse wheel). Left-click again while it runs to stop straight away and get your wheel back, same as `/conjure stop`.
- Right-click: quick switches (buffs, gems, drink, exact amounts, recast every time, Arcane Brilliance in a group, reminders, Evocation) and an **All options** button.
- Shift+right-click: the options window.
- Middle-click: list every command in chat.
- Drag it to move it around the minimap. Hide it with `/conjure minimap off` or on the Extras tab.

## Buffs and groups
- Buffs always go on you, even with a friendly player or NPC targeted. To do that, AutoConjure keeps a one-line macro called **AutoConjure** in your character macros (`/cast [@player] ...`). Leave it there; you don't need it on your bars. If your macro slots are full, it asks you to clear your target instead, and never buffs someone else.
- By default a buff is recast when it has under 3 minutes left. Change the minutes, or choose **every time I conjure**, on the Buffs tab or with `/conjure refresh 5` / `/conjure refresh always`.
- In a party or raid, AutoConjure casts **Arcane Brilliance** instead of Arcane Intellect once you've learned it (Forever: level 56, from the Tome of Arcane Brilliance). Until then it uses Arcane Intellect. `/conjure group off` turns this off.
- The In a group tab can also recast your buffs every time while you're grouped, so they're fresh for the pull.

## Login reminder
When you log in with no conjured food or water, a pop-up asks "Conjure now?". Click **Conjure** to start, or **Not now**. Turn it off with `/conjure alert off` or in the setup window.

## Use it
1. Out of combat, type `/conjure`.
2. Put your pointer over the game world (not over chat or bags) and scroll the mouse wheel down.
   Each scroll casts the next thing you need. A line near the top of the screen shows what the next scroll does and your count, for example "Scroll the mouse wheel down to conjure water" with "12 / 30" underneath.
3. Keep scrolling. Order: water up to the target, then food, then every mana gem you know, lowest to highest (Agate, Jade, Citrine, Ruby), then Arcane Intellect (Arcane Brilliance in a group, once learned) and your chosen armor if either is missing, is running low (under 3 minutes by default) or isn't your best rank.
Messages like "All done" or "Out of mana" show briefly in the middle of your screen, not in chat. Chat is only used for errors and for the answers to commands you type.

4. Last step: one more scroll drinks your best conjured water to top up your mana. For 3 seconds (countdown on screen) you can scroll up to cast Evocation instead, if Evocation is on and ready. Then it prints "All done" and the mouse wheel goes back to normal while you keep drinking.

Good to know:
- It always uses the highest rank you know, and only counts that rank. Older water in your bags doesn't count towards the target.
- Scrolling while a cast is going does nothing, so you can spin the wheel freely. It will not cut Evocation short.
- Your wheel always comes back: when you're fully stocked, when you type `/conjure stop`, after 45 seconds with no cast, on `/reload` or logout, and when you enter combat.
- After you press Enter on a /conjure command, the chat box closes by itself, so pressing Enter again won't repeat the command.
- Entering combat stops it straight away and gives the wheel back. Type `/conjure` again afterwards.
- Buffs go on your target if you have a friendly player targeted. The on-screen line warns you; clear your target first.
- Mana gems: you can only carry one of each, so it makes each one once.

## Evocation
Turning Evocation off (`/conjure evo off`) switches off all of it, including the "scroll up for Evocation" option while drinking.

Forever doesn't let addons read your mana level (only "enough for this spell or not"), so the addon can't decide by percentage. When you don't have enough mana for the next conjure:
- If Evocation is allowed and off cooldown, the next scroll casts Evocation. Scrolling during the channel does nothing. When it ends, carry on scrolling.
- Otherwise (Evocation off or on cooldown) it plays a warning sound and the next scroll drinks your best water. The wheel then does nothing for 5 seconds (countdown on screen) so you don't stand up by accident. After that, scroll again when your mana is full to carry on conjuring.

Settings: `/conjure evo on`, `/conjure evo off`, or `/conjure evo auto`.
On (the default) means Evocation is used everywhere. Auto means it's used in the open world but never in dungeons, raids, battlegrounds or arenas, so you don't burn it before a pull. Use `off` if you want it fully off.

**Dungeon and raid reminder** (on by default): a few seconds after you enter a dungeon or raid, a small pop-up tells you whether AutoConjure will cast Evocation there, with buttons to keep it on, switch it off for dungeons and raids, or never ask again. It closes by itself if a fight starts. Turn it off with `/conjure instancealert off` or on the Extras page of the setup window.

## Commands
| Command | What it does |
|---|---|
| `/conjure` | Start (out of combat) |
| `/conjure stop` | Cancel and give the wheel back |
| `/conjure water 40` | How much water to keep (0 skips water). Default 30 |
| `/conjure food 20` | How much food to keep (0 skips food). Default 30 |
| `/conjure gems on` / `off` | Make mana gems or not. Default on |
| `/conjure drink on` / `off` | Drink your best water as the last step. Default on |
| `/conjure buffs on` / `off` | Turn the whole buff check on or off, for example if another buff addon already handles it. Default on |
| `/conjure int on` / `off` | Keep Arcane Intellect (best rank) on you. Default on |
| `/conjure armor mage` / `ice` / `frost` / `off` | Which armor to keep up, always your best rank. Default mage. `/conjure armor` alone lists the armors you know. `ice` uses Frost Armor until you learn Ice Armor. Forever has no fire armor for mages |
| `/conjure evo on` / `off` / `auto` | Evocation use (auto = not in dungeons and raids). Default on |
| `/conjure instancealert on` / `off` | Pop-up about Evocation when you enter a dungeon or raid. Default on |
| `/conjure key MOUSEWHEELUP` | Use another key or wheel direction (for example `F` or `SHIFT-MOUSEWHEELDOWN`). Default MOUSEWHEELDOWN |
| `/conjure exact on` / `off` | Exact mode: before the final drink, delete water and food above your targets (one stack per scroll). Default off |
| `/conjure bagspace` | Remove all conjured water, food and mana gems, one stack per scroll down |
| `/conjure bagspace 20 20` | Keep 20 food and 20 water (also `/conjure bagspace food 20 water 10`). Older-rank food and water are removed too |
| `/conjure test` | Guided test run: pick Empty or Partly stocked, scroll to set it up, then `/conjure` to run. A copyable report opens at the end |
| `/conjure report` | Open a copyable report (settings, spells, bags, log) to send with a bug report |
| `/conjure setup` | Open the setup window from the start |
| `/conjure options` | Open the options window (all settings, in tabs) |
| `/conjure refresh 5` / `always` | Recast buffs with under 5 minutes left, or every time. Default 3 |
| `/conjure group on` / `off` | Arcane Brilliance instead of Arcane Intellect in a group. Default on |
| `/conjure minimap on` / `off` | Show or hide the minimap button. Default on |
| `/conjure alert on` / `off` | Login reminder when you have no conjured food or water. Default on |
| `/conjure status` | Show your settings |
| `/conjure reset` | Back to defaults |
| `/conjure help` | List the commands |
| `/conjure log on` / `off` | Detailed step-by-step log in chat, for sending feedback. Off by default and switches itself off when you reload or log out |
| `/conjure debug` | Show what it found (spells, ranks, counts). Include this in a bug report if something is wrong |

Settings are saved per character.

## If something doesn't work
- Scrolling only zooms the camera: type `/conjure` first, and keep the pointer over the game world.
- Nothing happens on scroll: type `/conjure debug` and post a screenshot of the chat in a [GitHub issue](https://github.com/ASEIcode/AutoConjure/issues). You can also try `/conjure stop`, `/conjure key F`, `/conjure`, then press F.
- It keeps making water past the target: the item name differs on Forever. It learns the right item after the first cast. If it still overshoots, type `/conjure reset` and open a [GitHub issue](https://github.com/ASEIcode/AutoConjure/issues).
- Uses English spell names, so it needs an English game client.

## Why it needs scrolling
Blizzard only lets a spell be cast from a real key press or mouse action. No addon can cast in a loop by itself. AutoConjure does all the thinking and points your scroll wheel at the right spell each time.

## Test mode (for testing and bug reports)
1. Type `/conjure test` and pick a starting condition:
   - **Empty**: no conjured food, water or gems, and no Arcane Intellect or armor.
   - **Partly stocked**: half your water and food targets, every mana gem except your best one, Arcane Intellect on, armor off.
2. Scroll the mouse wheel down. Each scroll does one step: removes a buff, conjures, or deletes a stack, until your bags match exactly. Logging turns on by itself.
3. When the set-up is done, a pop-up asks you to top up your mana first (addons can't read your mana, so you confirm it). If you have conjured water, one scroll down drinks it. When your mana bar is full, click **Start test**.
4. Scroll the mouse wheel down for the normal run. No typing needed.
5. At the end a window opens with a full report. Press Ctrl+A, then Ctrl+C, and paste it into a [GitHub issue](https://github.com/ASEIcode/AutoConjure/issues).

Deleting items needs a real key or mouse press, so it always happens one stack per scroll.
