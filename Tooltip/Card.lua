--[[-----------------------------------------------------------------------------
	The game's tooltips on a card of ours. The game keeps filling and sizing them, so what
	other addons write still shows. Nothing is written into a tooltip, and its text and size are
	not read, because both can be hidden. The tooltips of buffs and debuffs are closed to
	addons and keep the game's look.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Media, L, dp = T.HUD, T.Bars, T.Controls, T.Media, T.L, T.dp
local Get = T.Settings.Get
local max, ipairs, hooksecurefunc = math.max, ipairs, hooksecurefunc

local Tips = {}
T.Tips = Tips

-- In dp. INSET is how far the health bar stays from the edge of the card.
local RADIUS, LINE, BAR, INSET, WIDTH, HEIGHT = 12, 2, 6, 12, 240, 120

local NAMES = { "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
	"EmbeddedItemTooltip", "GameNoHeaderTooltip", "GameSmallHeaderTooltip", "BuffFrameTooltip", "SettingsTooltip", "QuickKeybindTooltip",
	-- Where a controller changes its bars (Blizzard_GamepadActionBars/ActionBarEditFrame.xml:145).
	"GamepadActionBarEditFrameActionTooltip" }

-- Tooltip -> its card, and the tooltips that stand in our place now.
local cards, placed = {}, {}
local holder
-- What a long tooltip may need over the inventory window, in dp.
local ROOM = 240

function Tips.Card(tip)
	return cards[tip]
end

-- ---------------------------------------------------------------------------
-- Health
-- ---------------------------------------------------------------------------

-- The tooltip ends above the bar, so the card reaches further down.
local function reach()
	return dp(BAR) + dp(INSET)
end

local function corner()
	local left, bottom, width, height = HUD.Rect(holder.mover)
	local wide, high = HUD.Root:GetSize()
	return (bottom + height / 2 < high / 2 and "BOTTOM" or "TOP") .. (left + width / 2 < wide / 2 and "LEFT" or "RIGHT")
end

-- How far aside a tooltip has to go for the open inventory window, in pixels: above it, or to
-- its left when there is no room above.
local function aside(point)
	local bags = TonalUIInventory
	if not bags or not bags:IsShown() or not bags:GetLeft() then return 0, 0 end
	local scale = Bars.Scaled(bags)
	local left, right, top, low = bags:GetLeft() * scale, bags:GetRight() * scale, bags:GetTop() * scale, bags:GetBottom() * scale
	local x, y, width, height = HUD.Rect(holder.mover)
	if x + width <= left or x >= right or y + height <= low or y >= top then return 0, 0 end
	local gap = dp(T.Shell.MARGIN)
	if top + gap + dp(ROOM) <= HUD.Root:GetHeight() then return 0, top + gap - y end
	return point:find("RIGHT") and left - gap - x - width or 0, 0
end

local function stand(tip)
	local point = corner()
	local x, lift = 0, 0
	if point:find("BOTTOM") then
		x, lift = aside(point)
		lift = lift + (cards[tip].tall and reach() or 0)
	end
	local scale = Bars.Scaled(tip)
	tip:ClearAllPoints()
	tip:SetPoint(point, holder, point, x / scale, lift / scale)
end

local function grow(tip, tall)
	local card = cards[tip]
	card.tall = tall
	card:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", 0, tall and -reach() or 0)
	card.health:SetShown(tall)
	if placed[tip] then
		stand(tip)
	end
end

-- The game's bar stays invisible and hands its value on, which may be hidden.
local function addHealth(tip, card)
	local theirs = tip.StatusBar
	local bar = T.Bar.New(card, BAR)
	card.health = bar
	bar:Hide()
	if not theirs then
		return
	end
	theirs:SetAlpha(0)
	theirs:HookScript("OnValueChanged", function(_, value)
		bar:SetValue(value)
	end)
	theirs:HookScript("OnShow", function()
		grow(tip, true)
	end)
	theirs:HookScript("OnHide", function()
		grow(tip, false)
	end)
end

-- ---------------------------------------------------------------------------
-- The card
-- ---------------------------------------------------------------------------

local function fit(card)
	card:SetScale(768 / T.Size.Screen())
	card.health:ClearAllPoints()
	card.health:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", dp(INSET), dp(INSET))
	card.health:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -dp(INSET), dp(INSET))
	if card.tall then
		grow(card.tip, true)
	end
end

local function plain(tip)
	cards[tip].ring:Hide()
	cards[tip].health:SetLook(T.Theme.Color("nightPrimary"))
end

-- A border in a color that has a meaning. It goes with the next contents.
function Tips.Ring(tip, r, g, b)
	local ring = cards[tip].ring
	ring:SetVertexColor(r, g, b)
	ring:Show()
end

-- The word above a tooltip for comparing, such as "Equipped".
local function dressHeader(tip)
	local header = tip.CompareHeader
	if not header then
		return
	end
	header:GetRegions():SetAlpha(0)
	local back = CreateFrame("Frame", nil, header)
	back:SetAllPoints(header)
	back:SetFrameLevel(header:GetFrameLevel())
	back:SetIgnoreParentScale(true)
	T.Size.Bind(back, function(self)
		self:SetScale(768 / T.Size.Screen())
	end)
	HUD.Veil(Controls.Shape(back, "night", 8))
end

local function dress(tip)
	tip.NineSlice:SetAlpha(0)
	local card = CreateFrame("Frame", nil, tip)
	card.tip = tip
	card:SetIgnoreParentScale(true)
	card:SetFrameLevel(tip:GetFrameLevel())
	card:SetPoint("TOPLEFT", tip, "TOPLEFT", 0, 0)
	card:SetPoint("BOTTOMRIGHT", tip, "BOTTOMRIGHT", 0, 0)
	HUD.Backdrop(card, RADIUS, 2, "night")
	card.ring = Controls.Outline(card, "nightPrimary", RADIUS, LINE)
	card.ring:Hide()
	cards[tip] = card
	addHealth(tip, card)
	plain(tip)
	T.Size.Bind(card, fit)
	dressHeader(tip)
	hooksecurefunc(tip, "SetOwner", function()
		placed[tip] = nil
		plain(tip)
	end)
end

-- ---------------------------------------------------------------------------
-- Text and place
-- ---------------------------------------------------------------------------

-- The fonts of every tooltip, so also of those that are closed to addons.
local function fitFonts()
	local scale = Bars.Scaled(UIParent)
	Media.Text(GameTooltipHeaderText, "titleSmall", nil, scale)
	Media.Text(GameTooltipText, "bodySmall", nil, scale)
	Media.Text(GameTooltipTextSmall, "labelSmall", nil, scale)
end

local function inwards()
	local _, factor = T.Size.Screen()
	return -(Bars.Side() + dp(T.Shell.MARGIN)) / factor
end

-- Above the bags, where those are.
local function upwards()
	local _, factor = T.Size.Screen()
	return (max(Bars.Corner(), dp(T.Shell.MARGIN)) + dp(T.Shell.MARGIN)) / factor
end

local function place(tip, owner)
	if not cards[tip] then
		return
	elseif Get("tip.place") == "pointer" then
		tip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", 16, 8)
	else
		placed[tip] = true
		stand(tip)
	end
end

HUD.Part(function()
	if not Get("tip.on") then
		return
	end
	holder = CreateFrame("Frame", "TonalUITooltip", HUD.Root)
	HUD.Movable(holder, {
		id = "tooltip",
		words = L["Tooltip"],
		point = "BOTTOMRIGHT",
		x = 0,
		y = 0,
		inwards = inwards,
		upwards = upwards,
		width = WIDTH,
		height = HEIGHT,
		radius = RADIUS,
		off = function()
			return Get("tip.place") == "pointer"
		end,
	})
	for _, name in ipairs(NAMES) do
		local tip = _G[name]
		if tip and not tip:IsForbidden() then
			T.SafeCall(dress, tip)
		end
	end
	fitFonts()
	T.Listen("SizeChanged", fitFonts)
	T.Listen("PlacesChanged", function()
		HUD.WhenSafe(holder.mover.update)
	end)
	T.Listen("InventoryMoved", function()
		for tip in pairs(placed) do
			if tip:IsShown() then stand(tip) end
		end
	end)
	hooksecurefunc("GameTooltip_SetDefaultAnchor", place)
	-- New contents without a new owner. Contents that are added to others keep their border.
	TooltipDataProcessor.AddTooltipPreCall(TooltipDataProcessor.AllTypes, function(tip, data)
		if cards[tip] and tip:GetPrimaryTooltipData() == data then
			plain(tip)
		end
	end)
	Tips.Fill()
end)
