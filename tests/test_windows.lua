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
		assert(child == menu.Border or child == menu.Header or child.Left, "a foreign child")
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
