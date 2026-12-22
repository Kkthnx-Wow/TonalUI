--[[-----------------------------------------------------------------------------
	The small signs on a card: combat, resting, PvP, leader, elite and rare, raid
	marker, the outline for threat, ready checks, resurrections and the
	mood of a hunter's pet.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Size, dp = T.HUD, T.Values, T.Controls, T.Size, T.dp
local ipairs = ipairs

-- ---------------------------------------------------------------------------
-- Signs at the portrait
-- ---------------------------------------------------------------------------

local function arrangeSign(sign)
	sign:SetSize(2 * dp(9), 2 * dp(9))
	sign:SetPoint("CENTER", sign.ring, sign.corner, sign.corner == "TOPLEFT" and dp(4) or -dp(4), -dp(4))
end

local function newSign(self, corner)
	local sign = CreateFrame("Frame", nil, self)
	-- Above the line and the icons of auras.
	sign:SetFrameLevel(self:GetFrameLevel() + 5)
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
	marker:SetPoint("CENTER", marker.ring, marker.edge, marker.left and -dp(marker.left) or 0, 0)
end

-- It sits on an edge of another part, or in the middle of it. left: how far beside that.
local function addMarker(self, on, edge, size, left)
	local above = CreateFrame("Frame", nil, self)
	above:SetAllPoints(self)
	above:SetFrameLevel(self:GetFrameLevel() + 5)
	local marker = above:CreateTexture(nil, "OVERLAY")
	marker.ring, marker.edge, marker.size, marker.left = on, edge, size, left
	marker:Hide()
	Size.Bind(marker, arrangeMarker)
	self.RaidTargetIndicator = marker
end

local function arrangeThreat(place)
	place:SetPoint("TOPLEFT", place.card, "TOPLEFT", dp(place.inset), -dp(place.inset))
	place:SetPoint("BOTTOMRIGHT", place.card, "BOTTOMRIGHT", -dp(place.inset), dp(place.inset))
end

-- inset: how far inside the card, which leaves room for the line of a debuff (see EDGE in Auras.lua).
local function addThreat(self, radius, inset)
	local place = self
	if inset then
		place = CreateFrame("Frame", nil, self)
		place.card, place.inset = self, inset
		Size.Bind(place, arrangeThreat)
	end
	self.threat = Controls.Outline(place, "danger", radius - (inset or 0), 2, 2)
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

-- From the right edge of a card to the sign, in dp.
local NOTICE_EDGE = 6
-- A raid card keeps its upper right corner free, for the debuff the player can remove (see raid
-- in Auras.lua) and for the sign, which covers it while it is there. In dp: what the name leaves
-- free, half the sign, and how far it stands from the edges.
HUD.CORNER = 24
local TINY, TINY_EDGE = 9, 4
local noticed, notices, clearing = {}, CreateFrame("Frame"), nil

-- Without a portrait the sign stands at the right edge, and the words make room for it.
local function makeRoom(self)
	if self.compact or self.ring and T.Settings.Get("group.portrait") then
		return
	end
	local shown = self.notice:IsShown()
	local taken = dp(NOTICE_EDGE) + 2 * dp(12) + dp(4)
	self.healthText:SetPoint("TOPRIGHT", self, "TOPRIGHT", -(shown and taken or dp(self.form.far)), -dp(self.form.text))
end

local function updateNotice(self)
	local answer = ANSWERS[self.answer]
	if answer then
		show(self.notice, answer[1], answer[2])
	else
		show(self.notice, Values.Rising(self.unit))
	end
	makeRoom(self)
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
	local half = dp(notice.card.compact and TINY or 12)
	notice:SetSize(2 * half, 2 * half)
	notice:ClearAllPoints()
	if notice.card.compact then
		notice:SetPoint("TOPRIGHT", notice.card, "TOPRIGHT", -dp(TINY_EDGE), -dp(TINY_EDGE))
	elseif notice.card.ring and T.Settings.Get("group.portrait") then
		notice:SetPoint("CENTER", notice.card.ring, "CENTER", 0, 0)
	else
		notice:SetPoint("RIGHT", notice.card, "RIGHT", -dp(NOTICE_EDGE), 0)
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
	-- On a raid card it covers the icon of a debuff, corners included.
	Controls.Shape(notice, "surfaceContainerHighest", self.compact and 4 or 12)
	notice.glyph = Controls.Glyph(notice, "check", self.compact and 14 or 18, "onSurface", true)
	notice.glyph:SetPoint("CENTER")
	notice:Hide()
	Size.Bind(notice, arrangeNotice)
	self.notice = notice
	noticed[#noticed + 1] = self
end

HUD.MakeRoom = makeRoom

T.Listen("HudChanged", function()
	for _, card in ipairs(noticed) do
		arrangeNotice(card.notice)
		makeRoom(card)
	end
end)

-- ---------------------------------------------------------------------------
-- For the cards
-- ---------------------------------------------------------------------------

-- radius: that of the card, for the line around it.
function HUD.States(self, unit, radius)
	self.status = newSign(self, "TOPLEFT")
	self:RegisterEvent("UNIT_FLAGS", updateStatus)
	self:RegisterEvent("UNIT_FACTION", updateStatus)
	addRank(self)
	addMarker(self, self.ring, "TOP", 20)
	if unit == "player" then
		addThreat(self, radius)
		self:RegisterEvent("PLAYER_UPDATE_RESTING", updateStatus, true)
		self:RegisterEvent("PLAYER_REGEN_DISABLED", updateStatus, true)
		self:RegisterEvent("PLAYER_REGEN_ENABLED", updateStatus, true)
		HUD.Resources(self)
	end
end

-- For party and raid cards. A card without a portrait has no room for the leader's crown.
function HUD.GroupStates(self, radius)
	addThreat(self, radius, 1)
	addNotice(self)
	if self.ring then
		addRank(self)
		addMarker(self, self.ring, "TOP", 18)
	else
		-- Three heals over time begin right of the middle.
		addMarker(self, self.Health, "CENTER", 14, 10)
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
	HUD.UpdateResources(self)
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
