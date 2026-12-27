--[[-----------------------------------------------------------------------------
	The game's own damage meter: its windows, their rows, and the list of spells that opens
	from a row. What it shows, its size and its place stay with the game and its Edit Mode.
	In a fight the numbers are secret: they are only drawn here, never read.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, Controls = T.HUD, T.Look, T.Media, T.Theme, T.Controls
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ipairs, max, hooksecurefunc = ipairs, math.max, hooksecurefunc

-- In the game's units. RADIUS: the corners of a card. BAR: those of a row. SMALL: the buttons in
-- the head, GLYPH: their icons. WORDS: the room beside the words of a row and of the head.
local RADIUS, BAR, SMALL, GLYPH, WORDS = 12, 4, 22, 16, 8
-- Between a window and the list that opens beside it.
local GAP = 6
-- How strong a class shows behind the words: they stay readable on the white of a priest too.
local STRENGTH = 0.25

-- ---------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------

local rows = {}

local function isThin(row)
	return row.style == Enum.DamageMeterStyle.Thin
end

local function calmGround(row)
	row.StatusBar.Background:SetAlpha(0)
	row.StatusBar.BackgroundEdge:SetAlpha(0)
end

-- In the thin style the words stand above the bar, so it can show its whole color.
local function paintFill(row)
	row.StatusBar:GetStatusBarTexture():SetAlpha(isThin(row) and 1 or STRENGTH)
end

-- The game has just set all places for its own art.
local function place(row)
	calmGround(row)
	paintFill(row)
	local bar = row.StatusBar
	local icon = row.Icon.Icon
	if icon:IsShown() then
		bar:SetPoint("LEFT", icon, "RIGHT", 4, 0)
	end
	if not isThin(row) then
		bar.Name:SetPoint("LEFT", WORDS, 0)
		bar.Value:SetPoint("RIGHT", -WORDS, 0)
	end
end

-- The game puts the picture of a specialization before that of the class, and hides its number from
-- us. The name of the class is never hidden. A spell has one only if its row stands for a player.
local function swapIcon(row)
	local class
	if row.GetSpellID then class = row.unitClassFilename else class = row.classFilename end
	T.Roles.ClassByName(row.Icon.Icon, class)
end

local function dressRow(row)
	if rows[row] then
		return
	end
	rows[row] = true
	local bar = row.StatusBar
	bar:SetStatusBarTexture(WHITE)
	local fill = bar:GetStatusBarTexture()
	local mask = Media.Clip(fill, bar)
	if mask then
		Media.Round(mask, BAR)
	end
	Look.Shape(bar, "nightRaised", BAR, "BACKGROUND", -8)
	Media.ClipIcon(row.Icon.Icon, row.Icon)
	Look.Words(bar.Name, "onNight", true)
	Look.Words(bar.Value, "onNight", true)
	Look.Press(row, Look.Light(row, BAR))
	-- A new picture for the bar has lost the color the game gave the old one.
	if row.statusBarColor then
		fill:SetVertexColor(row.statusBarColor:GetRGB())
	end
	place(row)
	swapIcon(row)
	hooksecurefunc(row, "UpdateIcon", swapIcon)
	hooksecurefunc(row, "UpdateStyle", place)
	hooksecurefunc(row, "UpdateBackground", calmGround)
	hooksecurefunc(row, "SetStatusBarColor", paintFill)
end

-- ---------------------------------------------------------------------------
-- Windows
-- ---------------------------------------------------------------------------

-- The corners of the card in dp, as the shadow wants them. The card does not grow with our scale.
local function round(card)
	local _, dot = T.Size.Screen()
	return RADIUS * T.Bars.Scaled(card:GetParent()) / dot
end

-- The shadow at level 2 as in Controls.Elevate: its smallest size, and its corners at full size.
local SHADOW, SHADOW_ROUND = 0.5, 28

-- Runs before the shadow draws itself again, because the card was bound first.
local function fitCard(card)
	card.shadow.size = max(SHADOW, round(card) / SHADOW_ROUND)
end

-- The card is drawn on the window itself: its level is so low that a frame below it would meet
-- its own shadow.
local function newCard(window)
	local card = HUD.Layer(window)
	local shape = Look.Shape(window, "night", RADIUS, "BACKGROUND", -8)
	shape:SetAllPoints(card)
	HUD.Veil(shape)
	card.shadow = Controls.Elevate(card, 2, round(card))
	card.fit = fitCard
	return card
end

local function smallButton(button, icon)
	button:SetSize(SMALL, SMALL)
	return Look.IconButton(button, icon, GLYPH)
end

-- The list of spells of one player.
local function dressSource(window)
	window.Background:SetAlpha(0)
	local card = newCard(window)
	card:SetPoint("TOPLEFT", GAP, 0)
	card:SetPoint("BOTTOMRIGHT", -GAP, 0)
	Look.Rows(window, dressRow)
	window.CloseButton:SetSize(16, 16)
	window.CloseButton:SetPoint("TOPRIGHT", -GAP, -1)
	Look.IconButton(window.CloseButton, "close", 12)
end

local function dressHead(window)
	local head = window.Header
	head:SetAlpha(0)
	local fold, settings, session, kind = window.MinimizeButton, window.SettingsDropdown, window.SessionDropdown, window.DamageMeterTypeDropdown
	local arrow = smallButton(fold, "keyboard_arrow_up")
	fold:ClearAllPoints()
	fold:SetPoint("RIGHT", head, "RIGHT", -4, 0)
	smallButton(settings, "settings")
	settings:ClearAllPoints()
	settings:SetPoint("RIGHT", fold, "LEFT", -2, 0)

	-- The fight that is shown, as one or two letters or a number.
	Look.Hide(session)
	Look.Shape(session, "nightRaised", BAR)
	Look.Press(session, Look.Light(session, BAR))
	Look.Words(session.SessionName, "onNightVariant", true)
	session:ClearAllPoints()
	session:SetPoint("RIGHT", settings, "LEFT", -2, 0)

	-- The game sets the time first and hangs the name of the list on it. The name leads here.
	smallButton(kind, "arrow_drop_down")
	kind:ClearAllPoints()
	kind:SetPoint("LEFT", head, "LEFT", 4, 0)
	local time, title = window.SessionTimer, kind.TypeName
	Look.Words(time, "onNightVariant")
	time:ClearAllPoints()
	time:SetPoint("RIGHT", session, "LEFT", -WORDS, 0)
	Look.Words(title, "onNight", true)
	title:ClearAllPoints()
	title:SetPoint("LEFT", kind, "RIGHT", 2, 0)
	title:SetPoint("RIGHT", time, "LEFT", -4, 0)
	return arrow
end

-- Your own row stands over the end of the list when its place is further down or up. It hides
-- the row behind it as a whole, or both would show half of their words. OVER: how far that row
-- looks out behind it.
local OVER = 10

local function paintOwn(ground)
	ground:SetColorTexture(Theme.Color("night"))
end

local function dressOwn(window, row)
	dressRow(row)
	local ground = row:CreateTexture(nil, "BACKGROUND", nil, -8)
	Theme.Bind(ground, paintOwn)
	hooksecurefunc(window, "ShowLocalPlayerEntry", function(_, above)
		ground:ClearAllPoints()
		ground:SetPoint("TOPLEFT", 0, above and 0 or OVER)
		ground:SetPoint("BOTTOMRIGHT", 0, above and -OVER or 0)
	end)
end

local windows = {}

local function dressWindow(window)
	if not window or windows[window] then
		return
	end
	windows[window] = true
	local body = window.MinimizeContainer
	local card = newCard(window)
	card:SetPoint("TOPLEFT")
	local arrow = dressHead(window)
	body.Background:SetAlpha(0)
	hooksecurefunc(window, "UpdateBackground", function()
		body.Background:SetAlpha(0)
	end)
	Look.Words(body.NotActive, "onNightVariant")
	Look.Rows(body, dressRow)
	dressOwn(window, body.LocalPlayerEntry)
	dressSource(body.SourceWindow)

	-- Folded, only the head is left.
	local function fold()
		local open = body:IsShown()
		card:SetPoint("BOTTOMRIGHT", open and window or window.Header, "BOTTOMRIGHT")
		Look.SetIcon(arrow, open and "keyboard_arrow_up" or "keyboard_arrow_down")
	end
	fold()
	hooksecurefunc(window, "SetMinimized", fold)
end

local function dress()
	local meter = _G.DamageMeter
	if not (meter and meter.SetupSessionWindow) then
		return
	end
	hooksecurefunc(meter, "SetupSessionWindow", function(_, _, data)
		dressWindow(data.sessionWindow)
	end)
	for _, window in ipairs({ meter:GetChildren() }) do
		if window.MinimizeContainer then
			dressWindow(window)
		end
	end
end

HUD.Part(function()
	if T.Settings.Get("meter.on") and _G.DamageMeter then
		dress()
	end
end)
