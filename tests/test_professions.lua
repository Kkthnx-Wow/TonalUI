-- The game's window of the professions: the book and the page where things are made.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	-- What another window does at login is the matter of its own tests.
	for i = #client.errors, 1, -1 do
		if not client.errors[i]:find("Windows/Professions", 1, true) then table.remove(client.errors, i) end
	end
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame)
	for _, part in ipairs(frame.children) do
		if part.kind == "FontString" and part.icon then return part.icon end
	end
end

local function shape(frame, role)
	for _, part in ipairs(frame.children) do
		if part.role == role then return part end
	end
end

local function ring(button)
	for _, part in ipairs(button.children) do
		if part.kind == "Texture" and part.sub == 3 and tostring(part.texture):find("Ring") then return part end
	end
end

-- The frame of ours in it that holds a shape with this role.
local function inside(frame, role)
	local found = {}
	for _, part in ipairs(frame.children) do
		if part.kind == "Frame" and shape(part, role) then found[#found + 1] = part end
	end
	return unpack(found)
end

local function is(T, part, role)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01); near(part.painted[2], g, 0.01); near(part.painted[3], b, 0.01)
end

local CARDS = { "PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3" }

test("the book: a card for each profession, none on top of another", function()
	local client, T = start()
	local w = client:professions("book")
	equal(w.NineSlice.alpha, 0)
	equal(w.Bg.alpha, 0)
	equal(glyph(w.CloseButton), "close")
	local content, panels = w.BookPage.ProfessionsContentFrame, {}
	for i, key in ipairs(CARDS) do
		local card = content[key]
		equal(card.Background.alpha, 0, key)
		is(T, card.ProfessionName, "onNight")
		is(T, card.missingText, "onNightVariant")
		panels[i] = inside(card, "nightRaised")
	end
	equal(panels[1]:GetTop() <= w.PortraitContainer.portrait:GetBottom() + 4, true, "below the portrait")
	equal(panels[1]:GetBottom() > panels[2]:GetTop(), true)
	equal(panels[2]:GetBottom() > panels[3]:GetTop(), true)
	equal(panels[3]:GetRight() < panels[4]:GetLeft(), true)
	equal(panels[3]:GetBottom() > w:GetBottom(), true)
	equal(glyph(content.PrimaryProfession1.UnlearnButton), "delete")
	noErrors(client)
end)

test("the buttons that cast get our look and no scripts, also after the game filled them again", function()
	local client, T = start()
	local w = client:professions("book")
	local card = w.BookPage.ProfessionsContentFrame.SecondaryProfession1
	for _ = 1, 2 do
		for i, b in ipairs(card.spellButtons) do
			equal(next(b.scripts), nil)
			equal(b.IconTextureOverlay.alpha, 0)
			equal(b.IconBorder.alpha, 0)
			equal(b.highlightTexture.texture, T.Media.IconShape)
			is(T, b.spellString, i == 2 and "onNightVariant" or "onNight")
		end
		client:professions("book")
	end
	for _, tab in ipairs(w.rightProfessionTabs) do equal(next(tab.scripts), nil) end
	noErrors(client)
end)

test("the bar of a skill: our fill as wide as the game's mask, inside round ends", function()
	local client, T = start()
	local w = client:professions("book")
	local bar = w.BookPage.ProfessionsContentFrame.PrimaryProfession1.StatusBar
	equal(bar.Border.alpha, 0)
	equal(bar.Flare.texture, nil)
	is(T, bar.Fill, "nightFill")
	equal(bar.Fill.texture, "Interface\\Buttons\\WHITE8X8")
	near(bar.Mask.width, 390 * 0.5 - 7, 0.01)
	local track = inside(bar, "night")
	near(track:GetWidth(), 390 - 7, 0.01)
	near(track:GetLeft(), bar.Mask:GetLeft(), 0.01)
	noErrors(client)
end)

test("the cards above: bar, icon and name on one line, room for a long name, round corners", function()
	local client, T = start()
	local function middle(w) return (w:GetTop() + w:GetBottom()) / 2 end
	for _, two in ipairs({ false, true }) do
		local w = client:professions("book", { two = two })
		for _, key in ipairs({ "PrimaryProfession1", "PrimaryProfession2" }) do
			local card = w.BookPage.ProfessionsContentFrame[key]
			local b, track = card.SpellButton1, inside(card.StatusBar, "night")
			near(middle(track), middle(b.IconTexture), 0.51)
			near(middle(card.UnlearnButton), middle(track), 0.51)
			-- The icon shows its corners: only our mask is on it, and as large as the icon.
			equal(b.IconTexture.mask.texture, T.Media.IconShape)
			near(b.IconTexture:GetWidth(), 34, 0.01)
			near(b.IconTexture.mask:GetWidth(), 34, 0.01)
			b.spellString:SetText("Lederverarbeitung")
			equal(b.spellString:GetUnboundedStringWidth() < b.spellString.width, true, "cut off")
			equal(b.spellString:GetLeft() + b.spellString.width < track:GetLeft(), true)
			-- A name without a rank below it stands level with its icon.
			b.subSpellString:SetText("")
			near(middle(b.spellString), middle(b), 0.51)
			b.subSpellString:SetText("Apprentice")
			near(middle(b.spellString), middle(b) + 7, 0.51)
			equal(card.ProfessionName:GetBottom() > b.IconTexture:GetTop(), true)
		end
	end
	noErrors(client)
end)

test("the small cards: the icons begin below the bar, all four fit, and a refill leaves them there", function()
	local client = start()
	for _ = 1, 2 do
		local w = client:professions("book")
		for i = 3, 5 do
			local card = w.BookPage.ProfessionsContentFrame[CARDS[i]]
			local track, panel, before = inside(card.StatusBar, "night"), inside(card, "nightRaised"), nil
			near(track:GetBottom() - card.spellButtons[1].IconTexture:GetTop(), 12, 0.51)
			near(card.spellButtons[1].IconTexture:GetLeft(), track:GetLeft(), 0.51)
			for _, b in ipairs(card.spellButtons) do
				equal(not before or b:GetTop() < before:GetBottom(), true)
				before = b
			end
			equal(before:GetBottom() > panel:GetBottom(), true)
			equal(before.spellString:GetLeft() + before.spellString.width < panel:GetRight(), true)
		end
	end
	noErrors(client)
end)

test("the tabs stand on a rail that ends at the last profession", function()
	local client = start()
	local w = client:professions("book", { have = 2 })
	local first, tabs = w.ProfessionsOverviewTab, w.rightProfessionTabs
	equal(first.Background.alpha, 0)
	equal(first.Icon.width, 24)
	equal(first.SelectedTexture:IsShown(), true)
	local card, rail = inside(w, "night")
	if card:GetLeft() > w:GetLeft() then rail = card end
	equal(rail:GetLeft() >= w:GetRight(), true)
	near(rail:GetBottom(), tabs[2]:GetBottom() - 4, 0.01)
	client:professions("craft", { have = 5 })
	near(rail:GetBottom(), tabs[5]:GetBottom() - 4, 0.01)
	equal(tabs[1].SelectedTexture:IsShown(), true)
	equal(tabs[1].Icon.width, 24)
	noErrors(client)
end)

test("the page of recipes: two panels, the list, its headings and the open recipe", function()
	local client, T = start()
	local w = client:professions("craft")
	local page = w.CraftingPage
	equal(page.Template2.alpha, 0)
	equal(page.SchematicForm.Background.alpha, 0)
	equal(glyph(page.TutorialButton), "help")
	equal(w.TitleContainer.TitleText:GetRight() <= page.TutorialButton:GetLeft(), true)
	local left, right = inside(page, "nightRaised")
	near(left:GetLeft() - w:GetLeft(), 8, 0.5)
	near(w:GetRight() - right:GetRight(), 8, 0.5)
	near(left:GetBottom() - w:GetBottom(), 8, 0.5)
	equal(left:GetRight() < right:GetLeft(), true)
	-- The commands stand below the panel of the recipe.
	equal(page.CreateButton:GetTop() < right:GetBottom(), true)
	equal(glyph(page.RecipeList.SearchBox), "search")
	equal(glyph(page.RecipeList.FilterDropdown), "arrow_drop_down")
	local head, open, other, line = unpack(page.RecipeList.ScrollBox.rows)
	is(T, head.words, "onNightVariant")
	equal(glyph(head.CollapseButton), "keyboard_arrow_up")
	equal(head.CollapseButton.Icon.alpha, 0)
	equal(open.SelectedOverlay:IsShown(), true)
	equal(open.SelectedOverlay.alpha, 1)
	equal(other.SelectedOverlay:IsShown(), false)
	-- What a recipe is worth stays the game's color.
	near(open.Label.painted[3], 0.6, 0.01)
	equal(line.Line.alpha, 0)
	-- Folded, and with the pointer gone.
	client:professions("craft", { folded = true })
	equal(glyph(head.CollapseButton), "keyboard_arrow_down")
	head.scripts.OnLeave(head)
	is(T, head.words, "onNightVariant")
	noErrors(client)
end)

test("the recipe: reagents and what it makes with rings in the color of their quality", function()
	local client, T = start()
	local w = client:professions("craft", { reagents = { 2, false } })
	local form = w.CraftingPage.SchematicForm
	local first, second = form.made[1].Button, form.made[2].Button
	equal(ring(first):IsShown(), true)
	near(ring(first).painted[1], client.env.ITEM_QUALITY_COLORS[2].r, 0.01)
	equal(ring(second):IsShown(), false)
	equal(first.SlotBackground.alpha, 0)
	equal(first:GetNormalTexture().alpha, 0)
	equal(first.IconBorder.alpha, 0)
	near(ring(form.OutputIcon).painted[3], 0.87, 0.01)
	is(T, form.OutputText, "onNight")
	is(T, form.Reagents.Label, "onNightVariant")
	near(form.Cooldown.painted[1], 1, 0.01)
	local parts = #first.children
	client:professions("craft", { reagents = { false, 3, 2 } })
	equal(#first.children, parts, "dressed once")
	equal(ring(first):IsShown(), false)
	near(ring(second).painted[3], 0.87, 0.01)
	equal(ring(form.made[3].Button):IsShown(), true)
	equal(first:GetNormalTexture().alpha, 0)
	noErrors(client)
end)

test("the commands, the number, the log and the guild", function()
	local client, T = start()
	client:professions("craft")
	local page = client:crafted(3)
	is(T, shape(page.CreateButton, "nightPrimary"), "nightPrimary")
	is(T, shape(page.CreateAllButton, "nightLine"), "nightLine")
	equal(glyph(page.CreateMultipleInputBox.IncrementButton), "add")
	equal(glyph(page.CreateMultipleInputBox.DecrementButton), "remove")
	equal(glyph(page.LinkButton), "chat")
	equal(page.GearSlotDivider.Line.alpha, 0)
	local log, guild = page.CraftingOutputLog, page.GuildFrame
	equal(log.NineSlice.alpha, 0)
	equal(glyph(log.ClosePanelButton), "close")
	local made = log.ScrollBox.rows[1].ItemContainer
	equal(made.NameFrame.alpha, 0)
	near(ring(made.Item).painted[3], 0.87, 0.01)
	equal(guild.Bg.alpha, 0)
	-- Names keep the color of the class.
	near(guild.Container.ScrollBox.rows[1].words.painted[3], 1, 0.01)
	noErrors(client)
end)

test("the bar on the page of recipes ends with its fill, clear of the button beside it", function()
	local client = start()
	local page = client:professions("craft").CraftingPage
	local bar = page.RankBar
	local track = inside(bar, "night")
	near(track:GetRight(), bar.Fill:GetRight(), 0.01)
	equal(track:GetRight() < page.LinkButton:GetLeft(), true)
	noErrors(client)
end)

test("a worn tool is drawn in full, an empty place faint", function()
	local client = start()
	client:professions("craft")
	client.worn[20] = "Hammer"
	local page = client:professions("craft").CraftingPage
	equal(page.InventorySlots[1].icon.alpha, 1)
	equal(page.InventorySlots[2].icon.alpha < 1, true)
	noErrors(client)
end)

test("a reagent that must be chosen shows the game's plus, also held down, and goes back", function()
	local client, T = start()
	local form = client:professions("craft", { reagents = { 2 } }).CraftingPage.SchematicForm
	local button = form.made[1].Button
	equal(button:GetPushedTexture().alpha < 1, true)
	form.choose = true
	client:professions("craft", { reagents = { 2 } })
	equal(button:GetNormalTexture().alpha, 1)
	equal(button:GetPushedTexture().alpha, 1)
	near(button:GetPushedTexture():GetWidth(), button.Icon:GetWidth(), 0.01)
	form.choose = nil
	client:professions("craft", { reagents = { 2 } })
	equal(button:GetNormalTexture().alpha, 0)
	equal(button:GetPushedTexture().texture, T.Media.IconShape)
	equal(button:GetPushedTexture().alpha < 1, true)
	equal(button.IconBorder.alpha, 0)
	equal(form.OutputIcon.IconBorder.alpha, 0)
	noErrors(client)
end)

test("nothing is written into the game's frames", function()
	local on, off = start(), start({ ["professions.on"] = false })
	for _, client in ipairs({ on, off }) do
		client:professions("book")
		client:professions("craft")
		client:crafted(2)
	end
	local dressed, plain = on.env.ProfessionsFrame, off.env.ProfessionsFrame
	equal(table.concat(Fake.written(dressed, plain), " "), "")
	for _, key in ipairs({ "PrimaryProfession1", "SecondaryProfession1" }) do
		for i, b in ipairs(dressed.BookPage.ProfessionsContentFrame[key].spellButtons) do
			equal(table.concat(Fake.written(b, plain.BookPage.ProfessionsContentFrame[key].spellButtons[i]), " "), "")
		end
	end
	for i, row in ipairs(dressed.CraftingPage.RecipeList.ScrollBox.rows) do
		equal(table.concat(Fake.written(row, plain.CraftingPage.RecipeList.ScrollBox.rows[i]), " "), "")
	end
	for i, slot in ipairs(dressed.CraftingPage.SchematicForm.made) do
		equal(table.concat(Fake.written(slot, plain.CraftingPage.SchematicForm.made[i]), " "), "")
	end
end)

test("opened first in combat the window waits, and later refills go on in combat", function()
	local client = start()
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	local w = client:professions("book")
	equal(w.NineSlice.alpha, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(w.NineSlice.alpha, 0)
	client.combat = true
	client:professions("book", { have = 6 })
	client:professions("craft", { reagents = { 2, 3, 2, 3 } })
	noErrors(client)
end)

test("a part that the game took away leaves the others alone", function()
	local client = start()
	client.combat = true
	local w = client:professions("craft")
	w.CraftingPage.RankBar, w.rightProfessionTabs[1].Icon = nil, nil
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(w.NineSlice.alpha, 0)
	equal(glyph(w.CraftingPage.RecipeList.SearchBox), "search")
	equal(#client.errors, 2)
end)

test("with the option off the professions stay the game's", function()
	local client = start({ ["professions.on"] = false })
	local w = client:professions("book")
	client:professions("craft")
	equal(w.NineSlice.alpha, 1)
	equal(w.ProfessionsOverviewTab.Background.alpha, 1)
	equal(w.CraftingPage.RankBar.Fill.texture, "GameFill")
	equal(w.CraftingPage.RecipeList.ScrollBox.rows[2].SelectedOverlay.texture, "GameSelectedOverlay")
	noErrors(client)
end)

test("the bar of a skill at its first points: a small end, no haze, and nothing at zero", function()
	local client = start()
	local bar = client:professions("book").BookPage.ProfessionsContentFrame.PrimaryProfession1.StatusBar
	bar:Update(1 / 75)
	equal(bar.Mask.width, 7)
	equal(bar.Fill.alpha or 1, 1)
	bar:Update(0)
	equal(bar.Mask.width, 7)
	equal(bar.Fill.alpha, 0)
	bar:Update(1)
	near(bar.Mask.width, 390 - 7, 0.01)
	equal(bar.Fill.alpha, 1)
	noErrors(client)
end)
