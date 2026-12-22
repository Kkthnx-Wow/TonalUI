--[[-----------------------------------------------------------------------------
	What only some classes have: combo points of rogues and druids, the totems of a
	shaman and the mana a druid does not see in a form. The numbers may be hidden, so
	only the game's own widgets look at them.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Color, Theme, Size, dp = T.HUD, T.Values, T.Controls, T.Color, T.Theme, T.Size, T.dp
local ipairs, select, floor, max, issecretvalue = ipairs, select, math.floor, math.max, issecretvalue
local GetTotemInfo, GetTotemDuration, UnitPower, UnitPowerMax = GetTotemInfo, GetTotemDuration, UnitPower, UnitPowerMax
local Get = T.Settings.Get

local POINTS = 5
-- In dp.
-- above: closer to their card than to the debuffs of the focus card over them.
local CARD = { width = 40, radius = 4, gap = 4, above = 4 }
-- Below a nameplate, from one edge of it to the other. The castbar makes room.
local PLATE = { radius = 3, gap = 4, below = 2 }
-- As wide together as the combo points.
local TOTEMS = { width = 51, radius = 4, gap = 4, above = 4 }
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

local function arrangePills(combo)
	local form = combo.form
	local count, gap, height = #combo.pills, dp(form.gap), 2 * dp(form.radius)
	local whole = form.width and count * dp(form.width) + (count - 1) * gap or T.dpEven(Get("plate.width"))
	combo:SetSize(whole, height)
	combo:ClearAllPoints()
	if form.below then
		combo:SetPoint("TOP", combo.card, "BOTTOM", 0, -dp(form.below))
	else
		combo:SetPoint("BOTTOM", combo.card, "TOP", 0, dp(form.above))
	end
	-- Each begins and ends on a whole pixel, so on a plate their widths differ by one at most.
	local function edge(i)
		return floor(i * (whole + gap) / count + 0.5)
	end
	for i, pill in ipairs(combo.pills) do
		pill:SetSize(edge(i) - edge(i - 1) - gap, height)
		pill:SetPoint("LEFT", combo, "LEFT", edge(i - 1), 0)
	end
end

-- A status bar decides whether a pill is filled, so the number may be hidden.
local function newPill(combo, i, radius)
	local pill = CreateFrame("StatusBar", nil, combo)
	pill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	pill:GetStatusBarTexture():SetAlpha(0)
	pill:SetMinMaxValues(i - 1, i)
	-- They lie on the world, so they are dark and light in both themes.
	Controls.Shape(pill, "night", radius)
	local clip = CreateFrame("Frame", nil, pill)
	clip:SetClipsChildren(true)
	clip:SetAllPoints(pill:GetStatusBarTexture())
	local full = CreateFrame("Frame", nil, clip)
	full:SetAllPoints(pill)
	pill.full = Controls.Shape(full, "pictureGlow", radius)
	pill.clip, pill.body = clip, full
	return pill
end

local function newPills(parent, card, form)
	local combo = CreateFrame("Frame", nil, parent)
	combo.card, combo.form, combo.pills = card, form, {}
	for i = 1, POINTS do
		combo.pills[i] = newPill(combo, i, form.radius)
	end
	Size.Bind(combo, arrangePills)
	return combo
end

local function showPoints(combo, points)
	local shown = issecretvalue(points) or points ~= nil
	combo:SetShown(shown)
	if shown then
		for _, pill in ipairs(combo.pills) do
			pill:SetValue(points)
		end
	end
end

local function updateCombo(self)
	showPoints(self.combo, Values.Combo())
end

local function addCombo(self)
	self.combo = newPills(self, self, CARD)
	self:RegisterEvent("UNIT_POWER_UPDATE", updateCombo)
	self:RegisterEvent("UNIT_DISPLAYPOWER", updateCombo)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", updateCombo, true)
	-- Points that move to another target keep their number, so no power event comes.
	self:RegisterEvent("COMBO_TARGET_CHANGED", updateCombo, true)
end

-- One row of points that moves to the plate of the target. find gives the frame of its card, or
-- nil. moved(card, room) tells how much room, in pixels, the row takes below a card. Returns the
-- function that looks again, or nil for a class without points.
function HUD.PlateCombo(find, moved)
	if not Values.HasCombo() then
		return nil
	end
	local combo, under
	local function show(card)
		if under and under ~= card then
			moved(under, 0)
		end
		under = card
		if card then
			moved(card, dp(PLATE.below) + 2 * dp(PLATE.radius))
		end
	end
	local function update()
		local card = Get("plate.combo") and find() or nil
		local points
		if card then
			points = Values.Combo()
		end
		if not issecretvalue(points) and points == nil then
			if combo then
				combo:Hide()
				show(nil)
			end
			return
		end
		combo = combo or newPills(card, card, PLATE)
		-- The width of plates is an option.
		local wide = Get("plate.width")
		if combo.card ~= card or combo.wide ~= wide then
			combo.card, combo.wide = card, wide
			combo:SetParent(card)
			arrangePills(combo)
		end
		combo:SetFrameLevel(card:GetFrameLevel() + 6)
		show(card)
		showPoints(combo, points)
	end
	-- Power comes many times a second for a rogue, and only fills the row that is there.
	local function onEvent(_, event)
		if event == "UNIT_POWER_UPDATE" and combo and combo:IsShown() then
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
	return update
end

-- ---------------------------------------------------------------------------
-- Totems
-- ---------------------------------------------------------------------------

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
	arrangePills(totems)
	for _, pill in ipairs(totems.pills) do
		pill.run:SetPoint("TOPLEFT", pill, "TOPLEFT", 2 * dp(TOTEMS.radius), 0)
		pill.run:SetPoint("BOTTOMRIGHT", pill, "BOTTOMRIGHT", 0, 0)
	end
end

local function addTotems(self)
	local totems = CreateFrame("Frame", nil, self)
	totems.card, totems.form, totems.pills = self, TOTEMS, {}
	-- The order of the game's own totem bar: earth, fire, water, air.
	for i, slot in ipairs(SHAMAN_TOTEM_PRIORITIES) do
		local pill = newPill(totems, i, TOTEMS.radius)
		pill.slot = slot
		addPulse(pill)
		-- The color of the element is the game's to give and the same in both themes.
		pill.full.element = ELEMENTS[slot]
		Theme.Bind(pill.full, paintElement)
		-- A totem runs down, so what is left ends as round as it begins. A point is whole or gone.
		pill.clip:SetAllPoints(pill)
		pill.body:ClearAllPoints()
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
end
