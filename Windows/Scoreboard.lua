--[[-----------------------------------------------------------------------------
	The scores of a battleground: the window during it, the one at its end, and the small map of
	the battlefield. The game fills the table, again in every frame at the end, so each part of
	a row is dressed once and only the strength of the row's color is set again.
	During a match everything about the players is a hidden value, colors of the teams included.
	Nothing here reads a text, a color or the data of a row, but for the class, which the game never
	hides (PvpInfoDocumentation.lua, classToken).
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame

-- In the units of the window. TOP: where the table begins. FOOT: the room below it. HEADS: how
-- high the headings are, enough for three lines, so that 20 players fit without scrolling.
local TOP, FOOT, HEADS, END = 36, 8, 40, 4
-- MIDDLE: how far down the middle of the title row is. CLOSE: the size of its button.
local MIDDLE, CLOSE, SIGN = 18, 24, 16
-- ROW: the corners of a line and of a heading. SPACE: between two lines.
local ROW, SPACE, SMALL, BESIDE = 4, 1, 11, 4
-- The icon of a class, as high as the line. It has clear ground, so those below each other do not touch.
local CLASS = 16
-- The game's row picture fades to its middle. Ours is even, so it is weaker, and the names in
-- the color of their team stay readable on it.
local TINT = 0.4

local function place(part, ...)
	part:ClearAllPoints()
	part:SetPoint(...)
end

-- ---------------------------------------------------------------------------
-- The table
-- ---------------------------------------------------------------------------

local headings, rows, cells = {}, {}, {}

local function dressHeading(header)
	headings[header] = true
	local around = header.icon or header
	local reach = header.icon and SPACE or BESIDE
	local spot = CreateFrame("Frame", nil, header)
	spot:SetPoint("TOPLEFT", around, "TOPLEFT", -reach, header.icon and reach or -reach)
	spot:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", reach, header.icon and -reach or reach)
	Look.Press(header, Look.Light(header, ROW, spot))
	if header.text then
		T.Social.Words(header.text, "onNightVariant", true, SMALL)
	end
end

-- The sides go for good. The color of the team stays the game's, on one even shape.
local function dressRow(row)
	rows[row] = true
	row.backgroundLeft:SetTexture(nil)
	row.backgroundRight:SetTexture(nil)
	local tint = row.backgroundCenter
	Media.Round(tint, ROW)
	tint:SetTexCoord(0, 1, 0, 1)
	-- Stays, because the game colors it with three values only.
	tint:SetAlpha(TINT)
	tint:ClearAllPoints()
	tint:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -SPACE / tint:GetScale())
	tint:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT")
end

local function swapClass(cell, data)
	if data and data.classToken then
		T.Roles.Class(cell.icon, data.classToken)
	end
end

-- Both windows take their cells from the same pools.
local function dressCell(cell)
	cells[cell] = true
	if cell.text then
		T.Social.Face(cell.text)
		-- A right-click on a name opens a menu.
		if cell:IsObjectType("Button") then
			Look.Light(cell, ROW)
		end
	elseif not cell.GetIconAtlas then
		-- The class. The sign of a rank has a shape of its own.
		cell.icon:SetSize(CLASS, CLASS)
		swapClass(cell, cell.rowData)
		hooksecurefunc(cell, "Populate", swapClass)
	end
end

-- Runs for each row in every fill, so it makes nothing once the row is known.
local function refreshRow(_, row)
	if not rows[row] then
		dressRow(row)
	end
	for _, cell in ipairs(row.cells) do
		if not cells[cell] then
			dressCell(cell)
		end
	end
end

local function paintLine(line)
	line:SetColorTexture(Theme.Color("nightLine"))
end

local function dressTable(window, content, heads, box, bar, foot)
	Look.Hide(content)
	Look.Hide(heads)
	content:SetPoint("TOPLEFT", T.Character.EDGE, -TOP)
	content:SetPoint("BOTTOMRIGHT", 0, foot)
	heads:SetHeight(HEADS)
	box:SetPoint("BOTTOM", 0, END)
	local panel = T.Character.Panel(window, T.Character.EDGE, -TOP, -T.Character.EDGE, foot)
	local line = panel:CreateTexture(nil, "BORDER")
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT", heads, "BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT", heads, "BOTTOMRIGHT")
	Theme.Bind(line, paintLine)
	Look.HideInside(box)
	Look.ScrollBar(bar)

	-- The columns are made again for each battleground.
	local builder = window.tableBuilder
	local function refreshHeadings()
		for _, header in ipairs({ heads:GetChildren() }) do
			if not headings[header] then
				dressHeading(header)
			end
		end
	end
	hooksecurefunc(builder, "Arrange", refreshHeadings)
	hooksecurefunc(builder, "ArrangeCells", refreshRow)
	refreshHeadings()
	for _, row in ipairs(builder.rows) do
		refreshRow(builder, row)
	end
end

-- ---------------------------------------------------------------------------
-- The two windows
-- ---------------------------------------------------------------------------

local function dressClose(button, ...)
	button:SetSize(CLOSE, CLOSE)
	Look.IconButton(button, "close", SIGN)
	place(button, ...)
end

local function dressFrame(window, close)
	local C = T.Character
	window.NineSlice:SetAlpha(0)
	Look.Card(window, C.RADIUS)
	local head = window.HeaderContainer
	place(head, "LEFT", window, "TOPLEFT", C.EDGE * 2, -MIDDLE)
	place(head.Text, "LEFT")
	-- Who won is written in the color of the team, which stays.
	T.Social.Words(head.Text, "onNight", true, C.TITLE)
	dressClose(close, "CENTER", window, "TOPRIGHT", -C.EDGE - CLOSE / 2, -MIDDLE)
end

local function dressScoreboard(window)
	local content = window.Content
	T.SafeCall(dressFrame, window, window.ClosePanelButton)
	T.SafeCall(dressTable, window, content, content.ScrollCategories, content.ScrollBox, content.ScrollBar, FOOT)
	T.SafeCall(T.Talk.Tabs, window, window.Tabs)
end

local function dressResults(window)
	local content = window.content
	T.SafeCall(dressFrame, window, window.CloseButton)
	-- The way out stands below the table, in the room the game keeps for it.
	T.SafeCall(dressTable, window, content, content.scrollCategories, content.scrollBox, content.scrollBar, 55)
	T.SafeCall(T.Talk.Tabs, window, window.Tabs)
	Look.Button(window.buttonContainer.leaveButton, "nightPrimary", "night", 12)
end

-- ---------------------------------------------------------------------------
-- The map of the battlefield
-- ---------------------------------------------------------------------------

-- EDGE: how much of the card shows around the map. PILL: the tab, which the game keeps 32 high.
local EDGE, PILL = 4, 24

local function dressMap()
	local map, tab = _G.BattlefieldMapFrame, _G.BattlefieldMapTab
	local border = map.BorderFrame
	Look.Hide(border)
	-- The game's border lies above the map, so the card hangs on the window itself.
	local spot = CreateFrame("Frame", nil, map)
	spot:SetPoint("TOPLEFT", map.ScrollContainer, "TOPLEFT", -EDGE, EDGE)
	spot:SetPoint("BOTTOMRIGHT", map.ScrollContainer, "BOTTOMRIGHT", EDGE, -EDGE)
	spot:SetFrameLevel(map:GetFrameLevel())
	local card = Look.Card(spot, 8, map)
	-- The player sets how strong the map is, and the game gives that to its border.
	local function follow()
		card:SetAlpha(border:GetAlpha())
	end
	hooksecurefunc(map, "RefreshAlpha", follow)
	follow()

	local close = border.CloseButton
	dressClose(close, "TOPRIGHT", map.ScrollContainer, "TOPRIGHT", -EDGE, -EDGE)
	-- It lies on the map, so it needs a ground.
	Look.Shape(close, "night", CLOSE / 2)

	Look.Hide(tab)
	local pill = CreateFrame("Frame", nil, tab)
	pill:SetPoint("LEFT")
	pill:SetPoint("RIGHT")
	pill:SetHeight(PILL)
	Look.Card(pill, PILL / 2, tab)
	Look.Press(tab, Look.Light(tab, PILL / 2, pill))
	tab:SetNormalFontObject(Look.Font("onNight", SMALL))
	place(tab.Text, "CENTER")
end

-- ---------------------------------------------------------------------------
-- Start
-- ---------------------------------------------------------------------------

HUD.Part(function()
	if not T.Settings.Get("scoreboard.on") then
		return
	end
	if _G.PVPMatchScoreboard then
		T.SafeCall(dressScoreboard, _G.PVPMatchScoreboard)
	end
	if _G.PVPMatchResults then
		T.SafeCall(dressResults, _G.PVPMatchResults)
	end
	EventUtil.ContinueOnAddOnLoaded("Blizzard_BattlefieldMap", function()
		T.SafeCall(dressMap)
	end)
end)
