# AutoConjure changelog

## 1.16.3
- The test-finished message and the error message now point to the GitHub issues page for bug reports. No other changes.

## 1.16.2 (20 Dec 2026)
- Left-clicking the minimap button while AutoConjure is running now stops it and gives your mouse wheel back (same as `/conjure stop`). The tooltip shows which one a click will do.

## 1.16.1 (20 Dec 2026)
- Fixed: buffs were cast on your friendly target (NPCs included), over and over. Buffs now always go on you, using a small "AutoConjure" character macro. If no macro slot is free, it waits for you to clear your target instead.
- Options window redesigned: large page-sized window, main sections on side tabs (Myself, Group; Food for friends later), parts of each section on top tabs.

## 1.16.0 (20 Dec 2026)
- New minimap button: left-click conjures, right-click opens quick switches, Shift+right-click opens options, middle-click lists commands. Drag to move; `/conjure minimap off` hides it.
- New options window (`/conjure options`) with tabs: Supplies, Buffs, Mana, In a group, Extras. Resizable.
- Setup: new "In a group" page with Use group defaults / Customise. Type exact water and food amounts by clicking the number.
- When setup closes before it's finished (the X, or a fight starting), a message on screen and in chat says so and how to carry on.
- Buffs: choose when to recast (minutes left, or every time). In a group, Arcane Brilliance is used instead of Arcane Intellect once learned, and you can recast every time while grouped.

## 1.15.3 (20 Dec 2026)
- Fixed: an old 1.7 settings update could still lower food from 30 to 20 on a character's first login with 1.15. Removed.
- The setup window title and `/conjure status` now show the version number, so you can check which version is loaded.

## 1.15.2 (20 Dec 2026)
- Closing the setup window with the X no longer marks setup as done. Only Finish or "Use recommended settings" do.
- Default food is back to 30.
- Evocation is now on everywhere by default (characters on the old "auto" default are switched to on). "Not in dungeons and raids" is a choice in setup or `/conjure evo auto`.
- New dungeon and raid reminder: when you enter one, a pop-up says whether AutoConjure will use Evocation there, with Keep on / Off in dungeons / Don't ask again buttons. Closes itself if combat starts. `/conjure instancealert on|off`.

## 1.15.1 (20 Dec 2026)
- Fixed: after the setup window had been open, keybinds (even movement) stopped working in combat, and pressing Escape showed "AutoConjure has been blocked from an action only available to the Blizzard UI". AutoConjure no longer touches Blizzard's Escape-closes-window list or its pop-up system; it uses its own windows.
- All AutoConjure windows and pop-ups close when you enter combat. Setup closed by combat isn't marked as done.
- The setup window only opens by itself in an inn or city.
- Pop-ups can be moved and resized.

## 1.15.0 (20 Dec 2026)
- New first-time setup window, once per character: "Use recommended settings" (hover to preview them) or "Customise" through four pages of tick boxes and -/+ buttons. Movable and resizable.
- You can now choose which mana gems to make.
- New login reminder: a pop-up offers to conjure when you log in with no conjured food or water (`/conjure alert off` to disable).
- New `/conjure setup` and `/conjure options`.
- Settings are now saved per character (existing settings are copied over).

## 1.14.1 (20 Dec 2026)
- Added this changelog. No code changes.

## 1.14.0
- Test mode is fully guided. After set-up, a pop-up asks you to top up your mana (one scroll drinks if you have conjured water), and the **Start test** button begins the run. No typing needed.

## 1.13.0
- New `/conjure test`: pick Empty or Partly stocked, scroll to set it up, run, then a copyable report window opens.
- New `/conjure report` for bug reports.
- New exact mode (`/conjure exact on`): deletes water and food above your targets before the final drink.
- New `/conjure bagspace` (remove all conjured items) and `/conjure bagspace 20 20` (keep 20 food and 20 water). One stack per scroll.

## 1.12.0
- Waits out the global cooldown after instant buffs. Fixed Mage Armor failing several times after Arcane Intellect.
- Quiet by default: status messages show briefly on screen, and chat only shows errors and replies to commands. Logging is off by default and only lasts until you reload or log out.

## 1.11.0
- Fixed overshooting food and gems. On Forever the "bags changed" event can arrive before a new stack appears, so the addon now waits until the item really lands.

## 1.10.0
- Out of mana with Evocation off or on cooldown: a warning sound plays, the next scroll drinks, and the wheel pauses for 5 seconds.
- Final drink: Evocation is offered on wheel up for 3 seconds, then the wheel goes back to normal.

## 1.9.0
- New last step: drinks your best conjured water to top up mana. While drinking you can scroll up for Evocation (`/conjure drink on/off`).

## 1.8.x
- Fixed the counter freezing: each cast is credited to the spell the wheel was set to, and bags are recounted after every cast. Default food target lowered to 20.
- New two-line prompt: "Scroll the mouse wheel down to conjure water", with the count underneath.
- Added `/conjure log`, `/conjure manatest` and `/conjure copy` for diagnosis.

## 1.7.0
- Shows the stock count for water and food at the start of each run.

## 1.6.0
- New buff check: Arcane Intellect and your chosen armor (`/conjure armor mage/ice/frost/off`), always best rank. Turn it all off with `/conjure buffs off`.

## 1.5.0
- Counts stacks by item name across item IDs. Added `/conjure debug`.

## 1.4.0
- Fixed a crash: Forever hides your mana from addons. Out-of-mana is now detected from the game's "Not enough mana" message.

## 1.3.0
- Errors show in chat instead of failing silently.

## 1.2.0
- The wheel is always given back: when stocked, on `/conjure stop`, after 45 seconds with no cast, in combat, and on reload.
- The chat box closes after a `/conjure` command so pressing Enter can't repeat it.

## 1.1.0
- Fixed scrolling casting nothing: the wheel is now bound directly to the spell instead of a secure button.

## 1.0.0
- First version: `/conjure` binds the mouse wheel to conjure water, food and mana gems, with Evocation when out of mana and settings by slash command.
