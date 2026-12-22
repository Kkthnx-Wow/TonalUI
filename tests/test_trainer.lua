-- Someone who teaches, the stable and the flight maps in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end

local function role(T, text, name)
	local r, g, b = T.Theme.Color(name)
	local r2, g2, b2 = text:GetTextColor()
	near(r2, r, 0.01, name); near(g2, g, 0.01, name); near(b2, b, 0.01, name)
end

local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end
local function glyph(frame)
	for _, part in ipairs(frame.children) do if part.icon and part.units then return part end end
end

local FROST = { "Frostbolt", "Icon1", "Rank 4", "Level 20", 1800, chosen = true }
local FAR = { "Improved Counterspell of the Far North", "Icon2", "Rank 12", "Level 24", 24000, state = "unavailable" }

test("trainer: cards for what is taught, the chosen one, prices and headings", function()
	local client, T, env = start()
	local w = client:trainer({ { "Frost" }, FROST, FAR, { "Fireball", "Icon3", "Rank 5", nil, 32000, poor = true } })
	for _, part in ipairs({ w.NineSlice, w.Bg, w.BG, w.Inset.Bg, w.bottomInset.NineSlice, env.ClassTrainerFrameMoneyBg }) do equal(part.alpha, 0) end
	local head, one, two, three = unpack(w.ScrollBox.rows)
	-- Every row has a card, with a gap between two of them, and the chosen one is filled below the words.
	local a, b = shape(one, "night"), shape(two, "night")
	near(a:GetBottom() - b:GetTop(), 4, 0.01)
	equal(one.selectedTex:IsShown(), true); equal(one.selectedTex.layer, "BACKGROUND"); equal(two.selectedTex:IsShown(), false)
	near(one.selectedTex:GetTop(), a:GetTop(), 0.01)
	equal(one.icon.alpha, 1); equal(one.disabledBG.alpha, 0); equal(two.icon.gray, true)
	role(T, one.name, "onNight"); role(T, two.name, "onNightVariant")
	role(T, one.money.GoldButton.words, "onNight")
	near(select(1, three.money.GoldButton.words:GetTextColor()), 1, 0.01); near(select(2, three.money.GoldButton.words:GetTextColor()), 0.1, 0.01)
	-- Two lines of what it requires stay below the name and inside the card.
	equal(two.subText:GetTop() <= two.name:GetBottom(), true)
	equal(two.subText:GetBottom() >= b:GetBottom(), true)
	-- A long name ends before its price.
	equal(two.name:GetRight() <= two.money.GoldButton:GetLeft(), true)
	-- The arrow of a heading turns with it, and the pointer leaves our words alone.
	equal(glyph(head).icon, "keyboard_arrow_up")
	client:click(head)
	equal(glyph(head).icon, "keyboard_arrow_down")
	role(T, head.Label, "nightPrimary")
	equal(head.CollapseIcon.alpha, 0)
	noErrors(client)
end)

test("trainer: rows are filled again without new parts", function()
	local client, T = start()
	local w = client:trainer({ FROST, FAR })
	local one, two = unpack(w.ScrollBox.rows)
	local before, parts = #client.widgets, #one.children
	client:trainer({ FAR, FROST })
	equal(#client.widgets, before); equal(#one.children, parts)
	role(T, one.name, "onNightVariant"); role(T, two.name, "onNight")
	equal(one.selectedTex:IsShown(), false); equal(two.selectedTex:IsShown(), true)
	noErrors(client)
end)

test("trainer: a profession shows its bar and the next rank, a pet its points", function()
	local client, T, env = start()
	local w = client:trainer({ FAR }, { rank = 48, most = 75, step = { "Journeyman", "Icon7", nil, nil, 500 } })
	local bar, step = env.ClassTrainerStatusBar, w.skillStepButton
	role(T, bar.rankText, "onNight"); equal(shape(bar, "nightRaised") ~= nil, true)
	near(bar:GetLeft(), w.TitleContainer.TitleText:GetLeft(), 0.01)
	equal(bar:GetRight() < w.FilterDropdown:GetLeft(), true)
	near(shape(step, "night"):GetHeight(), 40, 0.01); equal(step:GetBottom() > w.ScrollBox:GetTop(), true)
	client:trainer({ { "Bite", "Icon2", "Rank 2", nil, 15, points = true, poor = true } }, { points = 12 })
	near(select(1, w.ScrollBox.rows[1].alternateCost:GetTextColor()), 1, 0.01)
	role(T, w.trainingPoints.text, "onNightVariant")
	noErrors(client)
end)

test("stable: places for pets, the mood and the lines of the pet", function()
	local client, T, env = start()
	local w = client:stable({ { "Fang", "Icon1", 24, "Wolf", "Best Friend", 1 } })
	for _, part in ipairs({ w.NineSlice, w.Bg, w.insideFrameBottom, w.modelScene.Background, w.TopDividerFrame.horzDivider, w.diet.Texture }) do equal(part.alpha, 0) end
	equal(w.modelScene.PetShadow.alpha, 0.6)
	local one, two, three = env.PetStableCurrentPet, env.PetStableStabledPet1, env.PetStableStabledPet2
	equal(glyph(one):IsShown(), false); equal(glyph(two).icon, "pets"); equal(glyph(two):IsShown(), true); equal(glyph(three).icon, "lock")
	equal(one:GetCheckedTexture():IsShown(), true); equal(two:GetCheckedTexture():IsShown(), false)
	equal(glyph(w.diet).icon, "sentiment_dissatisfied")
	equal(env.PetStableLoyaltyText:GetTop() < env.PetStableLevelText:GetBottom() + 1, true)
	role(T, env.PetStableCostMoneyFrame.GoldButton.words, "onNight")
	-- The second place is bought, and another pet stands in the first.
	client:stable({ { "Fang", "Icon1", 24, "Wolf", "Best Friend", 3 }, { "Owl", "Icon2", 10, "Owl", "Submissive", 2 } }, { slots = 2, chosen = 2 })
	equal(glyph(two):IsShown(), false); equal(glyph(three).icon, "pets"); equal(glyph(w.diet).icon, "sentiment_neutral")
	equal(two:GetCheckedTexture():IsShown(), true); equal(w.purchaseButton:IsShown(), false)
	noErrors(client)
end)

test("flights: a card around both maps, and the maps stay", function()
	local client, T = start()
	local taxi, map = client:taxi(), client:flights()
	equal(taxi.InsetBg.alpha, 1); equal(taxi.InsetBg.texture, "TaxiMap"); equal(taxi.Bg.alpha, 0); equal(taxi.InsetBorderTop.alpha, 0)
	role(T, taxi.TitleText, "onNight"); equal(taxi.TitleText:GetBottom() >= taxi.InsetBg:GetTop(), true)
	equal(map.ScrollContainer.map.alpha, 1); equal(map.BorderFrame.Bg.alpha, 0); equal(map.BorderFrame.NineSlice.alpha, 0)
	local title = map.BorderFrame.TitleContainer.TitleText
	equal(title:GetBottom() >= map.ScrollContainer:GetTop(), true); equal(title:GetRight() <= map.BorderFrame.CloseButton:GetLeft(), true)
	noErrors(client)
end)

test("trainer: opened for the first time in combat, it waits", function()
	local client = start()
	client.combat = true
	client.env.InCombatLockdown = function() return client.combat end
	equal(client:trainer({ FROST }).NineSlice.alpha, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(client.env.ClassTrainerFrame.NineSlice.alpha, 0)
	equal(client.env.ClassTrainerFrame.ScrollBox.rows[1].disabledBG.alpha, 0)
	noErrors(client)
end)

test("trainer: switched off, all four windows stay as they are", function()
	local client = start({ set = { ["trainer.on"] = false } })
	equal(client:trainer({ FROST }).NineSlice.alpha, 1); equal(client:stable({}).NineSlice.alpha, 1)
	equal(client:taxi().Bg.alpha, 1); equal(client:flights().BorderFrame.NineSlice.alpha, 1)
	noErrors(client)
end)
