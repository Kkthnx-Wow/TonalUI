# TonalUI step 4: status bar, quick settings, minimap, experience bar

Date: 2026-12-20. Status: approved 2026-12-20. Builds on the three designs before it.

Decisions marked **[Josh]** were made by the project owner. Everything else is a proposal and can be changed.

## Intent

The phone ideas of the suite **[Josh: status bar and quick settings]**, plus the minimap and the experience bar **[Josh]**. After this step the game's menu, clock, minimap border and experience bars are gone from the screen.

Pictures, drawn over the real layout of step 3 with TonalUI's own palette. The map and all values are placeholders:

- `docs/preview/step-4-status-bar-minimap.png`
- `docs/preview/step-4-quick-settings.png`

## Goals

- Time, place, money, bags, durability, friends and latency at a glance.
- The game's menu and the most used switches one click away, also in combat.
- A clean minimap that keeps tracking, mail, the group finder and the buttons of other addons.
- Experience, rested experience, reputation and honor on one card under bar 1.

## Non-goals

- New bag, chat or tooltip windows (step 5), notifications and player buffs (step 6). The game's tooltip is used until then. The game's bags stay in the bottom right corner, without the menu under them.
- Experience of a hunter's pet. It can follow on the pet card.
- An app drawer or navigation bar **[Josh]**.

## Anti-goals

- A panel that does not open in combat.
- Work on every frame for numbers that change once a minute.

## Approaches

| Approach | Gains | Costs |
|---|---|---|
| **A bar along the top, menu inside quick settings (picked)** | Most like a phone. One place for everything, and the bottom right corner becomes free for bags. | Menu windows take one more click, or their key. |
| Same bar, but the menu always visible as a row of icons | No extra click. | 14 more icons on the screen at all times. |
| No bar, texts around the minimap as in KkthnxUI | Compact. | Not the status bar that was asked for, and little room for text. |

For the menu, quick settings holds buttons that press the game's own hidden menu buttons. Opening those windows from addon code instead could be blocked in combat.

The minimap stays the game's own map, put on a card. Addons cannot draw one themselves.

## Status bar

28 dp high along the whole top edge, `surfaceContainer` with the card opacity option. It stays in place and is not part of move mode. Turning it off needs a reload.

| Item | Click | Pointer |
|---|---|---|
| Time and date | Calendar | Realm and local time |
| Place, coordinates | World map | Zone and who controls it |
| Mail, only when there is some | | Who wrote |
| Friends and guild members online | Friends, or guild with the right button | Names |
| Money | Bags | This session, and the money of each character on this realm |
| Free bag slots | Bags | |
| Durability of the worst item | Character | Each damaged item |
| Latency | | Home, world, frames per second |

- Left: time and place. Right: the rest. A click on the empty part at the right, or on the arrow at its end, opens quick settings.
- Durability under 30% and fewer than 3 free slots turn to the `danger` color.
- Every item can be turned off. The order is fixed.
- Where the game gives no coordinates, as in dungeons, they are gone.

## Quick settings

A card of 360 below the right end of the bar. It slides and fades in, and covers the minimap while it is open. It closes with a second click, Escape, or after the pointer has been away for a moment.

- Time, date, and a gear for TonalUI's settings.
- Tiles, which light up when on: dark theme, sound, music, do not disturb, auto loot, lock the bars.
- A slider for the volume.
- The game's menu: the buttons the character has, in the game's order. One that the game locks is dimmed, and one it wants to point out gets a dot.
- Move frames and Bind keys.

In combat everything opens and works, apart from what the game itself blocks. Those parts are dimmed until the fight ends.

## Minimap

A card with corners of 20 at the top right, 8 below the status bar. The map is 200, adjustable from 140 to 280, and can be moved like every other part.

- Shape: rounded square, or circle. The square shows more of the map.
- The wheel zooms. A click pings, as in the game.
- Bottom left: tracking, with the game's own menu. Bottom right: the buttons of other addons, collected on a small card that opens with a click. When there are none, the icon is gone.
- The group finder's eye sits in the top left corner while waiting in a queue.
- Zone, clock, calendar, mail and day badge leave the map, because the status bar has them.
- The quest tracker starts below the map, at every UI size. The game's buffs move down by the height of the status bar.
- What the player moved in Edit Mode stays where it is.

## Experience bar

A card of 16 under bar 1 and as wide as it, 4 above the edge. This fills the room that step 3 left, so nothing above it moves.

- Experience as a Material progress bar, rested experience as a lighter part after it.
- With a watched reputation, or honor in a battleground, a second bar in the same card. The card grows by 12, and the action bars rise with it. At most two, chosen in the same order as the game does.
- Reputation uses the colors of standing that the game's own bar has, matched to the theme.
- The pointer shows numbers: current, needed, percent, rested, and how far to the next level. An option keeps a short text on the bar.
- At the highest level without a reputation the card is gone.
- A click opens the character's reputation list.
- It can be moved. Then it keeps its own width.

## Settings

- New page "Status bar": on or off, each item, 24 hours or 12, realm or local time.
- New page "Minimap": on or off, size, shape, addon buttons, coordinates on the map.
- Page "Action bars" gets "Experience": on or off, text on the bar.

## Structure

```
Shell/StatusBar.lua      the bar and its layout
Shell/Items.lua          what each item shows
Shell/QuickSettings.lua  the panel and its tiles
Shell/Menu.lua           the game's menu in the panel
Shell/Minimap.lua        the card, the map, its corners
Shell/Tray.lua           buttons of other addons
Shell/Experience.lua     experience, reputation, honor
Settings/Pages/StatusBar.lua, Settings/Pages/Minimap.lua
```

Items change on the game's events. Only the clock, latency and coordinates ask regularly, and only while they show.

With KkthnxUI or ElvUI running, all of this stays off like the rest of the HUD.

## Order of work

1. Experience bar and status bar.
2. Minimap and addon buttons.
3. Quick settings with the menu. The game's menu is only hidden once this works.
4. Settings pages, translations, separate review.

## To settle in the game

1. Opening quick settings and menu windows during a fight, without blocked actions.
2. The minimap on our card: pings, tracking, quest areas, and inside buildings.
3. Edit Mode opens without errors while the game's minimap frame is empty.
4. Addon buttons that move themselves back.
5. Whether addons may set "do not disturb". If not, that tile is left out.
6. Durability of worn items. Blizzard's code on this client does not show the function for it, only the event. Without it the item is left out.

## Tests and done

- Offline: experience with and without rested, at the highest level, with reputation and in a battleground. Every menu button locked and free. Default places without overlap at 80% to 140% on 1080p, 1440p and 4K.
- Offline: texts in all languages fit the status bar on a 1280 wide screen. Items give way from the middle outwards.
- In the game: the list above and one dungeon, without Lua errors.
