--[[-----------------------------------------------------------------------------
	The game's own settings: window, categories, tabs, search, and rows with a box, slider,
	menu, button, color or keys.
	What is changed here ends in protected settings and keys, so only pictures, fonts and colors
	change. No setting is read or written, and none of the window's functions are called.
	The game hands its rows out again and again. Each is dressed once, and colored after the game
	filled it. Rows are known by the parts of the game's templates, so what another addon built
	itself keeps its look, and so does a whole page of its own.
	Blizzard_Settings_Shared: Blizzard_SettingsPanel.xml, Blizzard_CategoryList.xml,
	Blizzard_SettingControls.xml, Blizzard_Keybindings.lua. Blizzard_SettingsDefinitions_Frame:
	Keybindings.lua. Blizzard_SettingsDefinitions_Shared: Graphics.xml, Audio.xml.
	One part that fails is reported, and the others still get their look.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, Controls = T.HUD, T.Look, T.Media, T.Theme, T.Controls
local ipairs, type, abs, hooksecurefunc, CreateFrame = ipairs, type, math.abs, hooksecurefunc, CreateFrame

-- In the units of the window. KEY: the words on a key. GAP: left and right of a key, so two of them
-- stand 4 apart. ROW: the corners of the light on a row.
local SEARCH, WORDS, KEY, GAP, ROW = 22, 12, 12, 2, 4

-- Rows of other addons can hold anything under the names the game uses.
local function is(part, kind)
	return type(part) == "table" and part.IsObjectType and part:IsObjectType(kind) and part or nil
end

local dressed = {}

local function isNew(frame)
	local new = not dressed[frame]
	dressed[frame] = true
	return new
end

-- ---------------------------------------------------------------------------
-- Categories
-- ---------------------------------------------------------------------------

local pills, signs = {}, {}

local function colorCategory(row)
	local picture = row.Texture
	local open = picture:IsShown() and Look.Shows(picture, "Options_List_Active")
	pills[row]:SetShown(open)
	Look.Words(row.Label, open and "onNight" or "onNightVariant", open)
end

local function turnCategory(row, open)
	Look.SetIcon(signs[row], open and "keyboard_arrow_down" or "chevron_right")
end

local function firstCategory(row)
	if row.UpdateStateInternal then
		row.Texture:SetAlpha(0)
		pills[row] = Look.Shape(row, "nightContainer", row:GetHeight() / 2)
		Look.Light(row, row:GetHeight() / 2)
		signs[row] = Look.IconButton(row.Toggle, "chevron_right", 18)
		hooksecurefunc(row, "UpdateStateInternal", colorCategory)
		hooksecurefunc(row, "SetExpanded", turnCategory)
	elseif is(row.Background, "Texture") and is(row.Label, "FontString") then
		row.Background:SetAlpha(0)
	end
end

local function eachCategory(row, initializer)
	if pills[row] then
		colorCategory(row)
		-- The game filled the row before the hook above was there.
		turnCategory(row, initializer.data.category.expanded)
	elseif is(row.Label, "FontString") then
		Look.Words(row.Label, "nightPrimary", true)
	end
end

-- ---------------------------------------------------------------------------
-- Keys
-- ---------------------------------------------------------------------------

local function dressKey(button, chosen)
	-- The game makes this light visible again whenever a key is chosen or left, so it goes for good.
	button:GetHighlightTexture():SetTexture(nil)
	-- The two keys of a row touch each other.
	local spot = CreateFrame("Frame", nil, button)
	spot:SetPoint("TOPLEFT", GAP, 0)
	spot:SetPoint("BOTTOMRIGHT", -GAP, 0)
	Look.Button(button, "nightRaised", "onNight", KEY, spot)
	-- The key that waits for the player gets a ring.
	local radius = button:GetHeight() / 2
	Look.Reuse(chosen, "nightPrimary", radius, spot)
	Media.Ring(chosen, radius, 2)
end

local function dressKeys(row)
	if isNew(row) then
		T.SafeCall(dressKey, row.Button1, row.Button1.SelectedHighlight)
		T.SafeCall(dressKey, row.Button2, row.Button2.SelectedHighlight)
		if is(row.Highlight, "Texture") then
			Look.Relight(row.Highlight, ROW, row)
		end
	end
	Look.Words(row.Label, "onNight")
	-- Push to talk and the like bring a button of their own, which moves from row to row.
	local own = is(row.CustomButton, "Button")
	if own and isNew(own) then
		T.SafeCall(dressKey, own, own.selectedHighlight)
	end
end

local function refreshSection(section)
	Look.Fold(section.Button, Look.Shows(section.Button.Right, "Options_ListExpand_Right_Expanded"))
	for _, row in ipairs(section.Controls) do
		if is(row.Button1, "Button") and is(row.Button2, "Button") then
			T.SafeCall(dressKeys, row)
		elseif is(row.text, "FontString") then
			Look.Words(row.text, "onNightVariant")
		end
	end
end

-- ---------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------

local function colorRow(row, on)
	Look.Words(row.Text, on and "onNight" or "nightFaint")
end

local function hasRole(r, g, b, role)
	local or_, og, ob = Theme.Color(role)
	return abs(r - or_) < 0.02 and abs(g - og) < 0.02 and abs(b - ob) < 0.02
end

-- Filling a row gives its words the color of the game's font. Most rows then say whether they can be
-- used, and colorRow has answered. The others still have the game's gold, or gray out of use.
local function colorFilled(row)
	local r, g, b = row.Text:GetTextColor()
	if not hasRole(r, g, b, "onNight") and not hasRole(r, g, b, "nightFaint") then
		colorRow(row, not (r < 0.6 and abs(r - g) < 0.02))
	end
end

local function dressMenu(control)
	local menu = control.Dropdown
	-- The menu of languages shows the name of the language as a picture.
	Look.StepMenu(control, is(menu.Language, "Texture"))
	-- The one place that is changed here. The game's arrow stands below the words, ours at their right
	-- end, where long words ran under it. The game sets this point only once, in its XML.
	menu.Text:SetPoint("RIGHT", -24, 0)
	if is(control.Label, "FontString") then
		Look.Words(control.Label, "onNight")
	end
end

local function light(owner, row)
	if owner and is(owner.HoverBackground, "Texture") then
		Look.Relight(owner.HoverBackground, ROW, row)
	end
end

local function dressControls(row)
	local box, steps, control, swatch = is(row.Checkbox, "CheckButton"), row.SliderWithSteppers, row.Control, is(row.ColorSwatch, "Button")
	if box then
		T.SafeCall(light, box, row)
		T.SafeCall(Look.Tick, box)
	end
	if type(steps) == "table" and steps.Slider then
		T.SafeCall(Look.Steps, steps)
	end
	if type(control) == "table" and control.Dropdown and control.IncrementButton then
		T.SafeCall(dressMenu, control)
	end
	if swatch then
		T.SafeCall(Look.Swatch, swatch)
	end
	if is(row.Button, "Button") then
		T.SafeCall(T.Talk.Side, row.Button)
	end
end

-- Sound: the button that tries the microphone, with the bar that shows how loud it is. The game
-- changes the picture on the button, and the bar is green while it hears someone, so both stay.
local function dressMicrophone(row)
	local button, meter = row.ToggleTest, row.VUMeter
	T.Talk.Side(button)
	button.Texture:SetAlpha(1)
	Look.Sign(button.Texture)
	Look.Hide(meter)
	Look.Shape(meter, "nightRaised", ROW)
end

-- Graphics: two pages of rows under tabs, for the world and for raids.
local function dressQuality(row)
	for _, region in ipairs({ row:GetRegions() }) do
		if region:IsObjectType("FontString") then
			Look.Words(region, "nightPrimary", true)
		end
	end
	Look.Hide(row.NineSlice)
	-- Only a line, because the menus on it have the color of our panels. It keeps inside the row and
	-- below its tabs, where the game's frame reaches past the row on three sides.
	local spot = CreateFrame("Frame", nil, row.NineSlice)
	spot:SetPoint("TOPLEFT", 12, -14)
	spot:SetPoint("BOTTOMRIGHT", 0, 12)
	local line = Look.Shape(row.NineSlice, "nightLine", T.Character.PANEL)
	Media.Ring(line, T.Character.PANEL, 1)
	line:SetAllPoints(spot)
	T.SafeCall(Look.Tab, row.BaseTab)
	T.SafeCall(Look.Tab, row.RaidTab)
	for _, page in ipairs({ row.BaseQualityControls, row.RaidQualityControls }) do
		for _, line in ipairs(page.Controls) do
			dressControls(line)
			if is(line.Text, "FontString") then
				Look.Words(line.Text, "onNight")
			end
		end
	end
end

local function isSection(row)
	return row.EvaluateVisibility and type(row.Controls) == "table" and is(row.Button, "Button") and is(row.Button.Right, "Texture") and row.Button.Text
end

local function isElement(row)
	return row.DisplayEnabled and is(row.Text, "FontString")
end

local function firstRow(row)
	if isSection(row) then
		hooksecurefunc(row, "EvaluateVisibility", refreshSection)
	elseif is(row.BaseTab, "Button") and row.BaseQualityControls then
		dressQuality(row)
	elseif isElement(row) then
		hooksecurefunc(row, "DisplayEnabled", colorRow)
		T.SafeCall(light, row.Tooltip, row)
		dressControls(row)
		-- Sound: the key to speak.
		local key = is(row.PushToTalkKeybindButton, "Button")
		if key then
			T.SafeCall(dressKey, key, key.selectedHighlight)
		end
		if is(row.ToggleTest, "Button") and is(row.VUMeter, "Frame") then
			T.SafeCall(dressMicrophone, row)
		end
	elseif is(row.MouseoverOverlay, "Texture") then
		Look.Relight(row.MouseoverOverlay, ROW, row)
	end
end

local function eachRow(row)
	if isSection(row) then
		refreshSection(row)
	elseif is(row.Button1, "Button") and is(row.Button2, "Button") and is(row.Label, "FontString") then
		dressKeys(row)
	elseif isElement(row) then
		colorFilled(row)
		local note = row.SubTextContainer
		if type(note) == "table" and is(note.SubText, "FontString") then
			Look.Words(note.SubText, "onNightVariant")
		end
	elseif is(row.Title, "FontString") then
		Look.Words(row.Title, "nightPrimary", true)
	end
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function dressFrame(window)
	Look.Hide(window)
	Look.Hide(window.Bg)
	Look.Hide(window.NineSlice)
	Look.Card(window, T.Character.RADIUS, window.Bg)
	Look.Words(window.NineSlice.Text, "onNight", true)
	Look.IconButton(window.ClosePanelButton, "close", 16)
	Look.Tab(window.GameTab)
	Look.Tab(window.AddOnsTab)
	Look.Search(window.SearchBox, SEARCH, WORDS)
	-- The game says in it what went wrong with a key, sometimes in red.
	Look.Face(window.OutputText)
	Look.Calm(window.OutputText)
	T.Talk.Side(window.CloseButton)
	T.Talk.Main(window.ApplyButton)
end

local function dressCategories(list)
	Look.Rows(list, firstCategory, eachCategory)
	local line = Controls.Line(list, "nightLine")
	line:SetWidth(1)
	-- Between the scroll bar of the list and the page.
	line:SetPoint("TOPRIGHT", 13, 0)
	line:SetPoint("BOTTOMRIGHT", 13, 0)
end

local function dressHeader(header)
	Look.Hide(header)
	Look.Words(header.Title, "onNight", true)
	T.Talk.Side(header.DefaultsButton)
	-- Only for a category that brings an introduction.
	Look.Help(header.TutorialButton)
end

HUD.Part(function()
	if T.Settings.Get("settings.on") then
		local page = SettingsPanel.Container.SettingsList
		T.SafeCall(dressFrame, SettingsPanel)
		T.SafeCall(dressCategories, SettingsPanel.CategoryList)
		T.SafeCall(dressHeader, page.Header)
		T.SafeCall(Look.Rows, page, firstRow, eachRow)
	end
end)
