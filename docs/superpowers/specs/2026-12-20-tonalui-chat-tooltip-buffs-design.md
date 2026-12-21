# TonalUI step 5: chat, tooltip, buffs and debuffs

Date: 2026-12-20. Status: approved 2026-12-20. Builds on the four designs before it.

Decisions marked **[Josh]** were made by the project owner. Everything else is a proposal and can be changed.

## Intent

Chat, the tooltip, and the player's buffs and debuffs by the minimap **[Josh]**. Buffs move up from step 6, bags move back to the step after this one.

Pictures, drawn over the real layout with placeholder icons and texts:

- `docs/preview/step-5-chat-tooltip-buffs.png`
- `docs/preview/step-5-details.png`

## Non-goals

- Bags (next step), nameplates, notifications, chat bubbles.
- Shorter channel names and filters against spam. Both mean changing messages on their way into the chat.
- Item level of other players in the tooltip. It needs inspecting and can follow later.

## Approaches

| Part | Picked | Others |
|---|---|---|
| Chat | The game's own chat windows in our look. Commands, links, whisper windows and the combat log keep working. | A chat window of our own: the game hides messages from addons during boss fights, so it would be empty then. |
| Tooltip | The game's tooltip on our card. | A tooltip of our own: other addons write into the game's one and would be missing. |
| Buffs | The game's container for addons, as on the unit cards. Works in combat. | Reading buffs ourselves: refused in combat. Restyling the game's buff frame: its code reads hidden values and could break. |

## Buffs and debuffs

Left of the minimap, level with its top edge, growing to the left.

- Icons of 32, 12 in a row, adjustable from 24 to 48 and 6 to 16. Same look as on the cards: time at the bottom, count in the corner, the icon fades as time runs out.
- Temporary weapon enchants come first in the row.
- Debuffs start on a line of their own below the buffs, with the game's color for magic, curse, poison and disease.
- A right click removes a buff or weapon enchant.
- Debuffs that the game hides from addons get a row below, drawn by the game in places we give it. The game's large warning for deadly debuffs stays.
- Buffs and debuffs are two parts in move mode. Without our minimap they start at the right edge.
- The game's own buff frames are hidden only once ours stand. If the game refuses ours, its own stay.

## Chat

A card with corners of 16 at the bottom left, 374 wide and 236 high, so that it fits beside the pet bar. Both sizes are options, and it can be moved.

- Tabs in the Material way: the chosen one in the accent color with a line below it, a dot for unread messages. Too many tabs go into the game's own overflow list.
- With the pointer away the tabs fade. The card stays. An option lets the card fade as well.
- The typing field is a pill above the card and shows while typing, so it never covers a message. Its border has the color of the channel, and at the right it counts the characters left.
- Scrolled back, a round arrow leads to the newest message.
- The copy button opens a window with the text of the chat, to select and copy. Messages the game hides from addons are left out.
- Web addresses can be clicked and open in the same window, ready to copy.
- The three dots open the game's chat menu. Voice channels are in the game's channel window, as before. The game's buttons beside the chat are gone.
- Time stamps and names in class colors are the game's own options, shown on our page.
- Font size: the game's own setting for each window stays.
- Windows that were pulled out of the row get the same card and keep their place.

## Tooltip

A card with corners of 12. The name in medium weight, the rest in the text size of the suite. It stands at the bottom right, left of the upright bars, and can be moved. An option puts it at the pointer.

- Players: name in class color, guild, level with race and class, whom they target. Others: name in the color of their attitude, level with elite or rare.
- Health as a Material bar inside the card. The card grows for it.
- Items: a border in the color of their quality, also on the tooltips for comparing.
- Links clicked in the chat, and the tooltips for comparing, get the same card.
- An option hides tooltips of units in combat.
- Where the game hides a name, its own lines stay as they are.

One limit: tooltips of buffs and debuffs, on the cards and by the minimap, are the game's own protected ones and keep the game's look. Addons cannot reach them.

## Settings

- New page "Chat": on or off, size, fading, time stamps, class colors.
- New page "Tooltip": on or off, place, units in combat, quality border.
- New page "Buffs": on or off, size and number in a row.

## Structure

```
Shell/Buffs.lua          buffs, enchants, debuffs, hidden debuffs
Chat/Windows.lua         cards, tabs, scrolling
Chat/Input.lua           the typing field
Chat/Copy.lua            the copy window and web addresses
Tooltip/Card.lua         the look and the place
Tooltip/Unit.lua         what it says about units, health
Settings/Pages/Chat.lua, Tooltip.lua, Buffs.lua
```

The look of an icon moves out of `HUD/Auras.lua` into one place that both use.

Rules from the game's code: never write a field into a chat window, a tooltip or their parts. Never replace the function that adds messages. Never open the typing field from our code, because commands like /cast would be blocked afterwards.

With KkthnxUI or ElvUI running, all of this stays off like the rest of the HUD.

## Order of work

1. Buffs and debuffs.
2. Tooltip.
3. Chat.
4. Settings pages, translations, separate review for combat and hidden values.

## To settle in the game

1. Right click on a buff, in and out of combat.
2. Hidden debuffs of a boss in the places we give them.
3. Chat during a boss fight: messages arrive, copying leaves the hidden ones out, commands work after typing.
4. The tooltip of units in a dungeon, where names can be hidden.
5. The size and place of the chat against what Edit Mode has saved for it.

## Tests and done

- Offline: places without overlap at 80% to 140% on 1080p, 1440p and 4K, with both pet bar and stance bar. Hidden names, health and messages cause no error. All languages.
- In the game: the list above and one dungeon, without Lua errors.

## Added while building: class icons, speech bubbles, quest tracker, bag bar

- **Class icons**: nine pictures drawn for TonalUI. An option puts one at the portrait or in its place, on unit and party cards. They carry the color of no theme, because they have to be told apart at 18 pixels.
- **Speech bubbles**: a dark card with a tail, in both themes, because it lies on the world. The game forbids addons to touch bubbles in dungeons, so those keep their look.
- **Quest tracker**: the game's own list with our type, colors and a dark card. It is dressed, not rebuilt: its buttons for quest items must also work in combat, and they only do while no addon writes into the list. Colors that tell how hard a quest is stay.
- **Bag bar**: still needed to change bags, but the status bar opens them. So it shows only under the pointer or while an item is carried, unless the player wants it always or never.
