--[[-----------------------------------------------------------------------------
	The quests that the player tracks, as data for our quest list (Shell/Quests.lua).
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, issecretvalue, insert = ipairs, issecretvalue, table.insert

local QuestLog = {}
T.QuestLog = QuestLog

-- "8/60 Tusk" and "Tusk: 8/60" -> "Tusk". The number has a place of its own.
local function bare(text)
	return text:match("^%d+%s*/%s*%d+%s+(.+)$") or text:match("^(.-)%s*[:：]%s*%d+%s*/%s*%d+$") or text
end

local function goals(id)
	local list = {}
	for _, goal in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
		local text, have, need = goal.text, goal.numFulfilled, goal.numRequired
		if issecretvalue(text) or issecretvalue(have) or issecretvalue(need) or issecretvalue(goal.finished) then
			-- Shown as the game gives it, without a sum.
			list[#list + 1] = { text = text, hidden = true }
		elseif text and text ~= "" then
			local counted = need and need > 1
			list[#list + 1] = { text = (counted or need == 1) and bare(text) or text, have = have or 0, need = need or 0, counted = counted, done = goal.finished }
		end
	end
	return list
end

-- What the game writes below a quest that is done, or that has no goals.
local function note(quest)
	if quest.failed then
		return FAILED
	elseif quest.auto and quest.ready then
		return QUEST_WATCH_CLICK_TO_COMPLETE
	elseif quest.ready then
		local text = GetQuestLogCompletionText(quest.index)
		return text ~= "" and text or C_QuestLog.GetNextWaypointText(quest.id)
	elseif quest.focused then
		return C_QuestLog.GetNextWaypointText(quest.id)
	end
end

-- The kinds that have an icon of ours.
local consts = Constants.QuestConsts
local KINDS = { [consts.QUEST_INFO_ELITE_ID] = "elite", [consts.QUEST_INFO_DUNGEON_ID] = "dungeon", [consts.QUEST_INFO_RAID_ID] = "raid", [consts.QUEST_INFO_PVP_ID] = "pvp" }

local function kind(id)
	local tag = C_QuestLog.GetQuestTagInfo(id)
	return tag and KINDS[tag.tagID] or C_QuestLog.IsEliteQuest(id) and "elite" or nil
end

local function item(quest)
	local link, icon, charges, whenDone = GetQuestLogSpecialItemInfo(quest.index)
	if link and icon and (not quest.ready or whenDone) then
		return { link = link, icon = icon, charges = charges }
	end
end

local function read(id, index, info, zone, focus)
	local quest = {
		id = id,
		index = index,
		title = info and info.title or C_QuestLog.GetTitleForQuestID(id) or "",
		tag = QuestUtilsOverrides.GetQuestTagText(id),
		kind = kind(id),
		level = C_QuestLog.GetQuestDifficultyLevel(id) .. (C_QuestLog.IsEliteQuest(id) and "+" or ""),
		color = QuestUtilsOverrides.GetQuestTitleDifficultyColor(id),
		zone = zone or OTHER,
		ready = C_QuestLog.IsComplete(id),
		failed = C_QuestLog.IsFailed(id),
		auto = info and info.isAutoComplete,
		focused = id == focus,
	}
	quest.goals = quest.ready and {} or goals(id)
	local money = C_QuestLog.GetRequiredMoney(id)
	QuestLog.wantsMoney = QuestLog.wantsMoney or money > 0
	if not quest.ready and money > GetMoney() then
		quest.goals[#quest.goals + 1] = { text = GetMoneyString(money), have = 0, need = 1, done = false }
	end
	quest.note, quest.item = note(quest), item(quest)
	return quest
end

-- Returns the quests in the order of the game, and how many the log has. Each: id, index, title, tag, kind, level,
-- color, zone, ready, failed, auto, focused, note, item and goals. One that is only offered, by an item or a
-- place, has offer in place of most of that.
function QuestLog.Read()
	-- Whether a quest in the list waits for money. If none does, money that comes and goes changes nothing here.
	QuestLog.wantsMoney = false
	local zones, infos, zone = {}, {}, nil
	local entries, total = C_QuestLog.GetNumQuestLogEntries()
	for i = 1, entries do
		local info = C_QuestLog.GetInfo(i)
		if info and info.isHeader then
			zone = info.title
		elseif info then
			infos[info.questID], zones[info.questID] = info, zone
		end
	end
	local list, seen = {}, {}
	local _, place = IsInInstance()
	if place == "arena" then
		return list, total
	end
	local focus = C_SuperTrack.GetSuperTrackedQuestID()
	local function add(id)
		local index = id and not seen[id] and C_QuestLog.GetLogIndexForQuestID(id)
		if index then
			seen[id] = true
			list[#list + 1] = read(id, index, infos[id], zones[id], focus)
		end
	end
	-- The game shows these in its own quest section only, which is put away.
	for i = 1, GetNumAutoQuestPopUps() do
		local id, what = GetAutoQuestPopUp(i)
		if what == "OFFER" then
			local title = C_QuestLog.GetTitleForQuestID(id)
			if title and title ~= "" then
				seen[id] = true
				list[#list + 1] = { id = id, title = title, level = "", offer = true, note = QUEST_WATCH_POPUP_CLICK_TO_VIEW, goals = {} }
			end
		else
			add(id)
		end
	end
	for i = 1, C_QuestLog.GetNumQuestWatches() do
		add(C_QuestLog.GetQuestIDForQuestWatchIndex(i))
	end
	return list, total
end

-- Groups: what is offered, what can be handed in, then the zone the player is in, then the others in the order of the log.
function QuestLog.Groups(list)
	local groups, byZone, here = {}, {}, GetRealZoneText()
	local ready = { key = "ready", title = QUEST_WATCH_QUEST_READY, ready = true }
	local offers = { key = "offer", title = QUEST_WATCH_POPUP_QUEST_DISCOVERED }
	local mine
	for _, quest in ipairs(list) do
		local group = quest.offer and offers or ready
		if not quest.ready and not quest.offer then
			group = byZone[quest.zone]
			if not group then
				group = { key = quest.zone, title = quest.zone }
				byZone[quest.zone] = group
				if quest.zone == here then
					mine = group
				else
					groups[#groups + 1] = group
				end
			end
		end
		group[#group + 1] = quest
	end
	if mine then
		insert(groups, 1, mine)
	end
	if ready[1] then
		insert(groups, 1, ready)
	end
	if offers[1] then
		insert(groups, 1, offers)
	end
	return groups
end
