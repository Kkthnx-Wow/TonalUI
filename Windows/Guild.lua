--[[-----------------------------------------------------------------------------
	The game's window for the guild and communities: the list of communities, chat, members,
	perks and rewards, information and news, the finder, and its dialogs. The game fills and
	turns the pages. Only pictures, fonts and the places of the title and the tabs are ours.
	Names and messages can be hidden values, so nothing here reads a text.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, Controls = T.HUD, T.Look, T.Media, T.Theme, T.Controls
local ipairs, pairs, select, hooksecurefunc, CreateFrame = ipairs, pairs, select, hooksecurefunc, CreateFrame

-- CARD: the corners of a card. ROW: of a line in a list. TITLE: how far down the middle of the
-- title row is, and PLAIN where the title starts without a portrait.
local CARD, ROW, TITLE, PLAIN = 12, 4, 13, 12
-- The round picture is as large and lies where it does in our other windows: 40 wide, 8 and 9
-- from the corner. TRIM is cut off all around, because the pictures have an edge of their own.
-- The tabard is 60 wide in the game, with an emblem 64 high; smaller, it lies on the same spot.
local PORTRAIT, TRIM, TABARD, EMBLEM = 40, 4, 44, 47
local MIDDLE_X, MIDDLE_Y = 28, -29
-- Where the panels of the window start and end, and the line between the list and the page.
local TOP, SPLIT = -56, 178
-- The tabs are 32 wide and 20 apart. TAB_AT moves the first one, so that the rail stays clear
-- of the window; the others hang below it. TAB_OUT: how far the rail reaches past them.
local TAB_AT, TAB_OUT = 18, 10
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function fade(...)
	for i = 1, select("#", ...) do
		local art = select(i, ...)
		if art then
			art:SetAlpha(0)
		end
	end
end

-- A panel as large as one of the game's insets, whose picture goes.
local function panelOn(host, inset)
	fade(inset)
	local panel = CreateFrame("Frame", nil, host)
	panel:SetAllPoints(inset or host)
	panel:SetFrameLevel(host:GetFrameLevel())
	Look.Shape(panel, "nightRaised", T.Character.PANEL)
	return panel
end

-- ---------------------------------------------------------------------------
-- The tabs
-- ---------------------------------------------------------------------------

local ICONS = { ChatTab = "chat", RosterTab = "groups", GuildBenefitsTab = "star", GuildInfoTab = "info", GuildPreferredPlaySettingsTab = "tune",
	ClubFinderSearchTab = "search", ClubFinderPendingTab = "hourglass_top" }
local PAGES = { "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }
local FINDER = { "ClubFinderSearchTab", "ClubFinderPendingTab" }
local rails = {}

local function fitRail(host, keys)
	local first, last
	for _, key in ipairs(keys) do
		local tab = host[key]
		if tab:IsShown() then
			first, last = first or tab, tab
		end
		-- The game darkens the picture of a page that may not be opened.
		T.Social.TabIcon(tab, ICONS[key], tab:IsEnabled() and not tab.IconOverlay:IsShown())
	end
	local rail = rails[host]
	rail:SetShown(first ~= nil)
	if first then
		rail:ClearAllPoints()
		rail:SetPoint("TOP", first, "TOP", 0, TAB_OUT)
		rail:SetPoint("BOTTOM", last, "BOTTOM", 0, -TAB_OUT)
	end
end

local function dressTabs(host, keys)
	for _, key in ipairs(keys) do
		local tab = host[key]
		T.Social.Tab(tab, ICONS[key], tab:GetCheckedTexture(), tab:GetHighlightTexture(), 0)
	end
	rails[host] = T.Social.Rail(host)
end

local function fitPages(window)
	fitRail(window, PAGES)
end

local function fitFinder(page)
	fitRail(page, FINDER)
end

-- ---------------------------------------------------------------------------
-- Lists
-- ---------------------------------------------------------------------------

-- The entries that look for a community or start one, by what the game fills them with.
local ACTIONS = { setJoinCommunity = "add", setFindCommunity = "search", setGuildFinder = "groups" }
local signs = {}

local function eachAction(row, data)
	local icon
	for key, name in pairs(ACTIONS) do
		icon = data and data[key] and name or icon
	end
	for _, art in ipairs({ row.Icon, row.GuildTabardBackground, row.GuildTabardBorder }) do
		art:SetAlpha(icon and 0 or 1)
	end
	signs[row]:SetShown(icon ~= nil)
	if icon then
		Look.SetIcon(signs[row], icon)
		signs[row]:SetAlpha(row:IsEnabled() and 1 or Controls.DisabledContent)
		if row:IsEnabled() then
			-- The game's green. What cannot be used stays grey.
			T.Social.Words(row.Name, "nightPrimary")
		end
	end
end

-- The list of communities at the left.
local function firstClub(row)
	fade(row.Background)
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", 8, -2)
	spot:SetPoint("BOTTOMRIGHT", -2, 2)
	Look.Reuse(row.Selection, "nightContainer", CARD, spot)
	Look.Relight(row:GetHighlightTexture(), CARD, spot)
	-- It flashes for a community that was just joined, and the game sets how strong.
	Look.Reuse(row.NewCommunityFlash, "nightPrimary", CARD, spot)
	signs[row] = Look.Glyph(row, "add", 24, "nightPrimary")
	signs[row]:SetPoint("CENTER", row.Icon)
end

-- The game sets its own picture on the selected one each time, and with it the crop.
local function eachClub(row, data)
	Media.Round(row.Selection, CARD)
	row.Selection:SetTexCoord(0, 1, 0, 1)
	row.Selection:SetVertexColor(Theme.Color("nightContainer"))
	T.Social.Face(row.Name)
	Look.Calm(row.Name)
	eachAction(row, data)
end

-- Both lists crop the class out of the game's sheet each time.
local function swapMember(row)
	local info = row.expanded and row:GetMemberInfo()
	if not issecretvalue(info) and info then
		T.Roles.ClassByID(row.Class, info.classID)
	end
end

local function swapApplicant(row, info)
	if info then
		T.Roles.ClassByID(row.Class, info.classID)
	end
end

local function firstMember(row)
	local normal = row:GetNormalTexture()
	fade(normal)
	Look.Relight(row:GetHighlightTexture(), ROW, row)
	T.Social.Texts(row)
	local name, head, cancel = row.NameFrame, row.ProfessionHeader, row.CancelInvitationButton
	if name then
		T.Social.Face(name.Name)
	end
	if head then
		fade(head.Left, head.Middle, head.Right)
		Look.Sign(head.ExpandedIcon)
		Look.Sign(head.CollapsedIcon)
		T.Social.Words(head.Name, "onNight", true)
		T.Social.TextButton(head.AllRecipes)
	end
	if cancel then
		Look.IconButton(cancel, "close", 14)
	end
	if row.RefreshExpandedColumns then
		swapMember(row)
		hooksecurefunc(row, "RefreshExpandedColumns", swapMember)
	end
end

-- White for who is there and grey for who is not, by the game.
local VALUES = { "Level", "Zone", "Rank", "Note", "GuildInfo" }

local function eachMember(row)
	for _, key in ipairs(VALUES) do
		Look.Calm(row[key])
	end
end

-- Those who want to join look like members, with a button to take them in.
local invites = {}

local function firstApplicant(row)
	firstMember(row)
	local invite = row.InviteButton
	Look.Hide(invite)
	local radius = 11 -- The button is 22 high (ClubFinderApplicantList.xml).
	local shape = Look.Shape(invite, "nightLine", radius)
	Look.Press(invite, Look.Light(invite, radius))
	invites[invite] = shape
	swapApplicant(row, row.Info)
	hooksecurefunc(row, "UpdateMemberInfo", swapApplicant)
end

-- The game gives the words its own font each time, and has the button off while the guild is full.
local function eachApplicant(row)
	local invite = row.InviteButton
	local on = invite:IsEnabled()
	T.Social.Words(invite.Text, on and "onNight" or "nightFaint")
	invites[invite]:SetAlpha(on and 1 or T.Controls.DisabledContent)
	T.Roles.Swap(row.RoleIcon1)
	T.Roles.Swap(row.RoleIcon2)
	T.Roles.Swap(row.RoleIcon3)
end

local headers = {}

local function dressHeaders(display)
	for button in display.columnHeaders:EnumerateActive() do
		if not headers[button] then
			headers[button] = true
			Look.Hide(button)
			Look.Relight(button:GetHighlightTexture(), ROW, button)
			local words = button:GetFontString()
			local _, size = words:GetFont()
			local font = Look.Font("onNightVariant", size)
			button:SetNormalFontObject(font)
			button:SetHighlightFontObject(font)
		end
	end
end

local function dressColumns(display)
	Look.Hide(display)
	hooksecurefunc(display, "LayoutColumns", dressHeaders)
	dressHeaders(display)
end

local function dressClubs(list)
	Look.Hide(list)
	fade(list.FilligreeOverlay, list.InsetFrame)
	-- The list starts 1 left of the window and 23 below its top, and ends 29 above the bottom.
	T.Character.Panel(list, T.Character.EDGE + 1, TOP + 23, 0, T.Character.EDGE - 29)
	Look.Rows(list, firstClub, eachClub)
end

local function dressRoster(list)
	panelOn(list, list.InsetFrame)
	fade(list.WatermarkFrame, list.ScrollBar.Background)
	dressColumns(list.ColumnDisplay)
	T.Social.Texts(list)
	T.Social.Check(list.ShowOfflineButton)
	Look.Rows(list, firstMember, eachMember)
end

local function dressApplicants(list)
	panelOn(list, list.InsetFrame)
	fade(list.ScrollBar.Background)
	dressColumns(list.ColumnDisplay)
	Look.Rows(list, firstApplicant, eachApplicant)
end

-- ---------------------------------------------------------------------------
-- Chat
-- ---------------------------------------------------------------------------

local function dressChat(window)
	local chat, box = window.Chat, window.ChatEditBox
	-- The font and colors of the messages are those of the chat, which the player chooses.
	panelOn(chat, chat.InsetFrame)
	Look.ScrollBar(chat.ScrollBar)
	if _G.JumpToUnreadButton then
		T.Social.Button(_G.JumpToUnreadButton)
	end
	-- The box is 32 high, with a picture that leaves some of that free.
	Look.Hide(box)
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", -6, -4)
	spot:SetPoint("BOTTOMRIGHT", 6, 4)
	spot:SetFrameLevel(box:GetFrameLevel())
	Look.Shape(spot, "nightContainer", 4)
end

-- ---------------------------------------------------------------------------
-- Perks, rewards, information and news
-- ---------------------------------------------------------------------------

local function firstPerk(row)
	Look.Hide(row, row.Icon)
	Look.Hide(row.NormalBorder)
	Look.Hide(row.DisabledBorder)
	Look.Picture(row.Icon, row)
	T.Social.Behind(row, "nightRaised", CARD, 2)
	T.Social.Words(row.Name, "onNight")
end

local function firstReward(row)
	fade(row:GetNormalTexture(), row.DisabledBG)
	Look.Picture(row.Icon, row)
	T.Social.Behind(row, "nightRaised", CARD, 2)
	Look.Relight(row:GetHighlightTexture(), CARD, row)
	T.Social.Words(row.SubText, "onNightVariant")
end

-- The game chooses the font of the name anew each time: grey for what is not earned yet.
local function eachReward(row)
	T.Social.Face(row.Name)
	Look.Calm(row.Name)
end

local function dressBenefits(page)
	Look.Hide(page)
	local perks, rewards, faction = page.Perks, page.Rewards, page.FactionFrame
	Look.Hide(perks)
	T.Social.Texts(perks)
	fade(perks.ScrollBar.Background)
	Look.Rows(perks, firstPerk)
	Look.Hide(rewards)
	T.Social.Texts(rewards)
	Look.Rows(rewards, firstReward, eachReward)
	Look.IconButton(page.GuildRewardsTutorialButton, "help", 18)
	T.Social.Face(page.GuildAchievementPointDisplay.SumText)
	T.Social.Words(faction.Label, "onNightVariant")
	local bar = faction.Bar
	Look.Hide(bar, bar.Progress)
	Look.Shape(bar, "nightContainer", 4)
	bar.Progress:SetTexture(WHITE)
	Theme.Bind(bar.Progress, function(fill)
		fill:SetVertexColor(Theme.Color("nightFill"))
	end)
	-- It lies on the filled part as well, so it keeps its shadow, as on our other bars.
	Look.Words(bar.Label, "onNight")
end

local function firstNews(row)
	fade(row.header)
	Look.Relight(row:GetHighlightTexture(), ROW, row)
	T.Social.Texts(row)
end

local function eachNews(row)
	Look.Calm(row.text)
end

local function dressDetails(page)
	Look.Hide(page)
	local info, news = page.Info, page.News
	for _, side in ipairs({ info, news }) do
		Look.Hide(side)
		T.Social.Texts(side)
	end
	panelOn(info)
	T.Character.Panel(news, 4, 0, 0, 0)
	for _, line in ipairs(info.Challenges) do
		T.Social.Texts(line)
	end
	T.Social.TextButton(info.EditMOTDButton)
	T.Social.TextButton(info.EditDetailsButton)
	Look.ScrollBar(info.MOTDScrollFrame.ScrollBar)
	Look.ScrollBar(info.DetailsFrame.ScrollBar)
	T.Social.Words(info.DetailsFrame:GetScrollChild().Details, "onNight")

	T.Social.TextButton(news.SetFiltersButton)
	fade(news.ScrollBar.Background)
	Look.Rows(news, firstNews, eachNews)
end

local function dressSettings(page)
	T.Social.Parts(page)
end

-- ---------------------------------------------------------------------------
-- Invitations and the finder
-- ---------------------------------------------------------------------------

local function dressInvitation(page)
	T.Social.Paper(page)
	panelOn(page, page.InsetFrame)
	T.Social.Parts(page)
	if page.WarningDialog then
		T.Social.Dialog(page.WarningDialog, page.WarningDialog.BG)
	end
	if page.RequestToJoinFrame then
		T.Social.Dialog(page.RequestToJoinFrame, page.RequestToJoinFrame.BG)
	end
end

local function dressGuildCards(page)
	for _, card in ipairs(page.Cards) do
		fade(card.CardBackground)
		T.Social.Behind(card, "nightRaised", CARD)
		T.Social.Parts(card)
	end
	Look.IconButton(page.PreviousPage, "chevron_left", 22)
	Look.IconButton(page.NextPage, "chevron_right", 22)
end

local function firstCommunity(row)
	fade(row.Background)
	T.Social.Behind(row, "nightRaised", CARD, 2)
	Look.Relight(row.HighlightBackground, CARD, row)
	T.Social.Texts(row)
end

local function dressFinder(page)
	T.Social.Parts(page.OptionsList, true)
	for _, key in ipairs({ "TankRoleFrame", "HealerRoleFrame", "DpsRoleFrame" }) do
		local role = page.OptionsList[key]
		T.Roles.Swap(role and role.Icon)
	end
	fade(page.InsetFrame.Bg, page.InsetFrame.NineSlice)
	T.Social.Texts(page.InsetFrame)
	Look.Hide(page.DisabledFrame)
	fade(page.DisabledFrame.NineSlice)
	T.Social.Texts(page.DisabledFrame)
	-- All that the page shows while the finder is off, so it gets the panel of a page.
	local window, panel = page:GetParent(), panelOn(page.DisabledFrame)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", window, "TOPLEFT", SPLIT, TOP)
	panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -T.Character.EDGE, T.Character.EDGE)
	for _, key in ipairs({ "GuildCards", "PendingGuildCards" }) do
		T.SafeCall(dressGuildCards, page[key])
	end
	for _, key in ipairs({ "CommunityCards", "PendingCommunityCards" }) do
		Look.Rows(page[key], firstCommunity)
	end
	T.Social.Dialog(page.RequestToJoinFrame, page.RequestToJoinFrame.BG)
	dressTabs(page, FINDER)
	-- The finder places its tabs beside itself, 9 inside the edge of the window.
	page.ClubFinderSearchTab:SetPoint("TOPLEFT", page, "TOPRIGHT", 9 + TAB_AT, 47)
	hooksecurefunc(page, "UpdatePendingTab", fitFinder)
	hooksecurefunc(page, "UpdateType", fitFinder)
	page:HookScript("OnShow", fitFinder)
	fitFinder(page)
end

-- ---------------------------------------------------------------------------
-- Dialogs
-- ---------------------------------------------------------------------------

-- The game's name for a dialog that is no part of the window.
local DIALOGS = { "CommunitiesSettingsDialog", "CommunitiesTicketManagerDialog", "CommunitiesGuildTextEditFrame", "CommunitiesGuildLogFrame",
	"CommunitiesGuildNewsFiltersFrame" }

local function dressDialog(window)
	-- BG is a frame with the border in some of them, and a picture in others.
	local back = window.BG or window.Border
	T.Social.Dialog(window, back and back.GetRegions and back or nil)
	if window.Selector then
		fade(window.Selector.NineSlice)
		Look.Hide(window.Selector)
	end
	-- The boxes for notes and longer texts.
	for _, key in ipairs({ "Container", "NoteBackground", "OfficerNoteBackground" }) do
		local box = window[key]
		if box then
			fade(box.NineSlice)
			T.Social.Behind(box, "nightRaised", 4)
		end
	end
	for _, key in ipairs({ "RecruitmentMessageFrame", "MessageFrame" }) do
		if window[key] then
			Look.Hide(window[key])
		end
	end
end

local function firstTicket(row)
	fade(row.Stripe)
	Look.Relight(row:GetHighlightTexture(), ROW, row)
	T.Social.Texts(row)
	T.Social.Button(row.CopyLinkButton)
	Look.IconButton(row.RevokeButton, "close", 14)
end

-- The links to invite people, below the dialog itself.
local function dressTickets(window)
	local manager = window.InviteManager
	fade(manager.ArtOverlay, manager.ScrollBox.Background, manager.ScrollBar.Background)
	dressColumns(manager.ColumnDisplay)
	Look.List(manager.ScrollBox, firstTicket)
end

local function dressNotice(frame)
	Look.Hide(frame)
	Look.Card(frame, CARD)
	Look.IconButton(frame.CloseButton, "close", 16)
	T.Social.Parts(frame)
end

-- The two dialogs with text have a cross and a button to close, both without a key.
local function dressCrosses(window)
	for _, child in ipairs({ window:GetChildren() }) do
		if child:GetObjectType() == "Button" and not child.Left and child ~= window.CloseButton then
			Look.IconButton(child, "close", 16)
		end
	end
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function placeTitle(portrait)
	local window = portrait:GetParent()
	local title = window.TitleContainer.TitleText
	title:SetPoint("LEFT", window, "TOPLEFT", portrait:IsShown() and T.Character.WORDS or PLAIN, -TITLE)
end

local function dressPortrait(overlay)
	local portrait, mask = overlay.Portrait, overlay.CircleMask
	portrait:SetSize(PORTRAIT + 2 * TRIM, PORTRAIT + 2 * TRIM)
	mask:ClearAllPoints()
	mask:SetPoint("TOPLEFT", portrait, "TOPLEFT", TRIM, -TRIM)
	mask:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", -TRIM, TRIM)
	overlay.TabardBackground:SetSize(TABARD, TABARD)
	overlay.TabardBorder:SetSize(TABARD, TABARD)
	-- The game takes the width of the emblem from its height each time.
	overlay.TabardEmblem:SetSize(EMBLEM * 7 / 8, EMBLEM)
	for _, picture in ipairs({ portrait, overlay.TabardBackground, overlay.TabardBorder, overlay.TabardEmblem }) do
		picture:ClearAllPoints()
		picture:SetPoint("CENTER", overlay, "TOPLEFT", MIDDLE_X, MIDDLE_Y)
	end
	overlay:HookScript("OnShow", placeTitle)
	overlay:HookScript("OnHide", placeTitle)
	placeTitle(overlay)
end

local function dressWindow(window)
	fade(window.NineSlice, window.Bg, window.TopTileStreaks, window.PortraitContainer)
	Look.Hide(window)
	fade(window.Inset)
	Look.Card(window, T.Character.RADIUS)
	T.Social.Title(window, T.Character.WORDS, TITLE)
	dressPortrait(window.PortraitOverlay)
	local sizes = window.MaximizeMinimizeFrame
	Look.IconButton(sizes.MaximizeButton, "add", 16)
	Look.IconButton(sizes.MinimizeButton, "remove", 16)

	dressTabs(window, PAGES)
	window.ChatTab:SetPoint("TOPLEFT", window, "TOPRIGHT", TAB_AT, -36)
	hooksecurefunc(window, "UpdateCommunitiesTabs", fitPages)
	hooksecurefunc(window, "ValidateDisplayMode", fitPages)
	fitPages(window)

	-- What stands on the window itself: dropdowns and buttons of all pages.
	T.Social.Parts(window)
	T.Social.Parts(window.CommunitiesControlFrame)
	T.Social.Texts(window.PostingExpirationText)
end

local function safely(fn, frame)
	if frame then
		T.SafeCall(fn, frame)
	end
end

local function dress()
	local window = _G.CommunitiesFrame
	if not (window and window.CommunitiesList and T.Character and T.Social) then
		return
	end
	-- Each page on its own: one that the game changes leaves the others alone.
	safely(dressWindow, window)
	safely(dressClubs, window.CommunitiesList)
	safely(dressRoster, window.MemberList)
	safely(dressApplicants, window.ApplicantList)
	safely(dressChat, window)
	safely(dressBenefits, window.GuildBenefitsFrame)
	safely(dressDetails, window.GuildDetailsFrame)
	safely(dressSettings, window.GuildPreferredPlaySettingsFrame)
	for _, key in ipairs({ "InvitationFrame", "ClubFinderInvitationFrame", "TicketFrame" }) do
		safely(dressInvitation, window[key])
	end
	for _, key in ipairs({ "GuildFinderFrame", "CommunityFinderFrame" }) do
		safely(dressFinder, window[key])
	end
	for _, key in ipairs({ "EditStreamDialog", "NotificationSettingsDialog", "RecruitmentDialog", "GuildMemberDetailFrame" }) do
		safely(dressDialog, window[key])
	end
	for _, key in ipairs({ "GuildNameChangeFrame", "CommunityNameChangeFrame", "GuildPostingChangeFrame", "CommunityPostingChangeFrame" }) do
		safely(dressNotice, window[key])
	end
	for _, name in ipairs(DIALOGS) do
		safely(dressDialog, _G[name])
	end
	safely(dressTickets, _G.CommunitiesTicketManagerDialog)
	safely(dressCrosses, _G.CommunitiesGuildTextEditFrame)
	safely(dressCrosses, _G.CommunitiesGuildLogFrame)
end

HUD.Part(function()
	if not T.Settings.Get("guild.on") then
		return
	end
	if _G.CommunitiesFrame then
		dress()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_Communities", dress)
	end
end)
