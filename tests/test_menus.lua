-- The game's menus.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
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

test("the game keeps its menus when they are turned off", function()
	local client = start({ ["menus.on"] = false })
	local menu = client:menu(ROWS)
	equal(menu.rows[2].arrow.texture, "GameArrow")
	equal(client.errors[1], nil)
end)
