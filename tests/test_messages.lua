-- Messages: the whisper logic ported from Missive (Messages/*.lua), with the stand-in client.
local Fake = require("fake")

local function start(options)
	options = options or {}
	local set = { ["messages.on"] = options.on ~= false }
	local client = Fake.new({ saved = { version = 1, profiles = { Default = set } }, addons = options.addons })
	if options.setup then options.setup(client, client.env) end
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client.env.testClient = client
	return client, T, client.env
end

local function messages(T, key)
	local chat = T.Messages.History:Get(key)
	return chat and chat.messages or {}
end

test("Messages is off until turned on, and then stores nothing", function()
	local client, T = start({ on = false })
	equal(T.Messages.IsOn(), false)
	client:whisper("Kess Vale", "hello")
	equal(T.Messages.char, nil)
	equal(client.errors[1], nil)
end)

test("a whisper becomes a conversation, the answer goes in it too", function()
	local client, T, env = start()
	equal(T.Messages.IsOn(), true)
	local heard = 0
	T.Listen("MessagesMESSAGE", function() heard = heard + 1 end)
	client:whisper("Kess Vale", "hello there")
	client:whisper("Kess Vale", "hi!", { sent = true })
	local list = messages(T, "c:kess vale")
	equal(#list, 2)
	equal(list[1].x, "hello there")
	equal(list[2].o, true)
	equal(T.Messages.History:Get("c:kess vale").unread, 1)
	equal(heard, 2)
	equal(client.flashed, 1)
	-- Saved per character.
	equal(env.TonalUIMessagesDB.chats["c:kess vale"].name, "Kess Vale")
	equal(client.errors[1], nil)
end)

test("a game master's whisper is left to the game", function()
	local client, T = start()
	client:whisper("Gm Helper", "hello", { gm = true })
	equal(T.Messages.History:Get("c:gm helper"), nil)
	equal(client.errors[1], nil)
end)

test("a whisper that is secret while chat is locked is read back afterwards", function()
	local client, T = start()
	client:lockChat(true)
	equal(T.Messages.Lock:IsLocked(), true)
	client:whisper("Kess Vale", Fake.hide("in the fight"), { guid = "Player-ROGUE-7" })
	equal(T.Messages.History:Get("c:kess vale"), nil)
	client:lockChat(false)
	client:settle()
	local list = messages(T, "c:kess vale")
	equal(#list, 1)
	equal(list[1].x, "in the fight")
	equal(client.errors[1], nil)
end)

test("sending: to the person of the chat, not when locked, not too long", function()
	local client, T = start()
	local S = T.Messages.Sending
	client:whisper("Kess Vale", "hello")
	equal(S:Send("c:kess vale", "hi back"), true)
	equal(client.said[1].target, "Kess Vale")
	equal(client.said[1].kind, "WHISPER")
	local ok, why = S:Send("c:kess vale", ("x"):rep(256))
	equal(ok, false); equal(why, "long")
	ok, why = S:Send("c:kess vale", "/dance")
	equal(why, "command")
	client:lockChat(true)
	ok, why = S:Send("c:kess vale", "later")
	equal(why, "locked")
	equal(#client.said, 1)
	equal(client.errors[1], nil)
end)

test("a Battle.net whisper is kept under the BattleTag", function()
	local client, T = start({ setup = function(c) c.battleTags[5] = "Mira#1234" end })
	client:bnWhisper(5, "hey")
	local chat = T.Messages.History:Get("b:mira#1234")
	assert(chat, "a chat")
	equal(chat.name, "Mira")
	equal(chat.kind, "battlenet")
	equal(client.errors[1], nil)
end)

test("while Missive is loaded Messages stands down and copies its history once", function()
	local client, T, env = start({ addons = { Missive = true }, setup = function(_, e)
		e.MissiveCharDB = { version = 1, missed = 0, pullouts = { x = 1 },
			chats = { ["c:kess vale"] = { kind = "character", name = "Kess Vale", unread = 0, messages = { { t = 1, x = "old" } } } } }
	end })
	equal(T.Messages.IsOn(), false)
	equal(env.TonalUIMessagesDB.chats["c:kess vale"].messages[1].x, "old")
	equal(env.TonalUIMessagesDB.pullouts, nil)
	-- Missive's own table stays as it was.
	equal(env.MissiveCharDB.pullouts.x, 1)
	assert(env.TonalUIMessagesDB.chats ~= env.MissiveCharDB.chats, "a copy")
	assert(T.Messages.MissiveNote(), "the page says why")
	-- Again at the next login, so what Missive kept meanwhile is not lost...
	env.MissiveCharDB.chats["c:kess vale"].messages[1].x = "newer"
	equal(T.Messages.Import(), true)
	equal(env.TonalUIMessagesDB.chats["c:kess vale"].messages[1].x, "newer")
	-- ...but never once Messages has run on its own.
	env.TonalUIMessagesDB.ran = true
	equal(T.Messages.Import(), false)
	equal(client.errors[1], nil)
end)

test("Messages that ran keeps that, so Missive's history is not copied over it later", function()
	local _, T, env = start()
	equal(env.TonalUIMessagesDB.ran, true)
	equal(T.Messages.History:Get("c:none"), nil)
end)

test("shortcuts and emoji become pictures, on words of their own, never in links", function()
	local _, T = start()
	local E = T.Messages.Emoji
	local heart = E.LIST[27].picture
	assert(heart:find("2764"), "the heart")
	equal(E.Run("<3"), heart)
	equal(E.Run("love you <3"), "love you " .. heart)
	-- The emoji itself, with or without the sign for color, as the Battle.net app sends it.
	equal(E.Run("\226\157\164\239\184\143"), heart)
	equal(E.Run("\226\157\164"), heart)
	assert(E.Run(":D"):find("1f603"), ":D is the big smile")
	assert(E.Run("nice :fire: run"):find("1f525"), "a named one inside text")
	-- Not inside words or addresses.
	equal(E.Run("a:Db"), "a:Db")
	equal(E.Run("12:30"), "12:30")
	equal(E.Run(":unknown:"), ":unknown:")
	-- Other text stays as it was, also other letters of more than one byte.
	equal(E.Run("Grüße ☺ x"), "Grüße ☺ x")
	local shown = T.Messages.Links.Decorate("see https://example.com :) ok", "ff4db8ff")
	assert(shown:find("1f60a"), "the smile")
	assert(shown:find("|Haddon:TonalUI:msg:https://example.com|h", 1, true), "the address stays a link")
end)

test("every emoji has its picture, and every shortcut and sign becomes the right one", function()
	local _, T = start()
	local E = T.Messages.Emoji
	local seen = {}
	for _, entry in ipairs(E.LIST) do
		local file = assert(io.open("Media/Emoji/" .. entry[1] .. ".tga", "rb"), "no picture " .. entry[1])
		equal(#file:read("*a") >= 64 * 64 * 4, true, entry[1]); file:close()
		for i = 2, #entry do
			assert(not seen[entry[i]], "twice: " .. entry[i])
			seen[entry[i]] = true
			assert(not entry[i]:find("|", 1, true), "the game's own sign: " .. entry[i])
			equal(E.Preview("so " .. entry[i] .. " then"), "so " .. entry.picture .. " then")
		end
	end
	equal(E.Preview("\226\154\148\239\184\143"), "|T" .. E.PATH .. "2694.tga:0|t")
	equal(E.Preview("http://a.b and 1/2"), "http://a.b and 1/2")
end)

test("the picker puts the shortcut in the field, and Escape closes it first", function()
	local client, T, env = start()
	client:whisper("Kess Vale", "hi")
	T.Messages.Window.Open("c:kess vale", true)
	local box, picker
	for _, c in ipairs(env.TonalUIMessages.children) do
		if c.box then box, picker = c.box, c.picker end
	end
	box:SetText("hi")
	picker:Show()
	picker.cells[27].scripts.OnClick(picker.cells[27])
	equal(box:GetText(), "hi <3 ")
	box.scripts.OnEscapePressed(box)
	equal(picker:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("a whisper rings our chime, or the game's sound when that is chosen", function()
	local client, T = start()
	client:whisper("Kess Vale", "one")
	assert(tostring(client.rings[#client.rings]):find("Message.ogg"), "our chime")
	T.Settings.Set("messages.tone", "game")
	local before = #client.rings
	client.time = client.time + 5
	client:whisper("Kess Vale", "two")
	-- The game rings only for a first whisper or after a long quiet, so here it is the game's
	-- sound, played by Messages.
	equal(#client.rings, before + 1)
	equal(client.rings[#client.rings], client.env.SOUNDKIT.TELL_MESSAGE)
end)

test("the window lists conversations, opens one, marks it read and sends from its field", function()
	local client, T, env = start()
	client:whisper("Kess Vale", "hello there")
	client:whisper("Brann Stone", "need help?")
	local W = T.Messages.Window
	equal(W.Unread(), 2)
	W.Open("c:kess vale", true)
	local frame = env.TonalUIMessages
	equal(frame:IsShown(), true)
	equal(T.Messages.History:Get("c:kess vale").unread, 0)
	equal(W.Unread(), 1)
	equal(W.IsOnScreen(nil, "c:kess vale"), true)
	-- A whisper of the open conversation is read at once.
	client:whisper("Kess Vale", "still there?")
	equal(T.Messages.History:Get("c:kess vale").unread, 0)
	local box
	for _, c in ipairs(frame.children) do
		if c.box then box = c.box end
	end
	box:SetText("on my way")
	box.scripts.OnEnterPressed(box)
	equal(client.said[1].text, "on my way")
	equal(client.said[1].target, "Kess Vale")
	equal(box:GetText(), "")
	equal(client.errors[1], nil)
end)

test("a whisper not on screen posts a notification that opens it; the chat's own stays away", function()
	local client, T, env = start()
	client:whisper("Kess Vale", "psst")
	local entry = T.Notify.List()[1]
	assert(entry, "a notification")
	equal(entry.title, "Kess Vale")
	equal(entry.text, "psst")
	equal(#T.Notify.List(), 1)
	entry.open()
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), true)
	equal(client.errors[1], nil)
end)

test("the status bar shows the unread count and opens the newest", function()
	local client, T, env = start()
	client:whisper("Kess Vale", "one")
	client:whisper("Kess Vale", "two")
	local item
	for _, def in ipairs(T.Shell.Items) do
		if def.id == "messages" then item = def end
	end
	equal(item.read(), "2")
	env.TonalUIMessagesButton.scripts.OnClick(env.TonalUIMessagesButton)
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), true)
	equal(item.read(), "")
	equal(client.errors[1], nil)
end)

test("with Messages off the status bar item stays away", function()
	local _, T = start({ on = false })
	for _, def in ipairs(T.Shell.Items) do
		if def.id == "messages" then equal(def.read(), nil) end
	end
end)

test("an opened conversation shows where the new messages start, and reading stays put", function()
	local client, T = start()
	client:whisper("Kess Vale", "one")
	client:whisper("Kess Vale", "two")
	T.Messages.Window.Open("c:kess vale")
	equal(T.Messages.Window.NewCount(), 2)
	equal(T.Messages.History:Get("c:kess vale").unread, 0)
	equal(client.errors[1], nil)
end)

-- How often the open conversation was drawn, and the message the "New messages" line is above.
local function watchRows(T)
	local seen, build = { count = 0 }, T.Messages.Rows.Build
	T.Messages.Rows.Build = function(messages, from, ...)
		seen.count, seen.from = seen.count + 1, from and from.x
		return build(messages, from, ...)
	end
	return seen
end

test("a whisper in the open conversation draws it once, and the new messages line stays", function()
	local client, T = start()
	client:whisper("Kess Vale", "unread one")
	T.Messages.Window.Open("c:kess vale")
	local seen = watchRows(T)
	client:whisper("Kess Vale", "live A")
	equal(seen.count, 1)
	equal(seen.from, "unread one")
	client:whisper("Kess Vale", "live B")
	equal(seen.count, 2)
	equal(seen.from, "unread one")
	equal(T.Messages.Window.Unread(), 0)
	equal(client.errors[1], nil)
end)

test("a whisper that came while the interface was hidden is read once it is back", function()
	local client, T = start()
	client:whisper("Kess Vale", "one")
	T.Messages.Window.Open("c:kess vale")
	local seen = watchRows(T)
	T.Size.Root:Hide()
	client:whisper("Kess Vale", "two")
	equal(T.Messages.Window.Unread(), 1)
	equal(seen.count, 0)
	T.Size.Root:Show()
	equal(T.Messages.Window.Unread(), 0)
	equal(seen.count, 1)
	equal(seen.from, "two")
	equal(client.errors[1], nil)
end)

local function listed(env)
	local found = {}
	local function walk(frame)
		for _, c in ipairs(frame.children or {}) do
			if c.key and c.title and c.badge and c:IsVisible() then found[#found + 1] = c end
			walk(c)
		end
	end
	walk(env.TonalUIMessages)
	return found
end

local function searchBox(env)
	for _, c in ipairs(env.TonalUIMessages.children) do
		if c.box and c.clear then c.box.client = env.testClient return c.box end
	end
end

local function type_(box, text)
	box:SetText(text)
	if box.scripts.OnTextChanged then box.scripts.OnTextChanged(box, true) end
	box.client:update(0.3)
end

local function withFriends(client)
	client.shell.friends = { { "Kess Vale", "Westfall" }, { "Ilo Marsh", "Ironforge" } }
	client.shell.battle = { { "|Kq1|k", "Torvald", class = "WARRIOR", level = 58, zone = "Duskwood", tag = "Zed#1234" } }
end

test("the search finds conversations, friends, and any name", function()
	local client, T, env = start({ setup = withFriends })
	client:whisper("Kess Vale", "lfg deadmines")
	client:whisper("Brann Stone", "need help?")
	T.Messages.Window.Open()
	equal(#listed(env), 2)
	local box = searchBox(env)
	type_(box, "deadmines")
	equal(listed(env)[1].key, "c:kess vale")
	type_(box, "ilo")
	local rows = listed(env)
	equal(rows[1].key, "c:ilo marsh")
	equal(rows[2].title:GetText(), "Write to ilo")
	type_(box, "zed")
	equal(listed(env)[1].key, "b:zed#1234")
	type_(box, "Kess Vale")
	equal(#listed(env), 1, "no second entry for a known name")
	type_(box, "#9")
	equal(#listed(env), 0)
	equal(client.errors[1], nil)
end)

test("a conversation can be started with someone found, and the first message goes to them", function()
	local client, T, env = start({ setup = withFriends })
	T.Messages.Window.Open()
	type_(searchBox(env), "marsh")
	listed(env)[1]:Click()
	equal(T.Messages.Window.IsOnScreen(nil, "c:ilo marsh"), true)
	equal(searchBox(env):GetText(), "")
	equal(T.Messages.Sending:Send("c:ilo marsh", "hi"), true)
	equal(client.said[1].target, "Ilo Marsh")
	equal(client.errors[1], nil)
end)

test("written to a first name, the window goes along to the whole name with what is being typed", function()
	local client, T, env = start({ setup = withFriends })
	local M = T.Messages
	M.Window.Open()
	type_(searchBox(env), "ilo")
	listed(env)[2]:Click()
	equal(M.Window.IsOnScreen(nil, "c:ilo"), true)
	-- Nothing was sent from here yet, so a line to someone with that first name changes nothing.
	client:whisper("Ilo Stone", "one", { sent = true })
	equal(M.Window.IsOnScreen(nil, "c:ilo"), true)
	equal(M.Sending:Send("c:ilo", "hi"), true)
	M.Sending:SetDraft("c:ilo", "and")
	client:whisper("Brann Stone", "two", { sent = true })
	equal(M.Window.IsOnScreen(nil, "c:ilo"), true)
	client:whisper("Ilo Marsh", "hi", { sent = true })
	equal(M.Window.IsOnScreen(nil, "c:ilo marsh"), true)
	equal(M.Sending:GetDraft("c:ilo marsh"), "and")
	equal(M.Sending:GetDraft("c:ilo"), nil)
	equal(client.errors[1], nil)
end)

test("the people of the group are found too, and cannot be invited again", function()
	local client, T = start({ setup = function(client)
		client.units.party1 = { name = "Mira Dale", class = "MAGE", player = true, level = 31, health = 1, most = 1, power = 1, mostPower = 1, kind = "MANA", reaction = 5 }
		client.units.party2 = { name = "Wolf", player = false, class = "WARRIOR", level = 31, health = 1, most = 1, power = 1, mostPower = 1, kind = "RAGE", reaction = 5 }
		client.group = 2
	end })
	local C = T.Messages.Contacts
	local found = C:Search("dale", 20)
	equal(#found, 1); equal(found[1].key, "c:mira dale"); equal(found[1].person.class, "MAGE")
	equal(T.People.CanInvite(found[1].person), false)
	equal(#C:Search("wolf", 20), 0)
	client.group = 0
	client:event("GROUP_ROSTER_UPDATE")
	equal(#C:Search("dale", 20), 0)
	equal(client.errors[1], nil)
end)

test("an answer with the first name alone joins the conversation of the whole name", function()
	local client, T = start()
	client.fullNames["Player-MAGE-7"] = "Kess Vale"
	client:whisper("Kess Vale", "hi", { sent = true, guid = "Player-MAGE-7" })
	client:whisper("Kess", "hello", { guid = "Player-MAGE-7" })
	equal(#messages(T, "c:kess vale"), 2)
	equal(T.Messages.History:Get("c:kess"), nil)
	-- Another character, whose name only begins the same.
	client.fullNames["Player-MAGE-8"] = "Kessa Vale"
	client:whisper("Kess", "hey", { guid = "Player-MAGE-8" })
	equal(#messages(T, "c:kess"), 1)
	equal(client.errors[1], nil)
end)

test("what could not be delivered comes back into the field", function()
	local client, T, env = start({ setup = withFriends })
	T.Messages.Window.Open()
	type_(searchBox(env), "marsh")
	listed(env)[1]:Click()
	local box
	for _, c in ipairs(env.TonalUIMessages.children) do if c.box and c.send then box = c.box end end
	box:SetText("are you there?")
	box.scripts.OnEnterPressed(box)
	equal(box:GetText(), "")
	client:event("CHAT_MSG_SYSTEM", "No player named 'Ilo Marsh' is currently playing.")
	equal(box:GetText(), "are you there?")
	-- What is being written stays.
	box.scripts.OnEnterPressed(box)
	box:SetText("new words")
	client:event("CHAT_MSG_SYSTEM", "No player named 'Ilo Marsh' is currently playing.")
	equal(box:GetText(), "new words")
	equal(client.errors[1], nil)
end)

test("the field grows with its words, and the messages end above it", function()
	local client, T, env = start({ setup = withFriends })
	client:whisper("Kess Vale", "one")
	T.Messages.Window.Open("c:kess vale")
	local bar
	for _, c in ipairs(env.TonalUIMessages.children) do if c.box and c.send then bar = c end end
	local low, top = bar:GetBottom(), bar:GetTop()
	bar.box:SetText(("some words "):rep(20))
	equal(bar:GetBottom(), low)
	assert(bar:GetTop() > top + 30, "it did not grow")
	assert(bar.box:GetTop() < bar:GetTop() and bar.box:GetBottom() > bar:GetBottom(), "the words leave the field")
	bar.box:SetText("")
	equal(bar:GetTop(), top)
	equal(client.errors[1], nil)
end)

test("the menu of a conversation pins it and moves it to the trash after a question", function()
	local client, T, env = start()
	client:whisper("Kess Vale", "one")
	client.serverTime = client.serverTime + 60
	client:whisper("Brann Stone", "two")
	T.Messages.Window.Open("c:kess vale")
	equal(listed(env)[1].key, "c:brann stone")
	local function pick(row, value)
		row:Click("RightButton")
		equal(env.TonalUIMenu:IsVisible(), true)
		for _, r in ipairs(env.TonalUIMenu.rows) do
			if r:IsShown() and r.value == value then r:Click() return end
		end
		error("no entry " .. value)
	end
	pick(listed(env)[2], "pin")
	equal(listed(env)[1].key, "c:kess vale")
	equal(T.Messages.History:Get("c:kess vale").pinned, true)
	pick(listed(env)[1], "trash")
	equal(T.Messages.History:Folder("c:kess vale"), "inbox", "asks first")
	equal(env.TonalUIDialog.scrim.radius, 16, "the corners of this window")
	env.TonalUIDialog.yes:Click()
	equal(T.Messages.History:Folder("c:kess vale"), "trash")
	equal(T.Messages.History:Get("c:kess vale").pinned, nil)
	equal(#listed(env), 1)
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), false, "it was open, and closed")
	-- Escape closes the window again, not the dialog that is gone.
	local names = table.concat(env.UISpecialFrames, " ")
	assert(names:find("TonalUIMessages"), names)
	equal(names:find("TonalUIDialog"), nil)
	equal(client.errors[1], nil)
end)

test("the menu of a player offers the conversation, not for creatures or the player", function()
	local menus = {}
	local client, T, env = start({ setup = function(_, env)
		env.Menu = { ModifyMenu = function(tag, fn) menus[tag] = fn end }
		env.UnitIsPlayer = function(unit) return unit == "target" end
	end })
	local function offers(tag, context)
		local made
		menus[tag](nil, { CreateDivider = function() end, CreateButton = function(_, words, fn) made = { words, fn } end }, context)
		return made
	end
	local made = offers("MENU_UNIT_TARGET", { unit = "target", name = "Kess", surname = "Vale" })
	equal(made[1], "Open in Messages")
	made[2]()
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), true)
	equal(offers("MENU_UNIT_TARGET", { unit = "mouseover", name = "Wolf" }), nil)
	equal(offers("MENU_UNIT_PLAYER", { name = Fake.hide("Kess") }), nil)
	equal(offers("MENU_UNIT_PLAYER", { name = T.Settings.Me() }), nil)
	equal(client.errors[1], nil)
end)

test("guild members are found too, a friend in the guild once, and changes are heard", function()
	local client, T, env = start({ setup = function(client)
		withFriends(client)
		client.shell.guild = 3
		client.shell.members = { { "Wren Holt", 1, 42, "Elwynn", 1, 1 }, { "Torvald", 1, 58, "Duskwood", 1, 2 } }
	end })
	local C = T.Messages.Contacts
	equal(C:Search("wren", 20)[1].key, "c:wren holt")
	local found = C:Search("torvald", 20)
	equal(#found, 1)
	equal(found[1].key, "b:zed#1234")
	client.shell.members[1][4] = "Westfall"
	equal(C:Person("c:wren holt").zone, "Elwynn", "read once")
	client:event("GUILD_ROSTER_UPDATE")
	equal(C:Person("c:wren holt").zone, "Elwynn", "not at once, the events come in bursts")
	client:update(31)
	equal(C:Person("c:wren holt").zone, "Westfall")
	client.shell.members[1][4] = "Loch Modan"
	client:lockChat(true)
	equal(C:Person("c:wren holt").zone, "Loch Modan")
	equal(client.errors[1], nil)
end)

test("the top says who it is, and its menu invites", function()
	local client, T, env = start({ setup = withFriends })
	client:whisper("Kess Vale", "one")
	T.Messages.Window.Open("c:kess vale")
	local function says(words)
		for _, w in ipairs(client.widgets) do
			if w.GetText and w:GetText() == words and w.parent == env.TonalUIMessages and w:IsVisible() then return true end
		end
	end
	equal(says("Westfall"), true)
	client.shell.friends[1][2] = "Duskwood"
	client:event("FRIENDLIST_UPDATE")
	client:update(6)
	equal(says("Duskwood"), true)
	listed(env)[1]:Click("RightButton")
	env.TonalUIMenu.rows[1]:Click()
	equal(client.invited[1], "Kess Vale")
	equal(client.errors[1], nil)
end)

test("a new whisper measures only itself, and the bubbles stay in order", function()
	local client, T, env = start({ setup = withFriends })
	for i = 1, 60 do client:whisper("Kess Vale", "message " .. i) end
	for i = 1, 20 do client:whisper("Other Number" .. ("x"):rep(i), "hello") end
	T.Messages.Window.Open("c:kess vale")
	local measured, real = 0, T.Messages.Links.Decorate
	T.Messages.Links.Decorate = function(...) measured = measured + 1; return real(...) end
	client:whisper("Kess Vale", "the last one")
	equal(measured, 1)
	local calls, ask = 0, env.C_BattleNet.GetFriendAccountInfo
	env.C_BattleNet.GetFriendAccountInfo = function(i) calls = calls + 1; return ask(i) end
	client:whisper("Kess Vale", "really")
	equal(calls <= env.BNGetNumFriends(), true, "friends are walked once at most")
	local shown = {}
	for _, w in ipairs(client.widgets) do
		if w.shape and w.line and w.text and w:IsVisible() then shown[#shown + 1] = w end
	end
	equal(#shown, 62)
	table.sort(shown, function(a, b) return (select(4, a:rect())) > (select(4, b:rect())) end)
	equal(shown[1].text:GetText(), "message 1"); equal(shown[60].text:GetText(), "message 60"); equal(shown[62].text:GetText(), "really")
	for i = 2, 62 do equal((select(4, shown[i]:rect())) <= (select(2, shown[i - 1]:rect())), true, "bubble " .. i .. " lies on the one before") end
	-- A new size measures all of them again.
	measured = 0
	T.Settings.Set("size.scale", 1.2)
	equal(measured >= 62, true)
	local function sizes()
		local list = {}
		for _, w in ipairs(shown) do list[#list + 1] = ("%s %d %d"):format(w.text:GetText(), w:GetWidth(), w:GetHeight()) end
		table.sort(list)
		return table.concat(list, "\n")
	end
	local after = sizes()
	env.TonalUIMessages:Hide()
	T.Messages.Window.Open("c:kess vale")
	equal(sizes(), after, "as large as when it opens fresh")
	equal(client.errors[1], nil)
end)

test("the button and the key open the window, and the cursor comes a frame later", function()
	local client, T, env = start()
	client:whisper("Kess Vale", "one")
	local file = io.open("Bindings.xml"):read("*a")
	assert(file:find("TonalUIMessagesButton:Click()", 1, true))
	local box
	env.TonalUIMessagesButton:Click()
	for _, c in ipairs(env.TonalUIMessages.children) do if c.picker then box = c.box end end
	equal(box:HasFocus() and true or false, false)
	client:update(0.1)
	equal(box:HasFocus() and true or false, true)
	equal(client.errors[1], nil)
end)

test("a hidden number of friends breaks no conversation", function()
	local client, T, env = start({ setup = withFriends })
	client:whisper("Kess Vale", "one")
	env.BNGetNumFriends = function() return Fake.hide(5), Fake.hide(2) end
	equal(T.Messages.Identity.AccountID("Zed#1234"), nil)
	equal(T.Messages.Identity.FromFriendName("Zed"), nil)
	equal(next(T.Messages.Identity.FriendNames()), nil)
	T.Messages.Window.Open("b:zed#1234")
	equal(client.errors[1], nil)
end)

test("all conversations can be deleted on the chat page, after a question", function()
	local client, T = start()
	client:whisper("Kess Vale", "one"); client:whisper("Other Number", "two")
	T.Messages.Sending:SetDraft("c:kess vale", "not sent")
	T.Messages.Window.Open("c:kess vale")
	T.Window.Open("chat")
	client:click(client:button("Delete all conversations"))
	equal(T.Messages.History:Count(), 2)
	client:click(client:button("Delete"))
	equal(T.Messages.History:Count(), 0)
	equal(client:button("Delete all conversations").state.usable, false)
	equal(T.Messages.Sending:GetDraft("c:kess vale"), nil)
	equal(client.errors[1], nil)
end)

test("a long conversation is drawn in steps, and more of it keeps the place", function()
	local client, T = start()
	for i = 1, 250 do client:whisper("Kess Vale", "message " .. i) end
	local function shown()
		local n, button = 0, nil
		for _, w in ipairs(client.widgets) do
			local words = w.IsVisible and w:IsVisible() and w.text
			if w.line and type(words) == "table" and words.GetText and tostring(words:GetText()):find("^message %d") then n = n + 1 end
			if w.label and w.label.GetText and w.label:GetText() == "Show earlier messages" and w:IsVisible() then button = w end
		end
		return n, button
	end
	T.Messages.History:MarkRead("c:kess vale")
	T.Messages.Window.Open("c:kess vale")
	client:settle()
	local n, button = shown()
	equal(n, 100)
	button:Click()
	client:settle()
	n, button = shown()
	equal(n, 200)
	button:Click()
	client:settle()
	n, button = shown()
	equal(n, 250)
	equal(button, nil)
	equal(client.errors[1], nil)
end)

test("many conversations: the list draws the first, and the rest when scrolled", function()
	local client, T = start()
	for i = 1, 120 do client:whisper("Friend" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)), "hi") end
	T.Messages.Window.Open()
	client:settle()
	local function rows()
		local n = 0
		for _, w in ipairs(client.widgets) do if w.badge and w.time and w:IsVisible() then n = n + 1 end end
		return n
	end
	equal(rows(), 50)
	local list
	for _, w in ipairs(client.widgets) do if w.moved then list = w end end
	list:ScrollTo(1e6, true)
	client:settle()
	assert(rows() >= 100, rows())
	equal(client.errors[1], nil)
end)

-- Three conversations, the newest first: Cole, Brann, Kess.
local function three()
	local client, T, env = start()
	for i, who in ipairs({ "Kess Vale", "Brann Stone", "Cole Marsh" }) do
		client.serverTime = client.serverTime + 60
		client:whisper(who, "hello " .. i)
	end
	T.Messages.Window.Open()
	return client, T, env, T.Messages.Select, T.Messages.History
end

local function pickEntry(env, value)
	for _, row in ipairs(env.TonalUIMenu.rows) do
		if row:IsShown() and row.value == value then row:Click() return end
	end
	error("no entry " .. value)
end

local function snack(client)
	for _, w in ipairs(client.widgets) do
		if w.rise and w.action and w.label and w:IsVisible() then return w end
	end
end

test("several conversations are chosen and moved to the trash, and Undo brings them back", function()
	local client, T, env, S, H = three()
	client.control = true
	listed(env)[1]:Click()
	client.control = false
	equal(S.IsOn(), true)
	equal(S.bar:IsShown(), true)
	equal(searchBox(env):IsVisible(), false, "the bar stands in place of the search")
	-- While choosing a click chooses and opens nothing.
	listed(env)[3]:Click()
	equal(tostring(S.bar.title:GetText()), "2")
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), false)
	equal(listed(env)[1].glyph.icon, "check")
	equal(listed(env)[2].glyph.icon ~= "check", true)
	S.bar.actions.trash:Click()
	equal(env.TonalUIDialog.title:GetText(), "Move 2 conversations to trash?")
	env.TonalUIDialog.cancel:Click()
	equal(S.IsOn(), true, "Cancel keeps what was chosen")
	S.bar.actions.trash:Click()
	env.TonalUIDialog.yes:Click()
	equal(S.IsOn(), false)
	equal(#listed(env), 1)
	equal(H:Folder("c:cole marsh"), "trash")
	equal(T.Messages.Window.Unread(), 1, "nothing in the trash counts as new")
	equal(snack(client).label:GetText(), "Moved to trash")
	snack(client).action:Click()
	equal(#listed(env), 3)
	equal(H:Get("c:cole marsh").unread, 1, "as it was")
	equal(snack(client), nil)
	equal(client.errors[1], nil)
end)

test("the archive and the trash are lists of their own", function()
	local client, T, env, S, H = three()
	H:SetPinned("c:brann stone", true)
	S.Act("archive", { "c:brann stone" })
	equal(#listed(env), 2)
	S.OpenFolders(S.bar)
	pickEntry(env, "archived")
	equal(S.head:IsShown(), true)
	equal(S.head.title:GetText(), "Archive")
	equal(#listed(env), 1)
	equal(listed(env)[1].key, "c:brann stone")
	-- Its picture chooses it too.
	listed(env)[1]:Click("RightButton")
	pickEntry(env, "unarchive")
	equal(#listed(env), 0)
	S.head.back:Click()
	equal(#listed(env), 3)
	equal(H:Get("c:brann stone").pinned, nil)
	-- A search finds the archive, not the trash.
	S.Act("archive", { "c:brann stone" })
	S.Act("trash", { "c:cole marsh" })
	env.TonalUIDialog.yes:Click()
	type_(searchBox(env), "hello")
	equal(#listed(env), 3, "two conversations and the offer to write to that name")
	type_(searchBox(env), "")
	-- Emptying the trash asks, and is for good.
	S.Open("trash")
	S.OpenFolders(S.head.more)
	pickEntry(env, "empty")
	env.TonalUIDialog.yes:Click()
	equal(H:Get("c:cole marsh"), nil)
	equal(#listed(env), 0)
	equal(env.TonalUIMessages.none:GetText(), "The trash is empty")
	-- Next time the window begins with the list.
	env.TonalUIMessages:Hide()
	T.Messages.Window.Open()
	equal(S.folder, "inbox")
	equal(#listed(env), 1)
	equal(client.errors[1], nil)
end)

test("a new whisper brings a conversation back, a notice of the game does not", function()
	local client, T, env, S, H = three()
	S.Open("trash")
	for _, key in ipairs({ "c:kess vale", "c:cole marsh" }) do H:Move(key, "trash") end
	equal(#listed(env), 2)
	S.Begin("c:kess vale")
	client:whisper("Kess Vale", "still there?")
	equal(H:Folder("c:kess vale"), "inbox")
	equal(#H:Get("c:kess vale").messages, 2, "with all that was said")
	equal(S.Has("c:kess vale"), false, "no longer chosen")
	H:Add({ kind = "character", key = "c:cole marsh", name = "Cole Marsh" }, { t = client.serverTime, x = "not online", n = true })
	equal(H:Folder("c:cole marsh"), "trash")
	-- One that is opened from outside shows in the list it lies in.
	T.Messages.Window.Open("c:brann stone")
	equal(S.folder, "inbox")
	equal(client.errors[1], nil)
end)

test("the trash is emptied after 30 days, and what else is saved stays", function()
	local client, T = start()
	local H, now = T.Messages.History, client.serverTime
	local function chat(name, more)
		local entry = { kind = "character", name = name, unread = 0, messages = { { t = 5, x = "old" } } }
		for k, v in pairs(more or {}) do entry[k] = v end
		return entry
	end
	H:Load({ version = 1, missed = 0, chats = { ["c:old"] = chat("Old", { trashed = now - 31 * 86400 }), ["c:new"] = chat("New", { trashed = now - 29 * 86400 }),
		["c:put"] = chat("Put", { archived = true }), ["c:bad"] = chat("Bad", { trashed = "yes" }) } })
	equal(H:Get("c:old"), nil)
	equal(H:Folder("c:new"), "trash")
	equal(H:Folder("c:put"), "archived")
	equal(H:Folder("c:bad"), "inbox")
	equal(H:Count(), 3)
	equal(client.errors[1], nil)
end)

test("a conversation can count as unread again, and then closes", function()
	local client, T, env, S, H = three()
	T.Messages.Window.Open("c:kess vale")
	equal(H:Get("c:kess vale").unread, 0)
	S.Act("unread", { "c:kess vale" })
	equal(H:Get("c:kess vale").unread, 1)
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), false)
	S.OpenFolders(S.bar)
	pickEntry(env, "read")
	equal(T.Messages.Window.Unread(), 0)
	-- Select all, then pin: the bar offers to unpin once all are.
	S.Begin()
	equal(S.bar.actions.pin.state.usable, false, "nothing is chosen yet")
	S.bar.more:Click()
	pickEntry(env, "all")
	equal(tostring(S.bar.title:GetText()), "3")
	S.bar.actions.pin:Click()
	S.Begin("c:kess vale")
	equal(S.bar.actions.unpin:IsShown(), true)
	equal(S.bar.actions.pin:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("a whisper that comes while a question is open is not lost", function()
	local client, T, env, S, H = three()
	S.Act("trash", { "c:kess vale", "c:cole marsh" })
	client:whisper("Kess Vale", "wait!")
	env.TonalUIDialog.yes:Click()
	equal(H:Folder("c:kess vale"), "inbox")
	equal(H:Folder("c:cole marsh"), "trash")
	S.Open("trash")
	S.Act("delete", { "c:cole marsh" })
	client:whisper("Cole Marsh", "me too")
	env.TonalUIDialog.yes:Click()
	equal(H:Folder("c:cole marsh"), "inbox")
	-- Undo does not put one away again that has something new.
	S.Open("inbox")
	H:Move("c:cole marsh", "archived")
	S.Act("unarchive", { "c:cole marsh" })
	client:whisper("Cole Marsh", "hello?")
	snack(client).action:Click()
	equal(H:Folder("c:cole marsh"), "inbox")
	equal(client.errors[1], nil)
end)

test("one from the archive can be chosen in a search, and is not pinned there", function()
	local client, T, env, S, H = three()
	H:Move("c:kess vale", "archived")
	type_(searchBox(env), "kess")
	S.Begin("c:kess vale")
	equal(S.Has("c:kess vale"), true)
	equal(S.bar.actions.pin.state.usable, false)
	S.Toggle("c:brann stone")
	S.Act("pin", { "c:kess vale", "c:brann stone" })
	equal(H:Get("c:kess vale").pinned, nil)
	equal(H:Get("c:brann stone").pinned, true)
	equal(client.errors[1], nil)
end)

test("what is done elsewhere leaves the open conversation alone, and a draft goes with its conversation", function()
	local client, T, env, S, H = three()
	local W = T.Messages.Window
	W.Open("c:kess vale")
	S.Open("archived")
	H:Move("c:cole marsh", "archived")
	S.Act("unarchive", { "c:cole marsh" })
	equal(W.IsOnScreen(nil, "c:kess vale"), true)
	S.Act("pin", { "c:kess vale" })
	equal(W.IsOnScreen(nil, "c:kess vale"), true)
	T.Messages.Sending:SetDraft("c:kess vale", "half a")
	H:Delete("c:kess vale")
	equal(T.Messages.Sending:GetDraft("c:kess vale"), nil)
	-- Opened from outside, one in the trash is wanted again.
	S.Open("inbox")
	H:Move("c:brann stone", "trash")
	W.Open("c:brann stone")
	equal(H:Folder("c:brann stone"), "inbox")
	equal(client.errors[1], nil)
end)

test("Escape goes back one step at a time, also past a menu or a question", function()
	local client, T, env, S = three()
	local window = env.TonalUIMessages
	-- As the game does it: everything in its list that is shown.
	local function escape()
		local hit = {}
		for _, name in ipairs(env.UISpecialFrames) do hit[#hit + 1] = env[name] end
		for _, f in ipairs(hit) do if f:IsShown() then f:Hide() end end
	end
	S.Open("archived")
	S.Begin()
	escape()
	equal(S.IsOn(), false); equal(S.folder, "archived"); equal(window:IsShown(), true)
	escape()
	equal(S.folder, "inbox"); equal(window:IsShown(), true)
	S.Begin("c:kess vale")
	S.bar.more:Click()
	escape()
	equal(env.TonalUIMenu:IsShown(), false); equal(S.IsOn(), true, "only the menu went")
	S.bar.actions.trash:Click()
	env.TonalUIDialog.yes:Click()
	equal(S.IsOn(), false)
	local names = table.concat(env.UISpecialFrames, " ")
	equal(select(2, names:gsub("TonalUIMessages", "")), 1, names)
	escape()
	equal(window:IsShown(), false)
	T.Messages.Window.Open()
	S.Begin()
	window:Hide()
	T.Messages.Window.Open()
	equal(S.IsOn(), false)
	escape()
	equal(window:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("a search result from the archive does not count as unread", function()
	local client, T, env, S, H = three()
	T.Messages.Window.Open()
	S.Act("read", { "c:kess vale", "c:brann stone", "c:cole marsh" })
	S.Act("archive", { "c:kess vale" })
	S.Act("unread", { "c:kess vale", "c:cole marsh" })
	equal(H:Get("c:kess vale").unread, 0)
	equal(H:Get("c:cole marsh").unread, 1)
	equal(T.Messages.Window.Unread(), 1)
	equal(client.errors[1], nil)
end)

test("the key for answers opens whoever wrote last, not whom the player wrote to", function()
	local client, T, env = start()
	local replied = 0
	env.ChatFrameUtil.ReplyTell = function() replied = replied + 1 end
	env.TonalUI_Reply()
	equal(env.TonalUIMessages:IsShown(), true, "nobody wrote yet: only the window")
	env.TonalUIMessages:Hide()
	client:whisper("Kess Vale", "one")
	client.now = (client.now or 0) + 60
	client:whisper("Cole Marsh", "two", { sent = true })
	env.TonalUI_Reply()
	equal(T.Messages.Window.IsOnScreen(nil, "c:kess vale"), true)
	env.TonalUIMessages:Hide()
	-- A whisper nobody could read came after hers.
	T.Messages.Lock:AddMissed()
	local writer = T.Messages.Window.LastWriter
	T.Messages.Window.LastWriter = function() error("it is not known who wrote last") end
	env.TonalUI_Reply()
	equal(env.TonalUIMessages:IsShown(), true)
	T.Messages.Window.LastWriter = writer
	env.TonalUIMessages:Hide()
	T.Messages.Lock:ClearMissed()
	T.Messages.IsOn = function() return false end
	env.TonalUI_Reply()
	equal(env.TonalUIMessages:IsShown(), false)
	equal(client.printed[#client.printed], "TonalUI: Turn on the conversations window on the Chat page first.")
	equal(replied, 0, "the game's typing field is never opened from here")
	equal(client.errors[1], nil)
end)
