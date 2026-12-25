--[[-----------------------------------------------------------------------------
	The game's tools: macros with the window that picks their icon, the list of addons, the
	clock with its alarm, the stopwatch and the window that picks a color.
	Only looks change. Saving a macro, loading an addon and the alarm stay the game's own work,
	and the wheel and the bars of the color window are data, so they keep their colors.
	Tokens of Compose Material3 1.3.2: dialogs 28, fields 4, everything to press round.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame

-- What the guild bank and the sets of armor share with the macros.
local Tools = {}
T.Tools = Tools

-- In the units of the windows. ICON: the corners of the game's pictures. RING: a chosen line.
local DIALOG, FIELD, ICON, WORDS, RING = 28, 4, 5, 12, 2
-- Between two buttons, and under the buttons below a panel.
local GAP, FOOT = 8, 3
-- Where the words of a window without a portrait begin.
local EDGE = 16

local function place(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

-- The words that lie on a frame itself.
local function wordsOf(frame, role, medium, size)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("FontString") then
			Look.Words(region, role, medium, size)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Macros
-- ---------------------------------------------------------------------------

local function paintTile(tile)
	tile:SetVertexColor(Theme.Color("nightLine"))
end

-- A picture to choose.
function Tools.Pick(button)
	Look.Hide(button, button.Icon)
	Look.Picture(button.Icon, button)
	Look.Light(button, ICON)
	if button.SelectedTexture then
		Look.Reuse(button.SelectedTexture, "nightPrimary", ICON, button)
		T.Bars.Ring(button.SelectedTexture, button:GetWidth(), RING)
	end
	-- The name lies on the picture, so it keeps its outline.
	if button.Name then
		Media.Font(button.Name, Media.Medium, 10, "OUTLINE")
	end
end

-- The tile shows where a macro can still be made.
local function dressPick(button)
	Tools.Pick(button)
	local tile = button:CreateTexture(nil, "BACKGROUND", nil, -1)
	tile:SetAllPoints(button)
	tile:SetTexture(Media.IconShape)
	Theme.Bind(tile, paintTile)
end

-- The game makes such a list when it shows for the first time.
-- pick: what dresses one of its buttons.
local function dressPicks(selector, pick)
	local ready
	local function dress()
		if not ready then
			ready = true
			Look.List(selector.ScrollBox, pick or dressPick)
		end
	end
	Look.ScrollBar(selector.ScrollBar)
	selector:HookScript("OnShow", dress)
	if selector:IsVisible() then
		dress()
	end
end

-- A window that names something and picks its icon: macros, sets of armor, tabs of the guild bank.
-- Words, field and icons begin on one line, and the buttons end on one, away from the round corner.
-- pick: as above.
function Tools.Naming(popup, pick)
	local box, area = popup.BorderBox, popup.BorderBox.SelectedIconArea
	popup.BG:SetAlpha(0)
	Look.Hide(box)
	Look.Card(popup, DIALOG)
	Look.Words(box.EditBoxHeaderText, "onNightVariant")
	Look.Words(box.IconSelectionText, "onNightVariant")
	place(box.EditBoxHeaderText, "TOPLEFT", 26, -16)
	place(box.IconSelectionText, "TOPLEFT", 26, -79)
	place(box.IconSelectorEditBox, "TOPLEFT", 34, -38)
	Look.Field(box.IconSelectorEditBox, 8, 8)
	Look.Dropdown(box.IconTypeDropdown)
	place(box.IconTypeDropdown, "TOPRIGHT", -24, -68)
	T.Talk.Main(box.OkayButton)
	T.Talk.Side(box.CancelButton)
	place(box.CancelButton, "BOTTOMRIGHT", -24, 13)
	place(box.OkayButton, "RIGHT", box.CancelButton, "LEFT", -GAP, 0)
	place(area, "TOPRIGHT", -19.5, -14)
	Look.Hide(area.SelectedIconButton, area.SelectedIconButton.Icon)
	Look.Picture(area.SelectedIconButton.Icon, area.SelectedIconButton)
	Look.Light(area.SelectedIconButton, ICON)
	Look.Words(area.SelectedIconText.SelectedIconHeader, "onNightVariant")
	dressPicks(popup.IconSelector, pick)
end

local function dressNaming()
	local popup = _G.MacroPopupFrame
	-- The game reads this point to know how wide both windows are, so it is only moved.
	popup:SetPoint("TOPLEFT", _G.MacroFrame, "TOPRIGHT", GAP, 0)
	Tools.Naming(popup)
end

local function dressMacros()
	local window, C, Talk = _G.MacroFrame, T.Character, T.Talk
	local text = _G.MacroFrameText
	-- Its picture is missing in this client (seen 2026-12-21), so it has no place here.
	Talk.Window(window, Talk.ABOVE)
	-- The title is a text of the window without a name.
	for _, region in ipairs({ window:GetRegions() }) do
		if region:IsObjectType("FontString") and region:GetText() == _G.CREATE_MACROS then
			Look.Words(region, "onNight", true, C.TITLE)
			place(region, "LEFT", window, "TOPLEFT", EDGE, Talk.ABOVE)
		end
	end
	Talk.Tabs(window, { _G.MacroFrameTab1, _G.MacroFrameTab2 })
	place(_G.MacroFrameTab1, "TOPLEFT", window, "TOPLEFT", C.EDGE, -27)
	Talk.Panel(window, C.EDGE, -60, -C.EDGE, window:GetHeight() - 216)
	-- Its first picture stands 5 inside it, above the picture and the words below.
	place(window.MacroSelector, "TOPLEFT", window, "TOPLEFT", EDGE - 5, -65)
	dressPicks(window.MacroSelector)

	dressPick(window.SelectedMacroButton)
	place(window.SelectedMacroButton, "TOPLEFT", window, "TOPLEFT", EDGE, -226)
	local name = _G.MacroFrameSelectedMacroName
	Look.Words(name, "onNight", true, 14)
	place(name, "TOPLEFT", window, "TOPLEFT", 60, -225)
	name:SetWidth(178)
	name:SetWordWrap(false)
	local edit, save, cancel = _G.MacroEditButton, _G.MacroSaveButton, _G.MacroCancelButton
	Talk.Side(edit)
	Talk.Main(save)
	Talk.Side(cancel)
	place(edit, "TOPLEFT", window, "TOPLEFT", 60, -244)
	place(save, "TOPRIGHT", window, "TOPRIGHT", -C.EDGE, -220)
	place(cancel, "TOPRIGHT", window, "TOPRIGHT", -C.EDGE, -244)

	-- The words scroll inside, so the ring of the field is drawn on its ground.
	local label, ground, limit = _G.MacroFrameEnterMacroText, _G.MacroFrameTextBackground, _G.MacroFrameCharLimitText
	Look.Words(label, "onNightVariant")
	place(label, "TOPLEFT", window, "TOPLEFT", EDGE, -273)
	Look.Hide(ground)
	if ground.NineSlice then
		ground.NineSlice:SetAlpha(0)
	end
	ground:SetSize(322, 108)
	place(ground, "TOPLEFT", window, "TOPLEFT", C.EDGE, -288)
	Look.Shape(ground, "nightRaised", FIELD)
	local ring = Look.Shape(ground, "nightPrimary", FIELD, "BORDER")
	Media.Ring(ring, FIELD, RING)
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
	Look.ScrollBar(_G.MacroFrameScrollFrame.ScrollBar)
	Look.Words(limit, "onNightVariant")
	place(limit, "TOPRIGHT", window, "TOPRIGHT", -EDGE, -273)

	local delete, new, exit = _G.MacroDeleteButton, _G.MacroNewButton, _G.MacroExitButton
	Talk.Side(delete)
	Talk.Main(new)
	Talk.Side(exit)
	place(delete, "BOTTOMLEFT", window, "BOTTOMLEFT", C.EDGE, FOOT)
	place(exit, "BOTTOMRIGHT", window, "BOTTOMRIGHT", -C.EDGE, FOOT)
	place(new, "RIGHT", exit, "LEFT", -GAP, 0)
end

-- ---------------------------------------------------------------------------
-- Addons
-- ---------------------------------------------------------------------------

-- The arrow of a group -> ours.
local arrows = {}

local function refreshArrow(arrow)
	local node = arrow.treeNode
	Look.SetIcon(arrows[arrow], node and node:IsCollapsed() and "chevron_right" or "keyboard_arrow_down")
end

local function dressAddon(row)
	if row.CollapseExpand then
		local arrow = row.CollapseExpand
		Look.Hide(arrow)
		arrows[arrow] = Look.Glyph(arrow, "keyboard_arrow_down", 18, "nightPrimary")
		arrows[arrow]:SetPoint("CENTER")
		hooksecurefunc(arrow, "UpdateState", refreshArrow)
		Look.Words(row.Title, "nightPrimary", true)
	else
		Look.Check(row.Enabled)
		Look.Relight(row.Enabled:GetHighlightTexture(), row.Enabled:GetWidth() / 2, row.Enabled)
		Look.Words(row.Status, "onNightVariant")
		Look.Words(row.Reload, "nightDanger")
		row.Reload:SetJustifyH("RIGHT")
		-- As high as the row, or it would reach into the next ones.
		row.LoadAddonButton:SetHeight(row:GetHeight())
		place(row.LoadAddonButton, "RIGHT")
		Look.Button(row.LoadAddonButton, "nightLine", "onNight", 10)
	end
	if row.HighlightTexture then
		Look.Relight(row.HighlightTexture, FIELD, row)
	end
end

-- The game tells with the color of the name whether an addon loads: gold for yes, red for one
-- that is on and cannot, gray for one that is off. Half a tick means only some characters.
local function refreshAddon(row)
	if row.CollapseExpand then
		refreshArrow(row.CollapseExpand)
		return
	end
	local r, g = row.Title:GetTextColor()
	local role = r < 0.7 and "onNightVariant" or g < 0.4 and "nightDanger" or "onNight"
	Look.Words(row.Title, role)
	local tick = row.Enabled:GetCheckedTexture()
	tick:SetVertexColor(Theme.Color("nightPrimary"))
	tick:SetAlpha(tick:IsDesaturated() and 0.5 or 1)
end

local function dressAddons()
	local window, C, Talk = _G.AddonList, T.Character, T.Talk
	Talk.Window(window, -17)
	local title = window.TitleContainer.TitleText
	title:SetPoint("LEFT", window, "TOPLEFT", EDGE, -17)

	Look.Dropdown(window.Dropdown)
	place(window.Dropdown, "LEFT", window, "TOPLEFT", C.EDGE, -46)
	Look.Check(window.ForceLoad)
	Look.Relight(window.ForceLoad:GetHighlightTexture(), 12, window.ForceLoad)
	for _, region in ipairs({ window.ForceLoad:GetRegions() }) do
		if region:IsObjectType("FontString") then
			Look.Words(region, "onNightVariant")
			place(region, "LEFT", window.ForceLoad, "RIGHT", -2, 0)
		end
	end
	place(window.ForceLoad, "LEFT", window, "TOPLEFT", 164, -46)
	window.SearchBox:SetHeight(24)
	place(window.SearchBox, "RIGHT", window, "TOPRIGHT", -C.EDGE, -46)
	Look.Search(window.SearchBox, 24, WORDS)

	local speed = window.Performance
	Look.Words(speed.Header, "onNight", true)
	for _, key in ipairs({ "Current", "Average", "Peak" }) do
		Look.Words(speed[key], "onNightVariant")
	end
	speed.Divider:SetAlpha(0)
	local line = speed:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT", 0, 6)
	line:SetPoint("BOTTOMRIGHT", 0, 6)
	Theme.Bind(line, function(self)
		self:SetColorTexture(Theme.Color("nightLine"))
	end)

	-- No panel behind the list: red words would be too dark on it.
	Look.Rows(window, dressAddon, refreshAddon)
	Talk.Main(window.OkayButton)
	Talk.Side(window.CancelButton)
	Talk.Side(window.EnableAllButton)
	Talk.Side(window.DisableAllButton)
	place(window.CancelButton, "BOTTOMRIGHT", -C.EDGE, FOOT)
	place(window.OkayButton, "RIGHT", window.CancelButton, "LEFT", -GAP, 0)
	place(window.EnableAllButton, "BOTTOMLEFT", C.EDGE, FOOT)
	place(window.DisableAllButton, "LEFT", window.EnableAllButton, "RIGHT", GAP, 0)
end

-- ---------------------------------------------------------------------------
-- Clock and alarm
-- ---------------------------------------------------------------------------

local function dressBox(button)
	Look.Check(button)
	Look.Relight(button:GetHighlightTexture(), button:GetWidth() / 2, button)
	Look.Words(_G[button:GetName() .. "Text"], "onNight", false, WORDS)
end

local function dressClock()
	local window, C = _G.TimeManagerFrame, T.Character
	T.Talk.Window(window, -19)
	-- Its boxes reach over the panel's end, so it gets a little more room.
	window:SetHeight(262)
	for _, region in ipairs({ window:GetRegions() }) do
		if region:IsObjectType("FontString") and region:GetText() == _G.TIMEMANAGER_TITLE then
			Look.Words(region, "onNight", true, C.TITLE)
			place(region, "LEFT", window, "TOPLEFT", EDGE, -19)
		end
	end
	local time = _G.TimeManagerFrameTicker
	Look.Words(time, "onNight", true, 16)
	place(time, "LEFT", window, "TOPLEFT", EDGE, -48)
	local watch = _G.TimeManagerStopwatchCheck
	Look.Picture(watch:GetNormalTexture(), watch)
	Look.Relight(watch:GetHighlightTexture(), ICON, watch)
	Look.Reuse(watch:GetCheckedTexture(), "nightPrimary", ICON, watch)
	T.Bars.Ring(watch:GetCheckedTexture(), watch:GetWidth(), RING)
	watch:GetNormalTexture():SetAllPoints(watch)
	place(watch, "RIGHT", window, "TOPRIGHT", -EDGE, -48)
	Look.Words(_G.TimeManagerStopwatchFrameText, "onNightVariant")
	-- Beside the longest time, so longer words take a second line.
	_G.TimeManagerStopwatchFrameText:SetWidth(74)
	place(_G.TimeManagerStopwatchFrameText, "RIGHT", watch, "LEFT", -GAP, 0)

	T.Talk.Panel(window, C.EDGE, -68, -C.EDGE, 61)
	local alarm, message, box = window.AlarmTimeFrame, _G.TimeManagerAlarmMessageFrame, _G.TimeManagerAlarmMessageEditBox
	place(alarm, "TOPLEFT", window, "TOPLEFT", EDGE, -76)
	Look.Words(_G.TimeManagerAlarmTimeLabel, "onNightVariant")
	Look.Words(_G.TimeManagerAlarmMessageLabel, "onNightVariant")
	-- On the panel a field needs a lighter ground than elsewhere.
	for _, key in ipairs({ "HourDropdown", "MinuteDropdown", "AMPMDropdown" }) do
		Look.Dropdown(alarm[key])
		Look.Shape(alarm[key], "nightLine", FIELD, "BACKGROUND", 1)
	end
	place(message, "TOPLEFT", window, "TOPLEFT", EDGE, -124)
	Look.Hide(box)
	box:SetSize(172, 24)
	place(box, "TOPLEFT", window, "TOPLEFT", EDGE + GAP, -142)
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", -GAP, 0)
	spot:SetPoint("BOTTOMRIGHT", GAP, 0)
	Look.Shape(box, "nightLine", FIELD):SetAllPoints(spot)
	Look.FocusRing(box, FIELD, spot)
	Look.Words(box, "onNight")
	dressBox(_G.TimeManagerAlarmEnabledButton)
	place(_G.TimeManagerAlarmEnabledButton, "LEFT", window, "TOPLEFT", EDGE - 3, -184)
	for i, name in ipairs({ "TimeManagerMilitaryTimeCheck", "TimeManagerLocalTimeCheck" }) do
		dressBox(_G[name])
		place(_G[name], "RIGHT", window, "TOPRIGHT", 3 - EDGE, -192 - 24 * i)
	end
end

-- ---------------------------------------------------------------------------
-- Stopwatch
-- ---------------------------------------------------------------------------

-- The bar with the time, and the tab above it that shows under the pointer.
local BAR, TAB = 26, 16

local function dressStopwatch()
	local window, tab = _G.StopwatchFrame, _G.StopwatchTabFrame
	Look.Hide(window)
	local bar = CreateFrame("Frame", nil, window)
	bar:SetPoint("BOTTOMLEFT")
	bar:SetPoint("BOTTOMRIGHT")
	bar:SetHeight(BAR)
	Look.Card(bar, BAR / 2, window)
	wordsOf(_G.StopwatchTicker, "onNight", true, EDGE)
	Look.Hide(tab)
	Look.Shape(tab, "night", TAB / 2)
	Look.Words(_G.StopwatchTitle, "onNightVariant")
	place(_G.StopwatchTitle, "CENTER", tab, "CENTER")
	_G.StopwatchCloseButton:SetSize(TAB, TAB)
	Look.IconButton(_G.StopwatchCloseButton, "close", 12)
	place(_G.StopwatchCloseButton, "RIGHT", tab, "RIGHT")

	local reset, play = _G.StopwatchResetButton, _G.StopwatchPlayPauseButton
	Look.IconButton(reset, "restart_alt", EDGE)
	place(reset, "BOTTOMRIGHT", window, "BOTTOMRIGHT", -1, 1)
	place(play, "RIGHT", reset, "LEFT")
	Look.Hide(play)
	Look.Press(play, Look.Light(play, 12))
	-- Our icons have none for these two, so they are drawn. The arrow fills a third of its file.
	local arrow = play:CreateTexture(nil, "ARTWORK")
	arrow:SetTexture(Media.MenuArrow)
	arrow:SetSize(36, 36)
	arrow:SetPoint("CENTER")
	Theme.Bind(arrow, function(self)
		self:SetVertexColor(Theme.Color("onNightVariant"))
	end)
	local bars = {}
	for i, x in ipairs({ -3, 3 }) do
		bars[i] = play:CreateTexture(nil, "ARTWORK")
		bars[i]:SetSize(3, 10)
		bars[i]:SetPoint("CENTER", x, 0)
		Theme.Bind(bars[i], function(self)
			self:SetColorTexture(Theme.Color("onNightVariant"))
		end)
	end
	-- The game gives the button another picture each time.
	local function refresh()
		local on = Stopwatch_IsPlaying() and true or false
		play:GetNormalTexture():SetAlpha(0)
		arrow:SetShown(not on)
		bars[1]:SetShown(on)
		bars[2]:SetShown(on)
	end
	hooksecurefunc("Stopwatch_Play", refresh)
	hooksecurefunc("Stopwatch_Pause", refresh)
	hooksecurefunc("Stopwatch_Clear", refresh)
	refresh()
end

-- ---------------------------------------------------------------------------
-- Colors
-- ---------------------------------------------------------------------------

local function dressColors()
	local window = _G.ColorPickerFrame
	local header, foot, box = window.Header, window.Footer, window.Content.HexBox
	Look.Hide(window.Border)
	Look.Card(window, DIALOG, window.Border)
	Look.Hide(header)
	Look.Words(header.Text, "onNight", true, 14)
	place(header.Text, "TOP", window, "TOP", 0, -12)
	Look.Hide(box)
	Look.Shape(box, "nightRaised", FIELD)
	Look.FocusRing(box, FIELD)
	Look.Words(box, "onNight")
	Look.Words(box.Hash, "onNightVariant", false, 14)
	place(box.Hash, "LEFT", 5, 0)
	Look.Words(box.Instructions, "onNightVariant")
	for _, button in ipairs({ foot.OkayButton, foot.CancelButton }) do
		button:SetWidth(150)
	end
	T.Talk.Main(foot.OkayButton)
	T.Talk.Side(foot.CancelButton)
	place(foot.CancelButton, "BOTTOMRIGHT", -12, 0)
	place(foot.OkayButton, "RIGHT", foot.CancelButton, "LEFT", -GAP, 0)
end

-- ---------------------------------------------------------------------------

-- Some of these load when they are first opened. That can happen in combat, where nothing
-- here is protected.
local function after(addon, frame, fn)
	if _G[frame] then
		fn()
	else
		EventUtil.ContinueOnAddOnLoaded(addon, fn)
	end
end

HUD.Part(function()
	if not (T.Settings.Get("tools.on") and T.Character) then
		return
	end
	T.SafeCall(dressAddons)
	T.SafeCall(dressColors)
	after("Blizzard_MacroUI", "MacroFrame", function()
		T.SafeCall(dressMacros)
		T.SafeCall(dressNaming)
	end)
	after("Blizzard_TimeManager", "TimeManagerFrame", function()
		T.SafeCall(dressClock)
		T.SafeCall(dressStopwatch)
	end)
end)
