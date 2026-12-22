-- Loot, rolls, the master looter and the history of rolls in our look.
local Fake = require("fake")
local function truthy(value, label) equal(value and true or false, true, label) end
local BLUE, GREEN, PURPLE, WHITE = { 0, 0.44, 0.87 }, { 0.12, 1, 0 }, { 0.64, 0.21, 0.93 }, { 1, 1, 1 }

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
	equal(client:strayRows(), nil, "written into the game's rows")
end

local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end
local function count(frame) return #frame.children end
local function color(object, c, label)
	for i = 1, 3 do near(object.painted[i], c[i], 0.01, label) end
end
-- The ring of an item: our picture of a line.
local function ring(frame)
	for _, part in ipairs(frame.children) do if part.kind == "Texture" and part.shown and tostring(part.texture):find("Ring") then return part end end
end
local function glyph(frame)
	for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part.icon end end
end
-- Our progress bar, somewhere below a frame.
local function progress(frame)
	for _, part in ipairs(frame.children) do
		if part.activeShape then return part end
		local found = part.isFrame and progress(part)
		if found then return found end
	end
end
local function inside(part, frame, label)
	local l, b, r, t = part:rect()
	local fl, fb, fr, ft = frame:rect()
	truthy(l >= fl - 0.01 and r <= fr + 0.01 and b >= fb - 0.01 and t <= ft + 0.01, label)
end

test("a row of loot gets our shape and keeps the color of its quality", function()
	local client = start()
	local window = client:lootWindow({ { "Robe", "Icon1", PURPLE, quality = "Epic" }, { "Coins", "Icon2", WHITE, money = true } })
	local row = window.ScrollBox.rows[1]
	truthy(shape(row, "nightRaised"), "shape")
	equal(window.NineSlice.alpha, 0); equal(window.Bg.alpha, 0)
	equal(row.NameFrame.texture, nil); equal(row.BorderFrame.texture, nil); equal(row.QualityStripe.texture, nil)
	color(row.Text, PURPLE, "name"); color(ring(row.Item), PURPLE, "ring")
	equal(row.Item.IconBorder.alpha, 0)
	noErrors(client)
end)

test("the rows of the loot window fit and end as far from both sides", function()
	local client = start()
	local list = {}
	for i = 1, 5 do list[i] = { "Pattern: Heavy Scorpid Shoulders", "Icon1", GREEN, quality = "Uncommon" } end
	local window = client:lootWindow(list)
	local rows, box = window.ScrollBox.rows, window.ScrollBox
	near(rows[1]:GetLeft() - window:GetLeft(), window:GetRight() - rows[1]:GetRight(), 0.01, "sides")
	-- The game's padding below the last row still fits, or a scroll bar would come up.
	truthy(rows[5]:GetBottom() - 6 >= box:GetBottom(), "all rows fit")
	for _, key in ipairs({ "Item", "Text" }) do inside(rows[1][key], rows[1], key) end
	truthy(rows[1].Text:GetRight() <= rows[1]:GetRight(), "name ends in the row")
	noErrors(client)
end)

test("a reused row of loot is colored again and gets no new parts", function()
	local client = start()
	local window = client:lootWindow({ { "Robe", "Icon1", PURPLE, starts = true } })
	local row = window.ScrollBox.rows[1]
	local parts, inner = count(row), count(row.Item)
	color(ring(row.Item), { 1, 0.82, 0 }, "quest")
	local sign
	for _, part in ipairs(row.Item.children) do if part.text == "!" then sign = part end end
	truthy(sign.shown, "sign of a quest")
	client:lootWindow({ { "Cloth", "Icon2", GREEN, locked = true } })
	equal(count(row), parts); equal(count(row.Item), inner)
	color(ring(row.Item), GREEN, "ring"); equal(sign.shown, false)
	color(row.Item.icon, { 0.9, 0, 0 }, "locked stays red")
	equal(row.IconQuestTexture.alpha, 0); equal(row.Item:GetNormalTexture().alpha, 0)
	noErrors(client)
end)

test("the game's light on a row of loot becomes ours, and an empty row is left alone", function()
	local client = start()
	local window = client:lootWindow({ { "Robe", "Icon1", PURPLE } })
	local row = window.ScrollBox.rows[1]
	row.Item.scripts.OnEnter(row.Item)
	truthy(row.HighlightNameFrame.shown)
	near(row.HighlightNameFrame.alpha, 0.08, 0.001)
	truthy(tostring(row.HighlightNameFrame.texture):find("Round"))
	client.env.LootFrame.ScrollBox.rows = {}
	client:lootWindow({ { none = true } })
	noErrors(client)
end)

test("a card to roll shows its buttons, its time and the quality, also in combat", function()
	local client = start()
	client.combat = true
	local card = client:roll(1, { "Staff", "Icon1", PURPLE, need = false, left = 15000 })
	local b = card.LootButtonContainer
	equal(glyph(b.NeedButton), "back_hand"); equal(glyph(b.GreedButton), "paid"); equal(glyph(b.PassButton), "close"); equal(glyph(b.TransmogButton), "checkroom")
	near(b.NeedButton.alpha, 0.35, 0.001, "faded by the game"); equal(b.GreedButton.alpha, 1)
	color(ring(card.IconFrame), PURPLE, "ring"); color(card.Name, PURPLE, "name")
	equal(card.Border.texture, nil); equal(card.Background.texture, nil); equal(card.Timer.alpha, 0)
	near(b.GreedButton:GetLeft() - b.NeedButton:GetRight(), 4, 0.01); near(b.PassButton:GetLeft() - b.GreedButton:GetRight(), 4, 0.01)
	truthy(card.Name:GetRight() <= b.NeedButton:GetLeft() - 8, "name ends before the buttons")
	local bar = progress(card)
	equal(bar.most, 60000); equal(bar.value, 15000)
	card.Timer:SetValue(9000)
	equal(bar.value, 9000)
	noErrors(client)
end)

test("a card to roll that is used again changes color, and the rolled number stands on the buttons", function()
	local client = start()
	local card = client:roll(2, { "Staff", "Icon1", PURPLE })
	local parts = count(card)
	client:roll(2, { "Cloth", "Icon2", GREEN, transmog = true })
	equal(count(card), parts); color(ring(card.IconFrame), GREEN)
	client:rolled(2, "87")
	local number, b = card.NeedRollAnim.RollNumber, card.LootButtonContainer
	near((number:GetLeft() + number:GetRight()) / 2, (b.NeedButton:GetLeft() + b.PassButton:GetRight()) / 2, 0.01)
	inside(number, card, "number")
	noErrors(client)
end)

test("the list for the master looter dresses players that come later", function()
	local client = start()
	local names = {}
	for i = 1, 3 do names[i] = { "Player" .. i, GREEN } end
	local window = client:master({ "Staff", "Icon1", PURPLE }, names)
	for i = 4, 25 do names[i] = { "Player" .. i, BLUE } end
	client:master({ "Cloth", "Icon2", GREEN }, names)
	color(ring(window.Item), GREEN); equal(window.Item.IconBorder.texture, nil)
	local last = window.player21
	equal(last.Bg.alpha, 0); near(last.Highlight.alpha, 0.08, 0.001); color(last.Name, BLUE, "class")
	near(window.player1:GetLeft() - window:GetLeft(), window:GetRight() - last:GetRight(), 0.01, "sides")
	local parts = count(last)
	client:master({ "Cloth", "Icon2", GREEN }, names)
	equal(count(last), parts)
	noErrors(client)
end)

test("the history shows what you chose and how much time is left", function()
	local client = start()
	local window = client:history({ { "Staff", "Icon1", PURPLE, leader = "Kess (87)", rolled = "need" }, { header = true } }, 0.5)
	local row = window.ScrollBox.rows[1]
	truthy(shape(row.BackgroundArtFrame, "nightRaised")); equal(row.BackgroundArtFrame.BorderFrame.alpha, 0)
	local badge = row.PlayerRoll.children[2]
	equal(glyph(badge), "back_hand"); equal(row.PlayerRoll.PlayerRollIcon.alpha, 0)
	local bar = progress(window.Timer)
	near(bar.value, 0.5, 0.001)
	local parts = count(row)
	client:history({ { "Cloth", "Icon2", GREEN, winner = { "Ilo", BLUE }, rolled = "greed" }, { header = true } })
	equal(count(row), parts); equal(glyph(badge), "paid"); equal(bar.value, 0)
	color(ring(row.Item), GREEN); color(row.WinningRollInfo.WinningRoll, BLUE, "class")
	inside(window.ResizeButton, window, "handle")
	truthy(window.ScrollBox:GetBottom() >= window.ResizeButton:GetTop(), "the list ends above the handle")
	noErrors(client)
end)

test("loot.on = false leaves the game's look", function()
	local client = start({ ["loot.on"] = false })
	local window = client:lootWindow({ { "Robe", "Icon1", PURPLE } })
	local row, card = window.ScrollBox.rows[1], client:roll(1, { "Staff", "Icon1", PURPLE })
	equal(window.NineSlice.alpha, 1); equal(shape(row, "nightRaised"), nil); equal(row.NameFrame.texture, "looting_itemcard_bg")
	equal(card.Border.texture, "LootToast"); equal(card.Timer.alpha, 1)
	equal(client:history({}).NineSlice.alpha, 1)
	noErrors(client)
end)
