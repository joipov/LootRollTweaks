# Changelog

## 1.0.15

Profile strings are read as data, and reset restores the positions.

### Fixed

- Importing a profile string only reads data now. Before, a pasted string ran as Lua code.
- X and Y boxes in settings always change their own setting. Blizzard reuses settings rows between addons, so a box could write to another row's setting.
- The X and Y numbers follow the mover while you drag it.
- **Reset settings** and `/lrt defaults` also restore both positions after you dragged them.
- Turning the addon off gives Blizzard's loot windows their normal size back.

### Changed

- Less work while rolls are running.

## 1.0.14

Maintenance release. Nothing changes in play.

### Changed

- The release build uses the current GitHub checkout action.

## 1.0.13

Maintenance release. Nothing changes in play.

### Removed

- Internal helpers that nothing called.

## 1.0.12

Item tooltips stay open while rolls are running.

### Fixed

- Layout updates no longer close tooltips that belong to other parts of the UI.
- The leftover name bars stay shown between updates, so their tooltips no longer flicker away.

## 1.0.11

The X and Y settings rows no longer break the Blizzard settings list.

### Fixed

- Pixel offset rows create the settings callback handles Blizzard expects, so opening settings no longer errors.

## 1.0.10

Settings can be restored to defaults without touching the position-only reset.

### Added

- **Reset settings** in the panel, and `/lrt defaults`. `/lrt reset` still restores only the two default spots.

## 1.0.9

The You Won toast has its own mover, separate from the Need / Greed stack.

### Added

- A second drag area for the You Won toast. Unlock position shows both movers. **Won X** and **Won Y** are in settings and on that mover. `/lrt test` places a sample toast on it.

## 1.0.8

Right-click closes the leftover name bar, same as the X.

### Added

- Right-click the name bar or the list under it to close a stuck window.

## 1.0.7

The extra empty item window is gone. After you click, a thin name bar keeps the list, with an X if it sticks around.

### Fixed

- Clicking Need or Greed no longer orphans the drop, so loot history on the other multibox window can still close it.
- A second blank item window is not drawn on top of the real Need / Greed frame.
- Rolls close when the timer ends even if the other account never gets a winner.

### Added

- **X** on the name bar after you click, to close a stuck window yourself.

## 1.0.6

Settings and the roll window position can be copied as a string and pasted on another character or computer.

### Added

- **Export profile** and **Import profile** in settings. Import reloads the UI.

## 1.0.5

Settings no longer indent Lock, X, Y, and the rest under the minimap button.

### Changed

- Feature rows grey out when the addon is off. They stay full-width. The minimap button is last and stays clickable.

## 1.0.4

After you click Need, Greed, or Pass, the window stays until the roll finishes, then five more seconds. That delay is in settings.

### Added

- **Keep window after roll**: seconds the window stays once a winner is known. Default 5. 0 hides it as soon as the roll finishes.

## 1.0.3

Players who have not clicked yet stay waiting. They are not listed as Greed.

### Fixed

- Forever's loot history uses **NoRoll** for a player who has not picked. That state was treated as Greed.

## 1.0.2

The roll stack can be placed by typing X and Y, on the unlocked mover and in settings.

### Added

- **X** and **Y** pixel offsets in settings, and the same boxes on the unlocked mover. Dragging updates them. Values are whole pixels.

## 1.0.1

The drag area matches Incoming Text: dark fill, edge bars, and right-click to lock.

### Changed

- **Lock position** off shows the same dark mover as the other Joipov addons. Hover says drag and right-click to lock. Right-click locks and ticks the settings checkbox. Sample rolls fill the area until a real window is up.

## 1.0.0

First release: move the Need / Greed windows and list who rolled under each one.

### Added

- Draggable, scalable group-loot stack. Lock position is on by default.
- Live roll lists from Forever loot history: Need / Greed / Pass, roll numbers, winner.
- `/lrt test` sample lists, minimap button, addon compartment, and settings.
- Login warning if Need or LootRollMover is still enabled.
- On first run, copies LootRollMover's saved loot-window position when that save is present.
