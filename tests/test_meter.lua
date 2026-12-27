-- The game's damage meter.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local MAGE, PRIEST = { 0.25, 0.78, 0.92 }, { 1, 1, 1 }
local ROWS = { { "Kess", "1,234 (5.6)", 1, MAGE }, { "Torvald", "900 (4.1)", 0.7, PRIEST } }

test("the rows are flat, in the class color, and stay so when the game sets its style again", function()
	local client, T, env = start()
	local window = client:meter(ROWS)
	client:meter(ROWS)
	local row = window.MinimizeContainer.ScrollBox.rows[1]
	local bar = row.StatusBar
	local fill = bar:GetStatusBarTexture()
	near(fill.painted[1], MAGE[1], 0.01)
	near(fill.alpha, 0.25, 0.01)
	equal(bar.Background.alpha, 0); equal(bar.BackgroundEdge.alpha, 0)
	near(bar:GetLeft() - row.Icon:GetRight(), 4, 0.01)
	-- Words above the bar need no weak color.
	client:meter(ROWS, env.Enum.DamageMeterStyle.Thin)
	equal(fill.alpha, 1)
	equal(client.errors[1], nil)
end)

test("the words are readable on every class", function()
	local client, T = start()
	local function light(c)
		local sum = 0
		for i, weight in ipairs({ 0.2126, 0.7152, 0.0722 }) do
			sum = sum + weight * (c[i] <= 0.03928 and c[i] / 12.92 or ((c[i] + 0.055) / 1.055) ^ 2.4)
		end
		return sum
	end
	local ground, words = { T.Theme.Color("nightRaised") }, { T.Theme.Color("onNight") }
	local mixed = {}
	local strength = client:meter(ROWS).MinimizeContainer.ScrollBox.rows[2].StatusBar:GetStatusBarTexture().alpha
	for i = 1, 3 do mixed[i] = ground[i] * (1 - strength) + strength end
	local contrast = (light(words) + 0.05) / (light(mixed) + 0.05)
	assert(contrast >= 4.5, "contrast on a priest: " .. contrast)
end)

test("folded, the card is as high as the head", function()
	local client, T = start()
	local window = client:meter(ROWS)
	local function card()
		for _, part in ipairs(window.children) do
			if part.kind == "Texture" and part.role == "night" then return part end
		end
	end
	local function part(of)
		local _, bottom, _, top = card():rect()
		local _, below, _, above = of:rect()
		near(top - bottom, above - below, 0.01)
	end
	part(window)
	window:SetMinimized(true)
	part(window.Header)
	window:SetMinimized(false)
	part(window)
	equal(client.errors[1], nil)
end)

-- The shadow is 28 dp round at size 1, and in this client a unit of the window is a pixel.
test("the shadow is never less round than the card, at any scale", function()
	local client, T = start({ ["size.scale"] = 0.8 })
	local window = client:meter(ROWS)
	local shadow
	for _, part in ipairs(window.children) do
		for _, child in ipairs(part.children) do
			if child.isFrame and child.owner == part then shadow = child end
		end
	end
	for _, scale in ipairs({ 0.8, 1.4, 1 }) do
		T.Settings.Set("size.scale", scale)
		local round = 28 * shadow.size * scale
		assert(round >= 12 - 0.01, scale .. ": " .. round)
		-- The place is what is drawn: it has to follow in the same pass.
		near(window:GetLeft() - shadow:GetLeft(), T.dp(T.Media.ShadowReach * shadow.size), 0.01, "at " .. scale)
	end
	near(shadow.size, 0.5, 0.001)
	equal(client.errors[1], nil)
end)

test("a second window and the list of spells are dressed too", function()
	local client, _, env = start()
	client:meter(ROWS)
	local more = {}
	env.DamageMeter:SetupSessionWindow(2, more)
	equal(more.sessionWindow.Header.alpha, 0)
	local source = client:source(ROWS)
	equal(source.Background.alpha, 0)
	equal(source.ScrollBox.rows[1].StatusBar.Background.alpha, 0)
	equal(client.errors[1], nil)
end)

test("the game keeps its meter when ours is turned off", function()
	local client = start({ ["meter.on"] = false })
	local window = client:meter(ROWS)
	equal(window.Header.alpha or 1, 1)
	equal(client.errors[1], nil)
end)

test("your own row covers the row behind it, below and above the list", function()
	local client, T = start()
	local window = client:meter(ROWS)
	local own = window.MinimizeContainer.LocalPlayerEntry
	local ground
	for _, part in ipairs(own.children) do
		if part.texture == "Color" then ground = part end
	end
	equal(ground.painted[1], (T.Theme.Color("night")))
	for _, above in ipairs({ false, true }) do
		window:ShowLocalPlayerEntry(above)
		local _, bottom, _, top = own:rect()
		local _, low, _, high = ground:rect()
		equal(high > top, not above)
		equal(low < bottom, above)
	end
	equal(client.errors[1], nil)
end)

test("the rows show our class icons, also when a row is given to someone else", function()
	local client = start()
	local row = client:meter({ { "Kess", "1", 1, MAGE, "MAGE" } }).MinimizeContainer.ScrollBox.rows[1]
	assert(row.Icon.Icon.texture:find("Classes\\MAGE-", 1, true), row.Icon.Icon.texture)
	client:meter({ { "Kess", "1", 1, MAGE, "ROGUE" } })
	assert(row.Icon.Icon.texture:find("Classes\\ROGUE-", 1, true), row.Icon.Icon.texture)
	equal(client.errors[1], nil)
end)

test("a specialization the game hides does not keep our icon of the class away", function()
	local client = start()
	local row = client:meter(ROWS).MinimizeContainer.ScrollBox.rows[1]
	local icon = row.Icon.Icon
	row.specIconID, row.classFilename = Fake.hide(132222), "HUNTER"
	row:UpdateIcon()
	assert(tostring(icon.texture):find("Classes\\HUNTER-", 1, true), tostring(icon.texture))
	-- A creature has no class.
	row.specIconID, row.classFilename = "Beast", ""
	row:UpdateIcon()
	equal(icon.texture, "Beast")
	-- A spell keeps its own picture, although it knows the class of who cast it.
	row.GetSpellID, row.specIconID, row.classFilename, row.unitClassFilename = function() end, nil, "MAGE", ""
	row:UpdateIcon()
	equal(icon.texture, "Spell")
	row.unitClassFilename = "PRIEST"
	row:UpdateIcon()
	assert(tostring(icon.texture):find("Classes\\PRIEST-", 1, true), tostring(icon.texture))
	equal(client.errors[1], nil)
end)
