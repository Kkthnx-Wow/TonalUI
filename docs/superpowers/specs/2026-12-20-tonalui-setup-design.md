# TonalUI first-run setup (approved and built 2026-12-20)

TonalUI has no setup today. A new character just gets the defaults, and chat, game settings and scale are left as the game had them. This design adds a short, guided setup that looks and moves like the rest of TonalUI.

## What it is

The setup is a page flow inside **TonalUI's own settings window**, not a second window. It follows Material's onboarding pattern:
- one question per page, with a large headline and one line of explanation
- a live preview wherever a choice changes the look
- a stepper of dots at the bottom
- "Back", "Skip" and a filled "Next" button

Every control is one we already have: swatches, switches, the slider, list items, cards, buttons, the dialog and the snackbar. It needs no new control, so the gallery stays as it is.

While the setup is open, the window hides its list of pages and uses its whole width for the step. When the setup ends, the window becomes the normal settings window again.

## Steps

1. **Welcome.** Pick a theme color from the swatches, and turn dark theme on or off. Both apply at once and recolor the window behind the text. These are the options `theme.seed` / `theme.color` and `theme.dark`, saved as usual.
2. **Size.** The "UI size" slider (`size.scale`), with a small live sample: a unit card and a button. It suggests a size from the screen height, and the player can keep it or change it.
3. **Parts.** One switch per part, each with its icon and one line of text: HUD, action bars, status bar and quick settings, minimap, chat, tooltips, windows, notifications. They are the existing `*.on` options, so nothing new is saved. A part that needs a reload is marked.
4. **Chat.** A card that previews the tabs: General, Log, Whispers, Trade and Loot. It has one switch, "Set up chat windows", and two more: "Class colors on names" and "Time stamps". The chat is only changed when the player presses "Next" with the switch on, and a dialog confirms it first because it replaces their windows. Channels the player joined themselves are kept.
5. **Game settings.** A list of switches, all off by default. Each shows "Already on" when the game already has that setting:
   - auto loot
   - cast on key down
   - full camera distance
   - nameplates for enemies

   They go through the same `cvar` path as the existing game options, so the settings window shows the same values afterwards.
6. **Done.** A short summary of what changed. If anything needs a reload, the button says "Reload now". Otherwise it says "Done".

## Behaviour

- **Opening.** It opens once per character, on the first login with TonalUI, a few seconds after the world appears. It waits while the player is in combat or a cinematic is playing.
- **Saving.** A flag per character in `TonalUIDB.setup`, keyed like profiles by first name and surname (`db.characters` already holds the profile of each character).
- **Skipping.** "Skip", the close button or Escape all mark the setup as done. A snackbar then says "/tonal setup opens it again".
- **Opening again.** With `/tonal setup`, or with a button "Run setup again" on the About page.
- **Combat.**
  - The chat and game-setting steps refuse to apply during combat, with a line saying so.
  - Size changes wait for combat to end, through `HUD.WhenSafe`, as they do today.
  - The flow itself can stay open.
- **Undo.** Every choice is an ordinary option, so it can be changed later on its own page. Chat setup can't be undone, which is why it asks first.
- **Profiles.** Choices are written to the active profile, like any other change.

## Files

- `Settings/Setup.lua`: the flow, its steps and the per-character flag.
- `Chat/Setup.lua`: chat windows, message groups, class colors and time stamps. It guards every message group that this client may not have.
- Changes to the settings window (setup mode), the About page and the slash command.
- Texts in all six languages.
- Tests:
  - opens once, waits for combat
  - skip
  - each step's effect
  - chat setup keeps the player's own channels
  - everything fits in every language and size

## What the game requires (checked)

These points come from the game and from KkthnxUI's experience with it; the flow and look above are ours.
- Forever's combat text setting has a `_v2` name.
- Some message groups are missing on this client.
- Channel names depend on the language, so they are found by their number.
- Resetting the chat brings back the game's font size and window size, so both must be set again afterwards.
- A setting the player changed themselves is never overwritten.

## Open questions for you

1. Should the chat get the five tabs above, or fewer, for example General, Log and Whispers?
2. Should a TonalUI update ever show the setup again, for example only for new steps? The proposal is no: once per character.

## As built

- Answers to the open questions: five tabs; once per character, updates do not show it again.
- The game-setting switches show the game's current value instead of an "Already on" note, and change it at once, like the other game options.
- Files: `Settings/Setup.lua`, `Chat/Setup.lua`, setup mode in `Settings/Window.lua`, `tests/test_setup.lua`; `luajit tests/render.lua out.html setup step=4` draws a step.
