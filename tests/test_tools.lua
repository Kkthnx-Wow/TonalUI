-- The game's tools in our look: macros, addons, clock, stopwatch and colors.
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

local function role(T, part, name, label)
	local r, g, b = T.Theme.Color(name)
	near(part.painted[1], r, 0.01, label); near(part.painted[2], g, 0.01, label); near(part.painted[3], b, 0.01, label)
end

local function gap(a, b) return b:GetLeft() - a:GetRight() end

local MACROS = { { "Charge", "Icon1", "/cast Charge" }, { "Focus", "Icon2", "/focus" } }

test("macros are dressed when they load, also in combat", function()
	for _, loaded in ipairs({ false, true }) do
		local client, T, env = start({ toolsLoaded = loaded })
		client.combat = true
		local w = client:macroWindow(MACROS, 1)
		local row = w.MacroSelector.ScrollBox.rows
		equal(env.MacroHorizontalBarLeft.alpha, 0)
		role(T, row[1].SelectedTexture, "nightPrimary")
		equal(row[1].SelectedTexture:IsShown(), true); equal(row[2].SelectedTexture:IsShown(), false)
		near(row[1]:GetLeft(), w.SelectedMacroButton:GetLeft(), 0.01, "one line from list to words")
		assert(gap(env.MacroEditButton, env.MacroCancelButton) >= 8)
		near(gap(env.MacroNewButton, env.MacroExitButton), 8, 0.01)
		assert(env.MacroFrameSelectedMacroName:GetRight() <= env.MacroSaveButton:GetLeft())
		assert(env.MacroFrameTextBackground:GetBottom() >= env.MacroDeleteButton:GetTop())
		noErrors(client)
	end
end)

-- HasFocus() can answer with a hidden value.
test("the ring of the macro field follows the two events", function()
	local client = Fake.new({ toolsLoaded = true })
	local env = client.env
	local text = env.MacroFrameText
	text.HasFocus = function() return Fake.hide(true) end
	client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	client:macroWindow(MACROS, 1)
	local ring
	for _, part in ipairs(env.MacroFrameTextBackground.children) do if part.role == "nightPrimary" then ring = part end end
	equal(ring:IsShown(), false, "nothing known yet")
	text.scripts.OnEditFocusGained(text); equal(ring:IsShown(), true)
	text.scripts.OnEditFocusLost(text); equal(ring:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("the picture buttons of the macros are used again", function()
	local client, T, env = start()
	client:macroWindow(MACROS, 1)
	local count = #client.widgets
	local w = client:macroWindow(MACROS, 2)
	equal(#client.widgets, count)
	equal(w.MacroSelector.ScrollBox.rows[2].SelectedTexture:IsShown(), true)
	noErrors(client)
end)

test("the window for a macro's name keeps the point the game reads", function()
	local client, T, env = start()
	client:macroWindow(MACROS, 1)
	local p = client:macroNaming()
	near(gap(env.MacroFrame, p), 8, 0.01)
	near(p:GetTop(), env.MacroFrame:GetTop(), 0.01)
	equal(p.BG.alpha, 0)
	local box = p.BorderBox
	near(gap(box.OkayButton, box.CancelButton), 8, 0.01)
	near(box.EditBoxHeaderText:GetLeft(), p.IconSelector.ScrollBox.rows[1]:GetLeft(), 0.01)
	role(T, p.IconSelector.ScrollBox.rows[3].SelectedTexture, "nightPrimary")
	noErrors(client)
end)

test("the names of addons say what the game's colors said", function()
	local client, T, env = start()
	local first = { "Interface", { "TonalUI", "loads", on = "all" }, { "Bags", "loads", on = "some" }, { "Old", "broken", "Out of date", on = "all" }, { "Notes", "off", "Disabled" } }
	local w = client:addonList(first)
	local rows = w.ScrollBox.rows
	role(T, rows[1].Title, "nightPrimary")
	role(T, rows[2].Title, "onNight"); role(T, rows[4].Title, "nightDanger"); role(T, rows[5].Title, "onNightVariant")
	equal(rows[2].Enabled:GetCheckedTexture().alpha, 1); equal(rows[3].Enabled:GetCheckedTexture().alpha, 0.5)
	local count = #client.widgets
	client:addonList({ "Interface", { "Old", "broken", on = "some" }, { "Notes", "off" }, { "TonalUI", "loads", on = "all", lod = true }, { "Bags", "off", reload = true } })
	equal(#client.widgets, count, "nothing new for rows that are used again")
	role(T, rows[2].Title, "nightDanger"); role(T, rows[3].Title, "onNightVariant"); role(T, rows[4].Title, "onNight")
	equal(rows[2].Enabled:GetCheckedTexture().alpha, 0.5)
	role(T, rows[4].Enabled:GetCheckedTexture(), "nightPrimary")
	assert(rows[4].LoadAddonButton:GetLeft() >= rows[4].Title:GetRight())
	noErrors(client)
end)

test("the arrow of a group turns when it folds", function()
	local client, T, env = start()
	local w = client:addonList({ "Interface", { "TonalUI", "loads", on = "all" } })
	local row = w.ScrollBox.rows[1]
	local glyph
	for _, part in ipairs(row.CollapseExpand.children) do if part.icon then glyph = part end end
	equal(glyph.icon, "keyboard_arrow_down")
	row.folded = true; row.CollapseExpand:UpdateState()
	equal(glyph.icon, "chevron_right")
	row.folded = false; row.CollapseExpand:UpdateState()
	equal(glyph.icon, "keyboard_arrow_down")
	noErrors(client)
end)

test("the controls of the addon list share one line and one gap", function()
	local client, T, env = start()
	local w = client:addonList({})
	local function middle(part) return (part:GetTop() + part:GetBottom()) / 2 end
	near(middle(w.Dropdown), middle(w.SearchBox), 0.01); near(middle(w.Dropdown), middle(w.ForceLoad), 0.01)
	near(gap(w.EnableAllButton, w.DisableAllButton), 8, 0.01); near(gap(w.OkayButton, w.CancelButton), 8, 0.01)
	near(w.Dropdown:GetLeft(), w.EnableAllButton:GetLeft(), 0.01); near(w.SearchBox:GetRight(), w.CancelButton:GetRight(), 0.01)
	noErrors(client)
end)

test("the clock has room for all its parts", function()
	local client, T, env = start()
	local w = client:clock("10:14 PM")
	equal(env.TimeManagerGlobe.alpha, 0)
	assert(env.TimeManagerFrameTicker:GetRight() <= env.TimeManagerStopwatchFrameText:GetLeft(), "the time ends before the words")
	assert(env.TimeManagerAlarmMessageLabel:GetTop() <= w.AlarmTimeFrame.HourDropdown:GetBottom())
	assert(env.TimeManagerAlarmMessageEditBox:GetTop() <= env.TimeManagerAlarmMessageLabel:GetBottom())
	assert(env.TimeManagerAlarmEnabledButton:GetTop() <= env.TimeManagerAlarmMessageEditBox:GetBottom())
	assert(env.TimeManagerLocalTimeCheck:GetBottom() >= w:GetBottom())
	assert(w.AlarmTimeFrame.AMPMDropdown:GetRight() <= w:GetRight() - 16)
	role(T, env.TimeManagerStopwatchCheck:GetCheckedTexture(), "nightPrimary")
	noErrors(client)
end)

test("the stopwatch shows play or pause, never the game's picture", function()
	local client, T, env = start()
	client:stopwatch(false)
	local play = env.StopwatchPlayPauseButton
	local arrow, bars = nil, {}
	for _, part in ipairs(play.children) do
		if part.kind == "Texture" and part.layer == "ARTWORK" and part ~= play:GetNormalTexture() then
			if tostring(part.texture):find("Arrow") then arrow = part elseif part:GetWidth() == 3 then bars[#bars + 1] = part end
		end
	end
	equal(#bars, 2)
	for _, on in ipairs({ true, false, true }) do
		client:stopwatch(on)
		equal(arrow:IsShown(), not on); equal(bars[1]:IsShown(), on); equal(bars[2]:IsShown(), on)
		equal(play:GetNormalTexture().alpha, 0)
	end
	env.Stopwatch_Clear()
	equal(arrow:IsShown(), true)
	assert(env.StopwatchTicker:GetRight() <= play:GetLeft())
	noErrors(client)
end)

test("the colors to pick from stay the game's", function()
	local client, T, env = start()
	for _, alpha in ipairs({ false, true }) do
		local w = client:colorPicker(alpha)
		equal(w.Content.ColorPicker.Wheel.alpha, 1); equal(w.Content.ColorSwatchCurrent.alpha, 1)
		equal(w.Border:GetRegions().alpha, 0); equal(w.Header.CenterBG.alpha, 0)
		near(gap(w.Footer.OkayButton, w.Footer.CancelButton), 8, 0.01)
		assert(w.Footer.OkayButton:GetLeft() >= w:GetLeft() + 8)
		assert(w.Content.HexBox:GetBottom() >= w.Footer.OkayButton:GetTop())
		assert(w.Header.Text:GetBottom() >= w.Content.ColorPicker.Wheel:GetTop())
	end
	noErrors(client)
end)

test("switched off, the tools stay as they are", function()
	local client, T, env = start({ set = { ["tools.on"] = false } })
	client:macroWindow(MACROS, 1); client:clock(); client:stopwatch(true)
	local w = client:addonList({ { "TonalUI", "loads", on = "all" } })
	client:colorPicker(true)
	equal(env.MacroHorizontalBarLeft.alpha, 1); equal(env.TimeManagerGlobe.alpha, 1)
	equal(env.StopwatchFrameBackgroundLeft.alpha, 1); equal(w.OkayButton.Left.alpha, 1)
	near(w.ScrollBox.rows[1].Title.painted[2], 0.78, 0.001)
	equal(env.TimeManagerFrame:GetHeight(), 240)
	noErrors(client)
end)
