-- The game's display of cooldowns, the window that sorts them and the bar before a match in our look.
local Fake = require("fake")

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
end

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end
local function color(part, T, role, what) local r, g, b = T.Theme.Color(role); near(part.painted[1], r, 0.001, what); near(part.painted[2], g, 0.001, what); near(part.painted[3], b, 0.001, what) end
local function group(w, name) for g in w.categoryPool:EnumerateActive() do if g.Header.Name.text == name then return g end end end

test("every icon has our mask and none of the game's", function()
	local client, T = start()
	for _, name in ipairs({ "Essential", "Utility", "BuffIcon" }) do
		for _, item in ipairs((client:cooldowns(name, 4))) do
			equal(#item.Icon.masks, 1); equal(item.Icon.masks[1].texture ~= nil, true)
			equal(item.Cooldown.swipe, T.Media.IconShape)
			for _, part in ipairs(item.children) do if part.texture == "IconOverlay" then equal(part.alpha, 0) end end
		end
	end
	noErrors(client)
end)

test("hidden values and icons made in combat are no obstacle", function()
	local client = start()
	client.combat = true
	for _, name in ipairs({ "Essential", "Utility", "BuffIcon", "BuffBar" }) do client:cooldowns(name, 5, true) end
	client:settle()
	noErrors(client)
end)

test("the color of the sweep, the range and the dispel border stay the game's", function()
	local client = start()
	local list = client:cooldowns("Essential", 3)
	near(list[1].Cooldown.swipeColor[1], 1, 0.001, "golden for a buff"); near(list[2].Cooldown.swipeColor[1], 0, 0.001, "dark otherwise")
	equal(list[3].OutOfRange.alpha or 1, 1); equal(list[3].OutOfRange.mask ~= nil, true); equal(list[3].OutOfRange:IsShown(), true)
	local buffs = client:cooldowns("BuffIcon", 3)
	equal(buffs[3].DebuffBorder.Texture.alpha or 1, 1); equal(buffs[3].DebuffBorder.Texture.texture, "Dispel")
	noErrors(client)
end)

test("a refill dresses nothing twice", function()
	local client = start()
	client:cooldowns("Essential", 6); client:cooldowns("BuffBar", 3)
	local widgets = #client.widgets
	for _ = 1, 4 do client:cooldowns("Essential", 6); client:cooldowns("BuffBar", 3) end
	equal(#client.widgets, widgets)
	noErrors(client)
end)

test("the display gets no child of ours", function()
	local client = start()
	local _, viewer = client:cooldowns("Utility", 3)
	equal(#viewer.children, 3)
end)

test("the bar of a buff has our color, and follows the theme", function()
	local client, T = start()
	local item = client:cooldowns("BuffBar", 2)[1]
	color(item.Bar:GetStatusBarTexture(), T, "nightFill", "fill")
	equal(item.Bar.Pip.alpha, 0); equal(item.Bar.BarBG.alpha, 0)
	noErrors(client)
end)

test("the window keeps its parts apart", function()
	local client = start()
	local w = client:cooldownSettings("spells")
	client:settle()
	equal(w.Background.alpha, 0)
	equal(w.LayoutDropdown:GetRight() < w.UndoButton:GetLeft(), true, "menu and button")
	equal(w.SearchBox:GetRight() < w.SettingsDropdown:GetLeft(), true, "search and cog")
	equal(w.CooldownScroll:GetBottom() > w.UndoButton:GetTop(), true, "list and foot")
	equal(glyph(w.SettingsDropdown).icon, "settings")
	noErrors(client)
end)

test("headings show whether they are folded and keep their color", function()
	local client, T = start()
	local w = client:cooldownSettings("spells")
	local open, folded = group(w, "Essential Cooldowns"), group(w, "Not Displayed")
	equal(glyph(open.Header).icon, "keyboard_arrow_down"); equal(glyph(folded.Header).icon, "chevron_right")
	folded:SetCollapsed(false)
	equal(glyph(folded.Header).icon, "keyboard_arrow_down")
	open.Header.scripts.OnEnter(open.Header)
	color(open.Header.Name, T, "nightPrimary", "heading")
	noErrors(client)
end)

test("an empty group is faint, and an icon in its place is not", function()
	local client = start()
	local w = client:cooldownSettings("auras")
	local buffs = group(w, "Tracked Buffs")
	local slot = buffs.itemPool.all[1]
	near(slot.Icon.alpha, 0.45, 0.001, "empty")
	buffs.list = { { icon = "Icon3", name = "Renew" } }
	w:RefreshVisibleCategories()
	near(slot.Icon.alpha, 1, 0.001, "filled")
	-- A picture hidden from addons is an icon.
	buffs.list = { { icon = "Icon3", name = "Renew", hidden = true } }
	w:RefreshVisibleCategories()
	near(slot.Icon.alpha, 1, 0.001, "hidden")
	noErrors(client)
end)

test("what the game fills through its own event is dressed as well", function()
	local client, T = start()
	local w = client:cooldownSettings("auras")
	client.cooldownPages.auras[1][2] = { { icon = "Icon3", name = "Renew" }, { icon = "Icon4", name = "Inner Fire" } }
	client.cooldownPages.auras[2][2] = {}
	client:cooldownData()
	local seen = 0
	for f in group(w, "Tracked Buffs").itemPool:EnumerateActive() do
		seen = seen + 1
		equal(f.Icon.mask ~= nil, true, "mask"); near(f.Icon.alpha, 1, 0.001, "an icon")
	end
	equal(seen, 2)
	for f in group(w, "Tracked Bars").itemPool:EnumerateActive() do near(f.Icon.alpha, 0.45, 0.001, "an empty slot") end
	client.cooldownPages.auras[2][2] = { { icon = "Icon3", name = "Renew" }, { icon = "Icon4", name = "Inner Fire" } }
	client:cooldownData()
	for f in group(w, "Tracked Bars").itemPool:EnumerateActive() do
		near(f.Icon.alpha, 1, 0.001, "filled again"); color(f.Bar.FillTexture, T, "nightFill", "bar")
	end
	noErrors(client)
end)

test("the drawing of an empty slot is whole, an icon loses its edge", function()
	local client = start()
	local w = client:cooldownSettings("auras")
	local buffs = group(w, "Tracked Buffs")
	local slot = buffs.itemPool.all[1]
	near(slot.Icon.l, 0, 0.001, "empty")
	buffs.list = { { icon = "Icon3", name = "Renew" } }
	w:RefreshVisibleCategories()
	near(slot.Icon.l, 0.08, 0.001, "icon")
	buffs.list = {}
	w:RefreshVisibleCategories()
	near(slot.Icon.l, 0, 0.001, "empty again"); near(slot.Icon.r, 1, 0.001, "empty again")
end)

test("the window shows our icon of your class, also after the game sets its own again", function()
	local client = start()
	local w = client:cooldownSettings("spells")
	local portrait = w.PortraitContainer.portrait
	assert(portrait.texture:find("Classes\\MAGE-", 1, true), portrait.texture)
	w:SetPortraitToSpecIcon()
	assert(portrait.texture:find("Classes\\MAGE-", 1, true), portrait.texture)
	noErrors(client)
end)

test("the alert windows leave room for the tabs", function()
	local client, _, env = start()
	local w = client:cooldownSettings("spells")
	for _, name in ipairs({ "CooldownViewerSettingsEditAlert", "GroupBuffFilterEditVisualAlert" }) do
		env[name]:Show()
		client:settle()
		local rail
		for _, part in ipairs(w.children) do if part.kind == "Frame" and part.width == 60 and part ~= w.SpellsTab and part ~= w.AurasTab and part ~= w.GroupBuffsTab then rail = part end end
		equal(env[name]:GetLeft() >= rail:GetRight() + 7.9, true, name)
	end
end)

test("a heading answers to a press", function()
	local client = start()
	local header = group(client:cooldownSettings("spells"), "Essential Cooldowns").Header
	local light
	for _, part in ipairs(header.children) do if part.layer == "HIGHLIGHT" and part.role == "onNight" then light = part end end
	local before = light.alpha
	header.scripts.OnMouseDown(header)
	equal(light.alpha > before, true)
	header.scripts.OnMouseUp(header)
	near(light.alpha, before, 0.001, "let go")
end)

test("the warnings of the game follow the smaller icon", function()
	local client = start()
	local list, viewer = client:cooldowns("Essential", 1)
	local frame = viewer:SetupPandemicStateFrameForItem(list[1])
	near(list[1].Icon:GetLeft() - frame:GetLeft(), 6, 0.01, "left"); near(frame:GetRight() - list[1].Icon:GetRight(), 6, 0.01, "right")
	near(list[1].CooldownFlash:GetLeft(), list[1].Icon:GetLeft(), 0.01, "flash")
	local bars, display = client:cooldowns("BuffBar", 1)
	near(bars[1].Bar:GetLeft() - display:SetupPandemicStateFrameForItem(bars[1]):GetLeft(), 9, 0.01, "a bar keeps its size")
	noErrors(client)
end)

test("the text to import follows the theme", function()
	local client, T, env = start()
	local text = env.CooldownViewerImportLayoutDialog.ImportBox.EditBox
	text:SetTextColor(1, 0, 0)
	T.Settings.Set("theme.dark", not T.Settings.Get("theme.dark"))
	T.Theme.Apply()
	color(text, T, "onNight", "text")
end)

test("a bar for a spell the player does not have stays gray, an empty one has no fill", function()
	local client, T = start()
	local w = client:cooldownSettings("auras")
	local bars, none = group(w, "Tracked Bars"), group(w, "Not Displayed")
	local known, unknown
	for f in bars.itemPool:EnumerateActive() do if f.known then known = f else unknown = f end end
	color(known.Bar.FillTexture, T, "nightFill", "known"); color(unknown.Bar.FillTexture, T, "nightLine", "unknown")
	known.known = false; known:RefreshIconState()
	color(known.Bar.FillTexture, T, "nightLine", "lost")
	known.known = true; known:RefreshIconState()
	color(known.Bar.FillTexture, T, "nightFill", "again")
	for f in none.itemPool:EnumerateActive() do equal(f.Bar.FillTexture.alpha, 0) end
	noErrors(client)
end)

test("the shade of the search has the shape of the icon", function()
	local client = start()
	local w = client:cooldownSettings("auras", "Renew")
	local shades = 0
	for f in group(w, "Tracked Bars").itemPool:EnumerateActive() do
		if f.FilterOverlay then
			shades = shades + 1
			equal(f.FilterOverlay.mask ~= nil, true); equal(f.BarFilterOverlay.mask ~= nil, true)
		end
	end
	equal(shades, 2)
	local widgets = #client.widgets
	w:ApplyFilter()
	equal(#client.widgets, widgets)
	noErrors(client)
end)

test("the buffs of the group are dressed, and the tab fades while there are too few", function()
	local client = start()
	local w = client:cooldownSettings("groupBuffs")
	local section = w.GroupBuffFilter.shownSection
	equal(glyph(section.Header).icon, "keyboard_arrow_down")
	for f in section.itemPool:EnumerateActive() do equal(f.Icon.mask ~= nil, true) end
	equal(w.GroupBuffsTab.Icon.alpha, 0)
	client.fewBuffs = true
	client:cooldownSettings("spells")
	equal(w.GroupBuffsTab.Icon.alpha, 0); equal(glyph(w.GroupBuffsTab).alpha < 1, true)
	client.fewBuffs = nil
	client:cooldownSettings("spells")
	equal(glyph(w.GroupBuffsTab).alpha, 1)
	noErrors(client)
end)

test("the small windows are dressed", function()
	local client, T, env = start()
	for _, name in ipairs({ "CooldownViewerSettingsEditAlert", "GroupBuffFilterEditVisualAlert", "CooldownViewerLayoutDialog", "CooldownViewerImportLayoutDialog" }) do
		local d = env[name]
		d:Show()
		for _, part in ipairs((d.BG or d.Border).children) do if part.texture == "DiamondMetal" then equal(part.alpha, 0) end end
	end
	equal(env.CooldownViewerSettingsEditAlert.Icon.alpha or 1, 1)
	local check = env.CooldownViewerLayoutDialog.CharacterSpecificLayoutCheckButton
	color(check.Label, T, "onNight", "label")
	check.Button:SetEnabled(false); check:UpdateDisplay()
	color(check.Label, T, "nightFaint", "label without use")
	client:settle()
	noErrors(client)
end)

test("the bar before a match is dressed once, and a second one as well", function()
	local client, T, env = start()
	local first = client:countdown(60)
	color(first.bar:GetStatusBarTexture(), T, "nightFill", "fill")
	local widgets = #client.widgets
	first.free = true
	client:countdown(30)
	equal(#client.widgets, widgets)
	local second = client:countdown(10)
	equal(second ~= first, true)
	color(second.bar:GetStatusBarTexture(), T, "nightFill", "second")
	equal(first.bar:GetHeight() <= 24, true, "they are stacked 24 apart")
	equal(#env.TimerTracker.timerList, 2)
	noErrors(client)
end)

test("switched off, all of it stays the game's", function()
	local client = start({ ["cooldowns.on"] = false })
	local item = client:cooldowns("Essential", 1)[1]
	local bar = client:cooldowns("BuffBar", 1)[1].Bar
	local w, timer = client:cooldownSettings("spells"), client:countdown(5)
	equal(item.Cooldown.swipe, false); equal(#item.Icon.masks, 1)
	near(bar:GetStatusBarTexture().painted[2], 0.5, 0.001, "orange")
	equal(w.NineSlice.alpha or 1, 1); equal(glyph(group(w, "Essential Cooldowns").Header), nil)
	near(timer.bar:GetHeight(), 13, 0.01, "height")
	noErrors(client)
end)
