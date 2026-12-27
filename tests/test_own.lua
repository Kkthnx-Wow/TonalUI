-- Your own card and the castbars: the five-second rule, threat in percent, casts that are meant for you and who
-- interrupted one. HUD/ManaRule.lua, HUD/States.lua, HUD/Castbar.lua, HUD/Values.lua.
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
local function creature(changes)
	local u = { name = "Hederine Slayer", class = "WARRIOR", level = 59, health = 610, most = 1000, power = 0, mostPower = 0, kind = "MANA", reaction = 2 }
	for k, v in pairs(changes or {}) do u[k] = v end
	return u
end

-- ---------------------------------------------------------------------------
-- The five-second rule
-- ---------------------------------------------------------------------------

local BOLT, FREE, RAGE, MISSILES = 116, 6603, 78, 5143
local function mage(set, class)
	local T, client = start(set, { class = class or "MAGE" })
	local you = client.units.player
	you.kind, you.power, you.mostPower = "MANA", 500, 1000
	client.costs = { [BOLT] = { { type = 0, cost = 25, costPerSec = 0 } }, [FREE] = nil, [RAGE] = { { type = 1, cost = 15, costPerSec = 0 } }, [MISSILES] = { { type = 0, cost = 85, costPerSec = 0 } } }
	T.HUD.Frames.player:UpdateAllElements("Test")
	return T, client, T.HUD.Frames.player.manaRule
end
-- How far the mark is on its way, 0 to 1, or nil when it does not show.
local function way(rule)
	if not rule:IsVisible() or rule:GetAlpha() == 0 or rule.mark:GetAlpha() == 0 then return nil end
	local l, _, r = rule.run:rect()
	local ml, _, mr = rule.line:rect()
	return ((ml + mr) / 2 - l) / (r - l)
end

test("a spell that costs mana starts the mark, and it is gone after five seconds", function()
	local T, client, rule = mage()
	equal(way(rule), nil)
	client:spell(FREE); equal(way(rule), nil, "a free spell")
	client:spell(Fake.hide(BOLT)); equal(way(rule), nil, "a hidden spell")
	client:spell(RAGE); equal(way(rule), nil, "a spell for rage")
	client:spell(BOLT)
	near(way(rule), 0, 0.01)
	client:update(2.5)
	near(way(rule), 0.5, 0.01)
	client:spell(FREE)
	near(way(rule), 0.5, 0.01, "a free spell changes nothing")
	-- The next one starts over.
	client:spell(BOLT)
	near(way(rule), 0, 0.01)
	client:update(4.9)
	assert(way(rule) > 0.9)
	client:update(0.2) client:update(0.1) client:settle()
	equal(way(rule), nil, "over")
	equal(rule:IsShown(), false)
	noErrors(client)
end)

test("what a spell costs is asked when it is sent, because a free one can cost again when it is done", function()
	local T, client, rule = mage()
	local full = client.costs[BOLT]
	local function free() client.costs[BOLT] = { { type = 0, cost = 0, costPerSec = 0 } } end
	local function costs() client.costs[BOLT] = full end
	free()
	client:spell(BOLT, costs)
	equal(way(rule), nil, "sent for free")
	client:spell(BOLT, free)
	near(way(rule), 0, 0.01, "paid, and the next one would be free")
	client:update(2.5)
	-- The next spell can be sent before the one that runs is done.
	costs()
	client:event("UNIT_SPELLCAST_SENT", "player", "", "one", BOLT)
	free()
	client:event("UNIT_SPELLCAST_SENT", "player", "", "two", BOLT)
	client:event("UNIT_SPELLCAST_SUCCEEDED", "player", "one", BOLT, 1)
	near(way(rule), 0, 0.01)
	client:update(2.5)
	costs()
	client:event("UNIT_SPELLCAST_SUCCEEDED", "player", "two", BOLT, 2)
	near(way(rule), 0.5, 0.01)
	noErrors(client)
end)

test("a free channel does not hold the mark", function()
	local T, client, rule = mage()
	local full = client.costs[MISSILES]
	client:spell(BOLT)
	client:update(1)
	client.costs[MISSILES] = { { type = 0, cost = 0, costPerSec = 0 } }
	client:event("UNIT_SPELLCAST_SENT", "player", "", "x", MISSILES)
	client.costs[MISSILES] = full
	client:cast("Arcane Missiles", 9, true, "player", false, nil, MISSILES)
	client:event("UNIT_SPELLCAST_CHANNEL_UPDATE", "player", "x", MISSILES)
	near(way(rule), 0.2, 0.01)
	client:update(4.1) client:update(0.1) client:settle()
	equal(way(rule), nil)
	noErrors(client)
end)

test("the mark lies on the mana bar from end to end, at every size", function()
	local T, client, rule = mage()
	for _, scale in ipairs({ 1, 1.4 }) do
		T.Settings.Set("size.scale", scale)
		client:settle()
		client:spell(BOLT)
		local bl, bb, br, bt = T.HUD.Frames.player.Power:rect()
		for _ = 1, 4 do
			local l, b, r, t = rule.line:rect()
			assert(l >= bl - 0.01 and r <= br + 0.01)
			equal(b, bb); equal(t, bt)
			near(r - l, T.dp(2), 0.01)
			client:update(1.24)
		end
		client:settle()
	end
	noErrors(client)
end)

test("a paid channel holds the mark until its end, and one that is broken off until five seconds", function()
	for _, first in ipairs({ "start", "cast" }) do
		local T, client, rule = mage()
		local function channel(seconds)
			if first == "cast" then client:spell(MISSILES) end
			client:cast("Arcane Missiles", seconds, true, nil, nil, nil, MISSILES)
			if first == "start" then client:spell(MISSILES) end
		end
		channel(8)
		client:update(4)
		near(way(rule), 0.5, 0.01, "half of eight seconds")
		-- Its pulses come under its own name.
		client:spell(MISSILES)
		near(way(rule), 0.5, 0.01, "a pulse")
		client:endCast("CHANNEL_STOP")
		near(way(rule), 0.8, 0.01, "four of five seconds")
		client:update(1.1) client:settle()
		equal(way(rule), nil)
		channel(8)
		client:update(6)
		client:endCast("CHANNEL_STOP")
		client:settle()
		equal(way(rule), nil, "later than five seconds")
		-- A short one counts from its start.
		channel(3)
		client:update(2.5)
		near(way(rule), 0.5, 0.01, "a short one")
		client:endCast("CHANNEL_STOP")
		near(way(rule), 0.5, 0.01, "a short one, after its end")
		noErrors(client)
	end
end)

test("no mark with full mana, for the dead, for classes without mana or with the option off", function()
	local T, client, rule = mage()
	client:spell(BOLT)
	client.units.player.power = 1000
	client:event("UNIT_POWER_UPDATE", "player", "MANA")
	equal(way(rule), nil, "full")
	client.units.player.power = 990
	client:event("UNIT_POWER_UPDATE", "player", "MANA")
	assert(way(rule), "not full any more")
	client:event("PLAYER_DEAD")
	equal(way(rule), nil, "dead")
	client:spell(BOLT)
	T.Settings.Set("frame.manaRule", false)
	client:settle()
	equal(way(rule), nil, "off")
	client:spell(BOLT)
	equal(way(rule), nil, "off, next spell")
	noErrors(client)
	for _, class in ipairs({ "WARRIOR", "ROGUE" }) do
		local _, other, none = mage(nil, class)
		equal(none, nil, class)
		noErrors(other)
	end
end)

test("a druid in a form sees the mark on the bar for mana", function()
	local T, client, rule = mage(nil, "DRUID")
	local self, you = T.HUD.Frames.player, client.units.player
	client:spell(BOLT)
	equal(rule:GetParent(), self.Power)
	you.kind, you.mana, you.mostMana = "ENERGY", 400, 1000
	client:event("UNIT_DISPLAYPOWER", "player")
	equal(rule:GetParent(), self.Mana)
	assert(way(rule))
	equal((select(2, rule.line:rect())), (select(2, self.Mana:rect())))
	client.combat = true
	you.kind = "MANA"
	client:event("UNIT_DISPLAYPOWER", "player")
	equal(rule:GetParent(), self.Power)
	noErrors(client)
end)

test("what a spell costs can be hidden, and then there is no mark", function()
	local T, client, rule = mage()
	client.costs[BOLT] = { { type = Fake.hide(0), cost = 25, costPerSec = 0 } }
	client:spell(BOLT); equal(way(rule), nil, "kind")
	client.costs[BOLT] = { { type = 0, cost = Fake.hide(25), costPerSec = Fake.hide(0) } }
	client:spell(BOLT); equal(way(rule), nil, "cost")
	client:spell(Fake.hide(BOLT)); equal(way(rule), nil, "spell")
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Threat in percent
-- ---------------------------------------------------------------------------

local function percent(T)
	local chip = T.HUD.Frames.target.percent
	return chip:IsVisible() and Fake.reveal(chip.label:GetText()) or nil, chip
end
-- The quiet look, or the color of a step behind the number.
local function color(T, step)
	if not step then return "quiet" end
	return ("%.2f %.2f %.2f"):format(T.Values.ThreatColor(step, true))
end
local function painted(chip)
	return chip.full:IsShown() and ("%.2f %.2f %.2f"):format(chip.full:GetVertexColor()) or "quiet"
end

test("the threat number can be read on every color in both themes", function()
	local T, client = start()
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	for _, dark in ipairs({ true, false }) do
		T.Settings.Set("theme.dark", dark)
		client:settle()
		for step = 0, 3 do
			client:target(creature({ threatBy = { step = step, raw = 50 } }))
			local chip = T.HUD.Frames.target.percent
			local r, g, b = T.Theme.Color("surfaceContainerHighest")
			if step > 0 then r, g, b = chip.full:GetVertexColor() end
			local wr, wg, wb = chip.label:GetTextColor()
			local ratio = T.Color.Contrast(r, g, b, wr, wg, wb)
			assert(ratio >= 4.5, ("step %d, dark %s: %.2f"):format(step, tostring(dark), ratio))
		end
	end
	noErrors(client)
end)

test("the target's card says how near you are to its attention, in a group", function()
	local T, client = start()
	client:target(creature({ threatBy = { step = 0, raw = 72.6 } }))
	equal(percent(T), nil, "alone")
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	local text, chip = percent(T)
	equal(text, "73%")
	equal(painted(chip), color(T), "all is well")
	local _, low = chip:rect()
	assert(select(4, chip:rect()) < select(4, T.HUD.Frames.target:rect()) + T.dp(8), "apart from the castbar")
	assert(low >= select(4, T.HUD.Frames.target.nameText:rect()) - 0.01, "above the name")
	client.units.target.threatBy = { step = 1, raw = 104 }
	client:event("UNIT_THREAT_LIST_UPDATE", "target")
	equal(percent(T), "104%"); equal(painted(chip), color(T, 1))
	-- With its attention: how far ahead of the next.
	client.units.target.threatBy = { lead = true, step = 3, raw = 100, ahead = 131 }
	client:event("UNIT_THREAT_SITUATION_UPDATE", "player")
	equal(percent(T), "131%"); equal(painted(chip), color(T, 3))
	T.Settings.Set("theme.dark", not T.Settings.Get("theme.dark"))
	client:settle()
	equal(painted(chip), color(T, 3), "in the other theme")
	noErrors(client)
end)

test("nothing about threat where there is none", function()
	local T, client = start()
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	local function says(changes)
		client:target(creature(changes))
		return (percent(T))
	end
	equal(says({}), nil, "no fight")
	equal(says({ threatBy = { step = 0, raw = 0 } }), nil, "zero")
	equal(says({ threatBy = { lead = true, step = 3, raw = 100 } }), nil, "nobody else")
	equal(says({ threatBy = { step = 0, raw = 50 }, dead = true, health = 0 }), nil, "dead")
	equal(says({ threatBy = { step = 0, raw = 50 } }), "50%")
	client.units.target.threatBy = nil
	client:event("PLAYER_REGEN_ENABLED")
	equal(percent(T), nil, "after the fight")
	client.units.target.threatBy = { step = 0, raw = 50 }
	client:event("UNIT_THREAT_SITUATION_UPDATE", "party1")
	equal(percent(T), nil, "the news of someone else")
	T.Settings.Set("frame.threat", false)
	client:settle()
	equal(says({ threatBy = { step = 0, raw = 50 } }), nil, "off")
	noErrors(client)
end)

test("for a tank the colors are the other way around", function()
	local T, client = start()
	client.stance = true
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	client:target(creature({ threatBy = { lead = true, step = 3, raw = 100, ahead = 140 } }))
	local _, chip = percent(T)
	equal(painted(chip), color(T), "has it")
	client.units.target.threatBy = { step = 0, raw = 80 }
	client:event("UNIT_THREAT_LIST_UPDATE", "target")
	equal(painted(chip), color(T, 2), "lost it")
	noErrors(client)
end)

test("hidden threat is written as it is, without a color", function()
	local T, client = start()
	client.hideThreat = true
	client:join("raid", { creature({ name = "A", player = true, reaction = 5 }) })
	client:target(creature({ threatBy = { lead = true, step = 3, raw = 100, ahead = 131 } }))
	local text, chip = percent(T)
	equal(text, "100%", "the plain number")
	equal(painted(chip), color(T))
	equal(chip:GetWidth(), T.dp(40), "a width of its own")
	noErrors(client)
end)

-- ---------------------------------------------------------------------------
-- Castbars of target and focus
-- ---------------------------------------------------------------------------

test("what is meant for you is only said where it could be meant for another", function()
	local T, client = start()
	client:target(creature())
	client:plate("nameplate1", creature())
	local ME = { name = "Me", class = "MAGE", me = true }
	local function lines(unit, bar)
		client.grave = true
		client:cast("Fireball", 3, false, unit, false, ME)
		return bar.aimed.alpha .. bar.grave.alpha
	end
	local bar = T.HUD.Frames.target.Castbar
	equal(lines("target", bar), "01", "alone")
	equal(lines("nameplate1", client.plates.nameplate1.unitFrame.Castbar), "11", "plates stay as they were")
	client.units.pet = creature({ name = "Cat", reaction = 5 })
	equal(lines("target", bar), "11", "with a pet")
	client.units.pet = nil
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	equal(lines("target", bar), "11", "in a group")
	noErrors(client)
end)

test("both lines around a castbar are seen side by side, at every size", function()
	local T, client = start()
	client:target(creature())
	local bar = T.HUD.Frames.target.Castbar
	for _, scale in ipairs({ 0.8, 1, 1.4 }) do
		T.Settings.Set("size.scale", scale)
		client:settle()
		client:cast("Fireball", 3, false, "target")
		local l, b, r, t = bar.aimed:rect()
		local il, ib, ir, it = bar.grave:rect()
		for i, off in ipairs({ il - l, ib - b, r - ir, t - it }) do near(off, T.dp(3), 0.01, "side " .. i) end
		local _, low = bar:rect()
		assert(low > ib + T.dp(2), "clear of the bar")
	end
	noErrors(client)
end)

test("a cast that cannot be interrupted has a gray track, also when that is hidden", function()
	local T, client = start()
	client:target(creature())
	client:plate("nameplate1", creature())
	for unit, bar in pairs({ target = T.HUD.Frames.target.Castbar, nameplate1 = client.plates.nameplate1.unitFrame.Castbar }) do
		local function tracks() return ("%.1f %.1f"):format(bar.overTrack.alpha, bar.trackShape.alpha) end
		-- The stand-in hides both answers, as the game does.
		client:cast("Fireball", 3, false, unit, true)
		equal(tracks(), "0.3 0.0", unit)
		equal(("%.2f %.2f %.2f"):format(bar.overTrack:GetVertexColor()), ("%.2f %.2f %.2f"):format(T.Theme.Color("outline")))
		client:cast("Fireball", 3, false, unit, false)
		equal(tracks(), "0.0 0.3", unit)
		client:cast("Fireball", 3, false, unit, true)
		client:endCast("INTERRUPTED", unit)
		equal(tracks(), "0.0 0.3", "stopped")
	end
	equal(T.HUD.Frames.player.Castbar.overTrack, nil)
	noErrors(client)
end)

test("the name of who interrupted has the room of the time", function()
	local T, client = start()
	client:target(creature())
	local bar = T.HUD.Frames.target.Castbar
	local function last() return (select(3, bar.Text:rect())) end
	local ends = select(3, bar.Time:rect())
	client:cast("Heal", 3, false, "target")
	assert(last() < ends)
	client:endCast("INTERRUPTED", "target")
	near(last(), ends, 0.01)
	client:cast("Heal", 3, false, "target")
	assert(last() < select(1, bar.Time:rect()), "the next cast has its time again")
	noErrors(client)
end)

test("the threat number stands over the name, with a portrait and without", function()
	local T, client = start()
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	client:target(creature({ threatBy = { step = 1, raw = 50 } }))
	local card = T.HUD.Frames.target
	for _, portrait in ipairs({ true, false, true }) do
		T.Settings.Set("frame.portrait", portrait)
		client:settle()
		near((card.percent:rect()), (card.nameText:rect()), 0.01)
	end
	noErrors(client)
end)

test("lines around the castbars of target and focus for what is meant for you and what is important", function()
	local T, client = start()
	client:join("party", { creature({ name = "A", player = true, reaction = 5 }) })
	client:target(creature())
	client.units.focus = creature({ name = "Other" })
	client:watch()
	client:event("PLAYER_FOCUS_CHANGED")
	for _, unit in ipairs({ "target", "focus" }) do
		local bar = T.HUD.Frames[unit].Castbar
		local function lines(aim, grave)
			client.grave = grave
			client:cast("Fireball", 3, false, unit, false, aim)
			return bar.aimed.alpha .. bar.grave.alpha
		end
		equal(lines(), "00")
		equal(lines({ name = "Me", class = "MAGE", me = true }), "10")
		equal(lines({ name = "A", class = "MAGE" }, true), "01")
		equal(lines({ name = "Me", class = "MAGE", me = true }, true), "11")
		client:endCast("INTERRUPTED", unit)
		equal(bar.aimed.alpha .. bar.grave.alpha, "00", "stopped")
		client.units[unit].friend = true
		equal(lines({ name = "Me", class = "MAGE", me = true }, true), "00", "the heal of a friend")
		client.units[unit].friend = nil
		-- That of the nameplates is another option.
		T.Settings.Set("plate.castAlert", false)
		equal(lines({ name = "Me", class = "MAGE", me = true }, true), "11")
		T.Settings.Set("plate.castAlert", true)
		T.Settings.Set("cast.alert", false)
		equal(lines({ name = "Me", class = "MAGE", me = true }, true), "00", "off")
		T.Settings.Set("cast.alert", true)
	end
	equal(T.HUD.Frames.player.Castbar.aimed, nil)
	noErrors(client)
end)

test("a castbar says who interrupted, and stays long enough to read it", function()
	local T, client = start()
	client:target(creature())
	local bar = T.HUD.Frames.target.Castbar
	local function stops(how, by)
		client:cast("Heal", 3, how == "CHANNEL_STOP", "target")
		client:endCast(how, "target", by)
		return Fake.reveal(bar.Text:GetText())
	end
	client.names.kess = "Kess Vale"
	for _, how in ipairs({ "INTERRUPTED", "CHANNEL_STOP" }) do
		equal(stops(how, "kess"), "Interrupted by Kess Vale", how)
		client:update(1) client:update(0.1)
		equal(bar:IsVisible(), true, how)
		client:update(0.5) client:update(0.1)
		equal(bar:IsVisible(), false, how)
		equal(stops(how, Fake.hide("kess")), "Interrupted by Kess Vale", "hidden " .. how)
	end
	-- Without a name the plain word, and no longer than before.
	for words, by in pairs({ unknown = "nobody", empty = "" }) do
		equal(stops("INTERRUPTED", by), "Interrupted", words)
		client:update(0.7) client:update(0.1)
		equal(bar:IsVisible(), false, words)
	end
	client.refuseIds = true
	equal(stops("INTERRUPTED", Fake.hide("kess")), "Interrupted", "refused")
	client.refuseIds = nil
	-- A name does not stay for the next cast that fails.
	stops("INTERRUPTED", "kess")
	equal(stops("FAILED"), "Failed")
	client:update(0.7) client:update(0.1)
	equal(bar:IsVisible(), false)
	noErrors(client)
end)
