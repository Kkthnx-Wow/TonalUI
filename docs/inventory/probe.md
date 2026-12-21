# Inventory probe: phase 0 in the game

`/tonal probe` opens a window with your bag slots, drawn as the game's own item buttons. Its log records:
- open and close calls;
- bank events;
- blocked actions (`BLOCKED`, `FORBIDDEN`);
- every click that went all the way through (`click done ... (probe)`).

A `!` after the time marks a line written in combat. Click into the log box, press Ctrl+A and then Ctrl+C to copy it, and paste the log back into the chat.

The buttons in the top row:
- **Report:** writes what the game says about bags, the keyring and the bank.
- **Bags:** `game` / `parked`. Parked moves the game's bag windows under a hidden frame. The probe then opens and closes with them. It takes effect at once.
- **Bank:** `off` / `tiny` / `hidden`. This is the way the game's bank window gets put away. It takes effect after `/reload`.
- **Draw:** `clean` / `helpers`. Helpers draws the slots with Blizzard's own functions, which write into the buttons. It takes effect after `/reload`.

Modes are saved in the current profile. Set everything back to `game`, `off` and `clean` when you are done.

## Before you start

```
/console scriptErrors 1
/console taintLog 1
```

After each part: `/reload`, then open `World of Warcraft/_forever_/Logs/taint.log` and look for lines naming TonalUI.

## 0.1 and 0.2: using items from our buttons

Draw `clean`, Bags `game`, Bank `off`.

1. Out of combat, in the probe: right-click a potion or food. Use a whetstone on a weapon (click the whetstone, then the weapon in the character window). Shift-click a stack to split it. Drag an item from one slot to another. Ctrl-click to try it on, and shift-click to link it to chat.
2. In combat with a training dummy: repeat right-clicking the potion and using the whetstone.
3. At a merchant, right-click an item in the probe to sell it.
4. Answer: does every action work, without any `BLOCKED`/`FORBIDDEN` line in the log?
5. Switch Draw to `helpers`, `/reload`, and repeat steps 1–3. Note whether anything differs.

## 0.3: keeping the bank open while its window is invisible

For each Bank mode (`off` for comparison, then `tiny`, then `hidden`): set it, `/reload`, and visit a banker.

1. Check the bank bags in the probe's second column. Does the log line `bank window: ... active type ...` show a number, or `nil`?
2. Right-click a bag item in the probe: does it go into the bank? Right-click a bank item: does it come back?
3. With `tiny`: open the character window (C). Is it pushed to the right by the invisible bank?
4. Press Escape. Is the bank visit over (`BANKFRAME_CLOSED` in the log)? Can you still use the bank?
5. Loot some coins afterwards. Is there no error?
6. On a new character with no bank bag: visit the banker in each mode. Is the free first bank bag still added?

## 0.4 and 0.5: what is there

1. Click **Report** in a city. Then do it again at a banker. Copy both reports.
2. Do the bank bags show slots in the report away from the banker?

## 0.6: the game's bag windows put away

Bags `parked`, Bank `off`.

1. Open and close the bags with B, the backpack key and the bag bar. Does the probe open and close with them? Do the game's windows stay invisible?
2. Visit a merchant, a mailbox and the bank, then walk away. Do the bags open and close with them?
3. With the bags open, press Escape. Do the bags close without the game menu opening as well?
4. Open the world map (fullscreen) with the bags open, then close it. Do the game's bag windows stay invisible?
5. Switch Bags back to `game`. Do the game's windows look and work as before?
