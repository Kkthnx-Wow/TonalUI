-- The game's settings window in our look.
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
local function shape(frame, role)
	for _, part in ipairs(frame.children) do if part.role == role then return part end end
end
local function glyph(frame, icon)
	for _, part in ipairs(frame.children) do if part.icon == icon then return part end end
end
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
local function fire(frame, script) frame.scripts[script](frame) end

test("settings: window, tabs, search and buttons are ours", function()
	local client, T, env = start()
	local window = client:settings({ { "head", "Mouse" } })
	equal(window.Bg.TopSection.alpha, 0)
	equal(shape(window.CloseButton, "nightLine") ~= nil, true)
	equal(shape(window.ApplyButton, "nightPrimary") ~= nil, true)
	equal(shape(window.SearchBox, "nightRaised") ~= nil, true)
	equal(shape(window.GameTab, "nightContainer"):IsShown(), true)
	equal(shape(window.AddOnsTab, "nightContainer"):IsShown(), false)
	window.GameTab:SetSelected(false); window.AddOnsTab:SetSelected(true)
	equal(shape(window.GameTab, "nightContainer"):IsShown(), false)
	equal(shape(window.AddOnsTab, "nightContainer"):IsShown(), true)
	for _, script in ipairs({ "OnEnter", "OnLeave" }) do
		fire(window.GameTab, script)
		hasColor(T, window.GameTab.Text, "onNightVariant", script)
	end
	hasColor(T, client:settingRow(1).Title, "nightPrimary")
	equal(env.SettingsPanel.Container.SettingsCanvas.children[1], nil, "pages of other addons stay alone")
	clean(client)
end)

test("settings: only the open category stands on a pill, also under the pointer", function()
	local client, T = start()
	client:settings({})
	local first, second = client:categoryRow(2), client:categoryRow(3)
	equal(shape(first, "nightContainer"):IsShown(), true)
	fire(second, "OnEnter")
	equal(shape(second, "nightContainer"):IsShown(), false)
	equal(second.Texture.alpha, 0)
	client:openCategory(2)
	equal(shape(first, "nightContainer"):IsShown(), false)
	equal(shape(second, "nightContainer"):IsShown(), true)
	hasColor(T, second.Label, "onNight")
	hasColor(T, first.Label, "onNightVariant")
	hasColor(T, client:categoryRow(1).Label, "nightPrimary")
	local parent = client:categoryRow(4)
	equal(glyph(parent.Toggle, "keyboard_arrow_down") ~= nil, true)
	parent:SetExpanded(false)
	equal(glyph(parent.Toggle, "chevron_right") ~= nil, true, "folded while the list stays")
	parent:SetExpanded(true)
	equal(glyph(parent.Toggle, "keyboard_arrow_down") ~= nil, true)
	clean(client)
end)

test("settings: rows are dressed once and colored each time the game fills them", function()
	local client, T = start()
	local function page(off)
		client:settings({ { "check", "A", off = off }, { "slider", "B", at = 0.5, says = "5", off = off }, { "menu", "C", says = "Smart", off = off }, { "button", "D", says = "Reset", off = off }, { "color", "E", color = { 0.9, 0.3, 0.2 } } })
	end
	page(false)
	local row, steps, menu = client:settingRow(1), client:settingRow(2).SliderWithSteppers, client:settingRow(3).Control.Dropdown
	hasColor(T, row.Text, "onNight")
	hasColor(T, steps.RightText, "onNightVariant")
	hasColor(T, menu.Text, "onNight")
	local counts = { #row.Checkbox.children, #steps.Slider.children, #menu.children }
	page(true)
	hasColor(T, row.Text, "nightFaint")
	hasColor(T, steps.RightText, "nightFaint")
	hasColor(T, menu.Text, "nightFaint")
	equal(row.Checkbox:GetNormalTexture().alpha < 1, true)
	equal(steps.Slider.Thumb.alpha, 0)
	page(false)
	hasColor(T, row.Text, "onNight")
	equal(row.Checkbox:GetNormalTexture().alpha, 1)
	equal(#row.Checkbox.children, counts[1]); equal(#steps.Slider.children, counts[2]); equal(#menu.children, counts[3])
	-- The next page may hold rows that never say whether they can be used.
	row:DisplayEnabled(false)
	client:settings({ { "check", "F", quiet = true } })
	hasColor(T, row.Text, "onNight")
	-- A setting that depends on another one, while the page stays open.
	row:DisplayEnabled(false)
	hasColor(T, row.Text, "nightFaint")
	clean(client)
end)

test("settings: the color of the player stays and follows", function()
	local client = start()
	client:settings({ { "color", "E", color = { 0.9, 0.3, 0.2 } } })
	local swatch = client:settingRow(1).ColorSwatch
	local function shown(r, g, b)
		for _, part in ipairs(swatch.children) do
			local c = part ~= swatch.Color and not part.role and part.painted
			if c and c[1] == r and c[2] == g and c[3] == b then return true end
		end
		return false
	end
	equal(swatch.Color.alpha, 0)
	equal(shown(0.9, 0.3, 0.2), true)
	swatch:SetColor({ 0.1, 0.2, 0.7 })
	equal(shown(0.1, 0.2, 0.7), true)
	clean(client)
end)

test("settings: keys, the one that waits, and headings that fold", function()
	local client, T = start()
	local function page(open, count)
		local keys = { { "Forward", "W" }, { "Back", "S", wait = 2 }, { "Jump" } }
		for i = #keys, count + 1, -1 do keys[i] = nil end
		client:settings({ { "keys", "Movement", open = open, keys = keys }, { "key", { "Target", "Tab" } } })
	end
	page(true, 2)
	local section = client:settingRow(1)
	local back = section.Controls[2]
	equal(back.Button2.SelectedHighlight:IsShown(), true)
	equal(back.Button2.SelectedHighlight.alpha, 1)
	equal(back.Button1:GetHighlightTexture().texture, nil, "the game's light is gone for good")
	hasColor(T, back.Label, "onNight")
	hasColor(T, client:settingRow(2).Label, "onNight")
	equal(glyph(section.Button, "keyboard_arrow_down") ~= nil, true)
	local count = #back.Button1.children
	-- More keys than before need new rows.
	page(true, 3)
	equal(shape(section.Controls[3].Button1, "nightRaised") ~= nil, true)
	equal(#back.Button1.children, count)
	section:EvaluateVisibility(false)
	equal(glyph(section.Button, "chevron_right") ~= nil, true)
	clean(client)
end)

test("settings: graphics with its two pages", function()
	local client, T = start()
	client:settings({ { "quality" } })
	local row = client:settingRow(1)
	equal(shape(row.BaseTab, "nightContainer"):IsShown(), true)
	for _, page in ipairs({ row.BaseQualityControls, row.RaidQualityControls }) do
		for _, line in ipairs(page.Controls) do hasColor(T, line.Text, "onNight") end
		equal(page.Controls[1].SliderWithSteppers.Slider.Thumb.alpha, 0)
	end
	equal(#lights(row.RaidQualityControls.Controls[1].Checkbox), 1)
	clean(client)
end)

test("settings: rows that another addon built, previews and red notes stay as they are", function()
	local client = start()
	client:settings({ { "foreign" }, { "preview" }, { "gone" } })
	equal(client:settingRow(1).picture.alpha ~= 0, true)
	equal(client:settingRow(2).Border.alpha ~= 0, true)
	near(client:settingRow(3).Text.painted[1], 1, 0.01); near(client:settingRow(3).Text.painted[2], 0.13, 0.01)
	clean(client)
end)

test("settings: switched off, the window stays the game's", function()
	local client = start({ ["settings.on"] = false })
	local window = client:settings({ { "check", "A" } })
	equal(window.Bg.TopSection.alpha ~= 0, true)
	equal(shape(window.CloseButton, "nightLine"), nil)
	equal(client:settingRow(1).Text.painted[2], 0.82)
	clean(client)
end)

test("settings: a box without a light of the game gets one of ours", function()
	local client, T = start()
	client:settings({ { "check", "A" } })
	local row = client:settingRow(1)
	equal(row.Checkbox:GetHighlightTexture(), nil, "as in SettingsCheckboxTemplate")
	equal(#lights(row.Checkbox), 1)
	near(lights(row.Checkbox)[1].alpha, T.Look.HOVER, 0.001)
	-- The light on the whole row.
	for _, owner in ipairs({ row.Tooltip, row.Checkbox }) do
		near(owner.HoverBackground.alpha, T.Look.HOVER, 0.001)
		hasColor(T, owner.HoverBackground, "onNight")
	end
	client:settings({ { "check", "B" } })
	equal(#lights(row.Checkbox), 1)
	clean(client)
end)

test("settings: a part that fails is reported and leaves the rest dressed", function()
	local client, T = start()
	client:settings({ { "check", "A", broken = true }, { "slider", "B", at = 0.5, says = "5" }, { "head", "C" } })
	equal(#client.errors, 1, "reported")
	local row = client:settingRow(1)
	hasColor(T, row.Text, "onNight")
	near(row.Tooltip.HoverBackground.alpha, T.Look.HOVER, 0.001)
	row:DisplayEnabled(false)
	hasColor(T, row.Text, "nightFaint", "its words still follow the game")
	equal(client:settingRow(2).SliderWithSteppers.Slider.Thumb.alpha, 0)
	hasColor(T, client:settingRow(3).Title, "nightPrimary")
	client:settings({ { "check", "A" }, { "check", "D" } })
	equal(#client.errors, 1, "not again with every filling")
	equal(#lights(client:settingRow(2).Checkbox), 1)
	-- Two controls in one row, and a row that fails before its controls.
	client:settings({ { "both", "E", broken = true }, { "quality", broken = true }, { "slider", "F", at = 0.5, says = "5" }, { "slider", "G", at = 0.5, says = "5" } })
	equal(#client.errors, 3)
	equal(client:settingRow(1).SliderWithSteppers.Slider.Thumb.alpha, 0, "beside the box")
	equal(client:settingRow(4).SliderWithSteppers.Slider.Thumb.alpha, 0)
end)

test("settings: a part of the window that is missing leaves the lists dressed", function()
	local client = Fake.new({})
	local T = client:loadAll()
	client.env.SettingsPanel.NineSlice.Text = nil
	client.env.SettingsPanel.Container.SettingsList.Header.Title = nil
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	client:settings({ { "check", "A" } })
	equal(#client.errors, 2)
	hasColor(T, client:settingRow(1).Text, "onNight")
	equal(shape(client:categoryRow(2), "nightContainer"):IsShown(), true)
end)

test("settings: menus leave room for the arrow and keep the picture of a language", function()
	local client, T = start()
	client:settings({ { "menu", "A", says = "Smart" }, { "language", "B", says = "" } })
	local plain, language = client:settingRow(1).Control, client:settingRow(2).Control
	near(plain.Dropdown:GetRight() - plain.Dropdown.Text:GetRight(), 24, 0.01)
	equal(plain.Dropdown.Background.alpha, 0)
	hasColor(T, plain.Label, "onNight")
	equal(language.Dropdown.Background.alpha, 0)
	equal(language.Dropdown.Language.alpha ~= 0, true)
	clean(client)
end)

test("settings: small words beside a box, and the white of the slider's words", function()
	local client, T = start()
	client:settings({ { "note", "A" }, { "slider", "B", at = 0.5, says = "5" } })
	hasColor(T, client:settingRow(1).SubTextContainer.SubText, "onNightVariant")
	local steps = client:settingRow(2).SliderWithSteppers
	-- The game tints the words, and a tint would lie on our color. The last one has to be white.
	local text, last = steps.RightText, nil
	local set = text.SetVertexColor
	text.SetVertexColor = function(self, r, g, b, a) last = r + g + b; return set(self, r, g, b, a) end
	steps:SetEnabled(false)
	equal(last, 3)
	steps:SetEnabled(true)
	equal(last, 3)
	hasColor(T, text, "onNightVariant")
end)

test("settings: the words at the lower edge lose white and gold, but stay red", function()
	local client, T, env = start()
	local text = env.SettingsPanel.OutputText
	hasColor(T, text, "onNight")
	client = Fake.new({})
	T = client:loadAll()
	text = client.env.SettingsPanel.OutputText
	text:SetTextColor(1, 0.13, 0.13)
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	near(text.painted[2], 0.13, 0.01)
	recolor(T)
	near(text.painted[2], 0.13, 0.01)
end)

test("settings: a key of its own kind is dressed once and moves from row to row", function()
	local client = start()
	local own = client.bindButton(client.env.SettingsPanel)
	client:settings({ { "key", { "Push to Talk", custom = own } }, { "key", { "Jump", "Space" } } })
	equal(shape(own, "nightRaised") ~= nil, true)
	equal(own:GetHighlightTexture().texture, nil)
	hasColor(client.ns, own.selectedHighlight, "nightPrimary")
	local count = #own.children
	client:settings({ { "key", { "Jump", "Space" } }, { "key", { "Push to Talk", custom = own } } })
	equal(#own.children, count)
	equal(client.errors[1], nil)
end)

test("settings: the key to speak and the test of the microphone", function()
	local client, T = start()
	client:settings({ { "talk", "Push to Talk Key" }, { "microphone", "Test Microphone" } })
	local key, row = client:settingRow(1).PushToTalkKeybindButton, client:settingRow(2)
	equal(shape(key, "nightRaised") ~= nil, true)
	hasColor(T, key.selectedHighlight, "nightPrimary")
	equal(shape(row.ToggleTest, "nightLine") ~= nil, true)
	equal(row.ToggleTest.Texture.alpha, 1, "the game changes this picture")
	hasColor(T, row.ToggleTest.Texture, "nightPrimary")
	equal(shape(row.VUMeter, "nightRaised") ~= nil, true)
	equal(row.VUMeter.Status.children[1].painted[2], 1, "green stays green")
	clean(client)
end)

test("settings: the help button beside the title", function()
	local client, _, env = start()
	client:settings({})
	local help = env.SettingsPanel.Container.SettingsList.Header.TutorialButton
	equal(help.I.alpha, 0); equal(help.Ring.alpha, 0)
	equal(glyph(help, "help") ~= nil, true)
	equal(help:IsShown(), false, "the game says when it shows")
	clean(client)
end)
