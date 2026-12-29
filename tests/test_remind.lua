-- What the player lacks (Shell/Reminders.lua) and old ranks on the bars (Bars/Ranks.lua).
local Fake = require("fake")

-- thott.bot, build 1.60.1.71619.
local NAMES = {
	[168] = "Frost Armor", [7302] = "Ice Armor", [6117] = "Mage Armor", [324] = "Lightning Shield", [408510] = "Water Shield",
	[8232] = "Windfury Weapon", [8017] = "Rockbiter Weapon", [883] = "Call Pet", [982] = "Revive Pet", [688] = "Summon Imp",
	[697] = "Summon Voidwalker", [712] = "Summon Succubus", [18789] = "Burning Shadow", [18790] = "Fel Stamina", [18791] = "Touch of Fire", [18792] = "Fel Energy",
	[13165] = "Aspect of the Hawk", [13163] = "Aspect of the Monkey", [13161] = "Aspect of the Beast", [5118] = "Aspect of the Cheetah",
	[13159] = "Aspect of the Pack", [20043] = "Aspect of the Wild", [1299346] = "Trueshot Aura", [1229741] = "Camp Benefits",
	[687] = "Demon Skin", [706] = "Demon Armor", [2054] = "Heal", [2055] = "Heal", [2061] = "Flash Heal", [415370] = "Lone Wolf",
}

local function start(class, known, options)
	options = options or {}
	options.class = class
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	for id, name in pairs(NAMES) do client.spells[id] = name end
	for _, id in ipairs(known or {}) do client.known[id] = true end
	client.weapons, client.carries = options.weapons or {}, options.carries or {}
	client.units.player.auras = {}
	client.units.pet = options.pet
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	for _ = 1, 10 do client:update(0.5) end
	return T, client
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function wait(client, seconds) for _ = 1, math.ceil((seconds or 1) / 0.5) do client:update(0.5) end end
-- What the row offers, in order: the name of a spell or the ID of an item.
local function offers(T)
	local list = {}
	for _, button in ipairs(T.Shell.Reminders.buttons) do
		if button:IsVisible() then list[#list + 1] = button:GetAttribute("spell") or button:GetAttribute("item") end
	end
	return table.concat(list, ", ")
end
local function buff(id) return { spell = id, icon = { 1, 1, 1 } } end

test("a mage without buffs is offered the best armor and the buff, and a buff that comes takes its icon away", function()
	local T, client = start("MAGE", { 168, 7302, 1459 })
	equal(offers(T), "Ice Armor, Arcane Intellect")
	local button = T.Shell.Reminders.buttons[1]
	equal(button:GetAttribute("type1"), "spell"); equal(button:GetAttribute("unit"), "player", "or a friendly target gets it")
	client.units.player.auras = { buff(168) }
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "Arcane Intellect", "any armor is enough")
	client.units.player.auras = { buff(168), buff(1229741) }
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "", "a camp may exclude it")
	equal(T.Shell.Reminders.card:IsVisible(), false)
	noErrors(client)
end)

test("what the player cast last among several is offered next time", function()
	local T, client = start("MAGE", { 168, 7302, 6117 })
	equal(offers(T), "Mage Armor")
	-- What is cast may be for someone else, so only what is on the player counts.
	client:event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 168)
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "Mage Armor")
	client.units.player.auras = { buff(7302) }
	client:event("UNIT_AURA", "player")
	wait(client)
	client.units.player.auras = {}
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "Ice Armor")
	noErrors(client)
end)

test("in a fight the row is gone, nothing is changed, and afterwards it is right again", function()
	local T, client = start("MAGE", { 168 })
	client.combat, client.secretAuras = true, true
	client:event("PLAYER_REGEN_DISABLED")
	client:drive()
	equal(offers(T), "")
	client.units.player.auras = { buff(168) }
	client:event("UNIT_AURA", "player")
	client:event("SPELLS_CHANGED")
	wait(client)
	client.combat, client.secretAuras = false, false
	client:event("PLAYER_REGEN_ENABLED")
	client:drive()
	wait(client)
	equal(offers(T), "")
	client.riding = true
	client.units.player.auras = {}
	client:event("UNIT_AURA", "player")
	client:drive()
	wait(client)
	equal(offers(T), "", "on a mount")
	client.riding = false
	client:drive()
	equal(offers(T), "Frost Armor")
	noErrors(client)
end)

test("a fight that begins just before the look changes nothing", function()
	local T, client = start("MAGE", { 168 })
	client:event("UNIT_AURA", "player")
	client.combat = true
	wait(client)
	noErrors(client)
end)

test("a buff the game hides is not missing", function()
	local T, client = start("MAGE", { 168 })
	client.secretSpells[7302] = true
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "")
	client.secretSpells[7302] = nil
	client.secretAuras = true
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "")
	noErrors(client)
end)

test("a rogue gets the best poison for each hand, on that hand", function()
	local T, client = start("ROGUE", nil, { weapons = { [16] = { 900, 15 }, [17] = { 901, 15 } }, carries = { [6947] = 5, [6949] = 3, [2892] = 2 } })
	equal(offers(T), "item:6949, item:2892")
	local main, off = T.Shell.Reminders.buttons[1], T.Shell.Reminders.buttons[2]
	equal(main:GetAttribute("type1"), "item"); equal(main:GetAttribute("target-slot"), 16); equal(off:GetAttribute("target-slot"), 17)
	client.enchants[0] = { 3 }
	client:event("WEAPON_ENCHANT_CHANGED")
	wait(client)
	equal(offers(T), "item:2892")
	-- A stone alone is no poison.
	client.enchants[0], client.enchants[1] = { 2 }, { 3 }
	client:event("WEAPON_ENCHANT_CHANGED")
	wait(client)
	equal(offers(T), "item:6949")
	client.weapons = { [16] = { 902, 20 } }
	client:event("UNIT_INVENTORY_CHANGED", "player")
	wait(client)
	equal(offers(T), "", "a fishing pole")
	client.weapons, client.enchants, client.needs = { [16] = { 900, 15 } }, {}, { [6949] = 99 }
	client:event("UNIT_INVENTORY_CHANGED", "player")
	wait(client)
	equal(offers(T), "item:6947", "the better one needs a higher level")
	noErrors(client)
end)

test("a shaman is offered the imbue, and what a button held before is gone", function()
	local T, client = start("SHAMAN", { 324, 8232, 8017 }, { weapons = { [16] = { 900, 4 } } })
	equal(offers(T), "Lightning Shield, Windfury Weapon")
	client.units.player.auras = { buff(408510) }
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "Windfury Weapon")
	equal(T.Shell.Reminders.buttons[1]:GetAttribute("unit"), nil)
	noErrors(client)
end)

test("stones and oils only in dungeons and raids, and the right kind of stone", function()
	local T, client = start("WARRIOR", nil, { weapons = { [16] = { 900, 4 } }, carries = { [12404] = 4, [12643] = 4 } })
	equal(offers(T), "")
	client.place = "party"
	client:event("PLAYER_ENTERING_WORLD")
	wait(client)
	equal(offers(T), "item:12643", "a mace")
	client.weapons[16] = { 901, 7 }
	client:event("UNIT_INVENTORY_CHANGED", "player")
	wait(client)
	equal(offers(T), "item:12404", "a sword")
	noErrors(client)
end)

-- The button for a fight without a pet: what it casts, or nothing.
local function alarm(T)
	return T.Shell.Reminders.alarm:IsVisible() and T.Shell.Reminders.caller:GetAttribute("spell") or ""
end
local function fight(client, on)
	client.combat = on
	client:event(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
	client:drive()
	wait(client)
end

test("a hunter without a pet is reminded only in a fight, and not with Lone Wolf", function()
	local pet = { name = "Ashpaw", class = "WARRIOR", level = 60, health = 80, most = 100, power = 1, mostPower = 100, kind = "FOCUS", reaction = 5 }
	local T, client = start("HUNTER", { 883, 982 }, { pet = pet })
	equal(offers(T), "")
	client.units.pet = nil
	client:event("UNIT_PET", "player")
	wait(client, 5)
	equal(offers(T), "", "maybe they want none")
	equal(alarm(T), "")
	fight(client, true)
	equal(alarm(T), "Call Pet")
	equal(offers(T), "")
	client.units.pet = pet
	client:drive()
	equal(alarm(T), "", "it is there")
	client.units.pet = nil
	client.riding = true
	client:drive()
	equal(alarm(T), "", "on a mount")
	client.riding = false
	fight(client, false)
	equal(alarm(T), "")
	client.units.pet = pet
	pet.dead = true
	client:event("UNIT_PET", "player")
	wait(client)
	equal(offers(T), "Revive Pet")
	-- The body goes, and calling would not help.
	client.units.pet = nil
	client:event("UNIT_PET", "player")
	wait(client, 5)
	equal(offers(T), "Revive Pet")
	fight(client, true)
	equal(alarm(T), "Revive Pet")
	fight(client, false)
	client.known[415370] = true
	client:event("SPELLS_CHANGED")
	wait(client)
	equal(offers(T), "")
	fight(client, true)
	equal(alarm(T), "", "Lone Wolf")
	fight(client, false)
	client.known[415370] = nil
	T.Settings.Set("remind.on", false)
	wait(client)
	fight(client, true)
	equal(alarm(T), "", "switched off")
	noErrors(client)
end)

test("after a ride the pet has time to come back, and one that died in a fight is revived", function()
	local pet = { name = "Ashpaw", class = "WARRIOR", level = 60, health = 80, most = 100, power = 1, mostPower = 100, kind = "FOCUS", reaction = 5 }
	local T, client = start("HUNTER", { 883, 982 }, { pet = pet })
	client.riding = true
	client.units.pet = nil
	client:event("UNIT_PET", "player")
	client:drive()
	wait(client, 10)
	client.riding = false
	client:drive()
	client:event("UNIT_AURA", "player")
	equal(offers(T), "")
	wait(client, 1)
	equal(offers(T), "", "just off the mount")
	client.units.pet = pet
	client:event("UNIT_PET", "player")
	wait(client)
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	client:drive()
	pet.dead = true
	client:event("UNIT_FLAGS", "pet")
	client.units.pet = nil
	client:event("UNIT_PET", "player")
	wait(client, 5)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:drive()
	wait(client, 5)
	equal(offers(T), "Revive Pet")
	noErrors(client)
end)

test("what the player summoned last is offered, and an item not loaded yet waits", function()
	local T, client = start("WARLOCK", { 688, 697 })
	client:event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 688)
	client:event("BAG_UPDATE_DELAYED")
	wait(client)
	equal(offers(T), "Summon Imp")
	client.weapons, client.carries, client.unloaded = { [16] = { 900, 15 } }, { [13603] = 1 }, true
	client:event("BAG_UPDATE_DELAYED")
	wait(client)
	equal(offers(T), "Summon Imp")
	client.unloaded = false
	client:event("GET_ITEM_INFO_RECEIVED", 13603, true)
	wait(client)
	equal(offers(T), "item:13603, Summon Imp")
	noErrors(client)
end)

test("a warlock without shards is offered the imp, and nothing after a sacrifice", function()
	local T, client = start("WARLOCK", { 688, 697 })
	equal(offers(T), "Summon Voidwalker")
	client.broke["Summon Voidwalker"] = true
	client:event("BAG_UPDATE_DELAYED")
	wait(client)
	equal(offers(T), "Summon Imp")
	client.units.player.auras = { buff(18789) }
	client:event("UNIT_AURA", "player")
	wait(client)
	equal(offers(T), "")
	noErrors(client)
end)

test("the options switch the row and its parts, also in a fight", function()
	local T, client = start("MAGE", { 168 }, { set = { ["remind.buffs"] = false } })
	equal(offers(T), "")
	T.Settings.Set("remind.buffs", true)
	wait(client)
	equal(offers(T), "Frost Armor")
	client.combat = true
	T.Settings.Set("remind.on", false)
	wait(client)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:drive()
	wait(client)
	equal(offers(T), "")
	equal(T.HUD.IsUsed(T.Shell.Reminders.row.mover), false)
	noErrors(client)
end)

test("the card is as wide as its icons and stands in the middle", function()
	local T, client = start("MAGE", { 168, 1459 })
	local r = T.Shell.Reminders
	local l, b, right, t = r.card:rect()
	local x, y = r.buttons[1]:rect()
	local _, _, xx, yy = r.buttons[2]:rect()
	local pad = T.dp(4)
	near(x - l, pad, 0.6); near(right - xx, pad, 0.6); near(y - b, pad, 0.6); near(t - yy, pad, 0.6)
	near((l + right) / 2, client.width / 2, 1)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Old ranks
-- ---------------------------------------------------------------------------

local function sign(T, bar, i)
	for _, child in ipairs(T.Bars.List[bar].buttons[i].children) do
		if child.disc then return child:IsVisible() end
	end
	return false
end

test("a spell with a higher known rank gets a sign, unless that one is on the bars", function()
	local T, client = start("PRIEST", nil, { actions = { [1] = { icon = 1, spell = 2054 }, [2] = { icon = 1, spell = 2061 } } })
	equal(sign(T, 1, 1), false)
	client.knownRanks = { { 2054, true }, { 2055 }, { 2061 } }
	client:event("SPELLS_CHANGED")
	client:settle()
	equal(sign(T, 1, 1), true)
	equal(sign(T, 1, 2), false)
	-- In a fight too: nothing of it is protected.
	client.combat = true
	client.actions[61] = { icon = 1, spell = 2055 }
	client:event("ACTIONBAR_SLOT_CHANGED", 61)
	client:settle()
	equal(sign(T, 1, 1), false, "kept on purpose")
	client.combat = false
	client.actions[61] = nil
	-- On the second page of bar 1, or in a form, it is on the bars too.
	client.actions[13] = { icon = 1, spell = 2055 }
	client:event("ACTIONBAR_SLOT_CHANGED", 61)
	client:settle()
	equal(sign(T, 1, 1), false, "on another page")
	client.actions[13] = nil
	client:event("SPELLS_CHANGED")
	client:settle()
	equal(sign(T, 1, 1), true)
	T.Settings.Set("bars.ranks", false)
	client:settle()
	equal(sign(T, 1, 1), false)
	noErrors(client)
end)
