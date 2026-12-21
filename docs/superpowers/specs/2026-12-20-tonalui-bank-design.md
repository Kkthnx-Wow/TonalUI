# TonalUI bank window (approved and built 2026-12-20)

The bank still has the game's look: rock background, metal frame, gold-edged money box, square tabs on the side. This design dresses it like the bag windows next to it, so the two read as one pair.

## What stays the game's

The bank is **dressed, not replaced**, the same as the bags. The game keeps making, filling, sorting and placing every slot, and keeps every click. That is not only simpler: using, picking up or sorting a bank item is allowed only while the game's own fields are untouched, so TonalUI never writes them, never replaces a function and never calls the game's refresh itself. It only hooks after the game and changes pictures, fonts, colors and the places of its own parts.

- The window stays where the game puts it, on the left like the other windows, and the bags still open beside it.
- What the game hides (account bank tabs, which Forever does not show, and a deposit row it does not have) stays hidden.

## How it looks

The same parts as the bag windows, in the same units (`Windows/Look.lua`):

- **Card.** One night card with 20 dp corners instead of the frame, the rock, the edge shadows and the divider.
- **Top row.** The banker's portrait, small and round, at the left; the title ("Bank") beside it; the close button at the right, as on the bags.
- **Second row.** The search field across the window and the clean-up button at its end, exactly like the backpack window's.
- **Items.** Every slot is dressed with `Look.Item`: the same tile, quality ring, quest sign, search dimming and lock shading as in the bags. The game's slot frames are hidden. The gaps stay the game's own (it lays out eight columns and resizes the window to the rows it needs).
- **Pages.** When the bank has more than one page, the game's side tabs become round icon buttons standing in a column just outside the card's right edge, like a small navigation rail: the page's icon clipped round, a pill of `secondaryContainer` behind the selected one, and the usual light on hover. The page name stays in the tooltip.
- **Bank bags.** The row of bag slots at the bottom gets the same item tiles. A slot not bought yet shows a lock glyph on an empty tile instead of the game's picture.
- **Buying.** "Next slot" with its price, and a tonal "Buy" button, in one line above the bag row. All three show and hide together, as the game does.
- **Gold.** At the bottom right, without the gold-edged box, in the same font as the gold in the bags.

Both themes: the card is night in either, like the bags, because the game's own text colors (item names, gold) sit on it.

## Option

A new switch "Bank" on the Windows page, `bank.on`, on by default, with a reload, like "Bags". Nothing else is saved.

## Tests and pictures

- A stand-in for the bank in `tests/fake_bank.lua`: the window, the pool of slots the game hands out, pages, bag slots and the buy line, with `client:openBank(pages)`.
- Tests: every slot is dressed, also slots the game hands out later and after a page change; nothing of ours is written into the game's fields; the buy line shows and hides with the game's; nothing breaks with the option off; text fits in all six languages.
- `luajit tests/render.lua out.html bank=1` draws it next to the bags.

## Not part of this

- The guild bank (its own window, later if wanted).
- Moving the window or changing the grid's gaps: the game redoes both on every page and bag change.

## Unknowns only the game can answer

- Whether the buy button exists on Forever (the game's own file declares it in an odd way, so the code checks before touching it).
- How many pages a character really has.

## As built

- `Windows/Bank.lua`, `tests/fake_bank.lua`, `tests/test_bank.lua`; `luajit tests/render.lua out.html hud bank=1` (or `pages`, `full`).
- The buy button keeps the game's word ("Purchase") and is filled, not tonal: it is the one action on that line.
- The gold stays where the game puts it, at the bottom right.
