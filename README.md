# Loot Roll Tweaks

Move the default Need / Greed windows, and list who rolled Need or Greed, their numbers, and who won, under each window.

Target client: World of Warcraft **Forever**, release client (`_forever_`, `## Interface: 16001`). The old Forever beta (`_classic_beta_`) uses the same TOC and game type.

## Features

- Turn **Lock position** off to drag the stack and the You Won toast. Sample rolls and a sample toast show where they will sit. Type **X** and **Y** on a mover or in settings for pixel placement. Right-click a mover to lock. Scale is in settings.
- A list under each open window names who Need / Greed / Passed, their roll, and who won. Names use class colors. Forever two-part names stay intact. After you click, the window stays until the roll finishes, then a few more seconds (**Keep window after roll**, default 5).
- `/lrt test` shows sample lists and a You Won toast so you can place both without waiting for a drop.
- One minimap launcher, via LibDBIcon when present, otherwise a built-in button. On by default. The addon compartment and `/lrt` open settings.
- Disable **Need** and **LootRollMover**. This addon does both jobs; those two fight over the same frames.

## Commands

| Command | Effect |
| --- | --- |
| `/lrt`, `/lootroll` | Open the settings panel |
| `/lrt unlock` | Toggle the drag area. Right-click the area to lock. |
| `/lrt reset` | Restore both default spots |
| `/lrt defaults` | Restore every setting, including both spots |
| `/lrt test` | Unlock and show sample rolls and a You Won toast |
| `/lrt help` | List these commands |

## Files

Loaded in TOC order; modules communicate only through the shared `ns` table.

| File | Concern |
| --- | --- |
| `Secrets.lua` | Secret-value guards, chat |
| `Database.lua` | SavedVariables defaults, migrations, validation |
| `Layout.lua` | Handles, scale, GroupLootFrame and You Won toast placement |
| `Rolls.lua` | Loot history, names, row sort |
| `List.lua` | Lists hung under each roll window |
| `MinimapButton.lua` | LibDBIcon launcher or built-in button, addon compartment |
| `Events.lua` | Event frame |
| `Profile.lua` | Settings export and import as a string |
| `Options.lua` | Settings panel, slash commands |

## Development

The repository lives outside the game folder; the AddOns entry is a
directory junction to it:

```
mklink /J "C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\LootRollTweaks" "E:\Development\Joipov\LootRollTweaks"
```

The same link works under `_classic_beta_` if the old beta client is still installed.

Static checks (no game client needed):

```
luacheck .            # .luacheckrc: Lua 5.1, explicit WoW globals
luajit tests/run.lua  # or: lua5.1 tests/run.lua
```

LuaLS uses `.luarc.json` and Ketho's WoW API annotations. The repo-local
`.annotations/` folder declares the Forever secret-value helpers those
annotations lack.

`assets/` is release media for CurseForge and Wago (screenshots, and a logo
when one exists). The game does not load it, and it is not part of the addon
zip. Do not delete it during cleanup.

Local zip, with the addon folder at the root, written to `.release/`:

```
powershell -File package.ps1
```

Releases: push an annotated tag (`git tag -a 1.0.0 -m "1.0.0"`). The
`Package and release` workflow runs BigWigsMods/packager, which reads the game
version from the TOC and the manual changelog from `CHANGELOG.md`.
