-- The chat and the minimap with a controller. The game's part of it is in tests/fake_chatpad.lua.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.gamepad = true
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	if options.before then options.before(client.env, client) end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client.ns, client, client.env
end
local function noErrors(client) equal(#client.errors, 0, tostring(client.errors[1])) end
local function edges(w) return ("%d %d %d %d"):format(w:rect()) end
local function apart(a, b, what)
	local l, b1, r, t = unpack(a)
	local l2, b2, r2, t2 = unpack(b)
	assert(r <= l2 or r2 <= l or t <= b2 or t2 <= b1, what .. " overlap")
end
-- Our sign on one of the game's.
local function sign(hint)
	for _, child in ipairs(hint.children) do if child.words then return child end end
end
local function hints(env) return env.GENERAL_CHAT_DOCK.LeftTabHint, env.GENERAL_CHAT_DOCK.RightTabHint end
-- The sign of the stick on the card of a window.
local function stick(client, frame)
	return client.ns.Chat.Card(frame).stick
end
local SCREENS = {}
for _, height in ipairs({ 1080, 1440 }) do for _, scale in ipairs({ 1, 1.4 }) do SCREENS[#SCREENS + 1] = { height, scale } end end

test("with a controller the chat and the map stand on our cards", function()
	local _, client, env = start()
	equal(env.TonalUIChat:IsVisible(), true)
	equal(env.ChatFrame1Background.texture, nil)
	equal(env.TonalUIMinimap:IsVisible(), true)
	equal(env.Minimap.parent, env.TonalUIMinimap)
	noErrors(client)
end)

test("each of the two can be switched off and is the game's then", function()
	local _, client, env = start({ set = { ["chat.on"] = false } })
	equal(env.TonalUIChat, nil)
	equal(env.ChatFrame1Background.texture, "stone")
	equal(env.TonalUIMinimap:IsVisible(), true)
	client:focusChat(); client:leaveChat()
	noErrors(client)
	_, client, env = start({ set = { ["map.on"] = false } })
	equal(env.TonalUIMinimap, nil)
	equal(env.Minimap.parent, env.MinimapCluster)
	equal(env.TonalUIChat:IsVisible(), true)
	noErrors(client)
end)

test("the line is below the card and the hints below the line, all on the screen", function()
	for _, screen in ipairs(SCREENS) do
		for name, place in pairs({ default = false, saved = { "BOTTOMLEFT", 8, 8 }, above = { "TOPLEFT", 8, -8 } }) do
			local what = name .. " " .. screen[1] .. " " .. screen[2]
			local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
			if place then
				T.Settings.SetPosition("chat", unpack(place))
				env.TonalUIChat.mover.update()
			end
			client:focusChat()
			local card, box, bar = env.TonalUIChat, env.ChatFrame1.editBox, env.ChatFrame1.footer.legend
			equal(box:GetTop() < card:GetBottom(), true, what)
			equal(bar:IsVisible(), true, what)
			equal(bar:GetTop() <= box:GetBottom(), true, what)
			equal(bar:GetBottom() >= 0, true, what .. ": hints at " .. bar:GetBottom())
			equal(card:GetTop() <= client.height, true, what)
			noErrors(client)
		end
	end
end)

test("the room for the hints follows the size of the interface", function()
	local T, client, env = start()
	local before = env.TonalUIChat:GetBottom()
	env.ChatFrame1.GetEffectiveScale = function() return 1.5 end
	env.TonalUIChat.mover.update()
	near(env.TonalUIChat:GetBottom() - before, 22, 1)
	equal(T.Chat.InputReach(true), 0)
	noErrors(client)
end)

test("a window of its own at the lower edge has its line above", function()
	local _, client, env = start()
	local frame = env.FCF_OpenNewWindow("Loot")
	env.FCFDock_RemoveChatFrame(env.GENERAL_CHAT_DOCK, frame)
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 700, 20)
	client.ns.Chat.PlaceInput(frame)
	-- The game's hints hang on the line, so they need room above the card as well.
	client:event("UI_SCALE_CHANGED")
	client:settle()
	assert(frame.footer.legend:GetBottom() >= client.ns.Chat.Card(frame):GetTop(), "the hints lie on the names")
	frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 700, 300)
	client.ns.Chat.PlaceInput(frame)
	equal(frame.editBox:GetTop() < client.ns.Chat.Card(frame):GetBottom(), true)
	noErrors(client)
end)

test("nothing lies on the clusters, on LB and RB or on the box with hints", function()
	for _, screen in ipairs(SCREENS) do
		local _, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] }, pad = { legend = true } })
		client:focusChat()
		-- One unit of the game's interface in pixels: the game goes no lower than 0.64 by itself.
		local unit = math.max(0.64, 768 / screen[1]) * screen[1] / 768
		local middle = client.width / 2
		-- The clusters reach 334 units to either side (GP/MainActionBarFrame.xml), the box of hints is at most 620 by 154.
		local pads = { middle - 334 * unit, 0, middle + 334 * unit, 420 * unit }
		local box = { 0, client.height - 160 * unit, 625 * unit, client.height }
		local card, bar = env.TonalUIChat, env.ChatFrame1.footer.legend
		local what = screen[1] .. " " .. screen[2]
		assert(card and env.TonalUIMinimap, "not there")
		for name, w in pairs({ chat = card, line = env.ChatFrame1.editBox, map = env.TonalUIMinimap }) do
			apart({ w:rect() }, pads, what .. " " .. name .. " and the clusters")
			apart({ w:rect() }, box, what .. " " .. name .. " and the hints")
		end
		local l, _, r = bar:rect()
		assert(l + (r - l) * unit <= pads[1], what .. ": the bar and the clusters overlap")
		noErrors(client)
	end
end)

test("LB and RB stand at the ends of the names and say what is on the controller", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
		local left, right = hints(env)
		equal(sign(left):IsVisible(), false)
		local before = edges(env.ChatFrame1Tab)
		client:focusChat()
		equal(edges(env.ChatFrame1Tab), before, "the names do not jump")
		for set, words in pairs({ Generic = { "LB", "RB" }, Shapes = { "L1", "R1" }, Reverse = { "L", "R" } }) do
			client:padDevice(set)
			equal(sign(left).words:GetText(), words[1])
			equal(sign(right).words:GetText(), words[2])
			for _, hint in ipairs({ left, right }) do
				equal(sign(hint):IsVisible(), true)
				equal(hint.NormalTexture:GetAlpha(), 0)
				assert(sign(hint):GetWidth() <= hint:GetWidth(), "wider than its room")
				local _, low, _, high = sign(hint):rect()
				near((low + high) / 2, env.TonalUIChat:GetTop() - T.dp(18), 1, "the middle of the row")
			end
			assert(sign(left):GetRight() <= env.ChatFrame1Tab:GetLeft(), "on the first name")
			assert(sign(left):GetLeft() >= env.TonalUIChat:GetLeft(), "outside of the card")
			assert(sign(right):GetLeft() >= env.ChatFrame2Tab:GetRight(), "on the last name")
		end
		client:leaveChat()
		equal(sign(left):IsVisible(), false)
		noErrors(client)
	end
end)

test("the sign is dim where there is no further window", function()
	local T, client, env = start()
	local left, right = hints(env)
	client:focusChat()
	near(sign(left):GetAlpha(), T.Controls.DisabledContent, 1e-6)
	equal(sign(right):GetAlpha(), 1)
	client:shoulder("right")
	equal(client.focus, env.ChatFrame2.editBox)
	equal(sign(left):GetAlpha(), 1)
	near(sign(right):GetAlpha(), T.Controls.DisabledContent, 1e-6)
	noErrors(client)
end)

test("with many names RB is at the end, and before it the button for the hidden ones", function()
	local _, client, env = start()
	for _, name in ipairs({ "Whispers", "Trade and services", "Loot and money" }) do env.FCF_OpenNewWindow(name) end
	client:focusChat()
	local dock = env.GENERAL_CHAT_DOCK
	local _, right = hints(env)
	equal(dock.overflowButton:IsShown(), true)
	assert(dock.scrollFrame:GetRight() <= dock.overflowButton:GetLeft(), "names under the button")
	assert(dock.overflowButton:GetRight() <= right:GetLeft(), "the button under RB")
	-- What lights up on it has our size.
	local T = client.ns
	local over = (2 * T.dp(14) / T.Bars.Scaled(dock) - dock.overflowButton:GetWidth()) / 2
	assert(right:GetLeft() - dock.overflowButton:GetRight() - over >= T.dp(4) / T.Bars.Scaled(dock) - 0.01, "the lit button touches RB")
	assert(right:GetRight() <= env.TonalUIChat.copy:GetLeft(), "RB under the buttons")
	noErrors(client)
end)

test("focus, LB and RB, typing and leaving are as without us", function()
	local function walk(set)
		local _, client, env = start({ set = set })
		local seen = {}
		local function note()
			local frame = env.FCFDock_GetSelectedWindow(env.GENERAL_CHAT_DOCK)
			seen[#seen + 1] = frame:GetName() .. " " .. tostring(client.focus == frame.editBox) .. " " .. tostring(frame.footer.legend:IsVisible()) .. " " .. frame.editBox:GetText()
		end
		client:focusChat(); note()
		client.focus:SetText("Hello"); note()
		client:shoulder("right"); note()
		client:shoulder("right"); note()
		client:shoulder("left"); note()
		client:leaveChat(); note()
		client.combat = true
		client:focusChat(); note()
		client:leaveChat(); note()
		noErrors(client)
		return table.concat(seen, "\n")
	end
	equal(walk({}), walk({ ["chat.on"] = false }))
end)

test("the sign of the stick shows while the chat has the focus", function()
	local T, client, env = start()
	local one = stick(client, env.ChatFrame1)
	equal(one:IsVisible(), false)
	client:focusChat()
	equal(one:IsVisible(), true)
	near(one.scale, 768 / client.height, 1e-6, "in pixels")
	equal(env.GamepadScrollBarHint:IsVisible(), false)
	client:shoulder("right")
	equal(one:IsVisible(), true)
	client:leaveChat()
	equal(one:IsVisible(), false)
	-- A window with a card of its own has its own sign.
	local frame = env.FCF_OpenNewWindow("Loot")
	env.FCFDock_RemoveChatFrame(env.GENERAL_CHAT_DOCK, frame)
	local other = stick(client, frame)
	frame:SetGamepadFocus()
	equal(other ~= one and other:IsVisible(), true)
	equal(one:IsVisible(), false)
	frame:ClearGamepadFocus()
	equal(other:IsVisible(), false)
	noErrors(client)
end)

test("the sign of the stick lies on no message and on nothing else in the row", function()
	for _, screen in ipairs(SCREENS) do
		for _, names in ipairs({ {}, { "Whispers", "Trade and services", "Loot and money" } }) do
			local _, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
			for _, name in ipairs(names) do env.FCF_OpenNewWindow(name) end
			client:focusChat()
			local one, card, dock = stick(client, env.ChatFrame1), env.TonalUIChat, env.GENERAL_CHAT_DOCK
			assert(one:GetBottom() >= env.ChatFrame1:GetTop(), "on the messages")
			assert(one:GetTop() <= card:GetTop(), "outside of the card")
			assert(one:GetRight() <= card.copy:GetLeft(), "on the button to copy")
			assert(one:GetLeft() >= dock:GetRight() and one:GetLeft() >= dock.RightTabHint:GetRight(), "on RB")
			noErrors(client)
		end
	end
end)

test("a hidden answer about the focus does no harm", function()
	local _, client, env = start({ before = function(env)
		for i = 1, 2 do env["ChatFrame" .. i].editBox.HasFocus = function() return Fake.hide(true) end end
	end })
	client:focusChat()
	equal(stick(client, env.ChatFrame1):IsVisible(), true)
	client:leaveChat()
	equal(stick(client, env.ChatFrame1):IsVisible(), false)
	noErrors(client)
end)

test("the d-pad finds none of our buttons in a chat window", function()
	local _, client, env = start()
	equal(#client:navButtons(env.ChatFrame1), 0)
	client.combat = true
	local frame = env.FCF_OpenNewWindow("Loot")
	env.FCFDock_RemoveChatFrame(env.GENERAL_CHAT_DOCK, frame)
	noErrors(client)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(#client:navButtons(frame), 0)
	noErrors(client)
end)

test("without our look for the controller the game's signs stay", function()
	local _, client, env = start({ set = { ["pad.on"] = false } })
	local left, right = hints(env)
	client:focusChat()
	equal(sign(left), nil)
	equal(left.DisabledTexture:IsVisible() and left.DisabledTexture:GetAlpha(), 1)
	equal(left:GetWidth(), 19)
	equal(stick(client, env.ChatFrame1), nil)
	client:leaveChat()
	client:focusChat()
	assert(left:GetRight() <= env.ChatFrame1Tab:GetLeft() and right:GetLeft() >= env.ChatFrame2Tab:GetRight())
	noErrors(client)
end)

test("on the map the menu for tracking and the zoom stay the game's", function()
	local _, client, env = start()
	local card, tracking = env.TonalUIMinimap, env.MinimapCluster.Tracking
	equal(tracking.Button:IsVisible(), true)
	assert(tracking.Button:GetLeft() >= card:GetLeft() and tracking.Button:GetRight() <= card:GetRight(), "beside the card")
	equal(env.Minimap.ZoomIn:IsVisible(), false)
	equal(env.Minimap.ZoomIn.scripts.OnClick ~= nil, true)
	env.Minimap.ZoomIn:Click()
	client.shell.mail = true
	client:event("UPDATE_PENDING_MAIL")
	noErrors(client)
end)

test("nothing is written into the game's chat", function()
	local function stray(set)
		local _, client = start({ set = set, before = function(_, client) client:remember(0) end })
		client:focusChat(); client:shoulder("right"); client:leaveChat()
		noErrors(client)
		local seen = {}
		for _, name in ipairs(client:stray()) do seen[name] = true end
		return seen
	end
	local without, more = stray({ ["chat.on"] = false }), {}
	for name in pairs(stray({})) do
		-- These two are how the stand-in remembers SetPushedTextOffset and SetIgnoreParentAlpha.
		if not without[name] and not name:find("%.push$") and not name:find("%.ownAlpha$") then more[#more + 1] = name end
	end
	table.sort(more)
	equal(table.concat(more, " "), "")
end)

test("everything new in the chat does no harm with a controller, in a fight too", function()
	local T, client, env = start({ set = { ["chat.short"] = true, ["chat.words"] = "tank", ["chat.mentionSound"] = true, ["chat.arrows"] = true, ["chat.keep"] = true }, before = function(_, client) client:remember(0) end })
	client:focusChat()
	client.combat = true
	local line = client:chat("GUILD", "a tank please", "Kess")
	assert(line:find("|h[G]|h", 1, true), line)
	client:pointLink(env.ChatFrame1, "item:19019")
	client:pointLink(env.ChatFrame1, nil)
	env.ChatFrame1:scrollBy(1)
	client:chat("PARTY", "more", "Kess")
	equal(env.ChatFrame1.ScrollToBottomButton:GetParent().badge:IsVisible(), true)
	client:shoulder("right")
	client:leaveChat()
	client:event("PLAYER_LOGOUT")
	equal(#env.TonalUIChatDB.windows[1].lines, 2)
	client.combat = false
	noErrors(client)
end)

test("a window that had the focus can be closed or pulled out in a fight", function()
	for _, closed in ipairs({ true, false }) do
		local T, client, env = start()
		local frame = env.FCF_OpenNewWindow("Loot")
		client:selectChat(frame)
		client:focusChat()
		client:leaveChat()
		client.combat = true
		if closed then client:closeChat(frame) else env.FCFDock_RemoveChatFrame(env.GENERAL_CHAT_DOCK, frame) end
		noErrors(client)
		equal(T.Chat.Card(frame), nil, "no card in a fight")
		-- The fight is over, and what the game keeps addons from ends a moment later.
		client.combat, client.restricted = false, true
		client:event("PLAYER_REGEN_ENABLED")
		client:settle()
		noErrors(client)
		client.restricted = false
		for _ = 1, 20 do client:update(0.1) end
		equal(T.Chat.Card(frame) ~= nil, true, "its card comes after")
		equal(T.Chat.Card(frame):IsShown(), true)
		equal(#client:navButtons(frame), 0)
		noErrors(client)
	end
end)

test("the chat stands far enough from the edge for the game's pointer", function()
	for _, screen in ipairs(SCREENS) do
		local unit = math.max(0.64, 768 / screen[1]) * screen[1] / 768
		local _, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] }, pad = { scale = unit } })
		-- 32 wide, and its right side 10 inside the field (SmartNavigation.xml:59-63).
		assert(env.ChatFrame1.editBox:rect() - 22 * unit >= 0, "the pointer leaves the screen")
		noErrors(client)
	end
end)

test("the game's notices stand right above the chat, not where a line would be", function()
	local T, client, env = start()
	local warning, card = env.ShardTransferImminentFrame, env.TonalUIChat
	near(env.ChatAlertFrame:GetBottom() * T.Bars.Scaled(env.ChatAlertFrame), card:GetTop() + T.dp(8), 1)
	warning:Show()
	client:settle()
	near(warning:GetBottom() * T.Bars.Scaled(warning), card:GetTop() + T.dp(8), 1)
	noErrors(client)
end)

test("a scrap of the next name does not show before the button for the hidden ones", function()
	local seen = false
	for _, screen in ipairs(SCREENS) do
		for more = 0, 60, 6 do
			local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2], ["chat.width"] = 340 + more } })
			for _, name in ipairs({ "Whispers", "Trade and services", "Loot and money" }) do env.FCF_OpenNewWindow(name) end
			client:selectChat(env.ChatFrame1)
			local dock = env.GENERAL_CHAT_DOCK
			for _ = 1, 20 do dock.scrollFrame.scripts.OnMouseWheel(dock.scrollFrame, 1) end
			if dock.overflowButton:IsShown() and dock.scrollFrame:GetHorizontalScroll() == 0 then
				local _, _, right = dock.scrollFrame:rect()
				for _, frame in ipairs(env.FCFDock_GetChatFrames(dock)) do
					local l, _, r = env[frame:GetName() .. "Tab"]:rect()
					if not frame.isStaticDocked and l > select(1, dock.scrollFrame:rect()) + 1 and l < right - 0.5 and r > right + 0.5 then
						seen = true
						assert(right - l >= T.dp(24) - 1, "a scrap of " .. right - l)
					end
				end
			end
			noErrors(client)
		end
	end
	assert(seen, "no name was cut")
end)
