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
