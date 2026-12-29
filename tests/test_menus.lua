-- The game's menus.
local Fake = require("fake")

local function start(set, gamepad)
	local client = Fake.new({ gamepad = gamepad, saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function is(T, color, role)
	local r, g, b = T.Theme.Color(role)
	near(color[1], r, 0.01, role); near(color[2], g, 0.01, role); near(color[3], b, 0.01, role)
end

local ROWS = { { "title", "Loot" }, { "button", "Set Focus", sub = true }, { "check", "Ranks", on = true }, { "check", "Passive" }, { "radio", "Group", on = true }, { "radio", "Free" }, { "title", "Red", color = { 1, 0, 0 } } }

test("rows get our signs, words and light", function()
	local client, T = start()
	local menu = client:menu(ROWS)
	local r = menu.rows
	is(T, r[1].fontString.painted, "onNightVariant")
	is(T, r[2].fontString.painted, "onNight")
	equal(r[2].arrow.texture, T.Media.MenuArrow)
	near(r[2].highlight.painted and r[2].highlight.painted[4] or 0.08, 0.08, 0.001)
	equal(r[3].leftTexture1.texture, T.Media.MenuTicked)
	equal(r[3].leftTexture2.texture, nil)
	is(T, r[3].leftTexture1.painted, "nightPrimary")
	equal(r[4].leftTexture1.texture, T.Media.MenuBox)
	is(T, r[4].leftTexture1.painted, "onNightVariant")
	equal(r[5].leftTexture1.texture, T.Media.MenuDot)
	equal(r[6].leftTexture1.texture, T.Media.MenuRing)
	-- The words of boxes and dots start in one line.
	equal(r[3].fontString:GetLeft(), r[5].fontString:GetLeft())
	-- A color that says something stays.
	near(r[7].fontString.painted[1], 1, 0.01); near(r[7].fontString.painted[2], 0, 0.01)
	equal(client.errors[1], nil)
end)

test("the card fits around the rows, and one menu keeps one card", function()
	local client = start()
	local menu = client:menu(ROWS)
	local count = #menu.children - #ROWS
	local spot
	for _, part in ipairs(menu.children) do if part.card then spot = part end end
	near(menu.rows[1]:GetTop() - spot:GetTop(), -8, 0.01)
	near(menu.rows[#ROWS]:GetBottom() - spot:GetBottom(), 8, 0.01)
	menu = client:menu(ROWS)
	-- Rows lie 20 above the menu.
	local level = menu:GetFrameLevel()
	assert(spot.card:GetFrameLevel() < level + 20 and spot.shadow:GetFrameLevel() < spot.card:GetFrameLevel())
	-- Seven more rows and one more background of the game.
	equal(#menu.children, count + 2 * #ROWS + 1)
	client:menu(ROWS, "MenuStyle2Mixin")
	near(menu:GetBottom(), spot:GetBottom(), 0.01)
	equal(client.errors[1], nil)
end)

-- Our ring in the game's glow around a menu: the picture, and the frame it lies in.
local function focusRing(glow)
	local found, holder, count = nil, nil, 0
	for _, layer in ipairs({ glow:GetChildren() }) do
		for _, part in ipairs({ layer:GetRegions() }) do
			if tostring(part.texture):find("Ring") then found, holder, count = part, layer, count + 1 end
		end
	end
	return found, holder, count
end

test("a menu with the controller has our ring along its card, below its rows, however often it is lent", function()
	local client, T = start(nil, true)
	for lent = 1, 4 do
		local which = lent == 3 and "MenuStyle2Mixin" or nil
		local menu = client:menu(ROWS, which)
		local glow, spot = menu.FrameGlow, nil
		for _, part in ipairs(menu.children) do if part.card then spot = part end end
		local ring, layer, count = focusRing(glow)
		equal(count, 1, "rings, lent " .. lent)
		equal(glow.GlowTexture:GetAlpha(), 0)
		equal(ring:IsVisible(), false, "the menu is not chosen")
		glow:Show()
		equal(ring:IsVisible(), true)
		is(T, ring.painted, "nightPrimary")
		for i, side in ipairs({ ring:rect() }) do near(side, (select(i, spot.card:rect())), 0.01, "side " .. i .. ", lent " .. lent) end
		assert(layer:GetFrameLevel() > spot.card:GetFrameLevel(), "above the card, lent " .. lent)
		assert(layer:GetFrameLevel() < menu.rows[1]:GetFrameLevel(), "below the rows, lent " .. lent)
		equal(layer:GetFrameStrata(), menu:GetFrameStrata())
		glow:Hide()
	end
	equal(client.errors[1], nil)
end)

test("the rows of a menu that scrolls lie above our card, however often it is lent", function()
	for _, gamepad in ipairs({ false, true }) do
		local client = start(nil, gamepad)
		for lent = 1, 4 do
			local menu = client:menu(ROWS, lent == 3 and "MenuStyle2Mixin" or nil, nil, lent ~= 2 and 60 or nil)
			local card
			for _, part in ipairs(menu.children) do if part.card then card = part.card end end
			equal(menu.ScrollBox:IsShown(), lent ~= 2)
			-- What scrolls is drawn at the level of the box around it.
			local below = card:GetFrameLevel()
			if gamepad then
				menu.FrameGlow:Show()
				local _, layer = focusRing(menu.FrameGlow)
				below = math.max(below, layer:GetFrameLevel())
			end
			assert(menu.ScrollBox:GetFrameLevel() > below, "the box, lent " .. lent)
			assert(menu.rows[1]:GetFrameLevel() > below, "the rows, lent " .. lent)
		end
		equal(client.errors[1], nil)
	end
end)

test("an open submenu has the ring, and the menu it came from has none", function()
	local client = start(nil, true)
	local function cardOf(menu)
		for _, part in ipairs(menu.children) do if part.card then return part.card end end
	end
	for lent = 1, 3 do
		local root = client:menu(ROWS)
		root.FrameGlow:Show()
		local rootRing = focusRing(root.FrameGlow)
		equal(rootRing:IsVisible(), true)
		-- The game takes the focus from the first menu before it gives it to the second (FrameControlsManager.lua:71).
		local menu = client:menu(ROWS, nil, root.rows[2])
		root.FrameGlow:Hide()
		menu.FrameGlow:Show()
		local ring, layer, count = focusRing(menu.FrameGlow)
		assert(menu ~= root and ring ~= rootRing)
		equal(count, 1, "rings, lent " .. lent)
		equal(ring:IsVisible(), true)
		equal(rootRing:IsVisible(), false, "a ring on each")
		for i, side in ipairs({ ring:rect() }) do near(side, (select(i, cardOf(menu):rect())), 0.01, "side " .. i .. ", lent " .. lent) end
		assert(layer:GetFrameLevel() > cardOf(menu):GetFrameLevel(), "above its card, lent " .. lent)
		assert(layer:GetFrameLevel() > cardOf(root):GetFrameLevel(), "above the card of the first menu, lent " .. lent)
		assert(layer:GetFrameLevel() < menu.rows[1]:GetFrameLevel(), "below its rows, lent " .. lent)
		menu.FrameGlow:Hide()
	end
	equal(client.errors[1], nil)
end)

test("the game keeps its menus when they are turned off", function()
	local client = start({ ["menus.on"] = false })
	local menu = client:menu(ROWS)
	equal(menu.rows[2].arrow.texture, "GameArrow")
	equal(menu.FrameGlow.GlowTexture:GetAlpha(), 1)
	equal(client.errors[1], nil)
end)
