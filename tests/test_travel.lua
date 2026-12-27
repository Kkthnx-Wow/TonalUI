-- Quests without a click, summons, resurrections and the time of flights.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = { version = 1, profiles = { Default = set or {} } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client.did = {}
	client.units.questnpc = { name = "Gazrog" }
	return client, T, client.env
end

-- What was done since the last look.
local function done(client)
	local list = table.concat(client.did, ", ")
	for i = #client.did, 1, -1 do client.did[i] = nil end
	return list
end

test("quests are accepted only when wanted, and not what costs a thought", function()
	local client, T, env = start()
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "off")
	T.Settings.Set("auto.accept", true)
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "accept")
	for what, value in pairs({ daily = true, auto = true, adventure = true, pvp = true, id = 0 }) do
		local before = client.talk[what]
		client.talk[what] = value
		client:event("QUEST_DETAIL", 0)
		equal(done(client), "", what)
		client.talk[what] = before
	end
	client.units.questnpc = { name = "Kess", player = true }
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "shared by a player")
	client.units.questnpc = { name = "Gazrog" }
	client:event("QUEST_DETAIL", 1234)
	equal(done(client), "", "begun by an item")
	client.talk.trivial[1] = true
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "far below the level")
	client.talk.trivial[1] = nil
	client.talk.repeatable[1] = true
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "repeatable")
	client.talk.repeatable[1] = nil
	env.IsShiftKeyDown = function() return true end
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "with Shift")
	env.IsShiftKeyDown = function() return false end
	env.C_QuestLog.GetNumQuestLogEntries = function() return 30, 25 end
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "a full log")
	equal(client.errors[1], nil)
end)

test("an escort or a fight that begins at once waits for the player, also in a list", function()
	local client, T = start({ ["auto.accept"] = true })
	for _, id in ipairs({ 435, 99123, 590 }) do
		client.talk.id = id
		client:event("QUEST_DETAIL", 0)
		equal(done(client), "", id)
		client.talk.offers = { { questID = id } }
		client:event("GOSSIP_SHOW")
		equal(done(client), "", "in a list: " .. id)
	end
	client.talk.id = 434000
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "accept", "any other")
	equal(T.Shell.BeginsAtOnce(436), false)
	equal(client.errors[1], nil)
end)

test("quests are handed in when nothing is to choose or to pay", function()
	local client, T, env = start({ ["auto.finish"] = true })
	client:event("QUEST_PROGRESS")
	equal(done(client), "", "not in the log: goods for reputation")
	env.C_QuestLog.IsOnQuest = function() return true end
	client:event("QUEST_PROGRESS")
	equal(done(client), "complete")
	client.talk.ready = false
	client:event("QUEST_PROGRESS")
	equal(done(client), "", "things are missing")
	client.talk.ready = true
	client:event("QUEST_COMPLETE")
	equal(done(client), "reward 0")
	client.talk.choices = 1
	client:event("QUEST_COMPLETE")
	equal(done(client), "reward 1")
	client.talk.choices = 2
	client:event("QUEST_COMPLETE")
	equal(done(client), "", "a choice")
	client.talk.choices, client.talk.money = 0, 500
	client:event("QUEST_PROGRESS")
	client:event("QUEST_COMPLETE")
	equal(done(client), "", "costs money")
	client.talk.money = 0
	client.talk.repeatable[1] = true
	client:event("QUEST_COMPLETE")
	equal(done(client), "", "repeatable")
	client:event("QUEST_DETAIL", 0)
	equal(done(client), "", "accepting is off")
	equal(client.errors[1], nil)
end)

test("from a list one quest at a time, finished ones first, and none twice in a row", function()
	local client = start({ ["auto.finish"] = true, ["auto.accept"] = true })
	client.talk.costs, client.talk.rewards = { [3] = 100 }, { [4] = 2 }
	client.talk.active = { { questID = 5, isComplete = false }, { questID = 3, isComplete = true }, { questID = 4, isComplete = true }, { questID = 6, isComplete = true } }
	client.talk.offers = { { questID = 7, isTrivial = true }, { questID = 8, repeatable = true }, { questID = 9, isIgnored = true }, { questID = 11, frequency = 1 }, { questID = 10 } }
	client:event("GOSSIP_SHOW")
	equal(done(client), "gossip active 6")
	client:event("GOSSIP_SHOW")
	equal(done(client), "gossip offer 10")
	client:event("GOSSIP_SHOW")
	equal(done(client), "", "the game refused both")
	for _ = 1, 3 do client:settle() end
	-- Without words of its own the list goes by place.
	client.talk.offers[3].questID = 7
	client.talk.offers[3].isTrivial = true
	client:event("QUEST_GREETING")
	equal(done(client), "active 4")
	client:event("QUEST_GREETING")
	equal(done(client), "offer 5")
	equal(client.errors[1], nil)
end)

test("a summons is accepted after a moment, and once the fight is over", function()
	local client, T = start()
	local asked = client:question("CONFIRM_SUMMON", false)
	client:event("CONFIRM_SUMMON", 0, false)
	for _ = 1, 3 do client:settle() end
	asked.enabled = true
	for _ = 1, 3 do client:settle() end
	equal(asked.clicks, 0, "off")
	T.Settings.Set("auto.summon", true)
	asked = client:question("CONFIRM_SUMMON", false)
	client:event("CONFIRM_SUMMON", 0, false)
	client:settle()
	asked.enabled = true
	equal(asked.clicks, 0, "time to say no")
	asked.enabled = false
	client:settle()
	equal(asked.clicks, 0, "in combat")
	asked.enabled = true
	client:settle()
	equal(asked.clicks, 1)
	for _ = 1, 3 do client:settle() end
	equal(asked.clicks, 1, "once")
	-- The player said no, or the summoner went away.
	asked = client:question("CONFIRM_SUMMON")
	client:event("CONFIRM_SUMMON", 0, false)
	client:event("CANCEL_SUMMON")
	for _ = 1, 3 do client:settle() end
	equal(asked.clicks, 0)
	equal(client.errors[1], nil)
end)

test("a resurrection is accepted from the group, and not in a fight", function()
	local client, T, env = start({ ["auto.revive"] = true })
	local group, fighting = {}, true
	env.UnitInParty = function(name) return group[name] or false end
	env.UnitInRaid = function() return nil end
	env.UnitAffectingCombat = function() return fighting end
	local asked = client:question("RESURRECT_NO_TIMER")
	client:event("RESURRECT_REQUEST", "Kess")
	client:settle()
	equal(asked.clicks, 0, "a stranger")
	group.Kess = true
	client:event("RESURRECT_REQUEST", "Kess")
	client:settle()
	equal(asked.clicks, 0, "in a fight")
	fighting = Fake.hide(false)
	client:settle()
	equal(asked.clicks, 0, "hidden")
	fighting = false
	client:settle()
	equal(asked.clicks, 1)
	asked = client:question("RESURRECT")
	client:event("RESURRECT_REQUEST", "Kess")
	client:settle()
	equal(asked.clicks, 0, "with sickness")
	asked = client:question("RESURRECT_NO_SICKNESS")
	T.Settings.Set("auto.revive", false)
	client:event("RESURRECT_REQUEST", "Kess")
	client:settle()
	equal(asked.clicks, 0)
	equal(client.errors[1], nil)
end)

local STORMWIND, WESTFALL, DUSKWOOD = "Stormwind, Elwynn", "Sentinel Hill, Westfall", "Darkshire, Duskwood"

local function atMaster(client)
	client.places = { { STORMWIND, "CURRENT" }, { WESTFALL, "REACHABLE" }, { DUSKWOOD, "REACHABLE" } }
	client:event("TAXIMAP_OPENED", 0)
end

local function fly(client, seconds)
	client.flying = true
	for _ = 1, seconds * 4 do client:update(0.25) end
end

local function land(client)
	client.flying = false
	for _ = 1, 3 do client:update(0.5) end
end

test("a flight is measured the first time and counted down the second", function()
	local client, T, env = start()
	local card = env.TonalUIFlight
	atMaster(client)
	equal(card:IsShown(), false)
	env.TakeTaxiNode(2)
	client:update(0.5)
	equal(card:IsShown(), false, "not in the air yet")
	fly(client, 90)
	equal(card:IsShown(), true)
	equal(card.title:GetText(), "Sentinel Hill")
	equal(card.bar:IsShown(), false)
	assert(card.note:GetText():find("In the air for 1:"), card.note:GetText())
	land(client)
	equal(card:IsShown(), false)
	near(T.Settings.Flights()[STORMWIND .. " > " .. WESTFALL], 90, 1)
	atMaster(client)
	env.TakeTaxiNode(2)
	fly(client, 30)
	equal(card.bar:IsShown(), true)
	assert(card.note:GetText():find("Landing in 1:0"), card.note:GetText())
	-- The game may say for a moment that nobody flies, at a stop on the way.
	client.flying = false
	client:update(0.5)
	equal(card:IsShown(), true)
	fly(client, 65)
	equal(card.note:GetText(), "Landing soon")
	land(client)
	near(T.Settings.Flights()[STORMWIND .. " > " .. WESTFALL], 95, 1, "measured again")
	equal(client.errors[1], nil)
end)

test("a flight that ends early or never begins teaches nothing", function()
	local client, T, env = start()
	atMaster(client)
	env.TakeTaxiNode(3)
	fly(client, 30)
	env.TaxiRequestEarlyLanding()
	fly(client, 2)
	equal(env.TonalUIFlight.note:GetText(), "Landing early")
	land(client)
	equal(next(T.Settings.Flights()), nil)
	atMaster(client)
	env.TakeTaxiNode(3)
	for _ = 1, 30 do client:update(0.5) end
	client.flying = true
	client:update(0.5)
	client:update(0.5)
	equal(env.TonalUIFlight:IsShown(), false, "too poor for it, and later in the air by other means")
	env.TakeTaxiNode(1)
	client:update(0.5)
	equal(env.TonalUIFlight:IsShown(), false, "where the player already is")
	equal(client.errors[1], nil)
end)

test("the maps tell the time of a known flight, and broken data is ignored", function()
	local client, T, env = start()
	local lines = {}
	T.Shell.Pair = function(_, left, right) lines[#lines + 1] = left .. " " .. right end
	env.GameTooltip:Show()
	atMaster(client)
	local button = { GetID = function() return 2 end }
	env.TaxiNodeOnButtonEnter(button)
	equal(#lines, 0)
	T.Settings.Flights()[STORMWIND .. " > " .. WESTFALL] = "soon"
	env.TaxiNodeOnButtonEnter(button)
	equal(#lines, 0)
	T.Settings.Flights()[STORMWIND .. " > " .. WESTFALL] = 125
	env.TaxiNodeOnButtonEnter(button)
	equal(lines[1], "Flight time 2:05")
	equal(client.errors[1], nil)
end)

test("the flight card can be turned off", function()
	local client, _, env = start({ ["flight.on"] = false })
	atMaster(client)
	env.TakeTaxiNode(2)
	fly(client, 5)
	equal(rawget(env, "TonalUIFlight"), nil)
	equal(client.errors[1], nil)
end)
