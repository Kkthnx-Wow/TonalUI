# Inventory API on WoW Forever (16001): what Blizzard's code shows

All paths are relative to `D:/Games/World of Warcraft/_forever_/BlizzardInterfaceCode/Interface/AddOns/`.
Short names: `DOC/` = `Blizzard_APIDocumentationGenerated/`, `UIP/` = `Blizzard_UIPanels_Game/`.
Read-only research from the code only. Nothing here was checked in the running game. **[doubt]** marks a point the code cannot settle.

## 0. Which files load on Forever (camelot)

- `UIP/Blizzard_UIPanels_Game.toc:118-124`: `[Family]\ContainerFrame.lua [AllowLoadGameType mainline]` (= `Mainline/ContainerFrame.lua`), then `[Game]\ContainerFrame.lua [AllowLoadGameType camelot]` (= `Camelot/ContainerFrame.lua`, 9 lines of overrides), then `[Family]\ContainerFrame.xml`. Camelot counts as mainline here: lines 44/46 use `[AllowLoadGameType mainline] [ExcludeLoadGameType camelot]`.
- Bank, `toc:137-142`: `Mainline/BankFrameTemplates.lua` + `Camelot/BankFrame.lua` + `Mainline/BankFrameTemplates.xml` + `Camelot/BankFrame.xml` (`Mainline/BankFrame.xml` is excluded for camelot, line 140) + `BankFrameRegistration.lua`.
- Merchant, `toc:110,113`: `Mainline/MerchantFrame.lua/.xml`.
- Constants: `Blizzard_FrameXMLBase/Blizzard_FrameXMLBase.toc:18` `Constants.lua [AllowLoadGameType mainline]`.
- Bag bar: `Blizzard_MainMenuBarBagButtons/*.toc:7,9,15`: `Shared/` + `Camelot/`.
- Currency in bags: `Blizzard_TokenUI/*.toc:6`: `Camelot/Blizzard_TokenUI.lua`.
- Item and ItemLocation mixins: `Blizzard_ObjectAPI/*.toc:5,8` → `Mainline/Item.lua`, `Mainline/ItemLocation.lua`.

## 1. Container API (C_Container), `DOC/ContainerDocumentation.lua`

Namespace `C_Container`, `Environment = "All"` (lines 5-6).

**No C_Container function has `HasRestrictions = true`**. Every function that takes arguments has `SecretArguments = "AllowedWhenUntainted"`. No function or field has `SecretReturns` or `ConditionalSecret`. Note that "not marked protected in the docs" does not prove a function can be called from tainted code in combat. **[doubt]** Whether `UseContainerItem` or `PickupContainerItem` is blocked for addon code in combat has to be tested in the game.

| Function | Line | Arguments → returns | Notes |
|---|---|---|---|
| CalculateTotalNumberOfFreeBagSlots | 11 | → totalFreeSlots | used `UIP/Mainline/ContainerFrame.lua:2897`, `Blizzard_MainMenuBarBagButtons/Shared/MainMenuBarBagButtons.lua:432` |
| ContainerIDToInventoryID | 20 | containerID → inventoryID | MayReturnNothing |
| ContainerRefundItemPurchase | 36 | bag, slot, isEquipped | |
| GetBackpackAutosortDisabled / Set… | 48 / 440 | bool | |
| GetBackpackSellJunkDisabled / Set… | 57 / 450 | bool | |
| GetBagName | 66 | bagIndex → name | |
| GetBagSlotFlag / SetBagSlotFlag | 81 / 471 | bagIndex, Enum.BagSlotFlags → isSet | singular. **No `GetBagSlotFlags` (plural)** |
| GetBankAutosortDisabled / Set… | 97 / 483 | bool | |
| GetContainerFreeSlots | 106 | bag → table of slot indexes | MayReturnNothing |
| GetContainerItemCooldown | 122 | bag, slot → startTime, duration, enable(number) | no secret flags |
| GetContainerItemDurability | 140 | → durability, maxDurability | MayReturnNothing |
| GetContainerItemEquipmentSetInfo | 158 | → inSet, setList(string) | exists |
| GetContainerItemID | 175 | → itemID | MayReturnNothing |
| GetContainerItemInfo | 192 | → ContainerItemInfo | MayReturnNothing (nil for an empty slot) |
| GetContainerItemLink | 209 | → itemLink | |
| GetContainerItemPurchaseCurrency/Info/Item | 225/244/262 | refund info | |
| GetContainerItemQuestInfo | 281 | → ItemQuestInfo | |
| GetContainerNumFreeSlots | 297 | bag → numFreeSlots, bagFamily(nilable) | |
| GetContainerNumSlots | 313 | bag → numSlots | |
| GetInsertItemsLeftToRight / Set… | 328 / 493 | bool | |
| GetItemCooldown | 337 | itemID → start, duration, enable | MayReturnNothing |
| GetSortBagsRightToLeft / SetSortBagsRightToLeft | 364 / 513 | bool | exists. No caller found in loaded Mainline/Camelot code |
| HasContainerItem | 373 | → bool | |
| IsBattlePayItem | 389 | → bool | |
| IsContainerFiltered | 405 | bag → bool | |
| PickupContainerItem | 420 | bag, slot | |
| SetBagPortraitTexture | 460 | texture, bag | |
| SetItemSearch | 503 | searchString | drives `isFiltered` + INVENTORY_SEARCH_UPDATE |
| ShowContainerSellCursor | 523 | bag, slot | |
| SocketContainerItem | 534 | → success | |
| SortAccountBankBags | 550 | — | |
| SortBags | 554 | — | `UIP/Mainline/ContainerFrame.xml:373` (BagItemAutoSortButton), `ContainerFrame.lua:740` |
| SortBank | 558 | bankType | `UIP/Mainline/BankFrameTemplates.lua:1817,1872` |
| SortBankBags | 568 | — | exists. No caller in loaded code (the bank uses SortBank) |
| SplitContainerItem | 572 | bag, slot, amount | |
| UseContainerItem | 584 | bag, slot, unitToken?, **bankType?**, reagentBankOpen=false | see §5 |
| PlayerHasHearthstone / UseHearthstone | 431 / 598 | | |

**ContainerItemInfo** (`ContainerDocumentation.lua:766-782`): `iconFileID, stackCount, isLocked, quality (nilable), isReadable, hasLoot, hyperlink, isFiltered, hasNoValue, itemID, isBound, itemName`. **No `isJunk` field.**
**ItemQuestInfo** (`:817-823`): `isQuestItem, questID (nilable), isActive`.

How Blizzard reads a slot: `UIP/Mainline/ContainerFrame.lua:1196-1210` (all fields above, plus the quest info).

## 2. Bag and bank IDs

`Enum.BagIndex` (`DOC/BagIndexConstantsDocumentation.lua:18-51`, 27 values, -3..23):

| Name | Value |
|---|---|
| Accountbanktab | -3 (container whose slots hold the account bank tab bags) |
| Characterbanktab | -2 (container whose slots hold the character bank tab bags) |
| Keyring | -1 |
| Backpack | 0 |
| Bag_1..Bag_4 | 1..4 |
| ReagentBag | 5 |
| CharacterBankTab_1..9 | 6..14 |
| AccountBankTab_1..9 | 15..23 |

- **There is no `Enum.BagIndex.Bank`, no `BankBag_*`, and no `Reagentbank`.** `BANK_CONTAINER`, `NUM_BANKBAGSLOTS`, `REAGENTBANK_CONTAINER`, `PLAYERBANKBAGSLOTS_CHANGED` and `PLAYERREAGENTBANKSLOTS_CHANGED` are not found anywhere in the Mainline, Camelot or Shared code, or in the docs.
- Constants, `Blizzard_FrameXMLBase/Constants.lua:165-174`: `BACKPACK_CONTAINER = Enum.BagIndex.Backpack`, `KEYRING_CONTAINER = Enum.BagIndex.Keyring`, `NUM_BAG_SLOTS = Constants.InventoryConstants.NumBagSlots`, `NUM_REAGENTBAG_SLOTS`, `NUM_TOTAL_EQUIPPED_BAG_SLOTS = NUM_BAG_SLOTS + NUM_REAGENTBAG_SLOTS`, `ITEM_INVENTORY_BANK_BAG_OFFSET = NUM_TOTAL_EQUIPPED_BAG_SLOTS`, `CONTAINER_BAG_OFFSET = 30`, `NUM_CHARACTER_BANK_SLOTS = Constants.InventoryConstants.NumCharacterBankSlots`.
- `Constants.InventoryConstants` (`DOC/ItemConstants_MainlineDocumentation.lua:55-62`): NumBagSlots, NumCharacterBankSlots, NumReagentBagSlots, NumAccountBankSlots. The values come from the C side (`Value = NUM_BAG_SLOTS` etc.), so **the numbers cannot be read from the code [doubt]**. Read them in the game with `/dump Constants.InventoryConstants`.
- Container frame constants: `UIP/Mainline/ContainerFrame.lua:1-12`: `NUM_BAG_FRAMES`, `NUM_REAGENTBAG_FRAMES`, `NUM_TOTAL_BAG_FRAMES`, and one extra frame `if C_ActionBar.ShouldShowKeyring()`. The keyring is shown when that returns true and `GetCVarBool("showKeyring")` (`:16`, `:238`). `C_ActionBar.ShouldShowKeyring` is in `DOC/ActionBarFrameDocumentation.lua:987`.
- Helpers: `ContainerFrame_IsReagentBag(id) return id == 5` (`ContainerFrame.lua:104-106`). Character bank tabs are `CharacterBankTab_1..9` (`:93`), account bank tabs `AccountBankTab_1..9` (`:97`).
- **Reagent bag:** the bag bar on Camelot has a reagent bag slot (`Blizzard_MainMenuBarBagButtons/Camelot/MainMenuBarBagButtons.xml:89,127`, `Camelot/MainMenuBarBagButtons.lua:5`). **[doubt]** Whether a reagent bag item exists in Forever's game data, and whether NumReagentBagSlots is 0 or 1, is not settled by the code.
- **Reagent bank:** none. There is no reagent bank container index. `UseContainerItem`'s `reagentBankOpen` is always passed `false` (`ContainerFrame.lua:1609-1611`).
- **Account (warband) bank:** the code supports it. The Camelot bank adds page tabs for `Enum.BankType.Account` when `C_Bank.CanViewBank` is true (`UIP/Camelot/BankFrame.lua:114-133`), and there are Warband icons (`Camelot/BankFrame.xml:49-52`). **[doubt]** Whether the server enables it depends on `C_Bank.CanViewBank(Enum.BankType.Account)` at runtime.
- `Enum.BankType` (`DOC/ItemConstantsDocumentation.lua:17-26`): Character 0, Guild 1, Account 2.
- `Enum.BagSlotFlags` (`DOC/BagConstantsDocumentation.lua:43-59`): DisableAutoSort 1, ClassEquipment 2, ClassConsumables 4, ClassProfessionGoods 8, ClassJunk 16, ClassQuestItems 32, ExcludeJunkSell 64, ClassReagents 128, ExpansionCurrent 256, ExpansionLegacy 512.

## 3. Item info

C_Item (`DOC/ItemDocumentation.lua`). Function lines: GetItemInfo 626, GetItemInfoInstant 659, GetDetailedItemLevelInfo 354, GetCurrentItemLevel 292 (ItemLocation → nilable number), GetItemQuality 891, GetItemQualityByID 906, GetItemQualityColor 921, IsBound 1186, IsBoundToAccountUntilEquip 1201, IsItemDataCached 1505, IsItemDataCachedByID 1520, RequestLoadItemData 1700, RequestLoadItemDataByID 1710, DoesItemExist 131, GetItemGUID 501, GetItemCount 451, GetItemFamily 486, GetItemMaxStackSize 801, GetItemClassInfo 404, GetItemSubClassInfo 1020, IsLocked 1596, CanBeRefunded 19, GetStackCount 1126.
- Only `ConfirmDeleteItem` (86) and `DeleteItem` (105) have `HasRestrictions = true`. No C_Item return is marked secret.
- `GetItemInfo` returns (`:634-652`): itemName, itemLink, itemQuality, itemLevel, itemMinLevel, itemType, itemSubType, itemStackCount, itemEquipLoc, itemTexture, **sellPrice**, classID, subclassID, bindType, expansionID, setID?, isCraftingReagent, itemDescription. MayReturnNothing (data not cached).
- `GetItemInfoInstant` (`:659-677`): itemID, itemType, itemSubType, itemEquipLoc, icon, classID, subClassID.
- `GetDetailedItemLevelInfo` (`:354-370`): actualItemLevel, previewLevel, sparseItemLevel.
- Events: `GET_ITEM_INFO_RECEIVED` (itemID, success) `:1813-1822`; `ITEM_DATA_LOAD_RESULT` (itemID, success) `:1855-1864`; `ITEM_COUNT_CHANGED` (itemID, UniqueEvent) `:1845`; `ITEM_CHANGED` `:1824`.
- Item mixin: `Blizzard_ObjectAPI/Mainline/Item.lua:13` `Item:CreateFromBagAndSlot(bagID, slotIndex)`, `:4` CreateFromItemLocation, `:31` CreateFromItemLink, `:40` CreateFromItemID, `:49` CreateFromItemGUID, `:138` IsItemEmpty, `:239` GetCurrentItemLevel, `:293` IsItemDataCached, `:330` ContinueOnItemLoad, `:336` ContinueWithCancelOnItemLoad. The load listener is driven by `ITEM_DATA_LOAD_RESULT` + `C_Item.RequestLoadItemDataByID` (`Blizzard_ObjectAPI/Mainline/AsyncCallbackSystem.lua:18`).
- `Enum.ItemClass` (`DOC/ItemConstantsDocumentation.lua:269-294`): Consumable 0, Container 1, Weapon 2, Gem 3, Armor 4, Reagent 5, Projectile 6, Tradegoods 7, ItemEnhancement 8, Recipe 9, CurrencyTokenObsolete 10, Quiver 11, Questitem 12, Key 13, PermanentObsolete 14, Miscellaneous 15, Glyph 16, Battlepet 17, WoWToken 18. The enum is shared with Retail. **[doubt]** Which classes actually occur in vanilla data (for example Glyph or Battlepet) is a data question for thott.bot.
- `Enum.ItemQuality` (`DOC/ItemQualitiesDocumentation.lua:13-21`): Poor 0 … Legendary 5, Artifact 6, Heirloom 7, WoWToken 8.
- **Junk:** there is no isJunk API. Blizzard's own rule is `quality == Enum.ItemQuality.Poor and not noValue and MerchantFrame:IsShown()` (`UIP/Mainline/ContainerFrame.lua:1911-1918`). Per-bag exclusion from selling uses `Enum.BagSlotFlags.ExcludeJunkSell` / `C_Container.SetBackpackSellJunkDisabled` (`ContainerFrame.lua:694-704`).
- Quest items: `C_Container.GetContainerItemQuestInfo` (see §1), used at `ContainerFrame.lua:1207-1210`.
- New items: `C_NewItems.IsNewItem(bag, slot)`, `RemoveNewItem(bag, slot)`, `ClearAll()` (`DOC/NewItemsDocumentation.lua:11,15,31`). Blizzard clears a new item on hover (`ContainerFrame.lua:1738`) and on close (`:395`). Battle-pay glow `:1883-1884`. Event `BAG_NEW_ITEMS_UPDATED`.
- Equipment sets: `C_Container.GetContainerItemEquipmentSetInfo` (§1). `DOC/EquipmentManagerDocumentation.lua` exists, with event `EQUIPMENT_SETS_CHANGED` `:308`. EquipmentManager loads on mainline (`Blizzard_FrameXML/*.toc:105-106`).
- Binding: `ContainerItemInfo.isBound`, `C_Item.IsBound(itemLocation)`, `C_Item.IsBoundToAccountUntilEquip` (used `ContainerFrame.lua:492`), `GetItemInfo().bindType`.
- Tooltip data: `C_TooltipInfo.GetBagItem(bagIndex, slotIndex)` (`DOC/TooltipInfoDocumentation.lua:137-150`, MayReturnNothing, only AllowedWhenUntainted). The only secret-flagged C_TooltipInfo getters are the unit aura ones (`:1202-1303`, SecretWhenUnitAuraRestricted). `TooltipInfoSharedDocumentation.lua` has no ConditionalSecret. The GameTooltip `SetText` arguments are ConditionalSecret (`DOC/FrameAPITooltipDocumentation.lua:120-132`); that concerns the drawing side, not item data.

## 4. Events

Present in the docs (payload):
- `BAG_UPDATE` (bagID) `DOC/ContainerDocumentation.lua:659-666`
- `BAG_UPDATE_DELAYED` (none) `:675-677`
- `BAG_CONTAINER_UPDATE` (none) `:621-623`
- `BAG_UPDATE_COOLDOWN` (none) `:669-671`
- `ITEM_LOCK_CHANGED` (bagOrSlotIndex, slotIndex?) `:719-727`. slotIndex is nil for an equipment slot. Also ITEM_LOCKED / ITEM_UNLOCKED `:730-748`.
- `BAG_NEW_ITEMS_UPDATED` `:627-629`, `INVENTORY_SEARCH_UPDATE` `:713-715`, `BAG_SLOT_FLAGS_UPDATED` (slot) `:649-655`, `BAG_OPEN`/`BAG_CLOSED` (bagID) `:611-639`, `BAG_OVERFLOW_WITH_FULL_INVENTORY` `:643`, `USE_COMBINED_BAGS_CHANGED` `:752`, `EXPAND_BAG_BAR_CHANGED` `:703`
- Bank (`DOC/BankDocumentation.lua`): `BANKFRAME_OPENED` `:396-398`, `BANKFRAME_CLOSED` `:390-392`, `PLAYERBANKSLOTS_CHANGED` (slot) `:412-418`, `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` (slot) `:402-408`, `BANK_TABS_CHANGED` (bankType) `:380-386`, `BANK_TAB_SETTINGS_UPDATED` (bankType) `:370-376`, `BANK_BAG_SLOT_FLAGS_UPDATED` (slot) `:360-366`
- `PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE` (type) `DOC/PlayerInteractionManagerDocumentation.lua:103,113`. `Enum.PlayerInteractionType`: Merchant 5, Banker 8, GuildBanker 10, **CharacterBanker 67, AccountBanker 68** (`DOC/PlayerInteractionManagerConstantsDocumentation.lua:18,21,23,80,81`)
- `ITEM_DATA_LOAD_RESULT`, `GET_ITEM_INFO_RECEIVED` (§3), `PLAYER_MONEY` `DOC/CurrencyInfoDocumentation.lua:637`, `CURRENCY_DISPLAY_UPDATE` `:595`, `MERCHANT_SHOW` `DOC/MerchantFrameDocumentation.lua:112`, `UNIT_INVENTORY_CHANGED`, `PLAYER_EQUIPMENT_CHANGED`, `QUEST_ACCEPTED`
- **Not found in the docs:** `PLAYERBANKBAGSLOTS_CHANGED`, `PLAYERREAGENTBANKSLOTS_CHANGED`.

Registered by the code that loads on Forever:
- Bag frames: BAG_OPEN, BAG_CLOSED, QUEST_ACCEPTED, UNIT_QUEST_LOG_CHANGED on load (`UIP/Mainline/ContainerFrame.lua:760-763`). On show (`ContainerFrame_OnShow` `:813`): BAG_UPDATE, UNIT_INVENTORY_CHANGED, PLAYER_SPECIALIZATION_CHANGED, ITEM_LOCK_CHANGED, BAG_UPDATE_COOLDOWN, DISPLAY_SIZE_CHANGED, INVENTORY_SEARCH_UPDATE, BAG_NEW_ITEMS_UPDATED, BAG_SLOT_FLAGS_UPDATED (`:822-830`). The combined bag also registers BAG_CONTAINER_UPDATE (`:2826`). BAG_UPDATE is collected per frame through `BagUpdaterFrame:MarkBagUpdateDirty` (`:597-601`).
- Bag bar: BAG_UPDATE_DELAYED (`Blizzard_MainMenuBarBagButtons/Shared/MainMenuBarBagButtons.lua:30`). The free-slot count comes from `GetContainerNumFreeSlots` (`:273,320`) and `CalculateTotalNumberOfFreeBagSlots` (`:432`).
- Bank panel (while shown): ACCOUNT_MONEY, BANK_TABS_CHANGED, BAG_UPDATE, BANK_TAB_SETTINGS_UPDATED, INVENTORY_SEARCH_UPDATE, ITEM_LOCK_CHANGED, PLAYER_MONEY (`UIP/Mainline/BankFrameTemplates.lua:622-630`, handler `:777-818`).
- Camelot bank frame: BANK_TABS_CHANGED (`UIP/Camelot/BankFrame.lua:193-195`). Bank bag buttons: PLAYERBANKSLOTS_CHANGED, PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED, BAG_CONTAINER_UPDATE (`:350-354`). Cost display: PLAYER_MONEY (`:412-414`).
- The bank opens through the interaction manager, not BANKFRAME_OPENED: `RegisterPlayerInteraction(Enum.PlayerInteractionType.Banker / CharacterBanker / AccountBanker, {frame="BankFrame", showFunc=BankFrame_Open})` (`BankFrameTemplates.lua:126-138`). The manager listens to PLAYER_INTERACTION_MANAGER_FRAME_SHOW/HIDE (`UIP/Shared/PlayerInteractionFrameManager.lua:166-174`). BANKFRAME_OPENED/CLOSED is only registered by EquipmentManager (`Blizzard_FrameXML/Mainline/EquipmentManager.lua:61-71`).
- **Not registered by any loaded code:** BANK_BAG_SLOT_FLAGS_UPDATED. ITEM_DATA_LOAD_RESULT is only registered through the AsyncCallbackSystem (`Blizzard_ObjectAPI/Mainline/AsyncCallbackSystem.lua:18`).

## 5. Bank on Forever

- `BankFrame` = `Camelot/BankFrame.xml:59` (inherits `BankFrameTemplate`, `Mainline/BankFrameTemplates.xml:667`). Child `BankPanel` (`Camelot/BankFrame.xml:86`) uses `itemButtonTemplate = CamelotBankItemButtonTemplate`, `maximumTotalSlotsPerPage = 88` (`:88-89`). The Camelot XML has **no TabSystem**, so the frame falls back to fixed tab IDs 1 = Character, 2 = Account (`BankFrameTemplates.lua:37-50`). Switching between the two happens through **side page tabs** (`BankPageTabTemplate`, `Camelot/BankFrame.lua:104-134,263-299`). Width 560 (`Camelot/BankFrame.lua:24`, `BankFrameRegistration.lua:17-20`).
- **The Forever bank is a "bags in the bank" hybrid.** It is controlled by `C_Bank.ShouldUsePlayerBagsInBank()` (`DOC/BankDocumentation.lua:322`). When true, the panel lays out **all purchased tabs' slots as one paged grid** of 8 columns, with up to 88 slots per page on Camelot (`BankFrameTemplates.lua:1084-1130`), and there are no per-tab buttons (`:687-689`, `:978-979`). The bank "tabs" are bag slots: the bank bag buttons pick up and drop bag items into container `Enum.BagIndex.Characterbanktab` (-2) / `Accountbanktab` (-3) at slot `bagSlotID` (`Camelot/BankFrame.lua:184-189,321-327,378-383`). Each bag slot maps to `CharacterBankTab_N` (`:312-319`). `GetBagIDFromBankTypeAndSlot` = `bagSlot + ITEM_INVENTORY_BANK_BAG_OFFSET (+ NUM_CHARACTER_BANK_SLOTS for Account)` (`:26-32`). Bank bag slot 1 is the base bank. The UI skips it (`:153-154`) and buys it automatically if it is free (`PurchaseFirstSlot`, `:197-206`). **[doubt]** The runtime value of ShouldUsePlayerBagsInBank is not visible in the code, but all Camelot code is written for it being true.
- Purchase: `C_Bank.PurchaseBankTab(bankType)` (**HasRestrictions = true**, `DOC/BankDocumentation.lua:311-318`), behind the static popup `CONFIRM_BUY_BANK_TAB` (`Camelot/BankFrame.lua:1-22`). Cost from `C_Bank.FetchNextPurchasableBankTabData(bankType)` → {tabCost, canAfford, purchasePromptTitle/Body/Confirmation} (`DOC/BankDocumentation.lua:454-462`). There is no `PurchaseSlot` or `GetBankSlotCost` in the loaded code.
- C_Bank list (`DOC/BankDocumentation.lua`): AreAnyBankTypesViewable 11, AutoDepositItemsIntoBank 20, BankBagTypeAndIDToInvSlot 30, CanDepositMoney 46, CanPurchaseBankTab 61, CanUseBank 76, CanViewBank 91, CanWithdrawMoney 106, CloseBankFrame 121, DepositMoney 125, DoesBankTypeSupportAutoDeposit 136, DoesBankTypeSupportMoneyTransfer 151, FetchBankLockedReason 166, FetchDepositedMoney 181, FetchMaxNumBankTabs 196, FetchNextPurchasableBankTabData 211, FetchNumPurchasedBankTabs 226, FetchPurchasedBankTabData 241 (→ BankTabData {ID, bankType, name, icon, depositFlags, …} `:440-450`), FetchPurchasedBankTabIDs 256, FetchViewableBankTypes 271, HasMaxBankTabs 280, IsItemAllowedInBankType 295, PurchaseBankTab 311, ShouldUsePlayerBagsInBank 322, UpdateBankTabSettings 331, WithdrawMoney 345. `Enum.BankLockedReason` `:426-436`.
- **Hiding BankFrame closes the bank:** `BankFrameBaseMixin:OnHide` calls `C_Bank.CloseBankFrame()` (`BankFrameTemplates.lua:104-109`). `OnShow` opens all bags (`:97-102`). `BankFrame_Open` closes the session when nothing can be viewed (`:111-124`). A replacement must not just `Hide()` BankFrame after it opens.
- **Depositing by right-click:** bag items call `C_Container.UseContainerItem(bag, slot, nil, BankFrame:GetActiveBankType(), false)` (`UIP/Mainline/ContainerFrame.lua:1609-1611`). `GetActiveBankType` returns nil while `BankPanel` is hidden (`BankFrameTemplates.lua:93-95`). A replacement bag must therefore pass the bank type itself. Bank items: left click picks up, right click uses (`:445-456`). Refundable items going to the account bank ask first (`:231-268,428-443`).
- Sort: `C_Container.SortBank(bankType)` (`BankFrameTemplates.lua:1862-1872`). Auto-deposit: `C_Bank.AutoDepositItemsIntoBank` (`:1290-1296`). Only the Mainline `BankFrame.xml` has the AutoDepositFrame (excluded on camelot), so Forever's bank shows no deposit-all button. `BankPanelTemplate` does include an `AutoSortButton` (`BankFrameTemplates.xml:617`).
- **[doubt] Reading bank contents with the bank closed:** nothing in the code says either way. All Blizzard reads happen while the panel is shown. Plan for a cache filled while the bank is open, and test in the game whether `GetContainerNumSlots(6)` returns more than 0 away from a banker.

## 6. Selling and junk

- `C_MerchantFrame.SellAllJunkItems()` `DOC/MerchantFrameDocumentation.lua:86`, `GetNumJunkItems` `:53`, `IsSellAllJunkEnabled` `:77`. Used at `UIP/Mainline/MerchantFrame.lua:210-212,482,1124-1125`. None is marked HasRestrictions.
- Right-click at a merchant: the same `C_Container.UseContainerItem` path (`ContainerFrame.lua:1611`). `CanSellItems()` = MerchantFrame shown and tab 1 (`:730-733`). `ShowContainerSellCursor` exists (§1).

## 7. Money and currencies

- `GetMoney()` → number (`DOC/PlayerScriptDocumentation.lua:642-647`). Event `PLAYER_MONEY`. `ACCOUNT_MONEY` for the account bank (`BankFrameTemplates.lua:809-812`). `C_Bank.FetchDepositedMoney(bankType)`.
- `C_CurrencyInfo.GetBackpackCurrencyInfo(index)` → {name, quantity, iconFileID, currencyTypesID} (`DOC/CurrencyInfoDocumentation.lua:97-109,645-652`). On Forever the backpack tracker is `Blizzard_TokenUI/Camelot/Blizzard_TokenUI.lua:632-695`: it loops `1..GetMaxTokensWatched()`, refreshes on `CURRENCY_DISPLAY_UPDATE`, and fires `TokenFrame.OnTokenWatchChanged`. The frame itself is created by `UIP/Mainline/ContainerFrame.lua:2456` (`BackpackTokenFrame`).

## 8. Secret values

- No function, return or field in the Container, Bank, Item, NewItems, CurrencyInfo, EquipmentManager or MerchantFrame docs carries SecretReturns, ConditionalSecret or SecretWhen… (grep over those files). Only `SecretArguments = "AllowedWhenUntainted"`, which concerns secret values passed *in*.
- `C_Secrets` (`DOC/SecretPredicateAPIDocumentation.lua:12-415`) has predicates for units, auras, spells, cooldowns and totems only. **There is no item or container predicate.**
- None of `UIP/` (except `Shared/CastingBarFrame.lua`), `Blizzard_MainMenuBarBagButtons` or `Blizzard_TokenUI` contains `issecretvalue`, `C_Secrets` or `canaccessvalue`.
- `GetContainerItemCooldown` / `GetItemCooldown` have **no** SecretWhenCooldownsRestricted flag. **[doubt]** That tag exists elsewhere 15 times, so test bag cooldowns in combat on the live client.
