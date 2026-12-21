# TonalUI: suite direction and step 1 (foundation)

Date: 2026-12-19. Status: draft, waiting for approval.

Decisions marked **[Josh]** were made by the project owner. Everything else is a proposal and can be changed.

## Intent

A new, standalone interface suite for WoW Forever that looks and behaves like Android's Material Design. **[Josh]** It covers data bar, unit frames, castbars, bags, minimap, chat, tooltips, a settings window and the rest of a full suite. **[Josh]**

Layout is a mix: Material components on a familiar WoW layout, plus three ideas from a phone: the status bar, the quick settings panel and notifications. No app drawer and no navigation bar. **[Josh]**

Name: **TonalUI**, used for the folder, the title and the code. **[Josh]**

Assumed reason: a suite with a real design system behind it, distinct from KkthnxUI and not a reskin of it.

## Order of the whole suite

1. Foundation: colors, shapes, text, icons, motion, controls, settings window (this document)
2. Movers, unit frames, castbars
3. Action bars
4. Data bar with quick settings, minimap
5. Chat, tooltip, buffs and debuffs by the minimap
6. Bags, nameplates, notifications, remaining pieces

Each step gets its own design. Step 1 changes nothing on the player's HUD.

## Approaches considered

| Approach | Gains | Costs |
|---|---|---|
| **Standalone addon, new core, selected KkthnxUI libraries (picked)** | Every part is built on Material tokens from the start. Proven oUF and Kit libraries still save work. | The core, settings storage and window are written again. |
| Fork KkthnxUI and restyle it | Fastest route to a full feature list. | Its square borders and own palette run through every module, so the result would be a skin. Two copies of 100+ files to maintain. |
| Theme inside KkthnxUI | One codebase. | It is not the separate suite that was asked for. |

Picked as part of the overall design agreed in conversation.

## Goals of step 1

- One seed color produces every color in the suite, in dark and light.
- A small set of Material controls that all later modules use.
- A working settings window built only from those controls.
- A gallery page that shows every control in every state, for checking the look in the game.

## Non-goals

- Unit frames, bars, movers or any other HUD piece. No Blizzard frame is hidden, moved or reskinned.
- Profile import and export strings. Profiles themselves are in.
- Clients other than Forever (Interface 16001).
- Moving through the window with a controller or the keyboard. Forever has its own controller interface, so this gets its own design later. Every control already draws a focused state, so it can be added without reopening them.

## Anti-goals

- A flat dark skin with a purple accent that is only called Material.
- Blurry corners or text at common resolutions.
- Script time while nothing is moving.

## Constraints

- Lua 5.1, no libraries from outside the game other than embedded ones. No code or art copied from other people's addons.
- "Material" and "Android" are not used in the addon's name, title or logo. Plain descriptions may say "inspired by Material Design".
- Roboto is under OFL 1.1 with no reserved font name. `google/material-design-icons` (source of the Material Symbols fonts) and `material-color-utilities` are under Apache 2.0. Their license texts ship in the package, with a note on what was modified.

## Visual system

### Source of truth

Values come from Google's published source (`material-web` tokens v34, `material-color-utilities`, `material-components-android`). Every token file names its source. A value that could not be confirmed there is marked `unconfirmed` in a comment and checked before the control that uses it is finished. Known gaps: dialog width, menu width, plain tooltip padding, standalone list item, small button.

### Color

- The HCT color math is ported to Lua from `material-color-utilities`.
- Tones follow the 2021 color spec, whose values were confirmed for both modes. Example, light / dark: primary 40 / 80, primaryContainer 90 / 30, surface 98 / 6, surfaceContainer 94 / 12, outline 50 / 60.
- Scheme: Tonal Spot (primary chroma 36, secondary 16, tertiary hue + 60 at 24, neutral 6, neutral variant 8). Seeds with almost no color of their own, such as the white Priest class color, use Neutral (primary chroma 12 in place of 36). Priest therefore gets a soft gray-blue, as the preview shows.
- Seed: the player's class color by default, or a color picked by the player.
- Mode: dark (default) or light. No automatic switching by time of day.
- The palette is calculated at login and when the seed or mode changes, never during play otherwise.
- Meaning colors (class, reaction, power, item quality) are not replaced by the palette. Later steps decide how they sit on it.

### Size

- Material sizes are written in dp. At 100%, 1 dp is `physical screen height / 1080` pixels, so a 32 dp switch is 32 pixels high at 1080p and 64 at 4K.
- A UI size slider multiplies this, 80% to 140%.
- Final sizes and positions snap to whole pixels, and are recalculated on `UI_SCALE_CHANGED` and `DISPLAY_SIZE_CHANGED`.

### Shape and elevation

- Corner sizes: 0, 4, 8, 12, 16, 20, 28, 32, 48 and full.
- Rounded shapes are white textures stretched with the client's nine-slice support (`SetTextureSliceMargins`) and tinted from the palette. Art is made at several sizes so corners stay sharp at 1080p, 1440p and 4K.
- Outlines are separate ring textures of the same shapes.
- Elevation uses the surfaceContainer colors first. Menus and dialogs also get a pre-drawn soft shadow.

### Text and icons

- Fixed-weight Roboto Regular and Medium, cut from the variable font at build time.
- All 15 Material text styles are defined. Letter spacing is left out: Forever's font functions only offer line spacing.
- Korean and Chinese clients use the game's own font, because Roboto does not list those scripts.
- Icons are a reduced Material Symbols Rounded font, one outlined and one filled, holding only the icons in use. Icons therefore scale and tint like text. If the test below fails, the same icons ship as a texture sheet behind the same function.

### Motion

- Movement uses Material's springs (default 0.9 / 700, fast 0.9 / 1400, slow 0.9 / 300). Fades use the critically damped ones (1 / 1600, 1 / 3800, 1 / 800).
- One shared driver advances all springs and stops completely when none is active.
- Press ripple: a circle grows from the cursor, clipped to the control's shape, then fades.
- State layers: hover 8%, focus 10%, pressed 10%. Disabled: container 12%, content 38%.
- A "Reduce motion" option jumps to the end state and replaces the ripple with the plain pressed layer.

## Controls in step 1

Filled, tonal, outlined and text buttons; icon button; switch; slider (current 16 dp track with bar handle); filter chip; outlined text field; search bar; menu (dropdown); list item; card; divider; plain tooltip; dialog; snackbar; scroll area; color picker (hue, plus preset swatches and a hex field).

Every control supports: normal, hover, pressed, disabled, and focused. Each one updates itself when the palette or size changes.

## Settings window

Modelled on Android Settings on a tablet: categories on the left, the open page on the right.

```
+--------------------------------------------------------------+
|  TonalUI                                                  x  |
|  ( search settings                 )                         |
|                            |  Appearance                     |
|  (o) Appearance            |                                 |
|      Color, mode, size     |  Color                          |
|  (o) Profiles              |  (v Class color) (Custom)       |
|      Default               |  o o o o o o o o   #RRGGBB      |
|  (o) Controls gallery      |                                 |
|      Every control         |  Dark theme               (==O) |
|  (o) About                 |  Reduce motion            (O--) |
|      Version, licenses     |  UI size   ======|----    100%  |
+--------------------------------------------------------------+
```

- 960 x 640 dp, movable by its header, position remembered. It shrinks to fit a small screen and never leaves the screen. Not resizable.
- Opens with `/tonal`, from the addon compartment on the minimap (present in Forever's code), and from a button on an entry in Blizzard's options. Escape closes it.
- Can be opened in combat, since it touches no protected frame.
- Class color or Custom is chosen with two filter chips, of which exactly one is on.
- Changes apply at once. There is no save button. The one exception is UI size, which applies when the slider is released, because the slider sits in the window it resizes.
- Profiles can be created, copied, switched, deleted and reset. Reset clears the current profile. "Default" cannot be deleted, and characters that used a deleted profile go back to it. Delete and reset ask first, in a dialog.
- Opened from Blizzard's options, the window appears above that panel and leaves it open, because addons may not close it in combat.
- Search matches option names and descriptions, and a result opens its page and briefly highlights the row.
- Options are described as data (key, type, text, default, page). Later modules add a page by registering data, not by building frames.
- The gallery page is hidden unless turned on with `/tonal gallery`.

## Structure

```
TonalUI/
  TonalUI.toc
  Libraries/   LibStub, CallbackHandler, LibSharedMedia
  Core/        namespace, events, modules, saved settings, slash command
  Theme/       color math, palette, tokens, text styles, icons, size
  Motion/      springs, ripple
  Controls/    one file per control
  Settings/    option registry, window, pages
  Locales/
  Media/       fonts, shapes, licenses
  Tools/       scripts that make fonts and shapes (not packaged)
  tests/       (not packaged)
```

- Modules ask for a role, such as `surfaceContainerHigh`, never for a fixed color.
- The only global names are `TonalUI`, `TonalUIDB`, the slash command and what Blizzard's API requires.
- Saved settings: account-wide profiles, one "Default" profile shared by new characters, each character remembers its profile by first name plus surname, which is what Forever keeps unique. Only values that differ from the default are stored, with a version number for later migrations.
- Texts: the English text is the key, with German, French, Korean, Russian, Simplified and Traditional Chinese, as in KkthnxUI. Missing translations fall back to English.
- KkthnxUI is a source for ideas and for libraries. Nothing from its Core or Config is copied over without being rewritten for this structure.
- KkthnxUI and TonalUI can both be enabled during step 1. From step 2, TonalUI will detect another suite and ask which one should run.

## First task: a throwaway test in the game

The interface code lists the functions used here, but it does not prove how they draw. Before the controls are built, a small test page checks:

1. Nine-slice shapes with a mask on top, for ripples inside rounded shapes.
2. Corner sharpness at the available resolution and at two UI scales.
3. The two Roboto weights, and icons drawn from a font.
4. A spring moving a switch handle smoothly.

If masks and nine-slice do not work together, controls of a fixed size (switch, icon button) use a fixed mask, and controls of variable size use the plain pressed layer without a ripple. If icon fonts fail, the texture sheet is used.

The owner runs this test, from a short list of steps. Color math, springs, saved settings and the option registry do not depend on it and are built meanwhile. Controls and the window wait for the result.

## Look

`docs/preview/settings-window.png` shows the window in dark and light with calculated palette values. Approving this design approves that look. The icons are placeholders, and so are the three buttons at the bottom of the page, which are not part of the window. The gallery entry shows only when it is turned on.

## Tests and done

- Offline tests with LuaJIT: color math against reference values from Google's library, contrast of every text role on its surface (at least 4.5:1) for all class colors in both modes, springs settling and stopping, saved settings, option registry and search, every file loading in order.
- The addon checker passes.
- In the game, by hand: every control in every state in the gallery, both modes, three class colors, window in combat, `/reload` keeps settings, no Lua errors, no script time in the profiler with the window closed.

## Left to the builder

File-level interfaces, how springs are stored, exact texture sizes, reuse pools, icon list, and test layout.

## Needs the owner

- Permission to download, for the build only: the Roboto and Material Symbols font files, and `material-color-utilities` to produce test values. All from Google's GitHub repositories.
- Before a public release, not now: the license for TonalUI itself.
