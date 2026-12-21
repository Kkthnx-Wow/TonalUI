--[[-----------------------------------------------------------------------------
	The game's bag windows: one for each bag, or one for all of them. The game keeps filling
	them, sorting them and counting the money, and keeps every click, so items can be used and
	sold as before. Only pictures, fonts and the places of a few parts are ours.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Theme, dp = T.HUD, T.Bars, T.Look, T.Media, T.Theme, T.dp
local ipairs, max, hooksecurefunc, CreateFrame = ipairs, math.max, hooksecurefunc, CreateFrame
local GetQuestInfo = C_Container.GetContainerItemQuestInfo

-- RADIUS in dp, the rest in the units of the window. EDGE: from its side to what lies in it,
-- as far as the game keeps its slots. MIDDLE: how far down the middle of the first line is, and
-- SEARCH that of the second.
local RADIUS, EDGE, PORTRAIT, MIDDLE, SEARCH = 20, 8, 28, 22, 54
local FIELD, BUTTON, TITLE, WORDS = 24, 24, 14, 12
-- The rings of a new item, and the size of the sign for an item that starts a quest.
local NEW, SIGN = 3, 18
local QUEST_R, QUEST_G, QUEST_B = Look.QUEST_R, Look.QUEST_G, Look.QUEST_B

-- ---------------------------------------------------------------------------
-- Items
-- ---------------------------------------------------------------------------

-- Button -> the sign on it for an item that starts a quest.
local signs = {}

local function paintPrimary(texture)
	texture:SetVertexColor(Theme.Color("nightPrimary"))
end

local function dressItem(button)
	Look.Item(button)
	-- What is filtered out, or cannot be put where you are about to put something, goes dark.
	Media.ClipIcon(button.ItemContextOverlay, button)

	-- The game lets both flash. Each time it also picks a picture for the first of them.
	local new, flash = button.NewItemTexture, button.flash
	new:SetBlendMode("BLEND")
	new:SetDrawLayer("OVERLAY", 4)
	Theme.Bind(new, paintPrimary)
	flash:SetTexture(Media.IconShape)
	flash:SetTexCoord(0, 1, 0, 1)
	flash:ClearAllPoints()
	flash:SetAllPoints(button)

	-- Around every item of a bag whose button in the bag bar is under the pointer.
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

local function refreshItem(button)
	if not signs[button] then
		dressItem(button)
	end
	local filled = button:HasItem()
	Look.RefreshItem(button, not filled)
	if not filled then
		-- The game draws a slot there, and in the window for all bags a picture of the bag.
		-- Ours is the tile below.
		button.icon:SetAlpha(0)
		button.EmptyBagIcon:SetAlpha(0)
	end

	local quest, starts = button.IconQuestTexture, false
	if filled and quest:IsShown() then
		local info = GetQuestInfo(button:GetBagID(), button:GetID())
		starts = info.questID and not info.isActive
		Look.TintItem(button, QUEST_R, QUEST_G, QUEST_B)
	end
	quest:SetAlpha(0)
	signs[button]:SetShown(starts)

	local new = button.NewItemTexture
	if new:IsShown() then
		new:SetTexCoord(0, 1, 0, 1)
		new:ClearAllPoints()
		new:SetAllPoints(button)
		Bars.Ring(new, button:GetWidth(), NEW)
		paintPrimary(new)
	end
end

-- Right after the game handed out its buttons, and each time it filled them.
local function refreshItems(window)
	for _, button in ipairs(window.Items) do
		refreshItem(button)
	end
end

-- ---------------------------------------------------------------------------
-- Money and currencies
-- ---------------------------------------------------------------------------

local function dressMoney(money)
	-- Without the game's box: there is hardly room between the items and the edge.
	Look.Hide(money.Border)
	for _, button in ipairs({ money.GoldButton, money.SilverButton, money.CopperButton }) do
		button:SetNormalFontObject(Look.Font("onNight", WORDS))
	end
end

local function refreshTokens(tokens)
	for _, token in ipairs(tokens.Tokens) do
		Look.Words(token.Count, "onNight", true)
	end
end

-- The currencies you watch come with another part of the game, which may load later.
local watched

local function dressTokens()
	local tokens = _G.BackpackTokenFrame
	if watched or not tokens then
		return
	end
	watched = tokens
	Look.Hide(tokens.Border)
	hooksecurefunc(tokens, "Update", refreshTokens)
	if tokens.Tokens then
		refreshTokens(tokens)
	end
end

-- ---------------------------------------------------------------------------
-- The windows
-- ---------------------------------------------------------------------------

local function placeClose(window)
	window.CloseButton:ClearAllPoints()
	window.CloseButton:SetPoint("CENTER", window, "TOPRIGHT", -EDGE - BUTTON / 2, -MIDDLE)
end

local function dressWindow(window)
	window.NineSlice:SetAlpha(0)
	window.Bg:SetAlpha(0)
	Look.Card(window, RADIUS)

	-- The game keeps its round mask on the portrait.
	local portrait = window.PortraitContainer.portrait
	portrait:ClearAllPoints()
	portrait:SetPoint("CENTER", window, "TOPLEFT", EDGE + PORTRAIT / 2, -MIDDLE)
	portrait:SetSize(PORTRAIT, PORTRAIT)
	-- Pictures of bags have a light frame of their own at the edge.
	portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	-- A click on it, or on the title, opens the menu of the bag.
	local menu = window.PortraitButton
	menu.Highlight:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, menu)
	spot:SetSize(PORTRAIT + 8, PORTRAIT + 8)
	spot:SetPoint("CENTER", portrait)
	Look.Light(menu, PORTRAIT / 2 + 4, spot):SetAlpha(0.16)
	local filter = window.FilterIcon
	if filter then
		filter:SetSize(16, 16)
		filter:ClearAllPoints()
		filter:SetPoint("CENTER", portrait, "BOTTOMRIGHT", -3, 3)
	end

	local title = window.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", EDGE + PORTRAIT + 8, -MIDDLE)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -EDGE - BUTTON - 2, -MIDDLE)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	Look.Words(title, "onNight", true, TITLE)

	window.CloseButton:SetSize(BUTTON, BUTTON)
	Look.IconButton(window.CloseButton, "close", 16)
	placeClose(window)
	if window.MoneyFrame then
		dressMoney(window.MoneyFrame)
		hooksecurefunc(window, "UpdateCurrencyFrames", dressTokens)
	end
	refreshItems(window)
	hooksecurefunc(window, "UpdateItemSlots", refreshItems)
	hooksecurefunc(window, "UpdateItems", refreshItems)
end

-- The field to search and the button to clean up move to the window that holds the backpack.
local function placeSearch(window)
	local box, sort = _G.BagItemSearchBox, _G.BagItemAutoSortButton
	if box:GetParent() ~= window or not box:IsShown() then
		return
	end
	sort:ClearAllPoints()
	sort:SetPoint("CENTER", window, "TOPRIGHT", -EDGE - BUTTON / 2, -SEARCH)
	box:ClearAllPoints()
	box:SetPoint("LEFT", window, "TOPLEFT", EDGE, -SEARCH)
	box:SetPoint("RIGHT", window, "TOPRIGHT", -EDGE - BUTTON - 4, -SEARCH)
	box:SetHeight(FIELD)
end

-- The game knows nothing of our upright bars. It stands the first bag on the side of the screen,
-- and every other one on the first.
local windows = {}

local function standAside()
	for _, window in ipairs(windows) do
		local _, to = window:GetPoint(1)
		if window:IsShown() and to == window:GetParent() then
			local scale, margin = Bars.Scaled(window), dp(T.Shell.MARGIN)
			window:ClearAllPoints()
			window:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", -(Bars.Side() + margin) / scale, (max(Bars.Corner(), margin) + margin) / scale)
		end
	end
end

HUD.Part(function()
	local whole = _G.ContainerFrameCombinedBags
	-- With a controller the game lays its bags out in another way.
	-- The inventory puts these windows away and has its own.
	if not (T.Settings.Get("bags.on") and whole) or InputUtil.IsGamepadUIEnabled() or T.Settings.Get("inventory.on") then
		return
	end
	windows[1] = whole
	local i = 1
	while _G["ContainerFrame" .. i] do
		windows[#windows + 1] = _G["ContainerFrame" .. i]
		i = i + 1
	end
	Look.Search(_G.BagItemSearchBox, FIELD, WORDS)
	_G.BagItemAutoSortButton:SetSize(BUTTON, BUTTON)
	Look.IconButton(_G.BagItemAutoSortButton, "sort", 18)
	for _, window in ipairs(windows) do
		dressWindow(window)
		hooksecurefunc(window, "UpdateSearchBox", placeSearch)
		placeSearch(window)
	end
	dressTokens()
	hooksecurefunc("UpdateContainerFrameAnchors", standAside)
	standAside()
end)
