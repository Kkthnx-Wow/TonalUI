# Material 3 roadmap

Date: 2026-12-21. The audit's plan had five batches. This is what is done and what is left.

## Done in code and tests, not yet seen in the game

1. Shared controls on their tokens: buttons, chips, list items, slider, switch, text field, dialog, snackbar, disabled containers.
2. Shape scale 0, 4, 8, 12, 16, 28 and full everywhere; no corners that change while pressed.
3. One set of window constants where the game's frames allow it, and three shadow levels in `Controls.Elevate`.
4. Movement on durations and easings (`Motion/Tween.lua`) instead of springs.
5. Gallery with icon buttons, held states, shadow levels, all type roles and the night colors.

The steps to try are in `docs/in-game-test.md`, "After the Material 3 pass".

## Left, in this order

1. Go through that list in the game, at 1080p and one larger screen, with UI size 80% and 140%.
2. Line height for texts of several lines (dialogs, notifications, tooltips) through `FontString:SetSpacing`. First measure in the game how far apart Roboto's lines stand without it.
3. Gallery: tooltip, search bar and color picker, and a row with long German words.

## Needs the owner

- Should the game's windows follow the HUD setting "Card opacity"? Today they do and are a little see-through.
- The compact rail of 60 beside the character window and the bank, or Material's 80?
