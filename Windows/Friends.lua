--[[-----------------------------------------------------------------------------
	The game's social window: friends, recent allies, quick join, requests, recruits and the
	raid, with the small windows beside it and the dialogs to add someone. On Forever this is
	SocialUIFrame; FriendsFrame is only what the game falls back to, and stays the game's.
	The buttons of raid members are protected: only their pictures and fonts are touched.
	Names can be hidden values, so nothing here reads a text.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Theme, Controls = T.HUD, T.Look, T.Theme, T.Controls
local ipairs, pairs, select, hooksecurefunc, CreateFrame = ipairs, pairs, select, hooksecurefunc, CreateFrame

-- CARD: the corners of a card in a list. ROW: those of a line in a list. TITLE and CLOSE: how far
-- down the middle of the title row is, and how large its button; the game's bar starts below.
local CARD, ROW, TITLE, CLOSE = 12, 8, 14, 22
-- The same rail as beside the character window.
local RAIL, PILL_W, PILL_H, PAGE, RAIL_CORNER = 60, 52, 32, 24, 16

-- ---------------------------------------------------------------------------
-- Parts that this window and the guild window share
-- ---------------------------------------------------------------------------

local Social = {}
T.Social = Social

-- The game's fonts bring a shadow, which stays when only the font changes. On our dark card it
-- makes the letters look smeared.
local function flat(text)
	text:SetShadowColor(0, 0, 0, 0)
	text:SetShadowOffset(0, 0)
end

function Social.Face(text, medium, size)
	Look.Face(text, medium, size)
	flat(text)
end

function Social.Words(text, role, medium, size)
	Look.Words(text, role, medium, size)
	flat(text)
end

function Social.Dropdown(button)
	Look.Dropdown(button)
	flat(button.Text)
end

function Social.Search(box, high, size)
	Look.Search(box, high, size)
	flat(box)
	flat(box.Instructions)
end

-- The buttons that finish a dialog are filled, all others are quiet.
local MAIN = { "Accept", "AcceptButton", "OkayButton", "SendButton", "SendRequestButton", "UpdateButton", "Apply", "ActionButton", "ContinueButton",
	"ConvertToRaidButton" }

function Social.Button(button, main)
	Look.Button(button, main and "nightPrimary" or "nightLine", main and "night" or "onNight", Look.SizeOf(button:GetFontString()))
end

-- Words that can be clicked, without a shape, as Material's text button.
function Social.TextButton(button)
	local size = Look.SizeOf(button:GetFontString())
	button:SetNormalFontObject(Look.Font("nightPrimary", size))
	Social.Words(button:GetFontString(), "nightPrimary", true)
end

-- Every text that lies on a frame itself.
function Social.Texts(frame)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("FontString") and region:GetFont() then
			Social.Face(region)
			Look.Calm(region)
		end
	end
end

-- A shape behind a row. It is a frame of its own, so that it grows with the row.
-- gap: how far it stays inside above and below. side: the same to the left and right.
function Social.Behind(row, role, radius, gap, side)
	local body = CreateFrame("Frame", nil, row)
	body:SetPoint("TOPLEFT", side or 0, -(gap or 0))
	body:SetPoint("BOTTOMRIGHT", -(side or 0), gap or 0)
	body:SetFrameLevel(row:GetFrameLevel())
	return Look.Shape(body, role, radius), body
end

function Social.Check(button)
	Look.Check(button)
	-- The game calls the label Text on some of its boxes.
	local label = button.Label or button.Text
	if label then
		Social.Face(label)
		Look.Calm(label)
	end
end

local function part(frame, child)
	local words = child.GetFontString and child:GetFontString()
	if child.Track and child.Back then
		Look.ScrollBar(child)
	elseif child.searchIcon then
		local high = child:GetHeight()
		Social.Search(child, high, Look.SizeOf(child))
	elseif child.Arrow then
		if child.Text then
			Social.Dropdown(child)
			if child.Label then
				Social.Face(child.Label)
				Look.Calm(child.Label)
			end
		else
			Social.Texts(child)
			Look.IconButton(child, "arrow_drop_down", 18)
		end
	elseif child.GetDisabledCheckedTexture and child:GetDisabledCheckedTexture() then
		Social.Check(child)
	elseif child:IsObjectType("EditBox") then
		if child.TopLeftBorder or child.Left and not child.Mid then
			Look.Field(child, 4, 4)
		end
	elseif child.TopLeftTex then
		-- A box for several lines. Its frame reaches a few units past it.
		Look.Hide(child)
		Social.Behind(child, "nightRaised", 4, -4, -4)
	elseif words and child.Left and (child.Middle or child.Center) then
		local main = false
		for _, key in ipairs(MAIN) do
			main = main or frame[key] == child
		end
		Social.Button(child, main)
	elseif words and child.MiddleMiddle then
		Social.Button(child)
	end
end

-- Dresses the texts and the known controls of a frame. deep: also of the plain frames in it,
-- but not of lists and their column headers, which come and go.
function Social.Parts(frame, deep)
	Social.Texts(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		part(frame, child)
		local kind = child:GetObjectType()
		if deep and child ~= frame.ScrollBox and not child.columnHeaders and (kind == "Frame" or kind == "ScrollFrame") then
			Social.Parts(child, deep)
		end
	end
end

-- Pictures that say something. Any other on such a frame is paper or a border.
local KEEP = { "Icon", "IconRing", "IconPreview", "IconPreviewRing", "PlayerIcon", "BattleNetIcon", "GuildBannerBackground", "GuildBannerShadow",
	"GuildBannerBorder", "GuildBannerEmblemLogo" }

function Social.Paper(frame)
	for _, region in ipairs({ frame:GetRegions() }) do
		local keep = not region:IsObjectType("Texture")
		for _, key in ipairs(KEEP) do
			keep = keep or frame[key] == region
		end
		if not keep then
			region:SetAlpha(0)
		end
	end
end

-- A window of its own. border: the game's frame that holds its pictures. Some of these windows
-- are as large as their children, so the card hangs on the border, which they leave out.
function Social.Dialog(window, border)
	Social.Paper(window)
	if border then
		Look.Hide(border)
		Look.Card(window, T.Character.RADIUS, border)
	else
		Look.Card(window, T.Character.RADIUS)
	end
	local close = window.CloseButton
	if close and not close.Left then
		Look.IconButton(close, "close", 16)
	end
	Social.Parts(window, true)
end

-- The title row of a window with a portrait. left: where the title starts.
function Social.Title(window, left, middle)
	local title = window.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", left, -middle)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -56, -middle)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	Social.Words(title, "onNight", true, T.Character.TITLE)
	local close = window.CloseButton
	close:SetSize(CLOSE, CLOSE)
	Look.IconButton(close, "close", 16)
	close:ClearAllPoints()
	close:SetPoint("CENTER", window, "TOPRIGHT", -T.Character.EDGE - CLOSE / 2, -middle)
end

-- The rail behind the tabs of a window, and what one tab looks like in it.
function Social.Rail(window)
	local rail = CreateFrame("Frame", nil, window)
	rail:SetFrameLevel(window:GetFrameLevel())
	rail:SetWidth(RAIL)
	Look.Shape(rail, "night", RAIL_CORNER)
	rail:Hide()
	return rail
end

local glyphs = {}

-- selected: the game's picture of the open page. shift: the pill beside the middle of the tab.
function Social.Tab(tab, icon, selected, light, shift)
	Look.Hide(tab)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", shift, 0)
	Look.Reuse(selected, "nightContainer", PILL_H / 2, spot)
	selected:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(light, PILL_H / 2, spot)
	glyphs[tab] = Look.Glyph(tab, icon, PAGE, "onNight")
	glyphs[tab]:SetPoint("CENTER", spot)
	return spot
end

-- The game sets size and crop of a picture each time its tab is selected, and always the same place.
local function refreshPicture(tab)
	tab.Icon:SetSize(PAGE, PAGE)
	tab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- A tab that keeps the game's picture, clipped like an item. shift: as above.
function Social.PictureTab(tab, shift)
	Look.Hide(tab, tab.Icon)
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetSize(PILL_W, PILL_H)
	spot:SetPoint("CENTER", shift, 0)
	Look.Reuse(tab.SelectedTexture, "nightContainer", PILL_H / 2, spot)
	-- The game draws the selected look above the icon; the pill belongs behind it.
	tab.SelectedTexture:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(tab.HighlightTexture, PILL_H / 2, spot)
	tab.Icon:RemoveMaskTexture(tab.Mask)
	Look.Picture(tab.Icon, tab)
	refreshPicture(tab)
	hooksecurefunc(tab, "SetChecked", refreshPicture)
end

function Social.TabIcon(tab, icon, usable)
	Look.SetIcon(glyphs[tab], icon)
	glyphs[tab]:SetAlpha(usable and 1 or Controls.DisabledContent)
end

-- ---------------------------------------------------------------------------
-- Cards of people
-- ---------------------------------------------------------------------------

-- The texts of a card and the font each takes its size from. That size follows the player's
-- choice for the size of texts, so it is looked up again when the card is filled.
local HEADER, BODY = "UserScaledFontHeader", "UserScaledFontBody"
local FRIEND = { FriendName = HEADER, Name = BODY, Level = BODY, Class = BODY, Location = BODY }
local ALLY = { Name = HEADER, Level = HEADER, Class = HEADER, MostRecentInteraction = BODY, Location = BODY }
local REQUEST = { RequestTimestamp = BODY, Name = HEADER, FriendType = BODY }
local RECRUIT = { Name = HEADER, CharacterName = BODY, InfoText = BODY }
local QUIET = { MostRecentInteraction = true, RequestTimestamp = true, FriendType = true, InfoText = true }

-- Row -> the shape behind it, and what its texts are.
local bodies, kinds = {}, {}

local function fitTexts(row)
	for key, font in pairs(kinds[row]) do
		local text = row[key]
		if text then
			local size = _G[font] and Look.SizeOf(_G[font])
			if size and size ~= select(2, text:GetFont()) then
				Social.Face(text, font == HEADER, size)
			end
			if not QUIET[key] then
				Look.Calm(text)
			end
		end
	end
end

-- The round button on a card: the light disc and the sign on it.
local discs, signs = {}, {}
-- What the game shows for a friend who is in a group already, whom the player can ask to join.
local GROUPED = { ["friends-icon-friendsingroup"] = true, ["friends-icon-friendsingroup-dis"] = true }

local function refreshAction(button)
	local usable = button:IsEnabled()
	Look.SetIcon(signs[button], GROUPED[(button.ActionIcon:GetAtlas() or ""):lower()] and "group" or "add")
	signs[button]:SetAlpha(usable and 1 or Controls.DisabledContent)
	Controls.Paint(discs[button], usable and "nightContainer" or "onNight", usable and 1 or Controls.DisabledContainer)
end

local function dressAction(button)
	Look.Hide(button)
	local radius = button:GetHeight() / 2
	discs[button] = Look.Shape(button, "nightContainer", radius)
	Look.Press(button, Look.Light(button, radius))
	signs[button] = Look.Glyph(button, "add", 20, "onNight")
	signs[button]:SetPoint("CENTER")
	hooksecurefunc(button, "RefreshIcon", refreshAction)
	Look.OnUse(button, refreshAction)
	refreshAction(button)
end

-- To call a recruit. The game's sign stays, because it wipes a cooldown over it.
local function dressSummon(button)
	Look.Hide(button, button.ActionIcon)
	local radius = button:GetHeight() / 2
	Look.Shape(button, "nightContainer", radius)
	Look.Press(button, Look.Light(button, radius))
end

-- The game hangs the dot for online on the corner of the card, and the texts on the dot. Moved
-- in, both make room for the dot before the name. INDENT: how far. DOT: from its middle to the name.
local INDENT, DOT = 14, 11

local function shiftPresence(row)
	local holder = row.PresenceHolder
	local _, _, _, x, y = holder:GetPoint()
	holder:SetPoint("CENTER", row, "TOPLEFT", x + INDENT, y)
end

local function dressPresence(row)
	local holder, icon = row.PresenceHolder, row.PresenceHolder.PresenceIcon
	icon:ClearAllPoints()
	icon:SetSize(holder:GetSize())
	icon:SetPoint("CENTER", row.FriendName or row.Name, "LEFT", -DOT, 0)
	-- The game places it again each time it fills the card, and measures the texts after that.
	hooksecurefunc(row, "LayoutScaledPresenceHolderAnchors", shiftPresence)
	shiftPresence(row)
end

local function dressCard(row, kind)
	kinds[row] = kind
	bodies[row] = Social.Behind(row, "nightRaised", CARD)
	row.Background:SetAlpha(0)
	Look.Relight(row:GetHighlightTexture(), CARD, row)
	for key, font in pairs(kind) do
		if row[key] then
			Social.Face(row[key], font == HEADER)
			if QUIET[key] then
				Social.Words(row[key], "onNightVariant")
			end
		end
	end
	if row.PresenceHolder then
		dressPresence(row)
	end
	if row.PartyButton then
		dressAction(row.PartyButton)
	end
	if row.RAFSummonButton then
		dressSummon(row.RAFSummonButton)
	end
	local accept, decline = row.AcceptButton, row.DeclineButton
	if accept then
		local radius = accept:GetHeight() / 2
		Look.Hide(accept)
		Look.Shape(accept, "nightPrimary", radius)
		local light = Look.Light(accept, radius)
		Controls.Paint(light, "night")
		Look.Press(accept, light)
		Social.Words(accept.Text, "night", true)
		Look.IconButton(decline, "close", 16)
	end
end

local arrows = {}

-- The game shows with its picture of a plus or a minus whether the group is folded.
local function refreshHeader(row)
	Look.SetIcon(arrows[row], Look.Shows(row.CollapseButton.Icon, "common-button-list-plus") and "keyboard_arrow_down" or "keyboard_arrow_up")
end

local function paintHeader(row)
	row.ButtonText:SetTextColor(Theme.Color("onNightVariant"))
end

local function dressHeader(row)
	Look.Hide(row)
	Look.Hide(row.CollapseButton)
	Look.Relight(row:GetHighlightTexture(), ROW, row)
	-- A button takes its font from an object each time its state changes.
	local font = Look.Font("onNightVariant", Look.SizeOf(row.ButtonText))
	row:SetNormalFontObject(font)
	row:SetHighlightFontObject(font)
	arrows[row] = Look.Glyph(row, "keyboard_arrow_up", 18, "onNightVariant")
	arrows[row]:SetPoint("CENTER", row.CollapseButton)
	hooksecurefunc(row, "UpdateCollapsedState", refreshHeader)
	hooksecurefunc(row, "CheckHighlightTitle", paintHeader)
	paintHeader(row)
end

-- Groups that want to be joined list their members and what they wait for.
local queues = {}

-- The game sets the strength of the light each time it fills a card.
local function lightQueue(row, selected)
	row.Highlight:SetAlpha(selected and 0 or Look.HOVER)
end

local function dressQueue(row)
	bodies[row] = Social.Behind(row, "nightRaised", CARD)
	row.Background:SetAlpha(0)
	Look.Relight(row.Highlight, CARD, row)
	Look.Reuse(row.Selected, "nightContainer", CARD, row)
	hooksecurefunc(row, "SetSelected", lightQueue)
	lightQueue(row, row.Selected:IsShown())
	queues[row] = {}
end

-- The game adds texts to a card as more of them are needed.
local function refreshQueue(row)
	for _, list in ipairs({ row.Members, row.Queues }) do
		for _, text in ipairs(list) do
			if not queues[row][text] then
				queues[row][text] = true
				Social.Face(text)
			end
			Look.Calm(text)
		end
	end
end

local function firstRow(row)
	if row.CollapseButton then
		dressHeader(row)
	elseif row.Selected then
		dressQueue(row)
	elseif row.Background and row.Name then
		dressCard(row, row.FriendName and FRIEND or row.MostRecentInteraction and ALLY or row.RequestTimestamp and REQUEST or RECRUIT)
	end
end

local function eachRow(row)
	if arrows[row] then
		refreshHeader(row)
	elseif queues[row] then
		refreshQueue(row)
	elseif kinds[row] then
		fitTexts(row)
		-- Who is not online lies on a fainter card, as in the game.
		bodies[row]:SetAlpha(Look.Shows(row.Background, "friends-card-disabled") and 0.5 or 1)
	end
end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

-- The cards of a list start 15 inside the page and end 30 before it, where the scroll bar is.
-- What stands above them does the same. DOWN: the room for the row above, below the portrait.
local LEFT, RIGHT, DOWN = 15, 30, 6

local function dressFilters(bar)
	local filter, search = bar.SearchFilterDropdown, bar.SearchBar
	local high = filter:GetHeight()
	-- Of the same height and shape as the box beside it, so not our usual dropdown.
	Look.Hide(filter)
	Look.Shape(filter, "nightRaised", high / 2)
	Look.Press(filter, Look.Light(filter, high / 2))
	Social.Words(filter.Text, "onNight")
	Look.Glyph(filter, "arrow_drop_down", 18, "onNightVariant"):SetPoint("RIGHT", -8, 0)
	filter:ClearAllPoints()
	filter:SetPoint("RIGHT", -RIGHT, -DOWN)
	if filter.ResetButton then
		Look.IconButton(filter.ResetButton, "close", 12)
	end
	Social.Search(search, high, Look.SizeOf(search))
	search:SetHeight(high)
	search:ClearAllPoints()
	search:SetPoint("LEFT", LEFT, -DOWN)
	search:SetPoint("RIGHT", filter, "LEFT", -8, 0)
end

local function dressContacts(page)
	page.TopDivider:SetAlpha(0)
	page.BottomDivider:SetAlpha(0)
	Social.Words(page.FriendsDisabledText, "onNightVariant")
	Social.Button(page.ActionButton, true)
	Look.Rows(page, firstRow, eachRow)
	dressFilters(page.FilterBar)
end

local function dressRequests(page)
	dressContacts(page)
	local warning = page.RealIDWarning
	Social.Paper(warning)
	-- It has to cover the list below it.
	Look.Shape(warning, "night", CARD)
	Social.Button(warning.ContinueButton, true)
	Look.ScrollBar(warning.ScrollBar)
end

local function dressRecruits(page)
	dressContacts(page)
	local claim = page.RewardClaiming
	claim.Background:SetAlpha(0)
	Social.Behind(claim, "nightRaised", CARD)
	for _, holder in ipairs({ claim.MonthCount, claim.EarnInfo, claim.NextRewardName }) do
		Social.Texts(holder)
	end
	Social.Button(claim.ClaimOrViewRewardButton, true)
	Look.ScrollBar(page.NoRecruitsScrollBar)
	Social.Words(page.Header, "onNightVariant")
	Social.Words(page.Count, "onNightVariant")
end

local members = {}

-- Protected buttons: textures and fonts only, no frames, sizes or places.
local function dressMember(button)
	members[button] = true
	button.Background:SetAlpha(0)
	Look.Shape(button, "nightContainer", 4)
	for _, key in ipairs({ "CharacterName", "CharacterLevel", "CharacterClass" }) do
		Social.Face(button[key])
	end
end

local function refreshRaid(page)
	for _, group in ipairs(page.groups) do
		if not members[group] then
			members[group] = true
			Look.Hide(group)
			Look.Shape(group, "nightRaised", CARD)
			Social.Words(group.GroupNumberText, "onNightVariant", true)
		end
	end
	for _, button in ipairs(page.players or {}) do
		if not members[button] then
			dressMember(button)
		end
	end
end

local function dressRaid(page)
	Social.Words(page.RaidDescription, "onNightVariant")
	local assist = page.AllAssistCheckButton
	Social.Check(assist)
	Social.Words(assist.AllText, "onNight")
	for _, frame in ipairs({ page.TankFrame, page.HealerFrame, page.DamagerFrame }) do
		Social.Words(frame.Count, "onNight")
		T.Roles.Swap(frame.Icon)
	end
	Social.Button(page.RaidInfoButton)
	Social.Button(page.ConvertToRaidButton, true)
	hooksecurefunc(page, "UpdateContents", refreshRaid)
	refreshRaid(page)
end

-- ---------------------------------------------------------------------------
-- The windows beside it, and the dialogs
-- ---------------------------------------------------------------------------

-- A line of a list with words only.
local function firstLine(row)
	Social.Texts(row)
	local light = row.GetHighlightTexture and row:GetHighlightTexture()
	if light then
		Look.Relight(light, ROW, row)
	end
end

local function eachLine(row)
	for _, region in ipairs({ row.Name or false, row.name or false, row.reset or false, row.extended or false }) do
		if region then
			Look.Calm(region)
		end
	end
end

local function dressIgnored(window)
	for _, art in ipairs({ window.NineSlice, window.Bg, window.TopTileStreaks, window.Inset }) do
		art:SetAlpha(0)
	end
	Look.Card(window, T.Character.RADIUS)
	Social.Title(window, 16, TITLE)
	Social.Button(window.BlockButton)
	Social.Button(window.UnblockButton)
	Look.Rows(window, firstLine, eachLine)
end

local function dressRaidInfo(window)
	Social.Dialog(window, window.Border)
	Look.List(window.ScrollBox, firstLine, eachLine)
end

local function dressBordered(window)
	Social.Dialog(window, window.Border)
end

local function dressFriendsFriends(window)
	Social.Dialog(window, window.Border)
	window.ScrollFrameBorder:SetAlpha(0)
	Look.List(window.ScrollBox, firstLine, eachLine)
end

local function dressAddFriend(window)
	Social.Dialog(window, window.Border)
	-- Each of these is one picture, so nothing tells them from a button with a picture on it.
	local entry = window.EntryFrame.EditBoxContainer
	Social.Button(window.InfoFrame.OkayButton, true)
	Social.Button(entry.AcceptButton, true)
	Social.Button(entry.CancelButton)
	local info = _G.AddFriendEntryFrameInfoButton
	if info then
		Look.IconButton(info, "info", 16)
	end
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local rail, icons
local spots = {}

local function dressTab(tab)
	spots[tab] = Social.Tab(tab, "more_vert", tab.SelectedTexture, tab.HighlightTexture, 2)
	-- The game lets this one flash when something waits on the page.
	Look.Reuse(tab.TabGlow, "nightPrimary", PILL_H / 2, spots[tab], 0)
	-- The number stands beside the icon, like a badge.
	Social.Words(tab.Count, "onNight", true, 11)
	tab.Count:ClearAllPoints()
	tab.Count:SetPoint("CENTER", spots[tab], "CENTER", 16, 8)
end

-- The game hands its tabs out again each time the window opens.
local function refreshTabs(window)
	local first, last
	for tab in window.socialTabPool:EnumerateActive() do
		if not spots[tab] then
			dressTab(tab)
		end
		local data = tab.tabData
		Social.TabIcon(tab, icons[data.tabType] or "more_vert", tab:IsEnabled())
		if not first or data.tabOrder < first.tabData.tabOrder then
			first = tab
		end
		if not last or data.tabOrder > last.tabData.tabOrder then
			last = tab
		end
	end
	rail:SetShown(first ~= nil)
	if first then
		rail:ClearAllPoints()
		rail:SetPoint("TOP", first, "TOP", 2, 4)
		rail:SetPoint("BOTTOM", last, "BOTTOM", 2, -4)
	end
end

-- One row between the portrait and the lists. BAR: its height. BELOW: how far it moves down, as
-- the game has it beside the portrait. MENU: the end of the row in the bar, which is wider than
-- the cards; the three lines of the sign end there, not the button around them.
local BAR, BELOW, MENU = 24, -15, -29

-- The game puts the name in the middle or at the left, by its length. Here it always follows
-- the dropdown; the width that the game gave it has the room for that.
local function placeTag(controls)
	local tag = controls.PersonalBattleTagDisplay
	tag.DisplayText:ClearAllPoints()
	tag.DisplayText:SetPoint("LEFT", tag, "LEFT", 12, 0)
	tag.DisplayText:SetJustifyH("LEFT")
end

local function dressBar(window)
	local bar = window.BattleNetBar
	local controls = bar.ControlsContainer
	Look.Hide(bar)
	Look.Hide(controls)
	controls:ClearAllPoints()
	controls:SetPoint("LEFT", 0, BELOW)
	controls:SetPoint("RIGHT", 0, BELOW)
	local status, menu = controls.OnlineStatusDropdown, controls.BattleNetMenuButton
	status:SetHeight(BAR)
	status:ClearAllPoints()
	status:SetPoint("LEFT", LEFT, 0)
	Social.Dropdown(status)
	-- Its text is a picture. Without an end it is never cut off, which would show its code.
	status.Text:ClearAllPoints()
	status.Text:SetPoint("LEFT", 8, 0)
	menu:SetSize(BAR, BAR)
	menu:ClearAllPoints()
	menu:SetPoint("RIGHT", MENU, 0)
	Look.IconButton(menu, "menu", 20)
	local tag = controls.PersonalBattleTagDisplay
	Social.Face(tag.DisplayText)
	Look.Calm(tag.DisplayText)
	Look.IconButton(tag.CopyBattleTagToClipboardButton, "content_copy", 13)
	Look.IconButton(tag.BattleNetUnavailableNoticeButton, "info", 16)
	hooksecurefunc(controls, "LayoutPersonalBattleTagDisplayText", placeTag)
	placeTag(controls)
end

local function dressWindow(window)
	for _, art in ipairs({ window.NineSlice, window.Bg, window.TopTileStreaks }) do
		art:SetAlpha(0)
	end
	Look.Hide(window)
	Look.Card(window, T.Character.RADIUS)
	T.Character.Portrait(window)
	Social.Title(window, T.Character.WORDS, TITLE)
	local kind = _G.SocialUITabType
	icons = { [kind.Friends] = "person", [kind.RecentAllies] = "handshake", [kind.QuickJoin] = "swords", [kind.FriendRequests] = "mail",
		[kind.RecruitAFriend] = "star", [kind.RaidList] = "groups" }
	rail = Social.Rail(window)
	hooksecurefunc(window, "RefreshTabs", refreshTabs)
	refreshTabs(window)
end

local function dress(frame, fn)
	if frame then
		T.SafeCall(fn, frame)
	end
end

HUD.Part(function()
	if not (T.Settings.Get("friends.on") and T.Character) then
		return
	end
	local window = _G.SocialUIFrame
	if window and window.socialTabPool then
		-- Each part on its own: the game makes only the pages it supports.
		dress(window, dressWindow)
		dress(window, dressBar)
		dress(window.FriendsList, dressContacts)
		dress(window.RecentAlliesList, dressContacts)
		dress(window.QuickJoinFrame, dressContacts)
		dress(window.FriendRequestsList, dressRequests)
		dress(window.RecruitAFriendFrame, dressRecruits)
		dress(window.RaidFrame, dressRaid)
		dress(window.IgnoreListFrame, dressIgnored)
		dress(window.RaidInfoFrame, dressRaidInfo)
		dress(window.BattleNetBroadcastFrame, dressBordered)
		dress(window.BattleNetUnavailableNoticeFrame, dressBordered)
	end
	dress(_G.AddFriendFrame, dressAddFriend)
	dress(_G.BattleNetInviteFrame, dressBordered)
	dress(_G.FriendsFriendsFrame, dressFriendsFriends)
end)
