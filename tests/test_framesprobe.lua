-- The throwaway page for the unit frames (Dev/FramesProbe.lua).
local Fake = require("fake")

local BOLT, SHIELD = 19702, 17
local function aura(changes)
	local a = { name = "Impending Doom", spellId = BOLT, auraInstanceID = 1, isBossAura = true, isTankRoleAura = false, isHealerRoleAura = false, isDPSRoleAura = false, isFromPlayerOrPlayerPet = false }
	for k, v in pairs(changes or {}) do a[k] = v end
	return a
end

-- What the page asks of the game that the stand-in client does not have.
local function start(set)
	local client = Fake.new({ saved = { version = 1, profiles = { Default = set or {} } } })
	local env = client.env
	client.told, client.place = {}, "party"
	env.GetInstanceInfo = function() return "Somewhere", client.place end
	env.UnitIsGhost = env.UnitIsGhost or function() return false end
	rawset(env.Enum, "SecrecyLevel", { NeverSecret = 0, AlwaysSecret = 1, ContextuallySecret = 2 })
	env.C_Secrets.GetSpellAuraSecrecy = function(id) return id == 6788 and 0 or 2 end
	env.C_UnitAuras.GetUnitAuras = function(unit, filter)
		if client.deaf then error("no access") end
		return client.told[unit .. filter] or {}
	end
	env.C_UnitAuras.IsAuraFilteredOutByInstanceID = function(_, id, filter) return not (id == 2 and filter:find("COMBAT")) end
	env.ChatFontSmall = {}
	local make = env.CreateFrame
	env.CreateFrame = function(kind, ...)
		local w = make(kind, ...)
		if kind == "EditBox" then function w:SetFontObject() end end
		return w
	end
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return client, T, env
end
local function open(client, env)
	env.SlashCmdList.TONALUI("frames")
	client:update(0.6) client:update(0.6)
	return env.TonalUIFramesProbe
end
local function seen(client, question)
	local list = {}
	for line in pairs(client.env.TonalUIDB.framesProbe[question]) do list[#list + 1] = line end
	table.sort(list)
	return table.concat(list, "\n")
end
local function has(text, part) assert(text:find(part, 1, true), ("%q is not in\n%s"):format(part, text)) end

test("the page is not there and listens to nothing until it is opened", function()
	local client, T, env = start()
	equal(env.TonalUIFramesProbe, nil)
	equal(env.TonalUIDB.framesProbe, nil)
	local page = open(client, env)
	equal(page:IsShown(), true)
	env.SlashCmdList.TONALUI("frames")
	equal(page:IsShown(), false)
	local before = seen(client, 2)
	client.units.player.dead = true
	client:event("UNIT_FLAGS", "player")
	equal(seen(client, 2), before, "it stopped listening")
	equal(client.errors[1], nil)
end)

test("in a fight it neither opens nor closes", function()
	local client, T, env = start()
	client.combat = true
	equal(open(client, env), nil)
	client.combat = false
	local page = open(client, env)
	client.combat = true
	env.SlashCmdList.TONALUI("frames")
	equal(page:IsShown(), true)
	equal(client.errors[1], nil)
end)

test("left on, it comes back after a reload", function()
	local client, _, env = start({ ["dev.frames"] = true })
	equal(env.TonalUIFramesProbe:IsShown(), true)
	equal(client.errors[1], nil)
end)

test("it notes the marks on debuffs and buffs, and what is hidden only as hidden", function()
	local client, _, env = start()
	open(client, env)
	client.told.playerHARMFUL = { aura(), aura({ name = "Weakened", spellId = 5, isFromPlayerOrPlayerPet = true }) }
	client.told.playerHELPFUL = { aura({ name = "Power Word: Shield", spellId = SHIELD, auraInstanceID = 2 }) }
	for _ = 1, 3 do client:event("UNIT_AURA", "player") client:update(0.6) end
	has(seen(client, 1), "Impending Doom 19702: isBossAura true, tank false")
	equal(seen(client, 1):find("Weakened"), nil, "a debuff of a player")
	has(seen(client, 5), "Power Word: Shield 17: RAID_IN_COMBAT yes, RAID no, BIG_DEFENSIVE no")
	client.combat = true
	client.told.playerHARMFUL = { aura({ name = Fake.hide("Doom"), spellId = Fake.hide(BOLT), isBossAura = Fake.hide(true), isFromPlayerOrPlayerPet = Fake.hide(false) }) }
	client:event("UNIT_AURA", "player") client:update(0.6)
	has(seen(client, 1), "an aura with a hidden spell: isBossAura hidden (party, in a fight)")
	client.deaf = true
	client:event("UNIT_AURA", "player") client:update(0.6)
	has(seen(client, 1), "the game does not tell the auras")
	equal(client.errors[1], nil)
end)

test("it notes what the game says of a member that feigns death", function()
	local client, _, env = start()
	client:join("party", { { name = "Rell", class = "HUNTER", level = 60, health = 500, most = 1000, power = 0, mostPower = 100, kind = "MANA", reaction = 5, player = true } })
	open(client, env)
	equal(seen(client, 2), "")
	client.units.party1.feigning = true
	client:event("UNIT_FLAGS", "party1")
	has(seen(client, 2), "UnitIsDead false, UnitIsFeignDeath true")
	equal(seen(client, 2):find("Rell"), nil, "no names")
	equal(client.errors[1], nil)
end)

test("it notes how much the game hides", function()
	local client, _, env = start()
	open(client, env)
	has(seen(client, 3), "Weakened Soul 6788: NeverSecret, hidden now: false (party, no fight)")
	client.secretAuras, client.combat = true, true
	client:event("PLAYER_REGEN_DISABLED")
	has(seen(client, 3), "Weakened Soul 6788: NeverSecret, hidden now: true (party, in a fight)")
	-- One line for all watched buffs that get the same answer, or they would fill the list.
	local _, lines = seen(client, 3):gsub("[^\n]+", "")
	equal(lines, 4)
	has(seen(client, 3), "Watched buffs 17, 592,")
	equal(client.errors[1], nil)
end)

test("it notes whether the id of who interrupted gives a name, and never the name", function()
	local client, _, env = start()
	open(client, env)
	local function stop(by, event) client:event(event or "UNIT_SPELLCAST_INTERRUPTED", "target", "x", 1, by, 1) end
	stop(nil, "UNIT_SPELLCAST_CHANNEL_STOP")
	equal(seen(client, 4), "", "a channel that ended by itself")
	stop(nil)
	has(seen(client, 4), "target, INTERRUPTED: no id (party, no fight)")
	stop("guid", "UNIT_SPELLCAST_CHANNEL_STOP")
	has(seen(client, 4), "target, CHANNEL_STOP: id readable, name readable")
	stop("guid")
	has(seen(client, 4), "id readable, name readable")
	stop(Fake.hide("guid"))
	has(seen(client, 4), "id hidden, name hidden, read it above")
	stop(Fake.hide("stranger"))
	client.refuseIds = true
	stop(Fake.hide("guid"))
	has(seen(client, 4), "id hidden, name refused")
	equal(seen(client, 4):find("Seriane"), nil)
	equal(client.errors[1], nil)
end)

test("it answers also when the game hides whom an event is about", function()
	local client, _, env = start()
	client:join("party", { { name = "Rell", class = "HUNTER", level = 60, health = 500, most = 1000, power = 0, mostPower = 100, kind = "MANA", reaction = 5, player = true } })
	local page = open(client, env)
	-- Only the page: the rest of the client is not the question here.
	for event, frames in pairs(client.events) do
		for frame in pairs(frames) do if not frame.probes then frames[frame] = nil end end
	end
	client.hideUnits = true
	client.told.party1HARMFUL = { aura() }
	client.units.party1.feigning = true
	client:event("UNIT_AURA", "party1") client:update(0.6)
	client:event("UNIT_FLAGS", "party1")
	client:event("UNIT_SPELLCAST_INTERRUPTED", "boss2", "x", 1, "guid", 1)
	has(seen(client, 1), "Impending Doom")
	has(seen(client, 2), "UnitIsFeignDeath true")
	has(seen(client, 4), "boss2, INTERRUPTED: id readable")
	equal(client.errors[1], nil)
end)

test("buffs nobody asked about take no place, and a full list says so", function()
	local client, _, env = start()
	open(client, env)
	client.told.playerHELPFUL = { aura({ name = "Well Fed", spellId = 5 }) }
	client.told.playerHARMFUL = {}
	for i = 1, 80 do client.told.playerHARMFUL[i] = aura({ name = "Doom " .. i, spellId = 1000 + i }) end
	client:event("UNIT_AURA", "player") client:update(0.6)
	equal(seen(client, 5), "")
	has(seen(client, 1), "the list is full")
	equal(client.errors[1], nil)
end)

test("it notes what your spells cost when they are sent and when they are done", function()
	local client, _, env = start()
	open(client, env)
	client.costs[116] = { { type = 0, cost = 0 } }
	client:spell(116, function() client.costs[116] = { { type = 0, cost = 25 } } end)
	has(seen(client, 6), "spell 116: mana 0 when sent, 25 when done")
	client:spell(5)
	has(seen(client, 6), "spell 5: mana none when sent, none when done")
	equal(client.errors[1], nil)
end)
