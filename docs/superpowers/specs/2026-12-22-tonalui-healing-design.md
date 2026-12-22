# Healing on party and raid cards: design and plan

Approved in conversation on 2026-12-22 (order and approach). Status of the drawing: tested outside the
game only. See "Has to be seen in the game".

## What it is for

Whoever heals or removes debuffs sees on the card itself: is there something I can remove and of what
kind, which of my heals over time are running, and is this player protected right now.

## What is shown

| Sign | Party card (200 x 52) | Raid card (92 x 40) | Filter of the game |
|---|---|---|---|
| Line around the card in the color of a debuff you can remove | yes | yes | `HARMFUL\|RAID` |
| Icon of that debuff | in the debuffs, as before | upper right, as before | `HARMFUL\|RAID` |
| Your heals over time | up to 4, 16 dp, on the lower edge | up to 3, 12 dp, on the lower edge | `HELPFUL\|PLAYER\|RAID_IN_COMBAT` |
| A big defensive | 24 dp on the portrait, or 18 dp above the health bar without one | 18 dp, left of the debuff | `HELPFUL\|BIG_DEFENSIVE` |

- The icon of the removable debuff on a raid card darkens clockwise as its time runs out.
- The line is 3 dp wide and reaches 2 dp past the card, and the red line for threat stands 1 dp inside the card, so both show.
- The colors are the game's (magic, curse, poison, disease). They are data, not roles of the theme.
- Heals over time are only made for priests, druids, shamans and paladins: a group costs ten buttons a card.
- Icons on a card let the pointer through, for macros with @mouseover. So they have no tooltip.
- Options, all on: `group.dispel`, `group.hots`, `group.defensive`.

## Approaches

1. The game's aura container (chosen): works in combat and with hidden values.
2. Reading auras ourselves: refused in fights on this client, since the values are hidden.
3. The game's own raid frames, dressed: another layout, and no control over what is shown.

## Rules of the game that shape it

- A texture the game colors must be a descendant of the aura's button, but may be anchored elsewhere. So
  the line belongs to the button and is anchored to the card.
- While auras are hidden, nothing of a button may be changed. Options and sizes wait (`fitAll`).
- All cards and buttons are made at login.

## Not part of it

Click casting, removing by click, sorting by health, alerts by spell name, and debuffs that others can remove.

## Plan

1. Stand-in client: several slots, and filters for removable, defensive and heals over time.
2. `HUD/Auras.lua`: `slots` in a kind, the line, a second container `card.help`.
3. `HUD/Card.lua`: party and raid cards get their help container.
4. Options, page, six translations, picture, steps for the game.

Tests: the line for each kind of card, in combat after members changed places; no line for a debuff that
cannot be removed; heals and defensives in their places without leaving the block; each option off and
on; an option changed while auras are hidden; no heals for a warrior.

## Has to be seen in the game

- The line follows a debuff you can remove, during a fight, on a party and a raid card.
- Which spells the game counts as heals over time and as big defensives on Forever.
