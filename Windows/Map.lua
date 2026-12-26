--[[-----------------------------------------------------------------------------
	The game's world map with the quest log beside it, and the window with a single quest.
	The map itself, its pins and what feeds them are never touched, nor are its functions
	called: a mistake there breaks the map in combat. Ours are the frame around it, the path
	of zones, the few buttons over the map, and the quests.
	The texts of a quest are lent: the game shows the same ones when someone offers a quest.
	So they look like ours only in here, and are given back when the game moves them.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, L = T.HUD, T.Look, T.Media, T.Theme, T.L
local ipairs, hooksecurefunc, CreateFrame, setmetatable = ipairs, hooksecurefunc, CreateFrame, setmetatable

-- In the units of the window. LINE: the middle of the title and of the buttons beside it. BARE,
-- BESIDE: where the title begins without and with the round picture, as the path below it does.
local LINE, BARE, BESIDE, SMALL = -14, 10, 66, 24
-- PATH: the corners of the path. TOOLS: the middle of the search box, which is that of the path.
-- TOP: where the list begins, so that its panel is as high as the map. All below the quest log.
local PATH, TOOLS, TOP = 16, -16.5, -44
-- The discs over the map, the corners of a row, and the sizes of the words.
local DISC, ROW, HEAD, WORDS = 28, 8, 13, 12
-- The corners of the box that tracks a quest, as in Look.Check.
local CHECK = 2

local function weak()
	return setmetatable({}, { __mode = "k" })
end

-- A shape on a spot of its own, because its place would count its scale as well.
local function addShape(host, role, radius, left, top, right, bottom)
	local spot = CreateFrame("Frame", nil, host)
	spot:SetPoint("TOPLEFT", left, top)
	spot:SetPoint("BOTTOMRIGHT", right, bottom)
	spot:SetFrameLevel(host:GetFrameLevel())
	return Look.Shape(spot, role, radius)
end

-- ---------------------------------------------------------------------------
-- The frame around it
-- ---------------------------------------------------------------------------

-- The large map has no round picture at the top left.
local function placeTitle()
	local border = _G.WorldMapFrame.BorderFrame
	local title = border.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint("LEFT", border, "TOPLEFT", border.PortraitContainer.portrait:IsShown() and BESIDE or BARE, LINE)
	title:SetPoint("RIGHT", border.Tutorial, "LEFT", -8, 0)
end

local function dressFrame(window)
	local C, border = T.Character, window.BorderFrame
	border.NineSlice:SetAlpha(0)
	Look.Hide(border, border.Underlay)
	-- The game hangs the background on the window itself, below the map.
	border.Bg:SetAlpha(0)
	T.Talk.MapCard(window)

	C.Portrait(border)
	local close, sizes, help = border.CloseButton, border.MaximizeMinimizeFrame, border.Tutorial
	close:SetSize(SMALL, SMALL)
	close:ClearAllPoints()
	close:SetPoint("RIGHT", border, "TOPRIGHT", 0, LINE)
	Look.IconButton(close, "close", 16)
	sizes:SetSize(SMALL, SMALL)
	-- These two take their size from the frame around them, and the game does not know it yet.
	Look.IconButton(sizes.MaximizeButton, "open_with", 16, SMALL / 2)
	Look.IconButton(sizes.MinimizeButton, "remove", 16, SMALL / 2)
	-- The game animates the pictures of its help button, so they are emptied. The mouse only
	-- counts in the middle of the large button, which is all of the small one.
	HUD.Strip(help)
	help:SetHitRectInsets(0, 0, 0, 0)
	help:SetSize(SMALL, SMALL)
	help:ClearAllPoints()
	help:SetPoint("RIGHT", sizes, "LEFT", -1, 0)
	Look.IconButton(help, "help", 16)

	local title = border.TitleContainer.TitleText
	title:SetJustifyH("LEFT")
	title:SetHeight(C.TITLE + 4)
	Look.Words(title, "onNight", true, C.TITLE)
	placeTitle()
	hooksecurefunc(window, "Minimize", placeTitle)
	hooksecurefunc(window, "Maximize", placeTitle)
end

-- ---------------------------------------------------------------------------
-- The path of zones
-- ---------------------------------------------------------------------------

local crumbs = weak()

local function dressCrumb(button)
	if crumbs[button] then
		return
	end
	crumbs[button] = true
	Look.Hide(button)
	button:SetNormalFontObject(Look.Font("onNightVariant", WORDS))
	button:SetHighlightFontObject(Look.Font("onNight", WORDS))
	-- The last one is where the map is, and cannot be clicked.
	button:SetDisabledFontObject(Look.Font("onNight", WORDS))
	-- The buttons lie partly over each other, so the light only goes around the words.
	local spot = CreateFrame("Frame", nil, button)
	spot:SetPoint("LEFT", button.text, "LEFT", -6, 0)
	spot:SetPoint("RIGHT", button.text, "RIGHT", 6, 0)
	spot:SetHeight(SMALL)
	Look.Press(button, Look.Light(button, SMALL / 2, spot))
	local menu = button.MenuArrowButton
	if menu then
		Look.Glyph(button, "chevron_right", 16, "onNightVariant"):SetPoint("CENTER", button, "LEFT", 7, 0)
		-- The game shows two of its pictures again under the pointer.
		HUD.Strip(menu)
		Look.IconButton(menu, "arrow_drop_down", 18, SMALL / 2)
	end
end

local function dressPath(window)
	local bar = window.NavBar
	Look.Hide(bar)
	Look.Hide(bar.overlay)
	addShape(bar, "nightRaised", PATH, 0, 0, 0, 0)
	-- Shown instead of the first zones when the path is too long.
	local more = Look.IconButton(bar.overflow, "more_vert", 18)
	more:ClearAllPoints()
	more:SetPoint("CENTER", bar.overflow, "LEFT", 15, 0)
	for _, button in ipairs(bar.navList) do
		dressCrumb(button)
	end
	hooksecurefunc("NavBar_AddButton", function(self)
		if self == bar then
			dressCrumb(bar.navList[#bar.navList])
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Over the map
-- ---------------------------------------------------------------------------

-- A round button that lies on the map itself.
local function dressDisc(button, icon)
	local glyph = Look.IconButton(button, icon, 18, DISC / 2)
	Look.Place(Look.Shape(button, "night", DISC / 2), DISC, DISC, button)
	return glyph
end

local function dressOverlays(window)
	-- The list of floors has no name. The game makes it first, and it is the only one with a text.
	for _, frame in ipairs(window.overlayFrames) do
		if frame.Arrow and frame.Background and frame.Text then
			Look.Dropdown(frame)
			break
		end
	end
	local filter, pin, side = window.WorldMapTrackingOptionsButton, window.WorldMapTrackingPinButton, window.SidePanelToggle
	if filter then
		Look.IconButton(filter, "tune", 18)
		local reset = filter.ResetButton
		Look.IconButton(reset, "close", 12)
		Look.Place(Look.Shape(reset, "nightLine", 8), 16, 16, reset)
		-- On the corner of the button, so that its icon stays whole.
		reset:ClearAllPoints()
		reset:SetPoint("CENTER", filter, "TOPRIGHT", -2, -2)
	end
	if pin then
		local glyph = dressDisc(pin, "location_on")
		hooksecurefunc(pin, "SetActive", function(_, active)
			T.Controls.Paint(glyph, active and "nightPrimary" or "onNightVariant")
		end)
	end
	if side then
		dressDisc(side.OpenButton, "chevron_right")
		dressDisc(side.CloseButton, "chevron_left")
	end
end

-- Where the player is on the shown map, and what the pointer is on. Only while the map is open.
local function addCoordinates(window)
	local canvas, spot = window.ScrollContainer, CreateFrame("Frame", nil, window)
	spot:SetFrameStrata("HIGH")
	spot:SetPoint("BOTTOM", canvas, "BOTTOM", 0, 8)
	spot:SetHeight(SMALL)
	spot:SetAlpha(0.9)
	Look.Shape(spot, "night", SMALL / 2)
	local label = spot:CreateFontString(nil, "OVERLAY")
	label:SetPoint("CENTER")
	Look.Words(label, "onNight", false, 12)
	-- The game shows the same at the lower left (WorldMapCoordsPanelTemplate). It has no name, and its state is
	-- the game's, so it only becomes invisible.
	local theirs
	for _, frame in ipairs(window.overlayFrames or {}) do
		if frame.PlayerCoords and frame.CursorCoords then
			theirs = frame
			break
		end
	end
	local ticker, shown
	local function tick()
		local map, words = window:GetMapID(), ""
		local place = map and C_Map.GetPlayerMapPosition(map, "player")
		if place then
			local x, y = place:GetXY()
			if not issecretvalue(x) and x > 0 and y > 0 then
				words = L["You: %s"]:format(("%.1f, %.1f"):format(x * 100, y * 100))
			end
		end
		local pad = window.IsCanvasGamepadFocus and window:IsCanvasGamepadFocus()
		if pad or canvas:IsMouseOver() then
			local x, y
			if pad then
				x, y = window:GetNormalizedGamepadCursorPosition()
			else
				x, y = canvas:GetNormalizedCursorPosition()
			end
			words = words .. (words ~= "" and "    " or "") .. L["Pointer: %s"]:format(("%.1f, %.1f"):format(x * 100, y * 100))
		end
		if words == shown then
			return
		end
		shown = words
		label:SetText(words)
		spot:SetAlpha(words ~= "" and 0.9 or 0)
		spot:SetWidth(label:GetStringWidth() + 24)
	end
	local function update()
		local wanted = T.Settings.Get("worldmap.coords") and window:IsVisible()
		spot:SetShown(T.Settings.Get("worldmap.coords"))
		if theirs then
			theirs:SetAlpha(T.Settings.Get("worldmap.coords") and 0 or 1)
		end
		-- The size of the text can be another one now.
		shown = nil
		if wanted and not ticker then
			tick()
			ticker = C_Timer.NewTicker(0.1, tick)
		elseif ticker and not wanted then
			ticker:Cancel()
			ticker = nil
		end
	end
	window:HookScript("OnShow", update)
	window:HookScript("OnHide", update)
	T.Listen("HudChanged", update)
	update()
end

-- ---------------------------------------------------------------------------
-- The list of quests
-- ---------------------------------------------------------------------------

local heads, rows, steps = weak(), weak(), weak()

-- The game gives the words of a heading gray or white, for the pointer.
local function paintHead(head)
	head.ButtonText:SetTextColor(Theme.Color("onNight"))
end

local function dressHead(head)
	local fold = head.CollapseButton
	Look.Hide(head)
	Look.Hide(fold)
	Look.Shape(head, "nightLine", ROW)
	Look.Press(head, Look.Light(head, ROW))
	head:SetNormalFontObject(Look.Font("onNight", HEAD))
	head:SetHighlightFontObject(Look.Font("onNight", HEAD))
	head.ButtonText:SetShadowOffset(0, 0)
	local arrow = Look.Glyph(head, "keyboard_arrow_up", 18, "onNightVariant")
	arrow:SetPoint("CENTER", fold)
	heads[head] = arrow
	hooksecurefunc(head, "CheckHighlightTitle", paintHead)
end

-- The color of a title says how hard the quest is, and that of a step is made to fit it.
local function dressRow(row)
	rows[row] = true
	Look.Face(row.Text)
	Look.Face(row.TagText)
	Look.Relight(row.HighlightTexture, ROW, row)
	local box = row.Checkbox
	local mark = box.CheckMark
	Look.Hide(box, mark)
	Look.DrawBox(Look.Shape(box, "onNightVariant", CHECK), box, "onNightVariant", Media.MenuBox)
	Look.DrawBox(mark, box, "nightPrimary", Media.MenuTicked)
end

-- Runs often, also while the pointer moves over the map, so it makes nothing new.
local function refreshList()
	local list = _G.QuestScrollFrame
	for head in list.headerFramePool:EnumerateActive() do
		if not heads[head] then
			dressHead(head)
		end
		Look.SetIcon(heads[head], head.CollapseButton.collapsed and "keyboard_arrow_down" or "keyboard_arrow_up")
		-- The game lights its sign with a picture it sets again each time.
		head.CollapseButton:GetHighlightTexture():SetAlpha(0)
		paintHead(head)
	end
	for row in list.titleFramePool:EnumerateActive() do
		if not rows[row] then
			dressRow(row)
		end
	end
	for step in list.objectiveFramePool:EnumerateActive() do
		if not steps[step] then
			steps[step] = true
			Look.Face(step.Dash)
			Look.Face(step.Text)
		end
	end
end

local function dressList()
	local list = _G.QuestScrollFrame
	local log = _G.QuestMapFrame
	Look.Hide(list)
	list:SetPoint("TOPLEFT", 0, TOP)
	-- As far from the map as from the side of the card.
	addShape(list, "nightRaised", T.Character.PANEL, 5, 2, 25, -1)
	Look.Hide(list.BorderFrame)
	-- The game sets the strength of this shade again on every scroll.
	list.BorderFrame.Shadow:SetTexture(nil)
	Look.ScrollBar(list.ScrollBar)
	-- The game sets the size of the search box again and again, but not its place.
	local box, count, gear = list.SearchBox, _G.QuestLogCount, list.SettingsDropdown
	Look.Search(box, 20, 11)
	box:ClearAllPoints()
	box:SetPoint("LEFT", log, "TOPLEFT", 5, TOOLS)
	Look.Words(list.EmptyText, "onNightVariant")
	Look.Words(list.NoSearchResultsText, "onNightVariant")
	gear:SetSize(20, 20)
	gear:ClearAllPoints()
	gear:SetPoint("RIGHT", log, "TOPRIGHT", 3, TOOLS)
	Look.IconButton(gear, "settings", 16)

	local story = list.Contents.StoryHeader
	Look.Hide(story, story.HighlightTexture)
	addShape(story, "nightLine", ROW, 4, -8, -4, 4)
	Look.Relight(story.HighlightTexture, ROW, story)
	Look.Words(story.Text, "onNight", true)
	Look.Words(story.Progress, "onNightVariant")
	list.Contents.Separator.Divider:SetAlpha(0)

	-- How many quests there are. The game writes the numbers in white, or in red when full.
	Look.Hide(count)
	Look.Words(_G.QuestLogQuestCount, "onNightVariant")
	_G.QuestLogQuestCount:ClearAllPoints()
	_G.QuestLogQuestCount:SetPoint("RIGHT", gear, "LEFT", -4, 0)

	refreshList()
	hooksecurefunc("QuestLogQuests_Update", refreshList)
	T.Listen("ThemeChanged", refreshList)
end

-- ---------------------------------------------------------------------------
-- One quest
-- ---------------------------------------------------------------------------

-- The game's frame for the text of a quest -> which rewards it shows with it.
local places = {}
local named = weak()

-- The game's three buttons below a quest, with room between them.
local function placeButtons(host, left, right, y)
	local abandon, share, track = host.AbandonButton, host.ShareButton, host.TrackButton
	for _, button in ipairs({ abandon, share, track }) do
		Look.Button(button, "nightLine", "onNight", WORDS)
		button:ClearAllPoints()
	end
	abandon:SetPoint("BOTTOMLEFT", left, y)
	track:SetPoint("BOTTOMRIGHT", right, y)
	share:SetPoint("LEFT", abandon, "RIGHT", 6, 0)
	share:SetPoint("RIGHT", track, "LEFT", -6, 0)
end

local function dressReward(button)
	if button and button:IsShown() then
		if not named[button] then
			named[button] = true
			Look.Face(button.Name)
		end
		T.Talk.Large(button)
		T.Talk.RefreshLarge(button)
	end
end

-- The rewards beside the map, which no other window shows.
local function dressRewards()
	local small = _G.MapQuestInfoRewardsFrame
	for _, button in ipairs(small.RewardButtons) do
		dressReward(button)
	end
	dressReward(small.XPFrame)
	dressReward(small.MoneyFrame)
	for _, key in ipairs(T.QuestTexts.SINGLES) do
		dressReward(small[key])
	end
	for _, key in ipairs(T.QuestTexts.POOLS) do
		for button in small[key]:EnumerateActive() do
			dressReward(button)
		end
	end
	for header in small.spellHeaderPool:EnumerateActive() do
		if not named[header] then
			named[header] = true
			Look.Words(header, "onNightVariant")
		end
	end
end

local function shown(_, parent)
	if places[parent] then
		-- The large rewards belong to the window with a single quest. Their items keep the game's
		-- look there, with names that are light already.
		T.QuestTexts.Take(places, "onNight")
		if places[parent] == "small" and T.Talk then
			dressRewards()
		end
	else
		T.QuestTexts.Give(places)
	end
end

local function dressDetails()
	local details = _G.QuestMapFrame.DetailsFrame
	local rewards = details.RewardsFrameContainer.RewardsFrame
	for _, frame in ipairs({ details, details.BorderFrame, details.BackFrame, rewards }) do
		Look.Hide(frame)
	end
	addShape(details, "nightRaised", T.Character.PANEL, 5, -41, 25, 24)
	-- The rewards lie over the end of the text, so they need a card that hides it.
	addShape(rewards, "night", T.Character.PANEL, 5, 0, -4, 0)
	Look.Words(rewards.Label, "onNight", true)
	Look.ScrollBar(details.ScrollFrame.ScrollBar)
	Look.Button(details.BackFrame.BackButton, "nightLine", "onNight", WORDS)
	placeButtons(details, 5, 25, -4)
	for _, key in ipairs(T.QuestTexts.REWARDS) do
		Look.Words(_G.MapQuestInfoRewardsFrame[key], "onNightVariant")
	end
	places[details.ScrollFrame.Contents], places[rewards] = "text", "small"
end

-- The window with a single quest, which opens from the quest tracker.
local function dressPopup()
	local C, window = T.Character, _G.QuestLogPopupDetailFrame
	window.NineSlice:SetAlpha(0)
	Look.Hide(window)
	Look.Card(window, C.RADIUS)
	Look.Hide(window.Inset)
	window.Inset.NineSlice:SetAlpha(0)
	addShape(window, "nightRaised", C.PANEL, C.EDGE, -60, -C.EDGE, 32)
	-- A book on a disc, where other windows have their round picture. That one lies higher than
	-- the window, so it goes away, also if the game puts something in it.
	window.PortraitContainer.portrait:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("TOPLEFT", C.EDGE, -9)
	spot:SetSize(C.PORTRAIT, C.PORTRAIT)
	Look.Shape(spot, "nightContainer", C.PORTRAIT / 2)
	Look.Glyph(spot, "menu_book", 24, "onNight"):SetPoint("CENTER")
	T.Talk.Close(window)
	Look.ScrollBar(window.ScrollFrame.ScrollBar)

	local map = window.ShowMapButton
	Look.Hide(map)
	Look.Words(map.Text, "onNightVariant")
	Look.Press(map, Look.Light(map, map:GetHeight() / 2))
	Look.Glyph(map, "map", 20, "onNightVariant"):SetPoint("CENTER", map.Texture)

	placeButtons(window, C.EDGE, -C.EDGE, 6)
	places[window.ScrollFrame.ScrollChild] = "text"
end

local function followQuests()
	hooksecurefunc("QuestInfo_Display", shown)
	-- Items can arrive later than the page. The game then fills the button once more, and its
	-- colors bring its pictures back.
	if T.Talk then
		hooksecurefunc("SetItemButtonQuality", T.Talk.RefreshLarge)
		hooksecurefunc("SetItemButtonNameFrameVertexColor", T.Talk.RefreshLarge)
	end
	T.Listen("ThemeChanged", function()
		if T.QuestTexts.Holds(places) then
			T.QuestTexts.Take(places, "onNight")
		end
	end)
end

local function dress()
	local window = _G.WorldMapFrame
	if not (window and window.BorderFrame and T.Character) then
		return
	end
	-- Each part on its own: one that the game changes leaves the others alone.
	T.SafeCall(dressFrame, window)
	T.SafeCall(dressPath, window)
	T.SafeCall(dressOverlays, window)
	T.SafeCall(addCoordinates, window)
	T.SafeCall(dressList)
	T.SafeCall(dressDetails)
	T.SafeCall(dressPopup)
	followQuests()
end

HUD.Part(function()
	if not T.Settings.Get("worldmap.on") then
		return
	end
	if _G.WorldMapFrame then
		dress()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", dress)
	end
end)
