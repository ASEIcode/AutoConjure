<p align="center">
  <img src="assets/logo-400.png" alt="AutoConjure logo" width="320">
</p>

<h1 align="center">AutoConjure</h1>

<p align="center"><b>Conjuring made easy for the lazy mage.</b></p>

<p align="center">
  <a href="https://www.curseforge.com/wow/addons/autoconjure">CurseForge</a> ·
  <a href="https://www.curseforge.com/wow/addons/autoconjure">Download</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="docs/DEVELOPMENT.md">How it was built</a>
</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/badge/version-1.16.3-8a5cf6">
  <img alt="Game" src="https://img.shields.io/badge/WoW-Forever%20only-1f6feb">
  <img alt="Built with Claude Code" src="https://img.shields.io/badge/built%20with-Claude%20Code-d97757">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-green">
</p>

<!-- ADAM TO SUPPLY: screenshot or GIF of a restock run, linked to the video.
<p align="center">
  <a href="VIDEO_LINK"><img src="assets/restock-run.gif" alt="A restock run" width="600"></a><br>
  <a href="VIDEO_LINK">Watch a full restock run</a>
</p>
-->

Every mage knows the routine. Click Conjure Water. Watch the stack tick up. Out of mana. Sit down and drink. Stand up. Food. Every mana gem. Buffs. Drink again. Count your stacks. Repeat... *yaaaaaawn.*

Your tank is already pulling, and you're still hammering the same key like it owes you gold. I wanted to set a number, like in a crafting window, and leave it on autopilot.

Blizzard doesn't let addons cast spells on their own, so AutoConjure is the next best thing. Type `/conjure` (or click the minimap button) and scroll your mouse wheel down. Each scroll casts exactly what you need next, at your best rank, until you're fully stocked.

> **Built for World of Warcraft: Forever only.** It hasn't been tested on Retail or Classic and may not work there.

The CurseForge page is [here](https://www.curseforge.com/wow/addons/autoconjure) (awaiting moderation at the time of writing).

## What it does

- **Tops you up to your targets.** It conjures water and food up to the amounts you set, never a fixed batch. It checks your bags after every cast.
- **Makes every mana gem you know,** lowest to highest. You can pick which gems it makes.
- **Keeps your buffs up.** Arcane Intellect plus your choice of Mage, Ice or Frost Armor, always your best rank and always cast on you, even with a friendly target selected. In a group it casts Arcane Brilliance once you've learned it.
- **Handles running out of mana.** It can use Evocation, or drink and pause so you don't stand up by accident. It finishes by drinking you back to full.
- **Gives the wheel straight back** when you're done, when you stop it, or the moment combat starts.
- **Setup guide, options window and minimap button.** One-click recommended settings, every feature can be switched off, and settings are saved per character.

**Deleting items:** exact mode deletes conjured water and food above your targets, and `/conjure bagspace` clears conjured water, food and mana gems when you need room. Exact mode is off by default, and `/conjure bagspace` only runs when you type it.

AutoConjure never casts on its own. Every cast comes from you scrolling the wheel (or pressing your chosen key).

## Install

AutoConjure is distributed through [CurseForge](https://www.curseforge.com/wow/addons/autoconjure). The page is pending approval, so it may not be downloadable yet. This repository holds the source and version history.

1. Download AutoConjure from [CurseForge](https://www.curseforge.com/wow/addons/autoconjure).
2. Delete any old `AutoConjure` folder, then unzip so you have
   `World of Warcraft\_forever_\Interface\AddOns\AutoConjure\AutoConjure.toc`.
3. At the character screen, click AddOns and make sure AutoConjure is ticked.

Then type `/conjure`, keep your pointer over the game world and scroll down until it says "All done". Type `/conjure help` to see every command.

## Default settings

| Setting | Default |
|---|---|
| Water | 30 (best rank) |
| Food | 30 (best rank) |
| Mana gems | All you know |
| Buffs | Arcane Intellect + Mage Armor, recast with under 3 minutes left |
| In a group | Arcane Brilliance once learned |
| Evocation | Used everywhere when you run out of mana |
| Final drink | On |
| Exact mode | Off |
| Key | Mouse wheel down |

The full guide and every command are in [docs/USER_GUIDE.md](docs/USER_GUIDE.md).

## Testing and diagnostics

- Testing every build by hand meant recreating the same starting conditions each time. `/conjure test` sets a known starting state (Empty or Partly stocked), guides the run with a few prompts, and logs each step into a copyable report.
- `/conjure report` gives players a copyable diagnostic report to paste into a bug report.
- The game doesn't let addons connect to outside sites, and casting needs a real key press, so the player still scrolls through the run and copies the report out by hand. The tooling automates as much as the platform allows and no further.
- This is guided, repeatable testing with logging and reports, not unattended automated testing.

## Known limits

- Tested on WoW Forever only, with an English game client (it uses English spell names).
- Tested by hand in game.
- Uses one character macro slot (a macro named **AutoConjure**) so buffs always land on you.
- Takes over the mouse wheel while it runs, and hands it back when it's done, when you stop it, or when combat starts.

## How this was built

AutoConjure was built in a **Claude project using [Claude Code](https://claude.com/claude-code)**, Anthropic's AI coding agent. The Lua was written by Claude. I (ASEIcode) directed, designed, tested and released it.

**My role:**
- **Found the problem:** conjuring as a mage is a slow, repetitive ritual of clicks, drinking and counting stacks.
- **Defined the requirements and every feature**, from the first version to the setup guide, group buffs and minimap button.
- **Made the design and UX decisions:** quiet by default, every feature switchable off, resizable windows, self-guided steps with clickable prompts, and the options window layout.
- **Specified the test tooling** (`/conjure test` and `/conjure report`) after spotting how much time manual retesting cost.
- **Tested every build in game** on WoW Forever, where the addon API differs from Classic in ways no documentation covered.
- **Found and reported bugs**, including a keybind lock-up that broke the Escape menu, buffs landing on NPCs, a setup screen that thought it was finished, and food quietly resetting to 20.
- **Managed versions, the changelog and the CurseForge submission.**

The full story, with a version timeline and debugging case studies, is in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

## Repository layout

| Path | What it is |
|---|---|
| `AutoConjure.toc`, `*.lua` | The addon itself (installed as the `AutoConjure` folder) |
| `CHANGELOG.md` | Every version from 1.0 |
| `docs/USER_GUIDE.md` | Full user guide and every command |
| `docs/DEVELOPMENT.md` | How it was built, with a timeline and debugging case studies |
| `assets/` | Logo |

## Planned

Planned, not built, and no dates.

- **Eat and drink buttons:** two on-screen buttons showing your conjured food and water with a count. You can move, resize or hide them.
- **Questing and dungeon/raid profiles:** separate settings for questing and for group content, so you can switch in one click.
- **Food for friends:** target a party member, and AutoConjure conjures the right rank and amount for them, whispers them when it's ready, and fills the trade window for you.

### CI and releases (planned)

- A luacheck lint check on every pull request.
- Pushing a version tag builds the zip and publishes it to CurseForge.
- A weekly check of WoW Forever patch notes for changes that could break the addon.
- One source of truth for the version number.

## Good to know

- **Why scrolling?** Blizzard only lets a spell be cast from a key or mouse press. Hammering a key over and over is boring. Scrolling is light and mindless, and leaves your other hand free for chat.
- **Stop any time.** Left-click the minimap button again, or type `/conjure stop`, and you get your wheel back instantly.
- **Bugs and ideas.** Please open an [issue](https://github.com/ASEIcode/AutoConjure/issues). `/conjure report` opens a copyable report to paste in.

## License

[MIT](LICENSE) © 2026 ASEIcode

Not affiliated with or endorsed by Blizzard Entertainment.
