# Controller test

This takes about twelve to fifteen minutes. You need your controller, and the mouse and keyboard next to you. The test window is ugly on purpose, and it changes some colors of the game. A `/reload` puts them back.

Four things to know first:

- **Fight something easy**, far below your level. In steps 3 and 4 your controller buttons may stop working in the middle of a fight.
- **If the controller is stuck:** click with the mouse on the open world. If that does not help, press Enter, type `/reload` and press Enter again.
- **If the game asks whether to disable TonalUI**, choose "Ignore". Then carry on. The test has written it down.
- **At the top of the test window it says "Blocked or refused: 0".** Look at it at the end of every step.

Each line has its own buttons. **Try** starts it. **Works** and **Failed** are your answer. Line 1b has no Try, because it starts with line 1. Some answers fill in by themselves and say "(seen)". If one of those is wrong, press the right button. If you are not sure, press nothing.

**Failed** is always taken once you pressed Try. If you had to type `/reload` because something was stuck, press **Failed** after it on the line that went wrong, before you press Try again. In a fight the test window only comes back when the fight is over. **Works** on lines 4 and 5 is only taken when the test saw it happen in a fight.

"Try" only works outside a fight. Click the test window with the mouse.

## Before you start

1. Type `/reload`.
2. Switch to the controller, so that the game shows its controller buttons.
3. Put some cheap food or water into the first slot of your backpack.
4. Type `/tonal pad`. The test window opens at the upper left. If it covers the controller buttons, drag it away. "Fold" makes it small.

## 1. Sizes

1. Press **Measure**. You have 30 seconds.
2. Hold the left trigger for two seconds, then the right one, then both, then LB.

## 2. Buttons and wheel (lines 1, 1b and 2)

1. Press **Try** on 1 and on 2. The square controller buttons turn green, the round ones blue. Parts of a button may be lighter, for example while you press it.
2. Press the triggers a few times and change the page.
3. Fight an easy enemy. Use the triggers and cast with different buttons. If you have a spell that opens a wheel, open it for the first time in this fight. Go over its spells with the right stick and let go on one to cast it. Then open the wheel once more.
4. After the fight, answer three things, each on its own:
   - **1:** did the buttons stay green and blue, without a bronze frame coming back, even for a moment? Short effects while you cast do not count.
   - **1b:** did every button cast its spell?
   - **2:** were the spell icons in the wheel green, with a dark green plate behind them, both times? And did the spell work? Other parts of the wheel may look as always. No wheel? Leave it empty.
5. Look at the number at the top. If it is still 0, type `/reload` and go on with step 3. The test window comes back by itself.
6. If it is not 0, type `/reload`, press **Try** on 1 only, and fight once more. Type `/reload` again, press **Try** on 2 only, and open the wheel in a fight. Answer again each time, before the `/reload`. Then type `/reload` a last time.

## 3. A window with the controller (lines 3, 4 and 5)

In this step, **do not click on the open world** with the mouse, unless the controller is stuck. That takes the controller away from the test. If it happens before the fight, press **Try** again.

1. Press **Try** on 3. A small purple window opens at the top. Move the mouse pointer away from it.
2. Go to "One" with the d-pad and press A. Do the same with "Two". Line 3 then says "works (seen)". If you cannot get there, press **Failed**.
3. Press B. The purple window should close.
4. Stand near an easy enemy that attacks by itself (its name is red). Press **Try** on 4, then on 5. The purple window is open again. Leave it open.
5. Your action buttons do not work now. That is right. Walk up to the enemy with the left stick and let it hit you.
6. As soon as the fight begins, use your action buttons with the controller. Fight for at least five seconds. The purple window disappears after two seconds.
7. After the fight, answer 4. **Works:** your action buttons worked as soon as the fight began. **Failed:** they did not. If you had to `/reload` in the fight because the buttons stayed dead, press Failed after it. If Works is not taken, the window had lost the controller before the fight. Do 4 again.
8. Wait three seconds. Line 5 fills in by itself. If it stays empty, press **Try** on 5 again and fight a little longer.
9. If the number at the top is not 0, type `/reload` and repeat 4 alone. Then type `/reload` and repeat 5 alone.
10. Type `/reload`.

## 4. An item (line 6)

Again, do not click on the open world.

1. Press **Try** on 6. The purple window shows your food. Move the mouse pointer away.
2. **6:** go to the food with the d-pad and press A. It should hang on the pointer. Press A again to put it back. Answer 6.
3. Press B, then type `/reload`.

## 5. Colors in other places (lines 7, 8 and 9)

1. Make sure you have a buff. Press **Try** on 7, 8 and 9.
2. **7:** go into the chat with the controller. The bar with the hints below it should be dark blue with green words. Use one or two of its buttons.
3. **8:** your first buff should have a pink border around its icon.
4. **9:** open Edit Mode. It should be dark blue. Move something, move it back, and leave without saving. Then open the game's options. The title should be green.
5. Fight one easy enemy.
6. Answer 7, 8 and 9. **Works:** the color was there and everything still worked. **Failed:** one of the two was not so. Then write one word for that line into your message: "color" if the color was missing, "function" if something did not work.
7. If the number at the top is not 0, type `/reload` and press **Try** on 7 only. Do its step again, fight once, and answer. Do the same with 8, then with 9, each after a `/reload`.

## 6. The pet button (line 10), only as a hunter or warlock

1. Type `/reload`. Have your pet with you, and do not open its spell wheel.
2. Press **Try** on 10. Let the pet attack an easy enemy. In that fight cast, jump and use the triggers.
3. **Works:** the pet button flashed, no error came, and all buttons worked. **Failed:** one of these was not so.

## 7. Send the log

1. Press **Select log**, then Ctrl+C. Paste it into your message with Ctrl+V.
2. Type `/reload` once more. This also saves the log in a file, in case copying did not work:

   `World of Warcraft\_forever_\WTF\Account\<your account>\SavedVariables\TonalUI.lua`

   `<your account>` is a folder with a number. If there are several, take the file that was changed last. The log is in the part called `padProbe`.
3. Type `/tonal pad` to switch the test off, then `/reload`. The log stays in the file.

If something odd happened, write it down in your own words too. That helps as much as the log.
