-- The quest log and what the game's tracker is made of, for our own list (Shell/Quests.lua).
-- client:track({ { id, title, level = 18, zone = "The Barrens", goals = { { "8/60 Tusk", 8, 60 } }, ready = true, note = "...", item = "Icon3" }, ... }) and the event.
-- client.focus is the quest that the arrow shows, client.zoneNow where the player is, client.done what was asked of the game.
return function(client, env)
	client.log, client.done = {}, {}
	local function by(id) for i, q in ipairs(client.log) do if q[1] == id then return q, i end end end
	local function did(name) return function(id) client.done[#client.done + 1] = name .. " " .. tostring(id) end end
	-- The log: headings of zones between the quests.
	local function entries()
		local list, zone = {}, nil
		for _, q in ipairs(client.log) do
			if q.zone ~= zone then zone = q.zone; list[#list + 1] = { title = zone, isHeader = true, questID = 0 } end
			list[#list + 1] = { title = q[2], questID = q[1], isHeader = false, isAutoComplete = q.auto or false }
		end
		return list
	end
	local Log = env.C_QuestLog
	local info, count = Log.GetInfo, Log.GetNumQuestLogEntries
	Log.GetNumQuestLogEntries = function() if #client.log == 0 then return count() end return #entries(), #client.log end
	Log.GetInfo = function(i) if #client.log == 0 then return info(i) end return entries()[i] end
	Log.GetNumQuestWatches = function() return #client.log end
	Log.GetQuestIDForQuestWatchIndex = function(i) return client.log[i] and client.log[i][1] end
	Log.GetLogIndexForQuestID = function(id) return (select(2, by(id))) end
	-- client.popups: { { id, title, "OFFER" } }, what items and places offer.
	client.popups = {}
	env.GetNumAutoQuestPopUps = function() return #client.popups end
	env.GetAutoQuestPopUp = function(i) return client.popups[i][1], client.popups[i][3] end
	env.RemoveAutoQuestPopUp = function(id) for i, p in ipairs(client.popups) do if p[1] == id then table.remove(client.popups, i) return end end end
	env.ShowQuestOffer = did("offer")
	Log.GetTitleForQuestID = function(id) for _, p in ipairs(client.popups) do if p[1] == id then return p[2] end end return by(id)[2] end
	Log.GetQuestDifficultyLevel = function(id) return by(id).level or 1 end
	Log.IsEliteQuest = function(id) return by(id).elite or false end
	local complete = Log.IsComplete
	Log.IsComplete = function(id) local q = by(id); if q then return q.ready or false end return complete(id) end
	Log.IsFailed = function(id) return by(id).failed or false end
	Log.GetRequiredMoney = function(id) return by(id).money or 0 end
	Log.GetNextWaypointText = function(id) return by(id).way end
	Log.GetMaxNumQuestsCanAccept = function() return 40 end
	-- kind: the number of the kind of quest, see Constants.QuestConsts.
	env.Constants = env.Constants or {}
	env.Constants.QuestConsts = env.Constants.QuestConsts or { QUEST_INFO_ELITE_ID = 1, QUEST_INFO_PVP_ID = 41, QUEST_INFO_RAID_ID = 62, QUEST_INFO_DUNGEON_ID = 81 }
	Log.GetQuestTagInfo = function(id) return by(id).kind and { tagID = by(id).kind } end
	Log.IsPushableQuest = function() return true end
	Log.RemoveQuestWatch = did("untrack")
	Log.GetQuestObjectives = function(id)
		local list = {}
		for i, g in ipairs(by(id).goals or {}) do
			list[i] = { text = g[1], numFulfilled = g[2] or 0, numRequired = g[3] or 1, finished = (g[2] or 0) >= (g[3] or 1), type = "item" }
		end
		return list
	end
	env.C_SuperTrack = env.C_SuperTrack or {}
	env.C_SuperTrack.GetSuperTrackedQuestID = function() return client.focus end
	env.C_SuperTrack.SetSuperTrackedQuestID = did("focus")
	env.QuestUtilsOverrides = { GetQuestTagText = function(id) return by(id).tag end, GetQuestTitleDifficultyColor = function(id) return not by(id).plain and { r = 1, g = 0.82, b = 0 } or nil end }
	env.GetQuestLogCompletionText = function(index) return client.log[index].note end
	env.GetQuestLogSpecialItemInfo = function(index) local q = client.log[index]; if q.item then return "|Hitem:" .. 5000 + q[1] .. "::::|h[Item]|h", q.item, q.charges or 0, false end end
	env.GetQuestLogSpecialItemCooldown = function() return 0, 0, 1 end
	env.CooldownFrame_Set = env.CooldownFrame_Set or function() end
	env.QuestUtil = env.QuestUtil or {}
	env.QuestUtil.CanRemoveQuestWatch, env.QuestUtil.ShareQuest = function() return true end, did("share")
	env.QuestMapFrame_OpenToQuestDetails, env.QuestMapQuestOptions_AbandonQuest, env.ShowQuestComplete = did("map"), did("abandon"), did("complete")
	env.ChatFrameUtil = env.ChatFrameUtil or {}
	env.ChatFrameUtil.TryInsertQuestLinkForQuestID = function() return false end
	env.IsModifiedClick = env.IsModifiedClick or function(action) return client.modified == action end
	env.IsInInstance = env.IsInInstance or function() return client.place ~= nil, client.place or "none" end
	env.GetRealZoneText = env.GetRealZoneText or function() return client.zoneNow or "Stormwind City" end
	env.IsInGroup = env.IsInGroup or function() return client.group ~= nil end
	for name, words in pairs({ OTHER = "Other", QUEST_WATCH_POPUP_QUEST_DISCOVERED = "Quest Discovered!", QUEST_WATCH_POPUP_CLICK_TO_VIEW = "Click to view", FAILED = "Failed", QUEST_WATCH_QUEST_READY = "Ready for turn-in", QUEST_WATCH_CLICK_TO_COMPLETE = "Click to complete", TRACKER_HEADER_QUESTS = "Quests",
		SUPER_TRACK_QUEST = "Focus", STOP_SUPER_TRACK_QUEST = "Stop focus", OBJECTIVES_SHOW_QUEST_MAP = "Show on map", OBJECTIVES_STOP_TRACKING = "Stop tracking", SHARE_QUEST = "Share", ABANDON_QUEST_ABBREV = "Abandon" }) do
		env[name] = env[name] or words
	end
	function client:track(list) self.log = list; self:event("QUEST_LOG_UPDATE") end

	-- The container of the game's tracker: Blizzard_ObjectiveTrackerContainer.lua:65-130.
	local tracker, quests = env.ObjectiveTrackerFrame, env.QuestObjectiveTracker
	if not tracker then return end
	local other = env.CreateFrame("Frame", "ScenarioObjectiveTracker", tracker)
	other:SetSize(260, 80)
	other.high, other.leftMargin, quests.leftMargin = 0, 0, 0
	function other:GetContentsHeight() return self.high end
	function quests:GetContentsHeight() return self:GetHeight() end
	tracker.modules, tracker.moduleSpacing, tracker.topModulePadding, tracker.bottomModulePadding = { other, quests }, 10, 38, 10
	function quests:AddAutoQuestPopUp(id, what, title) table.insert(client.popups, { id, title, what }) end
	function quests:RemoveAutoQuestPopUp(id) env.RemoveAutoQuestPopUp(id) end
	function tracker:IsInDefaultPosition() return not self.moved end
	function tracker:UpdateHeaderPosition() end
	function tracker:Update() self:UpdateHeaderPosition() end
	-- The game keeps the function itself in OnLoad (Blizzard_ObjectiveTrackerContainer.lua:23), so a hook on Update sees nothing.
	local update = tracker.Update
	-- Blizzard_QuestTimer.lua and its XML. The game makes room for it above its sections.
	local timer = env.CreateFrame("Frame", "QuestTimerFrame", tracker)
	timer:SetSize(158, 72); timer:SetPoint("TOP", 0, -10); timer:Hide()
	timer.activeElements = {}
	for _, key in ipairs({ "Border", "Header" }) do
		timer[key] = env.CreateFrame("Frame", nil, timer)
		timer[key]:CreateTexture(nil, "BORDER"):SetTexture("Dialog")
	end
	timer.Border:SetAllPoints(timer); timer.Header:SetSize(150, 39); timer.Header:SetPoint("TOP", 0, 11)
	timer.Header.Text = timer.Header:CreateFontString(nil, nil, "GameFontNormal"); timer.Header.Text:SetPoint("TOP", 0, -14); timer.Header.Text:SetText("Quest Timers")
	function client:questTimers(list)
		for i = 1, math.max(#list, #timer.activeElements) do
			if not list[i] then timer.activeElements[i]:Hide(); timer.activeElements[i] = nil
			elseif not timer.activeElements[i] then
				local line = env.CreateFrame("Button", nil, timer); line:SetSize(140, 16)
				line.Name = line:CreateFontString(nil, nil, "GameFontHighlightSmall"); line.Name:SetPoint("TOP")
				if i == 1 then line:SetPoint("TOP", 0, -30) else line:SetPoint("TOP", timer.activeElements[i - 1], "BOTTOM") end
				timer.activeElements[i] = line
			end
			if list[i] then timer.activeElements[i].Name:SetText(list[i]) end
		end
		tracker.topModulePadding = 38 + (#list > 0 and 43 + 16 * #list + 18 or 0)
		if #list > 0 then timer:SetHeight(43 + 16 * #list) end
		timer:SetShown(#list > 0)
	end
	-- high: how high the part for a dungeon is, 0 for none.
	function client:scenario(high) other.high = high; other:SetHeight(math.max(1, high)); other:SetShown(high > 0); update(tracker) end
end
