-- Chat lines that are back after a reload. A second client gets what the first one saved.
local Fake = require("fake")

local NOW = 1000000
local function start(options)
	options = options or {}
	options.saved = { version = 1, profiles = { Default = options.set or { ["chat.keep"] = true } } }
	local client = Fake.new(options)
	client.env.time = function() return options.now or NOW end
	client:loadAll()
	if options.fight then client.combat = true end
	client:event("PLAYER_LOGIN")
	if options.early then options.early(client) end
	client:event("PLAYER_ENTERING_WORLD")
	client:update(0.01)
	return client.ns, client, client.env
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function texts(frame)
	local list = {}
	for i = 1, frame:GetNumMessages() do list[i] = tostring(Fake.reveal((frame:GetMessageInfo(i)))) end
	return list
end
-- What is on disk is text and numbers only, as the game writes it.
local function onDisk(value)
	if type(value) == "table" then
		local copy = {}
		for k, v in pairs(value) do copy[k] = onDisk(v) end
		return copy
	end
	assert(not Fake.isHidden(value), "a hidden value was saved")
	assert(type(value) == "string" or type(value) == "number", "saved a " .. type(value))
	return value
end
local function reload(client, options)
	client:event("PLAYER_LOGOUT")
	options = options or {}
	options.savedChat = client.env.TonalUIChatDB and onDisk(client.env.TonalUIChatDB)
	return start(options)
end

test("without the option nothing is kept, and what was kept is deleted", function()
	local _, client, env = start({ set = {}, savedChat = { version = 1, windows = { { name = "General", lines = { { "old", 1, 1, 1, NOW } } } } } })
	equal(env.TonalUIChatDB, nil)
	client:say("hello")
	equal(#env.ChatFrame1.lines, 1)
	client:event("PLAYER_LOGOUT")
	equal(env.TonalUIChatDB, nil)
	noErrors(client)
end)

test("the last lines are back after a reload, above what is new, in their color and once only", function()
	local _, client = start()
	client:say("one"); client.env.ChatFrame1:AddMessage("two", 0.25, 0.5, 0.75)
	local T, second, env = reload(client, { early = function(c) c:say("new at login") end })
	local lines = texts(env.ChatFrame1)
	equal(table.concat({ lines[1], lines[2], lines[4] }, ","), "one,two,new at login")
	-- Set apart from what people say.
	equal(lines[3], "\226\128\148 Earlier messages end here \226\128\148")
	equal(env.ChatFrame1.lines[2][3], 0.5)
	equal(("%.2f"):format(env.ChatFrame1.lines[3][2]), ("%.2f"):format((T.Theme.Color("onNightVariant"))))
	-- Entering a dungeon does not bring them again.
	second:event("PLAYER_ENTERING_WORLD"); second:update(0.01)
	equal(#env.ChatFrame1.lines, 4)
	-- One line between old and new, however often.
	local _, third, env3 = reload(second)
	lines = texts(env3.ChatFrame1)
	equal(#lines, 4); equal(lines[1] .. "," .. lines[2] .. "," .. lines[3], "one,two,new at login")
	noErrors(client); noErrors(second); noErrors(third)
end)

test("hidden lines and Battle.net lines are never kept", function()
	local _, client = start()
	client:chat("PARTY", "secret", "Kess", { hidden = true })
	client:say("|HBNplayer:|Kq1|k:5:1:BN_WHISPER:x|h[|Kq1|k]|h whispers: hi")
	client:say("|Kq2|k has come online.")
	client.env.ChatFrame1:AddMessage("plain words", 1, 1, 1, 1, 1, 1, "CHAT_MSG_BN_WHISPER", {}, print)
	client.env.ChatFrame1:AddMessage("odd color", Fake.hide(1), 1, 1)
	client.env.ChatFrame1:AddMessage("odd event", 1, 1, 1, 1, 1, 1, Fake.hide("CHAT_MSG_PARTY"), {}, print)
	client:say("fine")
	local _, second, env = reload(client)
	equal(texts(env.ChatFrame1)[1], "fine"); equal(#env.ChatFrame1.lines, 2)
	noErrors(client); noErrors(second)
end)

test("links that count only for one session lose their number or are plain words", function()
	local _, client = start()
	client:chat("CHANNEL", "WTS |cff0070dd|Hitem:19019|h[Sword]|h|r on www.example.com", "Kess")
	client:say("|Hcensoredmessage:55|h[Show message]|h")
	local _, second, env = reload(client)
	local lines = texts(env.ChatFrame1)
	assert(lines[1]:find("|Hplayer:Kess|h[|cffc79c6eKess|r]|h", 1, true), lines[1])
	assert(lines[1]:find("|Hitem:19019|h[Sword]|h", 1, true) and lines[1]:find("|Haddon:TonalUI:url:www.example.com|h", 1, true), lines[1])
	assert(not lines[1]:find("|Hchannel", 1, true) and lines[1]:find("[2. Trade - City]", 1, true), lines[1])
	equal(lines[2], "[Show message]")
	noErrors(second)
end)

test("old lines are not changed, marked or counted again", function()
	local _, client = start()
	client:chat("GUILD", "hello", "Kess")
	local _, second, env = reload(client, { set = { ["chat.keep"] = true, ["chat.short"] = true, ["chat.words"] = "hello" } })
	equal(texts(env.ChatFrame1)[1], "[Guild] |Hplayer:Kess|h[|cffc79c6eKess|r]|h: hello")
	equal(env.ChatFrame1.ScrollToBottomButton:GetParent():IsShown(), false)
	noErrors(second)
end)

test("the limits hold: 100 lines a window, 300 in all, 2000 letters, 3 days", function()
	local _, client, env = start()
	for i = 1, 200 do client:say("line " .. i) end
	client:say(("y"):rep(2000)); client:say(("x"):rep(2001))
	client:event("PLAYER_LOGOUT")
	local lines = env.TonalUIChatDB.windows[1].lines
	equal(#lines, 100); equal(lines[99][1], "line 200"); equal(#lines[100][1], 2000)
	for i = 1, 4 do
		local frame = env.FCF_OpenNewWindow("Extra " .. i)
		for n = 1, 120 do client:say("text " .. n, frame) end
	end
	client:event("PLAYER_LOGOUT")
	local count = 0
	for _, window in pairs(env.TonalUIChatDB.windows) do count = count + #window.lines end
	equal(count, 300)
	-- Three days later the first lines are gone, also from the disk, and with our chat turned off too.
	local _, late, env2 = reload(client, { now = NOW + 3 * 86400 + 1 })
	equal(#env2.ChatFrame1.lines, 0)
	late:event("PLAYER_LOGOUT")
	equal(env2.TonalUIChatDB, nil)
	client:event("PLAYER_LOGOUT")
	local _, off, env3 = start({ now = NOW + 3 * 86400 + 1, set = { ["chat.keep"] = true, ["chat.on"] = false }, savedChat = onDisk(env.TonalUIChatDB) })
	equal(env3.TonalUIChatDB, nil)
	noErrors(client); noErrors(late); noErrors(off)
end)

test("lines go back only into a window of the same name, never into the combat log or one for whispers", function()
	local _, client, env = start()
	client:say("general"); client:say("hit", env.ChatFrame2)
	local whispers = env.FCF_OpenNewWindow("Kess")
	whispers.isTemporary = true
	client:say("psst", whispers)
	client:event("PLAYER_LOGOUT")
	local saved = onDisk(env.TonalUIChatDB)
	equal(saved.windows[2], nil); equal(saved.windows[3], nil)
	saved.windows[1].name = "Other"
	local _, second, env2 = start({ savedChat = saved })
	equal(#env2.ChatFrame1.lines, 0)
	noErrors(client); noErrors(second)
end)

test("what the player clears or deletes does not come back", function()
	local _, client = start()
	client:say("one")
	local _, second, env = reload(client)
	env.ChatFrame1:Clear()
	second:say("two")
	local _, third, env3 = reload(second)
	equal(table.concat(texts(env3.ChatFrame1), ","):find("one"), nil); equal(texts(env3.ChatFrame1)[1], "two")
	third.ns.Chat.Forget()
	equal(env3.TonalUIChatDB, nil)
	third:say("three")
	local _, fourth, env4 = reload(third)
	equal(texts(env4.ChatFrame1)[1], "three"); equal(#env4.ChatFrame1.lines, 2)
	-- Off deletes at once, and on again starts from then.
	fourth.ns.Settings.Set("chat.keep", false)
	equal(env4.TonalUIChatDB, nil)
	fourth:say("between")
	fourth.ns.Settings.Set("chat.keep", true)
	fourth:say("four")
	local _, _, env5 = reload(fourth)
	equal(texts(env5.ChatFrame1)[1], "four"); equal(#env5.ChatFrame1.lines, 2)
	noErrors(fourth)
end)

test("after a reload in a fight the lines come when it is over, above what was said since, and are saved once", function()
	local _, client = start()
	client:say("before")
	local _, second, env = reload(client, { early = function(c) c:say("in the fight") end, fight = true })
	second:say("still in the fight")
	equal(#env.ChatFrame1.lines, 2)
	second.combat = false
	second:event("PLAYER_REGEN_ENABLED"); second:update(0.01)
	second:say("after")
	local lines = texts(env.ChatFrame1)
	equal(lines[1], "before"); assert(lines[2]:find("Earlier", 1, true), lines[2])
	equal(table.concat(lines, ",", 3), "in the fight,still in the fight,after")
	second:event("PLAYER_ENTERING_WORLD"); second:update(0.01)
	equal(#env.ChatFrame1.lines, 5)
	local _, third, env3 = reload(second)
	lines = texts(env3.ChatFrame1)
	equal(table.concat(lines, ",", 1, 4), "before,in the fight,still in the fight,after"); equal(#lines, 5)
	noErrors(second); noErrors(third)
end)

test("a window made small keeps its lines, one that was closed does not", function()
	local _, client, env = start()
	local frame = env.FCF_OpenNewWindow("Trade")
	client:say("wts", frame)
	env.FCFDock_RemoveChatFrame(nil, frame)
	env.FCF_MinimizeFrame(frame)
	client:say("small", frame)
	client:event("PLAYER_LOGOUT")
	local window = env.TonalUIChatDB.windows[3]
	equal(window and #window.lines, 2); equal(window.lines[2][1], "small")
	-- Closing hides its bar and leaves the mark of the small window (FloatingChatFrame.lua:1766-1789).
	frame.minFrame:Hide()
	client:event("PLAYER_LOGOUT")
	equal(env.TonalUIChatDB, nil)
	noErrors(client)
end)

test("with our chat off, turning the option off still deletes at once", function()
	local saved = { version = 1, windows = { { name = "General", lines = { { "old", 1, 1, 1, NOW } } } } }
	local T, client, env = start({ set = { ["chat.keep"] = true, ["chat.on"] = false }, savedChat = saved })
	equal(env.TonalUIChatDB.windows[1].lines[1][1], "old")
	T.Settings.Set("chat.keep", false)
	equal(env.TonalUIChatDB, nil)
	-- On again it does not count lines while the chat is the game's.
	T.Settings.Set("chat.keep", true)
	client:say("theirs")
	client:event("PLAYER_LOGOUT")
	equal(env.TonalUIChatDB, nil)
	noErrors(client)
end)

test("a window the game sets up late gets its lines then, and none gets them twice", function()
	local saved = { version = 1, windows = { { name = "General", lines = { { "old", 1, 1, 1, NOW } } }, [3] = { name = "Trade", lines = { { "wts", 1, 1, 1, NOW } } } } }
	local _, client, env = start({ savedChat = saved })
	local frame = env.FCF_OpenNewWindow("Trade")
	client:say("new", frame)
	for _ = 1, 3 do client:event("UPDATE_CHAT_WINDOWS"); client:update(0.01) end
	local lines = texts(frame)
	equal(#lines, 3); equal(lines[1], "wts"); equal(lines[3], "new")
	equal(#env.ChatFrame1.lines, 2)
	-- What was cleared stays away.
	frame:Clear()
	client:event("UPDATE_CHAT_WINDOWS"); client:update(0.01)
	equal(#frame.lines, 0)
	noErrors(client)
end)

test("deleted lines stay deleted when the game takes lines out of a window", function()
	for _, delete in ipairs({ function(T) T.Chat.Forget() end, function(T) T.Settings.Set("chat.keep", false); T.Settings.Set("chat.keep", true) end }) do
		local _, client = start()
		client:say("one")
		local T, second, env = reload(client)
		local frame = env.ChatFrame1
		second:say("two"); second:say("three")
		delete(T)
		second:say("kept"); second:say("whisper 1"); second:say("whisper 2")
		frame:RemoveMessagesByPredicate(function(text) return text:find("whisper", 1, true) end)
		second:event("PLAYER_LOGOUT")
		local lines = env.TonalUIChatDB.windows[1].lines
		equal(#lines, 1); equal(lines[1][1], "kept")
		-- More taken out than came since: none is left to save, and the next one counts again.
		frame:RemoveMessagesByPredicate(function(text) return text ~= "two" end)
		second:event("PLAYER_LOGOUT")
		equal(env.TonalUIChatDB, nil)
		second:say("next")
		second:event("PLAYER_LOGOUT")
		lines = env.TonalUIChatDB.windows[1].lines
		equal(#lines, 1); equal(lines[1][1], "next")
		noErrors(second)
	end
end)

test("lines deleted between a reload in a fight and its end are not saved", function()
	local _, client = start()
	client:say("before")
	local T, second, env = reload(client, { early = function(c) c:say("in the fight") end, fight = true })
	T.Chat.Forget()
	second:say("after deleting")
	second.combat = false
	second:event("PLAYER_REGEN_ENABLED"); second:update(0.01)
	second:say("after the fight")
	equal(#env.ChatFrame1.lines, 3)
	second:event("PLAYER_LOGOUT")
	local lines = env.TonalUIChatDB.windows[1].lines
	equal(#lines, 2); equal(lines[1][1], "after deleting"); equal(lines[2][1], "after the fight")
	noErrors(second)
end)

test("a broken file does no harm, and leaving before the world shows loses nothing", function()
	for _, saved in ipairs({ "x", { windows = 5 }, { version = 1, windows = { 7, { name = "General", lines = "x" } } }, { version = 1, windows = { { name = "General", lines = { 5, {}, { "ok", 1, 1, 1, NOW }, { "bad", "a", 1, 1, NOW }, { "future", 1, 1, 1, NOW + 9e9 } } } } } }) do
		local _, client = start({ savedChat = saved })
		noErrors(client)
		client:event("PLAYER_LOGOUT")
		noErrors(client)
	end
	local client = Fake.new({ saved = { version = 1, profiles = { Default = { ["chat.keep"] = true } } }, savedChat = { version = 1, windows = { { name = "General", lines = { { "old", 1, 1, 1, NOW } } } } } })
	client.env.time = function() return NOW end
	client:loadAll(); client:event("PLAYER_LOGIN"); client:event("PLAYER_LOGOUT")
	equal(client.env.TonalUIChatDB.windows[1].lines[1][1], "old")
end)

test("the page says what is saved and where, and a button deletes it", function()
	local T, client, env = start()
	client:say("one")
	local _, second = reload(client)
	T = second.ns
	T.Window.Open("chat"); second:settle()
	local button
	for _, w in ipairs(second.widgets) do if w.kind == "Button" and w.label and w.label.GetText and w.label:GetText() == "Delete kept messages" then button = w end end
	assert(button and button:IsVisible(), "no button")
	local desc = T.Options.Get("chat.keep").desc
	for _, word in ipairs({ "whispers", "100", "3 days", "WTF", "this computer", "anyone", "when you play the character again", "all characters with this profile", "a file of its own" }) do assert(desc:find(word, 1, true), "not said: " .. word) end
	local _, sentences = desc:gsub("%. ", "")
	assert(sentences < 4, "more than four sentences")
	-- It asks first, says what stays, deletes and tells that it did.
	second:click(button); second:settle()
	assert(second.env.TonalUIChatDB, "deleted without a question")
	local yes, question
	for _, w in ipairs(second.widgets) do
		local words = w.kind == "FontString" and w:IsVisible() and w:GetText()
		if words == "Delete" then yes = w.parent elseif words and words:find("second reload", 1, true) then question = true end
	end
	assert(question, "the copy that the game keeps is not mentioned")
	second:click(yes)
	second:update(0.3)
	equal(second.env.TonalUIChatDB, nil)
	local told
	for _, w in ipairs(second.widgets) do if w.rise and w.label and w.label.text == "Kept messages deleted" and w:IsVisible() then told = true end end
	assert(told, "nothing says that they are deleted")
	noErrors(second)
end)

test("a profile from someone else does not turn it on", function()
	local T, client = start({ set = { ["chat.keep"] = true } })
	local text = T.Settings.Export()
	equal(T.Settings.Import("Theirs", text), true)
	T.Settings.Switch("Theirs")
	equal(T.Settings.Get("chat.keep"), false)
	noErrors(client)
end)
