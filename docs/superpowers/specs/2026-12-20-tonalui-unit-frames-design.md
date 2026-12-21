# TonalUI step 2: move mode, unit frames, castbars

Date: 2026-12-20. Status: approved 2026-12-20. Builds on `2026-12-19-tonalui-foundation-design.md`.

Decisions marked **[Josh]** were made by the project owner. Everything else is a proposal and can be changed.

## Intent

The first pieces on the player's screen: unit frames and castbars made of Material components on a familiar WoW layout **[Josh]**, and a way to place them.

Pictures, drawn with TonalUI's own palette code and the dp sizes below. They approve the look together with this document:

- `docs/preview/step-2-hud.png`: default layout at 1080p
- `docs/preview/step-2-move-mode.png`: move mode
- `docs/preview/step-2-states.png`: every frame and state, dark and light

Faces, spell icons and names in them are placeholders.

## Goals

- Player, target, target of target, pet, focus, party and raid frames, and castbars for player, target and focus.
- Frames keep working in combat, dungeons and raids, where Forever hides most numbers from addons.
- Everything can be moved, and the position belongs to the profile.
- Each part can be turned off, and then Blizzard's own frame stays.

## Non-goals

- The player's own buffs and debuffs at the top right. Blizzard's stay until step 6.
- Nameplates, boss frames, arena frames, swing timer, energy and mana ticks, healer click binds, per-class aura lists. Blizzard's boss frames stay.
- Moving or restyling Blizzard's own frames. Those still in use, such as boss frames, keep their place in Blizzard's Edit Mode. Move mode only handles TonalUI's parts.

## Anti-goals

- A frame that looks right in town and throws errors in a dungeon.
- Showing a guess when the game hides a value.

## Approaches

| Approach | Gains | Costs |
|---|---|---|
| **oUF, embedded, with TonalUI's own look on top (picked)** | Handles secure buttons, group headers, events, hiding Blizzard's frames, heal prediction and Forever's hidden values. MIT license. The copy in KkthnxUI already carries fixes for Forever. | About 8,000 lines of other people's code in the package. |
| Own small unit frame engine | Nothing unused in the package. | The hardest and most breakable part of the suite, written again. |
| Restyle Blizzard's frames | Least code. | Writing to them in combat is blocked or taints them, and their layout would limit the look. |

oUF is taken from KkthnxUI's copy, with its license file. It lives in the addon's private table, so it does not clash with the copy in KkthnxUI. Only the elements in use are loaded. Nothing from KkthnxUI's own unit frame modules is copied.

## What the game hides, and what follows

Read in this client's interface code. "Hidden" means the addon may hand the value to a bar or a text but may not read, compare or calculate with it.

| Value | Hidden | So |
|---|---|---|
| Health | always | Bars get the value directly. Percent comes from the game's own percent function and is formatted by the game. |
| Maximum health | for units not controlled by a player | Same path for all units. |
| Power | for power types the game does not exempt | Same path. |
| Name, class | for strangers on restricted maps | Text is handed over unread. Without a readable class the color comes from the game's class color function. |
| Casts | for everyone except the player and their pet | The game drives the bar through a duration object. Interruptible or not is applied by the game as a color choice. |
| Auras | in combat, boss fights and battlegrounds | Shown by the game's own aura container, which addons may style but not read. |
| Threat, combo points | sometimes, in restricted places | A hidden threat value shows no outline. Hidden combo points go to the pills through bars, one per point. |
| In range | always | Fading is applied by the game from the hidden yes or no. |

"Hidden" does not mean missing: health text still shows the right number, because the game writes it. Only the addon cannot read it.

Rule for the code: every value from the game goes through one small file that says whether it may be read. A hidden value only ever goes to a widget.

## Layout

Sizes in dp. All frames are cards: `surfaceContainer` at 94% by default, with a light shadow. The opacity is an option.

| Frame | Size, corner | Content |
|---|---|---|
| Player, target, focus | 264 x 72, 20 | 48 portrait in a circle, level chip, name (`titleSmall`), health text (`labelMedium`), health bar 12, power bar 6. The target is mirrored. |
| Target of target, pet | 132 x 44, 14 | Name, health bar 8. The pet also has a small mood icon for hunters. |
| Party | 200 x 52, 16 | 36 portrait, name, health text, health bar 8, power bar 4. 8 between cards. |
| Raid | 92 x 40, 10 | Name, health bar 8. 4 between cards, groups side by side. |
| Player castbar | 300 x 48, 16 | 32 icon with radius 8, spell name, time, bar 8. |
| Target and focus castbar | 264 x 48, 16 | Same, above their frame. |

Default places, from the screen center at 1080p: player and target mirrored at 268 left and right, 136 below the middle. Player castbar centered, 284 below. Party at the left edge, raid above it. They scale with UI size.

The focus card sits 24 above the middle and 268 to the left, so its castbar and two rows of auras fit above the player card. It has no card in the default picture because no focus is set. Its place shows in move mode.

### Bars

Bars follow Material's linear progress indicator: an active part, a 4 dp gap, and a track, both with round ends. An invisible status bar does the measuring, and the two visible parts are anchored to its edge. This works with hidden values, because nothing has to be read.

When health or power changes, the bar glides with the game's own smoothing. "Reduce motion" turns that off.

Heal prediction shows as a lighter part after the active one, from the game's prediction values. If an absorb reaches past full health, a small mark shows at the end of the bar.

### Colors

| Meaning | Color |
|---|---|
| Player health | Class color, moved to Material's tone 80 (dark) or 40 (light), as the swatches in the settings |
| Creature health | Red hostile, yellow neutral, green friendly, gray when tapped by others |
| Health under 25% | The strong red. The game picks it through a color curve, since the value is hidden. If that is refused for health, the bar keeps its color. |
| Mana, rage, energy, focus | Blue, red, yellow, orange in the same tones |
| Cast, channel, not interruptible, interrupted | `primary`, `tertiary`, `outline` plus a lock icon, strong red |

"Strong red" is Material's error hue at tone 62 in dark instead of 80. At 80 it can't be told from the Paladin color.

Color never carries a meaning alone: low health also has the number, locked casts a lock, dead and offline a word.

### States

- **Threat:** a 2 dp strong red outline when a creature is on the player, or on that group member.
- **Dead, ghost, offline:** the word replaces the health text. Offline also fades the card to 45%.
- **Out of range:** party and raid cards fade to 45%. Offline and out of range do not add up. The card opacity option only changes the background, never text and bars.
- **Hover:** Material's 8% layer, and the normal unit tooltip.
- **Combat and resting:** a small icon at the portrait, player only.
- **Others:** raid marker, leader, ready check, resurrection, PvP flag, elite or rare as a small chip on the target.
- **Combo points:** five pills above the player card, for rogues and druids in cat form. Filled ones are `tertiary`.

### Auras

- Target and focus: up to 8 debuffs and 8 buffs, the player's own first, 28 dp, 4 apart, below the card. Debuffs in one group, buffs in a second one after it. The player's own are not told apart by size.
- Party: up to 4 debuffs at the right side. Raid: 1 debuff the player can remove.
- Rounded corners of 8, the game's time text and stack count. Debuff types keep the game's border colors.

Rounded icons depend on a mask on the game's aura button. If that is refused in the game, they stay square.

## Move mode

Opened with "Move frames" on a new HUD page in the settings, or `/tonal move`. The settings window closes meanwhile and comes back at the end.

- The game dims slightly. Every part shows an outline with its name, also those with nothing to show, such as focus.
- Dragging snaps to an 8 dp grid, to the screen's middle and to the edges of other parts. Holding Shift turns snapping off.
- The selected part gets a small card with its position, four arrow buttons that move it by 1 dp, and Reset.
- A floating toolbar at the top has Grid, Snap, Reset all (asks first) and Done. Escape is the same as Done.
- Everything stays on the screen.
- Positions are saved per profile in dp from the nearest of nine screen points, so they survive a change of resolution, UI size or screen shape.
- Entering combat ends move mode at once, and a drag in progress is kept where it is. In combat, `/tonal move` shows a message and opens when combat ends.

The keyboard arrows are not used: on Forever, an addon that takes the keyboard can block the player's movement.

Later steps register their parts with the same function.

## Settings

A HUD page with "Move frames" and card opacity (60–100%), then one page per area:

- **Player and target:** on or off for each frame, portrait on or off, health text (value, percent, both, none), power text, auras on target and focus.
- **Party and raid:** on or off, portraits, health text, show the player in the party, party stacked or side by side, raid grouped by group or role, fade when out of range.
- **Castbars:** on or off for each, icon, time, latency.

Looks and texts change at once. Turning a whole frame on or off asks for a reload, because Blizzard's frame has to be handed back. Changes to protected frames made in combat wait until combat ends, and a snackbar says so.

## Together with other suites

At login TonalUI looks for enabled addons that replace unit frames (KkthnxUI, ElvUI, Shadowed Unit Frames and others in a short list). If it finds one, its own HUD stays off and one dialog asks once per character:

- **Use TonalUI:** turns the other addon off for this character and reloads.
- **Keep the other:** TonalUI's frames stay off. They can be turned on later in the settings.

If no other suite is found, TonalUI's frames are on from the first login.

## Structure

```
Libraries/oUF/       with its license
HUD/Values.lua       may this value be read, texts and colors for units
HUD/Bar.lua          the Material progress bar around a status bar
HUD/Movers.lua       registering parts, saved positions, move mode
HUD/Conflicts.lua    other suites
HUD/Frames/          Card (shared parts), Player, Target, Small, Party, Raid
HUD/Castbar.lua
HUD/Auras.lua
Settings/Pages/      HUD, Frames, Groups, Castbars
```

HUD parts use the same theme, size and motion code as the settings window, but sit under a second root, `HUD.Root`. Unit frames are secure, and the game may lock the frame they sit in during combat. With its own root, the settings window stays free. A change of resolution, UI scale or UI size in combat reaches the HUD when combat ends. Both roots are children of `UIParent`, so Alt+Z hides everything.

Nothing is anchored to an aura container, because the game limits the scripts of frames that are.

## Order of work

1. **First look in the game:** player, target and player castbar without options, plus a test page with fake bars at 0, 3, 50 and 100%. This settles what cannot be checked outside the game, listed below.
2. Move mode, conflicts, HUD page.
3. Small frames, target and focus castbars, auras, remaining states.
4. Party, then raid.
5. Settings pages, translations, reviews.

## To settle in the game

1. Everything open from step 1: rounded shapes, masks and icon fonts.
2. Whether a shape anchored to the status bar's edge follows smoothly, and how its round end looks below about 5%.
3. A mask and own textures on the game's aura button.
4. The castbar and time text of another unit, and the color curve for low health.
5. No blocked actions when entering and leaving combat, on target changes, when joining or leaving a group in combat, and when opening Edit Mode with Blizzard's frames hidden.

KkthnxUI already does most of 4 and 5 on this client, so they are likely to work. If 2 fails, the bar gets straight ends at the moving edge and keeps the round outer ones.

## Tests and done

- Offline: a fake client whose hidden values raise an error when compared, calculated with or used as a table key. Every frame runs through it in all states.
- Offline: positions across resolutions and UI sizes, snapping, staying on the screen, combat ending a drag, profile switch, conflict choices.
- Offline: pictures of all frames from the real layout, in both themes, at 80% and 140%, with long Russian and German names.
- Speed: with 40 raid cards, no script runs per frame while nothing animates.
- In the game: the list above, one dungeon, one raid or battleground, with no Lua errors and no blocked actions.

## Left to the builder

File-level interfaces, which oUF elements are loaded, shadow art, fade curves, exact icon choices, and the order inside each step of work.
