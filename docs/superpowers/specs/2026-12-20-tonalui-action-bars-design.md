# TonalUI step 3: action bars

Date: 2026-12-20. Status: approved 2026-12-20. Builds on the foundation and unit frames designs of 2026-12-19 and 2026-12-20.

Decisions marked **[Josh]** were made by the project owner. Everything else is a proposal and can be changed.

## Intent

The player's spells on Material cards, where WoW players expect them **[Josh: familiar layout]**. Keys, spells and places on the bars stay exactly as they are in the game: TonalUI shows the same slots.

Pictures, drawn over the real step 2 layout with TonalUI's own palette:

- `docs/preview/step-3-bars.png`: default places at 1080p
- `docs/preview/step-3-button-states.png`: every state of a button, dark and light

Spell icons in them are placeholders.

## Goals

- Bars 1 to 8, pet bar, stance bar, the shaman's totem bar and the button to leave a vehicle.
- Casting, paging and dragging work in combat.
- Binding a key by hovering over a button and pressing the key.
- Every bar can be moved, resized, rearranged, faded or turned off.

## Non-goals

- A new look for the game's menu, bags and experience bar. Steps 4 and 5 replace them.
- Bars for controllers. With the game's gamepad interface on, TonalUI's bars stay off and the game's own are used.
- A bar for hunter aspects, a quest item button, swing timers, swapping in new spell ranks, cast effects on buttons. Any of them can follow later.
- Support for button skin addons.

## Anti-goals

- A key that does nothing in combat.
- "Interface action failed because of an AddOn."

## Approaches

| Approach | Gains | Costs |
|---|---|---|
| **LibActionButtonKit from KkthnxUI, with TonalUI's look on top (picked)** | Josh's own library, written for this client. Its documentation lists casting, paging, range, cooldowns and dragging as tested in the game. Hidden cooldowns go straight to the game's widgets. It brings no look of its own. | About 2,300 lines plus two small public libraries. Flyouts are not tested in the game yet. |
| Restyle the game's own bars | Least code. | The game's Edit Mode moves them back, and changing them can block actions in combat. |
| LibActionButton by another author | Known from many addons. | Other people's code to adapt for this client, when a tested one is at hand. |

The library is copied unchanged, with LibStub and CallbackHandler. KkthnxUI's bar module is only read for what it learned about the game; the bars themselves are written new.

The pet, stance and totem buttons stay the game's own buttons, placed on TonalUI's cards. The game drives them, and only their look changes. Their size, order and rows come from the game's Edit Mode, also in combat. The cards stand 2 around the buttons, because the game leaves 4 between its bars.

## Layout

Sizes in dp. Each bar is a `surfaceContainer` card with corners of 12, 4 of padding and 4 between buttons, using the card opacity option that already exists.

| Bar | Default | Buttons |
|---|---|---|
| 1 | Bottom middle, 24 above the edge | 12 of 36. Pages with stances, forms, stealth, vehicles and possession. |
| 2, 3 | Stacked on bar 1, 4 apart | 12 of 36 |
| 4, 5 | Right edge, upright | 12 of 36 |
| 6, 7, 8 | Off. When switched on, next to bars 4 and 5 | 12 of 36 |
| Stance, pet, possession, totems | Left of bar 1, on each other in this order from below | 30 of the game's units. Only when the character has them. |
| Leave vehicle | Above bar 3, at its right end | 32 of the game's units. Only in a vehicle or on a flight path, if the game allows it. |

- The 24 at the bottom leave room for the game's experience bar until step 4. The stack moves up when the bars of the game are higher, for example with a reputation bar.
- On Forever the game puts its menu and bags in the bottom middle. TonalUI moves them to the bottom right corner, with their own look, until steps 4 and 5: the bags above the menu, because side by side they could reach the bars at a large UI scale. What the player moved in Edit Mode stays where it is.
- At a UI size over about 115% on a 1080p screen, the player castbar no longer fits between the cards and the bars. Its default place then moves up between them, as far as it needs. A place the player chose is never changed.

- The quest tracker moves aside for the upright bars. At 115% and more on a 1080p screen, a long list of quests can reach the card of the target's target.

## The button

36 x 36 with the same corner shape as aura and cast icons, 5.6 here. The key is at the top right, the count at the bottom right. Macro names are off by default.

| State | Look |
|---|---|
| Pointer, pressed | Material's white layer, 10% and 24%, stronger than on cards because it lies on a picture |
| In use: stance, next attack, auto attack | 2 ring in `primary` |
| Highlighted by the game (proc) | 3 ring in `tertiary` with a soft glow. It breathes slowly, and is still with Reduce motion. |
| Cooldown | The icon comes back clockwise, the waiting part is darkened, with the seconds in the middle |
| Charges | The same, lighter, without number. The count shows the charges. |
| Too far | Red icon |
| Not enough power | Blue icon |
| Not usable | Dark icon |
| Empty | A plain tile, or nothing if that option is off. Always shown while dragging a spell. |

Rings always use the bright tone of the dark theme, because they lie on a picture and not on a card.

While the game hides cooldowns, the game draws the sweep and the number itself. TonalUI never reads them.

## Keys

The game's key bindings stay in charge: every key set for "Action Bar 2 Button 3" in the game works on the same button here. Nothing has to be set up again, and turning TonalUI off loses nothing.

`/tonal bind`, or "Bind keys" on the new page, opens bind mode:

- Every button shows its key. Hover over one and press a key, a mouse button or the wheel.
- Delete, or a click with the right button, clears the keys. Escape closes the mode without saving. When there are changes it takes a second press, and the toolbar says so. A new key replaces the first one, a second key stays, as in the game.
- The pet and stance buttons on the screen are part of it. Totem buttons are not: the game has no bindings for them.
- A toolbar like the one in move mode has Save and Cancel, and a line that says what the last key did, for example that it was taken from another button.
- Combat ends the mode and saves what was bound.

## Showing and hiding

Per bar: always, when the pointer is over it, or in combat. Fading uses the same springs as everything else. A faded bar still casts, and the pointer brings it back in every mode, so that nobody clicks on something unseen. All bars show while a spell is dragged. Bars 2 to 8 step aside in a vehicle or during possession, as in the game.

## Settings

A page "Action bars", after "Castbars":

- **Bars:** one row of chips picks the bar. Below it: on or off (not for bar 1, which forms and vehicles need), buttons (1 to 12), buttons per row, button size (24 to 48), when to show.
- **Buttons:** key texts, macro names, counts, empty slots, seconds on cooldowns.
- **Keys:** Bind keys. Also the game's own options to cast on key press and to lock the bars.

The two options of the game live in the game, not in a profile. A button that is left out keeps its key, because the game's hidden button would cast from a page that no longer turns.

Changes show at once, or when combat ends. Turning a bar on or off needs no reload, because all game bars are replaced together. One switch at the top gives all bars back to the game, with a reload.

## Together with other addons

KkthnxUI and ElvUI are already handled for the whole HUD. If a pure bar addon such as Bartender4 or Dominos is running, only TonalUI's bars stay off, and the Action bars page says why. No extra dialog.

## Structure

```
Libraries/LibStub, CallbackHandler-1.0, LibActionButtonKit-1.0
Bars/Button.lua      the look of a button, all kinds
Bars/Bars.lua        bars 1 to 8: layout, paging, showing
Bars/Extra.lua       pet, stance, totem, leave vehicle
Bars/Blizzard.lua    putting the game's bars away, its menu and bags in the corner
Bars/Bind.lua        bind mode
Settings/Pages/Bars.lua
```

Bars use `HUD.Part`, `HUD.Movable` and `HUD.Bind` like every other part, so move mode and waiting for combat work without new code.

## Order of work

1. Libraries, the game's bars away, bars 1 to 3 with their look and keys. **Worth a look in the game**, because everything else stands on it.
2. Bars 4 to 8, showing and hiding, menu and bags.
3. Pet, stance, totems, leave vehicle.
4. Bind mode.
5. Settings page, translations, reviews.

## To settle in the game

1. Keys and clicks cast in combat, also after changing form, stance or stealth.
2. A spell dragged on and off a bar, in and out of combat.
3. The mask on a cooldown sweep. It already works on aura icons.
4. Moving the game's menu and bags without Edit Mode pulling them back.
5. Edit Mode opens without errors while the game's bars are away.
6. Flyouts, with a character that has one.

## Tests and done

- Offline: the fake client learns slots, pages, bindings, cooldowns that may be hidden, range and usability. Every state, every page, every class with stances.
- Offline: default places do not overlap each other or the step 2 cards, at 80%, 100% and 115% on 1080p, 1440p and 4K. At 140% on 1080p a second row of target buffs may touch bar 3.
- Offline: bindings are put back exactly on Cancel.
- Speed: no script per frame while nothing animates, and a page change touches only bar 1.
- In the game: the list above, plus one dungeon, without Lua errors or blocked actions.
