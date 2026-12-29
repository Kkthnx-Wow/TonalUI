--[[-----------------------------------------------------------------------------
	The list of spells a button opens, such as the tracking of a hunter. LibActionButtonKit
	makes, fills and opens it, also in combat. Here are only its look, the way it opens and the
	arrow on the button.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, HUD, Media, Size, Theme, dp = T.Bars, T.HUD, T.Media, T.Size, T.Theme, T.dp
local ipairs, min, pi, hooksecurefunc, CreateFrame = ipairs, math.min, math.pi, hooksecurefunc, CreateFrame

local Kit = Bars.Kit
local list = Kit.Flyout.frame

-- In dp, as on the bars. ARROW: the box of our arrow, twice as wide as high (Tools/make-pointer.py). OUT: how far its
-- middle lies outside of the button.
local PAD, RADIUS, ARROW, OUT = 4, 12, 24, 5

-- In pixels, from the library (Flyout.lua).
local GAP = 4

-- ---------------------------------------------------------------------------
-- The arrow
-- ---------------------------------------------------------------------------

-- Way -> the edge the arrow stands at, its turn, and where to from there.
local PLACES = {
	UP = { "TOP", 0, 0, 1 },
	DOWN = { "BOTTOM", pi, 0, -1 },
	LEFT = { "LEFT", pi / 2, -1, 0 },
	RIGHT = { "RIGHT", -pi / 2, 1, 0 },
}

local function paintArrow(arrow)
	arrow:SetVertexColor(Theme.Color("onScrim"))
end

-- Beside the button, so that the icon and the key stay free. Between two bars there is room for it.
local function placeArrow(button)
	local arrow = button.FlyoutArrow
	if not arrow:IsShown() then
		return
	end
	local place = PLACES[button:GetParent():GetAttribute("kit-flyoutdir") or "UP"]
	local wide = dp(ARROW)
	arrow:SetSize(wide, wide / 2)
	arrow:ClearAllPoints()
	arrow:SetPoint("CENTER", button, place[1], place[3] * dp(OUT), place[4] * dp(OUT))
	arrow:SetRotation(place[2])
end

-- The arrow lies in the frame for the texts of the button.
local function fitArrow(arrow)
	Media.Arrow(arrow, dp(ARROW))
	placeArrow(arrow:GetParent():GetParent())
end

function Bars.DressArrow(button)
	local arrow = button.FlyoutArrow
	arrow:SetTexCoord(0, 1, 0, 1)
	Size.Bind(arrow, fitArrow)
	Theme.Bind(arrow, paintArrow)
end

-- ---------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------

local card

-- Around the first and the last spell that show. The card is not protected, so this may run in combat.
local function wrap()
	local first, last = Kit.Flyout.buttons[1], nil
	for _, button in ipairs(Kit.Flyout.buttons) do
		if button:IsShown() then
			last = button
		end
	end
	local opener = Kit:GetFlyoutOpener()
	if not (opener and last) then
		return
	end
	local way = opener:GetParent():GetAttribute("kit-flyoutdir") or "UP"
	if way == "DOWN" or way == "LEFT" then
		first, last = last, first
	end
	local pad = dp(PAD)
	-- The library leaves GAP between the button and the first spell, at any size. The card must not lie on the button.
	local near = min(pad, GAP)
	card:ClearAllPoints()
	card:SetPoint("BOTTOMLEFT", first, "BOTTOMLEFT", way == "RIGHT" and -near or -pad, way == "UP" and -near or -pad)
	card:SetPoint("TOPRIGHT", last, "TOPRIGHT", way == "LEFT" and near or pad, way == "DOWN" and near or pad)
end

local dressed = {}

local function dress(button)
	if dressed[button] then
		return
	end
	dressed[button] = true
	-- Leaves room for the card and its shadow.
	button:SetFrameLevel(list:GetFrameLevel() + 3)
	Bars.Tile(button)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.icon, button)
	Bars.Hover(button)
end

local host = {}

function Bars.DressFlyout()
	-- The library gives the spells the width of the button that opens them. That is only as large on the same scale.
	list:SetParent(HUD.Root)
	list:SetFrameStrata("DIALOG")
	card = CreateFrame("Frame", nil, list)
	card:SetFrameLevel(list:GetFrameLevel() + 1)
	HUD.Backdrop(card, RADIUS)
	Bars.FlyoutCard = card
	for _, button in ipairs(Kit.Flyout.buttons) do
		dress(button)
	end
	Kit.RegisterCallback(host, "FlyoutButtonCreated", function(_, button)
		dress(button)
	end)
	Kit.RegisterCallback(host, "FlyoutShown", function(_, opener)
		wrap()
		-- The card would cut it in half, and the list itself shows the way now.
		opener.FlyoutArrow:SetAlpha(0)
		-- From one open list to another the library tells before it has placed the spells.
		C_Timer.After(0, wrap)
	end)
	Kit.RegisterCallback(host, "FlyoutHidden", function(_, opener)
		opener.FlyoutArrow:SetAlpha(1)
	end)
	hooksecurefunc(Kit.Update, "FlyoutArrow", placeArrow)
end

-- ---------------------------------------------------------------------------
-- The way it opens
-- ---------------------------------------------------------------------------

-- As the game's bars do (Blizzard_ActionBar/Shared/ActionBar.lua:225): across the bar, to the middle of the screen.
-- upright: whether the bar has more rows than columns.
function Bars.TurnFlyout(bar, upright)
	local left, bottom, width, height = HUD.Rect(bar.mover)
	local way
	if upright then
		way = left + width / 2 > HUD.Root:GetWidth() / 2 and "LEFT" or "RIGHT"
	else
		way = bottom + height / 2 < HUD.Root:GetHeight() / 2 and "UP" or "DOWN"
	end
	if bar:GetAttribute("kit-flyoutdir") ~= way then
		Kit:SetFlyoutDirection(bar, way)
	end
end
