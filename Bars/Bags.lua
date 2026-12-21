--[[-----------------------------------------------------------------------------
	The game's bag bar, which is still needed to change bags. It stays the game's, gets our
	look, and is see-through until the pointer or a carried item needs it.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, HUD, Media, dp = T.Bars, T.HUD, T.Media, T.dp
local ipairs, hooksecurefunc, After, GetCursorInfo = ipairs, hooksecurefunc, C_Timer.After, GetCursorInfo

-- In dp, and how often to look whether the pointer is still there, in seconds.
local RADIUS, PAD, LOOK = 8, 4, 0.2
-- How far the icon keeps from the edge of its button, in the game's units, so that bags stand apart.
local INSET = 2
local NAMES = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton" }

local buttons = {}
local near, carrying = false, false
local spring

local function mode()
	return T.Settings.Get("bags.show")
end

-- Whether it always takes its room in the corner.
function Bars.BagsStay()
	return not spring or mode() == "always"
end

-- ---------------------------------------------------------------------------
-- When it shows
-- ---------------------------------------------------------------------------

local function update()
	local show = mode()
	for _, button in ipairs(buttons) do
		button:EnableMouse(show ~= "never")
	end
	spring:To((show == "always" or show == "pointer" and (near or carrying)) and 1 or 0)
end

local function look()
	if _G.BagsBar:IsMouseOver() then
		After(LOOK, look)
	else
		near = false
		update()
	end
end

local function onEnter()
	if not near then
		near = true
		update()
		After(LOOK, look)
	end
end

-- ---------------------------------------------------------------------------
-- How it looks
-- ---------------------------------------------------------------------------

local function paintRing(ring)
	ring:SetVertexColor(T.Theme.Color("primary"))
end

-- The game puts its pictures back whenever a bag changes.
local function restyle(button)
	Bars.Hover(button)
	button:GetHighlightTexture():SetAllPoints(button.icon)
	button:GetNormalTexture():SetAlpha(0)
	if not button.icon:GetAtlas() then
		-- The key ring is narrower than its picture. A piece of a larger sheet is cut already.
		local cut = 0.42 * (button:GetWidth() - 2 * INSET) / (button:GetHeight() - 2 * INSET)
		button.icon:SetTexCoord(0.5 - cut, 0.5 + cut, 0.08, 0.92)
	end
	-- Around a bag that is open. The game's picture was a piece of a sheet.
	button.SlotHighlightTexture:SetTexCoord(0, 1, 0, 1)
	Bars.Ring(button.SlotHighlightTexture, button:GetWidth(), dp(2) / Bars.Scaled(button))
	paintRing(button.SlotHighlightTexture)
end

local function fitTexts(button)
	local scale = Bars.Scaled(button)
	Media.Text(button.Count, "labelSmall", "OUTLINE", scale)
	if button.FreeSlots then
		Media.Text(button.FreeSlots, "labelSmall", "OUTLINE", scale)
	end
end

local function dress(button)
	button.icon:RemoveMaskTexture(button.SquareMask)
	button.icon:ClearAllPoints()
	button.icon:SetPoint("TOPLEFT", INSET, -INSET)
	button.icon:SetPoint("BOTTOMRIGHT", -INSET, INSET)
	local mask = Media.ClipIcon(button.icon, button)
	if mask then
		mask:SetAllPoints(button.icon)
	end
	T.Theme.Bind(button.SlotHighlightTexture, paintRing)
	restyle(button)
	fitTexts(button)
	hooksecurefunc(button, "UpdateTextures", restyle)
	button:HookScript("OnEnter", onEnter)
end

-- The game draws new lines between the bags each time it lays them out.
local function hideLines(bar)
	for _, pool in ipairs({ bar.HorizontalDividersPool, bar.VerticalDividersPool }) do
		for line in pool:EnumerateActive() do
			line:SetAlpha(0)
		end
	end
end

function Bars.DressBags()
	local bar = _G.BagsBar
	HUD.Strip(bar)
	for _, name in ipairs(NAMES) do
		if _G[name] then
			buttons[#buttons + 1] = _G[name]
			dress(_G[name])
		end
	end
	if bar.UpdateDividers then
		hooksecurefunc(bar, "UpdateDividers", hideLines)
		if bar.HorizontalDividersPool then
			hideLines(bar)
		end
	end

	local card = HUD.Layer(bar)
	card:SetFrameLevel(bar:GetFrameLevel())
	HUD.Backdrop(card, RADIUS, 0.5)
	card.fit = function(self)
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", -dp(PAD), dp(PAD))
		self:SetPoint("BOTTOMRIGHT", dp(PAD), -dp(PAD))
		for _, button in ipairs(buttons) do
			fitTexts(button)
		end
	end
	card:fit()

	spring = T.Spring.New("effectsSlow", 1, function(value)
		bar:SetAlpha(value)
	end)
	update()
	spring:Snap(spring.target)
	T.Listen("HudChanged", update)
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("CURSOR_CHANGED")
	watcher:SetScript("OnEvent", function()
		local now = GetCursorInfo() == "item"
		if now ~= carrying then
			carrying = now
			update()
		end
	end)
end
