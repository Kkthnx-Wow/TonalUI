# TonalUI step 6: notifications

Date: 2026-12-20. Status: approved 2026-12-20. Builds on the designs before it.

## Intent

The third idea from a phone **[Josh]**: short cards that tell of something, and a list of what came in. The game's own toasts join the same stack, in our look.

## Kinds

| Kind | From | Urgent |
|---|---|---|
| Whisper, Battle.net whisper | `CHAT_MSG_WHISPER`, `CHAT_MSG_BN_WHISPER` | |
| New mail | `UPDATE_PENDING_MAIL` with `HasNewMail()` | |
| Ready check | `READY_CHECK` | yes |
| Group invite | `PARTY_INVITE_REQUEST` | yes |
| Queue ready | `LFG_PROPOSAL_SHOW` | yes |
| Level up | `PLAYER_LEVEL_UP` | |
| Durability below 30% | the status bar's sum, when it crosses | |
| Bags almost full, full | free slots crossing 3 and 0 | |
| A change waits for combat to end | `SettingChanged` of a HUD option in combat | |

Each kind has its own switch. Names and texts that the game hides while chat is locked are left out: the card says only what happened.

## Cards

- 360 dp wide, corners of 12 (medium), `surfaceContainerHigh`, shadow. A disc of 40 with an icon of 24, title in `titleSmall`, text in `bodyMedium`, up to two lines. Padding 16 at the sides, 12 above and below.
- Top middle, 8 below the status bar, or top right. They slide down and fade in, and move up when one above goes.
- At most three. The rest wait. Each stays 5 seconds (3 to 10), longer while the pointer is on it. A click or the cross closes it.
- In combat only urgent ones show; the rest go straight to the list. With "Do not disturb" none show.

## The game's toasts

Loot won, money, achievements, recipes, dungeon completion and the rest of `AlertFrame`: the game still makes, fills and times them, so their clicks and links keep working. They stand in our stack below our cards, and the common ones get our card behind them. The Battle.net toast stays by the chat.

## List

- Beside quick settings, to its left: a card with the last 20, newest first, each with icon, title, text, age and a cross. "Clear all" at the bottom. Empty: "No notifications".
- While some are unseen, a dot of 6 in the error color sits on the arrow of the status bar. Opening quick settings marks them seen.
- The list is drawn on a frame of its own, so it can change in combat. Its protected frame keeps the pointer inside quick settings, so the panel does not close while the pointer is on the list.

## Settings

New page "Notifications": on (reload), place, how long, the game's toasts in our look (reload), and a switch for each kind.

## Structure

```
Shell/Notify.lua          cards, stack, kinds, list, dot
Shell/Toasts.lua          the game's toasts
Settings/Pages/Notify.lua
```

## Limits from the game's code

- A whisper card does not open the typing field: commands such as /cast would be blocked afterwards.
- Nothing is written into the game's toast frames. Their place is set again after the game's `UpdateAnchors`.
- Quick settings is protected and cannot change size in combat, which is why the list stands beside it.

## To settle in the game

1. Moving the game's toast stack holds after Edit Mode and a loading screen.
2. Loot roll windows in a group.
3. A whisper during a boss fight.
