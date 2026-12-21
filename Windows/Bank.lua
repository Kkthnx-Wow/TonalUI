--[[-----------------------------------------------------------------------------
	The game's bank, dressed like the bag windows. The game keeps making, filling and placing
	every slot and keeps every click. Using, picking up or sorting a bank item is only allowed
	while the game's own fields are untouched, so nothing here writes them, replaces a function
	or calls the game's refresh: it hooks after the game and changes pictures, fonts and the
	places of parts the game sets only once.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Theme = T.HUD, T.Bars, T.Look, T.Media, T.Theme
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame

-- RADIUS in dp, the rest in the units of the window. The game starts its slots 63 down and 47
-- in from either side, so the two rows above them fit in that room: MIDDLE and SEARCH are how
-- far down their middles are, GRID and GRID_RIGHT where the slots begin and end.
local RADIUS, EDGE, PORTRAIT, MIDDLE, SEARCH, GRID, GRID_RIGHT = 20, 8, 28, 18, 44, 47, 46
local FIELD, BUTTON, TITLE, WORDS = 24, 24, 14, 12
-- The rings of the slots of a bag under the pointer, and the size of the quest sign.
local NEW, SIGN = 3, 18
local QUEST_R, QUEST_G, QUEST_B = 1, 0.82, 0
-- The pages, as on the character window: a rail with a pill behind the open one.
local RAIL, PILL_W, PILL_H, PAGE, GAP = 60, 52, 32, 22, 6

local function paintPrimary(texture)
	texture:SetVertexColor(Theme.Color("nightPrimary"))
end

-- ---------------------------------------------------------------------------
-- Slots
-- ---------------------------------------------------------------------------

-- Button -> the quest sign on it. Ours, so nothing is written into the game's buttons.
local signs = {}

local function dressSlot(button)
	Look.Item(button)
	button.Background:SetAlpha(0)
	Media.ClipIcon(button.ItemContextOverlay, button)
	-- Around every slot of a bank bag under the pointer.
	local bag = button.BagIndicator
	bag:SetBlendMode("BLEND")
	bag:ClearAllPoints()
	bag:SetAllPoints(button)
	bag:SetDrawLayer("OVERLAY", 4)
	Bars.Ring(bag, button:GetWidth(), NEW)
	Theme.Bind(bag, paintPrimary)

	local sign = button:CreateFontString(nil, "OVERLAY")
	sign:SetFont(Media.Medium, SIGN, "OUTLINE")
	sign:SetPoint("TOPLEFT", 4, -1)
	sign:SetTextColor(QUEST_R, QUEST_G, QUEST_B)
	sign:SetText("!")
	signs[button] = sign
end

-- After every refresh of the game: it draws its slot frame again each time.
local function refreshSlot(button)
	if not signs[button] then
		dressSlot(button)
	end
	local info, quest = button.itemInfo, button.questItemInfo
	Look.RefreshItem(button, info == nil)
	local starts = false
	if info and quest and (quest.isQuestItem or quest.questID) then
		starts = quest.questID ~= nil and not quest.isActive
		Look.TintItem(button, QUEST_R, QUEST_G, QUEST_B)
	end
	button.IconQuestTexture:SetAlpha(0)
	signs[button]:SetShown(starts)
end

-- ---------------------------------------------------------------------------
-- Bank bags
-- ---------------------------------------------------------------------------

local locks = {}

local function refreshBag(button)
	Look.RefreshItem(button, button.item == nil)
	button.DisabledOverlay:SetAlpha(0)
	locks[button]:SetShown(button.DisabledOverlay:IsShown())
end

local function dressBag(button)
	Look.Item(button)
	button.Background:SetAlpha(0)
	if button.HighlightTexture then
		button.HighlightTexture:SetAlpha(0)
	end
	-- A slot not bought yet: a lock on an empty tile.
	local lock = Look.Glyph(button, "lock", 20, "onNightVariant")
	lock:SetPoint("CENTER")
	locks[button] = lock
	hooksecurefunc(button, "SetItemInternal", refreshBag)
end

local function refreshBags(window)
	for button in window.itemButtonBagPool:EnumerateActive() do
		if not locks[button] then
			dressBag(button)
		end
		refreshBag(button)
	end
end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

local rail
-- Tab -> the spot its pill and icon are centered on.
local spots = {}

-- The game puts the icon back to its own size, crop and place each time a tab is selected or
-- pressed, so it is placed again after each of those.
local function placeIcon(tab)
	local icon = tab.Icon
	icon:ClearAllPoints()
	icon:SetPoint("CENTER", spots[tab])
	icon:SetSize(PAGE, PAGE)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

local function dressTab(tab)
	Look.Hide(tab, tab.Icon)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", 2, 0)
	Look.Reuse(tab.SelectedTexture, "nightContainer", PILL_H / 2, spot)
	-- The game draws the selected look above the icon; the pill belongs behind it.
	tab.SelectedTexture:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(tab.HighlightTexture, PILL_H / 2, spot)
	-- The game's picture of the page, clipped like an item, in the middle of the pill.
	tab.Icon:RemoveMaskTexture(tab.Mask)
	Look.Picture(tab.Icon, tab)
	spots[tab] = spot
	tab:HookScript("OnMouseDown", placeIcon)
	tab:HookScript("OnMouseUp", placeIcon)
end

local function order(tab)
	return (tab.bankType == Enum.BankType.Account and 100 or 0) + (tab.pageNumber or 0)
end

-- The game stacks one tab for each page beside the window, also when there is only one.
local function refreshTabs(window)
	local first, last, count = nil, nil, 0
	for tab in window.bankPageTabPool:EnumerateActive() do
		if not spots[tab] then
			dressTab(tab)
		end
		placeIcon(tab)
		count = count + 1
		-- The game stacks the character's pages first, then those shared by the account.
		if not first or order(tab) < order(first) then
			first = tab
		end
		if not last or order(tab) > order(last) then
			last = tab
		end
	end
	-- A single tab is neither seen nor in the way of the pointer.
	local many = count > 1
	for tab in window.bankPageTabPool:EnumerateActive() do
		tab:SetAlpha(many and 1 or 0)
		tab:EnableMouse(many)
	end
	rail:SetShown(many)
	if many then
		-- A small gap between the window and the rail. The game anchors the first tab anew each
		-- time and the others to it, so moving the first moves them all.
		first:ClearAllPoints()
		first:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, -60)
		rail:ClearAllPoints()
		-- Centered on the pills, which stand 2 to the right of the middle of each tab.
		rail:SetPoint("TOP", first, "TOP", 2, 4)
		rail:SetPoint("BOTTOM", last, "BOTTOM", 2, -4)
		rail:SetWidth(RAIL)
	end
end

-- ---------------------------------------------------------------------------
-- Money and buying
-- ---------------------------------------------------------------------------

local function dressCoins(money)
	for _, button in ipairs({ money.GoldButton, money.SilverButton, money.CopperButton }) do
		button:SetNormalFontObject(Look.Font("onNight", WORDS))
	end
end

local function dressMoney(panel)
	local money = panel.MoneyFrame
	Look.Hide(money.Border)
	dressCoins(money.MoneyDisplay)
	for _, button in ipairs({ money.WithdrawButton, money.DepositButton }) do
		Look.Button(button, "nightLine", "onNight", 11)
	end
	-- The price of the next bag slot, and the button to buy it.
	dressCoins(panel.MoneyDisplay)
	-- The game's file declares this button in an odd way, so it may be missing.
	if panel.PurchaseButton then
		Look.Button(panel.PurchaseButton, "nightPrimary", "night", WORDS)
	end
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function dressWindow(window)
	local panel = window.BankPanel
	for _, art in ipairs({ window.NineSlice, window.Bg, window.TopTileStreaks, panel.NineSlice }) do
		art:SetAlpha(0)
	end
	Look.Hide(window)
	Look.Hide(panel.EdgeShadows)
	Look.Card(window, RADIUS)

	local portrait = window.PortraitContainer.portrait
	portrait:ClearAllPoints()
	portrait:SetPoint("CENTER", window, "TOPLEFT", EDGE + PORTRAIT / 2, -MIDDLE)
	portrait:SetSize(PORTRAIT, PORTRAIT)

	local title = window.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", EDGE + PORTRAIT + 8, -MIDDLE)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -EDGE - BUTTON - 2, -MIDDLE)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	Look.Words(title, "onNight", true, TITLE)

	local close = window.CloseButton
	close:SetSize(BUTTON, BUTTON)
	Look.IconButton(close, "close", 16)
	close:ClearAllPoints()
	close:SetPoint("CENTER", window, "TOPRIGHT", -EDGE - BUTTON / 2, -MIDDLE)

	-- Search and clean up in one row above the slots, lined up with them.
	local box, sort = window.BankItemSearchBox, panel.AutoSortButton
	Look.Search(box, FIELD, WORDS)
	sort:SetSize(BUTTON, BUTTON)
	Look.IconButton(sort, "sort", 18)
	sort:ClearAllPoints()
	sort:SetPoint("CENTER", window, "TOPRIGHT", -GRID_RIGHT - BUTTON / 2, -SEARCH)
	box:ClearAllPoints()
	box:SetPoint("LEFT", window, "TOPLEFT", GRID, -SEARCH)
	box:SetPoint("RIGHT", window, "TOPRIGHT", -GRID_RIGHT - BUTTON - 8, -SEARCH)
	box:SetHeight(FIELD)

	Look.Words(window.BagText, "onNightVariant", false, WORDS)
	Look.Words(window.BagCost, "onNightVariant", false, WORDS)
	dressMoney(panel)

	rail = CreateFrame("Frame", nil, window)
	rail:SetFrameLevel(window:GetFrameLevel())
	Look.Shape(rail, "night", 16)
	rail:Hide()

	hooksecurefunc(window, "RefreshBagButtons", refreshBags)
	hooksecurefunc(window, "RefreshPageTabs", refreshTabs)
end

HUD.Part(function()
	local window = _G.BankFrame
	local mixin = _G.CamelotBankPanelItemButtonMixin
	if not (T.Settings.Get("bank.on") and window and window.BankPanel and mixin) then
		return
	end
	-- Each slot gets its functions from this table when the game makes it, on the first visit.
	hooksecurefunc(mixin, "Refresh", refreshSlot)
	dressWindow(window)
end)
