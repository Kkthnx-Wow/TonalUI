--[[-----------------------------------------------------------------------------
	The look of the buttons that stay the game's own: pet, stances, possession, the shaman's
	totems and leaving a vehicle. The game decides what they do and when they show. Nothing
	is written into its frames, only pictures change, and cards of ours lie behind.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, Controls, HUD, Media, dp = T.Bars, T.Controls, T.HUD, T.Media, T.dp
local floor, ipairs, hooksecurefunc = math.floor, ipairs, hooksecurefunc
local scaled = Bars.Scaled

-- In the units of the game's bars. Its rows stand 4 apart.
local PAD = 2
local RADIUS = 8
local FADED = 0.38

-- What has to be measured again when a size changes: object -> function(object).
local fits = {}

local function fit(object, fn)
	fits[object] = fn
	fn(object)
end

-- A frame of ours in pixels that comes and goes with one of the game's.
local function layer(parent, level)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetIgnoreParentScale(true)
	frame:SetFrameLevel(level)
	fit(frame, function(self)
		self:SetScale(HUD.Root:GetEffectiveScale())
	end)
	return frame
end

-- scale: of the game's bar, where first is a frame of ours.
local function around(card, first, last, scale)
	local pad = floor(PAD * (scale or scaled(first)))
	card:ClearAllPoints()
	card:SetPoint("BOTTOMLEFT", first, "BOTTOMLEFT", -pad, -pad)
	card:SetPoint("TOPRIGHT", last, "TOPRIGHT", pad, pad)
end

-- ---------------------------------------------------------------------------
-- Pet, stances, possession
-- ---------------------------------------------------------------------------

local function clear(texture)
	if texture then
		texture:SetTexture(nil)
	end
end

local function paintCorners(corners)
	corners:SetVertexColor(T.Theme.Color("pictureRing"))
end

-- A button made from the game's ActionButtonTemplate.
local function dress(button)
	clear(button.SlotArt)
	clear(button.SlotBackground)
	clear(button:GetNormalTexture())
	button.icon:RemoveMaskTexture(button.IconMask)
	Bars.Picture(button)
	button.cooldown:ClearAllPoints()
	button.cooldown:SetAllPoints(button)
	button.HotKey:SetTextColor(1, 1, 1)
	-- The corners mark what the pet can cast on its own, and the running line what it does.
	T.Theme.Bind(button.AutoCastOverlay.Corners, paintCorners)
	T.Theme.Bind(button.AutoCastOverlay.Shine, paintCorners)

	fit(button, function(self)
		local scale = scaled(self)
		Bars.Ring(self:GetCheckedTexture(), self:GetWidth(), dp(2) / scale)
		Media.Text(self.HotKey, "labelSmall", "OUTLINE", scale)
		Media.Text(self.Count, "labelSmall", "OUTLINE", scale)
		Media.Text(self.cooldown:GetCountdownFontString(), "titleSmall", "OUTLINE", scale)
		self.HotKey:ClearAllPoints()
		self.HotKey:SetPoint("TOPRIGHT", self, "TOPRIGHT", -dp(2) / scale, -dp(1) / scale)
	end)
end

local function showPetKey(button)
	local key = GetBindingKey("BONUSACTIONBUTTON" .. button:GetID())
	if key then
		button.HotKey:SetText(T.Settings.Get("bars.keys") and Bars.ShortKey(key) or "")
	end
end

function Bars.ShowPetKeys()
	for _, button in ipairs(_G.PetActionBar.actionButtons) do
		showPetKey(button)
	end
end

local function dressBar(bar, withTiles)
	for _, button in ipairs(bar.actionButtons) do
		dress(button)
		if withTiles then
			-- On the place of the button, because the game hides an empty button.
			Bars.Tile(button:GetParent()):SetAllPoints(button)
		end
	end
	-- Not a child of the bar, which measures its children to find its own size. The place
	-- of the first button shows whenever the bar does.
	local card = layer(bar.actionButtons[1]:GetParent(), bar:GetFrameLevel())
	HUD.Backdrop(card, RADIUS)
	fit(card, function(self)
		self:SetScale(HUD.Root:GetEffectiveScale())
		local frame = Bars.Around(bar)
		around(self, frame, frame, scaled(bar))
	end)
end

-- ---------------------------------------------------------------------------
-- Totems
-- ---------------------------------------------------------------------------

local function arrow(button, icon)
	clear(button:GetNormalTexture())
	local paint = layer(button, button:GetFrameLevel())
	paint:SetAllPoints(button)
	Controls.Glyph(paint, icon, 18, "onSurface"):SetPoint("CENTER")
	Bars.Hover(button)
	return paint
end

-- The game makes the buttons of its totem list when it first needs them.
local choices = {}
local function dressChoices()
	for _, button in ipairs(_G.MultiCastFlyoutFrame.buttons or {}) do
		if not choices[button] then
			choices[button] = true
			Media.ClipIcon(button.icon, button)
			Bars.Hover(button)
		end
	end
end

local function dressTotems()
	local bar, summon, recall = _G.MultiCastActionBarFrame, _G.MultiCastSummonSpellButton, _G.MultiCastRecallSpellButton
	for i = 1, NUM_MULTI_CAST_BUTTONS_PER_PAGE do
		-- The picture of an empty slot tells its element, so it stays.
		local slot = _G["MultiCastSlotButton" .. i]
		clear(slot.overlayTex)
		Media.ClipIcon(slot.background, slot)
		Bars.Hover(slot)
	end
	for i = 1, NUM_MULTI_CAST_PAGES * NUM_MULTI_CAST_BUTTONS_PER_PAGE do
		local button = _G["MultiCastActionButton" .. i]
		clear(button.overlayTex)
		dress(button)
	end
	for _, button in ipairs({ summon, recall }) do
		clear(_G[button:GetName() .. "Highlight"])
		dress(button)
	end

	local card = layer(bar, bar:GetFrameLevel())
	HUD.Backdrop(card, RADIUS)
	local function wrap()
		local count = bar.numActiveSlots
		if count > 0 then
			around(card, summon:IsShown() and summon or _G.MultiCastSlotButton1, recall:IsShown() and recall or _G["MultiCastSlotButton" .. count])
		end
	end
	fit(card, function(self)
		self:SetScale(HUD.Root:GetEffectiveScale())
		wrap()
	end)
	hooksecurefunc("MultiCastActionBarFrame_Update", wrap)

	local list = _G.MultiCastFlyoutFrame
	clear(list.top)
	clear(list.middle)
	local back = layer(list, list:GetFrameLevel())
	back:SetAllPoints(list)
	HUD.Backdrop(back, RADIUS)
	arrow(_G.MultiCastFlyoutFrameCloseButton, "keyboard_arrow_down")
	HUD.Backdrop(arrow(_G.MultiCastFlyoutFrameOpenButton, "keyboard_arrow_up"), RADIUS, 1)
	hooksecurefunc("MultiCastFlyoutFrame_ToggleFlyout", dressChoices)
end

-- ---------------------------------------------------------------------------
-- Leaving a vehicle or a flight
-- ---------------------------------------------------------------------------

local function dressLeave(button)
	clear(button:GetNormalTexture())
	local card = layer(button, button:GetFrameLevel() - 1)
	card:SetAllPoints(button)
	HUD.Backdrop(card, RADIUS)
	local glyph = Controls.Glyph(card, "close", 24, "onSurface")
	glyph:SetPoint("CENTER")
	local function update()
		-- The game puts its own highlight back.
		Bars.Hover(button)
		-- Off once the landing is asked for.
		glyph:SetAlpha(button:IsEnabled() and 1 or FADED)
	end
	update()
	hooksecurefunc(button, "Update", update)
	button:HookScript("OnClick", update)
end

-- ---------------------------------------------------------------------------

-- After another size, also one from Edit Mode.
function Bars.FitExtra()
	for object, fn in pairs(fits) do
		fn(object)
	end
end

function Bars.DressGame()
	dressBar(_G.PetActionBar, true)
	for _, button in ipairs(_G.PetActionBar.actionButtons) do
		hooksecurefunc(button, "SetHotkeys", showPetKey)
	end
	Bars.ShowPetKeys()
	dressBar(_G.StanceBar)
	dressBar(_G.PossessActionBar)
	dressLeave(_G.MainMenuBarVehicleLeaveButton)
	local _, class = UnitClass("player")
	if class == "SHAMAN" then
		dressTotems()
	end
end
