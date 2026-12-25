local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:update(0.01)
	return T, client, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function edges(w) return ("%d %d %d %d"):format(w:rect()) end
local function color(w) return ("%.2f %.2f %.2f"):format(unpack(w.painted)) end
local function role(T, name) return ("%.2f %.2f %.2f"):format(T.Theme.Color(name)) end

test("the chat stands on a card in the corner, with its tabs in the upper row", function()
	local T, client, env = start()
	local card, frame = env.TonalUIChat, env.ChatFrame1
	equal(edges(card), "8 8 382 244")
	equal(edges(frame), "20 20 370 204")
	equal(env.ChatFrame1Background.texture, nil)
	equal(frame.buttonFrame:IsVisible(), false)
	local _, low, right = env.GENERAL_CHAT_DOCK:rect()
	equal(low, 208)
	assert(right <= card.copy:GetLeft(), "the tabs reach the buttons")
	equal(frame.font, T.Media.Regular)
	equal(frame.fontSize, 14)
	noErrors(client)
end)

test("the first window goes back on its card when the game moves it", function()
	local T, client, env = start()
	local frame = env.ChatFrame1
	local at = edges(frame)
	frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 35, 50)
	equal(edges(frame), at)
	client:edit(true)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 35, -50)
	assert(edges(frame) ~= at, "Edit Mode cannot move it")
	client:edit(false)
	equal(edges(frame), at)
	env.GENERAL_CHAT_DOCK:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 6)
	equal(env.GENERAL_CHAT_DOCK:GetBottom(), 208)
	noErrors(client)
end)

test("its size is an option and it can be moved", function()
	local T, client, env = start({ set = { ["chat.width"] = 500, ["chat.height"] = 300 } })
	equal(edges(env.TonalUIChat), "8 8 508 308")
	T.Settings.Set("chat.width", 400)
	client:update(0.2)
	equal(edges(env.TonalUIChat), "8 8 408 308")
	equal(edges(env.ChatFrame1), "20 20 396 268")
	noErrors(client)
end)

test("the selected tab is marked, and one with news has a dot", function()
	local T, client, env = start()
	local one, two = env.ChatFrame1Tab, env.ChatFrame2Tab
	equal(color(one.Text), role(T, "nightPrimary"))
	equal(color(two.Text), role(T, "onNightVariant"))
	client:selectChat(env.ChatFrame2)
	equal(color(two.Text), role(T, "nightPrimary"))
	equal(color(one.Text), role(T, "onNightVariant"))
	local function look(tab) for _, child in ipairs({ tab:GetChildren() }) do if child.dot then return child end end end
	equal(look(two).line:IsShown(), true)
	equal(look(one).dot:IsShown(), false)
	env.FCF_StartAlertFlash(env.ChatFrame1)
	equal(look(one).dot:IsShown(), true)
	env.FCF_StopAlertFlash(env.ChatFrame1)
	equal(look(one).dot:IsShown(), false)
	noErrors(client)
end)

test("a whisper tab keeps the color of the game", function()
	local T, client, env = start()
	local frame = env.FCF_OpenTemporaryWindow("Thrall")
	local tab = env[frame:GetName() .. "Tab"]
	tab.selectedColorTable = { r = 1, g = 0.5, b = 1 }
	client:selectChat(frame)
	equal(color(tab.Text), "1.00 0.82 0.00")
	noErrors(client)
end)

test("a window pulled out of the row gets a card of its own, and gives it up again", function()
	local T, client, env = start()
	local frame = env.FCF_OpenNewWindow("Loot")
	equal(T.Chat.Card(frame), env.TonalUIChat)
	env.FCFDock_RemoveChatFrame(env.GENERAL_CHAT_DOCK, frame)
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 600, 300)
	local card = T.Chat.Card(frame)
	assert(card and card ~= env.TonalUIChat)
	equal(card:IsVisible(), true)
	local l, b, r, t = frame:rect()
	equal(edges(card), ("%d %d %d %d"):format(l - 12, b - 12, r + 12, t + 40))
	env.FCFDock_AddChatFrame(env.GENERAL_CHAT_DOCK, frame)
	equal(card:IsShown(), false)
	equal(T.Chat.Card(frame), env.TonalUIChat)
	noErrors(client)
end)

test("the typing field is above the card, in the color of the channel, and counts", function()
	local T, client, env = start()
	local box = env.ChatFrame1.editBox
	client:typing(env.ChatFrame1, "Hello", { 1, 0.5, 0.25 })
	equal(edges(box), "8 252 382 288")
	equal(box.focusLeft.texture, nil)
	local ring, count
	for _, child in ipairs({ box:GetChildren() }) do
		count = count or child.count
		for _, part in ipairs({ child:GetRegions() }) do if color({ painted = part.painted or { 0, 0, 0 } }) == "1.00 0.50 0.25" then ring = part end end
	end
	assert(ring, "no border in the color of the channel")
	equal(count.text, "250")
	box:SetText(("x"):rep(240))
	equal(count.text, "15")
	equal(color(count), role(T, "nightDanger"))
	client.secretTyping = true
	box:SetText("secret")
	equal(count.text, "")
	noErrors(client)
end)

test("clicking away with words in it leaves no text behind, and typing again brings them back", function()
	local _, client, env = start()
	local box = env.ChatFrame1.editBox
	client:typing(env.ChatFrame1, "Hello")
	box:SetFocus()
	equal(box:GetAlpha(), 1)
	box:ClearFocus()
	equal(box:GetAlpha(), 0)
	equal(box:GetText(), "Hello")
	box:SetText("Hello [Linen Cloth]")
	equal(box:GetAlpha(), 1, "a link added later is seen")
	box:SetFocus()
	box:ClearFocus()
	equal(box:GetAlpha(), 0)
	box:SetFocus()
	equal(box:GetAlpha(), 1)
	noErrors(client)
end)

-- Seen in the game 2026-12-24: 155 errors, because HasFocus() answered with a secret value.
test("a hidden answer about the focus does no harm", function()
	local _, client, env = start()
	local box = env.ChatFrame1.editBox
	client:typing(env.ChatFrame1, "Hello")
	box.HasFocus = function() return Fake.hide(true) end
	box:SetFocus()
	equal(box:GetAlpha(), 1)
	box.scripts.OnEnter(box)
	box.scripts.OnLeave(box)
	equal(box:GetAlpha(), 1, "still typing")
	box:ClearFocus()
	equal(box:GetAlpha(), 0)
	box.scripts.OnEnter(box)
	equal(box:GetAlpha(), 1, "the pointer brings it back")
	box.scripts.OnLeave(box)
	equal(box:GetAlpha(), 0)
	noErrors(client)
end)

test("what the typing field may hide does no harm: its edges, how much fits, whether it can be seen", function()
	local _, client, env = start()
	local box = env.ChatFrame1.editBox
	client:typing(env.ChatFrame1, "Hello")
	local count
	for _, child in ipairs({ box:GetChildren() }) do count = count or child.count end
	equal(count.text, "250")

	-- The header holds a name the game hides, so the field begins at a hidden place. Then the count has no
	-- room of its own and goes.
	local asked = 0
	local insets, set = box.GetTextInsets, box.SetTextInsets
	box.GetTextInsets = function() return Fake.hide(60), 13, 0, 0 end
	box.SetTextInsets = function(self, left, ...)
		if env.issecretvalue(left) then asked = asked + 1 end
		return set(self, left, ...)
	end
	box:UpdateHeader()
	equal(asked, 0, "a hidden number handed back")
	equal(count.text, "")
	box:SetText("Hello you")
	equal(count.text, "")
	box.GetTextInsets, box.SetTextInsets = insets, set
	box:UpdateHeader()
	equal(count.text, "246")

	local limit = box.GetVisibleTextByteLimit
	box.GetVisibleTextByteLimit = function() return Fake.hide(255) end
	box:SetText("Hello")
	equal(count.text, "")
	box.GetVisibleTextByteLimit = limit

	-- The game's document says of the words that it may answer with nothing at all.
	local words = box.GetDisplayText
	box.GetDisplayText = function() end
	box:SetText("Hello")
	equal(count.text, "")
	box.GetDisplayText = words

	local alpha = box.GetAlpha
	box:SetFocus(); box:ClearFocus()
	equal(box:GetAlpha(), 0)
	box.GetAlpha = function() return Fake.hide(0) end
	box:SetText("Hello [Linen Cloth]")
	box.GetAlpha = alpha
	equal(box:GetAlpha(), 1, "words that may be invisible are shown")
	noErrors(client)
end)

test("it goes below the card where there is no room above", function()
	local T, client, env = start({ set = { ["places"] = nil } })
	local card = env.TonalUIChat
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 8, -8)
	T.Chat.PlaceInput(env.ChatFrame1)
	assert(env.ChatFrame1.editBox:GetTop() < card:GetBottom())
	noErrors(client)
end)

test("the arrow shows while older messages do, and goes back down", function()
	local T, client, env = start()
	local frame = env.ChatFrame1
	local arrow = frame.ScrollToBottomButton:GetParent()
	equal(arrow:IsShown(), false)
	frame:scrollBy(5)
	equal(arrow:IsVisible(), true)
	client:click(frame.ScrollToBottomButton)
	equal(frame.offset, 0)
	equal(arrow:IsShown(), false)
	noErrors(client)
end)

test("the menu is the game's, under our button", function()
	local T, client, env = start()
	client:click(env.ChatFrameMenuButton)
	equal(client.opened, "ChatFrameMenuButton")
	equal(edges(env.ChatFrameMenuButton), edges(env.TonalUIChat.menu))
	equal(env.ChatFrameChannelButton:IsVisible(), false)
	equal(env.QuickJoinToastButton.alpha, 0)
	equal(env.QuickJoinToastButton:IsShown(), true)
	noErrors(client)
end)

test("the card can stay away until the pointer is there", function()
	local T, client, env = start({ set = { ["chat.fade"] = true } })
	local card = env.TonalUIChat
	equal(card.body.alpha, 0)
	env.FCF_FadeInChatFrame(env.ChatFrame1)
	client:settle()
	equal(card.body.alpha, 1)
	equal(card.head.alpha, 1)
	env.FCF_FadeOutChatFrame(env.ChatFrame1)
	client:settle()
	equal(card.body.alpha, 0)
	noErrors(client)
end)

test("web addresses become links, and everything else stays", function()
	local T, client, env = start()
	local link = T.Chat.LinkAddresses
	local function has(text, address) assert(link(text):find("|Haddon:TonalUI:url:" .. address .. "|h" .. address .. "|h", 1, true), link(text)) end
	has("look at https://wow.example.com/a?b=c.", "https://wow.example.com/a?b=c")
	has("(www.example.org)", "www.example.org")
	has("discord.gg/abc now", "discord.gg/abc")
	for _, text in ipairs({ "brb.lol", "a...b", "1.5 gold", "e.g. this", "|Hitem:1:2|h[Some.com]|h|r", "|cff00ff00word|r", "no" }) do equal(link(text), text) end
	client:say("go to example.com please")
	assert(env.ChatFrame1.lines[1][1]:find("|Haddon:TonalUI:url:example.com|h", 1, true))
	equal(env.ChatFrame1.lines[1][2], 1)
	noErrors(client)
end)

test("a click on an address opens it to copy", function()
	local T, client, env = start()
	client:link("item:19019")
	equal(env.TonalUIChatCopy, nil)
	client:link("addon:TonalUI:url:example.com")
	local window = env.TonalUIChatCopy
	equal(window:IsShown(), true)
	equal(window.line:GetText(), "example.com")
	equal(client.focus, window.line)
	window.line.text = "changed"
	window.line.scripts.OnTextChanged(window.line, true)
	equal(window.line:GetText(), "example.com")
	noErrors(client)
end)

test("the copy window has what was said as it reads, without what is hidden", function()
	local T, client, env = start()
	client:say("|cffff0000Red|r and |Hplayer:Bob|h[Bob]|h says ||")
	client:say(Fake.hide("secret"))
	client:say("|TInterface\\Icons\\x:0|t last")
	client:click(env.TonalUIChat.copy)
	equal(env.TonalUIChatCopy.box:GetText(), "Red and [Bob] says |\n last")
	noErrors(client)
end)

test("times and class colors are the game's own options", function()
	local T, client = start()
	T.Window.Open("chat")
	client:settle()
	local function row(words) for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w.text == words then return w.parent end end end
	local stamp, class = row("Time of messages"), row("Names in class colors")
	client:click(stamp)
	equal(client.cvars.showTimestamps, "%I:%M %p ")
	client:click(stamp)
	equal(client.cvars.showTimestamps, "none")
	client.cvars.timeMgrUseMilitaryTime = true
	client:click(stamp)
	equal(client.cvars.showTimestamps, "%H:%M ")
	client:click(class)
	equal(client.cvars.chatClassColorOverride, "1")
	client:click(class)
	equal(client.cvars.chatClassColorOverride, "0")
	noErrors(client)
end)

test("turned off the game's chat is untouched", function()
	for _, options in ipairs({ { set = { ["chat.on"] = false } }, { set = { ["chat.on"] = false }, gamepad = true } }) do
		local T, client, env = start(options)
		equal(env.TonalUIChat, nil)
		equal(env.ChatFrame1Background.texture, "stone")
		equal(env.ChatFrame1.buttonFrame:IsVisible(), true)
		noErrors(client)
	end
end)

local function named(env, title)
	local frame = env.FCF_OpenNewWindow(title)
	return frame, env[frame:GetName() .. "Tab"]
end

test("names are shown in full, and the row scrolls when they do not fit", function()
	local T, client, env = start()
	local dock, strip, more = env.GENERAL_CHAT_DOCK, env.GENERAL_CHAT_DOCK.scrollFrame, env.GENERAL_CHAT_DOCK.overflowButton
	local _, first = named(env, "Loot")
	assert(first.Text:GetStringWidth() >= first.Text:GetUnboundedStringWidth() - 0.01, "cut off")
	equal(more:IsShown(), false)
	local second = named(env, "Whispers")
	local last, tab = named(env, "Trade and services")
	equal(more:IsShown(), true)
	assert(strip:GetRight() <= more:GetLeft(), "the tabs run under the button")
	client:selectChat(last)
	assert(tab:GetLeft() >= strip:GetLeft() - 0.01 and tab:GetRight() <= strip:GetRight() + 0.01, "the open tab is not in view")
	-- The wheel goes back to the first one, and not beyond.
	for _ = 1, 20 do strip.scripts.OnMouseWheel(strip, 1) end
	equal(strip:GetHorizontalScroll(), 0)
	client:selectChat(second)
	noErrors(client)
end)

test("names that scroll are as high as the others and end before what lights up on the button", function()
	for _, screen in ipairs({ { 1080, 1 }, { 1080, 1.4 }, { 1440, 1 }, { 1440, 1.4 } }) do
		for _, gamepad in ipairs({ false, true }) do
			local T, client, env = start({ height = screen[1], gamepad = gamepad, set = { ["size.scale"] = screen[2] } })
			local dock = env.GENERAL_CHAT_DOCK
			local strip, more = dock.scrollFrame, dock.overflowButton
			local _, first = named(env, "Whispers")
			named(env, "Trade and services")
			local _, last = named(env, "Loot and money")
			local where = ("%d at %.1f, gamepad %s"):format(screen[1], screen[2], tostring(gamepad))
			near(first:GetBottom(), env.ChatFrame1Tab:GetBottom(), 0.6)
			near(last:GetBottom(), env.ChatFrame1Tab:GetBottom(), 0.6)
			assert(strip:GetTop() >= dock:GetBottom() + T.dp(36) - 0.01, "the names are cut at the top, " .. where)
			equal(more:IsShown(), true)
			local face
			for _, part in ipairs(more.children) do if part.isFrame and part ~= more.list then face = part end end
			assert(strip:GetRight() <= face:GetLeft() + 0.01, "the names run under the button, " .. where)
			assert(not gamepad or face:GetRight() <= dock.RightTabHint:GetLeft() + 0.01, "the button lies on RB, " .. where)
			noErrors(client)
		end
	end
end)

test("the name of a whisper is never measured", function()
	local T, client, env = start()
	local frame, tab = named(env, "Thrall")
	frame.chatType, frame.chatTarget = "WHISPER", "Thrall"
	function tab.Text:GetUnboundedStringWidth() error("measured") end
	env.FCFDock_UpdateTabs(env.GENERAL_CHAT_DOCK)
	equal(tab:GetWidth(), 90)
	noErrors(client)
end)

test("the light under the pointer is in the middle of the row and around the name", function()
	local T, client, env = start()
	local card, tab = env.TonalUIChat, env.ChatFrame2Tab
	local glow
	for _, part in ipairs(tab.children) do if part.kind == "Texture" and part.layer == "HIGHLIGHT" and part.role then glow = part end end
	local l, b, r, t = glow:rect()
	near(card:GetTop() - t, b - (card:GetTop() - 36), 0.6)
	local tl, tb, tr, tt = tab.Text:rect()
	near(tl - l, r - tr, 0.6)
	near((b + t) / 2, (tb + tt) / 2, 1)
end)

test("the names stay strong with the pointer away", function()
	local T, client, env = start()
	env.FCF_FadeOutChatFrame(env.ChatFrame1)
	client:settle()
	equal(env.ChatFrame2Tab.Text.alpha, 1)
	equal(env.ChatFrame2Tab.Text.ownAlpha, true)
end)

test("the combat log's tab says Log, unless the player named it", function()
	local T, client, env = start()
	local tab = env.ChatFrame2Tab
	equal(tab.Text.text, "Log")
	local short = tab:GetWidth()
	env.FCF_SetWindowName(env.ChatFrame2, "")
	equal(tab.Text.text, "Log", "after the game sets its name again")
	equal(env.ChatFrame2.name, "Combat Log", "the game keeps its own name")
	env.FCF_SetWindowName(env.ChatFrame2, "My battle notes")
	equal(tab.Text.text, "My battle notes")
	assert(tab:GetWidth() > short, "the tab grows with the name")
	noErrors(client)
end)

test("the filters of the combat log are chips", function()
	local T, client, env = start()
	client:combatLog()
	client:update(0.01)
	client:filter(2)
	local function on(i) for _, part in ipairs(env["CombatLogQuickButtonFrameButton" .. i].children) do if part.role == "nightContainer" then return part:IsShown() end end end
	equal(on(1), false)
	equal(on(2), true)
	equal(env.CombatLogQuickButtonFrame_CustomTexture.texture, nil)
	noErrors(client)
end)

test("a field you are done with has no border, and no ground until you point at it", function()
	local T, client, env = start()
	local box = env.ChatFrame1.editBox
	client:typing(env.ChatFrame1, "hello")
	local function ring(frame)
		for _, part in ipairs(frame.children) do
			if part.kind == "Texture" and tostring(part.texture):find("Ring") then return part end
			local found = part.isFrame and ring(part)
			if found then return found end
		end
	end
	box:SetFocus()
	equal(ring(box):IsShown(), true)
	equal(ring(box):IsVisible(), true)
	box:ClearFocus()
	equal(ring(box):IsShown(), false)
	local ground = ring(box).parent
	equal(ground:IsShown(), false)
	box.scripts.OnEnter(box)
	equal(ground:IsShown(), true)
	equal(ring(box):IsShown(), false)
	box.scripts.OnLeave(box)
	equal(ground:IsShown(), false)
end)

-- ---------------------------------------------------------------------------
-- What our lines can do
-- ---------------------------------------------------------------------------

-- A text without colors, as the player reads it.
local function plainly(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- What is marked in a line.
local function marked(T, text)
	local list, hex = {}, "|cff" .. T.Color.ToHex(T.Theme.Color("nightYellow")):sub(2)
	for word in text:gmatch(hex .. "([^|]+)|r") do list[#list + 1] = word end
	return table.concat(list, ",")
end
local function named(options)
	local T, client, env = start(options)
	client.units.player.name = options and options.name or "Torvald"
	client:event("PLAYER_ENTERING_WORLD")
	T.Fire("ProfileChanged")
	client:update(0.01)
	return T, client, env
end

test("pointing at an item, spell, quest or achievement shows its tooltip", function()
	local T, client, env = start()
	for _, link in ipairs({ "item:19019", "spell:133", "quest:12:10", "enchant:7418", "achievement:6" }) do
		client:pointLink(env.ChatFrame1, link)
		equal(client:tip(), "Tooltip of " .. link)
		client:pointLink(env.ChatFrame1, nil)
		equal(client:tip(), "")
	end
	for _, link in ipairs({ "player:Kess:1", "channel:channel:2", "addon:TonalUI:url:example.com", "itemish", Fake.hide("item:1") }) do
		client:pointLink(env.ChatFrame1, link)
		equal(client:tip(), "")
	end
	-- A window that is not ours, and the option.
	client:pointLink(env.CreateFrame("Frame"), "item:19019")
	equal(client:tip(), "")
	T.Settings.Set("chat.hover", false)
	client:pointLink(env.ChatFrame1, "item:19019")
	equal(client:tip(), "")
	noErrors(client)
end)

test("the player's name is marked in what others say, as a whole word only", function()
	local T, client, env = named()
	for text, want in pairs({
		["hi Torvald, ready?"] = "Torvald", ["(torvald) TORVALD's turn"] = "torvald,TORVALD", ["Torvalds"] = "", ["xTorvald"] = "", ["Torvald2"] = "",
		["take |cff0070dd|Hitem:1|h[Torvald]|h|r"] = "", ["see www.torvald.com"] = "", ["none"] = "",
	}) do
		local line = client:chat("GUILD", text, "Kess")
		equal(marked(T, line), want, text)
		equal(plainly(line):gsub("|Haddon:TonalUI:url:www.torvald.com|h(.-)|h", "%1"), plainly("|Hchannel:GUILD|h[Guild]|h |Hplayer:Kess:1:GUILD|h[Kess]|h: " .. text), text)
	end
	-- Not their own line, not the game's, not a whisper, not what the game hides.
	equal(marked(T, client:chat("GUILD", "Torvald here", "Torvald")), "")
	equal(marked(T, client:chat("WHISPER", "Torvald?", "Kess")), "")
	client:chat("GUILD", "Torvald!", "Kess")
	equal(T.Chat.LinkAddresses("Torvald"), "Torvald", "marked outside of a new line")
	client:say("Torvald has come online.")
	equal(marked(T, env.ChatFrame1.lines[#env.ChatFrame1.lines][1]), "")
	local hidden = client:chat("PARTY", "Torvald", "Kess", { hidden = true })
	assert(env.issecretvalue(hidden), "a hidden line was changed")
	T.Settings.Set("chat.mention", false)
	equal(marked(T, client:chat("GUILD", "Torvald", "Kess")), "")
	noErrors(client)
end)

test("the line keeps everything the game stored with it", function()
	local T, client, env = named({ set = { ["chat.short"] = true } })
	client:chat("GUILD", "Torvald, see www.example.com", "Kess")
	local line = env.ChatFrame1.lines[1]
	equal(line.n, 10); equal(line[2], 1); equal(line[5], 3); equal(line[8], "CHAT_MSG_GUILD"); equal(line[9][2], "Kess"); equal(type(line[10]), "function")
	noErrors(client)
end)

test("words of your own are marked too, in every alphabet", function()
	local T, client = named({ set = { ["chat.words"] = "Tank, ЛЕКАРЬ 法师 élan" } })
	for text, want in pairs({ ["need a tank and heal"] = "tank", ["tanking"] = "", ["нужен лекарь!"] = "лекарь", ["лекарью"] = "", ["Kess，tank，go"] = "tank", ["来个法师打本"] = "法师", ["«Élan»"] = "Élan", ["élans"] = "" }) do
		equal(marked(T, client:chat("CHANNEL", text, "Kess")), want, text)
	end
	T.Settings.Set("chat.words", "")
	equal(marked(T, client:chat("CHANNEL", "tank", "Kess")), "")
	noErrors(client)
end)

test("a mention can ring and leaves a dot on a closed tab", function()
	local T, client, env = named({ set = { ["chat.mentionSound"] = true } })
	local guild = env.FCF_OpenNewWindow("Guild")
	local function dot() for _, c in ipairs(env.ChatFrame3Tab.children) do if c.dot then return c.dot:IsShown() end end end
	local rings = 0
	env.PlaySound = function(kit) equal(kit, 18019); rings = rings + 1 end
	client:chat("GUILD", "nothing", "Kess", { frame = guild })
	equal(rings, 0); equal(dot(), false)
	client:chat("GUILD", "Torvald!", "Kess", { frame = guild })
	-- The same line in a second window, and one right after it.
	client:chat("GUILD", "Torvald!", "Kess")
	client:chat("GUILD", "Torvald?", "Kess", { frame = guild })
	equal(rings, 1); equal(dot(), true)
	client:selectChat(guild)
	equal(dot(), false)
	client:update(5)
	client:chat("GUILD", "Torvald", "Kess", { frame = guild })
	equal(rings, 2); equal(dot(), false)
	T.Settings.Set("chat.mentionSound", false)
	client:selectChat(env.ChatFrame1)
	client:update(5)
	client:chat("GUILD", "Torvald", "Kess", { frame = guild })
	equal(rings, 2); equal(dot(), false)
	noErrors(client)
end)

test("channels and groups can have short names, and a click on them stays the game's", function()
	local T, client, env = named({ set = { ["chat.short"] = true } })
	for kind, want in pairs({ GUILD = "|Hchannel:GUILD|h[G]|h ", OFFICER = "|Hchannel:OFFICER|h[O]|h ", PARTY_LEADER = "|Hchannel:PARTY|h[PL]|h ", RAID = "|Hchannel:RAID|h[R]|h ", INSTANCE_CHAT_LEADER = "|Hchannel:INSTANCE_CHAT|h[IL]|h ", CHANNEL = "|Hchannel:channel:2|h[2]|h " }) do
		local line = client:chat(kind, "hi", "Kess")
		equal(line:sub(1, #want), want, kind)
		assert(line:find("|Hplayer:Kess:1:" .. kind .. "|h[|cffc79c6eKess|r]|h", 1, true), "the name changed")
	end
	client:say("Joined Channel: |Hchannel:2|h[2. Trade - City]|h")
	assert(env.ChatFrame1.lines[#env.ChatFrame1.lines][1]:find("[2. Trade - City]", 1, true), "the notice lost its name")
	equal(client:chat("CHANNEL", "hi", "Kess", { channel = "Odd" }):sub(1, 27), "|Hchannel:channel:2|h[Odd]|")
	T.Settings.Set("chat.short", false)
	assert(client:chat("GUILD", "hi", "Kess"):find("[Guild]", 1, true))
	noErrors(client)
	local _, client = named({ locale = "deDE", set = { ["chat.short"] = true } })
	assert(client:chat("PARTY_LEADER", "hi", "Kess"):find("|h[GrL]|h", 1, true), "not in German")
end)

test("the short signs of guild and group are not mistaken for each other", function()
	for _, locale in ipairs({ "enUS", "deDE", "frFR", "ruRU", "koKR", "zhCN", "zhTW" }) do
		local L = start({ locale = locale }).L
		local seen = {}
		for _, key in ipairs({ "G", "O", "P", "PL", "R", "RL", "I", "IL" }) do
			assert(not seen[L[key]], locale .. " has twice " .. L[key])
			seen[L[key]] = true
		end
		-- That of a leader has that of the group in it, in the languages that build it so.
		if locale == "deDE" or locale == "frFR" or locale == "ruRU" then
			assert(L["PL"]:find(L["P"], 1, true), locale .. ": " .. L["PL"])
			assert(#L["P"] > #L["G"] or L["P"] ~= L["G"]:sub(1, #L["P"]), locale .. ": " .. L["P"] .. " can be either")
		end
	end
end)

test("the arrow counts what came in while you read further up", function()
	local T, client, env = start()
	local frame = env.ChatFrame1
	local arrow = frame.ScrollToBottomButton:GetParent()
	for i = 1, 30 do client:say("line " .. i) end
	equal(arrow.badge:IsVisible(), false)
	frame:scrollBy(5)
	equal(arrow:IsVisible(), true); equal(arrow.badge:IsVisible(), false)
	client:say("one"); client:say(Fake.hide("two"))
	equal(arrow.badge:IsVisible(), true); equal(arrow.badge.count:GetText(), "2")
	for i = 1, 120 do client:say("more " .. i) end
	equal(arrow.badge.count:GetText(), "99+")
	-- It stays on the card.
	local _, _, right = arrow.badge:rect()
	local _, _, edge = env.TonalUIChat:rect()
	assert(right <= edge, "over the edge of the card")
	-- The chat is dark in both themes, so its badge is the same in both.
	equal(color(arrow.badge.count), role(T, "onNightError"))
	assert(arrow.tip:find("Shift", 1, true) and arrow.tip:find("Ctrl", 1, true), arrow.tip)
	client:click(frame.ScrollToBottomButton)
	equal(arrow:IsVisible(), false)
	frame:scrollBy(3)
	equal(arrow.badge:IsVisible(), false)
	noErrors(client)
end)

test("Shift and the wheel go to either end, Ctrl and the wheel a page", function()
	local _, client, env = start()
	local frame = env.ChatFrame1
	for i = 1, 60 do client:say("line " .. i) end
	local function wheel(way) frame.scripts.OnMouseWheel(frame, way) end
	wheel(1); equal(frame.offset, 3)
	client.control = true
	wheel(1); equal(frame.offset, 11)
	wheel(-1); equal(frame.offset, 3)
	client.control, client.shift = false, true
	wheel(1); equal(frame.offset, 59)
	wheel(-1); equal(frame.offset, 0)
	client.shift = false
	wheel(1); equal(frame.offset, 3)
	noErrors(client)
end)

test("without the game's wheel option ours does nothing either", function()
	local _, client, env = start({ noWheel = true })
	local frame = env.ChatFrame1
	for i = 1, 60 do client:say("line " .. i) end
	client.control = true
	if frame.scripts.OnMouseWheel then frame.scripts.OnMouseWheel(frame, 1) end
	equal(frame.offset, 0)
	noErrors(client)
end)

test("the tooltip of a link goes with its window", function()
	local _, client, env = start()
	client:pointLink(env.ChatFrame1, "item:19019")
	equal(client:tip(), "Tooltip of item:19019")
	client:selectChat(env.ChatFrame2)
	equal(client:tip(), "")
	noErrors(client)
end)

test("a mention in a window made small leaves a dot on its bar until it is opened", function()
	local T, client, env = named({ set = { ["chat.mentionSound"] = true } })
	env.PlaySound = function() end
	local frame = env.FCF_OpenNewWindow("Guild")
	env.FCFDock_RemoveChatFrame(nil, frame)
	env.FCF_MinimizeFrame(frame)
	local function dots() local n = 0; for _, w in ipairs(client.widgets) do if w.parent == frame.minFrame and w.isMention and w:IsVisible() then n = n + 1 end end return n end
	client:chat("GUILD", "hello", "Kess", { frame = frame })
	equal(dots(), 0)
	client:chat("GUILD", "Torvald!", "Kess", { frame = frame })
	client:chat("GUILD", "Torvald?", "Kess", { frame = frame })
	equal(dots(), 1)
	env.FCF_MaximizeFrame(frame)
	env.FCF_MinimizeFrame(frame)
	equal(dots(), 0)
	client:chat("GUILD", "Torvald.", "Kess", { frame = frame })
	equal(dots(), 1)
	-- Hiding the whole interface for a moment does not open the window.
	env.UIParent:Hide(); env.UIParent:Show()
	equal(dots(), 1)
	noErrors(client)
end)

test("the words after a marked one keep the color they had", function()
	local T, client = named()
	local mark = "|cff" .. T.Color.ToHex(T.Theme.Color("nightYellow")):sub(2)
	local function said(text) return (client:chat("GUILD", text, "Kess"):match("|h: (.*)$")) end
	-- Closed before and opened again after it, so it is right whether |r ends one color or all.
	equal(said("|cffff0000now Torvald come|r and Torvald"), "|cffff0000now |r" .. mark .. "Torvald|r|cffff0000 come|r and " .. mark .. "Torvald|r")
	equal(said("|cnRED:now Torvald|r"), "|cnRED:now |r" .. mark .. "Torvald|r|cnRED:|r")
	assert(said("|cffff0000see www.example.com now|r"):find("|h|r|cffff0000 now|r", 1, true), said("|cffff0000see www.example.com now|r"))
	noErrors(client)
end)

test("the arrow keys can bring back what was sent, and go back to the game's way", function()
	local T, client, env = start()
	local box = env.ChatFrame1.editBox
	equal(box.altArrows, true)
	T.Settings.Set("chat.arrows", true)
	equal(box.altArrows, false)
	equal(env.FCF_OpenNewWindow("New").editBox.altArrows, false)
	T.Settings.Set("chat.arrows", false)
	equal(box.altArrows, true)
	noErrors(client)
	-- Whoever has it from another addon keeps it.
	local T, client, env = start({ set = { ["chat.arrows"] = true } })
	equal(env.ChatFrame1.editBox.altArrows, false)
	noErrors(client)
end)

test("words are typed in the settings, and nothing in them can be code", function()
	local T, client, env = start()
	T.Window.Open("chat")
	client:settle()
	local field
	for _, w in ipairs(client.widgets) do if w.kind == "FontString" and w:GetText() == "Your words" and w.parent.parent and w.parent.parent.box then field = w.parent.parent.box end end
	assert(field and field:IsVisible(), "no field")
	field:SetFocus()
	field:SetText("tank, Heiler")
	field.scripts.OnEnterPressed(field)
	equal(T.Settings.Get("chat.words"), "tank, Heiler")
	field:SetFocus()
	field:SetText("|cffff0000red")
	field.scripts.OnEnterPressed(field)
	equal(T.Settings.Get("chat.words"), "tank, Heiler")
	T.Settings.Set("chat.mention", false)
	client:settle()
	equal(field:IsVisible(), false)
	noErrors(client)
end)
