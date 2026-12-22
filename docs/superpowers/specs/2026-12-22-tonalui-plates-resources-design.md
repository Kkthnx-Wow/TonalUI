# Class resources and nameplates: design

Order and scope approved in conversation on 2026-12-22. Drawing tested outside the game only.

## Class resources

On Forever only these exist beside mana, rage and energy. Soul shards are items.

| What | Who | Where | Option (all on) |
|---|---|---|---|
| Combo points | rogue, druid in cat form | above your card as before, and below the target's plate, as wide as it; the castbar makes room | `plate.combo` |
| Totems | shaman | four pills above your card in the color of their element, which drain as the time runs out | `frame.totems` |
| Mana in a form | druid | a third bar, 4 dp, at 60 dp in your card | `frame.mana` |

- Each totem keeps its place (the game's order), so the eye learns it. An empty place shows nothing.
- The number of points, the totem and the mana may be hidden values. Only the game's widgets look at them.
- `HUD/Resources.lua` holds all of it. One row of points moves from plate to plate.

## Nameplates

| What | Where | Filter or source | Option (all on) |
|---|---|---|---|
| Crowd control, from anyone, with its time | 28 dp left of the card, over the class icon or quest sign | `HARMFUL\|CROWD_CONTROL` | `plate.control` |
| A buff that you or your group can remove | right end of the row of debuffs, which gets one place less | `HELPFUL\|RAID_PLAYER_DISPELLABLE` | `plate.purge` |
| Whom a cast is meant for | below the castbar, in the class color | `UnitSpellTargetName` | `plate.castTarget` |
| Line around the castbar: red when it is meant for you, else colored for a dangerous spell | castbar, also of bosses | `PlayerIsSpellTarget`, `C_Spell.IsSpellImportant` | `plate.castAlert` |
| Threat as the color of the health bar, in a group | health bar | `UnitThreatSituation`, the game's colors | `plate.threatBar` |

Threat colors, the same for all roles: blue when all is as it should be, then yellow, orange and red
in the game's steps. For a tank blue means holding it, orange losing it, red that it hits someone else.
Without threat, alone and when the game hides it, the bar keeps its color. An enemy is red anyway, so
only the change from blue tells something; the outline stays for that reason.

Two slots cost two buttons a plate. Groups would cost twenty.

## Not part of it

Threat in percent, colors for a ready interrupt, absorbs, a designer for plates. Interrupts need lists of
spells for every class and rank; that can follow when the rest is proven in the game.

## Has to be seen in the game

- Which effects the game counts as crowd control, removable and important on Forever.
- That plates made in a fight show the slots.
- Totem times after a totem is destroyed or replaced.
