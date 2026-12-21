<p align="center">
  <img src="assets/logo-400.png" alt="AutoConjure logo" width="320">
</p>

<h1 align="center">AutoConjure</h1>

<p align="center"><b>Conjuring made easy for the lazy mage.</b></p>

<p align="center">
  <a href="https://www.curseforge.com/wow/addons/autoconjure">CurseForge</a> ·
  <a href="https://github.com/ASEIcode/AutoConjure/releases/latest">Download</a> ·
  <a href="CHANGELOG.md">Changelog</a> ·
  <a href="docs/DEVELOPMENT.md">How it was built</a>
</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/badge/version-1.16.2-8a5cf6">
  <img alt="Game" src="https://img.shields.io/badge/WoW-Forever%20only-1f6feb">
  <img alt="Built with Claude Code" src="https://img.shields.io/badge/built%20with-Claude%20Code-d97757">
  <img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-green">
</p>

> **Built for World of Warcraft: Forever only.** It hasn't been tested on Retail or Classic and may not work there.

A mage resupply addon. Type `/conjure` (or click the minimap button) and scroll your mouse wheel down. Each scroll casts exactly what you need next, at your best rank, until you're fully stocked: water, food, every mana gem, then Arcane Intellect and your armor. It finishes by drinking you back to full and gives your mouse wheel straight back.

Blizzard only lets a spell be cast from a real key or mouse press, so full autopilot isn't possible. AutoConjure does all the thinking and points your scroll wheel at the right spell each time.

The CurseForge page is [here](https://www.curseforge.com/wow/addons/autoconjure) (awaiting moderation at the time of writing).

## Features

- **Tops you up to your targets.** Water and food up to the amounts you set, checked against your bags after every cast.
- **Every mana gem you know,** lowest to highest, and you choose which.
- **Buffs that always land on you.** Arcane Intellect plus Mage, Ice or Frost Armor at your best rank, even with a friendly target selected. Arcane Brilliance in a group once learned.
- **Handles running out of mana** with Evocation, or by drinking and pausing so you don't stand up by accident.
- **Setup guide, options window and minimap button.** One-click recommended settings, everything switchable off, saved per character.
- **Never in combat.** It stops, closes its windows and returns the wheel the moment a fight starts.

| Setting | Default |
|---|---|
| Water / Food | 30 each, best rank |
| Mana gems | All you know |
| Buffs | Arcane Intellect + Mage Armor, recast under 3 minutes left |
| Evocation | Used everywhere when out of mana |
| Final drink | On |
| Key | Mouse wheel down |

## Install

1. Download the zip from [Releases](https://github.com/ASEIcode/AutoConjure/releases/latest) or CurseForge.
2. Delete any old `AutoConjure` folder, then unzip so you have
   `World of Warcraft\_forever_\Interface\AddOns\AutoConjure\AutoConjure.toc`.
3. At the character screen, click AddOns and make sure AutoConjure is ticked.

Full instructions and every command are in [docs/USER_GUIDE.md](docs/USER_GUIDE.md), or type `/conjure help` in game.

## How this was built

AutoConjure was built in a **Claude project using [Claude Code](https://claude.com/claude-code)**, Anthropic's AI coding agent. The Lua code was written by Claude.

**My role (ASEIcode):**
- **Found the problem:** conjuring as a mage is a slow, repetitive ritual of clicks, drinking and counting stacks.
- **Defined the requirements and every feature**, from the first version to the setup guide, group buffs and minimap button.
- **Made the design and UX decisions:** quiet by default, every feature switchable off, resizable windows, self-guided steps with clickable prompts, and the options window layout.
- **Tested every build in game** on WoW Forever, where the addon API differs from Classic in ways no documentation covered.
- **Diagnosed and reported bugs**, including a keybind lock-up that broke the Escape menu, buffs landing on NPCs, a setup screen that thought it was finished, and food quietly resetting to 20.
- **Managed the releases**, the changelog and the CurseForge launch.

The full story, with a version timeline and debugging case studies, is in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

## Repository layout

| Path | What it is |
|---|---|
| `AutoConjure.toc`, `*.lua` | The addon itself (installed as the `AutoConjure` folder) |
| `CHANGELOG.md` | Every version from 1.0 |
| `docs/USER_GUIDE.md` | Full user guide and every command |
| `docs/DEVELOPMENT.md` | How it was built: timeline and debugging case studies |
| `assets/` | Logo |

## Roadmap

- **Eat and drink buttons:** two on-screen buttons showing your conjured food and water with a count. Movable, resizable, hideable.
- **Questing and dungeon/raid profiles:** separate settings for open world and group content, switched in one click.
- **Food for friends:** target a party member, conjure the right rank and amount for them, whisper them when it's ready, and fill the trade window.

## Bugs and ideas

Please open an [issue](https://github.com/ASEIcode/AutoConjure/issues). Type `/conjure report` in game to get a copyable report to paste in.

## License

[MIT](LICENSE) © 2026 ASEIcode
