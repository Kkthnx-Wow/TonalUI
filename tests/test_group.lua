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

test("debuffs of a party side by side reach from one end of the card to the other", function()
	local T, client = start()
	local many = {}
	for i = 1, 12 do many[i] = { harmful = true, icon = { 1, 0, 0 } } end
	T.Settings.Set("group.stack", "side")
	client:join("party", { member("Kess", { auras = many }) })
	local one = card(T.HUD.PartyCards, 1, 1)
	local first, last
	for _, b in ipairs(one.auras.groups[1].buttons) do
		if b:IsShown() then first, last = first or b, b end
	end
	local l, b, r = one:rect()
	near((first:rect()), l, 0.01); near((select(3, last:rect())), r, 0.01)
	equal((select(4, first:rect())) < b, true, "below the card")
	noErrors(client)
end)

test("too far away and offline fade, and do not add up", function()
	local T, client = start()
	client:join("party", { member("Near"), member("Far", { far = true }), member("Gone", { far = true, offline = true }), member("Self", { far = true, unchecked = true }) })
	local expect = { 1, 0.6, 0.6, 1 }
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

test("the ready check sign does not cover the words of a card", function()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	T.Settings.Set("group.portrait", false)
	for _, kind in ipairs({ "raid", "party" }) do
		local members = {}
		for i = 1, kind == "raid" and 10 or 4 do members[i] = { name = "Ravensworth" .. i, class = "MAGE", level = 60, health = 900, most = 1000, power = 1, mostPower = 1, kind = "MANA", ready = "ready" } end
		client:join(kind, members)
		client:settle()
		client:event("READY_CHECK", "x", 30)
		local found = 0
		for _, card in ipairs(client.widgets) do
			if card.notice and card.notice:IsVisible() then
				found = found + 1
				local words = card.compact and card.nameText or card.healthText
				local _, _, right = words:rect()
				assert(right <= card.notice:rect(), kind .. ": the sign covers the words")
			end
		end
		assert(found > 0, kind)
		-- The words keep their place when the cards are laid out again under the sign.
		local block
		for _, mover in ipairs(T.HUD.Movers) do if mover.id == kind then block = mover end end
		for _, again in ipairs({ function() T.Settings.Set("size.scale", 1.1) end, function() T.HUD.MoveTo(block, 300, 300) end, function() T.Settings.Set("size.scale", 1) end }) do
			again()
			client:settle()
			for _, card in ipairs(client.widgets) do
				if card.notice and card.notice:IsVisible() then
					local _, _, right = (card.compact and card.nameText or card.healthText):rect()
					assert(right <= card.notice:rect(), kind .. ": covered after a new layout")
				end
			end
		end
		for _, member in ipairs(members) do member.ready = nil end
		client:event("READY_CHECK_FINISHED")
		client:update(20)
		client:settle()
		for _, card in ipairs(client.widgets) do
			if card.notice and card:IsVisible() and card.compact then
				local _, _, right = card.nameText:rect()
				local _, _, edge = card:rect()
				near(edge - right, T.dp(24), 0.5)
			end
		end
	end
	equal(client.errors[1], nil)
end)

local BLUE = { 0.2, 0.6, 1 }
local function curse() return { harmful = true, removable = true, icon = { 1, 0, 0 }, school = BLUE } end
local function renew() return { hot = true, icon = { 0, 1, 0 } } end
local function wall() return { defensive = true, icon = { 1, 1, 0 } } end

local function shown(container)
	local list = {}
	for _, b in ipairs(container.groups[1] and container.groups[1].buttons or {}) do if b:IsShown() then list[#list + 1] = b end end
	return list
end

local function edge(card)
	local slot = card.auras.slots.removable
	-- The last picture the game colors is the line around the card.
	local line = slot.schools[#slot.schools][1]
	return slot:IsShown() and line:IsVisible() and line or nil
end

test("a debuff you can remove colors the edge of the card, in combat too", function()
	local T, client = start({ class = "PRIEST" })
	for _, kind in ipairs({ "party", "raid" }) do
		client.combat, client.secretAuras = false, false
		local holder = kind == "party" and T.HUD.PartyCards or T.HUD.RaidCards
		client:join(kind, { member("Torvald"), member("Kess", { auras = { curse() } }) })
		equal(edge(card(holder, 1, 1)), nil, kind)
		local line = edge(card(holder, 1, 2))
		equal(line.painted, BLUE)
		local l, b, r, t = line:rect()
		local cl, cb, cr, ct = card(holder, 1, 2):rect()
		near(cl - l, T.dp(2), 0.01); near(r - cr, T.dp(2), 0.01); near(cb - b, T.dp(2), 0.01); near(t - ct, T.dp(2), 0.01)
		client.combat, client.secretAuras = true, true
		client:join(kind, { member("Kess", { auras = { curse() } }), member("Torvald") })
		equal(edge(card(holder, 1, 1)) ~= nil, true)
		equal(edge(card(holder, 1, 2)), nil)
	end
	noErrors(client)
end)

test("a debuff nobody can remove leaves the edge alone", function()
	local T, client = start({ class = "PRIEST" })
	client:join("party", { member("Kess", { auras = { { harmful = true, icon = { 1, 0, 0 }, school = BLUE } } }) })
	equal(edge(card(T.HUD.PartyCards, 1, 1)), nil)
	client:join("party", { member("Kess", { auras = { { harmful = true, removable = true, icon = { 1, 0, 0 } } } }) })
	equal(edge(card(T.HUD.PartyCards, 1, 1)), nil, "no kind, no color")
	noErrors(client)
end)

test("your heals over time and a big defensive have their place on the card", function()
	local T, client = start({ class = "DRUID" })
	for _, scale in ipairs({ 0.8, 1, 1.4 }) do
		client.combat = false
		T.Settings.Set("size.scale", scale)
		for kind, most in pairs({ party = 4, raid = 3 }) do
			local holder = kind == "party" and T.HUD.PartyCards or T.HUD.RaidCards
			client:join(kind, { member("Kess", { auras = { curse(), renew(), wall(), renew(), renew(), renew(), renew() } }), member("Torvald") })
			local one, two = card(holder, 1, 1), card(holder, 1, 2)
			local icons = shown(one.help)
			equal(#icons, most, kind)
			local cl, cb, cr, ct = one:rect()
			local _, _, _, below = two:rect()
			for _, icon in ipairs(icons) do
				local l, b, r = icon:rect()
				assert(l >= cl and r <= cr, kind .. ": beside the card")
				assert(b >= below - 0.01, kind .. ": on the next card")
			end
			local guard = one.help.slots.defensive
			equal(guard:IsShown(), true)
			equal(guard.motion, false, "the card stays under the pointer")
			equal(icons[1].motion, false)
			local l, b, r, t = guard:rect()
			assert(l >= cl and r <= cr and b >= cb and t <= ct, kind .. ": the defensive leaves the card")
			local line = edge(one)
			for _, icon in ipairs(icons) do assert(line.parent:GetFrameLevel() < icon:GetFrameLevel(), kind .. ": the line covers an icon") end
			if kind == "raid" then assert(r <= one.auras.slot:rect(), "on the debuff") end
			local tl = one.threat.parent:rect()
			assert(tl >= cl + T.dp(1) - 0.01, kind .. ": the line of the debuff hides the one for threat")
			equal(#shown(two.help), 0)
			equal(two.help.slots.defensive:IsShown(), false)
		end
	end
	noErrors(client)
end)

test("the defensive stands on the portrait, or above the health bar without one", function()
	local T, client = start({ class = "WARRIOR" })
	client:join("party", { member("Kess", { auras = { wall() } }) })
	local one = card(T.HUD.PartyCards, 1, 1)
	local function middle(frame) local l, b, r, t = frame:rect(); return (l + r) / 2, (b + t) / 2 end
	local x, y = middle(one.help.slots.defensive)
	local fx, fy = middle(one.ring)
	near(x, fx, 1); near(y, fy, 1)
	T.Settings.Set("group.portrait", false)
	local l, b, r = one.help.slots.defensive:rect()
	assert(b >= select(4, one.Health:rect()), "on the health bar")
	assert(r <= select(3, one:rect()) - T.dp(44) and l > one.nameText:rect(), "on the number")
	noErrors(client)
end)

test("only those who can heal over time get buttons for it", function()
	local T, client = start({ class = "WARRIOR" })
	client:join("raid", { member("Kess", { auras = { renew(), wall() } }) })
	local one = card(T.HUD.RaidCards, 1, 1)
	equal(#one.help.groups, 0)
	equal(one.help.slots.defensive:IsShown(), true)
	noErrors(client)
end)

test("each healing sign can be turned off, and a change waits while auras are hidden", function()
	local T, client = start({ class = "PRIEST" })
	client:join("raid", { member("Kess", { auras = { curse(), renew(), wall() } }) })
	local one = card(T.HUD.RaidCards, 1, 1)
	local signs = {
		["group.dispel"] = function() return edge(one) ~= nil end,
		["group.hots"] = function() return #shown(one.help) == 1 end,
		["group.defensive"] = function() return one.help.slots.defensive:IsShown() end,
	}
	for key, on in pairs(signs) do
		equal(on(), true, key)
		T.Settings.Set(key, false)
		equal(on(), false, key)
		equal(one.auras.slot:IsShown(), true, "the icon of the debuff stays")
		client.combat, client.secretAuras = true, true
		T.Settings.Set(key, true)
		equal(on(), false, key .. " waits")
		client.combat, client.secretAuras = false, false
		client:event("PLAYER_REGEN_ENABLED")
		client:update(0.1)
		equal(on(), true, key .. " after the fight")
	end
	noErrors(client)
end)
