--[[-----------------------------------------------------------------------------
	The game's minimap on a card. What the game draws around it goes away: the status bar
	shows the zone, the time and mail. The game's own frame for the map stays, but hidden, so
	its buttons still answer when ours press them.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, Media, Size, dp = T.L, T.HUD, T.Shell, T.Controls, T.Media, T.Size, T.dp
local ipairs, max, abs, hooksecurefunc, InCombatLockdown = ipairs, math.max, math.abs, hooksecurefunc, InCombatLockdown
local Get = T.Settings.Get

-- In dp. INSET is how far the corner buttons stay inside the map.
local CORNER, GLYPH, INSET, RADIUS = 28, 18, 6, 16
local CLAMP = "CLAMPTOBLACKADDITIVE"

local Map = {}
Shell.Map = Map

local card

local function isRound()
	return Get("map.shape") == "circle"
end

-- ---------------------------------------------------------------------------
-- The map
-- ---------------------------------------------------------------------------

-- Only other addons ask for this, to keep their pins inside the map.
local function shapeName()
	return isRound() and "ROUND" or "SQUARE"
end

-- Inside some buildings the game shows a piece of the world map instead.
local function maskHybrid()
	local map = _G.HybridMinimap
	if map then
		map.CircleMask:SetTexture(isRound() and Media.Circle or Media.MapShape, CLAMP, CLAMP)
		map.CircleMask:SetAllPoints(map)
	end
end

local function mask()
	local round = isRound()
	Minimap:SetMaskTexture(round and Media.Circle or Media.MapShape)
	-- The game draws the edge of quest areas as a circle.
	for _, kind in ipairs({ "Quest", "Task", "Arch" }) do
		local set = Minimap["Set" .. kind .. "BlobRingScalar"]
		if set then
			set(Minimap, round and 1 or 0)
		end
	end
	maskHybrid()
end

local function drawShape()
	local round = isRound()
	card.square:SetShown(not round)
	card.round:SetShown(round)
	mask()
	card.coords:SetShown(Get("map.coords") and Minimap:IsShown())
	card.showDay()
end

-- The map keeps the game's scale, so that the marks on it keep their size.
local function inside()
	local pixels = dp(Get("map.size"))
	local scale = T.Bars.Scaled(UIParent)
	Minimap:SetScale(scale)
	Minimap:SetSize(pixels / scale, pixels / scale)
	Minimap:ClearAllPoints()
	Minimap:SetPoint("CENTER", card, "CENTER", 0, 0)
	-- The map is only drawn for its new size after a change of zoom.
	local zoom = Minimap:GetZoom()
	Minimap:SetZoom(zoom > 0 and zoom - 1 or 1)
	Minimap:SetZoom(zoom)
	drawShape()
end

-- ---------------------------------------------------------------------------
-- The corners
-- ---------------------------------------------------------------------------

local function placeCorner(self)
	local away = dp(Shell.PAD) + dp(INSET)
	local left, low = self.corner:find("LEFT"), self.corner:find("BOTTOM")
	self:SetSize(T.dpEven(CORNER), T.dpEven(CORNER))
	-- Beside another one that has the corner while it shows.
	local aside = self.beside and self.beside:IsShown() and T.dpEven(CORNER) + dp(4) or 0
	self:ClearAllPoints()
	self:SetPoint(self.corner, card, self.corner, left and away + aside or -away - aside, low and away or -away)
end

-- A round button in a corner of the card. Without onClick it is only a picture.
local function newCorner(corner, icon, onClick, tip, role)
	local button = CreateFrame(onClick and "Button" or "Frame", nil, card)
	button.corner = corner
	button:SetFrameLevel(card:GetFrameLevel() + 20)
	HUD.Veil(Controls.Shape(button, "surfaceContainer", CORNER / 2))
	button.glyph = Controls.Glyph(button, icon, GLYPH, role or "onSurface", true)
	button.glyph:SetPoint("CENTER")
	if onClick then
		Controls.Interactive(button, CORNER / 2, "onSurface")
		button:SetScript("OnClick", onClick)
		Controls.Tip(button, tip)
	end
	Size.Bind(button, placeCorner)
	return button
end
Map.NewCorner = newCorner

-- The game's own button lies invisible on ours, so that it opens its own menu.
local function addTracking()
	local tracking = _G.MinimapCluster.Tracking
	local button = tracking.Button
	local corner = newCorner("BOTTOMLEFT", "location_searching")
	corner.layer = Controls.Shape(corner, "onSurface", CORNER / 2, "ARTWORK", 1)
	corner.layer:SetAlpha(0)
	tracking:SetParent(corner)
	tracking:ClearAllPoints()
	tracking:SetAllPoints(corner)
	button:ClearAllPoints()
	button:SetAllPoints(corner)
	for _, art in ipairs({ tracking.Background, button.StateTexture, button.AddTexture }) do
		Shell.PutAway(art)
	end
	button:HookScript("OnEnter", function()
		corner.layer:SetAlpha(0.08)
	end)
	button:HookScript("OnLeave", function()
		corner.layer:SetAlpha(0)
	end)
	card.tracking = corner
end

-- Without our status bar nothing else would tell of mail.
local function addMail()
	local corner = newCorner("TOPRIGHT", "mail", nil, nil, "primary")
	corner:RegisterEvent("UPDATE_PENDING_MAIL")
	corner:RegisterEvent("PLAYER_ENTERING_WORLD")
	local function update(self)
		self:SetShown(HasNewMail() and Minimap:IsShown() or false)
		if card.day then
			placeCorner(card.day)
		end
	end
	corner:SetScript("OnEvent", update)
	corner.update = update
	update(corner)
	card.mail = corner
end

local function showDay()
	card.day:SetShown(Get("map.day") and Minimap:IsShown())
end

-- The game shows a sun or a moon on its own map, and that goes away with the rest. Clicks on ours go
-- through to the map.
local function addDay()
	local corner = newCorner("TOPRIGHT", "light_mode")
	corner.beside = card.mail
	placeCorner(corner)
	corner:EnableMouse(true)
	Controls.Tip(corner)
	-- After the scripts, in case hanging one on it lets it take clicks again.
	corner:SetMouseClickEnabled(false)
	local function update(isDay)
		Controls.SetIcon(corner.glyph, isDay and "light_mode" or "bedtime", true)
		corner.tip = isDay and L["Day"] or L["Night"]
	end
	corner:RegisterEvent("DIEL_CYCLE_CHANGED")
	corner:SetScript("OnEvent", function(_, _, isDay)
		update(isDay)
	end)
	update(C_DateAndTime.IsDayTime())
	card.day = corner
end

-- ---------------------------------------------------------------------------
-- The eye of the group finder
-- ---------------------------------------------------------------------------

local eyePlacing
local function placeEye()
	local eye = _G.QueueStatusButton
	-- In Edit Mode the game still calls a place the default one while the player moves it.
	if eyePlacing or EditModeManagerFrame:IsEditModeActive() or not eye:IsInDefaultPosition() then
		return
	elseif InCombatLockdown() and eye:IsProtected() then
		return HUD.WhenSafe(placeEye)
	end
	eyePlacing = true
	local away = (dp(Shell.PAD) + dp(INSET) + dp(CORNER / 2)) / T.Bars.Scaled(eye)
	eye:ClearAllPointsBase()
	eye:SetPointBase("CENTER", card, "TOPLEFT", away, -away)
	_G.QueueStatusFrame:UpdatePosition(FrameUtil.GetScreenQuadrant(eye), true)
	eyePlacing = false
end

-- ---------------------------------------------------------------------------
-- Coordinates on the map
-- ---------------------------------------------------------------------------

local function styleCoords(self)
	Media.Text(self.label, "labelSmall", "OUTLINE")
	self:SetSize(dp(80), dp(16))
	self:SetPoint("BOTTOM", card, "BOTTOM", 0, dp(Shell.PAD) + dp(INSET))
end

local function addCoords()
	local holder = CreateFrame("Frame", nil, card)
	holder:SetFrameLevel(card:GetFrameLevel() + 20)
	holder.label = holder:CreateFontString(nil, "OVERLAY")
	holder.label:SetPoint("CENTER")
	Size.Bind(holder, styleCoords)
	T.Theme.Bind(holder.label, function(label)
		label:SetTextColor(T.Theme.Color("onScrim"))
	end)
	local ticker
	local function tick()
		holder.label:SetText(Shell.Coordinates() or "")
	end
	holder:Hide()
	holder:SetScript("OnShow", function()
		tick()
		ticker = ticker or C_Timer.NewTicker(0.5, tick)
	end)
	holder:SetScript("OnHide", function()
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
	end)
	card.coords = holder
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

-- Behind everything, because the map of a building lies lower than the rest of the HUD.
local function addBacks()
	card.square = CreateFrame("Frame", nil, card)
	card.round = CreateFrame("Frame", nil, card)
	for _, back in ipairs({ card.square, card.round }) do
		back:SetAllPoints(card)
		back:SetFrameStrata("BACKGROUND")
		back:SetFrameLevel(2)
	end
	HUD.Backdrop(card.square, RADIUS)
	local disk = Controls.Circle(card.round, "surfaceContainer", "BACKGROUND")
	disk:SetAllPoints(card.round)
	HUD.Veil(disk)
end

-- Whether the quick settings lie over the card.
local covered = false

local function showBacks()
	local alpha = Minimap:IsShown() and not covered and 1 or 0
	card.square:SetAlpha(alpha)
	card.round:SetAlpha(alpha)
end

-- The quick settings open over the map and are rounder, so the corner of the card would look out from behind.
-- A card moved elsewhere keeps its back. panel: nil once they close.
function Shell.CoverMap(panel)
	if not card or not card.square then return end
	covered = panel ~= nil and math.abs(card:GetRight() - panel:GetRight()) < 1 and math.abs(card:GetTop() - panel:GetTop()) < 1
	showBacks()
end

local function measure()
	local size = Shell.MapSize()
	return size, size
end

-- The game has a key that hides the map. The card goes with it.
local function followMap()
	local shown = Minimap:IsShown()
	showBacks()
	-- Hidden and not only clear, or it would still take clicks.
	card.tracking:SetShown(shown)
	card.coords:SetShown(shown and Get("map.coords"))
	card.showDay()
	if card.mail then
		card.mail:update()
	end
end

-- The game pings inside a circle only, so the corners of the square are ours.
local function pingCorner()
	if isRound() then
		return
	end
	local scale, x, y = Minimap:GetEffectiveScale(), GetCursorPosition()
	local middle, height = Minimap:GetCenter()
	x, y = x / scale - middle, y / scale - height
	local half = Minimap:GetWidth() / 2
	if x * x + y * y >= half * half and max(abs(x), abs(y)) <= half then
		Minimap:PingLocation(x, y)
	end
end

local function takeMap()
	-- The map is no button, so it has no OnClick.
	Minimap:HookScript("OnMouseUp", pingCorner)
	Minimap:SetParent(card)
	Minimap:SetFrameLevel(card:GetFrameLevel() + 2)
	-- The wheel presses these two, which works while they are hidden.
	for _, part in ipairs({ Minimap.ZoomIn, Minimap.ZoomOut, Minimap.ZoomHitArea, _G.MinimapBackdrop, _G.MinimapCluster }) do
		Shell.PutAway(part)
	end
	hooksecurefunc(_G.MinimapCluster, "UpdateMinimapConfig", mask)
	Minimap:HookScript("OnShow", followMap)
	Minimap:HookScript("OnHide", followMap)
end

local function onEvent(_, event, name)
	if event == "UI_SCALE_CHANGED" then
		HUD.WhenSafe(card.mover.update)
	elseif name == "Blizzard_HybridMinimap" then
		maskHybrid()
	end
end

HUD.Part(function()
	if not Shell.IsOn("map") then
		return
	end
	card = CreateFrame("Frame", "TonalUIMinimap", HUD.Root)
	addBacks()
	addTracking()
	addCoords()
	if not Shell.IsOn("status") then
		addMail()
	end
	addDay()
	card.showDay = showDay
	takeMap()
	_G.GetMinimapShape = shapeName
	HUD.Movable(card, {
		id = "minimap",
		words = L["Minimap"],
		point = "TOPRIGHT",
		x = -Shell.MARGIN,
		y = -Shell.MARGIN - (Shell.IsOn("status") and Shell.High or 0),
		measure = measure,
		radius = RADIUS,
		inside = inside,
	})
	-- Only now, so that the buttons of addons never follow a card without a place.
	Map.Card = card
	hooksecurefunc(_G.QueueStatusButton, "SetPoint", placeEye)
	placeEye()
	local function later()
		HUD.WhenSafe(placeEye)
	end
	T.Listen("SizeChanged", later)
	EventRegistry:RegisterCallback("EditMode.Exit", later, card)
	card:RegisterEvent("UI_SCALE_CHANGED")
	card:RegisterEvent("ADDON_LOADED")
	card:SetScript("OnEvent", onEvent)
end)
