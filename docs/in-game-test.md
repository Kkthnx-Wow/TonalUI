# In-game test

TonalUI now has a settings window, cards for you, your target, its target, your pet, your focus, your party and your raid, castbars for you, your target and your focus, a move mode, action bars 1 to 8, a status bar with quick settings, a minimap card and an experience bar. Bags, chat and tooltips still look like the game's own.

Close the game completely and start it again first, so it finds the new files. A `/reload` is not enough.

## Step 5: chat, tooltip, buffs, bubbles, quests, bags

Restart the whole game first. `/reload` does not find the new pictures.

1. Buffs stand beside the minimap. Right-click one to remove it, also try that in a fight. Debuffs have a red border.
2. Point at a player, an enemy, an item, a spell and a quest in the list. The tooltip is our card. Compare two items.
3. On "Player and target" and "Party and raid", try "Class icon" in both places.
4. Chat: write in say, party and a whisper, with Enter, "/" and "R". Try it in a fight too. Switch tabs, scroll up, click the arrow, click a name, an item and a web address. Open the copy window.
5. Drag a chat tab out and back, and make a new window from the menu of a tab.
6. Speech bubbles: talk near other players and near talking guards. Our card shows at once, with its tail in the middle. In a dungeon the game's own bubbles stay.
7. Quest tracker: track, untrack and finish a quest. Click a title and a round button. Fold the list and one heading: each is a pill with its arrow in the round end. The card follows.
8. Use a quest item from the tracker, also in a fight. No "blocked" message may appear.
9. The bag bar at the bottom right is gone. Point at that corner: it shows. Pick up an item: it shows too. Open a bag: a ring stands around it. Try "Always" and "Never" on the Action bars page.

## New in the chat

1. **Links:** point at an item, a spell and a quest someone linked: its tooltip shows beside the window and goes when you leave. A click still opens the game's own. Point at one again and change the tab with a key: the tooltip goes too.
2. **Your name:** let someone say your first name in say, guild and party. Only the name is yellow, not the rest: also try it in party chat as a mage, shaman or warlock. What you say yourself stays plain.
3. **Your words:** under Chat type two words, press Enter, and let someone say one. Turn the sound on and stay on another tab: one sound, and a dot on the closed tab until you open it. The same with a window pulled out and made small: the dot is on its bar, also after Alt+Z twice.
4. **Short names:** turn them on. New lines say [2], [G] and [P]. Click such a sign: you write to that channel. Old lines stay long. **Then the check for blocked commands, twice:** first with short names off, right after `/reload`, then with them on. Each time in a fight, by hand: type `/cast` and a spell, get a whisper, press the reply key, send, type `/cast` again. A "blocked" message only the second time is the fault of the short names. One both times is an older one.
5. **New lines:** scroll up and wait for others to talk. The arrow counts them, the text stays where it is. Click the arrow: the number is gone.
6. **Wheel:** with Shift to the first and last line, with Ctrl a page, alone three lines.
7. **Arrow keys:** turn them on, send two lines, press Enter and the arrow up. They come back. Type `/w` and the start of a name: the arrows choose from the list. Then turn it off: they turn your character again.
8. **Dungeon:** in a boss fight nothing of this may give an error. Lines the game hides are not marked and not shortened, but counted.
9. With a controller: scroll up with the stick. The arrow counts too, and the stick sign does not lie on the number.
10. **Keep messages:** turn it on under Chat, talk, then `/reload`. The lines are back in the same window, below them stands "Earlier messages end here" between two dashes, then what is new, also what the game itself says at login. Point at an item in an old line, click a name in one, then use `/cast` in a fight: no "blocked" message. Do it with three windows, one of them pulled out, one made small, and also with a full logout and login, not only `/reload`: every window has its own lines. Then `/reload` in the middle of a fight and talk: after the fight the old lines are above, and after one more `/reload` nothing is missing or there twice.
11. Have a Battle.net friend whisper you before a `/reload`. That line must not come back.
12. After a `/reload` with kept messages play a battleground. The summary of who joined and left still works, and no error comes.
13. "Delete kept messages", then `/reload`: only the lines since then are back. After one more `/reload` look into `TonalUI.lua` and `TonalUI.lua.bak` of the character: the deleted lines are in neither. After the first they may still be in the `.bak`, which is what the question says. Turn it off and log out: `TonalUIChatDB` in the saved settings of the character is gone.

## Details of players in the tooltip

1. Point at someone in a guild: the rank stands behind the guild, and the card is wide enough for it. The tooltip has no more lines than before.
2. Point at someone who is `/afk`, then `/dnd`: "(Away)" or "(Busy)" behind the name, once only. With a long name, a state and a role the card is wide enough, and the icon stands in the middle of the line. In a group with roles, the icon of the role too.
3. Turn on "Hide units in combat". In a fight nothing shows for a unit. Hold Shift and point at it again: it shows.
4. In a dungeon point at players during a boss fight: no error, what the game hides is left out.

## World refresh warning

1. When the game warns of a world refresh, the warning is a dark card above the typing field, with an hourglass button at its left.
2. The hourglass folds it away and back. A click on the warning opens the game's question as before.

## Nameplates

1. Press V. Enemies have a small card with level, name and health. Click one: it has a blue outline and the others step back.
2. Click the card at its edges, and just beside it. Only the card should react.
3. Put a debuff on an enemy, and let one cast. Your icons stand above the card, the cast below it.
4. Press Shift+V. Friends show as a name in the color of their class.
5. In a group, let an enemy attack you: red outline. As a tank, let it run to someone else: red outline.
6. Pull several enemies at once. New cards appear during the fight, without a jerk and without a "blocked" message.
7. Set the card width to 200 and click the outermost edge of a card.
8. Stand by a vendor and switch "Friendly characters of the game" on and off. The name comes and goes.
9. Open more chat windows than fit: the arrow for the rest is ours, in line with the tabs, and opens the list.
10. In a dungeon, look at friends and enemies. The game keeps its own plates for friends there.

## Step 4: status bar, quick settings, minimap, experience

Restart the game, because there are new files and new icons.

1. **Status bar:** time, date, place and coordinates on the left; friends, money, bags, durability and latency on the right. Point at each one, and click it. Mail shows only when you have some.
2. **Durability:** if this one is missing, the game does not let addons read it. Please say so.
3. **Quick settings:** click the right end of the bar, then once more. Open it again, press Escape. Open it and move the pointer away: it closes after a moment.
4. **The same in a fight:** open it and press every menu button. No "action blocked" may appear.
5. **Tiles:** try each one. "Do not disturb" has to show in the game as well. "Auto loot" and "Lock the bars" are dim in a fight.
6. **Minimap:** zoom with the wheel, ping it, right click and the tracking button, go into a building. Arrows, quest areas and corners must look right.
7. **Other shape and size:** `/tonal`, Minimap. Choose the circle, change the size. Buffs, quest tracker and the upright bars make room.
8. **Addon buttons:** they are on a small card that opens from the corner of the map. Click one, and right click one.
9. **Group finder:** queue for something. The eye sits at the corner of the map, and its list opens on the screen.
10. **Experience:** the lighter part is rested experience. Watch a reputation: a second row appears and the action bars move up. In a fight they wait until it ends.
11. **Edit Mode:** open and close it. No error, and everything stays.
12. **Move mode:** `/tonal move`. Drag the map and the experience bar, then reset them.
13. **Round shapes:** menu buttons and the gear are full circles. Switches, health bars and tiles that are off have fully round ends.
14. **Menu names:** none is cut off. The yellow note about unspent talents is gone, and Talents has a red dot instead.
15. **Game menu:** open quick settings and press "Game menu", out of combat and in a fight.
16. **Ping:** click the middle of the square map, then a corner. Each click gives one ping.
17. **Frame rate:** Ctrl+R shows it below the left end of the status bar.
18. Play one dungeon with Lua errors switched on (`/console scriptErrors 1`).
19. **Day and night:** on the square map stands a small sun or moon in the upper right corner. Point at it for its name, click on it: the click pings the map. "Day and night" under Minimap turns it off.
20. **Pace:** below level 60, defeat a few enemies for two minutes, then point at the experience bar: experience per hour and the time to the next level. With a finished quest in the log, also what it will give. Fold its zone in the quest log: the number must stay.
21. **Clock:** point at the time. A character that is saved to a raid sees it with bosses and time left, a moment after the first look. The chat stays quiet.
22. **Invitation:** get one in the calendar: a red dot at the time, and a line in its tooltip. Open the calendar without answering: the dot goes, the line stays. A second invitation brings the dot back.

## Step 3, part 1: action bars 1 to 3

Restart the game, because there are new files. KkthnxUI and other bar addons have to be off.

1. **The bars:** three rows at the bottom middle, with your spells where they were. The game's own bars are gone, and so are the gryphons.
2. **Keys:** cast with your keys and with the mouse, first out of combat, then in combat.
3. **Pages:** change form, stance or stealth, out of combat and in combat. Bar 1 has to follow.
4. **Dragging:** hold Shift and drag a spell to another button, in and out of combat. Put one in from the spellbook.
5. **Looks:** cooldown with a rounded dark sweep and a number, red when too far, blue without mana, a ring on an active ability, the key in the corner.
6. **The rest of the game's bars:** bags in the bottom right corner, pet and stance bars left of bar 1. Send a pet to attack and back, and summon or dismiss it, also in combat: no bar may jump.
7. **Edit Mode:** open and close it. No error, and everything stays. Then drag the bags somewhere else, nudge it with an arrow key, save and reload. It has to stay there.
8. **Far targets:** right after logging in, target something too far away. Ranged spells turn red.
9. **Reload in a stance:** as a warrior, druid or rogue, `/reload` and check that the stance bar is there. While mind controlling or possessing something, bar 1 shows its abilities.
10. **Loot rolls:** they appear above the castbar, not behind the bars.
11. **Flight path:** the button to leave it early is above bar 3 at the right.

### Part 2: bars 4 to 8, showing and hiding

1. **Bars 4 and 5:** upright at the right edge, with the spells of the game's action bars 4 and 5 and their keys. The quest tracker stands left of them.
2. **Settings:** `/tonal`, Action bars. Pick a bar with the numbers, then change buttons, buttons per row and size. It changes when you let go of the slider.
3. **On and off:** switch on bar 6, switch off bar 2. Bar 3 moves down. No reload. Try it in combat too: it waits until the fight ends.
4. **Under the pointer:** set bar 4 to it. It fades in, stays while you move between its buttons, and fades out. Its keys work while it is faded, also in combat. Cooldown sweeps must fade with it.
5. **In combat:** set bar 5 to it and start a fight.
6. **Dragging:** pick up a spell from the spellbook. Faded bars appear until you let go.

### Part 3: pet, stances, totems, leaving a vehicle

1. **Pet:** call one. Its buttons stand on a card left of bar 1. Empty places show a plain tile. Dismiss and call it in combat: the card comes and goes with the buttons, and no "action blocked" appears.
2. **Pet casting on its own:** right click a spell that can. The corners and the running line fit the rounded button.
3. **Stances:** change them in and out of combat. The active one has the ring.
4. **Stances and pet together** (a class that has both): two cards that do not cover each other.
5. **Shaman:** the totem bar on its card, also after learning a new element. Hover over a totem, open its list with the arrow, pick another one.
6. **Flight path:** the button to land early is above bar 3, at the right. After a click it fades.
7. **Edit Mode:** change the icon size of the pet bar and leave. The card and the key texts fit again.

### Part 4: bind mode

1. `/tonal bind`, or `/tonal`, Action bars, Bind keys. Every button shows its key, also pet and stances.
2. Point at a button and press a key, one with Shift, a side button of the mouse and the wheel. The toolbar says what happened, also when the key was used for something else.
3. Delete and a right click clear a button.
4. **Save**, then `/reload`: the keys are still there. Change one again and press **Escape** twice: the old key is back.
5. The game's own window for keys shows the same keys.
6. Start a fight in bind mode: it closes, and the new keys stay.

### Part 5: options, and what follows the bars

1. `/tonal`, Action bars, Buttons: switch each option and look at the bars. Macro names need a macro on a bar.
2. Keys: "Cast on key press" and "Lock the bars" change the same options in the game's own settings.
3. `/tonal move`, drag bar 1 to the left edge, then to the top. The pet and stance bars follow and stay on the screen. Reset all brings everything back.
   Then drag the pet bar somewhere else. Dismiss and call the pet in a fight: the bar comes back where you put it, its buttons work, and no "action blocked" appears. Reset puts it beside bar 1 again.
4. Set bar 1 to 10 buttons and change stance or form. The key of button 12 casts what the game's page has there.
5. Set a bar to "In combat" and type `/reload` in a fight. The bar shows.
6. If the game has a vehicle with its own bars: `/reload` in it and leave. The stance bar and the leave button work again.
7. In the game's Edit Mode set Action Bar 2 to "In Combat", then fight with a pet. The pet bar does not jump.

If something blocks you: `/tonal`, Action bars, turn them off and reload. The game's bars are back.

## Unit frames and castbar

1. If another interface such as KkthnxUI is on, TonalUI asks which one should run. "Use TonalUI" turns the other off for this character only and reloads. `/tonal hud` asks again. To go back, turn the other addon on in the game's AddOns list and turn TonalUI off there.
2. Look at your own card: portrait, level, name, health and power. Hover it for the tooltip, right-click it for the menu.
3. Target a creature, a player, something dead and yourself. The bars should jump to a new target and glide when health changes.
4. Cast a spell, channel one, and move to interrupt one. The bar turns red for a moment, and the next cast looks normal.
5. Fight something, and change targets during the fight. No message "Interface action failed because of an AddOn" should appear.
6. Let your health drop below a quarter. The bar turns red. If you die, the card says Dead, then Ghost, and goes back to normal when you return.
7. Type `/reload` in the middle of a fight. The cards appear when the fight ends.
8. With a hunter or warlock, call, dismiss and swap your pet, also in combat. Set a focus with `/focus`.
9. Look at the round ends of the bars when a creature is almost dead. They should not look squashed.

## Casts, auras and signs

1. Target a creature that casts. Its castbar sits above its card. A cast that cannot be interrupted is gray with a lock.
2. Put a debuff on the target. It shows below the card with its time, with rounded corners. The whole icon must be there, and it fades clockwise as its time runs out. Hover it for the tooltip. Buffs follow after the debuffs.
3. Change targets quickly during a fight. The icons must always belong to the new target.
4. Signs at the portraits: crossed swords in combat, a moon while resting, a crown for the leader, a flag for PvP, a star for elite, a diamond for rare, a skull for a world boss. Put a raid marker on a target.
5. When a creature attacks you, your card gets a red outline. It goes away when the fight ends.
6. As a rogue, or a druid in cat form, five pills above your card show combo points.
7. As a hunter, a small face on the pet's card shows its mood.
8. When someone heals you, a lighter part shows behind your health for a moment.

## Party and raid

1. Join a party. Your group mates show at the left edge, you do not. Blizzard's party frames are gone.
2. Someone walks far away, logs out, dies or is attacked: faded, faded with "Offline", "Dead", red outline.
3. Start a ready check. Each card shows a check, a cross or an hourglass, and it goes away after a few seconds.
4. Turn the party into a raid, and back. Raid cards stand in columns, one per group. Blizzard's raid frames are gone, the raid panel at the left edge still works.
5. Invite, kick and move people to other groups while you are in combat. Every card must show the right person, without a "blocked" message.
6. As someone who can dispel, look at a raid member with a debuff you can remove. Its icon shows at the top right of the card.

## The pages for cards and castbars

1. On "Player and target", turn the portrait off and on, and try each kind of health text. The cards change at once.
2. Turn the focus off. A button "Reload to apply" appears. After it, the game's own focus frame is back. Turn it on again the same way.
3. On "Party and raid", in a party: show yourself, and stand the cards side by side. They move up, clear of the focus card.
4. Set "Raid order" to Role, reload, and join a raid. Tanks come first, then healers.
5. On "Castbars", turn off the icon, the time and the latency one by one while you cast.
6. Change the portrait and the dark theme during a fight. No error may appear. A short message says it applies when combat ends, and then it does.

## Moving

1. Type `/tonal move`, or use "Move frames" on the HUD page. The game dims and every part gets a box.
2. Drag a few boxes. They catch on the middle, on the grid and on each other. Hold Shift to switch that off.
3. Use the arrows and Reset on the small card, then "Reset all", which asks once more.
4. Leave with Done, and once with Escape. `/reload`: everything stays where you put it.
5. Start a fight while move mode is open. It closes, and no error appears.

Please send a screenshot with a target while casting, one of move mode, and any error message.

## Bags

The icon fonts changed, so restart the whole game first.

1. Open all bags. Each is a card of ours, left of the upright bars. Empty slots are plain tiles, other items have a ring in the color of their quality.
2. Click the picture of a bag. The game's menu opens, where you can also put all bags into one window. Try both.
3. Type in the field. Other items go dark, and the cross empties it. The button beside it cleans up the bags.
   With an ammunition, soul or profession bag: its empty slots show a faint picture of what fits, in a color of their own. In the bank too.
4. Pick up something new: its ring flashes until you point at it. Quest items have a golden ring, and those that start a quest a "!".
5. Use, move, split and sell items, also in a fight. No "blocked" message may appear.
6. Watch a currency: it stands in a line below the money.

## Inventory

Restart the whole game first, because there are new files.

1. Settings, page "Inventory": turn it on and press "Reload to apply". Open the bags: one window shows them all.
2. On the same page drag "Slots per row" from 10 to 20 with the bags open. The window follows at once and stays on the screen.
3. Type a word nothing matches in the search field. The slots give way to one line with "Clear search", and the window keeps its size. Press it: the slots are back, with running cooldowns.
4. Open the character window, page Currency, and tick "Show on Backpack" for one. It stands under the money at once. Untick it: the row goes. Point at a currency for its tooltip, and Shift-click it with the chat line open for a link.
5. In a fight: open the bags, search, clear, use a potion. No "blocked" message may appear.
6. Close the bags with a search open and open them again. The field is empty and all slots show.
7. Items stand in sections: equipment, consumables, trade goods and so on, each with a heading and a number. "Free slots" shows one slot with the number of free ones, and one more for an ammunition or profession bag. Is anything in a wrong section?
8. Drop an item on the free slot. Use up the last potion of a stack: its slot stays empty while the pointer is on the slots, and the sections close up when it leaves.
9. Hold Alt and click an item: a star, and again: a coin, and again: nothing. It must not be picked up or used. Move the pointer away: it goes to "Favorites" or "Junk". Try it in a fight, then use a potion.
10. The left button in the top row switches between the sections and one grid.
11. In one grid, wear bags for one kind of thing (ammunition, soul shards, herbs, enchanting, mining, leather). Each has its color: a strip under its slots, a faint picture on empty ones, and a line around its button below. Search for something: strips and empty slots step back.
12. Click the clean-up button and move onto the slots at once. No item may vanish. With a controller, choose it in the bag menu: every item stands under its own heading.
13. Right-click a bag below the slots and choose "Cleanup": the clean-up leaves that bag alone. Right-click it again to undo that. Set every bag so: the button says why nothing happens.
14. Lock an item by putting it in a letter, close the mailbox and the bags, and open the bags. The slot is not faded.
15. Turn on "Sell gray items", mark a gray item as a favorite and talk to a merchant. Nothing is sold, and one line in the chat says why.
16. At a merchant, sell a few things one after the other with right clicks. The next item must never slip under the pointer.

## Character window and game menu

New files and icons need a full restart of the game, not only `/reload`.

1. Open the character window. Worn items have a ring in the color of their quality, empty slots a faded drawing.
2. The portrait is round, without a white line above it.
3. Each group of values is a card with its name on a strip. Scroll to the end: the last line of each group is rounded below.
4. Open the other small tabs (sets, titles, pet) and the tabs beside the window. Fold and unfold a heading, also on the statistics page: its arrow turns at once.
5. Fold the right side away with the arrow at the top and open it again. The distance to the side of the window stays the same.
6. Click the small arrow beside a slot (hold Alt if you don't see any). The list has our look, the arrow turns around, and a click puts the item on.
7. On the sets tab press New Set. Pick an icon, type a name, press Okay. Then change it with the pencil.
8. PvP page: the round track fills with your progress to the next rank.
9. Reputation page: tick a box, then change the theme color. The bars keep the game's own colors.
10. Right click a trinket or another item you can use, also during a fight. It is used, and no message about a blocked action appears.
11. Equip a saved set. Then close and open the window during a fight.
12. Press Escape. The menu has our look each time it opens. Try Log Out and cancel it.
13. Turn both off on the settings page "Windows" and reload: the look of the game is back.

## Icons and notifications

New files and the changed icon fonts need a full restart of the game, not only `/reload`.

1. Look at icons in the settings list, quick settings and the status bar. Each sits in the middle of its circle or button.
2. Have a friend log in. The Battle.net toast stands above the chat card, with a person icon in a disc, not on the edge of the screen.
3. Ask someone to whisper you. A card shows below the status bar, in the middle, and goes after about 5 seconds. With the pointer on it, it stays.
4. Get four whispers quickly: three cards show, the fourth follows when one goes. A click or the cross closes a card.
5. The status bar arrow has a small red dot. Open quick settings: the list of notifications stands to its left and the dot goes. Clear one row with its cross, then all with "Clear all". Close quick settings by moving the pointer away from both.
6. In a fight, a whisper only goes to the list; a ready check still shows a card. Change a HUD setting in the fight: the list says it applies when combat ends.
7. Loot an item or earn an achievement. The game's toast has our dark card, no golden frame or glow, and stands below our cards.
8. Start a ready check yourself: no card. Have someone else start one: a card.
9. Point at the friends count on the status bar. Friends in this game come first, in class colors with level and zone; friends in the app or other games follow under "Elsewhere". Click: the friends list opens.
10. Point at the guild count (shield). The guild name, its message of the day and members online with class, level, zone, highest rank first. Click: the guild window opens.
11. The frames per second stand beside the latency and turn red below 20.
12. With quick settings open, move the pointer left of the list into empty space: quick settings closes.
13. Have a friend send a Battle.net friend request or a broadcast: the toast's icon changes (handshake, chat).
14. On the settings page "Notifications" move the cards to the top right, change the time, and turn kinds off. Turn the game's toasts off and reload: their own look and place are back.

## Bank

1. Open the bank. It should be a dark rounded card like the bags: the banker's round picture and "Bank" at the top, a close button at the right.
2. Below the title, the search field runs over the slots, with two buttons after it: a box (deposit materials) and clean-up at the end of the last column.
3. The slots look like bag slots: rounded tiles, colored rings, a "!" on items that start a quest. Empty slots are plain tiles.
4. Right-click an item: it goes to your bags. Drag one in and out, split a stack with Shift, and press clean up. None may say "Interface action failed".
5. At the bottom: bank bags you bought, a lock on the others, the price of the next one and the "Purchase" button, and your gold at the right.
6. With more than one page, the pages stand in a dark rail at the right of the window, with a pill behind the open one.
7. Type in the search field: what does not match goes dark.
8. Windows, "Bank" off, reload: the game's own bank is back.
9. Moving items (new, 2026-12-26). Have cloth or ore, a favorite, a class reagent, dynamite and a tool such as a runed rod in your bags. Click the box: only materials go, onto stacks in the bank first, and the chat says how many. Dynamite and a salt shaker have to stay; if they go, the subclass numbers in `Inventory/Rules.lua` are wrong.
10. Right-click the box and try all five entries, the last two with a search. With a reagent bag, materials you take out go there first.
11. Fill the bank: it says "The bank is full". Close the bank, start a fight, or pick up an item while it moves: it stops, and nothing stays on the pointer.
12. Afterwards right-click a potion in your bags and an item in the bank, also in a fight: none may say "Interface action failed".
13. With a controller, the box opens the menu instead of depositing. Right after a fresh login, "Take out materials" as the very first action finds everything.
14. `/dump C_Item.GetItemSubClassInfo(7, 2)` and `/dump C_Item.GetItemSubClassInfo(7, 3)`: they have to name explosives and devices (`Inventory/Rules.lua`). `/dump select(2, C_Container.GetContainerNumFreeSlots(5))` shows the family of the reagent bag.
15. Clean up the bags in the view by kind: the message appears, and its button shows one grid in the new order. If the order does not change there either, `/dump C_Container.GetBackpackAutosortDisabled()` and `/dump C_Container.GetBagSlotFlag(1, Enum.BagSlotFlags.DisableAutoSort)` (bags 1 to 4) say whether a bag is set to be ignored. Try it in a fight too.
16. The last place at the bottom of the inventory is for a reagent bag: put one in by dragging, take it out, right-click it. Its free slots do not count in the numbers below or in the status bar.
17. At a merchant who repairs, with "sell gray items" and "repair" on and less money than the repair costs: the gray items are sold, then the repair follows within two seconds.
18. In Messages search a first name, choose "Write to" and send a line: the window changes to the conversation with the whole name.

## Inspect

1. Inspect someone (right-click a player, Inspect). The window opens on the left as our dark card, with the round portrait, the name beside it and level and class below.
2. Gear: slots in our tiles with quality rings; empty slots show a faint picture. The model stands on the panel without the race picture. Hover the model: six small round buttons to zoom, pan and turn. They work.
3. Hover a slot: the item tooltip. Shift-click links the item.
4. Beside the window, a rail with three icons (person, swords, shield). The open page has a pill. Click each: PvP shows the rank ring filled in our color with the badge in it; Guild shows the tabard on a card, name, faction and members.
5. Inspect someone without a guild: the rail has only two icons and ends at the swords.
6. Inspect someone too far away: the game's faction crest shows instead of the model, in the middle.
7. Settings, Windows: turn "Inspect" off and reload. The game's own inspect window comes back.

## First-run setup

1. Log in with a character that has not seen it. After about three seconds the settings window opens on "Welcome to TonalUI", with the steps on the left and Back, Skip and Next at the bottom. In a fight it waits.
2. Pick a color and turn dark theme off and on: the window recolors at once.
3. Change the size and let go of the slider: the window and the HUD change.
4. Turn a part off, then go on. On the chat step press Next: a question comes first. Say yes: five tabs (General, Combat Log, Whispers, Trade, Loot). Trade chat shows in Trade, channels you joined stay in General.
5. The game settings show what the game has now. Turn auto loot on and loot something.
6. The last step says "Reload now" when a part changed, otherwise "Done".
7. Log in again: the setup does not come back. `/tonal setup` or the button on the About page opens it again. Closing it with the cross prints one line saying so.

## The settings window

1. Type `/tonal`. The settings window opens.
2. Press rows and buttons near their corners. The ripple should grow from the cursor and stay inside the rounded ends.
3. Look at corners, outlines, text and icons. Icons should be sharp pictures, not empty boxes.
4. Turn "Dark theme" off and on. Everything should recolor at once: off is stone grey with light words, never white. Empty slots, bars and class colors can be told apart in both.
5. Pick some swatches, then drag the color bar. The window should follow the cursor without stutter.
6. Drag "UI size". The window should change only when you let go.
7. Search for "dark" and click the result. The row should light up for a moment.
8. On Profiles, make a new profile, copy it and delete the copy.
9. Drag the window by its top, close it with Escape, and open it again. It should be where you left it.
10. Open it from the addon button at the minimap, and from Options > AddOns > TonalUI.
11. Change the game's own UI scale. The window should keep its size.

## Every control

Type `/tonal gallery`. The page shows each control in each state. Type it again to hide the page.

## After the improvement pass

1. `/tonal setup`, press Next, then Skip. Type `/tonal`: it opens on Appearance, not on a setup step.
2. `/tonal move`: the upright bars are marked with their number. Turn on bar 6, make it large and drag it away: bars 4 and 5 move at once.
3. `/tonal bind`, then `/tonal move`: bind mode closes.
4. Drag a slider in `/tonal`, press Escape with the mouse button still down and move the mouse: the option stops changing.
5. Post a notification (a whisper with Messages off, for example) and keep the pointer away: it leaves by itself. Let more than three come in, clear the list, close a card: no old one follows.
6. Messages on: open a conversation, hide the interface with Alt+Z, get a whisper, show it again: the whisper is there and counts as read. The "New messages" line stays above the first new one.
7. In a raid, or a party without portraits, do a ready check: the sign does not cover the names.
8. Hold a button of the Escape menu down: it gets lighter.
9. With nameplates showing, change the game's own UI scale without a reload and click the outer edges of a nameplate. The bag numbers keep their size.
10. Messages off, after `/reload`: hit a creature and in the fight type `/s test`. That is how it is without the click. After the fight whisper yourself (`/w` and your own name), click the card, press Escape. Hit a creature and in the fight type `/s test`, `/cast` with a spell and `/target` with a name. Which of them is refused, and does it end with the fight or only with `/reload`? With a controller, does the game complain already when the card is clicked in a fight?
11. Log in with old, unread mail. Does a "New mail" card appear?
12. Open a conversation of a few hundred messages. Does the game stall for a moment?
13. Only if step 10 was refused something after the click, or the game complained: whether a real link of the game can take the place of that click. Make a macro of the line below, `/reload`, hit a creature and type `/s test` in the fight. After the fight run the macro (the game may ask first whether you want to run scripts): a white box appears and stays until `/reload`. Click it close to its upper edge, then close to its lower edge: does the typing field open each time? Press Escape, hit a creature and type `/s test`. Is that refused too? With a controller, click the box in the fight as well: does the game complain?

   ```
   /run local f=CreateFrame("Frame",nil,UIParent,"InlineHyperlinkFrameTemplate")f:SetAllPoints()local t=f:CreateFontString(nil,nil,"GameFontNormal")t:SetAllPoints()t:SetText("\124Hplayer:Test Test\124h\124TInterface/Buttons/WHITE8x8:60:300\124t\124h")
   ```
14. A shaman with a controller: the totem bar stands among the controller buttons. Move it above them in Edit Mode: your castbar and cards keep clear of it.
15. Messages off and quick settings open: whisper yourself. It appears in the list, and no card falls on the screen. Then close quick settings and start a ready check yourself in a group: nothing tells you of it.

## After the Material 3 pass

Close the game completely first: there are new files.

1. `/tonal gallery`: click quickly on a few buttons. A circle grows from the pointer to the edge and fades, also after a short click. The corners stay as they are.
2. Hold a button, move the pointer off it and let go. Nothing stays lit.
3. Switches: the handle glides, with a soft disc around it under the pointer.
4. Look at the corners of the settings window, quick settings, the Escape menu and the cards on the screen, on snow or sand. The shadow follows the corners and shows no dark edge beside them.
5. Open the settings in German at UI size 140%. No button or row is cut off or lies on another.
6. Delete a profile: the dialog is as wide as its words. Escape closes it.
7. Turn the wheel in a long settings page, slowly and fast. It follows at once and does not swing past the end.
8. Bars that show under the pointer: they fade in and out evenly.
9. Options, "Reduce motion": everything jumps to its place.
10. Character window, bags, bank and Escape menu: titles, corners and lit buttons match each other. Hold down the arrows of the item list, the model buttons and "New set": each gets lighter.
11. Open the bags and the character window in a fight and click through them. No "blocked" message may appear.
12. Move the experience bar with `/tonal move`: the upright bars follow a moment later, not on every step.

## Friends, guild and conversations

Turn Missive off and `Conversations window` on for steps 4 to 9.

1. Point at the friends and the guild item in the status bar. A card opens below. Move onto the card: it stays. Move away: it closes.
2. Click someone who is online. A conversation opens, or the chat field with their name while Messages is off. Right-click someone in this game: they are invited.
3. Do step 1 and 2 in a fight. No "blocked" message may appear. A click on the item itself still opens the game's window.
4. `/tonal messages`, then type part of a name in the search bar: conversations, friends and guild members show, and at the end "Write to ...".
5. Write to someone you have no conversation with. The first message has to reach them, also with a surname.
6. Right-click a conversation: pin it, then delete it. Escape closes the question first, then the window.
7. Look at the head of a conversation with a friend: level, class and place are right, also a while after they moved.
8. Right-click a player in the world, in the group and in the friends list: "Open in Messages" is there. Then invite someone from the same menu: it must still work.
9. Key bindings, AddOns: set the key for the conversations and press it, also in a fight.

## The game's windows

Close the game completely first: there are new files. Options, Windows turns each of them off on its own.

1. Friends: the dots lie inside the cards, search and Filter are equally high, invite buttons are ours, also dimmed. Scroll down and up: nothing is left over from another row. Look at the raid tab too.
2. Guild without a guild: round portrait, blue "Join or Create Community", a panel on both sides. With a guild: chat, member list, information.
3. Map: title beside the book, the button for the large map looks like the close button. Make it large and small again, also in a fight. Search field, number of quests and gear are on one line. Open a quest with rewards.
4. Look at another zone: do the ornaments at the corners of the map change with it? If they stay, they are part of the window.
5. Talk to someone with a quest, close the window, then open the same quest in the log. The text is readable both times. Again with "Quests and conversations" off, and with the map off.
6. Spellbook and talents: spend a point and take it back, change the set, cast from the book, drag a spell onto a bar. Also open them for the first time in a fight.
7. Professions: names are complete, bars match their numbers, also after closing and opening. Craft something, also several at once.
8. Merchant: buy, sell, buy back, repair. Trade with someone: items on both sides, accept.
9. Mail: read a letter, take what is in it, send one with an item and money. Open the mailbox for the first time in a fight if you can.
10. Looking For Group: every page, choose roles, list yourself and take it back, search, whisper and invite someone, look up who is online.
11. In all of them no "blocked" message may appear, and no text throws a shadow except on colored bars.
12. Open the damage meter and fight, alone and in a group: every player has our class icon, during the fight and after it. A click on a row: the spells keep their own pictures.
13. Character window: the round picture is our class icon, on the other pages your face, whole. Spend a talent point with the window open: the icon stays. The cooldown settings show it too.

## Auras, icons and coins

Close the game completely first: there are new files.

1. Target someone with many buffs. The first icon starts where the card starts, the eighth ends where it ends, with even gaps. The same for debuffs over a nameplate, also after changing the width of nameplates.
2. Party cards side by side: debuffs lie below each card, from end to end.
3. Every icon in a button, a switch and a tab stands in the middle, and none shows as three dots.
4. Switches, color swatches and portraits have smooth round edges.
5. Gold, silver and copper are our flat coins: in the bags, at a merchant, in the mail, in tooltips and in the status bar.
6. Class icons are the new set on cards, nameplates, in Messages, in the friends and guild cards and in the group finder.
7. With guild names on, a friend's guild is smaller and grey below the name.
8. Looking For Group: tank, healer, damage and newcomer have our round icons, on your own page, in the list and in its tooltip. The boxes to tick work.
9. Target a warrior or rogue out of combat: the empty bar begins at the same place as the health bar.

## After the second improvement pass

1. Go into a dungeon with `/console scriptErrors 1`. Open Looking For Group, search, and point at a listing. Then point at the guild item in the status bar. No error may show.
2. Whisper with someone in our messages window for a while. New lines appear at once, in order, none twice.
3. Fight someone who casts: the castbar of your target has its icon under the portrait, and bar and name end where those of the card do. Your own castbar ends before the debuffs of the target.
4. In a group: debuffs of a member stand in two rows of two beside the card and touch nothing else.
5. Run `/tonal setup`, go two steps on, press Alt+Z twice. The setup is still at its step.
6. In a fight, change an option of the game on our pages, such as the time of messages. The switch stays, and it applies after the fight.
7. Accept a quest from someone with the quest log open beside it, then close either. The text is light on our card and dark on the game's paper, never the other way round.
8. Out of combat, with an enemy nameplate and a debuff on it, type `/run local p=C_NamePlate.GetNamePlates()[1] print(p.unitFrame.card.auras:IsProtected())` and tell us the answer.

## Healing on party and raid cards

1. As someone who can remove debuffs, in a party and in a raid: when a member gets a debuff you can remove, the card gets a line in its color (magic, curse, poison, disease). It goes when the debuff goes. A debuff you cannot remove gives no line.
2. Do that during a fight, and also while someone joins or leaves. The line stays with the right person.
3. As a priest, druid, shaman or paladin, cast your heals over time on a member. They show on the lower edge of the card, only yours, and darken as they run out. Tell us which of your spells are missing.
4. Let someone use a strong protection, such as Shield Wall. It shows on the portrait, in a raid left of the debuff. Tell us which ones are missing.
5. Turn each of the three off under "Party and raid", "Healing", once out of combat and once in it. In combat the change comes after the fight.
6. With a macro using `[@mouseover]`, point at one of these icons on a card and use it. It must reach the member. The icons on a card have no tooltip any more, for this reason.
7. Let a member with such a debuff be attacked. The red line for threat shows inside the colored one.

## Windows straightened

1. Talk to a quest giver and open a merchant and a trainer. The X stands on the line of the title.
2. Put several items up for auction in one go. Bar, icon and X stand on one line.
3. Report a player. The text does not touch the left edge of its field.
4. At a merchant look at a rare item, at a trainer at something you cannot afford. The colored words are easier to read on the darker cards.

## If something looks wrong

Type `/tonal test` for the bare drawing test. It helps to tell whether a shape, a font or a control is at fault.

Please send a screenshot of `/tonal` and one of the gallery, taken while a ripple shows if you can, and any error message.

## Class resources and nameplates

1. **Rogue, or druid in cat form:** hit an enemy. The points show above your card and below the plate of the target. Take another target: the row moves there. Let the enemy cast: its castbar stands below the points.
2. **Shaman:** drop totems. Four pills above your card in the color of the element drain with the time left. Point at one for its name. Replace one, let one run out, use the recall.
3. **Druid:** go into bear and cat form. A third, blue bar shows your mana. It goes away outside a form.
4. **Crowd control:** a stun, fear or sheep, from you or from someone in the group, shows left of the plate with its time. Also try an enemy whose plate appears in the middle of a fight.
5. **Buffs to remove:** with a priest, shaman or mage in the group, an enemy that buffs itself shows that buff at the right end of the row.
6. **Casts:** below a castbar stands whom the spell is meant for. The line around it is red when that is you.
7. **Group:** health bars are blue when all is well, yellow and orange when you are about to pull, red when you did. As a tank blue means you hold it.
8. Turn each of these off under Nameplates and Player and target, also in a fight. There must be no error.

## Questie's tracker

Needs Questie. Do `/reload` first.

1. Quests lie on a dark card, zones and the list have pills, and texts use our font. Nothing overlaps, also with long objectives.
2. Click the pill of the list, of a zone and the arrow of a quest: each folds and opens, and the card follows.
3. Click the round button beside a quest: it lights up and the map shows that quest. Click again to end it.
4. With a quest item: use it from the tracker in and out of a fight. No "blocked" message.
5. In a fight, get progress on a quest: the numbers change and keep their color.
6. Hold Ctrl and drag the tracker, then change its text sizes in Questie's options.

## LayerWeaver

Needs a LayerWeaver newer than 1.0.0. Do `/reload` first.

1. Open it with `/lw`: a dark card with the sign of two layers, a rail with two tabs, pills for the buttons. Nothing of the game's metal frame is left, no text is cut.
2. Your own layer lies on a colored strip, layers of this zone have two arrows on the right.
3. Press Swap Layer: the arrows on it become an hourglass, on the small bar as well. In the host's group both show a door with an arrow.
4. Open the options: point at a row, it lights up as a whole. Click a few.
5. Drag the window and the small bar, `/reload`: both are where you left them.
6. Change our color in the settings while the window is open: its texts and signs change at once.
7. The minimap button in our tray has the sign of layers and opens the window.
8. Turn off LayerWeaver under Windows and reload: it has its own look again.

## Lists of spells on the action bars

Do `/reload` first.

1. Put a list on a flat bar and on an upright one (hunter: tracking or aspects; mage: portals). A small light arrow stands beside the button, clear of the icon. It goes while the list is open.
2. Click it: round icons as large as those of the bar lie on a card. The flat bar opens up, or down when it stands in the upper half. The upright one opens to the middle of the screen.
3. With one list open, click another: the card fits the new one at once. Cast from it: it closes.
4. Do the same in a fight. No "blocked" message may appear.
5. Move the bar to the other side of the screen: the arrow and the list turn.

## Reminders and old ranks

Do `/reload` first.

1. Outside of a fight, end one of your own buffs (armor, aspect, aura, shield). After a moment its icon stands above the castbar. Click it: the buff is on you, also with a friendly target, and the icon goes.
2. Start a fight while the row shows: it goes at once, without a "blocked" message. It also goes on a mount and on a flight.
3. Rogue: carry poisons and have none on the weapons. One icon for each hand; a click puts the poison on the right one.
4. Hunter: dismiss the pet. Nothing shows until a fight begins, then one icon calls it, also with a click in the fight, and goes once the pet is there. Let the pet die: after the fight the icon revives it. Warlock: the demon you summoned last is offered.
5. In a dungeon with a sharpening stone or oil in your bags and nothing on the weapon: its icon shows, outside it does not.
6. Move the row in move mode, and turn each part off under Buffs.
7. Put an old rank of a spell on a bar: a small arrow stands in its lower left corner, and the tooltip says that you know a higher rank. Put the highest rank on any bar: the arrow goes.

## Callboard

Needs Callboard 0.9.2 or newer. Do `/reload` first.

1. Open it with `/cb`: a dark card, no stone and no metal frame. Search for dungeons: each row is a card, and no text is cut or lies on another. Choose a row: a line stands around it. Ask a group: "Asked" stands there without a button.
2. Compare roles with the tooltip of a row: a shield, a cross, two swords for damage up close and a bow from afar. Open places are grey.
3. Drag the corner at the bottom right as wide as it goes: class icons appear below the roles. Then as small as it goes: "New", size and buttons still have room.
4. Leave it open for a minute and scroll: icons and fonts stay ours. After three minutes, or when you change what you look for, Search is filled with our color.
5. Set two filters: the arrow in Filters becomes a cross. Click the cross: the filters are gone and the arrow is back.
6. Fold and open a section. Choose something with no results: the text and its button stand in the middle.
7. List or post, then a chat channel: the box to write in is a dark card, and the line around the field shows while you type. Escape closes it.
8. Open the game's group finder: the pin below the three tabs stands on the same rail and opens Callboard.
9. Turn on Alerts with an activity picked and wait for one: the toast lies on our card, and its picture is round. The minimap button is in our tray.
10. Open Callboard for the first time during a fight, and once with a controller: no error.
11. Turn off Callboard under Windows and reload: it has its own look again.

## Contrast, flights, quests and summons

Do `/reload` first.

1. Under Appearance set Contrast to medium, then high, in the dark and in the grey theme. Read the settings, the cards, the bags, chat and quick settings: no text or sign disappears.
2. Fly somewhere. The card above the castbar names the place and counts up. Fly the same way again: it counts down, and the bar fills. Point at the place on the flight map before: its tooltip has a line with the time.
3. Take a flight over several stops: the card stays until you land. Ask to land early: the card says so, and the time is not kept. A `/reload` in the air ends the card until the next flight.
4. With a controller, fly once from the flight map: same card.
5. Under Helpers turn on Accept quests and Hand in quests. Take a new quest, one from someone with several, and hand one in. With Shift held nothing happens by itself. A quest with a choice of rewards, a repeatable one and one that costs money wait for you.
6. Let someone in your group share a quest: it waits for you. Open an escort quest with the helper on: it waits for you too.
7. Turn on Accept summons: after 5 seconds you are summoned. Click Decline before that: you are not. In a fight it waits for the end.
8. With both pictures from `Extras` in `_forever_/Interface/Tooltips` and the game restarted: say something in a dungeon. The bubble is dark and round, its tail touches it, and no old metal edge is left at the sides.
9. Copy `Extras/Interface` into `_forever_` and restart the game. Point at a buff beside the minimap: the tooltip is dark and round without the game's metal edge, and its corners meet the sides. Look at a small box of the game too, such as the one with the list of a dropdown.
10. Double-click `Extras/Install pictures.bat`, choose 3 and restart the game. On the login screen, look at both boxes, the check box, and each button at rest, pointed at, pressed and disabled. Enter a wrong name for a message. Then look at creating a character: nothing is cut off, torn or green.
11. On the character screen: the bar at the top is one piece with round lower corners, and each of its buttons lights up. Point at a card and choose it: a light line stands around it. Drag one to another place. Point at, press and disable the buttons for deleting, hiding gear and turning. Type in the search box: its lines are thin. The list and the panels for a new character are dark with a thin line and round corners, no bronze is left, and no square corner sticks out. The signs of the factions are ours, in full color on the chosen card and dimmed on the others. With more characters than fit, drag the scroll bar.
12. Change the realm: the window is one dark panel, the heads of the columns have an arrow, the chosen realm is easy to read, and the tabs hang from the lower edge. Then create a character: flags, logos, the frames around races and classes, the figures for the body, our class icons if `Tools/make-class-icons.py` was run (the portraits of the races are unchanged), and on the next page the round icons, lists and colors.
13. In the world, open the game menu and a message such as the one for deleting an item: with and without our skin, nothing is torn.
14. Turn on Accept resurrections and let someone of your group raise you after a fight. There must be no "blocked" message.
