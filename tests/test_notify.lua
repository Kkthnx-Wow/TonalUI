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
