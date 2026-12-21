# Step 2, first look: player, target, castbar

**Goal:** the smallest part of step 2 that settles the open points in the game: player card, target card, the player's castbar and a test page for the bars. No options yet.

**Spec:** `../specs/2026-12-20-tonalui-unit-frames-design.md`, "Order of work" step 1. Conflict handling is pulled forward, because the HUD must not fight another suite.

## Constraints

- Interface 16001, Lua 5.1. Values that may be hidden are never compared, calculated with or used as a key.
- Nothing protected is created, moved, sized or scaled in combat.
- oUF stays unchanged apart from what KkthnxUI changed. Our look lives in `HUD/`.

## Differences from the design

- Low health uses a red layer whose alpha the game sets through a numeric curve, not a color curve. KkthnxUI does this on Forever already, and it also works on hidden class colors. The track keeps the normal color.
- The castbar shows the time left, not "elapsed / total".

## Parts

1. `Libraries/oUF`: core plus health, power, portrait, castbar. License next to it.
2. `HUD/Root.lua`: `T.HUD.Root`, `T.HUD.WhenSafe(fn)` (now, or when combat ends), `T.HUD.Bind(object, fn)` (sizes of protected frames), `T.HUD.On()`.
3. `HUD/Values.lua`: `Values.Hidden(v)`, `Values.Name(label, unit)`, `Values.Health(label, unit, current, percent)`, `Values.Level(label, unit)`, `Values.Color(unit)`, `Values.PowerColor(unit)`.
4. `HUD/Bar.lua`: `T.Bar.New(parent, height, masked)` returns a StatusBar with `SetLook(r, g, b)` and `WatchLow()`.
5. `HUD/Frames/Card.lua`: the shared card, and the spawn of player and target.
6. `HUD/Castbar.lua`: `T.HUD.Castbar(unitFrame)`.
7. `HUD/Conflicts.lua`: finds other suites and asks once per character. `/tonal hud` asks again.
8. `Dev/BarTest.lua`: `/tonal bars`.

## Tests

- Hidden values raise an error when compared, calculated with or joined to text. The frames run through full, low, dead, ghost, offline, tapped and unreadable class.
- Entering combat, then changing UI size: nothing protected is touched until combat ends.
- Conflict: ask, keep, use, ask again, and the other suite gone.
- Cast, channel, failed and interrupted, and a new cast right after a failed one.
