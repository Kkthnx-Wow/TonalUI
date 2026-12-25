--[[-----------------------------------------------------------------------------
	The game's window for its chat: which messages each tab shows and in what color, channels,
	the filters of the combat log and text to speech.
	Only looks change. Messages run through the same code as this window, so nothing is written
	into a chat window or a table of settings, and none of the game's functions is called.
	The game makes most rows later, so they are dressed right after it did, each once.
	The colors to choose, the examples and the names of kinds of messages are data and stay.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, Controls = T.HUD, T.Look, T.Media, T.Theme, T.Controls
local ipairs, pairs, max, hooksecurefunc, CreateFrame = ipairs, pairs, math.max, hooksecurefunc, CreateFrame

-- In the units of the window. PANEL, CARD, ROW, FIELD: the corners of the two panels, of a group
-- of rows, of a line in a list and of a color. PILL: how high an open tab is.
local PANEL, CARD, ROW, FIELD, WORDS = 12, 8, 8, 4, 12
local EDGE, GAP, PILL, LINE = 12, 8, 22, 24
-- Room on both sides of the words on a button or a tab.
local SIDE = 12
-- The game's slider is 17 high. Material's track of 16 and handle of 44 are too high for it, so
-- both are smaller, and the track has no gap at the handle.
local TRACK, HANDLE_W, HANDLE_H = 8, 4, 18
-- Rows that wait while another one is moved.
local WAITING = 0.6
-- The smaller boxes, with the clear edge in their picture. NEAR: from any box to its words.
-- BESIDE: from the words to a color.
local SMALL, NEAR, BESIDE = 14 * 20 / 18, 3, 6

local function place(part, ...)
	part:ClearAllPoints()
	part:SetPoint(...)
end

local function eachText(frame, fn)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("FontString") then
			fn(region)
		end
	end
end

-- Wide enough for its words, also in longer languages.
local function fit(button, least)
	button:SetWidth(max(least, button:GetFontString():GetStringWidth() + 2 * SIDE))
end

-- ---------------------------------------------------------------------------
-- Boxes to tick and colors
-- ---------------------------------------------------------------------------

local known, labels = {}, {}

-- The game only changes the tick of a box that cannot be used, and not its words.
local function dim(button)
	local alpha = button:IsEnabled() and 1 or Controls.DisabledContent
	button:GetNormalTexture():SetAlpha(alpha)
	if not button:GetDisabledCheckedTexture() then
		button:GetCheckedTexture():SetAlpha(alpha)
	end
	if labels[button] then
		labels[button]:SetAlpha(alpha)
	end
end

-- Text -> its box, while its place could not be read.
local late = {}

-- The game's words stand higher than their box and close to it. In a dungeon the name of a community is
-- hidden, and its place can be hidden too: then the words stay where the game put them for now.
local function space(text, button)
	local point, beside, _, x = text:GetPoint()
	if issecretvalue(point) or issecretvalue(x) then
		late[text] = button
		return
	end
	late[text] = nil
	if point == "LEFT" and beside == button then
		text:SetPoint("LEFT", button, "RIGHT", max(x + NEAR, 0), 0)
	end
end

-- colored: its words have the color of a kind of message.
local function dressCheck(button, colored)
	if button:GetDisabledCheckedTexture() then
		Look.Check(button)
		if button:GetHeight() < 22 then
			for _, box in ipairs({ button:GetNormalTexture(), button:GetPushedTexture(), button:GetCheckedTexture(), button:GetDisabledCheckedTexture() }) do
				Look.Place(box, SMALL, SMALL, button)
			end
		end
	else
		-- One of several.
		Look.DrawBox(button:GetNormalTexture(), button, "onNightVariant", Media.MenuRing)
		Look.DrawBox(button:GetCheckedTexture(), button, "nightPrimary", Media.MenuDot)
	end
	Look.Relight(button:GetHighlightTexture(), button:GetHeight() / 2, button)
	eachText(button, function(text)
		labels[button] = text
		space(text, button)
		if colored then
			Look.Face(text)
		else
			Look.Words(text, "onNight")
		end
	end)
	Look.OnUse(button, dim)
	dim(button)
end

-- The game keeps painting the picture with the color. Its white and black edges become a line
-- of ours, so that dark colors can be seen too.
local function dressSwatch(button)
	local color = button.Color or button:GetNormalTexture()
	for _, region in ipairs({ button:GetRegions() }) do
		if region ~= color then
			region:SetTexture(nil)
		end
	end
	Media.Round(color, FIELD)
	color:ClearAllPoints()
	color:SetAllPoints(button)
	local spot = CreateFrame("Frame", nil, button)
	spot:SetPoint("TOPLEFT", -1, 1)
	spot:SetPoint("BOTTOMRIGHT", 1, -1)
	Look.Shape(button, "onNightVariant", FIELD + 1, "BACKGROUND", -8):SetAllPoints(spot)
	Look.Press(button, Look.Light(button, FIELD))
end

local function isSwatch(part)
	local name = part:GetName()
	return part.SwatchBg or name and _G[name .. "SwatchBg"]
end

-- Our font is wider than the game's: words that would run into what is beside them get smaller,
-- and end in dots when that is not enough.
-- text -> its room, its size before, whether it was cut, and whether its width was hidden then
local tight = {}

local function shrink(text, room)
	local kept = tight[text] or { size = Look.SizeOf(text) }
	tight[text], kept.room = kept, room
	if kept.cut then
		text:SetWidth(0)
		kept.cut = nil
	end
	kept.hidden = nil
	for size = kept.size, 10, -1 do
		Look.Face(text, false, size)
		local wide = text:GetStringWidth()
		-- The name of a community is hidden in a dungeon, and with it how wide it is.
		if issecretvalue(wide) then
			kept.hidden = true
			break
		end
		if wide <= room then
			return
		end
	end
	text:SetWidth(room)
	kept.cut = true
end

-- After a cold start a text is 0 wide until its font was read. Then this comes once more.
T.Listen("SizeChanged", function()
	for text, kept in pairs(tight) do
		shrink(text, kept.room)
	end
end)

-- Boxes below another one stand in two columns, 60 apart.
local function fitColumns(part)
	local name = part:GetName()
	local index = 1
	while name and _G[name .. "_" .. index + 1] do
		shrink(_G[name .. "_" .. index .. "Text"], 60 - NEAR)
		index = index + 2
	end
end

local function fitWords(part)
	local text, color = part.CheckButton and part.CheckButton.Text, part.ColorSwatch
	if not (text and color) then
		return
	end
	local _, _, _, at = color:GetPoint()
	local _, _, _, from = part.CheckButton:GetPoint()
	shrink(text, at - from - part.CheckButton:GetWidth() - NEAR - BESIDE)
end

-- A row or a control, with everything in it.
local function dressPart(part)
	if known[part] then
		return
	end
	known[part] = true
	if part.NineSlice then
		part.NineSlice:SetAlpha(0)
	end
	if part:IsObjectType("CheckButton") then
		dressCheck(part)
	elseif isSwatch(part) then
		dressSwatch(part)
		return
	else
		eachText(part, function(text)
			-- Where a channel is missing, its number stands without a box.
			Look.Words(text, text == part.BlankText and "onNightVariant" or "onNight")
		end)
	end
	local leave, veil = part.CloseChannel, part.ArtOverlay
	if leave then
		known[leave] = true
		leave:SetSize(20, 20)
		Look.IconButton(leave, "close", 14)
	end
	if veil then
		Look.Reuse(veil.GrayedOut, "night", CARD, part, WAITING)
	end
	for _, child in ipairs({ part:GetChildren() }) do
		if child ~= part.NineSlice then
			dressPart(child)
		end
	end
	fitWords(part)
	fitColumns(part)
end

-- What was hidden when it was dressed, measured again.
local function finish()
	for text, button in pairs(late) do
		space(text, button)
	end
	for text, kept in pairs(tight) do
		if kept.hidden then
			shrink(text, kept.room)
		end
	end
end

-- Runs each time the game fills its rows, also when a page opens again.
local function dressRows(box)
	finish()
	for _, row in ipairs({ box:GetChildren() }) do
		if row ~= box.NineSlice then
			dressPart(row)
		end
	end
end

-- A group of rows on a card, with its title and the word above the colors.
local function dressGroup(name)
	local box = _G[name]
	box.NineSlice:SetAlpha(0)
	Look.Shape(box, "night", CARD)
	local title, colors = _G[name .. "Title"], _G[name .. "ColorHeader"]
	Look.Words(title, "onNightVariant", true)
	place(title, "BOTTOMLEFT", box, "TOPLEFT", 4, 5)
	if colors then
		local _, _, _, x = colors:GetPoint()
		Look.Words(colors, "onNightVariant")
		place(colors, "BOTTOM", box, "TOPLEFT", x, 5)
	end
	dressRows(box)
end

-- ---------------------------------------------------------------------------
-- Pages at the left
-- ---------------------------------------------------------------------------

local pages = {}

local function refreshPages()
	for i, page in ipairs(pages) do
		local open = _G[_G.CHAT_CONFIG_CATEGORIES[i]]:IsShown()
		local text, room = page.button.NormalText, page.button:GetWidth() - 2 * GAP
		page.pill:SetShown(open)
		page.button:SetNormalFontObject(Look.Font(open and "onNight" or "onNightVariant", WORDS))
		text:SetWidth(0)
		if room > 0 and text:GetStringWidth() > room then
			text:SetWidth(room)
		end
	end
end

local function dressPages(panel)
	panel.NineSlice:SetAlpha(0)
	Look.Shape(panel, "nightRaised", PANEL)
	for i = 1, #_G.CHAT_CONFIG_CATEGORIES do
		local button = _G["ChatConfigCategoryFrameButton" .. i]
		pages[i] = { button = button, pill = Look.Shape(button, "nightContainer", LINE / 2) }
		button:SetHeight(LINE)
		Look.Relight(button.Highlight, LINE / 2, button)
		button:SetHighlightFontObject(Look.Font("onNight", WORDS))
		button:SetDisabledFontObject(Look.Font("nightFaint", WORDS))
		button.NormalText:SetWordWrap(false)
		place(button.NormalText, "LEFT", GAP, 0)
	end
	hooksecurefunc("ChatConfigCategory_OnClick", refreshPages)
	refreshPages()
end

-- ---------------------------------------------------------------------------
-- Tabs: the chat windows above, and the parts of the combat log
-- ---------------------------------------------------------------------------

-- Tab -> its pill and the frame that both the pill and the words follow.
local tabs = {}

local function dressTab(tab, y, high)
	Look.Hide(tab)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetPoint("LEFT", 2, y)
	spot:SetPoint("RIGHT", -2, y)
	spot:SetHeight(high)
	local pill = Look.Shape(tab, "nightContainer", high / 2)
	pill:SetAllPoints(spot)
	Look.Press(tab, Look.Light(tab, high / 2, spot))
	place(tab.Text, "CENTER", spot, "CENTER")
	tabs[tab] = pill
end

local function paintOpen(text)
	text:SetTextColor(Theme.Color("onNight"))
	text:SetVertexColor(Theme.Color("onNight"))
end

local function paintClosed(text)
	text:SetTextColor(Theme.Color("onNightVariant"))
	text:SetVertexColor(Theme.Color("onNightVariant"))
end

local function refreshTab(tab, open)
	tabs[tab]:SetShown(open)
	tab:SetAlpha(1)
	tab:SetNormalFontObject(Look.Font(open and "onNight" or "onNightVariant", WORDS))
	-- The game has just painted the words in its own color.
	Theme.Bind(tab.Text, open and paintOpen or paintClosed)
end

-- The game takes these from a pool and measures their words after this.
local function refreshWindowTabs(manager)
	for _, tab in ipairs({ manager:GetChildren() }) do
		if not tabs[tab] then
			dressTab(tab, 0, LINE)
		end
		refreshTab(tab, tab.ActiveLeft:IsShown())
	end
end

local function refreshCombatTabs()
	for i, page in ipairs(_G.COMBAT_CONFIG_TABS) do
		local tab = _G["CombatConfigTab" .. i]
		refreshTab(tab, _G[page.frame]:IsShown())
		tab.Text:SetWidth(0)
		local wide = tab.Text:GetStringWidth()
		-- Zero while the fonts are still being read.
		if wide > 0 then
			tab.Text:SetWidth(wide)
			tab:SetWidth(wide + 2 * SIDE)
		end
	end
end

local function dressTabs(manager)
	hooksecurefunc(manager, "UpdateSelection", refreshWindowTabs)
	refreshWindowTabs(manager)
	for i in ipairs(_G.COMBAT_CONFIG_TABS) do
		local tab = _G["CombatConfigTab" .. i]
		-- Clear of the buttons above and the panel below. The upper part takes no clicks.
		dressTab(tab, -2, PILL)
		tab:SetHitRectInsets(0, 0, 5, 0)
	end
	hooksecurefunc("ChatConfig_UpdateCombatTabs", refreshCombatTabs)
	hooksecurefunc("ChatConfig_ShowCombatTabs", refreshCombatTabs)
	refreshCombatTabs()
end

-- ---------------------------------------------------------------------------
-- Combat log
-- ---------------------------------------------------------------------------

local chosen = {}

local function dressFilter(row)
	chosen[row] = Look.Shape(row, "nightContainer", ROW)
	Look.Relight(row.Highlight, ROW, row)
	row:SetHighlightFontObject(Look.Font("onNight", WORDS))
	place(row.NormalText, "LEFT", GAP, 0)
end

local function refreshFilter(row, data)
	local open = data.index == _G.ChatConfigCombatSettingsFilters.selectedFilter
	chosen[row]:SetShown(open)
	row:SetNormalFontObject(Look.Font(open and "onNight" or "onNightVariant", WORDS))
end

local function dressFilters(filters)
	filters.NineSlice:SetAlpha(0)
	Look.Shape(filters, "nightRaised", PANEL)
	-- A little lower, so that the buttons and the tabs below do not touch: four lines.
	filters:SetPoint("BOTTOMRIGHT", filters:GetParent(), "TOPRIGHT", 0, -78)
	Look.Rows(filters, dressFilter, refreshFilter)

	local copy, add, delete = _G.ChatConfigCombatSettingsFiltersCopyFilterButton, _G.ChatConfigCombatSettingsFiltersAddFilterButton, _G.ChatConfigCombatSettingsFiltersDeleteButton
	for _, button in ipairs({ copy, add, delete }) do
		T.Talk.Side(button)
	end
	place(delete, "TOPRIGHT", filters, "BOTTOMRIGHT", 0, -4)
	place(add, "RIGHT", delete, "LEFT", -GAP, 0)
	place(copy, "RIGHT", add, "LEFT", -GAP, 0)
	filters:HookScript("OnShow", function()
		fit(copy, 80)
		fit(add, 80)
		fit(delete, 60)
	end)

	local up, down = _G.ChatConfigMoveFilterUpButton, _G.ChatConfigMoveFilterDownButton
	for button, icon in pairs({ [up] = "keyboard_arrow_up", [down] = "keyboard_arrow_down" }) do
		button:SetSize(LINE, LINE)
		button:SetHitRectInsets(0, 0, 0, 0)
		Look.IconButton(button, icon, 18)
	end
	place(up, "TOPLEFT", filters, "BOTTOMLEFT", 0, -3)
	place(down, "LEFT", up, "RIGHT")
end

-- Two lines as the combat log would show them, on a card.
local function dressExample(page, name)
	local first, second, title = _G[name .. "ExampleString1"], _G[name .. "ExampleString2"], _G[name .. "ExampleTitle"]
	Look.Face(first)
	Look.Face(second)
	Look.Words(title, "onNightVariant")
	place(title, "BOTTOMLEFT", first, "TOPLEFT", -4, 8)
	local card = CreateFrame("Frame", nil, page)
	card:SetPoint("TOPLEFT", first, "TOPLEFT", -GAP, 6)
	card:SetPoint("BOTTOMRIGHT", second, "BOTTOMRIGHT", GAP, -6)
	-- On the page itself, below its words.
	Look.Shape(page, "night", CARD, "BACKGROUND", -8):SetAllPoints(card)
end

local function dressCombatColors()
	local page, column = _G.CombatConfigColors, _G.CombatConfigColorsColorize
	dressExample(page, "CombatConfigColors")
	dressGroup("CombatConfigColorsUnitColors")
	dressGroup("CombatConfigColorsHighlighting")
	-- Both choices stay on the card.
	local source, target = _G.CombatConfigColorsColorizeEntireLineBySource, _G.CombatConfigColorsColorizeEntireLineByTarget
	place(source, "TOPLEFT", _G.CombatConfigColorsColorizeEntireLineCheck, "BOTTOMLEFT", 4, 0)
	place(target, "LEFT", _G.CombatConfigColorsColorizeEntireLineBySourceText, "RIGHT", BESIDE, 0)
	-- Five boxes of the game under each other become one card.
	local first, last = _G.CombatConfigColorsColorizeUnitName, _G.CombatConfigColorsColorizeEntireLine
	dressRows(column)
	for _, choice in ipairs({ source, target }) do
		shrink(labels[choice], 68)
	end
	eachText(first, function(text)
		Look.Words(text, "onNightVariant", true)
		place(text, "BOTTOMLEFT", first, "TOPLEFT", 4, 5)
	end)
	local card = CreateFrame("Frame", nil, column)
	card:SetPoint("TOPLEFT", first)
	card:SetPoint("BOTTOMRIGHT", last)
	Look.Shape(column, "night", CARD):SetAllPoints(card)
end

local function dressCombat()
	dressFilters(_G.ChatConfigCombatSettingsFilters)
	dressGroup("CombatConfigMessageSourcesDoneBy")
	dressGroup("CombatConfigMessageSourcesDoneTo")
	for _, name in ipairs({ "Left", "Right", "Misc" }) do
		local box = _G["CombatConfigMessageTypes" .. name]
		dressRows(box)
		eachText(box, function(text)
			Look.Words(text, "onNightVariant", true)
		end)
	end
	dressCombatColors()
	dressExample(_G.CombatConfigFormatting, "CombatConfigFormatting")

	local box, save = _G.CombatConfigSettingsNameEditBox, _G.CombatConfigSettingsSaveButton
	eachText(box, function(text)
		if text:GetText() == _G.FILTER_NAME then
			Look.Words(text, "onNightVariant")
			place(text, "BOTTOMLEFT", box, "TOPLEFT", -GAP, 7)
		end
	end)
	Look.Field(box, GAP, GAP)
	T.Talk.Side(save)
	place(save, "LEFT", box, "RIGHT", 2 * GAP, 0)
	known[box], known[save] = true, true
	dressRows(_G.CombatConfigFormatting)
	dressRows(_G.CombatConfigSettings)
end

-- ---------------------------------------------------------------------------
-- Text to speech
-- ---------------------------------------------------------------------------

local function dressSlider(part)
	local slider = part.Slider
	local thumb = slider:GetThumbTexture()
	slider.NineSlice:SetAlpha(0)
	-- As wide as our handle, so that both ends of the way are right.
	thumb:SetSize(HANDLE_W, HANDLE_H)
	thumb:SetAlpha(0)
	local function bar(role, layer, radius, height)
		local spot = CreateFrame("Frame", nil, slider)
		spot:SetHeight(height)
		Look.Shape(slider, role, radius, layer):SetAllPoints(spot)
		return spot
	end
	local track = bar("nightLine", "BACKGROUND", TRACK / 2, TRACK)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	local filled = bar("nightPrimary", "BORDER", TRACK / 2, TRACK)
	filled:SetPoint("LEFT")
	filled:SetPoint("RIGHT", thumb, "CENTER")
	local handle = bar("nightPrimary", "ARTWORK", HANDLE_W / 2, HANDLE_H)
	handle:SetWidth(HANDLE_W)
	handle:SetPoint("CENTER", thumb, "CENTER")
end

local BOXES = { "PlaySoundSeparatingChatLinesCheckButton", "AddCharacterNameToSpeechCheckButton", "PlayActivitySoundWhenNotFocusedCheckButton", "NarrateMyMessagesCheckButton",
	"UseAlternateVoiceForSystemMessagesCheckButton" }

-- These texts follow the size the player chose for texts. A font of ours does not, so it is
-- set again whenever the game lays the page out.
local function sizeText(text)
	Look.Face(text, false, Look.SizeOf(_G.UserScaledFontGameHighlight))
end

local function dressSpeech(page)
	local panel = page.PanelContainer
	for _, key in ipairs(BOXES) do
		dressPart(panel[key])
	end
	Theme.Bind(panel.TextToSpeechFrameSeparator, function(line)
		line:SetColorTexture(Theme.Color("nightLine"))
	end)
	Look.Words(panel.VoiceOptionsLabel, "onNightVariant", true)
	Look.Words(panel.MoreVoicesURLContainer.Text, "onNight")
	Look.Dropdown(panel.TtsVoiceDropdown)
	Look.Dropdown(panel.TtsVoiceAlternateDropdown)
	for _, slider in ipairs({ panel.AdjustRateSlider, panel.AdjustVolumeSlider }) do
		dressSlider(slider)
		Look.Words(slider.Text, "onNight")
		Look.Words(slider.Low, "onNightVariant")
		Look.Words(slider.High, "onNightVariant")
	end

	local function resize()
		for _, key in ipairs(BOXES) do
			sizeText(panel[key].text)
		end
		sizeText(panel.VoiceOptionsLabel)
		sizeText(panel.MoreVoicesURLContainer.Text)
		for _, slider in ipairs({ panel.AdjustRateSlider, panel.AdjustVolumeSlider }) do
			eachText(slider, sizeText)
		end
		for _, button in ipairs({ panel.PlaySampleButton, panel.PlaySampleAlternateButton }) do
			Look.Button(button, "nightLine", "onNight", Look.SizeOf(_G.UserScaledFontGameHighlight))
		end
	end
	hooksecurefunc("TextToSpeechFrame_UpdateElementsForTextScale", resize)
	resize()

	-- The second voice can only be chosen while system messages are read.
	local label, voice = panel.UseAlternateVoiceForSystemMessagesCheckButton.text, panel.TtsVoiceAlternateDropdown
	local function refresh()
		Look.Words(label, "onNight")
		Look.Words(voice.Text, voice:IsEnabled() and "onNight" or "nightFaint")
	end
	hooksecurefunc("TextToSpeechFrame_UpdateAlternate", refresh)
	refresh()
end

local function dressKinds(box)
	for _, row in ipairs({ box:GetChildren() }) do
		if not known[row] then
			known[row] = true
			dressCheck(row, true)
		end
		sizeText(row.text)
	end
	sizeText(box.SubTitle)
end

local function dressSpeechPages()
	dressSpeech(_G.TextToSpeechFrame)
	local kinds = _G.ChatConfigTextToSpeechMessageSettings
	Look.Words(kinds.SubTitle, "onNightVariant", true)
	hooksecurefunc("TextToSpeechFrame_CreateCheckboxes", dressKinds)
	hooksecurefunc("TextToSpeechFrame_UpdateCheckboxLayout", dressKinds)
	dressKinds(kinds)
	Look.ScrollBar(_G.ChatConfigTextToSpeechSettings.ScrollBar)
	Look.ScrollBar(_G.ChatConfigTextToSpeechMessageSettingsScroll.ScrollBar)
	dressGroup("ChatConfigTextToSpeechChannelSettingsLeft")
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local GROUPS = { "ChatConfigChatSettingsLeft", "ChatConfigChannelSettingsLeft", "ChatConfigOtherSettingsCombat", "ChatConfigOtherSettingsPVP", "ChatConfigOtherSettingsAdditionalColors",
	"ChatConfigOtherSettingsSystem", "ChatConfigOtherSettingsCreature" }

local function dressWindow(window)
	Look.Hide(window.Border)
	Look.Card(window, T.Character.RADIUS, window.Border)
	Look.Hide(window.Header)
	Look.Words(window.Header.Text, "onNight", true, 14)
	place(window.Header.Text, "CENTER", window, "TOP", 0, -15)
	local ground = _G.ChatConfigBackgroundFrame
	ground.NineSlice:SetAlpha(0)
	Look.Shape(ground, "nightRaised", PANEL)

	-- The buttons for the combat log and for text to speech hang on the first one.
	local default, redock, okay = window.DefaultButton, window.RedockButton, _G.ChatConfigFrameOkayButton
	local combat, speech, cancel = _G.CombatLogDefaultButton, _G.TextToSpeechDefaultButton, _G.ChatConfigFrameCancelButton
	for _, button in ipairs({ default, redock, combat, speech, cancel }) do
		T.Talk.Side(button)
	end
	T.Talk.Main(okay)
	place(default, "BOTTOMLEFT", EDGE, 7)
	place(redock, "LEFT", default, "RIGHT", GAP, 0)
	place(okay, "BOTTOMRIGHT", -EDGE, 7)
	dressPart(_G.TextToSpeechCharacterSpecificButton)
	window:HookScript("OnShow", function()
		fit(default, 130)
		fit(redock, 148)
		fit(combat, 170)
		fit(okay, 78)
	end)
	for _, name in ipairs(GROUPS) do
		dressGroup(name)
	end
end

HUD.Part(function()
	local window = _G.ChatConfigFrame
	if not (window and T.Settings.Get("chatsettings.on")) then
		return
	end
	hooksecurefunc("ChatConfig_CreateCheckboxes", dressRows)
	hooksecurefunc("ChatConfig_CreateTieredCheckboxes", dressRows)
	hooksecurefunc("ChatConfig_CreateColorSwatches", dressRows)
	T.SafeCall(dressWindow, window)
	T.SafeCall(dressPages, _G.ChatConfigCategoryFrame)
	T.SafeCall(dressTabs, window.ChatTabManager)
	T.SafeCall(dressCombat)
	T.SafeCall(dressSpeechPages)
end)
