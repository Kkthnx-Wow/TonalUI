--[[-----------------------------------------------------------------------------
	The game's character window with its pages: gear, reputation, skills, PvP, currency and
	statistics. The game keeps filling it and keeps its clicks, so gear can be used and changed
	as before. Only pictures, fonts and the places of a few texts are ours.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, CreateFrame

-- RADIUS: for Look.Card. The rest in the units of the window. PANEL: the corners of the two panels.
-- EDGE: between the side of the window and what lies in it.
local RADIUS, PANEL, EDGE, PORTRAIT, TRIM = 16, 12, 8, 40, 4
local TITLE, LEVEL, WORDS = 16, 12, EDGE + PORTRAIT + 10
-- The corners of a strip with words, and the room above it.
local CARD, GROUP = 8, 10
-- The pages stand in a navigation rail: its width, the pill of the open page, and its icons.
-- Material's rail is 80 wide with a pill of 56. The game puts its tabs right beside the window
-- and close together, so this one is narrower. The bank uses the same numbers.
local RAIL, PILL_W, PILL_H, ICON = 60, 52, 32, 24

local PAGES = { "person", "handshake", "handyman", "swords", "paid", "monitoring" }

-- Parts the inspect window shares with this one.
local Character = { RADIUS = RADIUS, PANEL = PANEL, EDGE = EDGE, PORTRAIT = PORTRAIT, TITLE = TITLE, LEVEL = LEVEL, WORDS = WORDS }
T.Character = Character

-- ---------------------------------------------------------------------------
-- The frame around it
-- ---------------------------------------------------------------------------

local function addPanel(host, left, top, right, bottom)
	-- A frame of its own, because the place of a shape would count its scale as well.
	local panel = CreateFrame("Frame", nil, host)
	panel:SetPoint("TOPLEFT", left, top)
	panel:SetPoint("BOTTOMRIGHT", right, bottom)
	panel:SetFrameLevel(host:GetFrameLevel())
	Look.Shape(panel, "nightRaised", PANEL)
	return panel
end

-- Beside the portrait: alone in the middle, or above the line with level and class.
local function placeTitle(window)
	local title, gear = window.TitleContainer.TitleText, window.activeSubframe == "PaperDollFrame"
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", WORDS, gear and -19 or -29)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -40, gear and -19 or -29)
	title:SetTextColor(Theme.Color("onNight"))
end

-- The round picture at the top left, a little smaller than the game's.
function Character.Portrait(window)
	local portrait = window.PortraitContainer.portrait
	portrait:ClearAllPoints()
	-- The icon of a talent tree is a square with a light edge, which the game's round mask
	-- just touches. So the mask sits a little further in.
	portrait:SetPoint("TOPLEFT", EDGE - TRIM, TRIM - 9)
	portrait:SetSize(PORTRAIT + 2 * TRIM, PORTRAIT + 2 * TRIM)
	local mask = window.PortraitContainer.CircleMask
	mask:ClearAllPoints()
	mask:SetPoint("TOPLEFT", portrait, "TOPLEFT", TRIM, -TRIM)
	mask:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", -TRIM, TRIM)
end

-- With your gear the game shows your specialization, on the other pages your face.
local function swapPortrait(window)
	if window.activeSubframe == "PaperDollFrame" then
		T.Roles.OwnPortrait(window)
	else
		window.PortraitContainer.portrait:SetTexCoord(0, 1, 0, 1)
	end
end

Character.Panel = addPanel

local function dressFrame(window)
	window.NineSlice:SetAlpha(0)
	Look.Card(window, RADIUS)
	for _, host in ipairs({ window.LeftPaneHost, window.RightPaneHost }) do
		Look.Hide(host)
		Look.HideInside(host)
	end
	-- Both end as far from the side of the window as they lie apart.
	local panel = addPanel(window.LeftPaneHost, EDGE, -36, -EDGE / 2, EDGE)
	addPanel(window.RightPaneHost, EDGE / 2, -EDGE - 2, -EDGE, EDGE)

	Character.Portrait(window)
	swapPortrait(window)
	hooksecurefunc(window, "UpdatePortrait", swapPortrait)
	local title = window.TitleContainer.TitleText
	title:SetJustifyH("LEFT")
	title:SetHeight(TITLE + 4)
	Look.Words(title, "onNight", true, TITLE)
	placeTitle(window)
	hooksecurefunc(window, "UpdateTitle", placeTitle)

	for _, name in ipairs({ "PaperDollLevelInfo", "PaperDollPetLevelInfo" }) do
		local line = _G[name]
		line:ClearAllPoints()
		line:SetPoint("LEFT", window, "TOPLEFT", WORDS, -38)
		local words = line:GetRegions()
		words:ClearAllPoints()
		words:SetPoint("LEFT")
		Look.Words(words, "onNightVariant", false, LEVEL)
	end

	Look.IconButton(window.CloseButton, "close", 16)
	window.CloseButton:ClearAllPoints()
	window.CloseButton:SetPoint("TOPRIGHT", -EDGE, -2)

	-- With the side folded away it stands right below the other, so neither may touch.
	local fold = window.RightPaneToggleButton
	fold:SetSize(24, 24)
	fold:ClearAllPoints()
	fold:SetPoint("TOPRIGHT", window.LeftPaneHost, "TOPRIGHT", -EDGE, -9)
	local arrow = Look.IconButton(fold, "chevron_right", 20)
	local function turn()
		local open = window.RightPaneHost:IsShown()
		Look.SetIcon(arrow, open and "chevron_left" or "chevron_right")
		panel:SetPoint("BOTTOMRIGHT", open and -EDGE / 2 or -EDGE, EDGE)
	end
	turn()
	hooksecurefunc(window, "UpdateRightPaneToggleButton", turn)
end

-- The pages beside the window, as Material's navigation rail: one card, and a pill behind the
-- icon of the open page.
-- icons: one for each tab. update: the function of the window after which the game has shown or
-- hidden tabs.
function Character.Rail(window, icons, update)
	local tabs = window.ModeTabs.Tabs
	local rail = CreateFrame("Frame", nil, window.ModeTabs)
	rail:SetFrameLevel(window.ModeTabs:GetFrameLevel())
	Look.Shape(rail, "night", PANEL + 4)
	for i, tab in ipairs(tabs) do
		Look.Hide(tab)
		local spot = CreateFrame("Frame", nil, tab)
		spot:SetSize(PILL_W, PILL_H)
		spot:SetPoint("CENTER", 2, 0)
		Look.Reuse(tab.SelectedTexture, "nightContainer", PILL_H / 2, spot)
		Look.Relight(tab.HighlightTexture, PILL_H / 2, spot)
		Look.Glyph(tab, icons[i] or "more_vert", ICON, "onNight"):SetPoint("CENTER", spot)
	end
	-- The game stacks only the pages there are.
	local function fit()
		local first, last
		for _, tab in ipairs(tabs) do
			if tab:IsShown() then
				first, last = first or tab, tab
			end
		end
		rail:SetShown(first ~= nil)
		if first then
			rail:ClearAllPoints()
			rail:SetPoint("TOP", first, "TOP", 2, 0)
			rail:SetPoint("BOTTOM", last, "BOTTOM", 2, 0)
			rail:SetWidth(RAIL)
		end
	end
	fit()
	hooksecurefunc(window, update, fit)
	return fit
end

-- ---------------------------------------------------------------------------
-- Lists
-- ---------------------------------------------------------------------------

local folds = {}

-- A heading that folds, such as a group of factions.
local function dressHeading(row)
	Look.Hide(row)
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", 0, -2)
	spot:SetPoint("BOTTOMRIGHT", 0, 2)
	spot:SetFrameLevel(row:GetFrameLevel())
	Look.Shape(row, "nightLine", 8):SetAllPoints(spot)
	Look.Light(row, 8, spot)
	Look.Words(row.Name, "nightPrimary", true)
	folds[row] = Look.Glyph(row, "keyboard_arrow_down", 18, "onNightVariant")
	folds[row]:SetPoint("RIGHT", -8, 0)
end

local function dressFold(button)
	Look.Hide(button)
	folds[button] = Look.Glyph(button, "keyboard_arrow_down", 18, "onNightVariant")
	folds[button]:SetPoint("CENTER")
end

-- The game's own sign says whether it is folded.
local function turnFold(owner, sign, closed)
	Look.SetIcon(folds[owner], Look.Shows(sign, closed) and "chevron_right" or "keyboard_arrow_down")
end

local turnRow

local function dressRow(row)
	if row.StateIcon then
		dressHeading(row)
		-- The statistics turn their own sign after a click, without filling the row again.
		if row.RefreshStateIcon then
			hooksecurefunc(row, "RefreshStateIcon", turnRow)
		end
		return
	end
	local fold = row.ToggleCollapseButton
	if fold then
		dressFold(fold)
		if fold.RefreshIcon then
			hooksecurefunc(fold, "RefreshIcon", function()
				turnRow(row)
			end)
		end
	end
	local content = row.Content
	if content then
		-- The game colors all three again, which would show the ends once more.
		local light = content.BackgroundHighlight
		light.Left:SetTexture(nil)
		light.Right:SetTexture(nil)
		Media.Round(light.Middle, 8)
		light.Middle:ClearAllPoints()
		light.Middle:SetAllPoints(light)
		for _, text in ipairs({ content.Name, content.Count, content.Value }) do
			Look.Face(text)
		end
		local bar = content.ReputationBar or content.SkillsBar
		if bar then
			Look.Bar(bar)
		end
		if content.CurrencyIcon then
			Look.Picture(content.CurrencyIcon, content)
			Look.Sign(content.WatchedCurrencyCheck)
		end
	elseif row.Text then
		Look.Face(row.Text)
	end
end

function turnRow(row)
	if row.StateIcon then
		turnFold(row, row.StateIcon, "common-button-list-plus")
	elseif row.ToggleCollapseButton then
		turnFold(row.ToggleCollapseButton, row.ToggleCollapseButton:GetNormalTexture(), "campaign_headericon_closed")
	end
end

local function refreshRow(row)
	turnRow(row)
	if row.Content then
		Look.Calm(row.Content.Name)
	elseif row.Text then
		Look.Calm(row.Text)
	end
end

-- ---------------------------------------------------------------------------
-- The side of the other pages
-- ---------------------------------------------------------------------------

local function dressSideRow(row)
	if row.IconSlot then
		row.IconSlot:SetAlpha(0)
		Look.Picture(row.Icon, row)
	end
	if row.Background then
		row.Background:SetAlpha(0)
		local spot = CreateFrame("Frame", nil, row)
		spot:SetPoint("TOPLEFT", 0, -GROUP)
		spot:SetPoint("BOTTOMRIGHT", 0, 4)
		Look.Shape(row, "nightLine", CARD):SetAllPoints(spot)
		row.Label:ClearAllPoints()
		row.Label:SetPoint("LEFT", spot, "LEFT", 10, 0)
		Look.Words(row.Label, "nightPrimary", true)
	else
		Look.Face(row.Label)
		if row.Value then
			Look.Face(row.Value, true)
		end
	end
end

-- Its parts start at three different places, so all of them move to one line.
local INSET = 5

local function alignPane(pane, bar, box, button)
	-- The game puts it nearer to the right side of the window.
	local host = _G.CharacterFrame.RightPaneHost
	pane:ClearAllPoints()
	pane:SetPoint("TOPLEFT", host, "TOPLEFT", 12, -16)
	pane:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -16, 12)
	-- As wide as before, so the game has no reason to measure the text again.
	pane.Description:SetPoint("LEFT", pane, "LEFT", INSET, 0)
	pane.Description:SetPoint("RIGHT", pane, "RIGHT", INSET - 14, 0)
	-- That puts it off the middle, and what comes below hangs on it.
	pane.Content:ClearAllPoints()
	pane.Content:SetPoint("TOP", pane.Description, "BOTTOM", 7 - INSET, -6)
	-- The game sizes it when it first shows, which is later than this.
	local wide = pane.Content.fixedWidth or 195
	if bar then
		-- What fills it starts 6 inside.
		bar:SetWidth(wide + 12)
	end
	if box then
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", pane.Footer, "TOPLEFT", INSET - 4, 0)
	end
	if button then
		local _, above = button:GetPoint()
		button:ClearAllPoints()
		button:SetPoint("TOP", above, "BOTTOM", wide / 2 - 9, -8)
	end
end

local function dressPane(pane)
	Look.Words(pane.Title, "onNight", false, 16)
	Look.Words(pane.Subtitle, "onNightVariant")
	Look.Words(pane.EmptyText, "onNightVariant")
	pane.Divider:SetTexture("Interface\\Buttons\\WHITE8X8")
	pane.Divider:SetHeight(1)
	Theme.Bind(pane.Divider, function(self)
		self:SetVertexColor(Theme.Color("nightLine"))
	end)
	Look.ScrollBar(pane.DescriptionScrollBar)
	Look.Face(pane.Description.ScrollBox.FontStringContainer.FontString)

	local known = {}
	-- Before the game writes into a new row, because it measures the text at once.
	local function look()
		for _, row in ipairs({ pane.Content:GetChildren() }) do
			if not known[row] then
				known[row] = true
				dressSideRow(row)
			end
		end
	end
	local function calm()
		look()
		for row in pairs(known) do
			if row:IsShown() and not row.Background then
				Look.Calm(row.Label)
				if row.Value then
					Look.Calm(row.Value)
				end
			end
		end
	end
	calm()
	hooksecurefunc(pane, "AcquireRow", look)
	hooksecurefunc(pane, "LayoutRows", calm)
end

-- ---------------------------------------------------------------------------
-- The pages
-- ---------------------------------------------------------------------------

local function dressHonor()
	local page = _G.PVPRankFrame
	local info = page.MainInfoFrame
	info.Line:SetAlpha(0)
	Look.Words(page.SeasonTimerField, "onNightVariant")
	Look.Words(info.CurrentSeasonField, "onNightVariant")
	Look.Words(info.CurrentRankField, "onNight", false, 20)
	Look.Words(info.CurrentRankProgressField, "onNightVariant")
	dressPane(page.DetailFrame)
	alignPane(page.DetailFrame)
	page.SeasonTimerField:ClearAllPoints()
	page.SeasonTimerField:SetPoint("RIGHT", _G.CharacterFrame.RightPaneToggleButton, "LEFT", -8, 0)

	Character.Dial(info)
end

-- Without a rank the game shows the sign of the faction in the dial. Ours takes its place, small enough
-- to stay clear of the number below. Those of the ranks stay. The game sets picture and size again on every fill.
local EMBLEM = 72

local function swapEmblem(dial)
	local badge = dial.FactionBadge
	local atlas = badge:GetAtlas()
	if issecretvalue(atlas) or not atlas then
		return
	end
	-- The client can hand the name back in another case.
	atlas = atlas:lower()
	local faction = atlas:find("honor-icon-horde", 1, true) and "Horde" or atlas:find("honor-icon-alliance", 1, true) and "Alliance"
	if faction then
		badge:SetSize(EMBLEM, EMBLEM)
		Media.Faction(badge, faction, EMBLEM * badge:GetEffectiveScale() / T.Size.Root:GetEffectiveScale())
	end
end

-- The rank: a round track that the game fills, the badge in it, and the number below.
function Character.Dial(info)
	local dial = info.RankProgressBarDisplay
	Look.Hide(dial, dial.FactionBadge)
	local track = dial:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints(dial)
	track:SetTexture(Media.Track)
	Theme.Bind(track, function(self)
		self:SetVertexColor(Theme.Color("nightLine"))
		local r, g, b = Theme.Color("nightPrimary")
		dial:SetSwipeTexture(Media.Track, r, g, b, 1)
	end)
	local rank = dial.NextRewardLevel
	rank.RingBorder:SetAlpha(0)
	rank.IconCover:SetTexture("Interface\\Buttons\\WHITE8X8")
	Theme.Bind(rank.IconCover, function(self)
		self:SetVertexColor(Theme.Color("nightContainer"))
	end)
	Look.Words(rank.LevelLabel, "onNight", true)
	swapEmblem(dial)
	hooksecurefunc(dial, "UpdateFactionBadge", swapEmblem)
end

HUD.Part(function()
	local window = _G.CharacterFrame
	if not (T.Settings.Get("character.on") and window and window.LeftPaneHost) then
		return
	end
	dressFrame(window)
	T.SafeCall(Character.Rail, window, PAGES, "UpdateTabLayout")
	-- Each page on its own: one that the game changes leaves the others alone.
	T.SafeCall(T.Gear.Dress)
	T.SafeCall(function()
		local page = _G.ReputationFrame
		local side = page.ReputationDetailFrame
		Look.Rows(page, dressRow, refreshRow)
		Look.Dropdown(page.filterDropdown)
		page.filterDropdown:ClearAllPoints()
		page.filterDropdown:SetPoint("RIGHT", _G.CharacterFrame.RightPaneToggleButton, "LEFT", -8, 0)
		dressPane(side)
		Look.Bar(side.StandingBar)
		alignPane(side, side.StandingBar, side.AtWarCheckbox, side.ViewRenownButton)
		local boxes = { side.AtWarCheckbox, side.MakeInactiveCheckbox, side.WatchFactionCheckbox }
		for _, box in ipairs(boxes) do
			Look.Check(box)
		end
		local function calm()
			for _, box in ipairs(boxes) do
				Look.Calm(box.Label)
			end
		end
		hooksecurefunc(side, "Refresh", calm)
		-- When it opens, the game calls the function it had before the hook.
		side:HookScript("OnShow", calm)
		Look.Button(side.ViewRenownButton, "nightLine", "onNight", 11)
	end)
	T.SafeCall(function()
		local page = _G.SkillsFrame
		Look.Rows(page, dressRow, refreshRow)
		dressPane(page.SkillDetailFrame)
		Look.Bar(page.SkillDetailFrame.RankBar)
		alignPane(page.SkillDetailFrame, page.SkillDetailFrame.RankBar)
	end)
	T.SafeCall(dressHonor)
	T.SafeCall(function()
		local page = _G.TokenFrame
		Look.Rows(page, dressRow, refreshRow)
		local side = page.DetailFrame
		dressPane(side)
		Look.Check(side.InactiveCheckbox)
		Look.Check(side.BackpackCheckbox)
		Look.Button(side.CurrencyTransferToggleButton, "nightLine", "onNight", 11)
		alignPane(side, nil, side.InactiveCheckbox, side.CurrencyTransferToggleButton)
	end)
	T.SafeCall(function()
		Look.Rows(_G.StatisticsFrame, dressRow, refreshRow)
	end)
end)
