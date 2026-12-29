# TonalUI

![TonalUI in the game](docs/images/hud.jpg)

TonalUI replaces the whole interface of World of Warcraft Forever with rounded cards, readable text and one matching set of colors. You pick a color, or let your class pick it, and every bar, window and button is painted from it. There's a dark and a grey theme. The chat and the game's own windows stay dark in both.

![The appearance page of the settings](docs/images/settings.jpg)

It only runs on WoW Forever (interface 16001). Retail and Classic Era aren't supported.

## What it changes

### Your screen in a fight

Player, target, focus, pet and boss cards show health, power, auras and casts. Rogues and druids get combo points on their own card and under the target's nameplate. Shamans see each totem above their card with the time it has left, and druids see their mana while in a form.

Nameplates show your debuffs, crowd control, casts and who they're aimed at, buffs you can remove, and a sign on enemies one of your quests needs. In a group they're colored by threat.

### Party and raid

A card is outlined in the color of a debuff *you* can remove, so you see at a glance who to dispel. Your heals over time sit on its lower edge, big defensives show on the card, and members out of range fade.

![Party and raid cards](docs/images/group.jpg)

*Party and raid cards with a sample group. Blue marks a debuff you can remove, red marks who has the enemy's attention.*

### Bars, map and status bar

There are up to eight action bars, each with its own size, shape and rule for when it shows. `/tonal bind` sets keys by pointing at a button. A status bar along the top holds the time, place, gold, durability, free bag slots, latency and more. Its right end opens quick settings and your notifications. The buttons other addons put around the minimap move onto one small card. While you fly, a card counts down to the landing. It needs one flight on a route to learn its time.

![Quick settings and notifications](docs/images/quick-settings.jpg)

### The game's own windows

Character, bags, bank, spellbook, talents, professions, quest log, map, mail, merchant, auction house, guild, group finder, loot and many more work as before and get the same look. So does Questie's tracker, if you use Questie. Each window has its own switch.

![Character window and bags](docs/images/windows.jpg)

### With a controller

The game's controller buttons, hints and wheels get the same look, and the chat, map, status bar and quest list make room for them. You walk through TonalUI's own windows with the d-pad.

## Install

1. Download the zip from [CurseForge](https://www.curseforge.com/wow/addons/tonalui).
2. Put the `TonalUI` folder into `World of Warcraft\_forever_\Interface\AddOns`.
3. Start the game. The first time, a short setup asks for color, size, chat and which parts you want.

TonalUI covers the same ground as other full interfaces, so turn those off first. If you'd rather keep another addon for one part, say your bags or nameplates, turn that part off in TonalUI.

### Pictures for what addons may not change

Addons may not change speech bubbles in dungeons and raids or the tooltips of your buffs, and they do not run at all on the login screen. For those there are pictures in our look that replace the game's own. Get the folder `Extras` from this repository, as the addon's download does not have it, and double-click `Install pictures.bat` in it. It asks which set you want, copies it, and can take everything out again. Then close the game completely and start it again.

By hand, copy a folder from this table into `_forever_`, where the game already has a folder `Interface`:

| Copy | What changes |
|---|---|
| `Extras/Interface` | Speech bubbles (`ChatBubble...`), and the game's tooltips and small boxes (`UIFrameTooltip...`), all in `Interface/Tooltips` |
| `Extras/Login/Interface` | Login screen: buttons, boxes for name and password, check boxes and messages. Character screen: buttons, the bar at the top, the list of your characters with our signs of both factions, and the box with news. The window with the realms. A new character: panels, flags, icons and lists |

The game uses the login pictures in the world too: its big red buttons, check boxes, scroll bars, dropdown lists, tabs, message windows and yellow signs (arrows, ticks, turning and zooming) change wherever no addon draws its own. The moving background, the logos and the list of accounts stay as they are.

Our class icons on the screen for a new character need one more step, because the game keeps them in one picture with Blizzard's portraits. With Python and Pillow installed, run `python Tools/make-class-icons.py`. It reads the picture from your own game and puts our icons in, then `Install pictures.bat` copies it with the rest. Do it again after a patch that adds races, and do not share the result.

To go back, choose 4 in `Install pictures.bat`, or delete the files you copied, and restart the game.

## Commands

| Command | What it does |
|---|---|
| `/tonal` | Opens the settings |
| `/tonal setup` | Runs the setup again |
| `/tonal move` | Moves the parts of the screen, with a grid to line them up |
| `/tonal bind` | Sets keys by pointing at a button |
| `/tonal hud` | Asks again which unit frames to use when another addon has its own |
| `/tonal items` | Looks up what your characters own, and where |
| `/tonal inventory` | Tells whether the one-window inventory is on, `on` and `off` change it |
| `/tonal messages` | Opens your whispers as conversations, once that's turned on |

The conversations window and the one-window inventory are off until you turn them on. The same goes for the helpers that sell gray items, repair your gear, accept and hand in quests, and accept invitations, summons and resurrections.

## Languages

English, German, French, Russian, Korean, Simplified Chinese and Traditional Chinese.

## If something breaks

Open an [issue](https://github.com/Kkthnx-Wow/TonalUI/issues) with the version from the About page, what you were doing, and the error text if there was one. Say whether it still happens with only TonalUI on.

Parts of the game are guarded and no addon can restyle them: the shop, private auras and pings, for example.

## Support

TonalUI is free. If you'd like to help it along, you can leave a tip on [Ko-fi](https://ko-fi.com/kkthnx), [Buy Me a Coffee](https://buymeacoffee.com/kkthnx) or [PayPal](https://www.paypal.com/paypalme/kkthnxtv). For questions and news, join the [Discord](https://discord.gg/Rc9wcK9cAB).

## Credits and license

Written by Josh "Kkthnx" Russell. All rights reserved, see [LICENSE.txt](LICENSE.txt).

The unit cards are built on [oUF](https://github.com/oUF-wow/oUF). Roboto, Material Symbols, Noto Color Emoji and the color math of material-color-utilities come from Google under open licenses. [Media/Licenses](Media/Licenses/README.txt) has the full texts and what was changed.
