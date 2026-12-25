--[[-----------------------------------------------------------------------------
	The five-second rule: after a spell that costs mana, a mark runs along the
	player's mana bar until mana comes back at its full rate.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Controls, Size, dp = T.HUD, T.Controls, T.Size, T.dp
local ipairs, max, issecretvalue, GetTime = ipairs, math.max, issecretvalue, GetTime
local UnitChannelInfo, UnitPowerType, UnitPowerPercent = UnitChannelInfo, UnitPowerType, UnitPowerPercent
local Get = T.Settings.Get

-- In seconds, and no token of ours: the game holds mana back for so long. A channel that costs mana holds it until
-- its own end when that is later (measured by players of Forever, WoWSims ruling R-0036).
local RULE = 5
-- In dp. The mark, and the gap in the bar that keeps it apart from the color of mana.
local LINE, GAP = 2, 2
local WITHOUT = { WARRIOR = true, ROGUE = true }

-- 1 until mana is full, then 0. The game runs the percentage through it, because it can be hidden.
local missing

local function over(value)
	return not issecretvalue(value) and value ~= nil and value > 0
end

-- Whether the spell costs mana.
local function isPaid(spell)
	if issecretvalue(spell) or not spell then
		return false
	end
	local costs = C_Spell.GetSpellPowerCost(spell)
	if issecretvalue(costs) or not costs then
		return false
	end
	for _, cost in ipairs(costs) do
		local kind = cost.type
		if not issecretvalue(kind) and kind == Enum.PowerType.Mana and (over(cost.cost) or over(cost.costPerSec)) then
			return true
		end
	end
	return false
end

local function updateFull(rule)
	-- The answer can be hidden, so it must not pass through "and" or "or".
	rule:SetAlpha(UnitPowerPercent("player", Enum.PowerType.Mana, true, missing))
end

local function forget(rule)
	if rule.wait then
		rule.wait:Cancel()
		rule.wait = nil
	end
	rule.start = nil
end

local function stop(rule)
	forget(rule)
	rule.fade:Snap(0)
end

local function finish(rule)
	forget(rule)
	rule.fade:To(0)
end

-- Until when the channel that runs now holds mana back, or nil when it is free.
local function channelEnd(rule)
	if not rule.channelPaid then
		return nil
	end
	local _, _, _, _, ends = UnitChannelInfo("player")
	if not issecretvalue(ends) and ends then
		return ends / 1000
	end
end

-- Sets the mark to where it is between the last paid spell and the end of its rule. The game moves it.
local function follow(rule)
	if not rule.start then
		return
	end
	local now, ends = GetTime(), max(rule.start + RULE, channelEnd(rule) or 0)
	if rule.wait then
		rule.wait:Cancel()
		rule.wait = nil
	end
	if ends <= now then
		return finish(rule)
	end
	rule.duration:SetTimeSpan(rule.start, ends)
	rule.run:SetTimerDuration(rule.duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)
	rule.wait = C_Timer.NewTimer(ends - now, rule.done)
end

-- What makes a spell free can be used up when it is done, so its cost is asked when it is sent. The next one can be
-- sent while one still runs, so the last two are kept.
local function onSent(self, _, _, _, cast, spell)
	local rule = self.manaRule
	if Get("frame.manaRule") and not issecretvalue(cast) and cast then
		rule.sentBefore, rule.paidBefore = rule.sent, rule.paid
		rule.sent, rule.paid = cast, isPaid(spell)
	end
end

local function wasPaid(rule, cast, spell)
	if not issecretvalue(cast) and cast then
		if cast == rule.sent then
			return rule.paid
		elseif cast == rule.sentBefore then
			return rule.paidBefore
		end
	end
	return isPaid(spell)
end

local function pay(self, paid)
	local rule = self.manaRule
	if paid then
		rule.start = GetTime()
		rule.fade:Snap(1)
		updateFull(rule)
		follow(rule)
	end
end

local function onCast(self, _, _, cast, spell)
	-- The pulses of a channel can come under its own name and start nothing new.
	local channel = self.manaRule.channel
	if Get("frame.manaRule") and (not channel or issecretvalue(spell) or spell ~= channel) then
		pay(self, wasPaid(self.manaRule, cast, spell))
	end
end

local function onChannel(self, _, _, cast, spell)
	local rule = self.manaRule
	rule.channel = not issecretvalue(spell) and spell or nil
	rule.channelPaid = Get("frame.manaRule") and wasPaid(rule, cast, spell)
	pay(self, rule.channelPaid)
end

local function onChannelStop(self)
	self.manaRule.channel, self.manaRule.channelPaid = nil, nil
	follow(self.manaRule)
end

local function onChannelUpdate(self)
	follow(self.manaRule)
end

local function onPower(self)
	if self.manaRule:IsShown() then
		updateFull(self.manaRule)
	end
end

local function onDead(self)
	stop(self.manaRule)
end

-- On the bar that shows mana: the usual one, or that of a druid in a form.
local function place(self)
	local kind = UnitPowerType("player")
	local bar = not issecretvalue(kind) and kind ~= Enum.PowerType.Mana and self.Mana or self.Power
	local rule = self.manaRule
	if rule.bar ~= bar then
		rule.bar = bar
		rule:SetParent(bar)
		rule:SetAllPoints(bar)
		rule:SetFrameLevel(bar:GetFrameLevel() + 5)
	end
end

local function arrange(rule)
	local half = dp(LINE) / 2
	-- So that the mark stays on the bar at both ends.
	rule.run:SetPoint("TOPLEFT", rule, "TOPLEFT", half, 0)
	rule.run:SetPoint("BOTTOMRIGHT", rule, "BOTTOMRIGHT", -half, 0)
	rule.mark:SetWidth(dp(LINE) + 2 * dp(GAP))
	rule.line:SetWidth(dp(LINE))
end

function HUD.UpdateManaRule(self)
	place(self)
	if not Get("frame.manaRule") then
		stop(self.manaRule)
	end
end

-- For the player's card, after its bars.
function HUD.ManaRule(self)
	if WITHOUT[select(2, UnitClass("player"))] then
		return
	end
	if not missing then
		missing = C_CurveUtil.CreateCurve()
		missing:SetType(Enum.LuaCurveType.Step)
		missing:AddPoint(0, 1)
		missing:AddPoint(1, 0)
	end
	local rule = CreateFrame("Frame", nil, self)
	rule.duration = C_DurationUtil.CreateDuration()
	rule.run = CreateFrame("StatusBar", nil, rule)
	rule.run:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	local fill = rule.run:GetStatusBarTexture()
	fill:SetAlpha(0)
	-- Of its own strength, because that of the frame above says whether mana is full.
	rule.mark = CreateFrame("Frame", nil, rule)
	rule.mark:SetPoint("TOP", fill, "TOPRIGHT", 0, 0)
	rule.mark:SetPoint("BOTTOM", fill, "BOTTOMRIGHT", 0, 0)
	Controls.Line(rule.mark, "surfaceContainer"):SetAllPoints(rule.mark)
	local top = CreateFrame("Frame", nil, rule.mark)
	top:SetAllPoints(rule.mark)
	rule.line = Controls.Line(top, "onSurface")
	rule.line:SetPoint("TOP", top, "TOP", 0, 0)
	rule.line:SetPoint("BOTTOM", top, "BOTTOM", 0, 0)
	rule.fade = T.Tween.New("appear", 0, function(value)
		rule.mark:SetAlpha(value)
		rule:SetShown(value > 0)
	end)
	rule.done = function()
		rule.wait = nil
		-- A channel that was made longer holds on.
		follow(rule)
	end
	rule:Hide()
	Size.Bind(rule, arrange)
	self.manaRule = rule
	self:RegisterEvent("UNIT_SPELLCAST_SENT", onSent)
	self:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED", onCast)
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START", onChannel)
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP", onChannelStop)
	self:RegisterEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", onChannelUpdate)
	self:RegisterEvent("UNIT_POWER_UPDATE", onPower)
	self:RegisterEvent("UNIT_DISPLAYPOWER", place)
	self:RegisterEvent("PLAYER_DEAD", onDead, true)
end
