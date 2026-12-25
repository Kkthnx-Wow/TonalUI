--[[-----------------------------------------------------------------------------
	The game's group panel at the left edge: a handle while it is closed, and a card with ready
	check, roles, countdown, markers and the ways out of the group.
	The game's party and raid frames can hang on the panel, which makes the panel itself
	protected, but none of its parts (measured 2026-12-22). So the panel is never moved or sized
	in here: the card is a frame of ours with a height of its own, and the parts are placed on
	it each time the game has laid them out. The markers for the ground are cast by the game's
	own buttons, so nothing is written into them and none of their functions is replaced.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Theme, Controls = T.HUD, T.Look, T.Theme, T.Controls
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, CreateFrame

-- In the units of the panel, which is 222 wide. PAD: from the edge of the card to its parts.
-- OVER: how far the card reaches past the screen, so only its right corners are round.
local WIDTH, PAD, GAP, OVER = 222, 12, 4, 24
local RADIUS, CHIP, WORDS = 16, 8, 12
local INNER = WIDTH - 2 * PAD
local HEAD, ACTION, MARK, TAB, BUTTON = 24, 36, 36, 24, 28
local HANDLE_W, HANDLE_H = 20, 56

local function place(part, ...)
	part:ClearAllPoints()
	part:SetPoint(...)
end

-- ---------------------------------------------------------------------------
-- Chips: a tab, a marker or a filter that is on or off
-- ---------------------------------------------------------------------------

local chips = {}

local function newChip(button, inset)
	local spot = CreateFrame("Frame", nil, button)
	spot:SetPoint("TOPLEFT", inset, -inset)
	spot:SetPoint("BOTTOMRIGHT", -inset, inset)
	spot:SetFrameLevel(button:GetFrameLevel())
	chips[button] = Look.Shape(button, "nightRaised", CHIP, "BACKGROUND", -1)
	chips[button]:SetAllPoints(spot)
	Look.Press(button, Look.Light(button, CHIP, spot))
end

local function setChip(button, on)
	Controls.Paint(chips[button], on and "nightContainer" or "nightRaised")
end

-- ---------------------------------------------------------------------------
-- Actions
-- ---------------------------------------------------------------------------

-- In the order of the game. OURS: what only changes the game's own raid frames, which are gone
-- while ours stand in their place.
local ACTIONS = { "difficulty", "editMode", "settings", "hiddenModeToggle", "everyoneIsAssistButton", "readyCheckButton", "rolePollButton", "countdownButton" }
local OURS = { settings = true, hiddenModeToggle = true }

local function paintAction(picture)
	picture:SetVertexColor(Theme.Color("onNightVariant"))
end

-- The game draws these in one color with even lines, so they stay and get ours.
local function dressAction(button)
	local picture = button:GetNormalTexture()
	button:SetSize(ACTION, ACTION)
	picture:SetDesaturated(true)
	Theme.Bind(picture, paintAction)
	Look.Press(button, Look.Light(button, ACTION / 2))
	local ticked = button.GetCheckedTexture and button:GetCheckedTexture()
	if ticked then
		Look.Reuse(ticked, "nightContainer", ACTION / 2, button)
		ticked:SetDrawLayer("BACKGROUND")
	end
end

-- ---------------------------------------------------------------------------
-- Markers
-- ---------------------------------------------------------------------------

local MARKERS = 8
local ACTIVE = { "GM-button-marker-selected", "GM-button-marker-applied", "GM-button-marker-appliedSelected" }
local signs = {}

local function isActive(button)
	for _, atlas in ipairs(ACTIVE) do
		if Look.Shows(button.backgroundTexture, atlas) then
			return true
		end
	end
	return false
end

local function refreshMarkers()
	local markers = _G.CompactRaidFrameManager.displayFrame.raidMarkers
	for i = 1, MARKERS do
		local button = markers["raidMarker" .. i]
		setChip(button, button:IsEnabled() and isActive(button))
		button.markerTexture:SetAlpha(button:IsEnabled() and 1 or 0.38)
	end
	for button, sign in pairs(signs) do
		sign:SetAlpha(button:IsEnabled() and 1 or 0.38)
	end
end

local function refreshTabs(markers)
	for _, tab in ipairs(markers.Tabs) do
		local open = tab == markers.activeTab
		setChip(tab, open)
		tab:SetNormalFontObject(Look.Font(open and "onNight" or "onNightVariant", WORDS))
		tab:SetSize((INNER - GAP) / 2, TAB)
	end
end

local function dressMarker(button, column, row, icon)
	button.backgroundTexture:SetAlpha(0)
	button:SetSize(MARK, MARK)
	place(button, "TOPLEFT", (column - 1) * (INNER - MARK) / 4, -TAB - GAP - (row - 1) * (MARK + GAP))
	newChip(button, 0)
	if icon then
		button.markerTexture:SetAlpha(0)
		signs[button] = Look.Glyph(button, icon, 18, "onNight")
		signs[button]:SetPoint("CENTER")
	end
end

local function dressMarkers(markers)
	markers.BG:SetAlpha(0)
	markers:SetSize(INNER, TAB + 2 * (GAP + MARK))
	local last
	for _, tab in ipairs(markers.Tabs) do
		Look.Hide(tab)
		newChip(tab, 0)
		tab:SetHighlightFontObject(Look.Font("onNight", WORDS))
		if last then
			place(tab, "LEFT", last, "RIGHT", GAP, 0)
		else
			place(tab, "TOPLEFT")
		end
		last = tab
	end
	for i = 1, MARKERS do
		dressMarker(markers["raidMarker" .. i], (i - 1) % 4 + 1, i > 4 and 2 or 1)
	end
	dressMarker(markers.raidMarkerRemove, 5, 1, "close")
	dressMarker(markers.raidMarkerReset, 5, 2, "restart_alt")
	hooksecurefunc(markers, "SetTab", refreshTabs)
	hooksecurefunc("CompactRaidFrameManager_UpdateRaidIcons", refreshMarkers)
	refreshTabs(markers)
	refreshMarkers()
end

-- ---------------------------------------------------------------------------
-- Roles and groups of a raid
-- ---------------------------------------------------------------------------

local ROLES = { "filterRoleTank", "filterRoleHealer", "filterRoleDamager" }
local filters = {}

local function refreshFilters()
	for button, atlas in pairs(filters) do
		setChip(button, button:IsEnabled() and Look.Shows(button:GetNormalTexture(), atlas))
	end
end

-- useless: our raid frames do not listen to these, so they only count who is alive.
local function dressFilter(button, atlas, useless)
	Look.Hide(button)
	button:SetNormalFontObject(Look.Font("onNight", WORDS))
	button:SetHighlightFontObject(Look.Font("onNight", WORDS))
	button:SetDisabledFontObject(Look.Font("onNightVariant", WORDS))
	newChip(button, 0)
	if useless then
		button:EnableMouse(false)
	else
		filters[button] = atlas
	end
end

local function dressFilters(options, useless)
	local wide = (INNER - 2 * GAP) / 3
	for i, key in ipairs(ROLES) do
		local button = options[key]
		dressFilter(button, "common-button-tertiary-selected-small", useless)
		button:SetSize(wide, BUTTON)
		place(button, "TOPLEFT", (i - 1) * (wide + GAP), 0)
	end
	wide = (INNER - 3 * GAP) / 4
	for i, button in ipairs(options.filterGroupButtons) do
		dressFilter(button, "common-button-tertiary-selected", useless)
		-- It is a picture of the button too, and tells which group is yours.
		button.PlayerIndicator:SetAlpha(1)
		Look.Sign(button.PlayerIndicator)
		button:SetShown(not useless)
		button:SetSize(wide, BUTTON)
		place(button, "TOPLEFT", ((i - 1) % 4) * (wide + GAP), -(BUTTON + GAP) * (i > 4 and 2 or 1))
	end
	options:SetSize(INNER, useless and BUTTON or 3 * BUTTON + 2 * GAP)
	if not useless then
		hooksecurefunc("CompactRaidFrameManager_UpdateFilterInfo", refreshFilters)
		refreshFilters()
	end
end

-- ---------------------------------------------------------------------------
-- The panel
-- ---------------------------------------------------------------------------

local card, useless

-- The game shows what your place in the group allows. From there on the places are ours.
local function arrange()
	local panel = _G.CompactRaidFrameManager
	local display, bottom = panel.displayFrame, panel.BottomButtons
	-- The lines between the parts come from a pool.
	Look.Hide(panel)
	local y = PAD + HEAD + PAD

	local function put(part, x)
		place(part, "TOPLEFT", panel, "TOPLEFT", x or PAD, -y)
	end

	local function line(part, gap)
		if part:IsShown() then
			put(part)
			y = y + part:GetHeight() + (gap or PAD)
		end
	end

	line(display.filterOptions)
	local shown = {}
	for _, key in ipairs(ACTIONS) do
		local button = display[key]
		if useless and OURS[key] then
			button:Hide()
		elseif button:IsShown() then
			shown[#shown + 1] = button
		end
	end
	for i, button in ipairs(shown) do
		local column = (i - 1) % 5
		if i > 1 and column == 0 then
			y = y + ACTION + GAP
		end
		put(button, PAD + column * (INNER - ACTION) / 4)
	end
	if #shown > 0 then
		y = y + ACTION + PAD
	end
	line(display.raidMarkers)
	line(display.RestrictPingsLabel, GAP)
	line(display.RestrictPingsDropdown)
	-- The way out of a dungeon's group only takes room where there is one.
	local instance = _G.CompactRaidFrameManagerLeaveInstanceGroupButton
	local can = instance:IsEnabled()
	instance:SetAlpha(can and 1 or 0)
	instance:EnableMouse(can)
	bottom:SetHeight(can and 2 * BUTTON + GAP or BUTTON)
	line(bottom)
	card:SetHeight(y)
	-- The game shows them on the closed panel too, where ours would look out from the edge.
	if not display:IsShown() then
		bottom:Hide()
	end
end

local function dressHead(panel)
	local display, back, forward = panel.displayFrame, panel.toggleButtonBack, panel.toggleButtonForward
	local mode, label, count, options = display.ModeControlDropdown, display.label, display.memberCountLabel, _G.CompactRaidFrameManagerDisplayFrameOptionsButton
	back:SetSize(HEAD, HEAD)
	-- Beside the card and not on it, so it has to lie higher to get the click.
	back:SetFrameLevel(display:GetFrameLevel() + 2)
	Look.IconButton(back, "chevron_left", 18)
	place(back, "TOPRIGHT", -PAD + GAP, -PAD)

	forward:SetSize(HANDLE_W, HANDLE_H)
	Look.IconButton(forward, "chevron_right", 18, CHIP)
	place(forward, "TOPRIGHT", 0, -PAD)
	local spot = CreateFrame("Frame", nil, forward)
	spot:SetPoint("TOPLEFT", -OVER, 0)
	spot:SetPoint("BOTTOMRIGHT")
	Look.Card(spot, CHIP, forward)

	local last = back
	if useless then
		options:Hide()
	else
		options:SetSize(HEAD, HEAD)
		Look.IconButton(options, "settings", 16)
		place(options, "RIGHT", back, "LEFT")
		last = options
	end
	Look.Words(count, "onNightVariant", true, WORDS)
	place(count, "RIGHT", last, "LEFT", -GAP, 0)
	Look.Words(label, "onNight", true, 14)
	place(label, "LEFT", panel, "TOPLEFT", PAD, -PAD - HEAD / 2)
	Look.Dropdown(mode)
	place(mode, "TOPLEFT", PAD, -PAD)
	-- The name of the group stands below the list to choose it from.
	local function refresh()
		label:SetAlpha(mode:IsShown() and 0 or 1)
	end
	mode:HookScript("OnShow", refresh)
	mode:HookScript("OnHide", refresh)
	refresh()
end

local function dressBottom(bottom)
	local leave, instance = _G.CompactRaidFrameManagerLeavePartyButton, _G.CompactRaidFrameManagerLeaveInstanceGroupButton
	bottom:SetWidth(INNER)
	for _, button in ipairs({ leave, instance }) do
		button:SetSize(INNER, BUTTON)
		Look.Button(button, "nightRaised", "nightPrimary", WORDS)
	end
	place(leave, "TOP")
	place(instance, "TOP", leave, "BOTTOM", 0, -GAP)
	Look.OnUse(instance, arrange)
end

HUD.Part(function()
	local panel = _G.CompactRaidFrameManager
	if not panel or not T.Settings.Get("manager.on") then
		return
	end
	T.SafeCall(function()
		local display = panel.displayFrame
		useless = T.Settings.Get("group.raid")
		card = CreateFrame("Frame", nil, display)
		card:SetPoint("TOPLEFT", panel, "TOPLEFT", -OVER, 0)
		card:SetPoint("RIGHT", panel, "RIGHT")
		card:SetFrameLevel(display:GetFrameLevel())
		card:EnableMouse(true)
		local ground = Look.Card(card, RADIUS, display)
		-- The game's glow lies on the panel, one frame above the one that holds our card.
		if panel.FrameGlow then
			Look.FocusFrame(panel.FrameGlow, ground, panel)
		end
		dressHead(panel)
		dressFilters(display.filterOptions, useless)
		for _, key in ipairs(ACTIONS) do
			dressAction(display[key])
		end
		dressMarkers(display.raidMarkers)
		Look.Words(display.RestrictPingsLabel, "onNightVariant", false, WORDS)
		Look.Dropdown(display.RestrictPingsDropdown)
		display.RestrictPingsDropdown:SetWidth(INNER)
		dressBottom(panel.BottomButtons)
		hooksecurefunc("CompactRaidFrameManager_UpdateOptionsFlowContainer", arrange)
		arrange()
		-- The panel is as high as the game's own layout, and it would take the clicks beside the
		-- handle and below the card.
		HUD.WhenSafe(function()
			panel:EnableMouse(false)
		end)
	end)
end)
