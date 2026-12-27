--[[-----------------------------------------------------------------------------
	Accepting quests and handing them in without a click, when the player turned it on. What costs
	something or asks for a choice stays with the player, and so does everything while Shift is held.
-----------------------------------------------------------------------------]]

local _, T = ...

local Get, Shell = T.Settings.Get, T.Shell
local ipairs, pairs, GetTime, issecretvalue = ipairs, pairs, GetTime, issecretvalue

-- Seconds in which a quest is not tried again. When the game refuses one, the talk may begin anew.
local AGAIN = 10

local tried = {}

local function isFresh(id)
	local time = GetTime()
	if tried[id] and time - tried[id] < AGAIN then
		return false
	end
	tried[id] = time
	return true
end

local function hasRoom()
	local _, count = C_QuestLog.GetNumQuestLogEntries()
	return count < C_QuestLog.GetMaxNumQuestsCanAccept()
end

-- A repeatable quest takes goods or money each time, such as cloth for reputation. frequency: daily and the like.
local function mayAccept(id, trivial, repeatable, frequency)
	local often = repeatable or frequency and frequency ~= Enum.QuestFrequency.Default
	return Get("auto.accept") and not trivial and not often and not C_QuestLog.IsRepeatableQuest(id) and not Shell.BeginsAtOnce(id) and hasRoom()
end

-- A quest that is not in the log is one where the talk itself takes the goods. Those wait for the player.
local function mayFinish(id)
	return Get("auto.finish") and C_QuestLog.IsOnQuest(id) and not C_QuestLog.IsRepeatableQuest(id) and GetQuestMoneyToGet() == 0
end

-- Whether a quest of a list can be handed in without a choice or a payment. If not, opening it would hide the list for nothing.
local function isFree(id)
	return C_QuestLog.GetRequiredMoney(id) == 0 and GetNumQuestLogChoices(id, true) <= 1
end

-- ---------------------------------------------------------------------------
-- Choosing from a list
-- ---------------------------------------------------------------------------

-- The first quest of the list that needs no thought. Finished ones first, they may lead to the next.
-- finished and offers: lists with questID, isComplete, isTrivial, repeatable and frequency.
local function choose(finished, offers, finish, accept)
	for i, quest in ipairs(finished) do
		if Get("auto.finish") and quest.isComplete and not C_QuestLog.IsRepeatableQuest(quest.questID) and isFree(quest.questID) and isFresh(quest.questID) then
			return finish(quest.questID, i)
		end
	end
	for i, quest in ipairs(offers) do
		if mayAccept(quest.questID, quest.isTrivial, quest.repeatable, quest.frequency) and not quest.isIgnored and isFresh(quest.questID) then
			return accept(quest.questID, i)
		end
	end
end

-- Someone who also has other things to say.
local function onGossip()
	choose(C_GossipInfo.GetActiveQuests(), C_GossipInfo.GetAvailableQuests(), C_GossipInfo.SelectActiveQuest, C_GossipInfo.SelectAvailableQuest)
end

-- Someone who only has quests. The game knows them by their place in the list.
local function onGreeting()
	local finished, offers = {}, {}
	for i = 1, GetNumActiveQuests() do
		local _, complete = GetActiveTitle(i)
		finished[i] = { questID = GetActiveQuestID(i), isComplete = complete }
	end
	for i = 1, GetNumAvailableQuests() do
		local trivial, frequency, repeatable, _, id = GetAvailableQuestInfo(i)
		offers[i] = { questID = id, isTrivial = trivial, repeatable = repeatable, frequency = frequency }
	end
	choose(finished, offers, function(_, i)
		SelectActiveQuest(i)
	end, function(_, i)
		SelectAvailableQuest(i)
	end)
end

-- ---------------------------------------------------------------------------
-- One quest
-- ---------------------------------------------------------------------------

-- Nothing in the game's own code uses these two, so they may go one day.
local function isDaily()
	local daily, weekly = _G.QuestIsDaily, _G.QuestIsWeekly
	return daily and daily() or weekly and weekly()
end

-- item: the thing the quest began with. The game only puts such a quest, and one from a place, in its list.
local function onDetail(item)
	local id = GetQuestID()
	-- One that somebody in the group shares.
	local shared = UnitIsPlayer("questnpc")
	if issecretvalue(shared) or shared then
		return
	end
	if item and item ~= 0 or QuestGetAutoAccept() or QuestIsFromAdventureMap() or QuestFlagsPVP() then
		return
	elseif id ~= 0 and mayAccept(id, C_QuestLog.IsQuestTrivial(id), isDaily()) then
		AcceptQuest()
	end
end

local function onProgress()
	if IsQuestCompletable() and mayFinish(GetQuestID()) then
		CompleteQuest()
	end
end

-- With one thing to choose the game's own button takes it too (QuestFrame.lua, QuestRewardCompleteButton_OnClick).
local function onComplete()
	local choices = GetNumQuestChoices()
	if choices <= 1 and mayFinish(GetQuestID()) then
		GetQuestReward(choices)
	end
end

local on = {
	GOSSIP_SHOW = onGossip,
	QUEST_GREETING = onGreeting,
	QUEST_DETAIL = onDetail,
	QUEST_PROGRESS = onProgress,
	QUEST_COMPLETE = onComplete,
}

T.Listen("Ready", function()
	local frame = CreateFrame("Frame")
	for event in pairs(on) do
		frame:RegisterEvent(event)
	end
	frame:SetScript("OnEvent", function(_, event, item)
		if not IsShiftKeyDown() and (Get("auto.accept") or Get("auto.finish")) then
			on[event](item)
		end
	end)
end)
