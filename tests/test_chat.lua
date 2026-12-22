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

test("turned off, or with a controller, the game's chat is untouched", function()
	for _, options in ipairs({ { set = { ["chat.on"] = false } }, { gamepad = true } }) do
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
