# TonalUI inspect window, and the order of the other windows (approved and built for the inspect window; the order of the other windows is a proposal)

## The inspect window

What you see when you inspect someone. Today it is the game's window: metal frame, marble inset, square side tabs, stone slots and the race picture behind the model. It becomes **the character window's twin**: the same card, rail, slots, model and honor dial, built from the same parts, so the two look alike side by side.

### What it has on Forever

The game's inspect window here has three pages, chosen with side tabs: **Character** (gear and model), **PvP** (rank and honor) and **Guild** (name, level, members and tabard). It has no talent page on Forever. The Guild tab only shows when the player is in a guild. The window loads only the first time someone is inspected, so TonalUI dresses it at that moment.

### How it looks

- **Card.** The night card with 20 dp corners, like the character window, without the metal frame, rock and marble. One raised panel holds the page.
- **Top.** The inspected player's portrait, small and round, their name beside it, and the close button. The name stays the game's own text: TonalUI never reads it (names can be hidden values on this client).
- **Pages.** The rail of the character window: one dark card beside the window, with a pill behind the open page and our icons: person (Character), swords (PvP), shield (Guild).
- **Character page.**
  - The slots are dressed like the character window's: the same tile, a quality ring, and the dimmed slot picture when empty.
  - The model stands on the panel without the race picture, the border pieces and the dark shade. Its zoom and turn buttons get our round buttons.
  - The level and class line uses our font. The game's class color stays.
  - When the player is too far away, the game shows a faction crest instead of the model. It stays, centered.
- **PvP page.** The same as the character window's honor page: the rank ring as our round track, filled in the primary color, with the badge in the middle and the texts in our fonts.
- **Guild page.** The parchment and banner background goes. The tabard stays: it is the guild's own picture. Guild name, level and member count use our fonts.

### Behaviour and safety

- Nothing changes in what the window does. The game still asks the server, fills the slots, turns the pages and opens it on the left.
- Nothing is protected here. TonalUI only hooks after the game and never writes the game's fields. It never reads the player's name, class or guild.
- **Option.** "Inspect" on the Windows page (`inspect.on`), on by default, with a reload. It is also added to the parts list of the setup.
- **Tests.** A stand-in for the inspect window, tests for each page, and `luajit tests/render.lua out.html inspect=gear` (and `pvp`, `guild`).

### Unknowns only the game can answer

- How the model and the crest look at the real sizes.
- Whether the game shows the Guild tab for a player in a guild on another realm.

## The other windows: proposed order

These are the game's windows on Forever that still have the game's look. They are ordered by how often a player opens them. Each gets the same treatment as the bags, bank and character window: dressed, not replaced. Each will be a short design like this one before it is built.

1. **Talking to people:** the quest dialog (`QuestFrame`) and gossip (`GossipFrame`). Both are opened all the time while levelling.
2. **Merchant** (`MerchantFrame`, with buyback).
3. **Loot** (`LootFrame`).
4. **Mail** (`MailFrame` and the open letter).
5. **Spellbook and talents** (`PlayerSpellsFrame`) and the Legacy window.
6. **Social** (`FriendsFrame`: friends, who, raid).
7. **Trade** (`TradeFrame`), **flight master** (`TaxiFrame`), **class trainer**.
8. **Professions**, **auction house**, **dressing room**.
9. Less often: group finder (`LFGParentFrame`), collections, achievements, calendar, macros, stable, guild bank.

## As built

- `Windows/Inspect.lua`, dressed when the game loads Blizzard_InspectUI. Option `inspect.on`.
- Shared with the character window: `T.Character.Portrait`, `.Rail`, `.Dial`, and `T.Gear.Slot`, `.ModelButton`.
- The panel is a picture of the window itself, 8 units inside the card. The game's rock picture lay in the same place, so the pages still draw over it. The two columns of slots were moved to sit 8 units inside the panel; the game already puts the row of weapons there.
- On the PvP and guild pages the name stands in the middle beside the portrait, as there is no level line there.
- Tests: `tests/test_inspect.lua` with `tests/fake_inspect.lua`. To draw it: `luajit tests/render.lua out.html hud inspect=gear|pvp|guild`.
