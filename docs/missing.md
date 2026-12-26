# What TonalUI does not cover yet

As of 2026-12-24. All windows of the last list are built. "Look" means the game's window in our style.

Built, but not looked at in the game yet: the cooldowns shown on the screen, timers,
bonus rolls, announcements and quick join, questions about cinematics, recruit a friend, scoreboard, boss cards,
the card for lost control, reports, questions about talent loadouts.

Seen while building, still to do:

- The controller's button to skip a film (`Blizzard_Gamepad/UI/CinematicMovie.lua`) belongs to the controller plan.

- Quest list of our own: with very many tracked quests the game's hidden list uses up the room of its tracker, and tracked
  achievements and recipes are cut short (`Blizzard_ObjectiveTrackerContainer.lua:91-114`). Making the tracker taller would come
  from an addon and could mark it, so the way out is to show those in our list too.

Cannot be done, the game guards them: shop, token, private auras, pings, guarded trades,
the question for a new community, and the tooltip of an aura.

On purpose:

- The spellbook keeps the game's look when it is first opened in combat, and changes when combat ends.
- Friendly players in dungeons and raids keep the game's nameplates.
- Announcements with pictures of their own (scenario, challenge mode, weekly reward, scoreboard) keep the game's look.
- The help overlay with the "i" keeps the game's look: its buttons are hidden on Forever.
- In the game's settings, pages that other addons draw themselves keep their look.

Messages:

- Whispers out of the normal chat (off by default). First has to be proven in the game that no warning of the game is lost.
- A narrow window with one pane and a way back.
- Group and guild chat as conversations: not decided.

Inventory: see `docs/superpowers/specs/2026-12-21-tonalui-inventory-design.md` for what is left of phases 5 and 7.
