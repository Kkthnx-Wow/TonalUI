-- The game's Edit Mode in our look.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end
local function clean(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
	equal(client:grown()[1], nil, "hung on a frame that measures its children")
end
local function shapes(frame, role)
	local found = {}
	for _, part in ipairs(frame.children) do if part.role == role then found[#found + 1] = part end end
	return found
end
local function shape(frame, role) return shapes(frame, role)[1] end
local function hasColor(T, text, role, what)
	local want = { T.Theme.Color(role) }
	for i = 1, 3 do near(text.painted[i], want[i], 0.01, what or text.text) end
end
-- The light of ours that shows under the pointer.
local function lights(frame)
	local found = {}
	for _, part in ipairs(frame.children) do if part.role == "onNight" and part.layer == "HIGHLIGHT" then found[#found + 1] = part end end
	return found
end
local function recolor(T)
	T.Settings.Set("theme.color", "#AA3300"); T.Settings.Set("theme.seed", "custom")
end
local ROWS = { { "dropdown", "Orientation", "Horizontal" }, { "slider", "Icon Size", 0.4, "100%" }, { "check", "Always Show", true }, { "check", "Not now", false, disabled = true } }

test("edit mode: the window is ours, and nothing hangs on what the game measures", function()
	local client, T, env = start()
	local window = client:editMode(true)
	equal(window.Border.Bg.alpha, 0)
	equal(shape(window.SaveChangesButton, "onNight") ~= nil, true, "Save cannot be used yet")
	window.SaveChangesButton:SetEnabled(true)
	equal(shape(window.SaveChangesButton, "nightPrimary") ~= nil, true, "Save is filled")
	equal(shape(window.RevertAllChangesButton, "nightLine") ~= nil, true, "Revert is tonal")
	hasColor(T, window.AccountSettings.SettingsContainer.ScrollChild.AdvancedOptionsContainer.FramesTitle.Title, "nightPrimary")
	hasColor(T, window.AccountSettings.Expander.Label, "onNightVariant")
	equal(env.EditModeLayoutDialog.Border.Bg.alpha, 0)
	clean(client)
end)

test("edit mode: the panel does not cover the list that scrolls on it", function()
	local client = start()
	local box = client:editMode(true).AccountSettings.SettingsContainer
	assert(shape(box.BorderArt, "nightRaised"))
	-- The game draws the list at the level of the box, whatever the rows say.
	assert(box.BorderArt:GetFrameLevel() < box:GetFrameLevel(), "the panel is drawn over the list")
	assert(box.BorderArt:GetFrameLevel() >= box:GetParent():GetParent():GetFrameLevel(), "the panel is behind the window")
	clean(client)
end)

test("edit mode: a box to tick follows the game when it goes out of use and comes back", function()
	local client, T = start()
	local rows = client:editMode(true).AccountSettings.settingsCheckButtons
	hasColor(T, rows.TargetAndFocus.Label, "onNight")
	hasColor(T, rows.CooldownViewer.Label, "nightFaint")
	rows.CooldownViewer.usable = true
	rows.CooldownViewer:UpdateDisplay()
	hasColor(T, rows.CooldownViewer.Label, "onNight")
	equal(rows.CooldownViewer.Button:GetNormalTexture().alpha, 1)
	clean(client)
end)

test("edit mode: the rows of a part are dressed once and colored each time", function()
	local client, T, env = start()
	client:editMode()
	local dialog = client:selectPart(1, ROWS, { "Reset To Default Position" })
	local rows = {}
	for i, row in ipairs(dialog.Settings.children) do rows[i] = row end
	equal(#rows, 4)
	local before = {}
	for i, row in ipairs(rows) do before[i] = #(row.Button or row.Dropdown or row.Slider.Slider).children end
	hasColor(T, rows[1].Label, "onNight")
	hasColor(T, rows[4].Label, "nightFaint")
	-- The same rows for another part: what was out of use can be used now.
	client:selectPart(2, { ROWS[1], ROWS[2], ROWS[4], ROWS[3] })
	hasColor(T, rows[3].Label, "nightFaint")
	hasColor(T, rows[4].Label, "onNight")
	for i, row in ipairs(rows) do equal(#(row.Button or row.Dropdown or row.Slider.Slider).children, before[i], "dressed again") end
	equal(rows[2].Slider.Slider.Thumb.alpha, 0)
	equal(env.EditModeSystemSettingsDialog.Buttons.Divider.alpha, 0)
	equal(#lights(rows[3].Button), 0, "the game's own light is used")
	near(rows[3].Button:GetHighlightTexture().alpha, T.Look.HOVER, 0.001)
	clean(client)
end)

test("edit mode: the menus keep our color when the pointer passes", function()
	local client, T = start()
	local menu = client:editMode().LayoutDropdown
	menu:OnButtonStateChanged()
	hasColor(T, menu.Text, "onNight")
	menu:SetEnabled(false)
	menu:OnButtonStateChanged()
	hasColor(T, menu.Text, "nightFaint")
	clean(client)
end)

test("edit mode: the boxes over the parts: line, fill, name, and the game's pictures stay away", function()
	local client, T = start()
	client:editMode()
	local first, second = client.selections[1], client.selections[2]
	local fill, ring = shape(first, "nightContainer"), shape(first, "nightPrimary")
	local light, thin = fill.alpha, ring.texture
	equal(light < 1, true)
	client:selectPart(1, ROWS)
	equal(fill.alpha > light, true, "a stronger fill")
	equal(ring.texture ~= thin, true, "another line, not only another color")
	equal(shape(second, "nightContainer").alpha, light)
	hasColor(T, first.HorizontalLabel, "onNight")
	equal(first.HorizontalLabel:IsShown(), true)
	for _, selection in ipairs(client.selections) do
		for _, key in ipairs({ "Center", "TopEdge", "TopLeftCorner" }) do equal(selection[key].alpha, 0, key) end
		equal(#shapes(selection, "nightPrimary"), 1)
	end
	client:selectPart(2, ROWS)
	equal(fill.alpha, light)
	equal(ring.texture, thin)
	clean(client)
end)

test("edit mode: a part that comes later gets its box at once, or when the window opens", function()
	local client, _, env = start()
	client:editMode()
	client:addPart("Later", 100, 40, 0, 0)
	equal(#shapes(client.selections[4], "nightPrimary"), 1)
	env.EditModeManagerFrame:Hide()
	client:addPart("Last", 100, 40, 0, 0)
	equal(shape(client.selections[5], "nightPrimary"), nil)
	client:editMode()
	equal(#shapes(client.selections[4], "nightPrimary"), 1)
	equal(#shapes(client.selections[5], "nightPrimary"), 1)
	equal(#shapes(client.selections[1], "nightPrimary"), 1)
	equal(client.errors[1], nil)
end)

test("edit mode: its questions", function()
	local client, T, env = start()
	for _, which in ipairs({ "new", "import", "delete", "unsaved" }) do
		local dialog = client:ask(which)
		equal(dialog.Border.Bg.alpha, 0)
		hasColor(T, dialog.Title, "onNight")
		equal(shape(dialog.CancelButton, "nightRaised") ~= nil, true)
	end
	local box = env.EditModeImportLayoutDialog.ImportBox
	local ring = shape(box, "nightPrimary")
	equal(ring:IsShown(), false)
	box.EditBox:SetFocus()
	equal(ring:IsShown(), true)
	clean(client)
end)

-- HasFocus() can answer with a hidden value.
test("edit mode: the ring of the import field follows the two events", function()
	local client = Fake.new({})
	local env = client.env
	local text = env.EditModeImportLayoutDialog.ImportBox.EditBox
	text.HasFocus = function() return Fake.hide(true) end
	client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	client:ask("import")
	local ring = shape(env.EditModeImportLayoutDialog.ImportBox, "nightPrimary")
	equal(ring:IsShown(), false, "nothing known yet")
	text.scripts.OnEditFocusGained(text); equal(ring:IsShown(), true)
	text.scripts.OnEditFocusLost(text); equal(ring:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("edit mode: switched off, everything stays the game's", function()
	local client, _, env = start({ ["editmode.on"] = false })
	client:editMode(true)
	client:selectPart(1, ROWS)
	client:ask("new")
	equal(env.EditModeManagerFrame.Border.Bg.alpha ~= 0, true)
	equal(env.EditModeLayoutDialog.Border.Bg.alpha ~= 0, true)
	equal(client.selections[1].Center.alpha ~= 0, true)
	equal(shape(client.selections[1], "nightPrimary"), nil)
	clean(client)
end)

test("edit mode: the buttons of a part and the line above them", function()
	local client, T, env = start()
	client:editMode()
	client:selectPart(1, ROWS, { "Reset To Default Position" })
	local buttons = env.EditModeSystemSettingsDialog.Buttons
	local line
	for _, part in ipairs(buttons.RevertChangesButton.children) do if part.texture == "Interface\\Buttons\\WHITE8X8" then line = part end end
	equal(line:IsShown(), true)
	hasColor(T, line, "nightLine")
	local extra
	for _, part in ipairs(buttons.children) do if part.isFrame and part ~= buttons.RevertChangesButton then extra = part end end
	equal(shape(extra, "nightLine") ~= nil, true, "a button that came later")
	client:selectPart(2, ROWS)
	equal(line:IsShown(), false, "no more buttons, no line")
	clean(client)
end)

test("edit mode: the names on the boxes keep our color under the pointer and with other colors", function()
	local client, T = start()
	client:editMode()
	local box = client.selections[2]
	box.scripts.OnEnter(box)
	equal(box.Label:IsShown(), true)
	hasColor(T, box.Label, "onNight")
	local before = box.Label.painted[3]
	recolor(T)
	equal(box.Label.painted[3] ~= before, true)
	hasColor(T, box.Label, "onNight")
	clean(client)
end)

test("edit mode: a line is as thick on a part with another scale, also when its settings change it", function()
	local client = start()
	client:editMode()
	client:selectPart(1, ROWS)
	-- How thick the line of a box is on the screen, from the picture and its size.
	local function thick(selection)
		local ring = shape(selection, "nightPrimary")
		return tonumber(ring.texture:match("Ring%d+%-([%d%.]+)")) * ring.scale * selection:GetEffectiveScale()
	end
	local first, second = client.selections[1], client.selections[2]
	local before, other = thick(first), thick(second)
	equal(before > other, true)
	first.parent:UpdateSystemSetting("size", 2)
	near(thick(first), before, 0.3)
	near(thick(second), other, 0.001)
	first.parent:UpdateSystemSetting("size", 1)
	near(thick(first), before, 0.001)
	clean(client)
end)

test("edit mode: the help button does not pulse in the game's colors", function()
	local client, _, env = start()
	local help = client:editMode().Tutorial
	help:pulse()
	equal(help.BigIPulse.texture, nil); equal(help.RingPulse.texture, nil)
	equal(#lights(help), 1)
	clean(client)
end)

test("edit mode: a row that fails is reported and leaves the rest dressed", function()
	local client = Fake.new({})
	local T = client:loadAll()
	local rows = client.env.EditModeManagerFrame.AccountSettings.settingsCheckButtons
	rows.PetFrame.Button.GetNormalTexture = function() error("broken") end
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	local window = client:editMode(true)
	equal(#client.errors, 1)
	hasColor(T, rows.CooldownViewer.Label, "nightFaint")
	hasColor(T, rows.TargetAndFocus.Label, "onNight")
	hasColor(T, window.AccountSettings.Expander.Label, "onNightVariant")
	equal(shape(window.RevertAllChangesButton, "nightLine") ~= nil, true)
	equal(shape(client.selections[1], "nightPrimary") ~= nil, true)
end)
