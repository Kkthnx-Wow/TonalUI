-- The game's character window and its menu in our look.
local Fake = require("fake")

local function start()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

-- Our ring on a slot: the only picture of a ring on it that shows.
local function ring(button)
	for _, part in ipairs(button.children) do
		if part.kind == "Texture" and tostring(part.texture):find("Ring") and part.layer == "OVERLAY" then return part end
	end
end

-- ---------------------------------------------------------------------------
-- The frame around the window that the controller is in
-- ---------------------------------------------------------------------------

-- Our ring in one of the game's glows: the picture, and the frame it lies in.
local function focusRing(glow)
	for _, layer in ipairs({ glow:GetChildren() }) do
		for _, part in ipairs({ layer:GetRegions() }) do
			if tostring(part.texture):find("Ring") then return part, layer end
		end
	end
end

-- The width of the line in pixels, from the file it is drawn with and how that is scaled.
local function wide(ring)
	return ring.texture:match("Ring%d+%-(%d+)") * ring.scale
end

local function cardOf(frame, holder)
	for _, layer in ipairs({ (holder or frame):GetChildren() }) do
		if layer.shape and layer.shadow then return layer end
	end
end

test("the window with the controller has a ring of ours along its card, and none around its header", function()
	local client = Fake.new({ gamepad = true })
	client:worldMap()
	local T, env = client:loadAll(), client.env
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client:gameMenu()
	client:character()
	env.WorldMapFrame:Show()
	local menu, map = env.GameMenuFrame, env.WorldMapFrame
	for name, window in pairs({
		menu = { menu.FrameGlow, cardOf(menu, menu.Border), menu },
		character = { env.CharacterFrame.FrameGlow, cardOf(env.CharacterFrame), env.CharacterFrame },
		map = { map.BorderFrame.FrameGlow, cardOf(map), map },
	}) do
		local glow, card, frame = unpack(window)
		local ring, layer = focusRing(glow)
		assert(ring, name .. ": no ring")
		equal(glow.GlowTexture:GetAlpha(), 0, name)
		equal(#{ glow:GetChildren() }, 1, name .. ": one ring")
		equal(ring:IsVisible(), false, name .. ": the window is not chosen")
		glow:Show()
		equal(ring:IsVisible(), true, name)
		for i, side in ipairs({ ring:rect() }) do near(side, (select(i, card:rect())), 0.01, name .. ": side " .. i) end
		equal(ring.radius, card.shape.radius, name)
		-- Where the game has its own, on the map above the window itself.
		equal(layer:GetFrameLevel(), glow:GetFrameLevel(), name)
		equal(layer:GetFrameStrata(), name == "map" and "HIGH" or frame:GetFrameStrata(), name)
		local r, g, b = T.Theme.Color("nightPrimary")
		near(ring.painted[1], r, 0.01); near(ring.painted[2], g, 0.01); near(ring.painted[3], b, 0.01)
		-- The color and the opacity that the player chose in the game (FocusEffects.lua:75-90).
		glow.GlowTexture:SetVertexColor(0.3, 0.5, 1)
		equal(glow.GlowTexture:GetAlpha(), 0, name .. ": another color")
		glow:SetAlpha(0.4)
		equal(ring:GetAlpha() == 1 and not layer.ownAlpha, true)
		glow:Hide()
		equal(ring:IsVisible(), false, name)
	end
	equal(menu.FrameGlow.HeaderGlowTexture:GetAlpha(), 0)
	T.Settings.Set("size.scale", 1.4)
	equal(focusRing(menu.FrameGlow).radius, cardOf(menu, menu.Border).shape.radius, "another scale")
	equal(client.errors[1], nil)
end)

test("the ring is as wide around every window, whatever its corners, at 1080 and 1440 lines", function()
	for height, want in pairs({ [1080] = 2, [1440] = 3 }) do
		local client = Fake.new({ gamepad = true, height = height })
		local T, env = client:loadAll(), client.env
		client:event("PLAYER_LOGIN")
		client:settle()
		-- A window of the game does not grow with our scale, and neither do its corners.
		for _, scale in ipairs({ 1, 1.4 }) do
			T.Settings.Set("size.scale", scale)
			local least, most = math.huge, 0
			for name, frame in pairs({ menu = env.GameMenuFrame, character = env.CharacterFrame }) do
				local ring = focusRing(frame.FrameGlow)
				local file = ring.texture:gsub(".*TonalUI\\", ""):gsub("\\", "/")
				assert(io.open(file, "rb"), "no file " .. file):close()
				near(wide(ring), want, 0.3, name .. " at " .. height .. ", scale " .. scale)
				least, most = math.min(least, wide(ring)), math.max(most, wide(ring))
			end
			near(most, least, 0.45, "side by side at " .. height .. ", scale " .. scale)
		end
		equal(client.errors[1], nil)
	end
end)

test("a question with the controller has its ring above the card, though the game's glow lies below all", function()
	local client = Fake.new({ gamepad = true })
	local T, env = client:loadAll(), client.env
	client:event("PLAYER_LOGIN")
	client:settle()
	local frame = env.CreateFrame("Frame", nil, env.UIParent)
	frame:SetSize(300, 100)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("DIALOG")
	client.focusGlow(frame, nil, true)
	-- It may already be chosen when we dress it.
	frame.FrameGlow:Show()
	local card = T.Look.Card(frame, 28)
	local _, layer = focusRing(frame.FrameGlow)
	equal(layer:GetFrameStrata(), "DIALOG", "chosen before it was dressed")
	frame.FrameGlow:Hide()
	frame:SetFrameLevel(40)
	frame.FrameGlow:Show()
	equal(layer:GetFrameStrata(), "DIALOG")
	equal(layer:GetFrameLevel() > card:GetFrameLevel(), true)
	-- The game puts a question higher while it is open.
	frame.FrameGlow:Hide()
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame.FrameGlow:SetFrameStrata("BACKGROUND")
	frame.FrameGlow:Show()
	equal(layer:GetFrameStrata(), "FULLSCREEN_DIALOG")
	-- After a reload the question can be open already. The game has set its strata by then, which takes the glow
	-- along, and only the level is too low (StaticPopup.lua:910).
	local open = env.CreateFrame("Frame", nil, env.UIParent)
	open:SetSize(300, 100)
	open:SetPoint("CENTER")
	client.focusGlow(open, nil, true)
	open:SetFrameLevel(20)
	open:SetFrameStrata("DIALOG")
	open.FrameGlow:Show()
	card = T.Look.Card(open, 28)
	_, layer = focusRing(open.FrameGlow)
	equal(layer:GetFrameStrata(), "DIALOG")
	equal(layer:GetFrameLevel() > open:GetFrameLevel() and layer:GetFrameLevel() > card:GetFrameLevel(), true, "open before we came")
	equal(client.errors[1], nil)
end)

test("without a controller no window has a ring", function()
	local client = Fake.new()
	local _, env = client:loadAll(), client.env
	client:event("PLAYER_LOGIN")
	client:settle()
	client:gameMenu()
	client:character()
	equal(#{ env.GameMenuFrame.FrameGlow:GetChildren() }, 0)
	equal(#{ env.CharacterFrame.FrameGlow:GetChildren() }, 0)
	equal(client.errors[1], nil)
end)

test("a card inside a window takes no ring from it, and a window that is not dressed keeps the game's glow", function()
	local client = Fake.new({ gamepad = true, saved = { version = 1, profiles = { Default = { ["gamemenu.on"] = false } } } })
	local T, env = client:loadAll(), client.env
	client:event("PLAYER_LOGIN")
	client:settle()
	local menu = client:gameMenu()
	equal(focusRing(menu.FrameGlow), nil)
	equal(menu.FrameGlow.GlowTexture:GetAlpha(), 1)
	equal(menu.FrameGlow.HeaderGlowTexture:GetAlpha(), 1)
	-- A question of the auction house: its card hangs on its own border.
	local window = env.CreateFrame("Frame", nil, env.UIParent)
	local glow, dialog = client.focusGlow(window), env.CreateFrame("Frame", nil, window)
	T.Look.Card(dialog, 28, env.CreateFrame("Frame", nil, dialog))
	equal(focusRing(glow), nil)
	-- The window of the master looter has a second frame of the game, which always shows with a controller, also when
	-- another window is chosen (GroupLootFrame.lua:833). A ring there would say the wrong thing.
	local second = client.focusGlow(window)
	window.FrameGlow, window.HighlightFrame = glow, second
	T.Look.Card(window, 28)
	T.Look.Card(window, 28)
	equal(#{ glow:GetChildren() }, 1, "one ring, however often a card is made")
	equal(focusRing(second), nil, "a ring in the frame that always shows")
	equal(second.GlowTexture:GetAlpha(), 0)
	-- A card on a frame of ours with other sides than its window, such as the help.
	local help = env.CreateFrame("Frame", nil, env.UIParent)
	local spot = env.CreateFrame("Frame", nil, help)
	client.focusGlow(help)
	help:SetSize(400, 300)
	help:SetPoint("CENTER")
	spot:SetPoint("TOPLEFT", 10, -30)
	spot:SetPoint("BOTTOMRIGHT", -10, 0)
	T.Look.Card(spot, 28, help)
	local ring = focusRing(help.FrameGlow)
	for i, side in ipairs({ ring:rect() }) do near(side, (select(i, spot:rect())), 0.01, "the ring of a card with other sides, " .. i) end
	equal(client.errors[1], nil)
end)

-- HasFocus() answered with a secret value in the game (2026-12-24).
test("the ring of a field follows the two events when the focus is a hidden value", function()
	local _, T, env = start()
	for _, case in ipairs({ { Fake.hide(true), false }, { true, true }, { false, false } }) do
		local box = env.CreateFrame("EditBox", nil, env.UIParent)
		box.HasFocus = function() return case[1] end
		T.Look.FocusRing(box, 4)
		local ring = box.children[#box.children]
		equal(ring:IsShown(), case[2], "at the start")
		box.scripts.OnEditFocusGained(box)
		equal(ring:IsShown(), true)
		box.scripts.OnEditFocusLost(box)
		equal(ring:IsShown(), false)
	end
end)

test("a hidden name of a picture counts as another picture", function()
	local client, T, env = start()
	local texture = env.UIParent:CreateTexture()
	texture.GetAtlas = function() return Fake.hide("Options_Tab_Active_Left") end
	equal(T.Look.Shows(texture, "Options_Tab_Active_Left"), false)
	texture.GetAtlas = function() return "options_tab_active_left" end
	equal(T.Look.Shows(texture, "Options_Tab_Active_Left"), true)
	texture.GetAtlas = function() end
	equal(T.Look.Shows(texture, "Options_Tab_Active_Left"), false)
	equal(client.errors[1], nil)
end)

test("a worn item has a ring in the color of its quality", function()
	local client = start()
	client:character()
	local button = client:gear(1, "Icon1", 0.64, 0.21, 0.93)
	local r = ring(button)
	equal(r:IsShown(), true)
	equal(r.alpha, 1)
	near(r.painted[1], 0.64, 0.01)
	near(r.painted[3], 0.93, 0.01)
	equal(button.IconBorder.alpha, 0)
	equal(button.icon.alpha, 1)
	client:gear(1, "Icon2")
	equal(r:IsShown(), false)
	client:gear(1, nil)
	assert(button.icon.alpha < 1)
	equal(client.errors[1], nil)
end)

test("the slots keep the game's clicks", function()
	local client, _, env = start()
	client:character()
	env.CharacterHeadSlot:Click("RightButton")
	equal(client.usedSlot, 1)
end)

test("each group of values is one card", function()
	local client, _, env = start()
	client:character()
	client:stats({ { "General" }, { "Health:", "10" }, { "Mana:", "5" }, { "Weapons" }, { "Main Hand:", "2 - 3" } })
	local rows = env.CharacterStatsPaneScrollBox.ScrollBox.rows
	-- How far the shape reaches past its row, above and below.
	local function reach(row)
		for _, clip in ipairs(row.children) do
			if clip.clips then
				local _, b, _, t = clip:rect()
				local _, bb, _, bt = clip.children[1]:rect()
				return bt - t, b - bb
			end
		end
	end
	local function check(i, above, below)
		local a, b = reach(rows[i])
		equal(a > 0, above, "above " .. i)
		equal(b > 0, below, "below " .. i)
	end
	check(1, false, true)
	check(2, true, true)
	check(3, true, false)
	check(4, false, true)
	check(5, true, false)
	-- The same rows, filled again with a longer group.
	client:stats({ { "General" }, { "Health:", "10" }, { "Mana:", "5" } })
	check(3, true, false)
	equal(client.errors[1], nil)
end)

test("the mask of the portrait stays inside its picture", function()
	local client, _, env = start()
	client:character()
	local box = env.CharacterFrame.PortraitContainer
	local l, b, r, t = box.portrait:rect()
	local ml, mb, mr, mt = box.CircleMask:rect()
	assert(ml > l and mb > b and mr < r and mt < t)
	near(mr - ml, 40, 0.01)
end)

test("with your gear the portrait is our icon of your class, on other pages your whole face", function()
	local client, _, env = start()
	client:character()
	local portrait = env.CharacterFrame.PortraitContainer.portrait
	assert(portrait.texture:find("Classes\\MAGE-", 1, true), portrait.texture)
	local left, right = portrait:GetTexCoord()
	near(portrait:GetWidth() / (right - left), 28, 0.01)
	client:character("ReputationFrame")
	equal(portrait.texture, "Face")
	equal((portrait:GetTexCoord()), 0)
	client:character()
	assert(portrait.texture:find("Classes\\MAGE-", 1, true), portrait.texture)
	equal(client.errors[1], nil)
end)

test("pages, titles and sets can be filled again", function()
	local client, _, env = start()
	local list = { { kind = "header", name = "Alliance" }, { kind = "faction", name = "Stormwind", text = "Honored", color = { 0, 0.6, 0.1 } } }
	client:character("ReputationFrame")
	client:page("ReputationFrame", list)
	list[1].closed = true
	client:page("ReputationFrame", list)
	client:page("SkillsFrame", { { kind = "skill", name = "Cooking", share = 0.5, text = "1 / 2" } })
	client:page("TokenFrame", { { kind = "token", name = "Honor", text = "4" } })
	client:page("StatisticsFrame", { { kind = "statistic", name = "Deaths", text = "4" } })
	client:sets({ { name = "Tank", selected = true }, { name = "Lost", lost = true } })
	client:titles({ "None", "Scout" })
	env.ReputationFrame.ReputationDetailFrame:Refresh()
	client:collapse(true)
	client:collapse(false)
	equal(client.errors[1], nil)
	-- A set that misses items stays red.
	near(env.PaperDollFrame.EquipmentManagerPane.ScrollBox.rows[2].text.painted[1], 1, 0.01)
end)

test("the menu is dressed each time it opens, also in combat", function()
	local client, T, env = start()
	local menu, made = client:gameMenu()
	for _ = 1, 3 do
		menu, made = client:gameMenu(true)
	end
	local primary = { T.Theme.Color("nightPrimary") }
	local function shape(b)
		for _, part in ipairs(b.children) do
			if part.kind == "Texture" and part.role and part.layer == "BACKGROUND" then return part end
		end
	end
	for name, b in pairs(made) do
		equal(shape(b).role, name == "Return to Game" and "nightPrimary" or "nightRaised", name)
		equal(b.Left.alpha, 0)
	end
	near(shape(made["Return to Game"]).painted[1], primary[1], 0.01)
	-- Nothing of ours among the children the menu measures.
	for _, child in ipairs({ menu:GetChildren() }) do
		assert(child == menu.Border or child == menu.Header or child == menu.FrameGlow or child.Left, "a foreign child")
	end
	equal(client.errors[1], nil)
end)

test("the menu has our button below the options, in the same place each time", function()
	local client, T, env = start()
	local menu, made
	for _ = 1, 3 do
		menu, made = client:gameMenu()
		menu:Layout()
	end
	local own
	for _, child in ipairs(menu.Border.children) do
		if child.kind == "Button" then own = child end
	end
	equal(own:GetText(), "TonalUI")
	near(own:GetTop(), made.Options:GetBottom(), 0.01)
	near(made.Shop:GetTop(), own:GetBottom(), 0.01)
	near(made.AddOns:GetTop(), made.Shop:GetBottom() - 20, 0.01)
	near(made["Return to Game"]:GetBottom() - menu:GetBottom(), 34, 0.01)
	client.combat = true
	own:Click()
	equal(menu:IsShown(), true)
	client.combat = false
	own:Click()
	equal(menu:IsShown(), false)
	equal(T.Window.IsOpen(), true)
	equal(client.errors[1], nil)
end)

-- The shape of one role in a frame or in the parts of it.
local function shape(frame, role)
	for _, part in ipairs(frame.children) do
		if part.kind == "Texture" and part.role == role then return part end
		local found = part.isFrame and shape(part, role)
		if found then return found end
	end
end

test("the panels keep one distance, open and folded", function()
	local client, _, env = start()
	client:character()
	local window = env.CharacterFrame
	local l, b, r = window:rect()
	local left, right = shape(window.LeftPaneHost, "nightRaised"), shape(window.RightPaneHost, "nightRaised")
	local pl, pb, pr = left:rect()
	local ql, qb, qr = right:rect()
	near(pl - l, 8, 0.01); near(pb - b, 8, 0.01)
	near(ql - pr, 8, 0.01)
	near(r - qr, 8, 0.01); near(qb - b, 8, 0.01)
	client:collapse(true)
	local _, _, edge = window:rect()
	local _, _, folded = left:rect()
	near(edge - folded, 8, 0.01)
	-- The two round buttons at the corner do not touch.
	local _, bottom = window.CloseButton:rect()
	local _, _, _, top = window.RightPaneToggleButton:rect()
	assert(bottom - top >= 2, "the buttons touch")
end)

test("ammunition has no ring, like in the game", function()
	local client, _, env = start()
	client:character()
	equal(ring(env.CharacterAmmoSlot), nil)
	assert(ring(env.CharacterHeadSlot))
	equal(client.errors[1], nil)
end)

test("the arrow of an open slot points back", function()
	local client, _, env = start()
	client:character()
	local function glyph(arrow)
		for _, part in ipairs(arrow.children) do
			if part.icon then return part.icon end
		end
	end
	local arrow = env.CharacterShoulderSlot.popoutButton
	client:flyout(3, { { icon = "Icon1", color = { 0, 0.4, 0.9 } }, { icon = "Icon2" } })
	equal(glyph(arrow), "chevron_left")
	equal(glyph(env.CharacterNeckSlot.popoutButton), "chevron_right")
	equal(arrow:GetNormalTexture().alpha, 0)
	-- The items in the list are dressed like the slots, also one that comes later.
	client:flyout(3, { { icon = "Icon1" }, { icon = "Icon2" }, { icon = "Icon3", color = { 0.64, 0.21, 0.93 } } })
	local buttons = env.EquipmentFlyoutFrame.buttons
	equal(ring(buttons[1]):IsShown(), false)
	near(ring(buttons[3]).painted[1], 0.64, 0.01)
	equal(env.EquipmentFlyoutFrame.buttonFrame.bg1.alpha, 0)
	equal(client.errors[1], nil)
end)

test("a standing keeps its color when the theme changes", function()
	local client, T, env = start()
	client:character("ReputationFrame")
	local list = { { kind = "faction", name = "Stormwind", text = "Honored", color = { 0, 0.6, 0.1 } } }
	client:page("ReputationFrame", list)
	local found
	for _, w in ipairs(client.widgets) do
		if w.kind == "Texture" and w.painted and math.abs(w.painted[2] - 0.6) < 0.001 and w.painted[1] == 0 then found = w end
	end
	assert(found, "no bar in the color of the game")
	T.Fire("ThemeChanged")
	near(found.painted[2], 0.6, 0.001)
	equal(found.painted[1], 0)
end)

test("the window that names a set opens twice", function()
	local client, _, env = start()
	client:character()
	local popup = client:naming()
	popup:Hide()
	client:naming()
	local buttons = popup.IconSelector.ScrollBox.rows
	assert(buttons[1].Icon.mask and buttons[3].SelectedTexture:IsShown())
	equal(client.errors[1], nil)
end)

test("the rail is as long as the pages there are", function()
	local client, _, env = start()
	client:character()
	local tabs = env.CharacterFrame.ModeTabs.Tabs
	local rail = shape(env.CharacterFrame.ModeTabs, "night")
	local _, b, _, t = rail:rect()
	tabs[6]:Hide()
	env.CharacterFrame:UpdateTabLayout()
	local _, b2, _, t2 = rail:rect()
	near(t2, t, 0.01)
	assert(b2 > b + 40)
end)

test("the face for the mood of the pet is ours, and only on the pet's page", function()
	local client = Fake.new()
	client.mood = 1
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	client:character("PaperDollFrame")
	local info = client.env.PetPaperDollPetHappinessInfo
	info:UpdateHappiness()
	equal(info.alpha, 0, "looks out from behind the head slot")
	client:petPage(true)
	equal(info.alpha, 1)
	equal(info.Texture.alpha, 0)
	local glyph
	for _, part in ipairs(info.children) do if part.kind == "FontString" then glyph = part end end
	equal(glyph.icon, "sentiment_dissatisfied")
	equal(glyph.role, "nightDanger")
	client.mood = 3
	info:UpdateHappiness()
	equal(glyph.icon, "sentiment_satisfied")
	client:petPage(false)
	equal(info.alpha, 0)
	-- The buttons over the model have our signs too.
	local controls = client.env.PaperDollFrame.CharacterModelScene.ControlFrame
	for _, name in ipairs({ "zoomInButton", "zoomOutButton", "rotateLeftButton", "rotateRightButton", "resetButton" }) do
		equal(controls[name].Icon.alpha, 0, name)
	end
	equal(client.errors[1], nil)
end)

test("a button of the game's windows shows that it is held", function()
	local client, _, env = start()
	client:character()
	local close = env.CharacterFrame.CloseButton
	local light
	for _, part in ipairs(close.children) do
		if part.layer == "HIGHLIGHT" and part.role == "onNight" then light = part end
	end
	local rest = light.alpha
	close.scripts.OnMouseDown(close, "LeftButton")
	assert(light.alpha > rest)
	close.scripts.OnMouseUp(close, "LeftButton")
	equal(light.alpha, rest)
	equal(client.errors[1], nil)
end)

test("our texts in the game's windows lose the shadow of the game's font", function()
	local client = Fake.new()
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	local text = client.env.UIParent:CreateFontString()
	text:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	text:SetShadowOffset(1, -1)
	T.Look.Words(text, "onNight")
	local x, y = text:GetShadowOffset()
	equal(x, 0)
	equal(y, 0)
end)

test("windows: the corners of the game's windows do not grow with our scale", function()
	local client = Fake.new({})
	local T = client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	local parent = client.env.UIParent
	local function card(radius)
		local window = client.env.CreateFrame("Frame", nil, parent)
		window:SetPoint("CENTER"); window:SetSize(320, 84)
		return T.Look.Card(window, radius)
	end
	local dialog, bubble = card(28), card(12)
	-- Also for a card that was there before the player chose another scale.
	for _, scale in ipairs({ 1, 1.4, 0.8 }) do
		T.Settings.Set("size.scale", scale)
		for _, part in ipairs({ dialog, bubble, card(28), card(12) }) do
			equal(T.dp(part.shape.radius), part.radius)
			-- The shadow follows as the shared level says.
			local same = T.Controls.Elevate(client.env.CreateFrame("Frame", nil, parent), 3, part.shape.radius)
			near(part.shadow.size, same.size, 0.001)
		end
	end
	equal(client.errors[1], nil)
end)
