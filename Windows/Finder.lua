--[[-----------------------------------------------------------------------------
	The game's window to look for a group: listing yourself, browsing the others, and the list
	of who is online. The game loads it on its own. Listing, searching and
	asking who is online only work while the game's own values are untouched, so nothing here
	writes one, sets a text or calls a function of the window: it hooks after the game and
	changes pictures, fonts and the places of parts the game sets only once.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, pairs, abs, max, select, type = ipairs, pairs, math.abs, math.max, select, type
local hooksecurefunc, CreateFrame = hooksecurefunc, CreateFrame

local ADDON = "Blizzard_GroupFinder_VanillaStyle"
-- CARD: the corners of a card in a list. ROW: those of a heading in it. FIELD: those of a field.
local CARD, ROW, FIELD = 12, 8, 4
-- How far down the middle of the title row is, and how large its button, as on the social window.
local TITLE, CLOSE = 14, 22
-- The game's eye is 64 wide. At this scale it is as large as the portraits of the other windows.
local EYE = 0.7
-- The buttons at the bottom: as far in as the cards above them, and low enough to clear the lists.
local SIDE, LOW = 21, 8
-- A box to tick, as Look.Check draws it: its size and its corners.
local BOX, CHECK = 18, 2
-- The search field of the who list. The game makes it as high as its hint and 20 more.
local SEARCH = 34
-- The room between two cards in a list, which the game puts right below each other.
local GAP = 3

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- The numbers the game gives its kinds of groups: dungeons, raids, quests, battlegrounds, custom.
local CATEGORIES = { [2] = "skull", [114] = "groups", [116] = "assignment", [118] = "swords", [120] = "edit" }

local function place(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

-- After one of the game's functions, if this client has it.
local function after(name, fn)
	if type(_G[name]) == "function" then
		hooksecurefunc(name, fn)
	end
end

-- The game says with a grey that something is gone or does not match, and uses a lighter one for
-- plain notes. Both are too dark for our cards. Gold and white are calmed, other colors stay.
local function greyOf(text)
	local r, g, b = text:GetTextColor()
	if not issecretvalue(r) and abs(r - g) < 0.02 and abs(g - b) < 0.02 and r < 0.9 then
		return r < 0.4 and "nightFaint" or "onNightVariant"
	end
end

local function ease(text)
	local role = greyOf(text)
	if role then
		Look.Words(text, role)
	else
		Look.Face(text)
		Look.Calm(text)
	end
end

-- ---------------------------------------------------------------------------
-- Shared parts
-- ---------------------------------------------------------------------------

-- A card in a row of a list, with a gap to the next one, and the game's pictures for the row
-- under the pointer and the chosen one on it.
local function dressCard(row, side, chosen, light)
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", side, -GAP)
	spot:SetPoint("BOTTOMRIGHT", -side, 0)
	Look.Shape(row, "nightRaised", CARD, "BACKGROUND", -1):SetAllPoints(spot)
	Look.Reuse(chosen, "nightContainer", CARD, spot)
	chosen:SetDrawLayer("BACKGROUND", 1)
	Look.Relight(light, CARD, spot)
	return spot
end

-- over: it lies on a picture, so it gets a dark ground.
local function dressCheck(button, over)
	if over then
		Look.Shape(button, "night", FIELD)
	end
	Look.Check(button)
	Look.Relight(button:GetHighlightTexture(), button:GetWidth() / 2, button)
end

local function dressBottom(left, right)
	T.Social.Button(left)
	place(left, "BOTTOMLEFT", SIDE, LOW)
	T.Social.Button(right, true)
	place(right, "BOTTOMRIGHT", -SIDE, LOW)
end

-- ---------------------------------------------------------------------------
-- Listing: roles and kinds of groups
-- ---------------------------------------------------------------------------

local function dressRoles(page)
	local solo, group = page.SoloRoleButtons, page.GroupRoleButtons
	T.Roles.Page(page)
	for _, button in ipairs({ solo.Tank, solo.Healer, solo.DPS }) do
		dressCheck(button.CheckButton, true)
	end
	dressCheck(page.NewPlayerFriendlyButton.CheckButton, true)
	T.Social.Button(group.RolePollButton)
	Look.Dropdown(group.RoleDropdown)
end

-- Button -> our card behind it. These buttons are as large as what lies in them, so the card
-- hangs on the page, and the game's pictures only go see-through.
local cards, signs = {}, {}

local function enterCard(button)
	cards[button].light:Show()
end

local function leaveCard(button)
	cards[button].light:Hide()
end

local function dressCategory(view, button)
	Look.Hide(button)
	Look.Words(button.Label, "onNight", true)
	local card = CreateFrame("Frame", nil, view)
	card:SetFrameLevel(view:GetFrameLevel())
	-- The game's picture has this much empty room around its frame.
	card:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -6)
	card:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -3, 3)
	Look.Shape(card, "nightRaised", CARD)
	-- A light shows by itself only on what takes the mouse, so this one follows the button.
	card.light = card:CreateTexture(nil, "BORDER")
	Look.Relight(card.light, CARD, card)
	card.light:Hide()
	signs[button] = Look.Glyph(card, "groups", 24, "onNightVariant")
	signs[button]:SetPoint("RIGHT", -20, 0)
	cards[button] = card
	button:HookScript("OnEnter", enterCard)
	button:HookScript("OnLeave", leaveCard)
	button:HookScript("OnHide", leaveCard)
end

local function refreshCategories(view)
	for _, button in ipairs(view.CategoryButtons) do
		if not cards[button] then
			dressCategory(view, button)
		end
		Look.SetIcon(signs[button], CATEGORIES[button.categoryID] or "groups")
		cards[button]:SetShown(button:IsShown())
	end
end

-- ---------------------------------------------------------------------------
-- Listing: activities
-- ---------------------------------------------------------------------------

-- Row -> the arrow of a group, and the dash for a group of which only some are ticked.
local arrows, dashes = {}, {}
-- What the game's own pictures for a folded group and a partly ticked one are called here.
local folded, partly

local function pictureOf(path)
	local texture = HUD.Root:CreateTexture()
	texture:SetTexture(path)
	texture:Hide()
	return texture:GetTexture()
end

local function dressActivity(row)
	local fold = row.ExpandOrCollapseButton
	Look.Hide(fold)
	Look.Light(fold, fold:GetHeight() / 2)
	arrows[row] = Look.Glyph(fold, "keyboard_arrow_down", 18, "onNightVariant")
	arrows[row]:SetPoint("CENTER")
	dressCheck(row.CheckButton)
	dashes[row] = Look.Glyph(row.CheckButton, "remove", 16, "night")
	dashes[row]:SetPoint("CENTER")
end

-- The game hands the box its own tick again each time it fills the row.
local function mark(box, button, some)
	if some then
		Media.Round(box, CHECK)
		Look.Place(box, BOX, BOX, button)
	else
		-- The box is 18 of the 20 in the picture, see Look.DrawBox.
		box:SetTexture(Media.MenuTicked)
		box:ClearTextureSlice()
		box:SetScale(1)
		Look.Place(box, BOX * 20 / 18, BOX * 20 / 18, button)
	end
end

local function refreshActivity(row)
	local fold, check = row.ExpandOrCollapseButton, row.CheckButton
	-- Before the row is dressed, which gives the box our picture.
	local some = check:GetCheckedTexture():GetTexture() == partly
	if not arrows[row] then
		dressActivity(row)
	end
	local sign = fold:GetNormalTexture()
	Look.SetIcon(arrows[row], sign:GetTexture() == folded and "chevron_right" or "keyboard_arrow_down")
	sign:SetAlpha(0)
	mark(check:GetCheckedTexture(), check, some)
	mark(check:GetDisabledCheckedTexture(), check, some)
	dashes[row]:SetShown(some)

	-- A heading has no level. The colors of the others say how hard they are.
	local name = row.NameButton.Name
	if row.Level:IsShown() then
		Look.Face(name)
		Look.Calm(name)
		Look.Face(row.Level)
		Look.Calm(row.Level)
	else
		Look.Words(name, "onNight", true)
	end
	-- The game has measured it in its own font.
	row.NameButton:SetWidth(name:GetWidth())
end

local function dressComment(comment)
	Look.Hide(comment)
	local spot = CreateFrame("Frame", nil, comment)
	spot:SetPoint("TOPLEFT", -11, 5)
	spot:SetPoint("BOTTOMRIGHT", 11, -5)
	Look.Shape(comment, "nightRaised", FIELD):SetAllPoints(spot)

	-- Only the player may write in it. We leave its text and its scripts alone, so there is no
	-- line around it while the player writes.
	local box = comment.EditBox
	Look.Face(box)
	box:SetTextColor(Theme.Color("onNight"))
	Look.Words(box.Instructions, "onNightVariant")

	-- An old scroll bar: the game moves the picture of its thumb.
	local bar = comment.ScrollBar
	Look.Hide(bar.ScrollUpButton)
	Look.Hide(bar.ScrollDownButton)
	local thumb = bar.ThumbTexture
	thumb:SetTexture(WHITE)
	thumb:SetSize(4, 24)
	Theme.Bind(thumb, function(self)
		self:SetVertexColor(Theme.Color("nightLine"))
	end)
end

local function dressActivities(page)
	local view = page.ActivityView
	Look.Hide(view)
	-- As wide as the cards of the page before it, with the fields at its sides.
	view:ClearAllPoints()
	view:SetPoint("TOPLEFT", SIDE, -125)
	view:SetPoint("BOTTOMRIGHT", -SIDE, 40)
	Look.Dropdown(view.PlayStyleDropdown)
	place(view.PlayStyleDropdown, "TOPLEFT", 0, -10)
	local levels = view.LevelRangesCheckbox
	Look.Words(levels.Text, "onNightVariant")
	dressCheck(levels.Checkbox)
	-- The box stands 28 outside its frame.
	place(levels, "TOPRIGHT", -28, -5)
	if view.VoiceChatDropdown then
		Look.Words(view.VoiceChatLabel, "onNightVariant")
		Look.Dropdown(view.VoiceChatDropdown)
		place(view.VoiceChatDropdown, "BOTTOMRIGHT", 0, 12)
	end

	local box = view.ScrollBox
	Look.HideInside(box)
	Look.ScrollBar(view.ScrollBar)
	-- The list ends earlier while it can scroll, the card behind it does not.
	local card = CreateFrame("Frame", nil, view)
	card:SetFrameLevel(view:GetFrameLevel())
	card:SetPoint("TOPLEFT", box, "TOPLEFT")
	card:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT")
	card:SetPoint("RIGHT", view, "RIGHT")
	Look.Shape(card, "nightRaised", CARD)
	-- For a kind of group without activities the game shows only the comment.
	local function fit()
		card:SetShown(box:IsShown())
	end
	view:HookScript("OnShow", fit)
	fit()

	folded = pictureOf("Interface\\Buttons\\UI-PlusButton-Up")
	partly = pictureOf("Interface\\Buttons\\UI-MultiCheck-Up")
	after("LFGListingActivityView_InitActivityGroupButton", refreshActivity)
	after("LFGListingActivityView_InitActivityButton", refreshActivity)
	box:ForEachFrame(refreshActivity)
end

-- ---------------------------------------------------------------------------
-- Listing: what a member of a group sees
-- ---------------------------------------------------------------------------

local function refreshLine(_, line)
	Look.Words(line.Text, "onNight")
	-- Hidden values, as in a dungeon, cannot be a size. The game has given it one.
	local wide, high = line.Text:GetWidth(), line.Text:GetHeight()
	if not (issecretvalue(wide) or issecretvalue(high)) then
		line:SetSize(wide, high)
	end
end

local function dressLocked(page)
	local view = page.LockedView
	Look.Words(view.ErrorText, "onNightVariant")
	Look.Words(view.ActivityText, "onNightVariant", true)
	for line in view.framePool:EnumerateActive() do
		refreshLine(view, line)
	end
	after("LFGListingLockedView_SetLineContent", refreshLine)
end

local function dressListing(page)
	for _, part in ipairs({ page.RolesSection, page.Inset, page.DividerFrame }) do
		Look.Hide(part)
	end
	dressBottom(page.BackButton, page.PostButton)
	T.SafeCall(dressRoles, page)
	T.SafeCall(refreshCategories, page.CategoryView)
	after("LFGListingCategorySelection_UpdateCategoryButtons", refreshCategories)
	T.SafeCall(dressActivities, page)
	T.SafeCall(dressComment, page.ActivityView.Comment)
	T.SafeCall(dressLocked, page)
end

-- ---------------------------------------------------------------------------
-- Browsing
-- ---------------------------------------------------------------------------

local entries = {}

local function dressEntry(row)
	entries[row] = true
	row.ResultBG:SetAlpha(0)
	dressCard(row, 3, row.Selected, row.Highlight)
	-- In the rows below a heading the game draws this one as a plain picture.
	if row.Highlight:GetDrawLayer() ~= "HIGHLIGHT" then
		row.Highlight:SetDrawLayer("BACKGROUND", 2)
	end
	Look.IconButton(row.DataDisplay.DelistButton, "close", 16)
	if row.PlaystyleLabel then
		Look.Face(row.PlaystyleLabel)
	end
end

local function refreshEntry(row)
	if not entries[row] then
		dressEntry(row)
	end
	-- The name keeps the color of the class, also the white one, unless the listing is gone.
	local name, gone = row.Name, greyOf(row.Name)
	Look.Face(name, true)
	if gone then
		name:SetTextColor(Theme.Color(gone))
	end
	ease(row.Level)
	ease(row.ActivityName)
	T.Roles.Entry(row)
	local data = row.DataDisplay
	if data.Comment:IsShown() then
		ease(data.Comment)
	elseif data.Solo:IsShown() then
		ease(data.Solo.RolesText)
	elseif data.RoleCount:IsShown() then
		ease(data.RoleCount.TankCount)
		ease(data.RoleCount.HealerCount)
		ease(data.RoleCount.DamagerCount)
	elseif data.PlayerCount:IsShown() then
		ease(data.PlayerCount.Count)
	end
end

-- The game's sign for a folded group -> its heading, and the heading -> our arrow.
local owners, folds = {}, {}

local function turnFold(sign)
	local row = owners[sign]
	Look.SetIcon(folds[row], row.ExpandIcon:IsShown() and "keyboard_arrow_down" or "keyboard_arrow_up")
end

local function firstRow(row)
	if not row.CategoryLabel then
		return
	end
	row.ResultBG:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", 3, -8)
	spot:SetPoint("BOTTOMRIGHT", -3, 0)
	Look.Relight(row.Highlight, ROW, spot)
	Look.Words(row.CategoryLabel, "onNightVariant", true)
	folds[row] = Look.Glyph(row, "keyboard_arrow_up", 18, "onNightVariant")
	folds[row]:SetPoint("CENTER", spot, "RIGHT", -16, 0)
	-- The game turns its sign after a click without filling the row again.
	for _, sign in ipairs({ row.ExpandIcon, row.CollapseIcon }) do
		sign:SetAlpha(0)
		owners[sign] = row
		hooksecurefunc(sign, "Show", turnFold)
	end
end

local function eachRow(row)
	if folds[row] then
		turnFold(row.ExpandIcon)
	end
end

local function dressSpinner(spinner)
	Look.Words(spinner.Label, "onNightVariant")
	Look.Hide(spinner.BackgroundFrame)
	Look.Sign(spinner.AnimFrame.Circle)
	Look.Sign(spinner.AnimFrame.Spark)
end

local function dressBrowse(page)
	Look.Hide(page.Inset)
	dressBottom(page.SendMessageButton, page.GroupInviteButton)
	Look.Dropdown(page.CategoryDropdown)
	Look.Dropdown(page.ActivityDropdown)
	Look.IconButton(page.ActivityDropdown.ResetButton, "close", 10)
	Look.IconButton(page.RefreshButton, "refresh", 20)
	-- The game lights its picture up under the pointer, so it has to be gone. The button moves
	-- into the row of the others.
	local more = page.OptionsButton
	more.Icon:SetTexture(nil)
	more:SetSize(24, 24)
	Look.IconButton(more, "tune", 18)
	place(more, "LEFT", page.RefreshButton, "RIGHT", 2, 0)
	Look.Words(page.NoResultsFound, "onNightVariant")
	T.SafeCall(dressSpinner, page.SearchingSpinner)

	Look.Rows(page, firstRow, eachRow)
	T.Roles.Follow()
	after("LFGBrowseSearchEntry_Update", refreshEntry)
	page.ScrollBox:ForEachFrame(function(row)
		if row.DataDisplay then
			refreshEntry(row)
		end
	end)
end

-- The game's own tooltip for a listing. It is not one of those that T.Tips knows.
local members = {}

local function dressMember(line)
	if not members[line] then
		members[line] = true
		Look.Face(line.Name)
		-- The game has cut it to the width of its own font. From the next time on it knows ours.
		line.Name:SetWidth(0)
	end
	ease(line.Level)
end

local function refreshTip(tip)
	T.Roles.Tip(tip)
	dressMember(tip.Leader)
	for line in tip.memberPool:EnumerateActive() do
		dressMember(line)
	end
	local wide = 0
	for text in tip.activityPool:EnumerateActive() do
		ease(text)
		local needs = text:GetUnboundedStringWidth()
		if not issecretvalue(needs) then
			wide = max(wide, needs + 22)
		end
	end
	for text in tip.completedEncounterPool:EnumerateActive() do
		Look.Face(text)
	end
	-- The width can come from names, which can be hidden values.
	local now = tip:GetWidth()
	if not issecretvalue(now) and wide > now then
		tip:SetWidth(wide)
	end
end

local function dressTip(tip)
	tip.NineSlice:SetAlpha(0)
	local card = HUD.Layer(tip)
	card:SetAllPoints(tip)
	card:SetFrameLevel(max(0, tip:GetFrameLevel() - 1))
	HUD.Backdrop(card, CARD, 2, "night")
	for _, key in ipairs({ "Delisted", "NewPlayerFriendlyText", "Comment", "MemberCount", "CompletedEncounterHeader", "VoiceChat" }) do
		if tip[key] then
			ease(tip[key])
		end
	end
	after("LFGBrowseSearchEntryTooltip_UpdateAndShow", refreshTip)
end

-- ---------------------------------------------------------------------------
-- Who is online
-- ---------------------------------------------------------------------------

local QUIET = { "Level", "Race", "Variable", "GuildName" }

local function firstWho(row)
	row.Background:SetAlpha(0)
	dressCard(row, 0, row.Selected, row:GetHighlightTexture())
	Look.Words(row.Name, "onNight", true)
	-- The class keeps its color.
	Look.Face(row.Class)
	for _, key in ipairs(QUIET) do
		Look.Words(row[key], "onNightVariant")
	end
	local invite = row.InviteButton
	Look.Hide(invite, invite.Icon)
	local radius = 18 -- The button is 36 high (WhoList.xml).
	Look.Shape(invite, "nightContainer", radius)
	Look.Press(invite, Look.Light(invite, radius))
end

local function dressWho(page)
	local box, go, filter = page.EditBox, page.WhoSearch, page.FilterDropdown
	Look.Search(box, SEARCH, Look.SizeOf(box))
	-- The field has a magnifier of its own.
	go:SetSize(32, 32)
	Look.IconButton(go, "arrow_forward", 20)
	place(go, "LEFT", box, "RIGHT", 2, 0)
	Look.Dropdown(filter)
	filter:SetHeight(28)
	place(filter.Text, "CENTER", -8, 0)
	if filter.ResetButton then
		Look.IconButton(filter.ResetButton, "close", 12)
	end
	Look.Words(page.WhoFrameTotals, "onNightVariant")
	Look.Rows(page, firstWho)
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

-- Every page is a whole window of the game, with its own frame and title.
local function dressPage(page)
	page.NineSlice:SetAlpha(0)
	page.PortraitContainer:SetAlpha(0)
	Look.Hide(page)
	local title = page.TitleContainer.TitleText
	title:ClearAllPoints()
	title:SetPoint("LEFT", page, "TOPLEFT", T.Character.WORDS, -TITLE)
	title:SetPoint("RIGHT", page, "TOPRIGHT", -40, -TITLE)
	title:SetJustifyH("LEFT")
	Look.Words(title, "onNight", true, T.Character.TITLE)
end

local function dressWindow(window)
	local C = T.Character
	Look.Card(window, C.RADIUS)
	-- The eye moves while you are listed, so it stays the game's.
	local eye = _G.LFGParentFramePortrait
	local middle = C.EDGE + C.PORTRAIT / 2
	eye:SetScale(EYE)
	place(eye, "CENTER", window, "TOPLEFT", middle / EYE, -(middle + 1) / EYE)
	local close = _G.LFGParentFrameCloseButton
	close:SetSize(CLOSE, CLOSE)
	Look.IconButton(close, "close", 16)
	place(close, "CENTER", window, "TOPRIGHT", -C.EDGE - CLOSE / 2, -TITLE)
end

-- The rail, and the lowest tab it reaches. Another addon can hang one of its own below those of the game, and may
-- do so before or after the window is dressed.
local rail, lowest
local Finder = {}
T.Finder = Finder

local function reach()
	rail:SetPoint("BOTTOM", lowest, "BOTTOM", 2, -4)
end

-- Dresses a tab that another addon made from the game's template (LargeSideTabButtonTemplate).
function Finder.AddTab(tab, icon)
	T.Social.Tab(tab, icon, tab.SelectedTexture, tab.HighlightTexture, 2)
	lowest = tab
	if rail then
		reach()
	end
end

local function dressTabs(window)
	local Social = T.Social
	local tabs = { [window.ListingTab] = "assignment", [window.BrowsingTab] = "search", [window.WhoListingTab] = "groups" }
	for tab, icon in pairs(tabs) do
		Social.Tab(tab, icon, tab.SelectedTexture, tab.HighlightTexture, 2)
	end
	rail = Social.Rail(window)
	rail:SetPoint("TOP", window.ListingTab, "TOP", 2, 4)
	lowest = lowest or window.WhoListingTab
	reach()
	rail:Show()
end

-- The game marks this addon of its as secure, so a frame may be closed to us one day.
local function dress(frame, ...)
	if frame and not frame:IsForbidden() then
		for i = 1, select("#", ...) do
			T.SafeCall(select(i, ...), frame)
		end
	end
end

local function dressAll()
	local window = _G.LFGParentFrame
	if not window or window:IsForbidden() then
		return
	end
	dress(window, dressWindow, dressTabs)
	-- Each page on its own: one that the game changes leaves the others alone.
	dress(_G.LFGListingFrame, dressPage, dressListing)
	dress(_G.LFGBrowseFrame, dressPage, dressBrowse)
	dress(_G.LFGWhoListFrame, dressPage, dressWho)
	dress(_G.LFGBrowseSearchEntryTooltip, dressTip)
end

HUD.Part(function()
	if not (T.Settings.Get("finder.on") and T.Character and T.Social) then
		return
	end
	if _G.LFGParentFrame then
		dressAll()
	else
		EventUtil.ContinueOnAddOnLoaded(ADDON, dressAll)
	end
end)
