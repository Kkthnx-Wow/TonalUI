--[[-----------------------------------------------------------------------------
	The small signs on a card: combat, resting, PvP, leader, elite and rare, raid
	marker, the outline for threat, ready checks, resurrections, summons, the
	role of a member and the mood of a hunter's pet.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Theme, Media, Size, dp = T.HUD, T.Values, T.Controls, T.Theme, T.Media, T.Size, T.dp
local ipairs, issecretvalue, UnitGUID, IsInGroup, InCombatLockdown = ipairs, issecretvalue, UnitGUID, IsInGroup, InCombatLockdown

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
	marker:SetPoint("CENTER", marker.ring, marker.edge, marker.left and -dp(marker.left()) or 0, 0)
end

-- It sits on an edge of another part, or in the middle of it. left(): how far beside that, in dp.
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

-- out: how far past the edge of its card, or inside it with less than 0. In dp.
local function arrangeLine(place)
	local out = place.out < 0 and -dp(-place.out) or dp(place.out)
	place:SetPoint("TOPLEFT", place.card, "TOPLEFT", -out, out)
	place:SetPoint("BOTTOMRIGHT", place.card, "BOTTOMRIGHT", out, -out)
end

-- A frame for a line around a card. up: how far above the card it lies.
local function newLine(self, out, up)
	local place = CreateFrame("Frame", nil, self)
	place.card, place.out = self, out
	place:SetFrameLevel(self:GetFrameLevel() + up)
	Size.Bind(place, arrangeLine)
	return place
end

-- covers: as large as the line of a debuff and above it, because the game does not tell whether that one
-- shows. So the stronger sign is the one that is seen.
local function addThreat(self, radius, covers)
	if covers then
		self.threat = Controls.Outline(newLine(self, HUD.PAST, 2), "danger", radius + HUD.PAST, HUD.EDGE, 2)
	else
		self.threat = Controls.Outline(self, "danger", radius, 2, 2)
	end
	self.threat:Hide()
	self:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE", updateThreat)
	self:RegisterEvent("PLAYER_REGEN_ENABLED", updateThreat, true)
end

-- The number on the upper edge of the target's card, over the beginning of its name. In dp. It has a fixed
-- width, because that of a hidden number is hidden too.
-- down: how far below the middle of the edge, for a gap to the castbar above.
local PERCENT = { width = 40, radius = 8, down = 1 }

-- Quiet like the other signs while all is well or the step is hidden. Else filled with the color of the step: as a
-- color of the text it would be too weak in the light theme.
local function paintPercent(chip)
	local loud = chip.step ~= nil and chip.step > 0
	chip.full:SetShown(loud)
	if loud then
		chip.full:SetVertexColor(Values.ThreatColor(chip.step))
	end
	chip.label:SetTextColor(Theme.Color(loud and "surface" or "onSurface"))
end

local function updatePercent(self, event, who)
	-- That event comes for everyone.
	if event == "UNIT_THREAT_SITUATION_UPDATE" and not issecretvalue(who) and who ~= "player" then
		return
	end
	local chip, unit = self.percent, self.unit
	local percent, step
	if T.Settings.Get("frame.threat") and IsInGroup() and not Values.State(unit) then
		percent, step = Values.ThreatPercent(unit)
	end
	local shown = issecretvalue(percent) or percent ~= nil
	chip:SetShown(shown)
	if shown then
		chip.label:SetFormattedText("%.0f%%", percent)
		chip.step = step
		paintPercent(chip)
	end
end

local function arrangePercent(chip)
	local half = dp(PERCENT.radius)
	Media.Text(chip.label, "labelMedium")
	chip:SetSize(dp(PERCENT.width), 2 * half)
	-- The card is laid out later, and calls this again.
	chip:SetPoint("TOPLEFT", chip.card, "TOPLEFT", chip.card.nameX or 0, half - dp(PERCENT.down))
	Media.Round(chip.full, half)
end

local function addPercent(self)
	local chip = CreateFrame("Frame", nil, self)
	chip.card = self
	-- As high as the other signs.
	chip:SetFrameLevel(self:GetFrameLevel() + 5)
	Controls.Shape(chip, "surfaceContainerHighest", PERCENT.radius)
	chip.full = chip:CreateTexture(nil, "BORDER")
	chip.full:SetAllPoints(chip)
	chip.label = chip:CreateFontString(nil, "OVERLAY")
	chip.label:SetPoint("CENTER")
	Theme.Bind(chip, paintPercent)
	chip:Hide()
	Size.Bind(chip, arrangePercent)
	self.percent = chip
	self:RegisterEvent("UNIT_THREAT_LIST_UPDATE", updatePercent)
	for _, event in ipairs({ "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" }) do
		self:RegisterEvent(event, updatePercent, true)
	end
end

-- Your target, inside the card as on that of a boss, where it stays in sight beside threat and debuffs.
-- Whether it is the target can be hidden, so the answer goes to the line as it is.
local INSIDE, LINE = 3, 2

-- What the line takes from the edge of a card, in pixels.
function HUD.ChosenRoom()
	return dp(INSIDE) + dp(LINE)
end

local function updateChosen(self)
	if T.Settings.Get("group.target") then
		self.chosen:SetAlphaFromBoolean(Values.IsTarget(self.unit), 1, 0)
	else
		self.chosen:SetAlpha(0)
	end
end

local function addChosen(self, radius)
	self.chosen = Controls.Outline(newLine(self, -INSIDE, 1), "onSurface", radius - INSIDE, LINE, 2)
	self.chosen:SetAlpha(0)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", updateChosen, true)
end

local function addRank(self)
	self.rank = newSign(self, "TOPRIGHT")
	self:RegisterEvent("UNIT_CLASSIFICATION_CHANGED", updateRank)
	self:RegisterEvent("PARTY_LEADER_CHANGED", updateRank, true)
	self:RegisterEvent("GROUP_ROSTER_UPDATE", updateRank, true)
end

-- ---------------------------------------------------------------------------
-- The role of a member
-- ---------------------------------------------------------------------------

-- The sign stands before the name, as high as its first line, and the name gives way. In dp.
local ROLE, ROLE_GAP = 12, 3

-- Nothing in here is protected, so roles may change in a fight.
local function placeRole(self)
	local sign = self.role
	local taken = 0
	if sign and sign:IsShown() then
		local size = T.dpEven(ROLE)
		sign:SetSize(size, size)
		sign:SetPoint("TOPLEFT", self, "TOPLEFT", self.nameX, self.nameY)
		taken = size + dp(ROLE_GAP)
	end
	self.nameText:SetPoint("TOPLEFT", self, "TOPLEFT", self.nameX + taken, self.nameY)
end

-- Where the name of a card begins, without the sign. In pixels.
function HUD.PlaceName(self, x, y)
	self.nameX, self.nameY = x, y
	placeRole(self)
	if self.percent then
		arrangePercent(self.percent)
	end
end

local function updateRole(self)
	local role = Values.Role(self.unit)
	local shown = T.Settings.Get("group.role") and (role == "TANK" or role == "HEALER")
	if shown then
		Media.Role(self.role, role, T.dpEven(ROLE))
	end
	self.role:SetShown(shown)
	-- The first full update can come before the card is laid out.
	if self.nameX then
		placeRole(self)
	end
end

local function addRole(self)
	self.role = self:CreateTexture(nil, "OVERLAY")
	self.role:Hide()
	self:RegisterEvent("PLAYER_ROLES_ASSIGNED", updateRole, true)
end

-- ---------------------------------------------------------------------------
-- Ready checks, resurrections and summons, on the cards of a group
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
-- free, half the sign, and how far it stands from the right and the upper edge.
HUD.CORNER = 24
local TINY, TINY_EDGE, TINY_TOP = 9, 4, 3
-- How far the sign lies above its card. In a fight a debuff that can be removed counts for more. The game does not
-- tell whether there is one, so the sign of a raid card goes below its icon then, but stays above the card.
local OVER, UNDER = 6, 2
local noticed, notices, clearing = {}, CreateFrame("Frame"), nil
-- After a ready check the signs stay for a while, but the game says nil for everyone (as in
-- CompactUnitFrame_UpdateReadyCheck). So the answers are kept by GUID: a card that is drawn again, or
-- stands for someone else now, shows what that person said.
local kept = {}

-- Without a portrait the sign stands at the right edge, and the words make room for it.
local function makeRoom(self)
	if self.compact or self.ring and T.Settings.Get("group.portrait") then
		return
	end
	local shown = self.notice:IsShown()
	local taken = dp(NOTICE_EDGE) + 2 * dp(12) + dp(4)
	self.healthText:SetPoint("TOPRIGHT", self, "TOPRIGHT", -(shown and taken or dp(self.form.far)), -dp(self.form.text))
end

-- One sign at a time: the answer to a ready check, then a resurrection, then a summon.
local function updateNotice(self)
	local answer = ANSWERS[self.answer]
	local icon, role
	if answer then
		icon, role = answer[1], answer[2]
	else
		icon, role = Values.Rising(self.unit)
		if not icon then
			icon, role = Values.Summoned(self.unit)
		end
	end
	show(self.notice, icon, role)
	makeRoom(self)
	if self.missing and self.compact then
		-- It has the same place.
		self.missing:SetAlpha(icon and 0 or 1)
	end
end

local function lift(self, fighting)
	self.notice:SetFrameLevel(self:GetFrameLevel() + (fighting and self.compact and UNDER or OVER))
end

local function askAll()
	clearing, kept = nil, {}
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
			if card:IsVisible() and card.answer then
				if card.answer == "waiting" then
					card.answer = "notready"
					updateNotice(card)
				end
				local who = UnitGUID(card.unit)
				if not issecretvalue(who) and who then
					kept[who] = card.answer
				end
			end
		end
		if clearing then
			clearing:Cancel()
		end
		clearing = C_Timer.NewTimer(KEEP, askAll)
	elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
		for _, card in ipairs(noticed) do
			lift(card, event == "PLAYER_REGEN_DISABLED")
		end
	elseif event == "INCOMING_RESURRECT_CHANGED" or event == "INCOMING_SUMMON_CHANGED" then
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
		notice:SetPoint("TOPRIGHT", notice.card, "TOPRIGHT", -dp(TINY_EDGE), -dp(TINY_TOP))
	elseif notice.card.ring and T.Settings.Get("group.portrait") then
		notice:SetPoint("CENTER", notice.card.ring, "CENTER", 0, 0)
	else
		notice:SetPoint("RIGHT", notice.card, "RIGHT", -dp(NOTICE_EDGE), 0)
	end
end

local function addNotice(self)
	if not noticed[1] then
		for _, event in ipairs({ "READY_CHECK", "READY_CHECK_CONFIRM", "READY_CHECK_FINISHED", "INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
			notices:RegisterEvent(event)
		end
	end
	local notice = CreateFrame("Frame", nil, self)
	notice.card = self
	-- On a raid card it covers the icon of a debuff, corners included.
	Controls.Shape(notice, "surfaceContainerHighest", self.compact and 4 or 12)
	notice.glyph = Controls.Glyph(notice, "check", self.compact and 14 or 18, "onSurface", true)
	notice.glyph:SetPoint("CENTER")
	notice:Hide()
	Size.Bind(notice, arrangeNotice)
	self.notice = notice
	lift(self, InCombatLockdown())
	noticed[#noticed + 1] = self
end

HUD.MakeRoom = makeRoom

T.Listen("HudChanged", function()
	for _, card in ipairs(noticed) do
		arrangeNotice(card.notice)
		arrangeMarker(card.RaidTargetIndicator)
		makeRoom(card)
	end
end)

-- ---------------------------------------------------------------------------
-- For the cards
-- ---------------------------------------------------------------------------

-- The answer of a member now, or the one from the ready check that just ended.
local function answerOf(unit)
	if clearing then
		local who = UnitGUID(unit)
		return not issecretvalue(who) and who and kept[who] or nil
	end
	return Values.Ready(unit)
end

-- On a portrait of 36 a marker in the middle would lie on the sign for leader or rank.
local function besideRank()
	return 6
end

-- Closer to the middle when it has to fit between two watched buffs and three heals over time of the card above.
local function besideBuffs()
	return HUD.Watches() and 9 or 12
end

-- radius: that of the card, for the line around it. small: whether its portrait is.
function HUD.States(self, unit, radius, small)
	self.status = newSign(self, "TOPLEFT")
	self:RegisterEvent("UNIT_FLAGS", updateStatus)
	self:RegisterEvent("UNIT_FACTION", updateStatus)
	addRank(self)
	addMarker(self, self.ring, "TOP", 20, small and besideRank or nil)
	if unit == "player" then
		addThreat(self, radius)
		self:RegisterEvent("PLAYER_UPDATE_RESTING", updateStatus, true)
		self:RegisterEvent("PLAYER_REGEN_DISABLED", updateStatus, true)
		self:RegisterEvent("PLAYER_REGEN_ENABLED", updateStatus, true)
		HUD.Resources(self)
	elseif unit == "target" then
		addPercent(self)
	end
end

-- For party and raid cards. A card without a portrait has no room for the leader's crown.
function HUD.GroupStates(self, radius)
	addThreat(self, radius, true)
	addChosen(self, radius)
	addNotice(self)
	addRole(self)
	HUD.Missing(self)
	if self.ring then
		addRank(self)
		addMarker(self, self.ring, "TOP", 18, besideRank)
	else
		-- Half over the edge, where it covers no health and hardly any of the name. Beside the middle,
		-- because it reaches over to the card above.
		addMarker(self, self, "TOP", 14, besideBuffs)
	end
end

function HUD.UpdateStates(self)
	if self.status then
		updateStatus(self)
	end
	if self.rank then
		updateRank(self)
	end
	if self.role then
		updateRole(self)
	end
	if self.missing then
		HUD.AskMissing(self.unit)
	end
	if self.notice then
		self.answer = answerOf(self.unit)
		updateNotice(self)
	end
	if self.threat then
		updateThreat(self)
	end
	if self.percent then
		updatePercent(self)
	end
	if self.chosen then
		updateChosen(self)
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
