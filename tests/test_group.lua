local Fake = require("fake")

local function start(options)
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	return T, client
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function member(name, changes)
	local u = { name = name, surname = "Vale", class = "WARRIOR", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, kind = "RAGE", reaction = 5, player = true }
	for k, v in pairs(changes or {}) do u[k] = v end
	return u
end

local function card(holder, group, n) return holder.headers[group]:GetAttribute("child" .. n) end

local function count(holder)
	local n = 0
	for _, header in ipairs(holder.headers) do
		for i = 1, 5 do if header:GetAttribute("child" .. i):IsVisible() then n = n + 1 end end
	end
	return n
end

local function raid(n)
	local list = {}
	for i = 1, n do list[i] = member("M" .. i, { group = (i - 1) % 8 + 1 }) end
	return list
end

test("all party and raid cards exist before anyone joins", function()
	local T, client = start()
	equal(count(T.HUD.PartyCards) + count(T.HUD.RaidCards), 0)
	equal(client.env.CompactRaidFrameContainer:IsVisible(), false)
	client.combat = true
	client:join("party", { member("Torvald"), member("Kess") })
	equal(count(T.HUD.PartyCards), 2)
	equal(card(T.HUD.PartyCards, 1, 1).nameText.text, "Torvald Vale")
	equal(card(T.HUD.PartyCards, 1, 1).healthText.text, "500")
	client:join("raid", raid(40))
	equal(count(T.HUD.PartyCards), 0)
	equal(count(T.HUD.RaidCards), 40)
	equal(card(T.HUD.RaidCards, 3, 2).nameText.text, "M11")
	client:join(nil)
	equal(count(T.HUD.RaidCards), 0)
	noErrors(client)
end)

test("group cards fill their block exactly at every size", function()
	local T, client = start()
	client:join("raid", raid(40))
	for _, scale in ipairs({ 0.8, 0.95, 1, 1.15, 1.4 }) do
		T.Settings.Set("size.scale", scale)
		local l, b, r, t = T.HUD.RaidCards:rect()
		local cl, _, _, ct = card(T.HUD.RaidCards, 1, 1):rect()
		local _, cb, cr = card(T.HUD.RaidCards, 8, 5):rect()
		near(cl, l, 0.01)
		near(ct, t, 0.01)
		near(cr, r, 0.01)
		near(cb, b, 0.01)
		local x, y, w, h = T.HUD.Rect(T.HUD.RaidCards.mover)
		near(x, l, 0.6)
		near(y, b, 0.6)
		near(w, r - l, 0.01)
		near(h, t - b, 0.01)
	end
	noErrors(client)
end)

test("a card follows whoever the game puts there, in combat too", function()
	local T, client = start()
	local hurt = { { harmful = true, removable = true, icon = { 1, 0, 0 } } }
	client:join("party", { member("Torvald"), member("Kess", { auras = hurt, threat = 3, leader = true }) })
	local second = card(T.HUD.PartyCards, 1, 2)
	equal(second.auras.groups[1].buttons[1]:IsShown(), true)
	equal(second.threat:IsShown(), true)
	equal(second.rank:IsShown(), true)
	client.combat, client.secretAuras = true, true
	client:join("party", { member("Kess", { auras = hurt }), member("Torvald") })
	equal(second.nameText.text, "Torvald Vale")
	equal(second.auras.groups[1].buttons[1]:IsShown(), false)
	equal(second.threat:IsShown(), false)
	equal(second.rank:IsShown(), false)
	client:join("raid", { member("Kess", { auras = hurt }) })
	local one = card(T.HUD.RaidCards, 1, 1)
	equal(one.auras.unit, "raid1")
	equal(one.auras.slot:IsShown(), true)
	noErrors(client)
end)

test("too far away and offline fade, and do not add up", function()
	local T, client = start()
	client:join("party", { member("Near"), member("Far", { far = true }), member("Gone", { far = true, offline = true }), member("Self", { far = true, unchecked = true }) })
	local expect = { 1, 0.45, 0.45, 1 }
	for i, alpha in ipairs(expect) do near(card(T.HUD.PartyCards, 1, i).alpha, alpha, 0.001, "card " .. i) end
	equal(card(T.HUD.PartyCards, 1, 3).healthText.text, "Offline")
	client.units.party2.far = false
	client:event("UNIT_IN_RANGE_UPDATE", "party2", Fake.hide(true))
	equal(card(T.HUD.PartyCards, 1, 2).alpha, 1)
	noErrors(client)
end)

test("a dead raid member shows the word in place of the bar", function()
	local T, client = start()
	client:join("raid", { member("Kess", { dead = true, health = 0 }) })
	local one = card(T.HUD.RaidCards, 1, 1)
	equal(one.healthText.text, "Dead")
	equal(one.Health.alpha, 0)
	client.units.raid1.dead, client.units.raid1.health = false, 900
	client:event("UNIT_HEALTH", "raid1")
	equal(one.healthText.text, "")
	equal(one.Health.alpha, 1)
	noErrors(client)
end)

test("a ready check shows every answer, then goes away", function()
	local T, client = start()
	client:join("party", { member("A", { ready = "ready" }), member("B", { ready = "waiting" }), member("C") })
	local a, b, c = card(T.HUD.PartyCards, 1, 1), card(T.HUD.PartyCards, 1, 2), card(T.HUD.PartyCards, 1, 3)
	client:event("READY_CHECK", "A", 30)
	equal(a.notice.glyph.icon, "check")
	equal(b.notice.glyph.icon, "hourglass_top")
	equal(c.notice:IsShown(), false)
	client.units.party1.ready, client.units.party2.ready = nil, nil
	client:event("READY_CHECK_FINISHED", false)
	equal(a.notice.glyph.icon, "check")
	equal(b.notice.glyph.icon, "close")
	client:update(9)
	equal(a.notice:IsShown() or b.notice:IsShown(), false)
	client.units.party3.rising = true
	client:event("INCOMING_RESURRECT_CHANGED", "party3")
	equal(c.notice.glyph.icon, "cardiology")
	noErrors(client)
end)

test("the HUD starts with its group cards after a reload in combat", function()
	local client = Fake.new()
	local T = client:loadAll()
	client.combat = true
	client:join("party", { member("Torvald") })
	client:event("PLAYER_LOGIN")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(card(T.HUD.PartyCards, 1, 1).nameText.text, "Torvald Vale")
	noErrors(client)
end)

test("forty idle cards run nothing per frame", function()
	local T, client = start()
	local function running()
		client:settle()
		local n = 0
		for _, w in ipairs(client.widgets) do
			if w.scripts.OnUpdate and w:IsVisible() then n = n + 1 end
		end
		return n
	end
	-- oUF has one timer for the target's target.
	local alone = running()
	client:join("raid", raid(40))
	equal(running(), alone)
	noErrors(client)
end)

test("party and raid stay clear of the other cards at the largest size", function()
	local T = start()
	T.Settings.Set("size.scale", 1.4)
	for i, holder in ipairs({ T.HUD.PartyCards, T.HUD.RaidCards, T.HUD.PartyCards }) do
		if i == 3 then
			T.Settings.Set("group.self", true)
			T.Settings.Set("group.stack", "side")
		end
		local l, b, r, t = holder:rect()
		for name, other in pairs(T.HUD.Frames) do
			local ol, ob, rr, ot = other:rect()
			assert(r <= ol or rr <= l or t <= ob or ot <= b, name .. " is covered by " .. holder.mover.id)
		end
	end
end)

test("the HUD waits while the interface is hidden", function()
	local client = Fake.new()
	local T = client:loadAll()
	client.env.UIParent:Hide()
	client:event("PLAYER_LOGIN")
	equal(T.HUD.RaidCards, nil)
	client.env.UIParent:Show()
	client:join("raid", raid(6))
	equal(count(T.HUD.RaidCards), 6)
	noErrors(client)
end)
