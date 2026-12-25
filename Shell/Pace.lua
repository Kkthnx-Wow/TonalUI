--[[-----------------------------------------------------------------------------
	How fast you level: experience per hour since you logged in, the time to the next level, and
	what finished quests in the log will give. For the tooltips of experience.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell = T.L, T.HUD, T.Shell
local floor, log10, max, min = math.floor, math.log10, math.max, math.min
local issecretvalue, GetTime, UnitXP, UnitXPMax = issecretvalue, GetTime, UnitXP, UnitXPMax

-- In seconds. PAUSE: no more than this counts between two gains, so that a break does not spoil the
-- pace. SURE: how long there must be something to count before it tells anything.
local PAUSE, SURE = 300, 60

local Pace = {}
Shell.Pace = Pace

-- What was gained, and in how many seconds, up to the last gain. The first gain only starts the clock.
local gained, active, last = 0, 0, nil
-- How things stood when we last looked.
local xp, full
-- At a new level the two numbers may change one after the other. owed: what the old level needed, while the
-- experience is still that of the old one. early: the experience came first and is counted.
local owed, early
local waiting = false

local function count()
	waiting = false
	local now, most = UnitXP("player"), UnitXPMax("player")
	if issecretvalue(now) or issecretvalue(most) or most == 0 then
		xp, owed, early = nil, nil, nil
		return
	end
	if xp then
		-- Every level needs another amount. Not by the level itself: the game may tell of it at another
		-- moment, and the gain would count twice.
		local up = now < xp or now > xp and (owed or most ~= full and not early)
		local gain = up and (owed or full) - xp + now or now - xp
		if up then
			owed, early = nil, most == full and not owed
		elseif most ~= full then
			owed, early = not early and full or nil, false
		end
		if gain > 0 then
			local time = GetTime()
			if last then
				gained, active = gained + gain, active + min(time - last, PAUSE)
			end
			last = time
		end
	end
	xp, full = now, most
end

-- A new level sends several events. In the next frame all of it is there.
local function countSoon()
	if not waiting then
		waiting = true
		C_Timer.After(0, count)
	end
end

-- Experience per hour, or nil while there is too little to tell.
function Pace.Rate()
	local time = last and active + min(GetTime() - last, PAUSE) or 0
	if not xp or gained == 0 or time < SURE then
		return nil
	end
	return gained / time * 3600
end

-- In two digits, from ten thousand on in three: a few minutes say no more than that.
local function rounded(value)
	local step = 10 ^ max(0, floor(log10(value)) - (value < 10000 and 1 or 2))
	return floor(value / step + 0.5) * step
end

-- What the finished quests in the log will give.
function Pace.Quests()
	local sum = 0
	for i = 1, (C_QuestLog.GetNumQuestLogEntries()) do
		local info = C_QuestLog.GetInfo(i)
		if info and not info.isHeader and not info.isHidden and not info.isTask and (C_QuestLog.IsComplete(info.questID) or C_QuestLog.ReadyForTurnIn(info.questID)) then
			local reward = GetQuestLogRewardXP(info.questID)
			sum = sum + (not issecretvalue(reward) and reward or 0)
		end
	end
	return sum
end

-- A time in the words of the game, in days, hours and minutes.
function Shell.Span(seconds)
	return SecondsToTime(max(60, seconds), true)
end

function Pace.Tell(tip)
	local pair = Shell.Pair
	local rate = Pace.Rate()
	if rate then
		pair(tip, L["Experience per hour"], BreakUpLargeNumbers(rounded(rate)))
		pair(tip, L["Next level in"], Shell.Span((full - xp) / rate * 3600))
	end
	local quests = Pace.Quests()
	local most = UnitXPMax("player")
	if quests > 0 and not issecretvalue(most) and most > 0 then
		pair(tip, L["From finished quests"], ("%s (%d%%)"):format(BreakUpLargeNumbers(quests), floor(quests / most * 100)))
	end
end

HUD.Part(function()
	if not (Shell.IsOn("experience") or Shell.IsOn("status")) then
		return
	end
	count()
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_XP_UPDATE")
	watcher:RegisterEvent("PLAYER_LEVEL_CHANGED")
	watcher:SetScript("OnEvent", countSoon)
end)
