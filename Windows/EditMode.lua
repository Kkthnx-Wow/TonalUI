--[[-----------------------------------------------------------------------------
	The game's Edit Mode: its window, the settings of the selected part, its questions and the
	boxes over the parts.
	What the game saves here runs protected, so only pictures, fonts and colors change. Its
	windows measure their children and their pictures (LayoutFrame.lua), so nothing of ours hangs
	on them: the card hangs on their Border, which they leave out, the rest on buttons and sliders.
	Layouts, settings and places are never read or written, and none of its functions are called.
	Blizzard_EditMode/Shared: EditModeManager.xml, EditModeDialogs.xml, EditModeTemplates.xml,
	EditModeSystemTemplates.xml.
	Dialog.kt and DialogTokens.kt in Compose Material3 1.3.2: corners of 28, level 3.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Size, Theme, Controls = T.HUD, T.Look, T.Media, T.Size, T.Theme, T.Controls
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, CreateFrame

-- RADIUS, TITLE and WORDS of the questions, as in Popups and Dialogs.
local RADIUS, TITLE, WORDS = 28, 14, 13

-- ---------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------

-- The game gives the words of a row their font again, in white or gray.
local function colorRow(row)
	Look.Words(row.Label, (not row.Button or row.Button:IsEnabled()) and "onNight" or "nightFaint")
end

local function dressCheck(row)
	Look.Tick(row.Button, row.Label)
	colorRow(row)
	if row.UpdateDisplay then
		hooksecurefunc(row, "UpdateDisplay", colorRow)
	end
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function dressAccount(account)
	local box = account.SettingsContainer
	Look.Hide(box.BorderArt)
	-- The game draws what scrolls at the level of the box, not at its own, so our panel goes below that.
	box.BorderArt:SetFrameLevel(box:GetFrameLevel() - 1)
	-- The game's frame reaches 15 past the list, under the boxes above it and the words below.
	local spot = CreateFrame("Frame", nil, box.BorderArt)
	spot:SetPoint("TOPLEFT", 8, -8)
	spot:SetPoint("BOTTOMRIGHT", -8, 13)
	Look.Shape(box.BorderArt, "nightRaised", T.Character.PANEL):SetAllPoints(spot)
	Look.ScrollBar(box.ScrollBar)
	local advanced = box.ScrollChild.AdvancedOptionsContainer
	for _, key in ipairs({ "FramesTitle", "CombatTitle", "MiscTitle" }) do
		Look.Words(advanced[key].Title, "nightPrimary", true)
	end
	for _, row in pairs(account.settingsCheckButtons) do
		T.SafeCall(dressCheck, row)
	end
	-- The edge of the panel above already divides, and a line of ours would be measured.
	account.Expander.Divider:SetAlpha(0)
	Look.Words(account.Expander.Label, "onNightVariant", true)
end

local function dressManager(window)
	Look.Hide(window.Border)
	Look.Card(window, T.Character.RADIUS, window.Border)
	Look.Words(window.Title, "onNight", true)
	Look.Words(window.LayoutLabel, "onNightVariant")
	Look.IconButton(window.CloseButton, "close", 16)
	T.SafeCall(Look.Help, window.Tutorial)
	T.SafeCall(Look.Dropdown, window.LayoutDropdown)
	for _, key in ipairs({ "ShowGridCheckButton", "EnableSnapCheckButton", "EnableAdvancedOptionsCheckButton" }) do
		T.SafeCall(dressCheck, window[key])
	end
	T.SafeCall(Look.Steps, window.GridSpacingSlider.Slider)
	T.SafeCall(dressAccount, window.AccountSettings)
	T.Talk.Main(window.SaveChangesButton)
	T.Talk.Side(window.RevertAllChangesButton)
end

-- ---------------------------------------------------------------------------
-- The settings of one part
-- ---------------------------------------------------------------------------

local dressed = {}

local function dressRow(row)
	if row.Dropdown then
		Look.Dropdown(row.Dropdown)
	elseif row.Slider then
		Look.Steps(row.Slider)
	elseif row.Button then
		dressCheck(row)
	end
end

-- The game takes its rows from a pool and fills them before it calls this.
local function dressSettings(dialog)
	for _, row in ipairs({ dialog.Settings:GetChildren() }) do
		if row.Label then
			if not dressed[row] then
				dressed[row] = true
				T.SafeCall(dressRow, row)
			end
			colorRow(row)
		end
	end
end

local lines = {}

local function dressExtras(dialog)
	local buttons = dialog.Buttons
	for _, button in ipairs({ buttons:GetChildren() }) do
		if not dressed[button] and button:IsObjectType("Button") then
			dressed[button] = true
			T.Talk.Side(button)
		end
	end
	lines[dialog]:SetShown(buttons.Divider:IsShown())
end

local function dressDialog(dialog)
	Look.Hide(dialog.Border)
	Look.Card(dialog, T.Character.RADIUS, dialog.Border)
	Look.Words(dialog.Title, "onNight", true)
	Look.IconButton(dialog.CloseButton, "close", 16)
	-- The buttons are measured with their pictures, so the line hangs on the first of them.
	local divider = dialog.Buttons.Divider
	divider:SetAlpha(0)
	local line = Controls.Line(dialog.Buttons.RevertChangesButton, "nightLine")
	line:SetHeight(1)
	line:SetPoint("LEFT", divider)
	line:SetPoint("RIGHT", divider)
	lines[dialog] = line
	hooksecurefunc(dialog, "UpdateSettings", dressSettings)
	hooksecurefunc(dialog, "UpdateExtraButtons", dressExtras)
	dressSettings(dialog)
	dressExtras(dialog)
end

-- ---------------------------------------------------------------------------
-- Its questions
-- ---------------------------------------------------------------------------

local function dressQuestion(dialog)
	Look.Hide(dialog.Border)
	Look.Card(dialog, RADIUS, dialog.Border)
	Look.Words(dialog.Title, "onNight", true, TITLE)
	for _, key in ipairs({ "AcceptButton", "SaveAndProceedButton", "ProceedButton", "CancelButton" }) do
		if dialog[key] then
			Look.Button(dialog[key], "nightRaised", "nightPrimary", WORDS)
		end
	end
	if dialog.LayoutNameEditBox then
		-- The game's box is 32 high, but its picture only 20.
		Look.Field(dialog.LayoutNameEditBox, 6, 0, -5)
		dressCheck(dialog.CharacterSpecificLayoutCheckButton)
	end
end

local function dressImport(dialog)
	dressQuestion(dialog)
	Look.Words(dialog.EditBoxLabel, "onNightVariant")
	Look.Words(dialog.NameEditBoxLabel, "onNightVariant")
	local box, text = dialog.ImportBox, dialog.ImportBox.EditBox
	Look.Hide(box)
	-- As far around as the game's edge.
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", -5, 5)
	spot:SetPoint("BOTTOMRIGHT", 5, -5)
	Look.Shape(box, "nightRaised", 4):SetAllPoints(spot)
	-- On the box, because what lies on the text is cut off at the edge of the box.
	local ring = Look.Shape(box, "nightPrimary", 4, "BORDER")
	Media.Ring(ring, 4, 2)
	ring:SetAllPoints(spot)
	-- HasFocus() can answer with a secret value (seen in the game 2026-12-24), so the two events tell.
	local focus = text:HasFocus()
	ring:SetShown(not issecretvalue(focus) and focus)
	text:HookScript("OnEditFocusGained", function()
		ring:Show()
	end)
	text:HookScript("OnEditFocusLost", function()
		ring:Hide()
	end)
	Look.Words(text, "onNight")
	Look.Words(text.Instructions, "onNightVariant")
	Look.Words(box.CharCount, "onNightVariant")
	if box.ScrollBar.Track then
		Look.ScrollBar(box.ScrollBar)
	end
end

-- The window that sorts cooldowns asks with dialogs from the same templates (Cooldowns.lua).
T.Layouts = { Question = dressQuestion, Import = dressImport }

-- ---------------------------------------------------------------------------
-- The boxes over the parts
-- ---------------------------------------------------------------------------

-- NineSliceUtil.ApplyLayout makes these when it first needs them.
local PIECES = { "TopRightCorner", "TopLeftCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center" }
local LABELS = { "Label", "HorizontalLabel", "VerticalLabel" }
-- Material has no token for a box over a playing world, so how strong the fill is, is ours: the dark
-- container keeps the name readable on snow and lets the part below show. In dp: the lines and corners.
local FILL, FILL_SELECTED, THIN, THICK, CORNER = 0.4, 0.7, 1, 2, 4
local boxes = {}

local function hidePieces(frame)
	for _, key in ipairs(PIECES) do
		if frame[key] then
			frame[key]:SetAlpha(0)
		end
	end
end

-- Only the color: the game tries fonts until the name fits, and its shadow helps on the world.
local function paintName(label)
	label:SetTextColor(Theme.Color("onNight"))
end

local function colorNames(selection)
	for _, key in ipairs(LABELS) do
		if selection[key] then
			paintName(selection[key])
		end
	end
end

local function paintBox(selection)
	local box = boxes[selection]
	hidePieces(selection)
	box.fill:SetAlpha(selection.isSelected and FILL_SELECTED or FILL)
	-- Each part has a scale of its own, but a line is as thick on all of them.
	local pixel = Size.Root:GetEffectiveScale() / selection:GetEffectiveScale()
	Media.Round(box.fill, T.dp(CORNER) * pixel)
	Media.Ring(box.ring, T.dp(CORNER) * pixel, T.dp(selection.isSelected and THICK or THIN) * pixel)
	colorNames(selection)
end

-- The settings of a part can give it another scale, and its line another thickness with it.
local function repaint(part)
	if part.Selection:IsShown() then
		paintBox(part.Selection)
	end
end

local function dressSelection(selection)
	if boxes[selection] then
		return
	end
	boxes[selection] = {
		fill = Look.Shape(selection, "nightContainer", CORNER, "BACKGROUND"),
		ring = Look.Shape(selection, "nightPrimary", CORNER, "BORDER"),
	}
	local over = selection.MouseOverHighlight
	if over then
		hidePieces(over)
		-- The game shows this frame faintly, so the light on it is stronger to end up the same.
		Look.Shape(over, "onNight", CORNER):SetAlpha(Look.HOVER / over:GetAlpha())
	end
	for _, key in ipairs(LABELS) do
		if selection[key] then
			Theme.Bind(selection[key], paintName)
		end
	end
	hooksecurefunc(selection, "ShowHighlighted", paintBox)
	hooksecurefunc(selection, "ShowSelected", paintBox)
	hooksecurefunc(selection, "UpdateLabelVisibility", colorNames)
	paintBox(selection)
end

local function dressPart(_, part)
	local selection = part.Selection
	if selection and not boxes[selection] then
		T.SafeCall(dressSelection, selection)
		if part.UpdateSystemSetting then
			hooksecurefunc(part, "UpdateSystemSetting", repaint)
		end
	end
end

local function dressParts(window)
	for _, part in ipairs(window.registeredSystemFrames) do
		dressPart(window, part)
	end
end

-- The game and other addons can add parts at any time, also while the window is open.
local function dressLater(window, part)
	if window:IsShown() then
		dressPart(window, part)
	end
end

HUD.Part(function()
	if not T.Settings.Get("editmode.on") then
		return
	end
	T.SafeCall(dressManager, EditModeManagerFrame)
	T.SafeCall(dressDialog, EditModeSystemSettingsDialog)
	T.SafeCall(dressQuestion, EditModeLayoutDialog)
	T.SafeCall(dressQuestion, EditModeUnsavedChangesDialog)
	T.SafeCall(dressImport, EditModeImportLayoutDialog)
	EditModeManagerFrame:HookScript("OnShow", dressParts)
	hooksecurefunc(EditModeManagerFrame, "RegisterSystemFrame", dressLater)
	if EditModeManagerFrame:IsShown() then
		dressParts(EditModeManagerFrame)
	end
end)
