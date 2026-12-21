--[[-----------------------------------------------------------------------------
	The small signs on a card: combat, resting, PvP, leader, elite and rare, raid
	marker, the outline for threat, ready checks, resurrections, combo points and the
	mood of a hunter's pet.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Size, dp = T.HUD, T.Values, T.Controls, T.Size, T.dp
local ipairs = ipairs

local POINTS = 5
local PILL, PILL_GAP, PILL_RADIUS = 40, 4, 4

-- ---------------------------------------------------------------------------
-- Signs at the portrait
-- ---------------------------------------------------------------------------

local function arrangeSign(sign)
	sign:SetSize(2 * dp(9), 2 * dp(9))
	sign:SetPoint("CENTER", sign.ring, sign.corner, sign.corner == "TOPLEFT" and dp(4) or -dp(4), -dp(4))
end

local function newSign(self, corner)
	local sign = CreateFrame("Frame", nil, self)
	sign.ring, sign.corner = self.ring, corner
	Controls.Shape(sign, "surfaceContainerHighest", 9)
	sign.glyph = Controls.Glyph(sign, "star", 13, "onSurface", true)
	sign.glyph:SetPoint("CENTER")
	sign:Hide()
	Size.Bind(sign, arrangeSign)
	return sign
end

local function show(sign, icon, role)
	if icon then
		Controls.SetIcon(sign.glyph, icon, true)
		Controls.Paint(sign.glyph, role)
	end
	sign:SetShown(icon ~= nil)
end

local function updateStatus(self)
	show(self.status, Values.Status(self.unit))
end

local function updateRank(self)
	show(self.rank, Values.Rank(self.unit))
end

local function updateThreat(self)
	self.threat:SetShown(Values.Threatened(self.unit))
end

local function arrangeMarker(marker)
	marker:SetSize(dp(marker.size), dp(marker.size))
	marker:SetPoint("CENTER", marker.ring, marker.edge, 0, 0)
end

-- It sits on an edge of another part, or in the middle of it.
local function addMarker(self, on, edge, size)
	local above = CreateFrame("Frame", nil, self)
	above:SetAllPoints(self)
	above:SetFrameLevel(self:GetFrameLevel() + 5)
	local marker = above:CreateTexture(nil, "OVERLAY")
	marker.ring, marker.edge, marker.size = on, edge, size
	marker:Hide()
	Size.Bind(marker, arrangeMarker)
	self.RaidTargetIndicator = marker
end

local function addThreat(self, radius)
	self.threat = Controls.Outline(self, "danger", radius, 2, 2)
	self.threat:Hide()
	self:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE", updateThreat)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", updateThreat, true)
end

local function addRank(self)
	self.rank = newSign(self, "TOPRIGHT")
	self:RegisterEvent("UNIT_CLASSIFICATION_CHANGED", updateRank)
	self:RegisterEvent("PARTY_LEADER_CHANGED", updateRank, true)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", updateRank, true)
end

-- ---------------------------------------------------------------------------
-- Ready checks and resurrections, on the cards of a group
-- ---------------------------------------------------------------------------

local KEEP = 8
local ANSWERS = {
	ready = { "check", "primary" },
	notready = { "close", "danger" },
	waiting = { "hourglass_top", "onSurfaceVariant" },
}

local noticed, notices, clearing = {}, CreateFrame("Frame"), nil

local function updateNotice(self)
	local answer = ANSWERS[self.answer]
	if answer then
		show(self.notice, answer[1], answer[2])
	else
		show(self.notice, Values.Rising(self.unit))
	end
end

local function askAll()
	clearing = nil
	for _, card in ipairs(noticed) do
		if card:IsVisible() then
			local answer = Values.Ready(card.unit)
			if card.answer ~= answer then
				card.answer = answer
				updateNotice(card)
			end
		end
	end
end

notices:SetScript("OnEvent", function(_, event)
	if event == "READY_CHECK_FINISHED" then
		for _, card in ipairs(noticed) do
			if card:IsVisible() and card.answer == "waiting" then
				card.answer = "notready"
				updateNotice(card)
			end
		end
		if clearing then
			clearing:Cancel()
		end
		clearing = C_Timer.NewTimer(KEEP, askAll)
	elseif event == "INCOMING_RESURRECT_CHANGED" then
		for _, card in ipairs(noticed) do
			if card:IsVisible() then
				updateNotice(card)
			end
		end
	else
		if clearing and event == "READY_CHECK" then
			clearing:Cancel()
		end
		askAll()
	end
end)

local function arrangeNotice(notice)
	notice:SetSize(2 * dp(12), 2 * dp(12))
	notice:ClearAllPoints()
	if notice.card.ring and T.Settings.Get("group.portrait") then
		notice:SetPoint("CENTER", notice.card.ring, "CENTER", 0, 0)
	else
		-- Leaves the name readable.
		notice:SetPoint("RIGHT", notice.card, "RIGHT", -dp(6), 0)
	end
end

local function addNotice(self)
	if not noticed[1] then
		for _, event in ipairs({ "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "INCOMING_RESURRECT_CHANGED" }) do
			notices:RegisterEvent(event)
		end
	end
	local notice = CreateFrame("Frame", nil, self)
	notice:SetFrameLevel(self:GetFrameLevel() + 6)
	notice.card = self
	Controls.Shape(notice, "surfaceContainerHighest", 12)
	notice.glyph = Controls.Glyph(notice, "check", 18, "onSurface", true)
	notice.glyph:SetPoint("CENTER")
	notice:Hide()
	Size.Bind(notice, arrangeNotice)
	self.notice = notice
	noticed[#noticed + 1] = self
end

T.Listen("HudChanged", function()
	for _, card in ipairs(noticed) do
		arrangeNotice(card.notice)
	end
end)

-- ---------------------------------------------------------------------------
-- Combo points
-- ---------------------------------------------------------------------------

local function arrangePills(combo)
	local width, gap, height = dp(PILL), dp(PILL_GAP), 2 * dp(PILL_RADIUS)
	combo:SetSize(POINTS * width + (POINTS - 1) * gap, height)
	combo:SetPoint("BOTTOM", combo.card, "TOP", 0, dp(8))
	for i, pill in ipairs(combo.pills) do
		pill:SetSize(width, height)
		pill:SetPoint("LEFT", combo, "LEFT", (i - 1) * (width + gap), 0)
	end
end

-- A status bar decides whether a pill is filled, so the number may be hidden.
local function newPill(combo, i)
	local pill = CreateFrame("StatusBar", nil, combo)
	pill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	pill:GetStatusBarTexture():SetAlpha(0)
	pill:SetMinMaxValues(i - 1, i)
	Controls.Shape(pill, "surfaceContainerHighest", PILL_RADIUS)
	local clip = CreateFrame("Frame", nil, pill)
	clip:SetClipsChildren(true)
	clip:SetAllPoints(pill:GetStatusBarTexture())
	local full = CreateFrame("Frame", nil, clip)
	full:SetAllPoints(pill)
	Controls.Shape(full, "tertiary", PILL_RADIUS)
	pill.clip = clip
	return pill
end

local function updateCombo(self)
	local points = Values.Combo()
	self.combo:SetShown(points ~= nil)
	if points ~= nil then
		for _, pill in ipairs(self.combo.pills) do
			pill:SetValue(points)
		end
	end
end

local function addCombo(self)
	local combo = CreateFrame("Frame", nil, self)
	combo.card, combo.pills = self, {}
	for i = 1, POINTS do
		combo.pills[i] = newPill(combo, i)
	end
	self.combo = combo
	Size.Bind(combo, arrangePills)
	self:RegisterEvent("UNIT_POWER_UPDATE", updateCombo)
	self:RegisterEvent("UNIT_DISPLAYPOWER", updateCombo)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", updateCombo, true)
	-- Points that move to another target keep their number, so no power event comes.
	self:RegisterEvent("COMBO_TARGET_CHANGED", updateCombo, true)
end

-- ---------------------------------------------------------------------------
-- For the cards
-- ---------------------------------------------------------------------------

function HUD.States(self, unit)
	self.status = newSign(self, "TOPLEFT")
	self:RegisterEvent("UNIT_FLAGS", updateStatus)
	self:RegisterEvent("UNIT_FACTION", updateStatus)
	addRank(self)
	addMarker(self, self.ring, "TOP", 20)
	if unit == "player" then
		addThreat(self, 20)
		self:RegisterEvent("PLAYER_UPDATE_RESTING", updateStatus, true)
		self:RegisterEvent("PLAYER_REGEN_DISABLED", updateStatus, true)
		self:RegisterEvent("PLAYER_REGEN_ENABLED", updateStatus, true)
		if Values.HasCombo() then
			addCombo(self)
		end
	end
end

-- For party and raid cards. A card without a portrait has no room for the leader's crown.
function HUD.GroupStates(self, radius)
	addThreat(self, radius)
	addNotice(self)
	if self.ring then
		addRank(self)
		addMarker(self, self.ring, "TOP", 18)
	else
		addMarker(self, self.Health, "CENTER", 14)
	end
end

function HUD.UpdateStates(self)
	if self.status then
		updateStatus(self)
	end
	if self.rank then
		updateRank(self)
	end
	if self.notice then
		self.answer = Values.Ready(self.unit)
		updateNotice(self)
	end
	if self.threat then
		updateThreat(self)
	end
	if self.combo then
		updateCombo(self)
	end
end

-- ---------------------------------------------------------------------------
-- The pet's mood
-- ---------------------------------------------------------------------------

function HUD.UpdateMood(self)
	local icon, role = Values.Mood()
	if icon then
		Controls.SetIcon(self.mood, icon)
		Controls.Paint(self.mood, role)
	end
	self.mood:SetShown(icon ~= nil)
end

function HUD.Mood(self)
	self.mood = Controls.Glyph(self, "sentiment_satisfied", 16, "onSurfaceVariant")
	self.mood:Hide()
	self:RegisterEvent("UNIT_HAPPINESS", HUD.UpdateMood)
end
