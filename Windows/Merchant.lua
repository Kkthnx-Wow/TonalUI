--[[-----------------------------------------------------------------------------
	Buying, selling and trading: the game's merchant window with its buyback page, and the
	trade window. The game fills them, sets the prices and takes the clicks. Red icons and gray
	prices are what cannot be used or paid, so they stay.
	The field for your own money in a trade is closed to addons by the game. Nothing touches it.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Talk = T.HUD, T.Bars, T.Look, T.Media, T.Talk
local ipairs, pairs, next, hooksecurefunc, CreateFrame = ipairs, pairs, next, hooksecurefunc, CreateFrame

-- In the units of the window. TOP, FOOT: where the panel begins and ends. INSET: between the
-- side of a card and the item in it. COLUMN: between the two columns of goods.
local TOP, FOOT, INSET, COLUMN = 61, 30, 4, 6
-- The tabs below a window: the pill of the open one, and the room around it.
local PILL, GAP = 24, 4
-- The trade window: the round pictures begin here for the other player, and the two panels.
local OTHER, SIDE, UNDER = 176, 168, 56
-- The most goods on one page: 10 to buy, 12 to buy back.
local GOODS, OFFERS = 12, 7

-- ---------------------------------------------------------------------------
-- Tabs below a window, also for the mail
-- ---------------------------------------------------------------------------

local pills = {}

-- The game moves the words of a tab up and down with its own picture.
local function refreshTab(tab)
	local pill = pills[tab]
	if pill then
		local open = tab.LeftActive:IsShown()
		pill:SetShown(open)
		tab:SetNormalFontObject(Look.Font("onNightVariant", Talk.WORDS))
		tab:SetHighlightFontObject(Look.Font("onNight", Talk.WORDS))
		tab:SetDisabledFontObject(Look.Font(open and "onNight" or "nightFaint", Talk.WORDS))
		tab.Text:SetPoint("CENTER", tab, "CENTER", 0, 0)
	end
end

function Talk.Tabs(window, tabs)
	if not next(pills) then
		for _, name in ipairs({ "PanelTemplates_SelectTab", "PanelTemplates_DeselectTab", "PanelTemplates_SetDisabledTabState" }) do
			hooksecurefunc(name, refreshTab)
		end
	end
	local rail = CreateFrame("Frame", nil, window)
	rail:SetPoint("TOPLEFT", tabs[1], "TOPLEFT", -GAP, 0)
	rail:SetPoint("BOTTOMRIGHT", tabs[#tabs], "BOTTOMRIGHT", GAP, 0)
	rail:SetFrameLevel(window:GetFrameLevel())
	Look.Shape(rail, "night", T.Character.RADIUS)
	for i, tab in ipairs(tabs) do
		tab:ClearAllPoints()
		if i == 1 then
			tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", T.Character.EDGE + GAP, -GAP)
		else
			tab:SetPoint("TOPLEFT", tabs[i - 1], "TOPRIGHT", GAP, 0)
		end
		Look.Hide(tab)
		local spot = CreateFrame("Frame", nil, tab)
		spot:SetPoint("LEFT")
		spot:SetPoint("RIGHT")
		spot:SetHeight(PILL)
		pills[tab] = Look.Shape(tab, "nightContainer", PILL / 2)
		pills[tab]:SetAllPoints(spot)
		Look.Press(tab, Look.Light(tab, PILL / 2, spot))
		refreshTab(tab)
	end
end

-- ---------------------------------------------------------------------------
-- Merchant
-- ---------------------------------------------------------------------------

-- item -> the card behind it.
local goods = {}

local function refreshGood(item)
	local card = goods[item]
	if card then
		local button = item.ItemButton
		card:SetShown(button:IsShown())
		Look.RefreshItem(button)
		Look.Calm(item.Name)
	end
end

local function dressGood(item)
	local name = item:GetName()
	-- The game colors these two again and again, which would bring them back.
	item.SlotTexture:SetTexture(nil)
	_G[name .. "NameFrame"]:SetTexture(nil)
	Look.Item(item.ItemButton)
	Look.Face(item.Name)
	Talk.Coins(_G[name .. "MoneyFrame"])
	-- Dark, because the game colors words on it: quality, or what you cannot afford.
	goods[item] = Look.Shape(item, "night", Talk.CARD, "BACKGROUND", -1)
end

local function refreshMerchant()
	for item in pairs(goods) do
		refreshGood(item)
	end
	local window = _G.MerchantFrame
	Talk.Title(window, window.FilterDropdown:IsShown() and Talk.ABOVE or Talk.ALONE)
end

-- Selling junk and repairing. The game grays the icon while there is nothing to do.
local function dressTool(button)
	Look.Hide(button, button.Icon)
	Look.Picture(button.Icon, button)
	Bars.Hover(button)
end

local function dressMerchant()
	local window = _G.MerchantFrame
	Talk.Window(window, Talk.ABOVE)
	Talk.Panel(window, T.Character.EDGE, -TOP, -T.Character.EDGE, FOOT)
	for _, name in ipairs({ "MerchantExtraCurrencyInset", "MerchantExtraCurrencyBg", "MerchantMoneyInset", "MerchantMoneyBg" }) do
		local frame = _G[name]
		Look.Hide(frame)
		if frame.NineSlice then
			frame.NineSlice:SetAlpha(0)
		end
	end
	Look.Dropdown(window.FilterDropdown)
	Talk.Coins(_G.MerchantMoneyFrame)
	Talk.Texts("onNightVariant", "MerchantPageText")
	Talk.Pager(_G.MerchantPrevPageButton, _G.MerchantNextPageButton)

	for i = 1, GOODS do
		local item = _G["MerchantItem" .. i]
		dressGood(item)
		-- The goods stand a little inside their cards, and both columns inside the panel.
		item.ItemButton:ClearAllPoints()
		item.ItemButton:SetPoint("LEFT", INSET, 0)
		if i % 2 == 0 then
			item:ClearAllPoints()
			item:SetPoint("TOPLEFT", _G["MerchantItem" .. i - 1], "TOPRIGHT", COLUMN, 0)
		end
	end
	local first = _G.MerchantItem1
	first:ClearAllPoints()
	first:SetPoint("TOPLEFT", (window:GetWidth() - 2 * first:GetWidth() - COLUMN) / 2, -69)

	-- What was sold last, to buy it back. Its card begins behind the icon.
	local back = _G.MerchantBuyBackItem
	dressGood(back)
	goods[back]:ClearAllPoints()
	goods[back]:SetPoint("TOPLEFT", back.ItemButton, "TOP")
	goods[back]:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT")

	for _, name in ipairs({ "MerchantSellAllJunkButton", "MerchantRepairAllButton", "MerchantRepairItemButton", "MerchantGuildBankRepairButton" }) do
		dressTool(_G[name])
	end
	-- Names and qualities can come after the goods.
	hooksecurefunc("MerchantFrameItem_UpdateQuality", refreshGood)
	hooksecurefunc("MerchantFrame_Update", refreshMerchant)
	Talk.Tabs(window, { _G.MerchantFrameTab1, _G.MerchantFrameTab2 })
end

-- ---------------------------------------------------------------------------
-- Trade
-- ---------------------------------------------------------------------------

local function refreshOffer(prefix, id)
	local item = _G[prefix .. id .. "ItemButton"]
	if item then
		Look.RefreshItem(item)
		Look.Calm(_G[prefix .. id .. "Name"])
	end
end

local function refreshMine(id)
	refreshOffer("TradePlayerItem", id)
end

local function refreshTheirs(id)
	refreshOffer("TradeRecipientItem", id)
end

local function dressOffer(prefix, id)
	local name = prefix .. id
	local item, button = _G[name], _G[name .. "ItemButton"]
	-- The last one also holds a drawing for the item to enchant.
	Look.Hide(item)
	item.SlotTexture:SetTexture(nil)
	_G[name .. "NameFrame"]:SetTexture(nil)
	Look.Item(button)
	Look.Face(_G[name .. "Name"])
	-- The card begins behind the middle of the item and ends inside the panel.
	local spot = CreateFrame("Frame", nil, item)
	spot:SetPoint("TOPLEFT", button, "TOP")
	spot:SetPoint("BOTTOMRIGHT", -INSET, 0)
	-- Dark, because the game colors words on it: quality, or what you cannot afford.
	Look.Shape(item, "night", Talk.CARD, "BACKGROUND", -1):SetAllPoints(spot)
	refreshOffer(prefix, id)
end

-- A line around the side of a player who has accepted. The game shows its light in two parts.
local function dressAccepted(name, panel)
	local light = _G[name]
	Look.Hide(light)
	Look.Hide(_G[name .. "Enchant"])
	local ring = Look.Shape(light, "nightPrimary", T.Character.PANEL, "OVERLAY")
	Media.Ring(ring, T.Character.PANEL, Talk.RING)
	ring:SetAllPoints(panel)
end

local function dressTrade()
	local window, C = _G.TradeFrame, T.Character
	Talk.Window(window, Talk.ALONE)
	local width = window:GetWidth()
	local mine = Talk.Panel(window, C.EDGE, -UNDER, SIDE - width, FOOT - 2)
	local theirs = Talk.Panel(window, OTHER, -UNDER, -C.EDGE, FOOT - 2)
	for _, name in ipairs({ "TradeRecipientItemsInset", "TradeRecipientEnchantInset", "TradePlayerItemsInset", "TradePlayerEnchantInset",
		"TradePlayerInputMoneyInset", "TradeRecipientMoneyInset" }) do
		Look.Hide(_G[name])
		_G[name].NineSlice:SetAlpha(0)
	end
	Look.Hide(_G.TradeRecipientMoneyBg)
	Talk.Coins(_G.TradeRecipientMoneyFrame)

	-- The other player, as far from their panel as you are from yours. This frame measures what
	-- is in it, so nothing of ours goes into it.
	local other = window.RecipientOverlay
	other.portraitFrame:SetAlpha(0)
	other.portrait:SetSize(C.PORTRAIT, C.PORTRAIT)
	other:ClearAllPoints()
	other:SetPoint("TOPLEFT", OTHER - 2, -9)
	for name, left in pairs({ TradeFramePlayerNameText = C.WORDS, TradeFrameRecipientNameText = OTHER + C.PORTRAIT + 10 }) do
		local words = _G[name]
		words:ClearAllPoints()
		words:SetPoint("LEFT", window, "TOPLEFT", left, Talk.ALONE)
		words:SetJustifyH("LEFT")
		Look.Words(words, "onNight", true, 12)
	end
	Talk.Texts("onNightVariant", "TradeFramePlayerEnchantText", "TradeFrameRecipientEnchantText")

	for id = 1, OFFERS do
		dressOffer("TradePlayerItem", id)
		dressOffer("TradeRecipientItem", id)
	end
	hooksecurefunc("TradeFrame_UpdatePlayerItem", refreshMine)
	hooksecurefunc("TradeFrame_UpdateTargetItem", refreshTheirs)
	dressAccepted("TradeHighlightPlayer", mine)
	dressAccepted("TradeHighlightRecipient", theirs)

	Talk.Main(_G.TradeFrameTradeButton)
	-- The game warns with it that the other player changed the offer.
	_G.TradeFrameTradeButton.WarningIcon:SetAlpha(1)
	Talk.Side(_G.TradeFrameCancelButton)
end

HUD.Part(function()
	if T.Settings.Get("merchant.on") and T.Character then
		T.SafeCall(dressMerchant)
		T.SafeCall(dressTrade)
	end
end)
