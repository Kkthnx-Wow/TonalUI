-- Callboard's window, its box to write in and its tab in our look. Runs Callboard's own files from the folder beside ours.
local Fake, B = require("fake"), require("fake_callboard")
if not B.there then
	print("  callboard: skipped, Callboard is not in the folder beside ours")
	return
end

local LISTING = "Blizzard_GroupFinder_VanillaStyle"

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	local b = B.add(client, options.state)
	if options.before then options.before(client, b, T) end
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	return client, T, b
end
local function noErrors(client) equal(client.errors[1], nil, "errors") end
local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end
local function shape(frame, role) for _, part in ipairs(frame.children) do if part.kind == "Texture" and part.role == role then return part end end end
local function wears(T, part, role)
	local want = { T.Theme.Color(role) }
	for i = 1, 3 do near(part.painted[i], want[i], 0.01, role) end
end
local function ours(text) assert(text.font:find("TonalUI"), "the game's font on \"" .. tostring(text.text) .. "\"") end
local function shows(icon) return icon.texture:match("([%u]+%-?%d*)%.tga$") and icon.texture:match("(%u+)%-%d+%.tga$") end

test("Callboard's window gets a card, our font and our signs", function()
	local client, T, b = start()
	local w = b.open()
	noErrors(client)
	equal(w.NineSlice.alpha, 0); equal(w.Bg.alpha, 0)
	for _, art in ipairs({ w:GetRegions() }) do if art.atlas == "groupfinder-Stat-StoneBG" then equal(art.alpha, 0, "stone") end end
	for _, art in ipairs({ w.Inset:GetRegions() }) do equal(art.alpha, 0, art.atlas) end
	equal(glyph(w.CloseButton).icon, "close")
	for _, text in ipairs({ w.TitleContainer.TitleText, w.RoleLabel, w.Level, w.Status, w.Category.Text, w.Activity.Text, w.Filters.Text, w.Search.words, w.ListYourself.words, w.Empty.Text }) do ours(text) end
	assert(w.TitleContainer.TitleText:GetBottom() > w.Category:GetTop(), "the title lies on the menus")
	assert(w.CloseButton:GetBottom() > w.Search:GetTop(), "the close button lies on Search")
	for _, menu in ipairs({ w.Category, w.Activity }) do equal(glyph(menu).icon, "arrow_drop_down"); equal(menu.Background.alpha, 0) end
	equal(b.bar.Track.children[1].alpha, 0, "scroll bar")
	-- Card and shadow need a level each below the window.
	assert(w:GetFrameLevel() >= 3, "no room below the window")
end)

test("the window is dressed once, before it is first drawn, and Callboard's own scripts run", function()
	local client, T, b = start()
	local w = b.open()
	local parts = #client.widgets
	w:Hide(); client:update(0.1)
	b.open(); b.refresh()
	equal(#client.widgets, parts, "something was made again")
	assert(w.scripts.OnShow and w.scripts.OnHide)
	equal(b.calls[1], nil, "we called something of Callboard")
	noErrors(client)
end)

test("nothing is written into Callboard's frames", function()
	local client, T, b = start()
	local seen = {}
	local dress = T.SafeCall
	T.SafeCall = function(fn, frame, ...)
		local before = {}
		if type(frame) == "table" and frame.isFrame then for key in pairs(frame) do before[key] = true end end
		local ok, err = dress(fn, frame, ...)
		if type(frame) == "table" and frame.isFrame then
			for key in pairs(frame) do if not before[key] and not ({ fonts = 1, version = 1, l = 1, b = 1, r = 1, t = 1, width = 1, height = 1, shadow = 1, push = 1, NormalFont = 1, HighlightFont = 1, DisabledFont = 1, measuring = 1 })[key] then seen[#seen + 1] = key end end
		end
		return ok, err
	end
	b.open()
	equal(table.concat(seen, " "), "", "fields")
	noErrors(client)
end)

test("roles and classes keep our icons when Callboard fills the rows again", function()
	local client, T, b = start()
	b.ns.Account("window").width = 800
	b.open()
	local row = b.row("g1")
	local function check(what)
		for i, role in ipairs({ "TANK", "HEALER", "DAMAGER", "DAMAGER", "RANGED" }) do equal(shows(row.Slots[i]), role, what) end
		equal(row.Slots[1].gray, false); equal(row.Slots[2].gray, true, "an open place is grey"); near(row.Slots[2].alpha, 0.6, 0.01); near(row.Slots[3].alpha, 1, 0.01)
		for i, class in pairs({ [1] = "WARRIOR", [3] = "ROGUE", [4] = "PALADIN", [5] = "MAGE" }) do equal(row.Classes[i].shown, true); equal(shows(row.Classes[i]), class, what) end
		equal(row.Classes[2].shown, false)
		assert(row.Line.text:find("Classes\\WARRIOR", 1, true) and not row.Line.text:find("|A:groupfinder"), "the class in the line: " .. row.Line.text)
		assert(row.Line.text:find("|cffc69b6d", 1, true), "the name lost the color of its class")
	end
	check("first")
	-- The same rows in the same order: Callboard only fills them again.
	b.ns.Window.QueueRefresh(); client:update(0.1)
	check("again")
	b.state.result.groups[1].filled.healer, b.state.result.groups[1].numMembers = 1, 5
	b.state.result.groups[1].who.healer = { "DRUID" }
	b.ns.Window.QueueRefresh(); client:update(0.1)
	equal(shows(row.Classes[2]), "DRUID"); equal(row.Slots[2].gray, false)
	noErrors(client)
end)

test("a row measures its size with our font from the first fill on", function()
	local client, T, b = start()
	b.open()
	for _, id in ipairs({ "g1", "g4" }) do
		local row = b.row(id)
		ours(row.Title); ours(row.Size); ours(row.Line); ours(row.Action.words)
		assert(row.Size:GetWidth() >= row.Size:GetUnboundedStringWidth(), "the size is cut off")
	end
	local row = b.row("g1")
	equal(row.New.shown, true); equal(row.New.Glow.texture, nil); equal(row.New.BGLabel.alpha, 0)
	local wide = row.New.Label.width
	row.New.Label:SetWidth(0)
	assert(wide >= row.New.Label:GetWidth() - 0.01, "the word is cut off")
	assert(shape(row.New, "nightPrimary"), "the label has a ground"); wears(T, row.New.Label, "night")
	assert(row.New.Label:GetLeft() > row.Title:GetLeft() + math.min(row.Title:GetStringWidth(), row.Title:GetWidth()), "the label lies on the title")
	noErrors(client)
end)

test("chosen, faded and gone rows can still be told apart", function()
	local client, T, b = start()
	local w = b.open("g2")
	local chosen, other, faded = b.row("g2"), b.row("g1"), b.row("g3")
	equal(chosen.Selected.shown, true); equal(chosen.Selected.alpha, 1); wears(T, chosen.Selected, "nightPrimary"); equal(other.Selected.shown, false)
	near(faded.alpha, 0.8, 0.01); equal(other.alpha, 1)
	-- A listing that is gone while the pointer is on the list stays as a paler row.
	client.cursorX, client.cursorY = w.List:GetCenter()
	table.remove(b.state.result.groups, 1)
	b.ns.Window.QueueRefresh(); client:update(0.1)
	near(other.alpha, 0.8, 0.01); equal(other.Action.enabled, false)
	wears(T, other.Action.words, "onNightVariant")
	equal(shape(other.Action, "onNight").alpha, 0, "without use it is no button")
	assert(shape(chosen.Action, "nightBand"), "one that can be used has a ground")
	-- The card lies below everything on the row, the game's pictures are gone.
	for _, art in ipairs({ other:GetRegions() }) do if art.atlas and art.atlas:find("highlightbar") and art ~= other.Selected then equal(art.alpha, 0) end end
	noErrors(client)
end)

test("Search is filled while the list no longer fits what is chosen", function()
	local client, T, b = start()
	local w = b.open()
	equal(T.Look.GroundOf(w.Search), "nightBand")
	b.state.stale = true; b.refresh()
	equal(T.Look.GroundOf(w.Search), "nightPrimary")
	b.state.canSearch = false; b.refresh()
	equal(T.Look.GroundOf(w.Search), "nightBand"); equal(w.Search.enabled, false)
	b.state.canSearch, b.state.age = true, 500; b.state.stale = false; b.refresh()
	equal(T.Look.GroundOf(w.Search), "nightPrimary", "an old list")
	noErrors(client)
end)

test("a section folds, and its sign follows", function()
	local client, T, b = start()
	b.open()
	local header = b.row("players")
	equal(header.CollapseIcon.alpha, 0); equal(header.ExpandIcon.alpha, 0); ours(header.Label)
	equal(glyph(header).icon, "keyboard_arrow_up")
	client:click(header); client:update(0.1)
	header = b.row("players")
	equal(glyph(header).icon, "keyboard_arrow_down")
	equal(b.row("p1"), nil)
	noErrors(client)
end)

test("the boxes for your roles keep their icons, and clearing the filters takes the place of the arrow", function()
	local client, T, b = start()
	local w = b.open()
	for i, role in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
		local box, icon = w.RoleBoxes[i]
		for _, part in ipairs({ box:GetRegions() }) do if part.kind == "Texture" and part.texture:find("Roles") then icon = part end end
		equal(shows(icon), role); equal(icon.alpha, 1)
		equal(box:GetCheckedTexture().texture, T.Media.MenuTicked)
	end
	equal(w.RoleBoxes[2]:GetCheckedTexture().shown, true)
	local arrow, reset = glyph(w.Filters), w.Filters.ResetButton
	equal(arrow.shown, true); equal(reset.shown, false)
	b.state.filters = 2; b.refresh()
	equal(arrow.shown, false); equal(reset:IsVisible(), true); equal(glyph(reset).icon, "close")
	assert(reset:GetLeft() >= w.Filters.Text:GetLeft() + w.Filters.Text:GetStringWidth(), "it lies on the words")
	client:click(reset)
	equal(b.calls[#b.calls][1], "ClearFilters")
	b.state.filters = 0; b.refresh()
	equal(arrow.shown, true)
	noErrors(client)
end)

test("the empty page, the bottom row and the grip", function()
	local client, T, b = start({ state = { result = { groups = {}, players = {}, recent = {}, sellers = {}, hidden = 3, listingState = "ready", category = 2 } } })
	local w = b.open()
	equal(w.Empty:IsVisible(), true); ours(w.Empty.Text)
	equal(T.Look.GroundOf(w.Empty.Clear), "nightPrimary")
	equal(w.Empty.Spinner.BackgroundFrame.Framing.alpha, 0); wears(T, w.Empty.Spinner.AnimFrame.Circle, "nightPrimary")
	local label
	for _, part in ipairs(w.Alerts.children) do if part.text == "Alerts" then label = part end end
	ours(label)
	assert(w.ListYourself:GetLeft() >= label:GetLeft() + label:GetStringWidth(), "the button lies on the words")
	local grip = b.grip()
	equal(grip:GetNormalTexture().gray, true); wears(T, grip:GetNormalTexture(), "onNightVariant")
	assert(w.Status:GetRight() <= grip:GetLeft() + 1, "the grip lies on the words")
	noErrors(client)
end)

test("the box to write in", function()
	local client, T, b = start()
	local p = b.prompt()
	local border
	for _, child in ipairs({ p:GetChildren() }) do if child.Bg then border = child end end
	equal(border.Bg.alpha, 0); equal(border.TopEdge.alpha, 0)
	assert(p:GetFrameLevel() >= 3)
	ours(p.Title); ours(p.Edit); ours(p.Note)
	equal(p.Edit.Left.alpha, 0); assert(shape(p.Edit, "nightRaised"))
	equal(T.Look.GroundOf(p.Accept), "nightPrimary"); equal(T.Look.GroundOf(p.Cancel), "nightBand")
	p.Edit:SetText("")
	equal(p.Accept.enabled, false)
	noErrors(client)
end)

for _, order in ipairs({ "finder first", "Callboard first", "before our look" }) do
	test("the tab at the group finder stands on the rail, " .. order, function()
		local function load(client)
			local event = function() client:event("ADDON_LOADED", LISTING) end
			client:finder(1); event()
		end
		-- The game tells Callboard before it tells us.
		local function first(client)
			local util = client.env.EventUtil
			local wait = util.ContinueOnAddOnLoaded
			util.ContinueOnAddOnLoaded = function(name, fn)
				wait(name, name == LISTING and function() client:event("ADDON_LOADED", LISTING); assert(glyph(client.env.CallboardSideTab), "dressed at once"); fn() end or fn)
			end
		end
		local client = start({ before = order == "before our look" and load or order == "Callboard first" and first or nil })
		if order == "finder first" then load(client) end
		if order ~= "before our look" and order ~= "finder first" then client:finder(1) end
		local tab, finder = client.env.CallboardSideTab, client.env.LFGParentFrame
		equal(glyph(tab).icon, "push_pin"); equal(tab.Icon.alpha, 0); equal(tab.Background.alpha, 0)
		local rail
		for _, child in ipairs({ finder:GetChildren() }) do if shape(child, "night") and child:GetWidth() == 60 then rail = child end end
		near(rail:GetBottom(), tab:GetBottom() - 4, 0.1, "the rail ends at another tab")
		noErrors(client)
	end)
end

test("the tab stays Callboard's while the group finder keeps the game's look", function()
	local client, _, b = start({ set = { ["finder.on"] = false } })
	client:finder(1); client:event("ADDON_LOADED", LISTING)
	equal(glyph(client.env.CallboardSideTab), nil); equal(client.env.CallboardSideTab.Background.alpha, 1)
	equal(b.open().NineSlice.alpha, 0, "the window has our look all the same")
	noErrors(client)
end)

test("a window that is older than our look is dressed as it stands", function()
	local client, T, b = start({ before = function(_, b) b.ns.Fire("PLAYER_LOGIN"); b.open(); b.prompt() end })
	local w = client.env.CallboardFrame
	equal(w.NineSlice.alpha, 0); ours(w.TitleContainer.TitleText)
	equal(shows(b.row("g1").Slots[1]), "TANK"); ours(b.row("g1").Title)
	equal(T.Look.GroundOf(client.env.CallboardPrompt.Accept), "nightPrimary")
	noErrors(client)
end)

test("a part that another version does not have, or that is built otherwise, leaves the others alone", function()
	local client, _, b = start()
	-- Callboard calls this between building the window and showing it.
	b.ns.Activities.Request = function() client.env.CallboardFrame.Level, client.env.CallboardFrame.Search.LockHighlight = nil, nil end
	b.ns.Window.Open()
	local w = client.env.CallboardFrame
	assert(client.errors[1], "a part that is built otherwise is reported")
	ours(w.Category.Text); ours(w.ListYourself.words); equal(w.NineSlice.alpha, 0)
end)

test("its toast and its button at the minimap come out right without us", function()
	local client, T, b = start({ before = function(_, b) b.ns.SetAccount("alerts", true) end })
	b.toasts:AddAlert({ title = "Scarlet Monastery", text = "Torvald" })
	client:update(0.1)
	assert(b.toast.paper:GetParent() ~= b.toast, "the game's paper")
	equal(b.toast:IsVisible(), true); equal(T.Toasts.Dressed(b.toast), true)
	equal(client.env.CallboardMinimapButton:GetParent(), client.env.TonalUITray)
	noErrors(client)
end)

test("Callboard keeps its own look when ours is off", function()
	local client, T, b = start({ set = { ["callboard.on"] = false } })
	local w = b.open()
	equal(w.NineSlice.alpha, 1); equal(glyph(w.CloseButton), nil)
	equal(b.row("g1").Slots[1].atlas, "UI-LFG-RoleIcon-Tank-Micro-GroupFinder")
	noErrors(client)
end)
