--[[-----------------------------------------------------------------------------
	What only some classes have: combo points of rogues and druids, the totems of a
	shaman and the mana a druid does not see in a form. The numbers may be hidden, so
	only the game's own widgets look at them.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Color, Theme, Media, Size, dp = T.HUD, T.Values, T.Controls, T.Color, T.Theme, T.Media, T.Size, T.dp
local ipairs, pairs, select, floor, max, min, issecretvalue = ipairs, pairs, select, math.floor, math.max, math.min, issecretvalue
local GetTotemInfo, GetTotemDuration, UnitPower, UnitPowerMax, InCombatLockdown = GetTotemInfo, GetTotemDuration, UnitPower, UnitPowerMax, InCombatLockdown
local Get = T.Settings.Get

local POINTS = 5
-- In dp. Above the card: closer to it than to the debuffs of the focus card over them. Below a
-- nameplate the castbar makes room, as much as above them. Half of each is for the ring of the glow.
local ABOVE, BELOW = 4, 4
-- All five bars together on the card.
local WHOLE = 216
-- The color of each point, from the first to the last.
local STEPS = { "nightRed", "nightOrange", "nightYellow", "nightLime", "nightGreen" }
-- As wide together as the combo points.
local TOTEMS = { width = 51, radius = 4, gap = 4 }
-- Seconds left when a totem starts to pulse, as in KkthnxUI.
local LAST = 10
-- By the slots of the game: fire, earth, water, air.
local ELEMENTS = { "#F2662E", "#B8854A", "#4090F2", "#A0DCF2" }

local function isClass(name)
	return select(2, UnitClass("player")) == name
end

-- ---------------------------------------------------------------------------
-- Combo points
-- ---------------------------------------------------------------------------

local function paintPiece(piece)
	piece:SetVertexColor(Theme.Color(piece.role))
end

-- A painted picture. Its height and corners are options, so arrangePoints gives it a shape, and nothing
-- else does when the size of the screen changes.
local function newPiece(frame, role, layer)
	local piece = frame:CreateTexture(nil, layer or "BACKGROUND")
	piece:SetAllPoints(frame)
	piece.role = role
	Theme.Bind(piece, paintPiece)
	return piece
end

-- An empty point is dark with a light edge, so it is seen on dark and on light ground: the edge has 5 to 1
-- against its own ground and that of a dark card, and the ground 14 to 1 on a light card. A full one is its
-- color inside a dark edge, 7 to 1 and more against an empty one. So the count needs no color.
local function newPoint(combo, i)
	-- A status bar decides whether it is full, so the number may be hidden.
	local pill = CreateFrame("StatusBar", nil, combo)
	pill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	pill:GetStatusBarTexture():SetAlpha(0)
	pill:SetMinMaxValues(i - 1, i)
	-- The ground is a pixel smaller than the edge on it. Drawn as large, the soft pixels at the rim would
	-- be painted twice, and a dot would look eight-sided.
	pill.ground = CreateFrame("Frame", nil, pill)
	pill.ground:SetPoint("TOPLEFT", 1, -1)
	pill.ground:SetPoint("BOTTOMRIGHT", -1, 1)
	pill.shade = newPiece(pill.ground, "night")
	pill.edge = newPiece(pill, "nightEdge", "BORDER")
	local clip = CreateFrame("Frame", nil, pill)
	clip:SetClipsChildren(true)
	clip:SetAllPoints(pill:GetStatusBarTexture())
	local full = CreateFrame("Frame", nil, clip)
	full:SetAllPoints(pill)
	pill.rim = newPiece(full, "night")
	pill.core = CreateFrame("Frame", nil, full)
	pill.full = newPiece(pill.core, "pictureGlow")
	pill.clip, pill.whole = clip, full
	return pill
end

-- One light around a dot, or around the whole row of bars. The design system knows no glow: here it is the
-- game's way to say that something is ready, the same as on our action buttons (Bars/Button.lua).
-- LINE: its ring, in dp. ROUND: the corner of the shape that the picture of a shadow falls from, see
-- Controls.Elevate. A halo gets the size at which that corner is as round as the ring.
local LINE, ROUND = 2, 28
local function haloSize(height)
	return (height / 2 + dp(LINE)) / dp(ROUND)
end

local function haloReach(height)
	return dp(Media.ShadowReach * haloSize(height))
end

local function newLight(glow, back)
	local light = CreateFrame("Frame", nil, glow)
	light.ring = newPiece(light, "pictureGlow", "BORDER")
	light.around = CreateFrame("Frame", nil, back)
	light.halo = newPiece(light.around, "pictureGlow")
	light.halo:SetAlpha(0.8)
	return light
end

-- The number may be hidden, so a status bar from 4 to 5 shows the glow. Its frame reaches past the row
-- as far as the light does.
local function newGlow(combo)
	local fifth = CreateFrame("StatusBar", nil, combo)
	fifth:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	fifth:GetStatusBarTexture():SetAlpha(0)
	fifth:SetMinMaxValues(POINTS - 1, POINTS)
	local clip = CreateFrame("Frame", nil, fifth)
	clip:SetClipsChildren(true)
	clip:SetAllPoints(fifth:GetStatusBarTexture())
	local glow = CreateFrame("Frame", nil, clip)
	glow:SetAllPoints(fifth)
	-- The halo lies behind the points and the ring on them.
	local back = CreateFrame("Frame", nil, glow)
	back:SetAllPoints(glow)
	glow.back, glow.lights = back, {}
	for i = 1, POINTS do
		glow.lights[i] = newLight(glow, back)
	end
	combo.fifth, combo.glow, fifth.clip = fifth, T.Bars.Breathing(glow), clip
	glow:Hide()
end

-- gap: between dots, whose rings may not touch, or nil for the one around bars.
local function placeLight(light, first, last, height, gap)
	local line = gap and max(1, min(dp(LINE), floor((gap - 1) / 2))) or dp(LINE)
	light:ClearAllPoints()
	light:SetPoint("BOTTOMLEFT", first, "BOTTOMLEFT", -line, -line)
	light:SetPoint("TOPRIGHT", last, "TOPRIGHT", line, line)
	local radius = height / 2 + line
	if gap then
		Media.RoundRing(light.ring, radius, line)
	else
		Media.Ring(light.ring, radius, line)
	end
	local around, reach = light.around, haloReach(height)
	around.size = haloSize(height)
	Media.Shadow(light.halo, around.size)
	around:SetPoint("BOTTOMLEFT", light, "BOTTOMLEFT", -reach, -reach)
	around:SetPoint("TOPRIGHT", light, "TOPRIGHT", reach, reach)
end

-- How large the row is: its width and height, and how wide a dot is, or nil for bars. In pixels.
local function sizeOf(combo)
	local height, gap = T.dpEven(Get(combo.plate and "plate.comboHeight" or "combo.height")), dp(Get("combo.gap"))
	if Get("combo.shape") == "dots" then
		return POINTS * height + (POINTS - 1) * gap, height, height
	elseif combo.plate then
		return T.dpEven(Get("plate.width")), height
	end
	return T.dpEven(not combo.plate and Get("combo.own") and Get("combo.width") or WHOLE), height
end

local function arrangePoints(combo)
	local whole, height, across = sizeOf(combo)
	local gap, colors = dp(Get("combo.gap")), Get("combo.colors")
	-- 1.5 and not 2: with 2, a dot of 12 at 1440 pixels has a rim of 3 and shows less color than one of 10.
	local line = dp(height >= dp(12) and 1.5 or 1)
	local level = combo:GetFrameLevel()
	-- Each begins and ends on a whole pixel, so the widths of bars differ by one at most.
	local function edge(i)
		return floor(i * (whole + gap) / POINTS + 0.5)
	end
	for i, pill in ipairs(combo.pills) do
		pill:SetSize(across or edge(i) - edge(i - 1) - gap, height)
		pill:SetPoint("LEFT", combo, "LEFT", across and (i - 1) * (across + gap) or edge(i - 1), 0)
		-- From below: the halo, the ground, its edge, what is full, the ring of the glow.
		pill:SetFrameLevel(level + 2)
		pill.ground:SetFrameLevel(level + 1)
		pill.clip:SetFrameLevel(level + 3)
		pill.whole:SetFrameLevel(level + 4)
		pill.core:SetFrameLevel(level + 5)
		-- In a low window a point on a plate can be 2 pixels high, and a corner of 0 is an error.
		Media.Round(pill.shade, max(1, height / 2 - 1))
		Media.Round(pill.rim, height / 2)
		if across then
			Media.RoundRing(pill.edge, height / 2, line)
		else
			Media.Ring(pill.edge, height / 2, line)
		end
		pill.core:SetPoint("TOPLEFT", line, -line)
		pill.core:SetPoint("BOTTOMRIGHT", -line, line)
		Media.Round(pill.full, max(1, height / 2 - line))
		pill.full.role = colors and STEPS[i] or "pictureGlow"
		paintPiece(pill.full)
	end
	local fifth, glow, reach = combo.fifth, combo.glow, dp(LINE) + haloReach(height)
	fifth:SetPoint("BOTTOMLEFT", combo, "BOTTOMLEFT", -reach, -reach)
	fifth:SetPoint("TOPRIGHT", combo, "TOPRIGHT", reach, reach)
	-- On a plate the halo lies below the card and the castbar, so it never covers the name of a spell.
	glow.back:SetFrameLevel(combo.plate and max(0, combo.card:GetFrameLevel() - 1) or level)
	for i, light in ipairs(glow.lights) do
		light:SetFrameLevel(level + 6)
		light:SetShown(across ~= nil or i == 1)
		light.around:SetShown(across ~= nil or i == 1)
		placeLight(light, combo.pills[i], across and combo.pills[i] or combo.pills[POINTS], height, across and gap)
	end
end

local function newPoints(parent, card, plate)
	local combo = CreateFrame("Frame", nil, parent)
	combo.card, combo.plate, combo.pills = card, plate, {}
	for i = 1, POINTS do
		combo.pills[i] = newPoint(combo, i)
	end
	newGlow(combo)
	return combo
end

-- With a hidden number the light stands still, because nobody can tell whether it is seen.
local function light(combo, points)
	local way = "off"
	if Get("combo.shine") then
		if issecretvalue(points) then
			way = "still"
		elseif points == POINTS then
			way = "breath"
		end
	end
	if way ~= combo.way then
		combo.way = way
		T.Bars.Light(combo.glow, way == "breath")
		if way == "still" then
			combo.glow:Show()
		end
	end
end

local function showPoints(combo, points)
	local shown = issecretvalue(points) or points ~= nil
	combo:SetShown(shown)
	light(combo, points)
	if shown then
		for _, pill in ipairs(combo.pills) do
			pill:SetValue(points)
		end
		combo.fifth:SetValue(points)
	end
end

local function updateCombo(self)
	showPoints(self.combo, Values.Combo())
end

-- The rows are not protected, so their look may change in a fight. Out of one, "HudChanged" does it.
local redo = {}
T.Listen("SettingChanged", function(key)
	if InCombatLockdown() and T.Options.Get(key).live then
		for _, fn in ipairs(redo) do
			fn()
		end
	end
end)

-- How much room the row takes above the card of the player, in dp.
function HUD.ComboRoom()
	if not Values.HasCombo() or Get("combo.own") then
		return 0
	end
	return ABOVE + Get("combo.height") + LINE
end

-- On the card, or a part of its own.
local function placeCombo(combo)
	local own = Get("combo.own")
	combo:SetParent(own and HUD.Root or combo.card)
	if not own then
		combo:ClearAllPoints()
		combo:SetPoint("BOTTOM", combo.card, "TOP", 0, dp(ABOVE))
	end
	arrangePoints(combo)
end

-- What the row must not lie on: the castbar and the cards, with what stands above and below them, and
-- the controller buttons. In pixels.
local function taken(self)
	local areas = T.Pad.Areas()
	local function add(mover, above, below)
		local left, bottom, wide, high = HUD.Rect(mover)
		areas[#areas + 1] = { left, bottom - below, left + wide, bottom + high + above }
	end
	if self.Castbar then
		add(self.Castbar.holder.mover, 0, 0)
	end
	for unit, card in pairs(HUD.Frames) do
		local large = unit == "target" or unit == "focus"
		add(card.mover, large and card.Castbar and HUD.CastRoom() or 0, large and Get("frame.auras") and HUD.FirstRow(2) or 0)
	end
	return areas
end

-- The first place of a row of its own: between the cards, above the castbar and the controller buttons.
-- One too wide to fit between the cards goes above them.
local Y = -200
local function firstPlace(self)
	local across, down = HUD.Root:GetSize()
	local _, factor = Size.Screen()
	local width, height = sizeOf(self.combo)
	local low = (down - height) / 2 + dp(Y)
	return Y + T.Pad.Rise(taken(self), (across - width) / 2, low, (across + width) / 2, low + height, 0) / factor
end

local function addCombo(self)
	local combo = newPoints(self, self)
	self.combo = combo
	HUD.Movable(combo, {
		id = "combo",
		words = T.L["Combo points"],
		short = T.L["Combo"],
		x = 0,
		upwards = function()
			return firstPlace(self)
		end,
		measure = function()
			local width, height = sizeOf(combo)
			return width, height
		end,
		off = function()
			return not Get("combo.own")
		end,
		-- What the game shows in the middle stands above it, as above the castbar.
		stacked = true,
		radius = 4,
		inside = placeCombo,
	})
	redo[#redo + 1] = function()
		combo:SetSize(sizeOf(combo))
		arrangePoints(combo)
		updateCombo(self)
	end
	self:RegisterEvent("UNIT_POWER_UPDATE", updateCombo)
	self:RegisterEvent("UNIT_DISPLAYPOWER", updateCombo)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", updateCombo, true)
	-- Points that move to another target keep their number, so no power event comes.
	self:RegisterEvent("COMBO_TARGET_CHANGED", updateCombo, true)
end

-- One row of points that moves to the plate of the target. find gives the frame of its card, or
-- nil. moved(card, room) tells how much room, in pixels, the row takes below a card. Returns the
-- function that looks again, or nil for a class without points. changed: also at the options.
function HUD.PlateCombo(find, moved)
	if not Values.HasCombo() then
		return nil
	end
	-- Made here and not for the first target, which may come in a fight. It waits on a hidden frame.
	local nowhere = CreateFrame("Frame")
	nowhere:Hide()
	local combo, under, stale = newPoints(nowhere, nil, true), nil, nil
	local function show(card)
		if under and under ~= card then
			moved(under, 0)
		end
		under = card
		if card then
			moved(card, dp(BELOW) + combo:GetHeight() + dp(LINE))
		end
	end
	local function update(changed)
		stale = stale or changed == true
		local card = Get("plate.combo") and find() or nil
		local points
		if card then
			points = Values.Combo()
		end
		if not issecretvalue(points) and points == nil then
			showPoints(combo, nil)
			show(nil)
			return
		end
		if combo.card ~= card or stale then
			combo.card, stale = card, false
			combo:SetParent(card)
			combo:SetFrameLevel(card:GetFrameLevel() + 6)
			combo:SetSize(sizeOf(combo))
			combo:ClearAllPoints()
			combo:SetPoint("TOP", card, "BOTTOM", 0, -dp(BELOW))
			arrangePoints(combo)
		end
		show(card)
		showPoints(combo, points)
	end
	-- Power comes many times a second for a rogue, and only fills the row that is there.
	local function onEvent(_, event)
		if event == "UNIT_POWER_UPDATE" and combo:IsShown() then
			showPoints(combo, Values.Combo())
		elseif event ~= "UNIT_POWER_UPDATE" then
			update()
		end
	end
	local watcher = CreateFrame("Frame")
	watcher:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	watcher:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
	watcher:RegisterEvent("PLAYER_TARGET_CHANGED")
	watcher:RegisterEvent("COMBO_TARGET_CHANGED")
	watcher:SetScript("OnEvent", onEvent)
	redo[#redo + 1] = function()
		update(true)
	end
	return update
end

-- ---------------------------------------------------------------------------
-- Totems
-- ---------------------------------------------------------------------------

-- The time a totem has left shows in the part that is not clipped.
local function newPill(totems)
	local pill = CreateFrame("Frame", nil, totems)
	-- They lie on the world, so they are dark and light in both themes.
	Controls.Shape(pill, "night", TOTEMS.radius)
	local clip = CreateFrame("Frame", nil, pill)
	clip:SetClipsChildren(true)
	clip:SetAllPoints(pill)
	local full = CreateFrame("Frame", nil, clip)
	pill.full = Controls.Shape(full, "pictureGlow", TOTEMS.radius)
	pill.clip, pill.body = clip, full
	return pill
end

local function calm(pill)
	if pill.wait then
		pill.wait:Cancel()
		pill.wait = nil
	end
	pill.pulse:Stop()
end

local function pulse(pill)
	pill.wait = nil
	if not Get("motion.reduce") then
		pill.pulse:Play()
	end
end

local function addPulse(pill)
	pill.pulse = pill.clip:CreateAnimationGroup()
	pill.pulse:SetLooping("BOUNCE")
	local fade = pill.pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.4)
	fade:SetDuration(0.5)
	fade:SetSmoothing("IN_OUT")
end

local function empty(pill)
	pill.stop = nil
	calm(pill)
	pill.clip:Hide()
	pill:EnableMouse(false)
	return false
end

-- Returns whether the totem stands, or nil while the game hides it.
local function updateTotem(pill)
	local have, _, start, long = GetTotemInfo(pill.slot)
	-- The game also says that there is a totem for an empty place, without a time, and then has no
	-- duration to give (error in the game, 2026-12-22).
	local duration = GetTotemDuration(pill.slot)
	local hidden = issecretvalue(have) or issecretvalue(start) or issecretvalue(long)
	if not duration or not hidden and (not have or (long or 0) <= 0) then
		return empty(pill)
	end
	pill.run:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
	pill.clip:Show()
	pill:EnableMouse(true)
	if hidden then
		pill.stop = nil
		calm(pill)
		return nil
	end
	-- Every totem comes by when one changes, and only a new one starts over.
	if pill.stop ~= start + long then
		pill.stop = start + long
		calm(pill)
		pill.wait = C_Timer.NewTimer(max(0, pill.stop - GetTime() - LAST), function()
			pulse(pill)
		end)
	end
	return true
end

-- The row only shows while there is a totem, and then an empty place stands out.
local function updateTotems(self)
	local any, wanted = false, Get("frame.totems")
	for _, pill in ipairs(self.totems.pills) do
		if not wanted then
			empty(pill)
		elseif updateTotem(pill) ~= false then
			any = true
		end
	end
	self.totems:SetShown(any)
end

local function showTotem(pill)
	GameTooltip:SetOwner(pill, "ANCHOR_TOP")
	GameTooltip:SetTotem(pill.slot)
end

local function paintElement(shape)
	shape:SetVertexColor(Color.FromHex(shape.element))
end

-- The time runs from the right end to one round end from the left, so the last seconds are a dot
-- and not a thin line (seen in the game, 2026-12-22).
local function arrangeTotems(totems)
	local width, height, gap = dp(TOTEMS.width), 2 * dp(TOTEMS.radius), dp(TOTEMS.gap)
	totems:SetSize(#totems.pills * (width + gap) - gap, height)
	totems:SetPoint("BOTTOM", totems.card, "TOP", 0, dp(ABOVE))
	for i, pill in ipairs(totems.pills) do
		pill:SetSize(width, height)
		pill:SetPoint("LEFT", totems, "LEFT", (i - 1) * (width + gap), 0)
		pill.run:SetPoint("TOPLEFT", pill, "TOPLEFT", 2 * dp(TOTEMS.radius), 0)
		pill.run:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", 0, 0)
	end
end

local function addTotems(self)
	local totems = CreateFrame("Frame", nil, self)
	totems.card, totems.pills = self, {}
	-- The order of the game's own totem bar: earth, fire, water, air.
	for i, slot in ipairs(SHAMAN_TOTEM_PRIORITIES) do
		local pill = newPill(totems)
		pill.slot = slot
		addPulse(pill)
		-- The color of the element is the game's to give and the same in both themes.
		pill.full.element = ELEMENTS[slot]
		Theme.Bind(pill.full, paintElement)
		-- A totem runs down, so what is left ends as round as it begins.
		pill.body:SetPoint("TOPLEFT", pill, "TOPLEFT", 0, 0)
		pill.run = CreateFrame("StatusBar", nil, pill)
		pill.run:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
		pill.run:GetStatusBarTexture():SetAlpha(0)
		pill.body:SetPoint("BOTTOMRIGHT", pill.run:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
		-- Easier to point at than it is high.
		pill:SetHitRectInsets(0, 0, -4, -2)
		pill:SetScript("OnEnter", showTotem)
		pill:SetScript("OnLeave", GameTooltip_Hide)
		empty(pill)
		totems.pills[i] = pill
	end
	self.totems = totems
	Size.Bind(totems, arrangeTotems)
	self:RegisterEvent("PLAYER_TOTEM_UPDATE", updateTotems, true)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", updateTotems, true)
end

-- ---------------------------------------------------------------------------
-- The mana of a druid in a form
-- ---------------------------------------------------------------------------

local function updateMana(self)
	local bar, mana = self.Mana, Enum.PowerType.Mana
	local kind = UnitPowerType("player")
	local shown = Get("frame.mana") and not issecretvalue(kind) and kind ~= mana
	bar:SetShown(shown)
	if shown then
		bar:SetMinMaxValues(0, UnitPowerMax("player", mana))
		bar:SetValue(UnitPower("player", mana), bar.smoothing)
		bar:SetLook(Values.ManaColor())
	end
end

local function addMana(self)
	self.Mana = T.Bar.New(self, 4)
	self.Mana.row = "mana"
	self:RegisterEvent("UNIT_POWER_UPDATE", updateMana)
	self:RegisterEvent("UNIT_MAXPOWER", updateMana)
	self:RegisterEvent("UNIT_DISPLAYPOWER", updateMana)
end

-- ---------------------------------------------------------------------------
-- For the player's card
-- ---------------------------------------------------------------------------

function HUD.Resources(self)
	if Values.HasCombo() then
		addCombo(self)
	end
	if isClass("SHAMAN") then
		addTotems(self)
	elseif isClass("DRUID") then
		addMana(self)
	end
	HUD.ManaRule(self)
end

function HUD.UpdateResources(self)
	if self.combo then
		updateCombo(self)
	end
	if self.totems then
		updateTotems(self)
	end
	if self.Mana then
		updateMana(self)
	end
	if self.manaRule then
		HUD.UpdateManaRule(self)
	end
end
