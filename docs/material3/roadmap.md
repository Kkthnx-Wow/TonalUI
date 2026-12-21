# Material 3 roadmap

Date: 2026-12-21. Deliverable 10. Order: what players see most, smallest risk first. Each step is one change with tests, the gallery updated, and an in-game check list. Nothing here is done yet unless marked.

## Batch 1: confirmed token fixes in shared controls (small, low risk)

1. `Controls.DisabledContainer` 0.10 → 0.12 (Base.lua:17).
2. Buttons: side padding 24 (16 on the icon side), icon 18, text button 12; outlined line in `outline`.
3. Filter chip: unselected line `outline`; a disabled state.
4. Outlined text field: focused line 2.
5. List item: two lines 72, vertical padding 8.
6. Slider: value bubble 12 above the handle. Re-read `SliderTokens.StopIndicatorColor`.
7. Dialog max width 560 (min 280); snackbar max 600 with token padding.
8. Remove the pressed corner morph (buttons, icon buttons, quick-settings tiles); the pressed layer and ripple stay.

Effect: buttons get wider (padding 24); check every page and window that lays buttons out, in German.

## Batch 2: shape scale

9. Window cards 20 → 16 (large) for Character, Bags, Bank, Minimap and Tray; settings main pane 20 → 16; game menu 24 → 28 (it is a dialog); MoveMode toolbar 32 → 28.
10. Off-scale radii 5, 9, 10, 13, 14, 17 → the nearest step, or full where the part is a pill; check box 4 → 2; settings card 16 → 12.

## Batch 3: one set of window constants

11. Shared values in `T.Look`/`T.Character`: edge, title size (a type role), rail (decide: 80/56×32 or a recorded compact 60/52×32), icon 24, search height and gap, quest gold.
12. Elevation table Level1–5 → shadow size and alpha; every `Controls.Shadow`/`HUD.Backdrop` names a level.

## Batch 4: motion to baseline (largest change; needs the owner's yes)

13. Keep the `T.Spring` interface and its single driver, but drive it with duration + cubic easing tokens (short1 … extraLong4; standard, emphasized decelerate/accelerate). Map each of the uses listed in the audit to a duration and easing from `motion.md`, and write the mapping down there before the code changes (state layers, switch handle, overlays entering with emphasized decelerate and leaving with emphasized accelerate); scroll glide stays physical (WoW-specific, recorded). Drag (`Motion/Drag.lua`) is direct manipulation and stays.
14. Tests: durations end exactly, reduce-motion jumps, no OnUpdate while idle.

## Batch 5: states, type and gallery

15. Focus indicator for switch and slider (secondary, as the tokens say).
16. Line height through `SetSpacing` for multi-line roles (body text in dialogs, notifications, tooltips).
17. Gallery: static hover/pressed/focus samples, search bar, tooltip, color picker, all 15 type roles, surface and night roles, both themes side by side, a German long-label row.

## Needs the owner

- Batch 4 (motion): approve replacing springs with duration/easing.
- Should the game's windows follow the HUD "Card opacity" setting (today they do)?
- Rail size: M3 80 wide, or keep the compact 60 as a WoW adaptation?
