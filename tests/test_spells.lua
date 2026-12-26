-- The game's spellbook and talents.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	-- What another window does at login is the matter of its own tests.
	for i = #client.errors, 1, -1 do
		if not client.errors[i]:find("Windows/Spells", 1, true) then table.remove(client.errors, i) end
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

local function is(T, part, role)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01); near(part.painted[2], g, 0.01); near(part.painted[3], b, 0.01)
end

test("the window of the spellbook is dressed when the game loads it", function()
	local client, T = start()
	local w = client:spellbook("book")
	equal(w.NineSlice.alpha, 0)
	equal(w.Bg.alpha, 0)
	equal(glyph(w.CloseButton), "close")
	equal(glyph(w.MaximizeMinimizeButton.MaximizeButton), "chevron_right")
	equal(glyph(w.MaximizeMinimizeButton.MinimizeButton), "chevron_left")
	local book = w.SpellBookFrame
	for _, key in ipairs({ "TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark" }) do equal(book[key].alpha, 0, key) end
	equal(glyph(book.HelpPlateButton), "help")
	equal(glyph(book.SettingsDropdown), "settings")
	equal(glyph(book.PagedSpellsFrame.PagingControls.NextPageButton), "chevron_right")
	-- The help button no longer covers the title, and the title ends before the buttons.
	equal(w.TitleContainer.TitleText:GetRight() <= book.HelpPlateButton:GetLeft(), true)
	local panel
	for _, part in ipairs(book.children) do if part.isFrame and shape(part, "nightRaised") and part.kind == "Frame" then panel = panel or part end end
	near(panel:GetLeft() - w:GetLeft(), 8, 0.5)
	near(w:GetRight() - panel:GetRight(), 8, 0.5)
	near(panel:GetBottom() - w:GetBottom(), 8, 0.5)
	equal(panel:GetTop() < book.CategoryTabSystem.tabs[1]:GetBottom(), true)
	noErrors(client)
end)

test("a pet tab without a picture, as the game adds it while no pet is out", function()
	local client = start()
	local system = client:spellbook("book").SpellBookFrame.CategoryTabSystem
	system:AddTab(nil, nil)
	system:Select(system.tabs[1])
	noErrors(client)
	-- The pet comes, and the game makes the tabs again.
	system:RemoveAllTabs()
	for i = 1, 4 do system:AddTab(nil, "Icon" .. i) end
	system:Select(system.tabs[4])
	noErrors(client)
end)

test("the tabs of the spellbook show the open one, also after the game made them anew", function()
	local client = start()
	local w = client:spellbook("book")
	local system = w.SpellBookFrame.CategoryTabSystem
	local first, second = system.tabs[1], system.tabs[2]
	equal(first.SquareBackground.alpha, 0)
	equal(first.Icon.scale < 1, true)
	equal(shape(first, "nightContainer"):IsShown(), true)
	client:click(second)
	equal(shape(first, "nightContainer"):IsShown(), false)
	equal(shape(second, "nightContainer"):IsShown(), true)
	local parts = #second.children
	client:spellbook("book", { tabs = { "Icon1", "Icon2", "Icon3", "Icon6" } })
	equal(#second.children, parts, "dressed once")
	for i, tab in ipairs(system.tabs) do equal(shape(tab, "nightContainer"):IsShown(), i == 1) end
	noErrors(client)
end)

test("spells lose the game's frame, passive ones stay round, and pages can be turned", function()
	local client, T = start()
	local w = client:spellbook("book")
	local pages = w.SpellBookFrame.PagedSpellsFrame
	local head, active, passive, outfit = unpack(pages.frames)
	is(T, head.Text, "onNight")
	equal(head.Backplate.alpha, 0)
	equal(head.Border.height, 1)
	equal(active.Backplate.texture, nil)
	equal(active.Button.Border.alpha, 0)
	equal(active.Button.IconHighlight.texture, nil)
	is(T, active.Name, "onNight")
	equal(active.Button.Icon.mask:IsShown(), true)
	equal(active.Button.IconMask:IsShown(), false)
	equal(passive.Button.Icon.mask:IsShown(), false)
	equal(passive.Button.IconMask:IsShown(), true)
	equal(outfit.Button.Icon.mask:IsShown(), true)
	-- The game measures the name in our font.
	near(active.measured, active.Name:GetStringWidth(), 0.01)
	-- The next page puts other spells into the same rows.
	local parts = #active.Button.children
	client:spellbook("book", { spells = { { "Dodge", "Icon7", passive = true }, { "Frostbolt", "Icon8" } } })
	equal(#active.Button.children, parts, "dressed once")
	equal(active.Button.IconMask:IsShown(), true)
	equal(passive.Button.IconMask:IsShown(), false)
	equal(active.Button.IconHighlight.texture, nil)
	noErrors(client)
end)

test("spells made before we could listen are dressed as well, and follow each refill", function()
	local client = start()
	client.combat = true
	local w = client:spellbook("book", { early = { { "Old", "Icon1" } } })
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	local pages, count = w.SpellBookFrame.PagedSpellsFrame, 0
	local old = pages.frames[2]
	equal(old.Button.Border.alpha, 0)
	equal(old.Button.IconMask:IsShown(), false)
	-- One made later has our part from the start. Both hear of each change once.
	client:spellbook("book", { spells = { { "Dodge", "Icon2", passive = true }, { "New", "Icon3" }, { "Newer", "Icon4" } } })
	equal(old.Button.IconMask:IsShown(), true)
	for i = 2, #pages.frames do
		local item = pages.frames[i]
		local glow = item.Button.IconHighlight
		local set = glow.SetTexture
		count = 0
		glow.SetTexture = function(self, path) if path == nil then count = count + 1 end return set(self, path) end
		item:UpdateVisuals()
		glow.SetTexture = set
		equal(item.Button.Border.alpha, 0)
		equal(count, 1, "told once")
	end
	noErrors(client)
end)

test("what is not learned does not light up, and the ring of a spell on no bar fits its icon", function()
	local client = start()
	local w = client:spellbook("book", { spells = { { "Fireball", "Icon1", unlearned = true }, { "Frostbolt", "Icon2" } } })
	local pages = w.SpellBookFrame.PagedSpellsFrame
	local locked, known = pages.frames[2].Button, pages.frames[3].Button
	equal(locked:GetHighlightTexture().alpha, 0)
	equal(locked:GetPushedTexture().alpha, 0)
	equal(known:GetHighlightTexture().alpha > 0, true)
	near(known.ActionBarHighlight:GetLeft(), known.Icon:GetLeft(), 0.01)
	near(known.ActionBarHighlight:GetTop(), known.Icon:GetTop(), 0.01)
	near(known.ActionBarHighlight:GetRight(), known.Icon:GetRight(), 0.01)
	-- Learned meanwhile: the same row.
	client:spellbook("book", { spells = { { "Fireball", "Icon1" } } })
	equal(locked:GetHighlightTexture().alpha > 0, true)
	noErrors(client)
end)

test("buttons that cast get no scripts and no values of ours", function()
	local client = start()
	local w = client:spellbook("book")
	local item = w.SpellBookFrame.PagedSpellsFrame.frames[2]
	equal(next(item.Button.scripts), nil)
	equal(next(w.SpellBookFrame.AssistedCombatRotationSpellFrame.Button.scripts), nil)
	noErrors(client)
end)

test("nothing is written into the game's frames", function()
	local on, off = start(), start({ ["spells.on"] = false })
	for _, client in ipairs({ on, off }) do
		client:spellbook("book")
		client:spellbook("talents")
	end
	local dressed, plain = on.env.PlayerSpellsFrame, off.env.PlayerSpellsFrame
	equal(table.concat(Fake.written(dressed, plain), " "), "")
	for i, item in ipairs(dressed.SpellBookFrame.PagedSpellsFrame.frames) do
		equal(table.concat(Fake.written(item, plain.SpellBookFrame.PagedSpellsFrame.frames[i]), " "), "")
	end
	for i, tree in ipairs(dressed.TalentsFrame.treeHeaders) do
		equal(table.concat(Fake.written(tree, plain.TalentsFrame.treeHeaders[i]), " "), "")
	end
end)

test("new spells show up in combat, and the window waits when it is first opened there", function()
	local client = start()
	client.combat = true
	client:event("PLAYER_REGEN_DISABLED")
	local w = client:spellbook("book")
	local item = w.SpellBookFrame.PagedSpellsFrame.frames[2]
	-- The spells wait together with the page they lie on.
	equal(item.Button.Border.alpha, 1)
	equal(item.Button.IconHighlight.texture, "GameHover")
	equal(w.NineSlice.alpha, 1)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(w.NineSlice.alpha, 0)
	for i = 2, 4 do equal(w.SpellBookFrame.PagedSpellsFrame.frames[i].Button.Border.alpha, 0) end
	equal(item.Button.IconHighlight.texture, nil)
	client.combat = true
	client:spellbook("book", { spells = { { "A", "Icon1" }, { "B", "Icon2" }, { "C", "Icon3" } }, tabs = { "1", "2", "3", "4", "5" } })
	client:spellbook("talents")
	noErrors(client)
end)

test("the talents: no scene behind them, our tabs and commands, the talents as they were", function()
	local client, T = start()
	client:spellbook("book")
	local talent = client.env.PlayerSpellsFrame.TalentsFrame:talent()
	local page = client:spellbook("talents").TalentsFrame
	for _, key in ipairs({ "Background", "BackgroundBorder", "DividerHorizontalLeft" }) do equal(page[key].alpha, 0, key) end
	for _, key in ipairs({ "ClassBackground", "OverlayBackgroundMid", "BackgroundFlash", "Clouds1", "ActivationClassFx" }) do equal(page[key].texture, nil, key) end
	equal(page.DividerVerticalLeft.width, 1)
	is(T, page.TabSystem.tabs[1].words, "onNight")
	is(T, page.TabSystem.tabs[2].words, "onNightVariant")
	client:click(page.TabSystem.tabs[2])
	is(T, page.TabSystem.tabs[2].words, "onNight")
	equal(shape(page.TabSystem.tabs[1], "nightContainer"):IsShown(), false)
	equal(page.treeHeaders[1].MainRing.alpha, 0)
	is(T, page.treeHeaders[1].Name, "onNight")
	-- The number of points and what is active keep their colors.
	equal(page.treeHeaders[1].Text.painted[2], 1)
	equal(page.ActiveSpec.ActiveLabel.painted[2], 1)
	is(T, shape(page.ApplyButton, "nightPrimary"), "nightPrimary")
	equal(page.ApplyButton.YellowGlow.Middle.alpha, 0)
	equal(glyph(page.UndoButton), "undo")
	equal(glyph(page.ResetButton), "restart_alt")
	equal(talent.StateBorder.alpha, 1)
	noErrors(client)
end)

test("the tabs of the talents: plain names with our signs, in line with the title", function()
	local client, T = start()
	local w = client:spellbook("talents")
	local page = w.TalentsFrame
	local first, second = unpack(page.TabSystem.tabs)
	local function sign(tab)
		for _, part in ipairs(tab.children) do if part.kind == "FontString" and part.icon then return part end end
	end
	page:UpdateTabs(1, false)
	equal(first.Text.text, "Primary")
	equal(second.Text.text, "Secondary")
	equal(sign(first):IsShown() and sign(first).icon, "check")
	equal(sign(second):IsShown() and sign(second).icon, "lock")
	is(T, sign(second), "nightFaint")
	equal(sign(first):GetLeft() >= first.Text:GetLeft() + first.Text:GetStringWidth(), true)
	-- A second set was learned, and is in use.
	page:UpdateTabs(2, true)
	equal(sign(first):IsShown(), false)
	equal(sign(second).icon, "check")
	is(T, sign(second), "onNightVariant")
	near(first:GetLeft(), w.TitleContainer.TitleText:GetLeft(), 0.51)
	near(first:GetLeft(), w.SpellBookFrame.CategoryTabSystem:GetLeft(), 0.51)
	noErrors(client)
end)

test("the button of the talents has as much room above as below", function()
	local client = start()
	local w = client:spellbook("talents")
	local page, button = w.TalentsFrame, w.TalentsFrame.ApplyButton
	local above, below = page.BackgroundBorder:GetBottom() - button:GetTop(), button:GetBottom() - w:GetBottom()
	near(above, below, 0.51)
	noErrors(client)
end)

test("the list of the search is a menu of ours", function()
	local client, T = start()
	local page = client:spellbook("book").SpellBookFrame
	equal(glyph(page.SearchBox), "search")
	local box = page.SearchPreviewContainer
	equal(box.Background.alpha, 0)
	is(T, shape(box, "nightLine"), "nightLine")
	equal(box.ScrollBox.rows[1].IconFrame.alpha, 0)
	is(T, box.ScrollBox.rows[1].Name, "onNight")
	is(T, box.suggested.Text, "onNight")
	noErrors(client)
end)

test("a part that the game took away leaves the others alone", function()
	local client = start()
	client.combat = true
	local w = client:spellbook("book")
	w.SpellBookFrame.HelpPlateButton, w.TalentsFrame.ApplyButton = nil, nil
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	equal(w.NineSlice.alpha, 0)
	equal(glyph(w.SpellBookFrame.SearchBox), "search")
	equal(glyph(w.TalentsFrame.SearchBox), "search")
	equal(#client.errors, 2)
end)

test("with the option off the spellbook stays the game's", function()
	local client = start({ ["spells.on"] = false })
	local w = client:spellbook("book")
	client:spellbook("talents")
	equal(w.NineSlice.alpha, 1)
	equal(w.SpellBookFrame.PagedSpellsFrame.frames[2].Button.Border.alpha, 1)
	equal(w.SpellBookFrame.PagedSpellsFrame.frames[2].Button.IconHighlight.texture, "GameHover")
	equal(w.TalentsFrame.TabSystem.tabs[1].Left.alpha, 1)
	noErrors(client)
end)

test("the talents show our icon of the class, whole in the round picture, and the book its own", function()
	local client = start()
	local w = client:spellbook("talents")
	local portrait = w.PortraitContainer.portrait
	assert(portrait.texture:find("Classes\\MAGE-", 1, true), portrait.texture)
	local left, right = portrait:GetTexCoord()
	near(portrait:GetWidth() / (right - left), 28, 0.01)
	client:spellbook("book")
	equal(portrait.texture, "Book")
	equal((portrait:GetTexCoord()), 0)
	noErrors(client)
end)
