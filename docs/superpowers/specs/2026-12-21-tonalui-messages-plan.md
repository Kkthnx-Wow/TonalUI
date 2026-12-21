# TonalUI Messages: plan (not built)

Whispers as conversations, like a phone's messaging app: a window with a list of conversations and one open chat, an unread badge in the status bar, a notification when a message arrives, a click on either opens the chat to reply. The logic comes from the user's own addon Missive (`AddOns/Missive`), which is allowed as a source because it is the user's code. Its four looks stay behind; TonalUI draws everything with its own controls.

Nothing here is built or tried in the game.

## What comes from Missive

Ported as logic, renamed into `T.` and `T.Listen`/`T.Fire`, with Missive's tests carried over where they exist:

| Missive | TonalUI | What it does |
|---|---|---|
| `Core/Identity.lua` | `Messages/Identity.lua` | Keys: `c:` + full name folded to lower case, `b:` + BattleTag. Secret values are tested before any compare or save. No realm (Forever has none). |
| `Core/History.lua` | `Messages/History.lua` | Per character, 500 messages per chat, 10,000 in all, oldest of unpinned chats go first, broken data set aside and never wiped. |
| `Core/Incoming.lua`, `Core/Lock.lua` | `Messages/Incoming.lua` | The four whisper events, "player not found", Battle.net offline; GM whispers left to the game. While chat is locked (`C_ChatInfo.InChatMessagingLockdown`, restricted actions) whispers are queued by line and read back afterwards. |
| `Core/Sending.lua` | `Messages/Sending.lua` | 255 bytes, no splitting, nothing while locked; stored when the game echoes it back. |
| `Core/Notify.lua` | through `Shell/Notify.lua` | Sound only when the game's own whisper sound does not play; `FlashClientIcon`. |
| `Core/Rows.lua`, `Labels.lua`, `Links.lua` | `Messages/Rows.lua` | Grouping by 5 minutes, day labels, item and quest links that can be clicked in combat (`ItemRefSetHyperlink`). |
| `Core/Contacts.lua` | `Messages/Contacts.lua` | Friends, Battle.net friends and guild for "new message" and for class colors. |
| `Core/ReplyKey.lua` | later | Borrowing the game's Reply key is the most delicate part; it comes after the rest works. |

Missive's own rules come along: never call `SetLastTellTarget`, `OpenChat`, `ReplyTell` or `SetChatFocusOverride`, never write into the game's chat frames, never save a secret value, Battle.net and character chats stay apart.

## What TonalUI draws (baseline Material 3)

- **Window:** our own card under `T.Size.Root`, two panes. List of conversations as list items (`Controls.ListItem`: class icon as the leading picture, name, last line, time, unread badge). The open chat: a small top app bar with name and close, message bubbles (sent in `primaryContainer`, received in `surfaceContainerHigh`, radius 16, a group of bubbles from one person shares corners like a phone), day labels, and a text field at the bottom with a send icon button. Narrow: one pane at a time with a back button.
- **Status bar:** a new item in `Shell/Items.lua`: a chat icon with a badge holding the unread count (Material badge: `error`, 16 high). Click opens the newest unread chat.
- **Notification:** the toast of `Shell/Notify.lua` with the sender's name, class icon and the first line; a click opens that chat, held back in combat unless a setting allows it (as Missive does).
- **Lock:** while chat is locked the field says so and keeps the draft.
- Slash `/tonal messages`, a key binding to open it, and "Message" in the player right-click menu (`Menu.ModifyMenu`, as Missive does).

## Whispers out of the chat window: the hard part

You asked for a choice to keep whispers out of the chat once Messages works. Blizzard's code shows why the simple way is wrong (`Blizzard_ChatFrameBase/Mainline/ChatFrameOverrides.lua:322-328` and `:691-697`): a message filter that hides a whisper makes the chat frame stop before it remembers who whispered last and before it plays the whisper sound. Then `/r` and the Reply key go to the wrong person. Missive avoids filters for that reason.

The way that keeps both: the whisper groups are taken off the visible chat windows and kept on one chat window of the game that stays hidden. A hidden frame still gets its events, so the game still remembers the last whisper and plays its sound. This changes the player's chat window setup, so:
- it is a setting, off by default, and turning it off puts the groups back where they were;
- the chat tab list (`Chat/Tabs`) must not show that window;
- it needs proof in the game before it ships: `/r` after a hidden whisper, the sound, Battle.net whispers, and that it survives a reload.

If that fails in the game, the fallback is a softer option: whispers stay in chat, shown dimmed and short.

## Order of work

1. Logic: Identity, History, Incoming with the lock, Sending, with offline tests (`tests/fake_messages.lua`: whisper events, secret names, lock on and off).
2. Window: list and chat, the text field, links.
3. Status bar badge and the notification.
4. "Whispers out of chat" with the hidden window, then the in-game proof.
5. Reply key, contacts, the player menu.

## Decisions

- 2026-12-21: Messages replaces Missive. The player turns Missive off once Messages works. Until then, Messages stands down while Missive is loaded (`C_AddOns.IsAddOnLoaded("Missive")`), so the two never both store and notify; the settings page says why.

## Questions for you

1. Import Missive's saved history into TonalUI once, so old conversations are not lost?
2. Messages on by default for new installs, or off until turned on like the inventory?
