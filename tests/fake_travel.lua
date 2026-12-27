-- What Shell/Questing.lua, Shell/Flight.lua and the questions about summons and resurrections use, after
-- QuestFrame.lua, GossipFrameShared.lua, TaxiFrame.lua and Blizzard_StaticPopup of the game.
-- client.talk: id, item, auto, adventure, pvp, money, choices, ready; active and offers are lists as from C_GossipInfo.
return function(_, client, env)
	local talk = { id = 1, money = 0, choices = 0, ready = true, count = 3, active = {}, offers = {}, onQuest = {}, repeatable = {}, trivial = {} }
	client.talk, client.did = talk, {}
	local function did(what) return function(value) client.did[#client.did + 1] = value ~= nil and what .. " " .. tostring(value) or what end end
	env.GetQuestID = function() return talk.id end
	env.QuestGetAutoAccept = function() return talk.auto or false end
	env.QuestIsFromAdventureMap = function() return talk.adventure or false end
	env.QuestFlagsPVP = function() return talk.pvp or false end
	env.GetQuestMoneyToGet = function() return talk.money end
	env.GetNumQuestChoices = function() return talk.choices end
	env.IsQuestCompletable = function() return talk.ready end
	env.AcceptQuest, env.CompleteQuest, env.GetQuestReward = did("accept"), did("complete"), did("reward")
	env.GetNumActiveQuests = function() return #talk.active end
	env.GetNumAvailableQuests = function() return #talk.offers end
	env.GetActiveTitle = function(i) return "Quest", talk.active[i].isComplete end
	env.GetActiveQuestID = function(i) return talk.active[i].questID end
	env.GetAvailableQuestInfo = function(i) local q = talk.offers[i]; return q.isTrivial or false, q.frequency or 0, q.repeatable or false, false, q.questID end
	env.SelectActiveQuest, env.SelectAvailableQuest = did("active"), did("offer")
	env.C_GossipInfo = env.C_GossipInfo or {}
	env.C_GossipInfo.GetActiveQuests = function() return talk.active end
	env.C_GossipInfo.GetAvailableQuests = function() return talk.offers end
	env.C_GossipInfo.SelectActiveQuest, env.C_GossipInfo.SelectAvailableQuest = did("gossip active"), did("gossip offer")
	env.C_QuestLog = env.C_QuestLog or {}
	env.C_QuestLog.IsRepeatableQuest = function(id) return talk.repeatable[id] or false end
	env.C_QuestLog.IsQuestTrivial = function(id) return talk.trivial[id] or false end
	env.C_QuestLog.IsOnQuest = env.C_QuestLog.IsOnQuest or function() return false end
	local money = env.C_QuestLog.GetRequiredMoney
	env.C_QuestLog.GetRequiredMoney = function(id)
		if talk.costs then return talk.costs[id] or 0 end
		return money and money(id) or 0
	end
	env.GetNumQuestLogChoices = function(id) return talk.rewards and talk.rewards[id] or 0 end
	env.QuestIsDaily, env.QuestIsWeekly = function() return talk.daily or false end, function() return false end
	env.Enum.QuestFrequency = rawget(env.Enum, "QuestFrequency") or { Default = 0, Daily = 1, Weekly = 2, ResetByScheduler = 3 }
	env.C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end

	-- Flights. client.places: { name, kind }, client.flying.
	client.places = {}
	env.NumTaxiNodes = function() return #client.places end
	env.TaxiNodeName = function(i) return client.places[i][1] end
	env.TaxiNodeGetType = function(i) return client.places[i][2] end
	env.TakeTaxiNode = function() end
	env.TaxiRequestEarlyLanding = function() end
	env.TaxiNodeOnButtonEnter = env.TaxiNodeOnButtonEnter or function() end
	env.UnitOnTaxi = function() return client.flying or false end
	env.FlightMap_FlightPointPinMixin = { OnMouseEnter = function() end }

	-- client:question(which, enabled): one of the game's questions is open; it returns the clicks on its first button.
	function client:question(which, enabled)
		local asked = { clicks = 0, enabled = enabled ~= false }
		local button = { IsEnabled = function() return asked.enabled end, Click = function() asked.clicks = asked.clicks + 1; asked.gone = true end }
		env.StaticPopup_FindVisible = function(name) return name == which and not asked.gone and { GetButton1 = function() return button end } or nil end
		return asked
	end
end
