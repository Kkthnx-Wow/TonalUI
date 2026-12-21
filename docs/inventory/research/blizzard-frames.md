# Bag and bank windows on WoW Forever (16001): Blizzard code evidence

Root `B` = `D:/Games/World of Warcraft/_forever_/BlizzardInterfaceCode/Interface/AddOns`.
`P` = `B/Blizzard_UIPanels_Game`. Line numbers are from these files as read on 2026-12-21.

## 0. Which files load on Forever

`P/Blizzard_UIPanels_Game.toc`:
- `[Family]\ContainerFrame.lua [AllowLoadGameType mainline]` (118) **and** `[Game]\ContainerFrame.lua [AllowLoadGameType camelot]` (119), plus `[Family]\ContainerFrame.xml` (124). On Forever this is `Mainline/ContainerFrame.lua` + `.xml`, then the 9-line `Camelot/ContainerFrame.lua`.
- `[Family]\BankFrameTemplates.lua/.xml [AllowLoadGameType mainline]` (137, 139) load; `[Family]\BankFrame.xml [AllowLoadGameType mainline] [ExcludeLoadGameType camelot]` (140) does **not**; `[Game]\BankFrame.lua` / `.xml [AllowLoadGameType camelot]` (138, 141) do. `BankFrameRegistration.lua` (142) loads for all.
- The pattern `[AllowLoadGameType mainline] [ExcludeLoadGameType camelot]` (e.g. 44, 140) shows camelot is part of the mainline type, so plain `mainline` files also load on Forever.
- Camelot differences in this area:
  - `Camelot/ContainerFrame.lua:1-10` overrides only `ContainerFrame_UpdatePortraitPosition` and `ContainerFrameItemButtonMixin:ShouldUseBagIconForEmptySlot` (returns `self:IsCombined()`).
  - `Camelot/BankFrame.xml/.lua` is a different bank window (see 4).
  - `Blizzard_MainMenuBarBagButtons/Camelot/*` adds the key ring (`KeyRingMixin`, `PutKeyInKeyRing`, `GetKeyRingSize`, `Camelot/MainMenuBarBagButtons.lua:47-94,178-184`).
  - `Mainline/ContainerFrame.lua:10-12,79-81` counts a keyring container frame when `C_ActionBar.ShouldShowKeyring()`.
- `API docs` (`B/Blizzard_APIDocumentationGenerated`) are one shared folder, not split by game type. Treat a doc entry as a hint and check the call in the game.

## 1. Item buttons

### ItemButton intrinsic
- `B/Blizzard_ItemButton/Shared/ItemButtonTemplate.xml:4`: `<Button name="ItemButton" registerForClicks="LeftButtonUp, RightButtonUp" mixin="ItemButtonMixin" intrinsic="true">`. It is a plain Button: not SecureActionButton, no `protected` attribute. Post scripts are at 68-71 (`PostOnLoad/PostOnShow/PostOnHide/PostOnEvent`).
- `ItemButtonMixin:SetMatchesSearch` (`Shared/ItemButtonTemplate.lua:49-52`) stores `matchesSearch` and calls `UpdateItemContextOverlay`.
- `PostOnShow` registers `ItemButtonUtil.Event.ItemContextChanged` if the button has `GetItemContextMatchResult` (22-29).
- Base `SetBagID`/`GetBagID`/`GetSlotAndBagID` are at 247-257.

### ContainerFrameItemButtonTemplate
`P/Mainline/ContainerFrame.xml:77-169`:
- Definition: `<ItemButton name="ContainerFrameItemButtonTemplate" mixin="ContainerFrameItemButtonMixin" inherits="EnchantingItemButtonAnimTemplate" hidden="true" frameLevel="10" virtual="true">`, size 37.
- Children: `IconQuestTexture`, `UpgradeIcon`, `flash`, `NewItemTexture`, `BattlepayItemTexture`, `BagIndicator`, `ExtendedSlot`, `JunkIcon`, `Highlight`, `EmptyBagIcon` and `Cooldown` (`$parentCooldown`).
- Scripts (159-168):
  - `OnClick`, `OnLoad`, `OnLeave`, `OnHide`, `OnDragStart`, `OnReceiveDrag` and `OnAttributeChanged` call the mixin method of the same name.
  - `OnEnter` calls the global function `ContainerFrameItemButton_OnEnter`. The XML comment on that line says "Tutorials hook this".

Mixin in `P/Mainline/ContainerFrame.lua`:
- `OnLoad` (1649-1681): `RegisterForClicks("LeftButtonUp","RightButtonUp")`, `RegisterForDrag("LeftButton")`, `UpdateTooltip = OnUpdate`, `SetItemLocationCallback`.
- `OnClick(button)` (1683-1699): an AUTOLOOTTOGGLE right-click on a lootable item counts as a normal click. A modified click goes to `OnModifiedClick`, any other to the global `ContainerFrameItemButton_OnClick(self, button)`.
- `ContainerFrameItemButton_OnClick` (1503-1622):
  - Left button:
    - Targeting spell (`SpellCanTargetItem`/`SpellCanTargetItemID`): `C_Container.UseContainerItem` (1508-1510).
    - Cursor holds guild-bank money: `WithdrawGuildBankMoney`. Cursor holds money: `DropCursorMoney` (1511-1516).
    - Cursor holds a merchant item: extended-cost or high-price confirm, otherwise `PickupContainerItem` (1517-1524).
    - Otherwise: an account-bank refund confirm popup, or `C_Container.PickupContainerItem` then `MerchantFrame_SetRefundItem` (1525-1541). Then `StackSplitFrame:Hide()`.
  - Right button:
    - Merchant open: blocked on the buyback tab, or `ContainerFrame_GetExtendedPriceString` shows a confirm (1544-1552).
    - AuctionHouseFrame `SetPostItem`, AzeriteRespec, Runeforge (1554-1570).
    - None of Bank/GuildBank/Mail/Auction/Trade/ItemUpgrade/… open: relic socket or mount equipment into CollectionsJournal (1571-1598).
    - Finally: account-bank refund confirm, or `ItemButtonUtil.MarkItemSelectionFromBag()` + `C_Container.UseContainerItem(bag, slot, nil, BankFrame:GetActiveBankType(), false)` (1601-1614).
  - At the end, `EventRegistry:TriggerEvent("ContainerFrameItemButton.OnItemClicked", self)` (1620).
- `OnModifiedClick` (1781-1814): EXPANDITEM leads to Azerite or `SocketContainerItem`. Then `HandleModifiedItemClick(C_Container.GetContainerItemLink(...), itemLocation)`. Then SPLITSTACK opens `StackSplitFrame:OpenStackSplitFrame(itemCount, self, ...)` with `self.SplitStack = SplitStack`, which calls `C_Container.SplitContainerItem` (1777-1779).
- `OnDragStart` → `self:OnClick("LeftButton")`; `OnReceiveDrag` → `OnDragStart` (1830-1836).
- `OnEnter` (1705-1719):
  - Calls `OnUpdate`, then `ArtifactFrame:OnInventoryItemMouseEnter` and `SetCursorHoveredItem(itemLocation)`.
  - Fires `EventRegistry` event `"ContainerFrameItemButton.EnterButton"`.
- `OnUpdate` (1735-1775): `C_NewItems.RemoveNewItem`, `GameTooltip:SetBagItem`, compare tooltip, `C_Container.ShowContainerSellCursor` when selling is possible.
- `OnLeave` (1721-1733): `ClearCursorHoveredItem`, then the event `"ContainerFrameItemButton.ExitButton"`.
- **Bag id handling** (1824-1851):
  ```lua
  function ContainerFrameItemButtonMixin:OnAttributeChanged(name, value)
      if name == "bagid" then self.bagID = value; end end
  function ContainerFrameItemButtonMixin:SetBagID(id)
      if self.bagID ~= id then
          -- Prevent bagID from tainting all interaction with items through attributes
          self:SetAttribute("bagid", id); end end
  function ContainerFrameItemButtonMixin:GetBagID()
      return self.bagID or self:GetParent():GetID(); end
  function ContainerFrameItemButtonMixin:GetSlotAndBagID() return self:GetID(), self:GetBagID(); end
  ```
  The slot is `self:GetID()` everywhere.
- `Initialize(containerFrame, bag, slot)` (1857-1864): `self.containerFrame = containerFrame; self:SetBagID(bag); self:SetID(slot); self:UpdateExtended(); self:Show()`. `IsCombined()` reads `self.containerFrame:IsCombinedBagContainer()` (1853-1855). The Camelot override `ShouldUseBagIconForEmptySlot` calls it (`Camelot/ContainerFrame.lua:7-10`).

**What an addon-made button needs:**
- A bag id: through `SetBagID(id)`, which writes the attribute `bagid`. Without it, `GetBagID` falls back to the parent's `GetID()`.
- A slot: `SetID(slot)`.
- `containerFrame` if anything calls `IsCombined()` or `ShouldUseBagIconForEmptySlot`.

Nothing in the template is protected. No `InCombatLockdown`, `protected` or `Secure` appears in `Mainline/ContainerFrame.lua`, `BankFrameTemplates.lua` or `Camelot/BankFrame.lua` (grep). Blizzard itself makes and re-anchors these buttons whenever a bag opens, including in combat:
- `ContainerFrame_GenerateFrame` → `UpdateItemSlots` → `ClearItems` (`itemButtonPool:ReleaseAll()`) → `AcquireNewItemButton():Initialize(...)` (1295-1318, 1045-1078).
- The pool is created in `ContainerFrame_OnLoad`: `CreateFramePool("ItemButton", self, "ContainerFrameItemButtonTemplate")` (781).

**API docs:**
- `C_Container.UseContainerItem`, `PickupContainerItem` and `SplitContainerItem` have only `SecretArguments = "AllowedWhenUntainted"` and no `HasRestrictions` (`B/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua:420-429, 572-596`).
- In `BankDocumentation.lua`, only `C_Bank.PurchaseBankTab` has `HasRestrictions = true` (311-320).
- So the docs do not say whether using a potion from an insecure call path in combat is blocked. That is decided by the client's taint check at run time, and only the game can show it.
- Not Blizzard code, a measured note in the skill `wow-forever-addon-creator/references/taint-and-combat.md:41`: "Item-on-item use from addon bag buttons was blocked", fixed with SecureActionButton covers.

### Bank buttons
- `BankItemButtonTemplate`: `<ItemButton ... mixin="BankPanelItemButtonMixin">` (`P/Mainline/BankFrameTemplates.xml:568-603`) with scripts OnLoad/OnEnter/OnLeave/OnClick/OnDragStart/OnReceiveDrag.
- Camelot uses `CamelotBankItemButtonTemplate`, which inherits it with `mixin="CamelotBankPanelItemButtonMixin"` (`P/Camelot/BankFrame.xml:33-38`). Its `Refresh` only swaps the normal atlas (`Camelot/BankFrame.lua:251-261`).
- `BankPanelItemButtonMixin` (`Mainline/BankFrameTemplates.lua:402-618`):
  - `OnClick`: a modified click goes to `OnModifiedClick`. Left button calls `HandleItemPickup`, which is `PickupContainerItem` or an account-bank refund confirm. Right button calls `C_Container.UseContainerItem(bankTabID, slot)` (436-456).
  - `OnModifiedClick`: `HandleModifiedItemClick`, then the StackSplit (458-470).
  - `SplitStack` → `C_Container.SplitContainerItem` (616-618).
  - Bag and slot come from the fields `bankTabID` and `containerSlotID`, set by `Init(bankType, bankTabID, containerSlotID)` (490-523). There is no attribute, so `GetBagID` is not used.
- `BankItemButtonBagTemplate` is used for the bank bag/tab slots: `Camelot/BankFrame.xml:4-31`, mixin `Camelot/BankFrame.lua:301-395`. It uses `C_Container.PickupContainerItem(Enum.BagIndex.Characterbanktab, bagSlotID)`.

## 2. Opening and closing

All in `P/Mainline/ContainerFrame.lua`:

| Function | Lines | Note |
|---|---|---|
| `ContainerFrame_AllowedToOpenBags` | 163-170 | false if `C_GameRules.IsGameRuleActive(Enum.GameRule.BagsUIDisabled)` |
| `ToggleBackpack` (+ `_Combined`/`_Individual`) | 172-199 | |
| `ToggleBag(id)` (+ `_Individual`/`_Combined`) | 201-250 | |
| `OpenBag(id, force)` | 290-323 | |
| `CloseBackpack` | 325-347 | |
| `CloseBag(id)` | 349-366 | |
| `IsBagOpen(id)` | 368-376 | reads `ContainerFrameCombinedBags:IsBagOpen` and `ContainerFrameUtil_GetShownFrameForID` |
| `OpenBackpack` | 378-391 | |
| `OpenAllBags(frame, forceUpdate)` | 2153-2171 | keeps the first caller's name in local `FRAME_THAT_OPENED_BAGS` |
| `ToggleAllBags` | 2173-2217 | |
| `OpenAllBagsMatchingContext(frame)` | 2255-2280 | |
| `CloseAllBags(frame, forceUpdate)` | 2282-2306 | does nothing if `frame:GetName() ~= FRAME_THAT_OPENED_BAGS` |

`EventRegistry` callbacks fired by these:
- `"ContainerFrame.OpenAllBags"` (2150).
- `"ContainerFrame.CloseAllBags"` (2216, 2303).
- `"ContainerFrame.OpenBag"` / `"ContainerFrame.CloseBag"`, with the container frame as argument, fired in `ContainerFrame_OnShow` (814) and `ContainerFrame_OnHide` (786).
- `ContainerFrameItemButton.OnItemClicked` / `.EnterButton` / `.ExitButton` (see 1).

Game events used:
- `BAG_OPEN` / `BAG_CLOSED` are registered in `ContainerFrame_OnLoad` (760-761) and handled in `ContainerFrame_OnEvent` (589-596).
- `CURRENT_SPELL_CAST_CHANGED` opens and closes bags for item-targeting spells (630-639). It is registered only in gamepad mode (3097).

Key bindings, from `B/Blizzard_FrameXML/Bindings_Camelot.xml`:
- `TOGGLEBACKPACK` → `ToggleBackpack()` (1172-1174).
- `TOGGLEREAGENTBAG1` → `ToggleBag(5)` (1175).
- `TOGGLEBAG1..4` → `ToggleBag(4..1)` (1178-1189).
- `OPENALLBAGS` → `ToggleAllBags()` (1190-1192).
- No key-ring binding found.

Bag bar:
- `BaseBagSlotButtonMixin:BagSlotOnClick`: `ToggleAllBags` on an OPENALLBAGS modified click, otherwise `PutItemInBag` or `ToggleBag(id)` (`B/Blizzard_MainMenuBarBagButtons/Shared/MainMenuBarBagButtons.lua:69-83`).
- Backpack: `PutItemInBackpack` (407-409); `BackpackButton_OnModifiedClick` (171-175).
- Key ring: `ToggleBag(KEYRING_CONTAINER)` (`Camelot/MainMenuBarBagButtons.lua:178-184`).
- Bag slot highlight listens to `ContainerFrame.OpenBag/CloseBag` (`Shared/MainMenuBarBagButtons.lua:18-19, 139-148`).

Systems that open bags by themselves (`grep OpenAllBags(` etc.):
- Bank: `BankFrameBaseMixin:OnShow` → `OpenAllBags(self)`; `OnHide` → `CloseAllBags(self)` (`Mainline/BankFrameTemplates.lua:97-109`).
- Merchant: `Mainline/MerchantFrame.lua:149,167`.
- Trade: `Mainline/TradeFrame.lua:31,244`.
- Mail: `B/Blizzard_MailFrame/MailFrame.lua:111,121` (toc `AllowLoadGameType: mainline`).
- Auction house: `B/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseFrame.lua:402,462`.
- ItemInteraction: `Blizzard_ItemInteractionUI.lua:241,253`. ScrappingMachine: `67,134`.
- Professions: `OpenBackpack` at `Blizzard_ProfessionsFrame.lua:927`.
- New-item alerts: `OpenBag` at `B/Blizzard_FrameXML/Mainline/AlertFrameSystems.lua:575,623,716,1160`.
- Item-context flows: `ItemButtonUtil.OpenAndFilterBags` → `OpenAllBagsMatchingContext`, and `CloseFilteredBags` → `CloseAllBags(frame, true)` (`B/Blizzard_FrameXMLUtil/ItemUtil.lua:117-121,168-175`).
- Tutorials: `Blizzard_TutorialManager/Blizzard_TutorialHelper.lua:81-91`, `Blizzard_Tutorials/BagTutorialUtil.lua:56-90`, NPE.

Escape:
- `CloseAllWindows` calls `CloseAllBags()` first (`B/Blizzard_UIParentPanelManager/Shared/UIParentPanelManager.lua:1175-1183`) and is the `GameMenuEsc` handler (1190).
- A center panel calls `securecall("CloseAllBags")` unless `allowOtherPanels` (289-292).
- `UISpecialFrames` frames are hidden by `CloseSpecialWindows` (1106-1116).

**How to take over:**
- The open/close functions are plain globals with no protected path inside. Bindings call them by name (Bindings_Camelot.xml).
- `hooksecurefunc` on `ToggleBackpack`, `ToggleBag`, `ToggleAllBags`, `OpenAllBags`, `CloseAllBags`, `OpenBag`, `CloseBag`, `OpenBackpack` and `CloseBackpack`, or `EventRegistry` callbacks on `ContainerFrame.OpenBag/CloseBag/OpenAllBags/CloseAllBags`, follow Blizzard's decision without replacing anything.
- Replacing the globals makes them addon functions. They are then called from secure paths such as `securecall("CloseAllBags")` (UIParentPanelManager.lua:291) and `CloseAllWindows` (1176). Whether that only taints those calls or spreads further is not shown in the code.

## 3. The game's bag windows

Frames (`P/Mainline/ContainerFrame.xml`):
- `ContainerFrameContainer`: parent `UIParent`, `setAllPoints`, `toplevel` (227).
- `ContainerFrameTemplate`: `parent="ContainerFrameContainer" parentArray="ContainerFrames"`, OnEvent/OnLoad/OnHide/OnShow are globals (229-277).
- `ContainerFrame1` is the backpack template; `ContainerFrame2..5` and `7`; `ContainerFrame6` is the reagent bag (298-304).
- `BagItemSearchBox`: parent `ContainerFrame1` (306-311).
- `ContainerFrameCombinedBags`: parent `UIParent`, `roleset="bags"` (313-358).
- `BagItemAutoSortButton`: parent `ContainerFrame1` (360-383).

Combined bags:
- The option is the CVar `combinedBags`, read at `VARIABLES_LOADED`.
- The event `USE_COMBINED_BAGS_CHANGED` goes to `ContainerFrameSettingsManager:OnCombinedBagSettingChanged` (2439-2500).
- The dropdown toggles it with `SetCVar("combinedBags", ...)` (713-728).
- In gamepad mode the combined bags are forced on (`IsUsingCombinedBags`, 2460-2468).

`ContainerFrameSettingsManager` (2437-2690, `Init()` at 2690):
- Tracks shown bags in `GetBagsShown` (2615-2629).
- Handles reopening after `BAG_CONTAINER_UPDATE` and `BAG_CLOSED` (2502-2559).
- Owns the token tracker and money frame (2579-2613).

Layout:
- `UpdateContainerFrameAnchors` (1380-1410) runs `SetScale` / `ClearAllPoints` / `SetPoint` on every shown container frame.
- It is called from `ContainerFrame_GenerateFrame` (1312), `ContainerFrame_OnHide` (808), `DISPLAY_SIZE_CHANGED` (620), `BankFrameBaseMixin:OnHide` (`BankFrameTemplates.lua:108`) and `B/Blizzard_UIParentPanelManager/Mainline/UIParentPanelManagerOverrides.lua:29`.
- `GetContainerScale` reads `BankFrame:GetRight()` (1328-1378).

Item building:
- `ContainerFrame_GenerateFrame` (1295-1318) runs on every open. It releases and re-acquires all buttons from the frame's pool (1053-1078), then lays them out with `AnchorUtil.GridLayout` (1080-1105).
- Updates are batched through a local `BagUpdaterFrame` OnUpdate (55-77). `Update` waits for item data through `ContinuableContainer` (1162-1187).
- `UpdateItems` (1189-1241) is where TonalUI hooks today.

Who else touches these frames (do not break):
- **Tutorials:**
  - `ContainerFrameUtil_GetItemButtonAndContainer` is used in `Blizzard_TutorialManager/Blizzard_TutorialHelper.lua:81`, `Blizzard_Tutorials/BagTutorialUtil.lua:65` and `Blizzard_BoostTutorial/Blizzard_TutorialLogic.lua:78`.
  - The dispatcher hooks `ContainerFrameItemButton_OnEnter` (`Blizzard_TutorialLogic.lua:2501-2506`).
  - `Blizzard_Tutorials_Professions.lua:162-163` and NPE `Blizzard_TutorialTutorials.lua:1094-1095` use the `ContainerFrame.OpenBag/CloseBag` callbacks.
- **HelpTip:** `ContainerFrame_OnShow` hides the Azerite helptip on `MainMenuBarBackpackButton` (832). `ContainerFrame_ShowTutorialForItemButton` (463-476) uses `CONTAINER_HELPTIP_SYSTEM`.
- **Soulbinds:** `ContainerFrameUtil_FindFirstItemButtonAndItemLocation` (`Blizzard_Soulbinds/Blizzard_SoulbindsViewer.lua:409`).
- **Gamepad:** `Blizzard_GamepadSharedUtility/FrameControlsManager.lua:217-222`, `Blizzard_Gamepad/UI/HUDMode/GamepadHudMode.lua:107`, `Blizzard_Professions/Blizzard_ProfessionsFrame.lua:928-929`. `GamepadBagBar` is parented to `ContainerFrameCombinedBags` (`Blizzard_MainMenuBarBagButtons/Camelot/MainMenuBarBagButtons.xml:99`).
- **Character frame:** `P/Camelot/CharacterFrame.lua:785-786` hides `ContainerFrameCombinedBags` in gamepad mode.
- **New items:** cleared by `UpdateNewItemList` on close (393-397) and on hover (`C_NewItems.RemoveNewItem`, 1738).
- `ContainerFrame_SetFullScreenFrame` / `ContainerFrame_ClearFullScreenFrame` (149-161) reparent all container frames. No caller was found in the loaded code.

**Hiding safely:** the code supports these points.
- The frames are not protected (no `protected` attribute, plain `Frame` templates), so `Hide()` and `SetParent` are allowed in combat.
- Hiding a container frame runs `ContainerFrame_OnHide`. That fires `ContainerFrame.CloseBag`, clears new items and calls `UpdateContainerFrameAnchors` (785-811).
- The state functions (`IsBagOpen`, `ContainerFrameUtil_GetShownFrameForID`, 2416-2422) read `frame:IsShown()`. Hiding the game's frames therefore also tells Blizzard that the bags are closed.
- Never write fields into the frames or the `ContainerFrames` parentArray. The enumerators read `ContainerFrameContainer.ContainerFrames[i]` (2337-2344), and `ContainerFrameSettingsManager` stores state on itself. Writing to either would taint Blizzard's bag code.

## 4. Bank on Forever

- Frame: `BankFrame` from `P/Camelot/BankFrame.xml:59-124`: `inherits="BankFrameTemplate" mixin="BankFrameMixin"`.
  - It contains `BankPanel` with `itemButtonTemplate=CamelotBankItemButtonTemplate`, `maximumTotalSlotsPerPage=88`, `useUniformItemSlotSpacing=true` (86-119), plus the bag-cost text and `BankFramePurchaseButton`.
  - It has **no** `TabSystem` child. `GenerateBankTypeTabs` then maps tab 1 to Character and tab 2 to Account without a tab bar (`BankFrameTemplates.lua:37-50`).
- `BankFrameTemplate` (`Mainline/BankFrameTemplates.xml:667-701`): `toplevel movable parent=UIParent hidden`, `BankItemSearchBox` (inherits `BagSearchBoxTemplate`).
- `BankPanelTemplate` (605-665): `MoneyFrame`, `AutoSortButton`, `PurchaseTab`, prompts and `TabSettingsMenu`.
- UI panel registration: `RegisterUIPanel(BankFrame, {area="left", pushable=6, width=425})`, with width replaced by `bankFrameWidthOverride = 560` (`P/BankFrameRegistration.lua:1-12`, `Camelot/BankFrame.lua:24`).

Opening:
- `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` → `PlayerInteractionFrameManagerMixin:ShowFrame` → the registered `showFunc` (`P/Shared/PlayerInteractionFrameManager.lua:114-137, 165-183`).
- For `Banker`, `CharacterBanker` and `AccountBanker` that is `BankFrame_Open` (`BankFrameTemplates.lua:124-138`).
- `BankFrame_Open` checks `C_Bank.AreAnyBankTypesViewable`, then `ShowUIPanel(BankFrame)`. If the frame did not show, it calls `C_Bank.CloseBankFrame()` (111-123).
- `BANKFRAME_OPENED/CLOSED` are used only by `EquipmentManager` (`B/Blizzard_FrameXML/Mainline/EquipmentManager.lua:61-71`).

Closing:
- `PLAYER_INTERACTION_MANAGER_FRAME_HIDE` → `HideUIPanel(BankFrame)`, since there is no `hideFunc` (`PlayerInteractionFrameManager.lua:139-163`).
- **`BankFrameBaseMixin:OnHide` calls `CloseAllBags(self)`, `C_Bank.CloseBankFrame()` and `UpdateContainerFrameAnchors()` (104-109).** So hiding `BankFrame` ends the bank session.
- `C_PlayerInteractionManager.ClearInteraction(type?)` exists (`PlayerInteractionManagerDocumentation.lua:11-18`), but no Blizzard bank code calls it. Bank code uses `C_Bank.CloseBankFrame`.

On show (`Camelot/BankFrame.lua:215-223`):
- Runs `RefreshPageTabs(1)` and `RefreshAll` (bag buttons, cost, `BankPanel:Reset`).
- `SetTab` calls `PurchaseFirstSlot`, which **auto-buys the first character tab when it is free** (`C_Bank.PurchaseBankTab`, 197-206, 232-236).

Layout:
- With `C_Bank.ShouldUsePlayerBagsInBank()`, all purchased tabs are shown as pages of 88 slots in 8 columns (`BankFrameTemplates.lua:1076-1131`).
- Page tabs come from `BankPageTabMixin` (`Camelot/BankFrame.lua:263-299`) through `EventRegistry` `BankPanelMixin.PageSelected/PageInfoChanged/TriggerSetTabEffects/ShowOrHideBagCost` (68-70, 277-279).

Bag ids:
- `Enum.BagIndex.CharacterBankTab_1..9` = 6..14 and `AccountBankTab_1..9` = 15..23. `Characterbanktab` = -2, `Accountbanktab` = -3, `Keyring` = -1 (`BagIndexConstantsDocumentation.lua:25-51`).
- `GetBagIDFromBankTypeAndSlot` (`Camelot/BankFrame.lua:26-32`).

Bank bag slots and purchase:
- Bag slots come from a pool of `BankItemButtonBagTemplate` for tabs 2..max. Locked tabs show `DisabledOverlay` (136-191).
- Purchase: `BankFramePurchaseButtonMixin:OnClick` → `StaticPopup_Show("CONFIRM_BUY_BANK_TAB")` → `C_Bank.PurchaseBankTab(bankType)` (435-440, 1-22). It is `HasRestrictions` in the docs.

Bank events in `BankPanelMixin` (`BankFrameTemplates.lua:622-630`):
- `ACCOUNT_MONEY`, `BANK_TABS_CHANGED`, `BAG_UPDATE`, `BANK_TAB_SETTINGS_UPDATED`, `INVENTORY_SEARCH_UPDATE`, `ITEM_LOCK_CHANGED`, `PLAYER_MONEY`.
- Bank bag buttons also use `PLAYERBANKSLOTS_CHANGED`, `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` and `BAG_CONTAINER_UPDATE` (`Camelot/BankFrame.lua:350-376`).

Other bank functions:
- Deposit/withdraw money and auto deposit: `C_Bank.DepositMoney/WithdrawMoney/AutoDepositItemsIntoBank` (`BankFrameTemplates.lua:171-275`). They are only shown when `DoesBankTypeSupportMoneyTransfer` / `DoesBankTypeSupportAutoDeposit`.

Protected:
- Only `PurchaseBankTab` is marked in the docs (see 1).
- `ShowUIPanel` and `HideUIPanel` refuse insecure callers in combat (`UIParentPanelManager.lua:851-861, 871-935`). So a tainted path into `BankFrame_Open` or `HideUIPanel(BankFrame)` fails in combat.

## 5. Search

- The game searches on the server side. `BagSearch_OnTextChanged` copies the text into every box in `ITEM_SEARCHBAR_LIST = {"BagItemSearchBox","GuildItemSearchBox","BankItemSearchBox"}` and calls `C_Container.SetItemSearch(text)` (`B/Blizzard_UIPanelTemplates/Shared/UIPanelTemplatesShared.lua:1-31`). Template: `Blizzard_UIPanelTemplates/Mainline/UIPanelTemplates.xml:4-8`.
- `BagSearch_OnHide` clears the search when no other listed box is visible (7-19). An addon box outside this list does not stay in sync, and hiding Blizzard's box clears the shared search.
- Results arrive through `INVENTORY_SEARCH_UPDATE` (`SynchronousEvent`, `ContainerDocumentation.lua:715-718`).
  - `ContainerFrame_OnEvent` → `UpdateSearchResults` sets `itemButton:SetMatchesSearch(not info.isFiltered)` (580-586, 621-622).
  - The bank does the same (`BankFrameTemplates.lua:1158-1164`).
  - Tab overlay: `C_Container.IsContainerFiltered` (371).

## 6. Sorting

- Bags: `BagItemAutoSortButton` OnClick → `C_Container.SortBags()` (`ContainerFrame.xml:371-374`). It is placed in `ContainerFrameMixin:UpdateSearchBox` (1122-1146).
- Bank: `BankAutoSortButtonMixin:AutoSortBank` → `C_Container.SortBank(bankType)`, with a confirm popup if the CVar `bankConfirmTabCleanUp` is set (`BankFrameTemplates.lua:1857-1874, 1812-1822`).
- Docs also list `SortBankBags` and `SortAccountBankBags` (`ContainerDocumentation.lua:550-571`), but no loaded Blizzard code calls them.
- Ignore flags:
  - `C_Container.GetBackpackAutosortDisabled` / `SetBagSlotFlag(bag, Enum.BagSlotFlags.DisableAutoSort)`.
  - Junk: `GetBackpackSellJunkDisabled` / `ExcludeJunkSell` (`ContainerFrame.lua:666-711`).

## 7. Taint traps

1. **Bag ids on item buttons.** Blizzard puts the bag id through an attribute on purpose (`ContainerFrame.lua:1838-1843`). An addon should call `button:SetBagID(bag)` (or `SetAttribute("bagid", bag)`) and `SetID(slot)` and must never write `button.bagID` itself. Every click reads `GetBagID()` and `GetID()`.
2. **Other fields Blizzard's click path reads:**
   - `self.containerFrame` (`IsCombined`).
   - `self.SplitStack` (written by Blizzard in `OnModifiedClick`).
   - `MerchantFrame.selectedTab/extendedCost/highPrice`, `BankFrame:GetActiveBankType()`.
   - `AuctionHouseFrame`, `MailFrame`, `TradeFrame` and others (1503-1622).

   Addon writes to any of these taint the `UseContainerItem` call.
3. **UIPanelWindows.**
   - `RegisterUIPanel` writes `UIPanelWindows[name]` only once (`UIParentPanelManager.lua:92-98`). Attributes are copied lazily (100-109).
   - Writing `UIPanelWindows.BankFrame` or calling `SetUIPanelAttribute` from addon code puts addon values into secure panel handling (`FramePositionDelegate`, 124-154).
   - `ShowUIPanel` / `HideUIPanel` from addon code are blocked in combat (855-861).
4. **RegisterPlayerInteraction** replaces Blizzard's entry outright (`PlayerInteractionFrameManager.lua:73-75`). Calling it from an addon puts an addon function into the interaction event path. Do not use it.
5. **ContainerFrame tables and globals.** `ContainerFrameContainer.ContainerFrames` and `ContainerFrameSettingsManager` (a global table with state fields) are read by Blizzard's open/close logic. Writing into them taints it.
6. **Layout ownership.** `UpdateContainerFrameAnchors` re-anchors and rescales every shown container frame (1380-1410). `BankFrameBaseMixin:UpdateWidthForSelectedTab` calls `UpdateUIPanelPositions` (61-65). Anchors an addon sets on these frames get overwritten. `ContainerFrameCombinedBagsMixin:CalculateWidth` reads the item template size (2981-2987).
7. **Hiding BankFrame closes the bank** (104-109). A replacement must keep `BankFrame` shown, for example by hiding only its visible parts or making it invisible and not clickable, or accept that the session ends.
8. **The Camelot bank buys the first free tab automatically** when it shows (197-206). A replacement that never shows `BankFrame` loses this.
9. **The search state is global** (`C_Container.SetItemSearch`), shared with Blizzard's three search boxes (see 5).

## TonalUI today (context only)

- `Windows/Bags.lua` dresses Blizzard's bag windows:
  - `hooksecurefunc(window, "UpdateItemSlots"/"UpdateItems", ...)` at 190-191; `UpdateCurrencyFrames` at 187; `UpdateSearchBox` at 240.
  - `hooksecurefunc("UpdateContainerFrameAnchors", standAside)` at 244.
  - It walks `ContainerFrameCombinedBags` and `ContainerFrame1..N` (224-232).
- `Windows/Bank.lua` hooks `BankFrame:RefreshBagButtons/RefreshPageTabs` (261-262), `CamelotBankPanelItemButtonMixin.Refresh` (272) and `SetItemInternal` on bag buttons (95).

## Open questions only the game can answer

- Can an addon-created `ContainerFrameItemButtonTemplate` button, with bag and slot set out of combat via `SetBagID` + `SetID`, use a potion with a right-click in combat without `ADDON_ACTION_BLOCKED`? Does the answer change when the button is re-initialized or re-anchored in combat?
- Same question for item-on-item use (spell targeting) and for buttons from addon-owned pools that the game reuses.
- Does `hooksecurefunc` plus hiding the game's frames leave `FRAME_THAT_OPENED_BAGS` (local, `ContainerFrame.lua:29`) consistent, so merchant/mail/bank close the bags they opened?
- Does `BankFrame` with alpha 0 and mouse off keep the bank session alive and keep `ShowUIPanel` layout (area "left") free of side effects?
- Do `C_Bank.ShouldUsePlayerBagsInBank()`, `C_Bank.CanViewBank(Enum.BankType.Account)` and `SortBank` behave on Forever as the code paths assume? Are account bank tabs viewable at all?
- Is the keyring container (-1) present for the character (`C_ActionBar.ShouldShowKeyring()`)?
