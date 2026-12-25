-- Notifications: cards at the top, the list beside quick settings, and the dot on the status bar.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	if options.before then options.before(client) end
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return T, client, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

-- Our cards that can be seen, from the top down.
local function cards(env)
	local list = {}
	for _, card in ipairs(env.TonalUINotifications.children) do
		if card:IsVisible() and card.entry then list[#list + 1] = card end
	end
	table.sort(list, function(a, b) return select(4, a:rect()) > select(4, b:rect()) end)
	return list
end

local function rows(env)
	local list = {}
	local function walk(w)
		for _, child in ipairs(w.children or {}) do
			if child.entry and child:IsVisible() and child.age then list[#list + 1] = child end
			walk(child)
		end
	end
	walk(env.TonalUIShade)
	return list
end

local function wait(client, seconds)
	for _ = 1, seconds * 10 do client:update(0.1) end
end

local function dot(T, env)
	for _, child in ipairs(env.TonalUIStatusBar.children) do
		for _, part in ipairs(child.children) do
			if part.kind == "Texture" and part.role == "danger" then return child end
		end
	end
end

test("a whisper shows a card below the status bar, which goes after a while and stays in the list", function()
	local T, client, env = start()
	client:event("CHAT_MSG_WHISPER", "are you coming along?", "Aelwyn")
	client:settle()
	local shown = cards(env)
	equal(#shown, 1)
	local card = shown[1]
	equal(card.title.text, "Aelwyn")
	equal(card.text.text, "are you coming along?")
	local l, b, r, t = card:rect()
	local _, barBottom = env.TonalUIStatusBar:rect()
	near(barBottom - t, T.dp(8), 0.5, "gap below the status bar")
	near((l + r) / 2, client.width / 2, 0.5, "in the middle")
	for _, part in ipairs({ card.title, card.text, card.disc, card.close }) do
		local pl, pb, pr, pt = part:rect()
		assert(pl >= l and pr <= r and pb >= b and pt <= t, "leaves the card")
	end
	equal(dot(T, env):IsVisible(), true)
	wait(client, 7)
	equal(#cards(env), 0)
	-- Opening quick settings shows the list beside it, and the dot goes.
	client:click(env.TonalUIQuickToggle)
	client:settle()
	local list = rows(env)
	equal(#list, 1)
	equal(list[1].title.text, "Aelwyn")
	equal(dot(T, env):IsVisible(), false)
	local _, _, sr = env.TonalUIShade:rect()
	local ql = env.TonalUIQuick:rect()
	assert(sr <= ql, "the list lies on quick settings")
	equal(env.TonalUIQuick.autoHideWith[1], env.TonalUIQuickToggle)
	equal(env.TonalUIQuick.autoHideWith[2], env.TonalUIShade)
	noErrors(client)
end)

test("three cards at most, the next waits, and the pointer keeps a card", function()
	local T, client, env = start()
	for i = 1, 4 do client:event("CHAT_MSG_WHISPER", "hello " .. i, "Friend" .. i) end
	wait(client, 1)
	local shown = cards(env)
	equal(#shown, 3)
	equal(shown[1].title.text, "Friend1")
	local _, b1 = shown[1]:rect()
	local _, _, _, t2 = shown[2]:rect()
	near(b1 - t2, T.dp(8), 0.5, "gap between cards")
	client:click(shown[1])
	wait(client, 1)
	shown = cards(env)
	equal(#shown, 3)
	equal(shown[1].title.text, "Friend2")
	equal(shown[3].title.text, "Friend4")
	-- The pointer on the top card keeps it, the others go.
	client.cursorX, client.cursorY = shown[1]:GetCenter()
	wait(client, 8)
	shown = cards(env)
	equal(#shown, 1)
	equal(shown[1].title.text, "Friend2")
	client.cursorX, client.cursorY = 10, 10
	wait(client, 3)
	equal(#cards(env), 0)
	noErrors(client)
end)

test("in a fight only urgent ones show, and with do not disturb none", function()
	local T, client, env = start()
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	client:event("CHAT_MSG_WHISPER", "hi", "Kess")
	client:event("READY_CHECK", "Torvald", 30)
	client:settle()
	local shown = cards(env)
	equal(#shown, 1)
	equal(shown[1].title.text, "Ready check")
	equal(shown[1].text.text, "From Torvald")
	equal(#T.Notify.List(), 2)
	-- The list changes in a fight while it is open.
	client:click(env.TonalUIQuickToggle)
	client:settle()
	client:event("PARTY_INVITE_REQUEST", "Aelwyn")
	client:settle()
	equal(#rows(env), 3)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	env.TonalUIQuickToggle:Click()
	wait(client, 8)
	client.shell.quiet = true
	client:event("READY_CHECK", "Torvald", 30)
	client:settle()
	equal(#cards(env), 0)
	equal(#T.Notify.List(), 4)
	noErrors(client)
end)

test("while quick settings is open the list tells it, and no card falls on the screen", function()
	local T, client, env = start()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	client:event("READY_CHECK", "Torvald", 30)
	client:settle()
	equal(#rows(env), 1)
	equal(#cards(env), 0)
	env.TonalUIQuickToggle:Click()
	wait(client, 1)
	equal(#cards(env), 0, "it was read in the list")
	client:event("READY_CHECK", "Torvald", 30)
	client:settle()
	equal(#cards(env), 1)
	noErrors(client)
end)

test("a ready check of the player's own is not told, and units are only compared where the game allows it", function()
	local T, client, env = start()
	env.UnitIsUnit = function(a, b) return a == "player" and b == "Tester" or a == "Tester" and b == "player" end
	client:event("READY_CHECK", "Tester", 30)
	client:settle()
	equal(#cards(env), 0)
	env.C_Secrets.CanCompareUnitTokens = function() return false end
	env.UnitIsUnit = function() error("not allowed to ask") end
	client:event("READY_CHECK", "Torvald", 30)
	client:settle()
	equal(#cards(env), 1)
	-- The game may not say so for a name. Their own is still known, by first name or both.
	client.units.player.name, client.units.player.surname = "Tester", "Duskmantle"
	for _, name in ipairs({ "Tester", "Tester Duskmantle", "Tester-Duskmantle" }) do
		client:event("READY_CHECK", name, 30)
		client:settle()
		equal(#T.Notify.List(), 1, name)
	end
	client:event("READY_CHECK", "Tester Vale", 30)
	client:settle()
	equal(#T.Notify.List(), 2)
	client:join("party", { { name = "Aelwyn", class = "MAGE", kind = "MANA", level = 60, health = 5, most = 5, power = 1, mostPower = 1, reaction = 5, player = true } })
	T.People.Group()
	noErrors(client)
end)

test("names and texts that the game hides are left out", function()
	local T, client, env = start()
	client:event("CHAT_MSG_WHISPER", Fake.hide("secret"), Fake.hide("Someone"))
	client:event("READY_CHECK", Fake.hide("Someone"), 30)
	client:settle()
	local shown = cards(env)
	equal(shown[1].title.text, "Whisper")
	equal(shown[1].text.text, "")
	equal(shown[2].text.text, "")
	noErrors(client)
end)

test("mail, gear and bags tell of a change, not of how things stood", function()
	local T, client, env = start({ shell = { mail = true, senders = { "Torvald" } } })
	client:event("UPDATE_PENDING_MAIL")
	equal(#T.Notify.List(), 0, "mail that was there at login")
	client.shell.mail = false
	client:event("UPDATE_PENDING_MAIL")
	client.shell.mail = true
	client:event("UPDATE_PENDING_MAIL")
	equal(T.Notify.List()[1].title, "New mail")
	equal(T.Notify.List()[1].text, "From Torvald")
	client.shell.worn[5] = { 10, 60 }
	client:event("UPDATE_INVENTORY_DURABILITY")
	client:event("UPDATE_INVENTORY_DURABILITY")
	equal(#T.Notify.List(), 2)
	equal(T.Notify.List()[1].text, "17% durability left")
	client.shell.bags = { [0] = { 2, 20 }, [1] = { 0, 14 } }
	client:event("BAG_UPDATE_DELAYED")
	equal(T.Notify.List()[1].title, "Bags almost full")
	client.shell.bags = { [0] = { 0, 20 }, [1] = { 0, 14 } }
	client:event("BAG_UPDATE_DELAYED")
	client:event("BAG_UPDATE_DELAYED")
	equal(T.Notify.List()[1].title, "Bags full")
	equal(#T.Notify.List(), 4)
	noErrors(client)
end)

test("each kind can be turned off, and a row or all can be cleared", function()
	local T, client, env = start({ set = { ["notify.whisper"] = false } })
	client:event("CHAT_MSG_WHISPER", "hi", "Kess")
	client:event("PLAYER_LEVEL_UP", 41)
	client:settle()
	equal(#T.Notify.List(), 1)
	equal(T.Notify.List()[1].title, "Level 41")
	client:event("LFG_PROPOSAL_SHOW")
	client:click(env.TonalUIQuickToggle)
	client:settle()
	local list = rows(env)
	equal(#list, 2)
	client:click(list[1].close)
	equal(#rows(env), 1)
	client:click(client:button("Clear all"))
	equal(#rows(env), 0)
	equal(#T.Notify.List(), 0)
	noErrors(client)
end)

test("a change to the HUD in a fight is told once, unless the settings window says it", function()
	local T, client, env = start()
	client.combat = true
	T.Settings.Set("frame.portrait", false)
	T.Settings.Set("frame.portrait", true)
	equal(#T.Notify.List(), 1)
	equal(T.Notify.List()[1].text, "Portrait")
	wait(client, 1)
	equal(#cards(env), 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client.combat = true
	T.Window.Open()
	T.Settings.Set("frame.portrait", false)
	equal(#T.Notify.List(), 1)
	noErrors(client)
end)

test("a ready check the player starts is not told", function()
	local T, client = start()
	client:event("READY_CHECK", "player", 30)
	equal(#T.Notify.List(), 0)
	noErrors(client)
end)

test("the frame that keeps quick settings open is only as high as the list", function()
	local T, client, env = start()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	local sheetHigh = env.TonalUIShade:GetHeight()
	assert(sheetHigh < env.TonalUIQuick:GetHeight() / 2, "empty list, short frame")
	noErrors(client)
end)

test("cards can stand at the top right, and fit in every language and size", function()
	for _, locale in ipairs({ "enUS", "deDE", "ruRU", "zhCN" }) do
		for _, scale in ipairs({ 0.8, 1.4 }) do
			local T, client, env = start({ locale = locale, set = { ["size.scale"] = scale, ["notify.place"] = "right" } })
			client.shell.worn[5] = { 10, 60 }
			client:event("UPDATE_INVENTORY_DURABILITY")
			client:event("CHAT_MSG_WHISPER", ("a long message that wraps over more than two lines of the card "):rep(3), "Aelwyn")
			client:settle()
			for _, card in ipairs(cards(env)) do
				local l, b, r, t = card:rect()
				near(client.width - r, T.dp(8), 0.5, "right edge")
				for _, part in ipairs({ card.title, card.disc, card.close }) do
					local pl, pb, pr, pt = part:rect()
					assert(pl >= l and pr <= r and pb >= b and pt <= t, locale .. " at " .. scale .. ": leaves the card")
				end
				local _, tb = card.title:rect()
				assert(tb >= b, "the title leaves the card")
			end
			client:click(env.TonalUIQuickToggle)
			client:settle()
			local sl, sb = env.TonalUIShade:rect()
			for _, row in ipairs(rows(env)) do
				local l, b, r = row:rect()
				assert(l >= sl and b >= sb, locale .. " at " .. scale .. ": a row leaves the list")
				local tl, _, tr = row.title:rect()
				local _, _, ar = row.age:rect()
				assert(tr <= select(1, row.age:rect()) + 0.5 or row.title:GetStringWidth() <= tr - tl, "the title runs into the age")
				assert(ar <= r, "the age leaves the row")
			end
			noErrors(client)
		end
	end
end)

test("in a raid the cards keep clear of its cards, at every size, and stay where they were without one", function()
	local function raid(n)
		local list = {}
		for i = 1, n do list[i] = { name = "M" .. i, surname = "Vale", class = "WARRIOR", kind = "RAGE", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 5, player = true, group = math.ceil(i / 5) } end
		return list
	end
	for _, height in ipairs({ 1080, 1440 }) do
		for _, scale in ipairs({ 1, 1.2, 1.4 }) do
			local where = height .. " at " .. scale
			local T, client, env = start({ height = height, set = { ["size.scale"] = scale } })
			local holder = env.TonalUINotifications
			local middle, _, _, top = holder:rect()
			near(middle, (client.width - holder:GetWidth()) / 2, 1, where)
			local function post() for _ = 1, 3 do T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "From x" }) end client:settle() end
			client:join("raid", raid(40)); client:settle()
			client.combat = true
			post()
			client.combat = false
			local on = cards(env)
			-- Under the raid there is less room, so fewer show at once there and the others wait.
			local fits = scale == 1.4 and 2 or 3
			equal(#on, fits, where)
			local count = 0
			for _, header in ipairs(T.HUD.RaidCards.headers) do
				for i = 1, 5 do
					local one = header:GetAttribute("child" .. i)
					local l, b, r, t = one:rect()
					count = count + 1
					for _, card in ipairs(on) do
						local cl, cb, cr, ct = card:rect()
						assert(cl >= r or cr <= l or ct <= b or cb >= t, where .. ": a card lies on the raid")
						assert(ct <= client.height - T.Shell.Top() and cb >= 0 and cl >= 0 and cr <= client.width, where .. ": it leaves the screen")
					end
				end
			end
			equal(count, 40)
			local function clear(l, b, r, t, words)
				for _, card in ipairs(on) do
					local cl, cb, cr, ct = card:rect()
					assert(cl >= r or cr <= l or ct <= b or cb >= t, where .. ": a card lies on " .. words)
				end
			end
			for _, mover in ipairs(T.HUD.Movers) do
				if mover.id == "buffs" or mover.id == "minimap" then
					local l, b, w, h = T.HUD.Rect(mover)
					clear(l, b, l + w, b + h, mover.id)
				end
			end
			for _, mover in ipairs(T.HUD.Movers) do
				if mover.id == "player" or mover.id == "target" or mover.id == "castbar" then
					local l, b, w, h = T.HUD.Rect(mover)
					clear(l, b, l + w, b + h + (mover.id == "target" and T.HUD.CastRoom() or 0), mover.id)
				end
			end
			-- At size 1 there is room beside the raid, so they stay at the top.
			if scale == 1 then near(select(4, holder:rect()), top, 1, where) end
			client:event("PLAYER_REGEN_ENABLED")
			while cards(env)[1] do client:click(cards(env)[1].close); client:settle() end
			-- With a focus they keep clear of its card and castbar too.
			client.units.focus = { name = "Focus", class = "MAGE", kind = "MANA", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 5, player = true }
			client:event("PLAYER_FOCUS_CHANGED"); client:settle()
			post()
			on = cards(env)
			assert(#on >= 1 and #on <= fits, where)
			local fl, fb, fr, ft = T.HUD.FocusSpace()
			clear(fl, fb, fr, ft, "the focus")
			while cards(env)[1] do client:click(cards(env)[1].close); client:settle() end
			client:join(nil); client:event("GROUP_ROSTER_UPDATE"); client:update(0.1); client:settle()
			local l, _, _, t = holder:rect()
			near(l, middle, 1, where); near(t, top, 1, where)
			noErrors(client)
		end
	end
end)

test("under a raid the cards go beside the bosses, and beside a raid that was moved they stay in the middle", function()
	local function raid() local list = {}; for i = 1, 40 do list[i] = { name = "M" .. i, surname = "Vale", class = "WARRIOR", kind = "RAGE", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 5, player = true, group = math.ceil(i / 5) } end return list end
	local T, client, env = start({ set = { ["size.scale"] = 1.4 } })
	client:join("raid", raid()); client:settle()
	client:bosses({ { name = "Boss", class = "WARRIOR", kind = "RAGE", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 2 } })
	T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "From x" }); client:settle()
	local _, _, right = cards(env)[1]:rect()
	assert(right <= (T.HUD.Rect(T.HUD.BossCards.mover)), "on the bosses")
	noErrors(client)
	-- At the bottom of the screen the raid is far away.
	for _, scale in ipairs({ 1, 1.4 }) do
		T, client, env = start({ set = { ["size.scale"] = scale } })
		T.Settings.SetPosition("raid", "BOTTOMLEFT", 20, 20); T.Fire("PlacesChanged"); client:settle()
		client:join("raid", raid()); client:settle()
		T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "From x" }); client:settle()
		local l, _, _, t = cards(env)[1]:rect()
		near(l, (client.width - T.dp(360)) / 2, 1); near(t, client.height - T.Shell.Top() - T.dp(8), 1)
		noErrors(client)
	end
	-- A card that shows does not jump when the raid comes.
	T, client, env = start({ set = { ["size.scale"] = 1.4, ["notify.time"] = 10 } })
	T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "From x" }); wait(client, 1)
	local first = cards(env)[1]
	local l, _, _, t = first:rect()
	client:join("raid", raid()); client:event("GROUP_ROSTER_UPDATE"); wait(client, 1)
	T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "From x" }); wait(client, 1)
	equal(#cards(env), 2)
	near(first:rect(), l, 0.5); near(select(4, first:rect()), t, 0.5)
	noErrors(client)
	-- The game may hide where a card stands. The notification comes all the same.
	T, client, env = start({ set = { ["size.scale"] = 1.4 } })
	client:join("raid", raid()); client:settle()
	for _, header in ipairs(T.HUD.RaidCards.headers) do
		for i = 1, 5 do header:GetAttribute("child" .. i).GetLeft = function() return Fake.hide(40) end end
	end
	T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "From x" }); client:settle()
	equal(#cards(env), 1)
	noErrors(client)
end)

-- A raid of so many, for the place of the cards.
local function many(n)
	local list = {}
	for i = 1, n do list[i] = { name = "M" .. i, surname = "Vale", class = "WARRIOR", kind = "RAGE", level = 60, health = 500, most = 1000, power = 10, mostPower = 100, reaction = 5, player = true, group = math.ceil(i / 5) } end
	return list
end

test("three cards with two lines of text have room above a raid that was moved", function()
	local T, client, env = start({ set = { ["notify.time"] = 10 } })
	-- The raid begins 240 below the upper edge of the cards: enough for three with one line, not with two.
	local _, _, _, start = env.TonalUINotifications:rect()
	local function raidTop()
		local high = 0
		for _, header in ipairs(T.HUD.RaidCards.headers) do
			for i = 1, 5 do local card = header:GetAttribute("child" .. i); if card and card:IsVisible() then high = math.max(high, (select(4, card:rect()))) end end
		end
		return high
	end
	T.Settings.SetPosition("raid", "BOTTOM", 0, 100); T.Fire("PlacesChanged")
	client:join("raid", many(40)); client:settle()
	T.Settings.SetPosition("raid", "BOTTOM", 0, 100 + math.floor(start - 240 - raidTop()))
	for _, mover in ipairs(T.HUD.Movers) do if mover.id == "raid" then mover.update() end end
	T.Fire("PlacesChanged"); client:settle()
	near(raidTop(), start - 240, 1.5)
	local long = ("Words that go on and on. "):rep(8)
	for i = 1, 3 do T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Card " .. i, text = long }) end
	wait(client, 1)
	local on = cards(env)
	assert(on[1]:GetHeight() > T.dp(70), "two lines")
	for _, card in ipairs(on) do
		local cl, cb, cr, ct = card:rect()
		for _, header in ipairs(T.HUD.RaidCards.headers) do
			for i = 1, 5 do
				local l, b, r, t = header:GetAttribute("child" .. i):rect()
				assert(cl >= r or cr <= l or ct <= b or cb >= t, "a card lies on the raid")
			end
		end
	end
	noErrors(client)
end)

test("under a raid as many show as fit above the cards of player and target, and the next comes when one goes", function()
	local T, client, env = start({ set = { ["size.scale"] = 1.4, ["notify.time"] = 10 } })
	client:join("raid", many(40)); client:settle()
	local long = ("Words that go on and on. "):rep(8)
	for i = 1, 4 do T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Card " .. i, text = long }) end
	wait(client, 1)
	equal(#cards(env), 2)
	for _, mover in ipairs(T.HUD.Movers) do
		if mover.id == "player" or mover.id == "target" then
			local l, b, w, h = T.HUD.Rect(mover)
			for _, card in ipairs(cards(env)) do
				local cl, cb, cr = card:rect()
				assert(cl >= l + w or cr <= l or cb >= b + h + (mover.id == "target" and T.HUD.CastRoom() or 0), "on the card or the castbar of " .. mover.id)
			end
		end
	end
	client:click(cards(env)[1].close); wait(client, 1)
	equal(#cards(env), 2, "the third in place of the first")
	noErrors(client)
end)

test("the place is chosen once for many events, and again when a focus or a boss comes", function()
	local T, client, env = start({ set = { ["size.scale"] = 1.4 } })
	client:join("raid", many(40)); client:settle()
	local holder, times = env.TonalUINotifications, 0
	local set = holder.SetPoint
	holder.SetPoint = function(...) times = times + 1; return set(...) end
	for _ = 1, 10 do client:event("GROUP_ROSTER_UPDATE") end
	client:update(0.1)
	equal(times, 1)
	client:event("PLAYER_FOCUS_CHANGED"); client:event("INSTANCE_ENCOUNTER_ENGAGE_UNIT"); client:event("GROUP_ROSTER_UPDATE"); client:update(0.1)
	equal(times, 2)
	client:event("PLAYER_FOCUS_CHANGED"); client:update(0.1); equal(times, 3)
	client:event("INSTANCE_ENCOUNTER_ENGAGE_UNIT"); client:update(0.1); equal(times, 4)
	noErrors(client)
end)

test("a toast of the game does not jump when the raid grows, and the place is right once it is gone", function()
	local T, client, env = start({ set = { ["size.scale"] = 1.4 } })
	local holder = env.TonalUINotifications
	local _, _, _, top = holder:rect()
	local toast = client:lootToast("Fang of the Wolf")
	client:update(0.1)
	local _, _, _, t = toast:rect()
	client:join("raid", many(40)); client:update(0.1)
	near(select(4, toast:rect()), t, 0.5, "it jumped"); near(select(4, holder:rect()), top, 0.5)
	-- A card of ours that comes meanwhile does not move it either, except down below the card.
	T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "" }); client:update(0.1)
	near(select(4, holder:rect()), top, 0.5)
	T.Notify.Remove(T.Notify.List()[1]); client:settle()
	near(select(4, holder:rect()), top, 0.5)
	toast:Hide(); env.AlertFrame:UpdateAnchors(); client:update(0.1)
	assert(select(4, holder:rect()) < top - 100, "still over the raid")
	noErrors(client)
end)

test("a card that fades stays where it is, and the place changes after it", function()
	local T, client, env = start({ set = { ["size.scale"] = 1.4, ["notify.time"] = 10 } })
	local holder = env.TonalUINotifications
	local _, _, _, top = holder:rect()
	T.Notify.Post({ kind = "ready", icon = "check", urgent = true, title = "Ready check", text = "" }); wait(client, 1)
	client:join("raid", many(40)); client:update(0.1)
	T.Notify.Remove(T.Notify.List()[1])
	near(select(4, holder:rect()), top, 0.5, "while it fades")
	client:settle()
	assert(select(4, holder:rect()) < top - 100, "still over the raid")
	noErrors(client)
end)

test("an entry that is taken away takes its card with it, and the next in line comes", function()
	local T, client, env = start({ set = { ["notify.time"] = 10 } })
	local list = {}
	for i = 1, 4 do list[i] = { kind = "ready", icon = "check", urgent = true, title = "Card " .. i, text = "" }; T.Notify.Post(list[i]) end
	wait(client, 1)
	equal(#cards(env), 3)
	T.Notify.Remove(list[2]); wait(client, 1)
	local on = cards(env)
	equal(#on, 3); equal(on[1].entry, list[1]); equal(on[2].entry, list[3]); equal(on[3].entry, list[4])
	-- One that is gone already, and none at all.
	T.Notify.Remove(list[2]); T.Notify.Remove(nil); wait(client, 1)
	equal(#cards(env), 3); equal(#T.Notify.List(), 3)
	for _, entry in ipairs({ list[4], list[1], list[3] }) do T.Notify.Remove(entry) end
	wait(client, 1)
	equal(#cards(env), 0); equal(#T.Notify.List(), 0)
	noErrors(client)
end)

test("without notifications quick settings works as before", function()
	local T, client, env = start({ set = { ["notify.on"] = false } })
	equal(env.TonalUIShade, nil)
	equal(env.TonalUINotifications, nil)
	client:event("CHAT_MSG_WHISPER", "hi", "Kess")
	client:click(env.TonalUIQuickToggle)
	client:settle()
	equal(env.TonalUIQuick:IsVisible(), true)
	equal(#env.TonalUIQuick.autoHideWith, 1)
	noErrors(client)
end)

test("the game's toasts get our card and stand below our cards, downward", function()
	local T, client, env = start()
	client:event("CHAT_MSG_WHISPER", "hi", "Kess")
	wait(client, 1)
	local first = client:lootToast("Fang of the Wolf")
	local second = client:lootToast("Silver Ring")
	wait(client, 1)
	for _, toast in ipairs({ first, second }) do
		equal(toast.Background:IsVisible(), false, "the game's background")
		equal(toast.glow:IsVisible(), false, "the glow that shows again")
		equal(toast.shine:IsVisible(), false, "the shine")
		equal(toast.lootItem.Icon:IsVisible(), true, "the item keeps its picture")
		equal(toast.ItemName:IsVisible(), true)
		equal(T.Toasts.Dressed(toast), true)
	end
	local card = cards(env)[1]
	local _, cb = card:rect()
	-- The game's pool has no order, so the upper one is the first.
	local upper, lower = first, second
	if select(4, second:rect()) > select(4, first:rect()) then upper, lower = second, first end
	local l1, b1, r1, t1 = upper:rect()
	local _, _, _, t2 = lower:rect()
	near(cb - t1, T.dp(8), 0.5, "below our card")
	near(b1 - t2, T.dp(8), 0.5, "the next below the first")
	near((l1 + r1) / 2, client.width / 2, 0.5, "in the middle")
	-- When our card goes, the toasts move up.
	client:click(card)
	wait(client, 2)
	local _, barBottom = env.TonalUIStatusBar:rect()
	local _, _, _, t = upper:rect()
	near(barBottom - t, T.dp(8), 0.5, "under the status bar once our cards are gone")
	-- A toast used again is not dressed twice, and its glow stays away.
	first:Hide()
	local again = client:lootToast("Copper Bar")
	equal(again, first)
	equal(again.glow:IsVisible(), false)
	noErrors(client)
end)

test("with the game's toasts left alone, they keep their look and place", function()
	local T, client, env = start({ set = { ["notify.toasts"] = false } })
	local toast = client:lootToast("Fang of the Wolf")
	equal(toast.Background:IsVisible(), true)
	equal(T.Toasts.Dressed(toast), false)
	local _, b = toast:rect()
	near(b, 128 + 10 + 5, 6, "where the game puts it")
	noErrors(client)
end)

test("a click on a whisper starts the answer, from the card and from the list", function()
	local T, client, env = start()
	client:event("CHAT_MSG_WHISPER", "hi", "Kess")
	client:event("CHAT_MSG_BN_WHISPER", "hey", "|Kq1|k")
	wait(client, 1)
	client:click(cards(env)[1])
	equal(client.tell, "Kess")
	client:click(env.TonalUIQuickToggle)
	client:settle()
	local list = rows(env)
	client:click(list[1])
	equal(client.tell, "bn:|Kq1|k")
	-- A row that does nothing does not light up.
	client:event("PLAYER_LEVEL_UP", 41)
	client:settle()
	equal(rows(env)[1].state.usable, false)
	equal(rows(env)[2].state.usable, true)
	noErrors(client)
end)

test("cards that wait give way to clear all, do not disturb and a fight", function()
	for _, case in ipairs({ "clear", "seen", "quiet", "combat" }) do
		local T, client, env = start()
		for i = 1, 5 do client:event("CHAT_MSG_WHISPER", "hello " .. i, "Friend" .. i) end
		client:event("READY_CHECK", "Torvald", 30)
		wait(client, 1)
		if case == "clear" then T.Notify.Clear()
		elseif case == "seen" then T.Notify.SeeAll()
		elseif case == "quiet" then client.shell.quiet = true
		else client.combat = true end
		client:click(cards(env)[1])
		wait(client, 1)
		local shown = cards(env)
		equal(#shown, case == "combat" and 3 or 2, case)
		if case == "combat" then equal(shown[3].title.text, "Ready check") end
		noErrors(client)
	end
end)

test("a card that was closed early and used again stays its full time", function()
	local T, client, env = start()
	client:event("CHAT_MSG_WHISPER", "one", "Aelwyn")
	wait(client, 2)
	cards(env)[1].close:GetScript("OnClick")(cards(env)[1].close)
	wait(client, 0.5)
	equal(#cards(env), 0)
	client:event("CHAT_MSG_WHISPER", "two", "Borin")
	wait(client, T.Settings.Get("notify.time") - 1)
	-- The time of the first card is over by now, that of the second is not.
	equal(#cards(env), 1)
	wait(client, 5)
	equal(#cards(env), 0)
	noErrors(client)
end)
