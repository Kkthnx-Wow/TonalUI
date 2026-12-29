-- The signs on party and raid cards that tell more than health: buffs a healer watches, missing buffs, roles,
-- summons, and who is away or feigns death. HUD/Auras.lua, HUD/Missing.lua, HUD/States.lua, HUD/Values.lua.
local Fake = require("fake")

local function start(set, options)
	options = options or {}
	options.saved = { version = 1, profiles = { Default = set or {} } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	return T, client
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end

local KINDS = { WARRIOR = "RAGE", ROGUE = "ENERGY" }
local function member(name, changes)
	local u = { name = name, surname = "Vale", class = "WARRIOR", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 5, player = true }
	for k, v in pairs(changes or {}) do u[k] = v end
	u.kind = u.kind or KINDS[u.class] or "MANA"
	return u
end
local function buff(id, r) return { spell = id, icon = { r or 0.5, 0.5, 0.5 } } end
local function curse() return { harmful = true, removable = true, icon = { 1, 0, 0 }, school = { 0.2, 0.6, 1 } } end
local function card(T, kind, n) return T.HUD[kind == "party" and "PartyCards" or "RaidCards"].headers[1]:GetAttribute("child" .. n) end
local function fight(client, on)
	client.combat, client.secretAuras = on, on
	client:event(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local function apart(a, b, words)
	local al, ab, ar, at = a:rect()
	local bl, bb, br, bt = b:rect()
	assert(ar <= bl or br <= al or at <= bb or bt <= ab, words)
end
local BOTH = { "party", "raid" }

-- ---------------------------------------------------------------------------
-- Watched buffs
-- ---------------------------------------------------------------------------

-- thott.bot, build 1.60.1.71619 with the hotfixes of 2026-12-24: "spell:ID" leads to the ability of that name, and
-- there are as many IDs as it has ranks there. An ID that is no spell (10902) leads nowhere.
local PROVEN = {
	["Power Word: Shield"] = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 },
	["Fear Ward"] = { 6346 },
	["Innervate"] = { 29166 },
}

test("every watched ID belongs to its spell, and no rank is left out", function()
	local T = start(nil, { class = "PRIEST" })
	local left = {}
	for _, watched in pairs(T.HUD.Watched) do
		for id in pairs(watched) do
			equal(left[id], nil, id .. " twice")
			left[id] = true
		end
	end
	for name, ids in pairs(PROVEN) do
		for _, id in ipairs(ids) do
			assert(left[id], name .. " " .. id)
			left[id] = nil
		end
	end
	equal(next(left), nil, "an ID without proof")
	equal(T.HUD.Watched.shield[6346], nil)
end)

test("a shield, a ward and an innervate stand at the lower left, in a fight too, whoever cast them", function()
	for _, kind in ipairs(BOTH) do
		local T, client = start(nil, { class = "DRUID" })
		fight(client, true)
		local shielded = buff(10901, 0.9)
		client:join(kind, { member("A", { auras = { buff(21562), shielded } }), member("B", { auras = { buff(29166, 0.3) } }), member("C", { auras = { buff(6346), buff(17) } }), member("D", { auras = { buff(1126) } }) })
		client:settle()
		local function seen(n) local s = card(T, kind, n).help.slots; return s.shield:IsShown(), s.ward:IsShown() end
		local function is(n, shield, ward) local a, b = seen(n); equal(a, shield, kind .. n); equal(b, ward, kind .. n) end
		is(1, true, false); is(2, false, true); is(3, true, true); is(4, false, false)
		equal(card(T, kind, 1).help.slots.shield.icon.painted, shielded.icon)
		local one = card(T, kind, 3)
		local shield, ward = one.help.slots.shield, one.help.slots.ward
		apart(shield, ward, "on each other")
		assert(shield:rect() >= one:rect(), "leaves the card")
		-- A hand of the mouse on them would take the card away from macros.
		equal(shield.motion, false)
		noErrors(client)
	end
end)

test("only healers get buttons for watched buffs, and the option turns them off", function()
	local T, client = start(nil, { class = "MAGE" })
	client:join("raid", { member("A", { auras = { buff(17) } }) })
	equal(card(T, "raid", 1).help.slots.shield, nil)
	noErrors(client)
	T, client = start(nil, { class = "PALADIN" })
	client:join("raid", { member("A", { auras = { buff(17) } }) })
	client:settle()
	equal(card(T, "raid", 1).help.slots.shield:IsShown(), true)
	T.Settings.Set("group.watch", false)
	client:settle()
	equal(card(T, "raid", 1).help.slots.shield:IsShown(), false)
	noErrors(client)
end)

test("your own shield is not shown a second time among your heals over time", function()
	local T, client = start(nil, { class = "PRIEST" })
	local mine = buff(10901)
	mine.hot = true
	client:join("raid", { member("A", { auras = { mine, { hot = true, icon = { 0, 1, 0 } } } }) })
	client:settle()
	local function hots()
		local n = 0
		for _, b in ipairs(card(T, "raid", 1).help.groups[1].buttons) do if b:IsShown() then n = n + 1 end end
		return n
	end
	equal(hots(), 1)
	-- Without the watched buffs it stays where it was.
	T.Settings.Set("group.watch", false)
	client:settle()
	equal(hots(), 2)
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Missing buffs
-- ---------------------------------------------------------------------------

local function lacks(T, kind, n)
	local sign = card(T, kind, n).missing
	return sign and sign:IsVisible() and sign:GetAlpha() > 0 and sign.icon.texture or nil
end

test("a member without your buff shows it, any rank and the one for the group count", function()
	for _, kind in ipairs(BOTH) do
		local T, client = start(nil, { class = "PRIEST" })
		client.known = { [1243] = true, [14752] = true }
		client.spells[10938], client.spells[27841] = "Power Word: Fortitude", "Divine Spirit"
		client:event("SPELLS_CHANGED")
		client:join(kind, {
			member("A"),
			member("B", { auras = { buff(10938) } }),
			member("C", { class = "MAGE", auras = { buff(21562) } }),
			member("D", { class = "MAGE", auras = { buff(21562), buff(27841) } }),
		})
		client:settle()
		equal(lacks(T, kind, 1), "Spell1243", kind)
		-- A warrior has no use for spirit.
		equal(lacks(T, kind, 2), nil)
		equal(lacks(T, kind, 3), "Spell14752")
		equal(lacks(T, kind, 4), nil)
		-- It comes and goes with the buff.
		client.units[kind .. 1].auras = { buff(1243) }
		client:event("UNIT_AURA", kind .. 1)
		client:settle()
		equal(lacks(T, kind, 1), nil)
		client.units[kind .. 4].auras = {}
		client:event("UNIT_AURA", kind .. 4)
		client:settle()
		equal(lacks(T, kind, 4), "Spell1243")
		noErrors(client)
	end
end)

test("what cannot be read or used is not missing", function()
	local T, client = start(nil, { class = "MAGE" })
	client.known = { [1459] = true }
	client:event("SPELLS_CHANGED")
	local function shows(changes)
		client:join("raid", { member("A", { class = "PRIEST" }), member("B", changes) })
		client:settle()
		equal(lacks(T, "raid", 1) ~= nil, not client.secretAuras and not next(client.secretSpells), "the first one")
		return lacks(T, "raid", 2) ~= nil
	end
	equal(shows({ class = "DRUID" }), true)
	equal(shows({ class = "DRUID", dead = true }), false, "dead")
	equal(shows({ class = "DRUID", ghost = true }), false, "ghost")
	equal(shows({ class = "DRUID", offline = true }), false, "offline")
	equal(shows({ class = "DRUID", unseen = true }), false, "out of sight")
	equal(shows({ class = "ROGUE" }), false, "no mana")
	equal(shows({ class = "DRUID", hidden = true }), false, "class unknown")
	client.secretAuras = true
	equal(shows({ class = "DRUID" }), false, "auras hidden")
	-- One of the two answers of the game is enough.
	local ask = client.env.C_Secrets.ShouldSpellAuraBeSecret
	client.env.C_Secrets.ShouldSpellAuraBeSecret = function() return false end
	equal(shows({ class = "DRUID" }), false, "auras hidden in general")
	client.env.C_Secrets.ShouldSpellAuraBeSecret = ask
	client.secretAuras = false
	client.secretSpells[23028] = true
	equal(shows({ class = "DRUID" }), false, "one of its names hidden")
	noErrors(client)
end)

-- Some benefits of a camp exclude these buffs, and the aura does not say which it holds.
test("who has the benefits of a camp lacks nothing", function()
	local T, client = start(nil, { class = "PRIEST" })
	client.known, client.spells[1229741] = { [1243] = true }, "Camp Benefits"
	client:event("SPELLS_CHANGED")
	client:join("raid", { member("A", { auras = { buff(1229741) } }), member("B") })
	client:settle()
	equal(lacks(T, "raid", 1), nil)
	equal(lacks(T, "raid", 2), "Spell1243")
	client.units.raid1.auras = {}
	client:event("UNIT_AURA", "raid1")
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1243", "the benefits ended")
	noErrors(client)
end)

test("who comes into sight is asked about, who leaves it is not, and range alone asks nothing", function()
	local T, client = start(nil, { class = "PRIEST" })
	client.known = { [1243] = true }
	client:event("SPELLS_CHANGED")
	client:join("raid", { member("A", { unseen = true }), member("B") })
	client:settle()
	equal(lacks(T, "raid", 1), nil)
	local function move(unseen)
		client.asked, client.units.raid1.unseen = 0, unseen
		client:event("UNIT_IN_RANGE_UPDATE", "raid1", Fake.hide(true))
		client:settle()
		return lacks(T, "raid", 1)
	end
	equal(move(nil), "Spell1243", "comes")
	equal(client.asked, 2, "only that one")
	for _ = 1, 20 do move(nil) end
	equal(client.asked, 0, "only range changed")
	equal(move(true), nil, "leaves")
	fight(client, true)
	equal(move(nil), nil, "in a fight")
	equal(client.asked, 0, "in a fight")
	fight(client, false)
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1243", "after it")
	noErrors(client)
end)

test("the name of a party card ends before the sign for a missing buff, and gets its room back", function()
	for _, face in ipairs({ true, false }) do
		local T, client = start({ ["group.portrait"] = face }, { class = "PRIEST" })
		client.known = { [1243] = true }
		client:event("SPELLS_CHANGED")
		client:join("party", { member("Bramblefoot") })
		client:settle()
		local one = card(T, "party", 1)
		local function ends() return (select(3, one.nameText:rect())) end
		equal(lacks(T, "party", 1), "Spell1243")
		near(ends(), (one.missing:rect()) - T.dp(4), 0.01)
		T.Settings.Set("size.scale", 1.2)
		client:settle()
		near(ends(), (one.missing:rect()) - T.dp(4), 0.01, "at another size")
		fight(client, true)
		near(ends(), (one.healthText:rect()) - T.dp(8), 0.01)
		noErrors(client)
	end
end)

test("the name of a raid card ends before the sign too, at the same height", function()
	local T, client = start(nil, { class = "PRIEST" })
	client.known = { [1243] = true }
	client:event("SPELLS_CHANGED")
	client:join("raid", { member("Bramblefoot") })
	client:settle()
	local one = card(T, "raid", 1)
	local _, low, right = one.nameText:rect()
	near(right, (one.missing:rect()) - T.dp(4), 1.01)
	fight(client, true)
	local _, low2, right2 = one.nameText:rect()
	near(low2, low, 0.01)
	near(right2, select(3, one:rect()) - T.dp(T.HUD.CORNER), 0.01)
	noErrors(client)
end)

test("in a fight nothing asks for missing buffs, and after it they are back", function()
	local T, client = start(nil, { class = "DRUID" })
	client.known = { [1126] = true }
	client:event("SPELLS_CHANGED")
	client:join("raid", { member("A") })
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1126")
	fight(client, true)
	equal(lacks(T, "raid", 1), nil, "gone at once")
	client.asked = 0
	for _ = 1, 20 do client:event("UNIT_AURA", "raid1") end
	client:join("raid", { member("A"), member("B") })
	client:settle()
	equal(client.asked, 0)
	equal(lacks(T, "raid", 2), nil)
	fight(client, false)
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1126"); equal(lacks(T, "raid", 2), "Spell1126")
	-- Many changes are one look, and only at who changed.
	client.asked = 0
	for _ = 1, 20 do client:event("UNIT_AURA", "raid1") end
	client:settle()
	equal(client.asked, 2)
	noErrors(client)
end)

test("no sign for a spell you do not know, for other classes or with the option off", function()
	local T, client = start(nil, { class = "DRUID" })
	client:join("raid", { member("A") })
	client:settle()
	equal(lacks(T, "raid", 1), nil)
	client.known = { [1126] = true }
	client:event("SPELLS_CHANGED")
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1126")
	-- Only a higher rank, under an ID of its own.
	client.known, client.spells[9885] = { [9885] = true }, "Mark of the Wild"
	client:event("SPELLS_CHANGED")
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1126")
	T.Settings.Set("group.missing", false)
	client:settle()
	equal(lacks(T, "raid", 1), nil)
	client.asked = 0
	client:event("UNIT_AURA", "raid1")
	client:settle()
	equal(client.asked, 0)
	T.Settings.Set("group.missing", true)
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1126")
	noErrors(client)
	T, client = start(nil, { class = "WARRIOR" })
	client:join("raid", { member("A") })
	equal(card(T, "raid", 1).missing, nil)
	noErrors(client)
end)

test("a missing buff lies where the debuff would be, below it and below an answer", function()
	local T, client = start(nil, { class = "MAGE" })
	client.known = { [1459] = true }
	client:event("SPELLS_CHANGED")
	client:join("raid", { member("A", { class = "PRIEST", auras = { curse() } }) })
	client:settle()
	local one = card(T, "raid", 1)
	local debuff = one.auras.slots.removable
	local a, b = { one.missing:rect() }, { debuff:rect() }
	for i = 1, 4 do near(a[i], b[i], 0.01) end
	assert(one.missing:GetFrameLevel() < debuff.icon.parent:GetFrameLevel())
	client.units.raid1.ready = "ready"
	client:event("READY_CHECK", "x", 30)
	equal(one.notice:IsShown(), true)
	equal(lacks(T, "raid", 1), nil, "one sign at a time")
	client.units.raid1.ready = nil
	client:event("READY_CHECK_FINISHED")
	client:update(20)
	client:settle()
	equal(lacks(T, "raid", 1), "Spell1459")
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Roles, summons, words
-- ---------------------------------------------------------------------------

test("tanks and healers have their sign before the name, which gives way", function()
	for _, kind in ipairs(BOTH) do
		local T, client = start(nil, { class = "MAGE" })
		client:join(kind, { member("A", { role = "TANK" }), member("B", { role = "HEALER" }), member("C", { role = "DAMAGER" }), member("D") })
		client:settle()
		local function role(n) local sign = card(T, kind, n).role; return sign:IsShown() and sign.texture:match("Roles\\(%u+)") or nil end
		equal(role(1), "TANK"); equal(role(2), "HEALER"); equal(role(3), nil); equal(role(4), nil)
		local function left(n) return (card(T, kind, n).nameText:rect()) - (card(T, kind, n):rect()) end
		near(left(1) - left(3), T.dp(12) + T.dp(3), 0.01)
		apart(card(T, kind, 1).role, card(T, kind, 1).nameText, "on the name")
		apart(card(T, kind, 1).role, card(T, kind, 1).Health, "on the bar")
		-- In a fight too, because nothing of it is protected.
		client.combat = true
		client.units[kind .. 1].role, client.units[kind .. 3].role = "DAMAGER", "TANK"
		client:event("PLAYER_ROLES_ASSIGNED")
		equal(role(1), nil); equal(role(3), "TANK")
		near(left(3) - left(1), T.dp(12) + T.dp(3), 0.01)
		client.combat = false
		client.hideRoles = true
		client:event("PLAYER_ROLES_ASSIGNED")
		equal(role(3), nil, "hidden")
		client.hideRoles = false
		T.Settings.Set("group.role", false)
		client:settle()
		equal(role(3), nil); near(left(3) - left(1), 0, 0.01)
		noErrors(client)
	end
end)

test("a summon shows waiting, accepted and declined, after ready check and resurrection", function()
	for _, kind in ipairs(BOTH) do
		local T, client = start()
		client:join(kind, { member("A"), member("B") })
		local u, notice = client.units[kind .. 1], card(T, kind, 1).notice
		local function icon(summon, rising, ready)
			u.summon, u.rising, u.ready = summon, rising, ready
			client:event("INCOMING_SUMMON_CHANGED", kind .. 1)
			client:event("INCOMING_RESURRECT_CHANGED", kind .. 1)
			client:event("READY_CHECK_CONFIRM", kind .. 1, true)
			return notice:IsShown() and notice.glyph.icon or nil
		end
		equal(icon(1), "location_on"); equal(icon(2), "beenhere"); equal(icon(3), "location_off"); equal(icon(0), nil)
		equal(icon(1, true), "cardiology"); equal(icon(1, true, "waiting"), "hourglass_top")
		noErrors(client)
	end
end)

test("in a fight the debuff lies on the sign, outside of one below it", function()
	local T, client = start()
	client:join("raid", { member("A", { ready = "ready", auras = { curse() } }) })
	client:settle()
	client:event("READY_CHECK", "x", 30)
	local one = card(T, "raid", 1)
	local debuff, notice = one.auras.slots.removable, one.notice
	-- What is drawn on the button is a frame of its own.
	local function over() return debuff.icon.parent:GetFrameLevel() > notice:GetFrameLevel() end
	equal(over(), false)
	fight(client, true)
	equal(over(), true); equal(notice:IsShown(), true)
	-- It still lies above what the card itself draws.
	assert(notice:GetFrameLevel() > one:GetFrameLevel() + 1)
	fight(client, false)
	equal(over(), false)
	noErrors(client)
end)

test("feigned death has its own word, and only when the game says dead", function()
	for _, kind in ipairs(BOTH) do
		local T, client = start()
		client:join(kind, { member("A", { dead = true, feigning = true }), member("B", { dead = true }), member("C", { feigning = true }), member("D", { ghost = true, feigning = true }) })
		client:settle()
		local function word(n) return Fake.reveal(card(T, kind, n).healthText:GetText()) end
		equal(word(1), "Feign Death"); equal(word(2), "Dead"); equal(word(4), "Ghost")
		assert(word(3) ~= "Feign Death")
		client.units[kind .. 1].dead, client.units[kind .. 1].feigning = nil, nil
		client:event("UNIT_FLAGS", kind .. 1)
		assert(word(1) ~= "Feign Death")
		noErrors(client)
	end
end)

test("who is away says so in place of the number, and nothing where that is hidden", function()
	local T, client = start()
	client:join("party", { member("A", { away = true }), member("B") })
	client:settle()
	local function word(n) return Fake.reveal(card(T, "party", n).healthText:GetText()) end
	equal(word(1), "Away")
	assert(word(2) ~= "Away")
	client.units.party1.away, client.units.party2.away = nil, true
	client:event("PLAYER_FLAGS_CHANGED", "party1"); client:event("PLAYER_FLAGS_CHANGED", "party2")
	assert(word(1) ~= "Away"); equal(word(2), "Away")
	client.hideAway = true
	client:event("PLAYER_FLAGS_CHANGED", "party2")
	assert(word(2) ~= "Away")
	client.hideAway = false
	-- A raid card has no number, and its bar must stay in sight.
	client:join("raid", { member("A", { away = true }) })
	client:settle()
	equal(card(T, "raid", 1).healthText:GetText() or "", "")
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- All of it at once
-- ---------------------------------------------------------------------------

test("the word on a raid card stands as high without a line of mana as with one", function()
	local T, client = start({ ["raid.power"] = "none" })
	client:join("raid", { member("A", { class = "PRIEST", dead = true, feigning = true }) })
	client:settle()
	local one = card(T, "raid", 1)
	local _, low, _, high = one.healthText:rect()
	T.Settings.Set("raid.power", "mana")
	client:settle()
	local _, below, _, above = one.healthText:rect()
	equal(one.mana, true)
	near(low + high, below + above, 2.01)
	noErrors(client)
end)

test("the raid marker only gives way to watched buffs where there are some", function()
	local function beside(class, watch)
		local T, client = start({ ["group.watch"] = watch }, { class = class })
		client:join("raid", { member("A", { marker = 1 }) })
		client:settle()
		local one = card(T, "raid", 1)
		local function off()
			local l, _, r = one:rect()
			local ml, _, mr = one.RaidTargetIndicator:rect()
			return (l + r) / 2 - (ml + mr) / 2
		end
		return off(), T, client, off
	end
	local far, T = beside("WARRIOR", true)
	near(far, T.dp(12), 0.01)
	local near9, T2, client, off = beside("PRIEST", true)
	near(near9, T2.dp(9), 0.01)
	T2.Settings.Set("group.watch", false)
	client:settle()
	near(off(), T2.dp(12), 0.01)
end)

test("a row without anything to leave out gives the game no filter to work through", function()
	local T, client = start(nil, { class = "PRIEST" })
	client:join("raid", { member("A") })
	client:settle()
	local help = card(T, "raid", 1).help.groups[1]
	assert(help.o.candidateFilters.excludeSpellIDs[17])
	T.Settings.Set("group.watch", false)
	client:settle()
	equal(help.o.candidateFilters, nil)
	for _, group in ipairs(T.HUD.Frames.target.auras.groups) do equal(group.o.candidateFilters, nil, group.key) end
	noErrors(client)
end)

test("everything at once has its own place on the smallest card, at every size", function()
	for _, tall in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 1, 1.2, 1.4 }) do
			local T, client = start({ ["size.scale"] = scale, ["raid.fit"] = false }, { height = tall, class = "PRIEST" })
			local function hot() return { hot = true, icon = { 0, 1, 0 } } end
			client:join("raid", { member("Ravensworthy", { class = "PRIEST", role = "HEALER", marker = 1, threat = 3, auras = { curse(), { defensive = true, icon = { 1, 1, 0 } }, hot(), hot(), hot(), buff(17), buff(6346) } }) })
			client:settle()
			local one = card(T, "raid", 1)
			local words = ("at %s, %d"):format(scale, tall)
			local parts = { role = one.role, marker = one.RaidTargetIndicator, debuff = one.auras.slots.removable, defensive = one.help.slots.defensive, shield = one.help.slots.shield, ward = one.help.slots.ward }
			for i = 1, 3 do parts["hot" .. i] = one.help.groups[1].buttons[i] end
			for name, part in pairs(parts) do
				equal(part:IsVisible(), true, name .. words)
				for other, against in pairs(parts) do
					if name < other then apart(part, against, name .. " on " .. other .. " " .. words) end
				end
			end
			for _, name in ipairs({ "shield", "ward", "hot1", "hot2", "hot3" }) do apart(parts[name], one.Health, name .. " on the bar " .. words) end
			-- The marker of the next card reaches over the edge of this one, right between the two rows.
			client:join("raid", { client.units.raid1, member("Below", { marker = 2 }) })
			client:settle()
			local below = card(T, "raid", 2).RaidTargetIndicator
			equal(below:IsVisible(), true)
			local l, _, r = below:rect()
			-- Rounding makes them touch at some sizes, by two pixels of its twenty at most.
			for _, name in ipairs({ "shield", "ward", "hot1", "hot2", "hot3" }) do
				local pl, _, pr = parts[name]:rect()
				assert(pr <= l + 2 or pl >= r - 2, name .. " below the marker of the next card " .. words)
			end
			-- Both rows at the lower edge stand on one line.
			near((select(2, parts.shield:rect())), (select(2, parts.hot1:rect())), 0.01)
			noErrors(client)
		end
	end
end)

test("on a party card the watched buffs stand beside the heals, with and without a portrait", function()
	for _, face in ipairs({ true, false }) do
		for _, scale in ipairs({ 1, 1.4 }) do
			local T, client = start({ ["group.portrait"] = face, ["size.scale"] = scale }, { class = "PRIEST" })
			local function hot() return { hot = true, icon = { 0, 1, 0 } } end
			client:join("party", { member("A", { auras = { hot(), hot(), hot(), hot(), buff(17), buff(6346) } }), member("B", { marker = 2 }) })
			client:settle()
			local one = card(T, "party", 1)
			local shield, ward, hots = one.help.slots.shield, one.help.slots.ward, one.help.groups[1].buttons
			for i = 1, 4 do apart(ward, hots[i], "on the heals"); apart(shield, hots[i], "on the heals") end
			apart(shield, one.Health, "on the bar")
			for _, part in ipairs({ shield, ward }) do apart(part, card(T, "party", 2).RaidTargetIndicator, "below the marker of the next card") end
			if face then near((shield:rect()), (one.Health:rect()), 1, "begins with the bar") end
			near((select(4, shield:rect())), (select(4, hots[1]:rect())), 1)
			noErrors(client)
		end
	end
end)
