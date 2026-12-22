--[[-----------------------------------------------------------------------------
	The window of the player's Legacy (rewards, challenges and the tree), and the two dressing
	rooms: the large one and the small one beside another window. The game fills them.
	Legacy points are spent by a click on the tree. The tree keeps its look and gets nothing of
	ours, as the talents: its colors say what can be learned.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, CreateFrame

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- The corners of a card in a list and of a line in it, and the size of an icon in a button.
local CARD, ROW, SIGN = 12, 12, 20

-- ---------------------------------------------------------------------------
-- Parts
-- ---------------------------------------------------------------------------

local function lit(text)
	text:SetTextColor(Theme.Color("onNight"))
end

local function quiet(text)
	text:SetTextColor(Theme.Color("onNightVariant"))
end

-- The game says with white and grey what is done. Its grey is too dark on our cards.
local function shade(text, done)
	Theme.Bind(text, done and lit or quiet)
end

local function paintFill(fill)
	fill:SetVertexColor(Theme.Color("nightFill"))
end

-- high: the game holds these bars by their corners, so they tell no height before they are seen.
local function dressBar(bar, track, high)
	local fill = bar:GetStatusBarTexture()
	Look.Hide(bar, fill)
	fill:SetTexture(WHITE)
	Theme.Bind(fill, paintFill)
	Look.Shape(bar, track, high / 2)
	local mask = Media.Clip(fill, bar)
	if mask then
		Media.Round(mask, high / 2)
	end
	Look.Words(bar.Text, "onNight", true, 11)
	bar.Text:SetShadowColor(0, 0, 0, 0.8)
	bar.Text:SetShadowOffset(1, -1)
end

-- The game's shield with the number of points. It is the sign of this currency, so it stays.
local function dressShield(shield)
	T.Social.Words(shield.Points, "onNight", true)
end

-- ---------------------------------------------------------------------------
-- The rewards
-- ---------------------------------------------------------------------------

-- INSET: the cards of the game overlap, ours lie apart. BADGE: the pill with the points.
local INSET, BADGE_W, BADGE_H = 8, 44, 24
local ARROWS = { LeftButton = "chevron_left", RightButton = "chevron_right", JumpLeftButton = "arrow_back", JumpRightButton = "arrow_forward" }

-- Card -> its shape and the pill behind the points.
local cards, badges = {}, {}

local function dressReward(card)
	for _, key in ipairs({ "RewardCardBG", "Highlight", "LevelSquare", "IconBorder" }) do
		card[key]:SetAlpha(0)
	end
	local shape, body = T.Social.Behind(card, "nightRaised", CARD)
	body:SetPoint("TOPLEFT", INSET, 0)
	body:SetPoint("BOTTOMRIGHT", -INSET, 0)
	cards[card] = shape
	Look.Light(card, CARD, body)
	badges[card] = Look.Shape(card, "nightLine", BADGE_H / 2, "ARTWORK")
	Look.Place(badges[card], BADGE_W, BADGE_H, card.Level)
	Look.Picture(card.Icon, card)
	Look.Sign(card.EarnedCheckmark)
	T.Social.Face(card.Level, true, 14)
	T.Social.Face(card.RewardName, true, 14)
end

local function refreshReward(card)
	if not cards[card] then
		dressReward(card)
	end
	-- The game shows its check mark on what the player has.
	local has = card.EarnedCheckmark:IsShown()
	T.Controls.Paint(badges[card], has and "nightContainer" or "nightLine")
	shade(card.Level, has)
	shade(card.RewardName, has)
end

local function refreshTrack(page)
	for _, card in ipairs(page.LegacyRewardProgressFrame:GetElements() or {}) do
		-- The game fills only the cards it shows.
		if card.RewardCardBG:GetAtlas() then
			refreshReward(card)
		end
	end
end

local function dressTrack(page)
	page.Background:SetAlpha(0)
	page.ProgressBarBackground:SetAlpha(0)
	T.Social.Words(page.Points, "onNight", true)
	T.Social.Words(page.PointsLabel, "onNightVariant")
	dressBar(page.LegacyRewardProgressBar, "nightRaised", 9)
	local track = page.LegacyRewardProgressFrame
	for key, icon in pairs(ARROWS) do
		local button = track[key]
		-- 22 wide in the game, too small to hit well.
		button:SetSize(24, key:find("Jump") and 24 or 34)
		Look.IconButton(button, icon, key:find("Jump") and 16 or 24, 12)
	end
	-- Side by side they would reach over the edge of the window.
	track.JumpLeftButton:ClearAllPoints()
	track.JumpLeftButton:SetPoint("TOP", track.LeftButton, "BOTTOM", 0, -4)
	track.JumpRightButton:ClearAllPoints()
	track.JumpRightButton:SetPoint("TOP", track.RightButton, "BOTTOM", 0, -4)
	hooksecurefunc(page, "OnTrackUpdate", refreshTrack)
	refreshTrack(page)
end

-- ---------------------------------------------------------------------------
-- The challenges
-- ---------------------------------------------------------------------------

local pills, folds = {}, {}

-- The game sets the color of the words each time the pointer comes or goes.
local function refreshCategory(row)
	local chosen = row.selected and true or false
	local font = Look.Font(chosen and "onNight" or "onNightVariant", 14)
	pills[row]:SetShown(chosen)
	row:SetNormalFontObject(font)
	row:SetHighlightFontObject(font)
	row.ButtonText:SetTextColor(Theme.Color(chosen and "onNight" or "onNightVariant"))
end

local function refreshFold(button)
	Look.SetIcon(folds[button], Look.Shows(button.Icon, "common-button-list-plus") and "keyboard_arrow_down" or "keyboard_arrow_up")
end

local function dressCategory(row)
	Look.Hide(row, row.NotificationIcon)
	row.ButtonText:SetWordWrap(false)
	pills[row] = Look.Shape(row, "nightContainer", ROW)
	Look.Press(row, Look.Light(row, ROW))
	local fold = row.CollapseButton
	Look.Hide(fold)
	folds[fold] = Look.Glyph(fold, "keyboard_arrow_up", 18, "onNightVariant")
	folds[fold]:SetPoint("CENTER")
	hooksecurefunc(fold, "UpdateCollapsedState", refreshFold)
	refreshFold(fold)
	hooksecurefunc(row, "CheckHighlightTitle", refreshCategory)
	refreshCategory(row)
end

local function dressCategories(list)
	local filter, search = list.FilterDropdown, list.SearchBox
	T.Social.Words(list.NoResultsText, "onNightVariant")
	Look.Dropdown(filter)
	filter:SetHeight(24)
	-- It ends where the rows end, and both are as high as each other.
	filter:ClearAllPoints()
	filter:SetPoint("TOPRIGHT", -20, -3)
	filter.Text:ClearAllPoints()
	filter.Text:SetPoint("LEFT", 12, 0)
	Look.IconButton(filter.ResetButton, "close", 12)
	search:ClearAllPoints()
	search:SetPoint("TOPLEFT", 8, -3)
	search:SetPoint("BOTTOMRIGHT", filter, "BOTTOMLEFT", -8, 0)
	T.Social.Search(search, 24, 12)
	Look.Rows(list, dressCategory)
end

local marks = {}

local function refreshMark(row)
	local mark = marks[row]
	mark:SetShown(row.PlusMinus:IsShown())
	Look.SetIcon(mark, row.collapsed and "keyboard_arrow_down" or "keyboard_arrow_up")
end

local shared = {}

local function refreshChallenge(row)
	-- Open cards are as readable as finished ones.
	local bright = row.completed or row.SelectedOverlay:IsShown()
	shade(row.Label, bright)
	shade(row.Description, bright)
	shade(row.HiddenDescription, bright)
	shared[row]:SetShown(row.accountWide and true or false)
end

local PAPER = { "Background", "BackgroundMiddle", "BackgroundTop", "BackgroundBottom", "TitleBar", "PlusMinus" }

local function dressChallenge(row)
	for _, key in ipairs(PAPER) do
		row[key]:SetAlpha(0)
	end
	T.Social.Behind(row, "nightRaised", CARD)
	Look.Reuse(row.SelectedOverlay, "nightContainer", CARD, row)
	Look.Press(row, Look.Light(row, CARD))

	-- A long name ends before the shield.
	T.Social.Face(row.Label, true)
	row.Label:SetPoint("RIGHT", row, "RIGHT", -110, 0)
	row.Label:SetJustifyH("LEFT")
	row.Label:SetWordWrap(false)
	T.Social.Face(row.Description)
	T.Social.Face(row.HiddenDescription)
	marks[row] = Look.Glyph(row, "keyboard_arrow_down", 18, "onNightVariant")
	marks[row]:SetPoint("CENTER", row.PlusMinus)
	-- The game's ribbon is blue where the whole account shares the challenge.
	shared[row] = Look.Glyph(row, "groups", 18, "onNightVariant")
	shared[row]:SetPoint("RIGHT", row, "TOPRIGHT", -84, -30)

	local icon, shield = row.Icon, row.Shield
	icon.frame:SetAlpha(0)
	icon.texture:RemoveMaskTexture(icon.TextureMask)
	Look.Picture(icon.texture, icon)
	dressShield(shield)
	shield.CheckBackground:SetAlpha(0)
	Look.Sign(shield.Check)
	T.Social.Words(shield.DateCompleted, "onNightVariant")
	T.Social.Check(row.Tracked)
	row.Tracked.Text:SetPoint("RIGHT", row.Tracked, "LEFT", -4, 0)

	hooksecurefunc(row, "RefreshStateArt", refreshChallenge)
	hooksecurefunc(row, "UpdatePlusMinusTexture", refreshMark)
end

local function eachChallenge(row)
	refreshChallenge(row)
	refreshMark(row)
end

local steps = {}

local function refreshSteps(list)
	for step in list.criteriaPool:EnumerateActive() do
		if not steps[step] then
			steps[step] = true
			Look.Reuse(step.Background, "night", 8, step)
			Look.Sign(step.Check)
			T.Social.Face(step.Name)
			step.ProgressBarBackground:SetAlpha(0)
			dressBar(step.ProgressBar, "night", 13)
		end
		shade(step.Name, step.Check:IsShown())
	end
end

local function dressChallenges(page)
	page.Background:SetAlpha(0)
	Look.Hide(page.VerticalDivider)
	local summary = page.LegacyChallengePointSummary
	summary.ProgressBarBackground:SetAlpha(0)
	dressBar(summary.PointsBar, "nightRaised", 13)
	dressShield(summary.Shield)
	T.SafeCall(dressCategories, page.CategoryList)
	Look.Rows(page.DetailPane, dressChallenge, eachChallenge)
	local list = _G.LegacyChallengeObjectives
	hooksecurefunc(list, "Display", refreshSteps)
	refreshSteps(list)
end

-- ---------------------------------------------------------------------------
-- The tree
-- ---------------------------------------------------------------------------

-- Around one of the round pictures at the side. The game stacks them 82 apart.
local SPOT = 76

local function dressTreeButton(button)
	button.Background:SetAlpha(0)
	button.Ring:SetAlpha(0)
	button.HighlightTexture:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, button)
	spot:SetSize(SPOT, SPOT)
	spot:SetPoint("CENTER")
	Look.Reuse(button.SelectedGlow, "nightContainer", T.Character.RADIUS, spot)
	Look.Press(button, Look.Light(button, T.Character.RADIUS, spot))
end

local function dressTree(page)
	local C, tree = T.Character, page.LegacyTreeTraitPanel
	page.Background:SetAlpha(0)
	Look.Hide(page.VerticalDivider)
	local panel = C.Panel(page, 0, 0, 0, 0)
	panel:SetPoint("TOPLEFT", 140, -72)
	panel:SetPoint("BOTTOMRIGHT", -C.EDGE, C.EDGE)
	for _, button in ipairs(page.LegacyTreeSelectionPanel.treeButtons) do
		dressTreeButton(button)
	end

	-- Where the points stand on the page of the challenges, clear of the title.
	local summary = page.LegacyTreePointSummary
	summary:ClearAllPoints()
	summary:SetPoint("TOPLEFT", 276, -21)
	summary.Border:SetAlpha(0)
	T.Social.Words(summary.AvailablePointsLabel, "onNight")
	summary.AvailablePointsLabel:SetPoint("LEFT", 24, -6)
	dressShield(summary.Shield)

	local icon, spent = tree.SelectedTreeIcon, tree.SpentPointsFrame
	icon.Ring:SetAlpha(0)
	icon.HighlightTexture:SetAlpha(0)
	T.Social.Words(icon.SelectedTreeLabel, "onNight", true)
	spent.Background:SetAlpha(0)
	Look.Place(Look.Shape(spent, "nightContainer", 14), 40, 28, spent)
	T.Social.Words(spent.Text, "onNight", true, 16)

	Look.Button(tree.ApplyButton, "nightPrimary", "night", 12)
	-- The yellow light around it says the same as its color.
	Look.HideInside(tree.ApplyButton)
	Look.IconButton(tree.ResetButton, "restart_alt", SIGN)
	Look.IconButton(tree.UndoButton, "undo", SIGN)
	T.Social.Search(tree.SearchBox, 30, 12)
	-- In the row of the close button, and clear of it.
	tree.SearchBox:ClearAllPoints()
	tree.SearchBox:SetPoint("RIGHT", page, "TOPRIGHT", -40, -29)
end

-- ---------------------------------------------------------------------------
-- The window of the Legacy
-- ---------------------------------------------------------------------------

local ICONS = { "star", "flag", "extension" }

local function dressTabs(window)
	local tabs = window.Tabs
	for i, tab in ipairs(tabs) do
		local spot = T.Social.Tab(tab, ICONS[i] or "more_vert", tab.SelectedTexture, tab.HighlightTexture, 2)
		Look.Reuse(tab.TabGlow, "nightPrimary", 16, spot, 0)
	end
	local rail = T.Social.Rail(window)
	rail:SetPoint("TOP", tabs[1], "TOP", 2, 4)
	rail:SetPoint("BOTTOM", tabs[#tabs], "BOTTOM", 2, -4)
	rail:Show()
end

local function dressFrame(window)
	local C = T.Character
	window.NineSlice:SetAlpha(0)
	Look.Hide(window)
	Look.Card(window, C.RADIUS)
	T.Social.Title(window, C.WORDS, 29)
	-- The titles are longer in other languages, and the points begin here.
	window.TitleContainer.TitleText:SetPoint("RIGHT", window, "TOPLEFT", 244, -29)
	-- A shield, not a round picture, so the mask of the game would cut its corners.
	local sign = window.PortraitContainer
	sign.portrait:RemoveMaskTexture(sign.CircleMask)
	sign.portrait:SetSize(C.PORTRAIT * 45 / 62, C.PORTRAIT)
	sign.portrait:ClearAllPoints()
	sign.portrait:SetPoint("CENTER", window, "TOPLEFT", C.EDGE + C.PORTRAIT / 2, -29)
end

local function dressLegacy()
	local window = _G.LegacySystemFrame
	T.SafeCall(dressFrame, window)
	T.SafeCall(dressTabs, window)
	T.SafeCall(dressTrack, window.RewardTrackPage)
	T.SafeCall(dressChallenges, window.ChallengesPage)
	T.SafeCall(dressTree, window.TreePage)
end

-- ---------------------------------------------------------------------------
-- The dressing rooms
-- ---------------------------------------------------------------------------

local CONTROLS = { zoomInButton = "zoom_in", zoomOutButton = "zoom_out", rotateLeftButton = "undo", rotateRightButton = "redo", resetButton = "restart_alt" }
local ROOM = { "BGTopLeft", "BGTopRight", "BGBottomLeft", "BGBottomRight" }
-- FOOT: from the edge of the window to the room above the buttons, which are 22 high.
local FOOT, HEAD = 38, 64
-- What the game's picture of a side panel leaves free around the part that is seen, and the gap
-- between our card there and the window.
local SIDE = 4

-- The game sets the pictures of the room again and leaves their strength alone.
local function dressScene(scene, host)
	for _, key in ipairs(ROOM) do
		if host[key] then
			host[key]:SetAlpha(0)
		end
	end
	for key, icon in pairs(CONTROLS) do
		T.Gear.ModelButton(scene.ControlFrame[key], icon)
	end
end

local slots = {}

-- The game writes an empty or missing piece in a faint grey. Its picture is dimmed as well, so
-- the words may be readable.
local function refreshSlot(slot)
	local name = slot.Name
	local r, g, b = name:GetTextColor()
	if r < 0.6 and r == g and g == b then
		name:SetAlpha(1)
		Theme.Bind(name, quiet)
	else
		Look.Calm(name)
	end
end

local function dressSlots(panel)
	for slot in panel.slotPool:EnumerateActive() do
		if not slots[slot] then
			slots[slot] = true
			-- The color of the name says the quality as well.
			slot.IconBorder:SetAlpha(0)
			Look.Picture(slot.Icon, slot)
			T.Social.Face(slot.Name)
			hooksecurefunc(slot, "SetDetails", refreshSlot)
		end
		refreshSlot(slot)
	end
end

local function dressSetRow(row)
	row.BackgroundTexture:SetAlpha(0)
	row.IconBorder:SetAlpha(0)
	Look.Picture(row.Icon, row)
	Look.Reuse(row.SelectedTexture, "nightContainer", CARD, row)
	-- The game draws it over the icon.
	row.SelectedTexture:SetDrawLayer("BACKGROUND")
	Look.Relight(row.HighlightTexture, CARD, row)
	T.Social.Face(row.ItemName)
	T.Social.Words(row.ItemSlot, "onNightVariant")
end

-- One of the panels beside the window: the card lies where the game's picture had its hole.
local function sideCard(panel, left, top, right, bottom)
	Look.Hide(panel)
	local spot = CreateFrame("Frame", nil, panel)
	spot:SetPoint("TOPLEFT", left, -top)
	spot:SetPoint("BOTTOMRIGHT", -right, bottom)
	spot:SetFrameLevel(panel:GetFrameLevel())
	Look.Card(spot, T.Character.RADIUS)
end

local function dressSides(window)
	local details, sets = window.CustomSetDetailsPanel, window.SetSelectionPanel
	sideCard(details, 6, 19, 11, 9)
	sideCard(sets, 9, 22, 6, 7)
	hooksecurefunc(details, "Refresh", dressSlots)
	dressSlots(details)
	T.Social.Face(sets.SetName, true)
	Look.Rows(sets, dressSetRow)
	-- The game places them by the size of the window. Ours start at its top.
	local function place()
		details:SetPoint("TOPLEFT", window, "TOPRIGHT", SIDE - 6, 19)
		sets:SetPoint("TOPLEFT", window, "TOPRIGHT", SIDE - 9, 22)
	end
	hooksecurefunc(window, "ConfigureSize", place)
	place()
end

local function dressRoom(window)
	local C, scene = T.Character, window.ModelScene
	T.Spells.Frame(window, 64)
	Look.Hide(window.Inset)
	window.Inset.NineSlice:SetAlpha(0)
	local sizes = window.MaximizeMinimizeFrame
	-- The game holds both by their corners only, so they tell no height before they are seen.
	Look.IconButton(sizes.MaximizeButton, "add", 16, 12)
	Look.IconButton(sizes.MinimizeButton, "remove", 16, 12)

	scene:SetPoint("TOPLEFT", C.EDGE, -HEAD)
	scene:SetPoint("BOTTOMRIGHT", -C.EDGE, FOOT)
	C.Panel(window, C.EDGE, -HEAD, -C.EDGE, FOOT)
	dressScene(scene, scene)

	local sets = window.CustomSetDropdown
	T.Social.Dropdown(sets)
	T.Social.Button(sets.SaveButton)
	Look.IconButton(window.ToggleCustomSetDetailsButton, "checkroom", SIGN)

	-- The small window has room for the three with 4 between them, once the first is narrower.
	local cancel, reset, link = _G.DressUpFrameCancelButton, window.ResetButton, window.LinkButton
	for _, button in ipairs({ cancel, reset, link }) do
		T.Social.Button(button)
		button:ClearAllPoints()
	end
	cancel:SetPoint("BOTTOMRIGHT", -C.EDGE, C.EDGE)
	reset:SetPoint("RIGHT", cancel, "LEFT", -4, 0)
	link:SetPoint("BOTTOMLEFT", C.EDGE, C.EDGE)
	link:SetWidth(150)
end

-- Beside the auction house and others. It has no title.
local function dressSideRoom(window)
	local C, scene, close = T.Character, window.ModelScene, _G.SideDressUpFrameCloseButton
	Look.Hide(window)
	Look.Card(window, C.RADIUS)
	scene:SetPoint("TOPLEFT", C.EDGE, -C.EDGE)
	scene:SetPoint("BOTTOMRIGHT", -C.EDGE, FOOT)
	C.Panel(window, C.EDGE, -C.EDGE, -C.EDGE, FOOT)
	dressScene(scene, window)
	-- The close button lies in the corner of the room, so the others stand at its foot.
	scene.ControlFrame:ClearAllPoints()
	scene.ControlFrame:SetPoint("BOTTOM", 0, C.EDGE)
	Look.IconButton(close, "close", 16)
	close:ClearAllPoints()
	close:SetPoint("TOPRIGHT", -C.EDGE - 4, -C.EDGE - 4)
	T.Social.Button(window.ResetButton)
	window.ResetButton:ClearAllPoints()
	window.ResetButton:SetPoint("BOTTOM", 0, C.EDGE)
end

HUD.Part(function()
	if not T.Settings.Get("legacy.on") then
		return
	end
	if _G.LegacySystemFrame then
		dressLegacy()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_LegacySystem", dressLegacy)
	end
	local room, side = _G.DressUpFrame, _G.SideDressUpFrame
	if room then
		T.SafeCall(dressRoom, room)
		T.SafeCall(dressSides, room)
	end
	if side then
		T.SafeCall(dressSideRoom, side)
	end
end)
