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
local function color(w) return ("%.2f %.2f %.2f"):format(unpack(w.painted)) end
local function role(T, name) return ("%.2f %.2f %.2f"):format(T.Theme.Color(name)) end
local function point(client, w) client.cursorX, client.cursorY = w:GetCenter() end

-- Bags ------------------------------------------------------------------------

test("the bag bar shows under the pointer and while an item is carried", function()
	local T, client, env = start()
	local bar, bag = env.BagsBar, env.CharacterBag0Slot
	equal(bar.alpha, 0)
	point(client, bag)
	bag.scripts.OnEnter(bag)
	client:settle()
	equal(bar.alpha, 1)
	client.cursorX, client.cursorY = 10, 900
	client:settle()
	equal(bar.alpha, 0)
	client:carry("item")
	client:settle()
	equal(bar.alpha, 1)
	client:carry(nil)
	client:settle()
	equal(bar.alpha, 0)
	noErrors(client)
end)

test("it can stay, or go away with its clicks", function()
	local T, client, env = start({ set = { ["bags.show"] = "always" } })
	equal(env.BagsBar.alpha, 1)
	local corner = T.Bars.Corner()
	local mouse
	env.KeyRingButton.EnableMouse = function(_, on) mouse = on end
	T.Settings.Set("bags.show", "never")
	client:settle()
	equal(env.BagsBar.alpha, 0)
	equal(mouse, false)
	assert(T.Bars.Corner() < corner, "it still takes room")
	noErrors(client)
end)

test("bags keep our look when the game draws them again", function()
	local T, client, env = start()
	local bag = env.CharacterBag1Slot
	equal(env.BagsBar.BorderArt.texture, nil)
	bag:UpdateTextures()
	equal(bag:GetNormalTexture().alpha, 0)
	equal(bag:GetHighlightTexture().texture, T.Media.IconShape)
	assert(bag.SlotHighlightTexture.texture:find("Ring"))
	env.BagsBar:UpdateDividers()
	for line in env.BagsBar.HorizontalDividersPool:EnumerateActive() do equal(line.alpha, 0) end
	noErrors(client)
end)

test("without our bars the bag bar is the game's", function()
	local T, client, env = start({ set = { ["bars.on"] = false } })
	equal(env.BagsBar.alpha, 1)
	equal(env.BagsBar.BorderArt.texture, "stone")
	noErrors(client)
end)

-- Bubbles ---------------------------------------------------------------------

local function cardOf(bubble) for _, child in ipairs({ bubble.holder:GetChildren() }) do if child.tail then return child end end end

test("a speech bubble gets a card, once, and a hidden list is left alone", function()
	local T, client, env = start()
	equal(env.ChatBubbleFont.path, T.Media.Regular)
	local bubble = client:speak("Hello there")
	client:update(0.02)
	local card = assert(cardOf(bubble))
	equal(bubble.holder.Center.texture, nil)
	equal(bubble.holder.Tail.texture, nil)
	local l, b, r, t = bubble.holder.String:rect()
	local x, y, z, w = card:rect()
	equal(("%d %d %d %d"):format(x, y, z, w), ("%d %d %d %d"):format(l - 14, b - 10, r + 14, t + 10))
	local parts = #bubble.holder.children
	client:speak("Again", { again = bubble })
	client:settle()
	equal(#bubble.holder.children, parts)
	client.hideBubbles = true
	client:speak("Secret")
	client:settle()
	noErrors(client)
end)

test("bubbles the game forbids are not touched, and looking ends", function()
	local T, client, env = start()
	client:speak("In a dungeon", { forbidden = true })
	client:settle()
	local asked, all = 0, env.C_ChatBubbles.GetAllChatBubbles
	env.C_ChatBubbles.GetAllChatBubbles = function(...) asked = asked + 1; return all(...) end
	client:settle()
	equal(asked, 0)
	noErrors(client)
end)

test("bubbles can stay the game's", function()
	local T, client, env = start({ set = { ["bubbles.on"] = false } })
	local bubble = client:speak("Hello")
	client:settle()
	equal(cardOf(bubble), nil)
	equal(env.ChatBubbleFont.path, nil)
end)

-- Tracker ---------------------------------------------------------------------

local function trackerCard(env) for _, child in ipairs({ env.ObjectiveTrackerFrame:GetChildren() }) do if child.fit then return child end end end

test("the quest tracker stands on a card that reaches to the last quest", function()
	local T, client, env = start()
	client:quest({ "The Fargodeep Mine", { "0/1 Mine scouted" } })
	client:update(0.02)
	local card, tracker = trackerCard(env), env.ObjectiveTrackerFrame
	equal(tracker.Header.Background.texture, nil)
	equal(color(tracker.Header.Text), role(T, "onNight"))
	equal(card:GetBottom(), tracker.NineSlice:GetBottom())
	assert(card:GetLeft() >= 0 and card.r <= client.width - 8, "it leaves the screen")
	local _, map = env.TonalUIMinimap:rect()
	assert(card:GetTop() < map, "it is under the map")
	client:click(tracker.Header.MinimizeButton)
	client:update(0.02)
	equal(card:GetBottom(), tracker.Header:GetBottom() - T.dp(6))
	client:click(tracker.Header.MinimizeButton)
	client:update(0.02)
	equal(card:GetBottom(), tracker.NineSlice:GetBottom())
	noErrors(client)
end)

test("the arrow of a section follows when the game opens it", function()
	local T, client, env = start()
	local module = env.QuestObjectiveTracker
	local face
	for _, child in ipairs({ module.Header.MinimizeButton:GetChildren() }) do face = child.glyph and child or face end
	module:SetCollapsed(true)
	client:update(0.02)
	equal(face.glyph.icon, "keyboard_arrow_down")
	module:SetCollapsed(false)
	client:update(0.02)
	equal(face.glyph.icon, "keyboard_arrow_up")
	noErrors(client)
end)

test("quest titles change color, but not those for difficulty", function()
	local T, client = start()
	local plain, hard = client:quest({ "Plain" }), client:quest({ "Hard", hard = true })
	equal(color(plain.HeaderText), role(T, "onNight"))
	equal(color(hard.HeaderText), "1.00 0.10 0.10")
	plain.over = true
	plain:UpdateHighlight()
	equal(color(plain.HeaderText), role(T, "nightPrimary"))
	noErrors(client)
end)

test("the round buttons, items and progress get our look and keep it", function()
	local T, client, env = start()
	local block = client:quest({ "Quest", {}, selected = true, item = true, progress = 40 })
	local button = block.poiButton
	equal(button.NormalTexture.alpha, 0)
	local shape
	for _, child in ipairs({ button:GetChildren() }) do shape = child.shape or shape end
	equal(color(shape), role(T, "nightPrimary"))
	button.selected = false
	button:UpdateButtonStyle()
	equal(button.NormalTexture.alpha, 0)
	equal(color(shape), role(T, "nightContainer"))
	equal(block.ItemButton.NormalTexture.alpha, 0)
	local bar = env.QuestObjectiveTracker.usedProgressBars[1].Bar
	equal(bar.BorderLeft.texture, nil)
	equal(bar.ground.texture, nil)
	equal(bar.fill.alpha, 0)
	noErrors(client)
end)

test("the tracker can come without a card, late, or stay the game's", function()
	local T, client, env = start({ set = { ["tracker.card"] = false } })
	equal(trackerCard(env), nil)
	equal(env.ObjectiveTrackerFrame.Header.Background.texture, nil)
	noErrors(client)
	T, client, env = start({ set = { ["tracker.on"] = false } })
	equal(env.ObjectiveTrackerFrame.Header.Background.texture, "stone")
	equal(env.ObjectiveTrackerFont12.path, nil)
	noErrors(client)
end)

-- Notices ---------------------------------------------------------------------

test("the world refresh warning stands above the typing field and folds away", function()
	local T, client, env = start()
	client:refreshWarning("World refresh in 5 Minutes")
	client:update(0.02)
	local frame, fold, box = env.ShardTransferImminentFrame, env.ShardTransferImminentMinimizeButton, env.ChatFrame1.editBox
	for _, region in ipairs({ frame:GetRegions() }) do equal(region.texture, nil) end
	equal(color(frame.Text), role(T, "onNight"))
	local _, _, _, top = box:rect()
	local l, b = frame:rect()
	assert(b >= top, "on the typing field")
	local fl, _, fr = fold:rect()
	assert(fl >= box:rect() - 0.5 and fr <= l, "the button stands left of the warning")
	client:click(fold)
	equal(frame:IsShown(), false)
	equal(fold:IsVisible(), true)
	equal(env.BNToastFrame.IconTexture.texture, "face")
	noErrors(client)
end)

-- Our disc on a toast: the frame with a shape and a glyph.
local function discOf(toast)
	for _, layer in ipairs(toast.children) do
		for _, child in ipairs(layer.children or {}) do
			for _, part in ipairs(child.children or {}) do
				if part.kind == "FontString" and part.icon and part.icon ~= "close" then return child, part end
			end
		end
	end
end

test("toasts and the world refresh warning keep clear of the pet's card at every scale", function()
	for _, screen in ipairs({ { 1080, 1 }, { 1080, 1.4 }, { 1440, 1.4 } }) do
		local _, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
		client:friendToast("ONLINE")
		client:update(0.02)
		local l, b, r, t = env.BNToastFrame:rect()
		local pl, pb, pr, pt = env.TonalUIPet:rect()
		assert(l >= pr or r <= pl or b >= pt or t <= pb, ("on the pet at %d, %.1f"):format(screen[1], screen[2]))
		assert(b >= 0 and t <= screen[1], "on screen")
		client:refreshWarning("World refresh in 5 Minutes")
		client:update(0.02)
		l, b, r, t = env.ShardTransferImminentFrame:rect()
		assert(l >= pr or r <= pl or b >= pt or t <= pb, ("the warning on the pet at %d, %.1f"):format(screen[1], screen[2]))
		assert(b >= 0 and t <= screen[1], "the warning on screen")
		noErrors(client)
	end
end)

test("Battle.net toasts stand above the chat on screen, with our icon inside the card", function()
	local T, client, env = start()
	local friend, box = env.BNToastFrame, env.ChatFrame1.editBox
	client:friendToast("ONLINE")
	client:update(0.02)
	local l, b, r, t = friend:rect()
	assert(l >= 0, "off the left edge of the screen: " .. l)
	local cl = T.Chat.Card(env.ChatFrame1):rect()
	near(l, cl, 0.5, "left edge of the card")
	assert(b >= select(4, box:rect()), "on the typing field")
	equal(friend.IconTexture.alpha, 0)
	local disc, glyph = discOf(friend)
	local dl, db, dr, dt = disc:rect()
	assert(dl >= l and dr <= l + 44 and db >= b and dt <= t, "the disc leaves the room left of the texts")
	near((db + dt) / 2, (b + t) / 2, 0.5, "the disc is in the middle")
	equal(glyph.icon, "person")
	client:friendToast("NEW_INVITE")
	equal(glyph.icon, "handshake")
	client:friendToast("BROADCAST")
	equal(glyph.icon, "chat")

	-- The world refresh warning takes the place above the field, and the toasts go above it.
	client:refreshWarning("World refresh in 5 Minutes")
	client:update(0.02)
	local _, fb = friend:rect()
	local _, _, _, wt = env.ShardTransferImminentFrame:rect()
	assert(fb >= wt, "the toast lies on the warning")
	env.ShardTransferImminentFrame:Hide()
	client:update(0.02)
	near(select(2, friend:rect()), b, 0.5, "back in its place")
	noErrors(client)
end)

test("without our chat the warning only changes its look", function()
	local T, client, env = start({ set = { ["chat.on"] = false } })
	equal(env.ShardTransferImminentFrame.points.BOTTOMLEFT.x, 30)
	client:refreshWarning("World refresh in 5 Minutes")
	noErrors(client)
end)

test("each heading of the tracker is a pill behind its words, without a line", function()
	local T, client, env = start({})
	for _, header in ipairs({ env.ObjectiveTrackerFrame.Header, env.QuestObjectiveTracker.Header }) do
		local pills = 0
		for _, child in ipairs(header.children) do
			if child.isFrame and child.fit then
				pills = pills + 1
				assert(child:GetFrameLevel() < header:GetFrameLevel(), "over the words")
				near(child:GetHeight(), 2 * T.dp(13), 0.01)
				local l, b, r, t = child:rect()
				local tl, tb, tr, tt = header.Text:rect()
				assert(l < tl and b <= tb and t >= tt and r > tr)
				-- The arrow is in the middle of the round end.
				for _, face in ipairs(header.MinimizeButton.children) do
					if face.glyph then local gl, _, gr = face.glyph:rect(); near((gl + gr) / 2, r - T.dp(13), 4) end
				end
			end
		end
		equal(pills, 1)
	end
	equal(client.errors[1], nil)
end)

test("the pills line up, though the game gives a section its place and scale after the login", function()
	local early = true
	local T, client, env = start({ before = function(client)
		local header = client.env.QuestObjectiveTracker.Header
		for _, frame in ipairs({ header, header.MinimizeButton }) do
			frame.GetEffectiveScale = function() return early and 1.8 or 1 end
		end
	end })
	early = false
	env.QuestObjectiveTracker:SetContainer(env.ObjectiveTrackerFrame)
	client:settle()
	local function edges(header)
		local pill, arrow
		for _, child in ipairs(header.children) do if child.isFrame and child.fit then pill = child end end
		for _, face in ipairs(header.MinimizeButton.children) do arrow = face.glyph or arrow end
		local l, _, r = pill:rect()
		local al, _, ar = arrow:rect()
		return l, r, (al + ar) / 2
	end
	local l, r, arrow = edges(env.ObjectiveTrackerFrame.Header)
	local ml, mr, marrow = edges(env.QuestObjectiveTracker.Header)
	equal(ml, l)
	equal(mr, r)
	-- The stand-in gives both arrows the place of a section's, so ours stands NUDGE further out.
	near(arrow - marrow, 3, 0.01)
	equal(client.errors[1], nil)
end)
