-- The game's window for the guild and communities, built like Blizzard_Communities.
-- client:guild(mode) opens it in a display mode ("CHAT", "ROSTER" ...), client:guildRows(box, kind, fill, count)
-- fills a list. options.noFinder leaves out the finder. Needs client.parts from fake_friends.lua.
return function(_, client, env, options)
	local M = client.parts
	local at, child, atlas, words = M.at, M.child, M.atlas, M.words
	local WHITE = { 1, 1, 1 }
	local function inset(parent, key)
		local f = child(parent)
		f:SetAllPoints(parent)
		f.Bg, f.NineSlice = atlas(f, "marble", "BACKGROUND"), child(f)
		atlas(f.NineSlice, "InsetFrame")
		parent[key or "InsetFrame"] = f
		return f
	end
	local function part(parent, key, width, height)
		local f = child(parent, "Frame", nil, width or 300, height or 200)
		at(f, "CENTER")
		parent[key] = f
		return f
	end
	local function sideTab(parent, key, after)
		local b = client.windowButton(parent, nil, 32, 32, "CheckButton")
		b.GetDisabledCheckedTexture = nil
		b.border, b.Icon, b.IconOverlay = atlas(b, "SpellBook-SkillLineTab"), atlas(b, "Icon1"), atlas(b, "overlay")
		b.IconOverlay:Hide()
		if after then b:SetPoint("TOPLEFT", after, "BOTTOMLEFT", 0, -20) end
		parent[key] = b
		return b
	end
	local function columns(parent)
		local display = part(parent, "ColumnDisplay", 300, 24)
		display.Background, display.TopTileStreaks = atlas(display, "bg"), atlas(display, "streaks")
		display.columnHeaders = M.pool()
		function display:LayoutColumns(names)
			self.columnHeaders.active = {}
			self.made = self.made or {}
			for i, name in ipairs(names) do
				self.made[i] = self.made[i] or M.button(self, name, 60)
				self.columnHeaders.active[self.made[i]] = true
			end
		end
		display:LayoutColumns({ "Name" })
		return display
	end
	local function scrolling(parent, key)
		local f = child(parent, "ScrollFrame", nil, 200, 100)
		at(f, "CENTER")
		parent[key], f.ScrollBar = f, M.scrollBar(f)
		return f
	end

	-- ------------------------------------------------------------- the window
	local w = M.window("CommunitiesFrame", 814, 426)
	inset(w, "Inset")
	local over = child(w)
	over:SetAllPoints(w)
	w.PortraitOverlay = over
	for _, key in ipairs({ "Portrait", "TabardBackground", "TabardEmblem", "TabardBorder" }) do over[key] = atlas(over, key, "OVERLAY", 60, 60) end
	over.CircleMask = over:CreateMaskTexture()
	over.CircleMask:SetSize(60, 60); over.CircleMask:SetPoint("TOPLEFT", -5, 8)
	over.Portrait:AddMaskTexture(over.CircleMask)
	w.MaximizeMinimizeFrame = child(w)
	w.MaximizeMinimizeFrame.MaximizeButton, w.MaximizeMinimizeFrame.MinimizeButton = M.round(w.MaximizeMinimizeFrame), M.round(w.MaximizeMinimizeFrame)
	local last
	for _, key in ipairs({ "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }) do last = sideTab(w, key, last) end
	w.ChatTab:SetPoint("TOPLEFT", w, "TOPRIGHT", 0, -36)
	for _, key in ipairs({ "StreamDropdown", "GuildMemberListDropdown", "CommunityMemberListDropdown", "CommunitiesListDropdown" }) do w[key] = M.dropdown(w) end
	w.AddToChatButton = M.round(w)
	w.AddToChatButton.Arrow, w.AddToChatButton.Label = atlas(w.AddToChatButton, "arrow"), words(w.AddToChatButton, "Add")
	w.InviteButton, w.GuildLogButton = M.button(w, "Invite"), M.button(w, "Log")
	local control = child(w)
	w.CommunitiesControlFrame = control
	for _, key in ipairs({ "CommunitiesSettingsButton", "GuildControlButton", "GuildRecruitmentButton" }) do control[key] = M.button(control, key) end
	w.PostingExpirationText = child(w)
	w.PostingExpirationText.ExpirationTimeText = words(w.PostingExpirationText, "Expires")

	-- ------------------------------------------------------------- lists
	local clubs = part(w, "CommunitiesList", 170, 380)
	clubs.Bg, clubs.TopFiligree, clubs.BottomFiligree = atlas(clubs, "bg"), atlas(clubs, "top"), atlas(clubs, "bottom")
	clubs.FilligreeOverlay = child(clubs)
	inset(clubs)
	M.list(clubs)
	local roster = part(w, "MemberList")
	roster.MemberCount = words(roster, "5 online")
	roster.WatermarkFrame, roster.ShowOfflineButton = child(roster), M.check(roster)
	columns(roster); inset(roster); M.list(roster)
	local applicants = part(w, "ApplicantList")
	columns(applicants); inset(applicants); M.list(applicants)

	-- ------------------------------------------------------------- chat
	w.Chat = child(w)
	w.Chat.ScrollBar = M.scrollBar(w.Chat)
	inset(w.Chat)
	M.button(w.Chat, "Unread", 120, "JumpToUnreadButton")
	w.ChatEditBox = M.field(w)
	w.ChatEditBox.Mid, w.ChatEditBox.Middle = w.ChatEditBox.Middle, nil

	-- ------------------------------------------------------------- benefits
	local benefits = part(w, "GuildBenefitsFrame")
	atlas(benefits, "InsetBorder")
	local perks, rewards = part(benefits, "Perks"), part(benefits, "Rewards")
	atlas(perks, "paper")
	perks.TitleText, rewards.TitleText, rewards.Bg = words(perks, "Perks"), words(rewards, "Rewards"), atlas(rewards, "paper")
	M.list(perks); M.list(rewards)
	benefits.GuildRewardsTutorialButton = M.round(benefits)
	benefits.GuildAchievementPointDisplay = child(benefits)
	benefits.GuildAchievementPointDisplay.SumText = words(benefits.GuildAchievementPointDisplay, "120")
	local faction = part(benefits, "FactionFrame")
	faction.Label = words(faction, "Reputation")
	local bar = part(faction, "Bar", 200, 18)
	for _, key in ipairs({ "Left", "Right", "Middle", "BG", "Progress", "Shadow" }) do bar[key] = atlas(bar, key) end
	bar.Label = words(bar, "100 / 200")

	-- ------------------------------------------------------------- information
	local details = part(w, "GuildDetailsFrame")
	atlas(details, "InsetBorder")
	local info, news = part(details, "Info"), part(details, "News")
	info.TitleText, info.BG, info.Challenges = words(info, "Information"), atlas(info, "challenges"), {}
	for i = 1, 4 do info.Challenges[i] = child(info); info.Challenges[i].label = words(info.Challenges[i], "Dungeon") end
	info.EditMOTDButton, info.EditDetailsButton = M.button(info, "Edit"), M.button(info, "Edit")
	scrolling(info, "MOTDScrollFrame")
	local text = scrolling(info, "DetailsFrame")
	local held = child(text)
	held.Details = words(held, "We are")
	function text:GetScrollChild() return held end
	news.Header, news.TitleText, news.SetFiltersButton = atlas(news, "header"), words(news, "News"), M.button(news, "Filters")
	M.list(news)
	local settings = part(w, "GuildPreferredPlaySettingsFrame")
	settings.Title, settings.LocaleDropdown, settings.LocaleApplyButton = words(settings, "Settings"), M.dropdown(settings), M.button(settings, "Apply")

	-- ------------------------------------------------------------- invitations and the finder
	local function join(parent)
		local d = M.dialog(parent, nil, "RequestToJoinFrame", "BG")
		d.DialogLabel, d.Apply, d.Cancel = words(d, "Join"), M.button(d, "Apply"), M.button(d, "Cancel")
		d.MessageFrame = child(d)
		d.MessageFrame.TopLeftTex, d.MessageFrame.MessageScroll = atlas(d.MessageFrame, "box"), scrolling(d.MessageFrame, "MessageScroll")
		return d
	end
	for _, key in ipairs({ "InvitationFrame", "ClubFinderInvitationFrame", "TicketFrame" }) do
		local page = part(w, key)
		page.paper = atlas(page, "communities-widebackground")
		page.Icon, page.IconRing, page.Name = atlas(page, "Icon1"), atlas(page, "ring"), words(page, "Club")
		inset(page)
		page.AcceptButton, page.DeclineButton = M.button(page, "Accept"), M.button(page, "Decline")
		if key == "ClubFinderInvitationFrame" then
			local warn = M.dialog(page, nil, "WarningDialog", "BG")
			warn.Accept, warn.Cancel = M.button(warn, "Okay"), M.button(warn, "Cancel")
			join(page)
		end
	end
	if not options.noFinder then
		for _, key in ipairs({ "GuildFinderFrame", "CommunityFinderFrame" }) do
			local page = part(w, key, 600, 380)
			local list = part(page, "OptionsList")
			for _, name in ipairs({ "ClubFilterDropdown", "ClubSizeDropdown", "SortByDropdown" }) do list[name] = M.dropdown(list); list[name].Label = words(list[name], name) end
			list.TankRoleFrame = child(list)
			list.TankRoleFrame.Checkbox = M.check(list.TankRoleFrame)
			list.TankRoleFrame.Icon = atlas(list.TankRoleFrame, "UI-LFG-RoleIcon-Tank")
			list.SearchBox, list.Search = M.field(list), M.button(list, "Search")
			for _, name in ipairs({ "GuildCards", "PendingGuildCards" }) do
				local cards = part(page, name)
				cards.Cards = {}
				for i = 1, 3 do
					local c = client.windowButton(cards, nil, 160, 200)
					c.CardBackground, c.GuildBannerEmblemLogo, c.Name, c.RequestJoin = atlas(c, "card"), atlas(c, "logo"), words(c, "Guild", WHITE), M.button(c, "Request")
					cards.Cards[i] = at(c, "LEFT")
				end
				cards.PreviousPage, cards.NextPage = M.round(cards), M.round(cards)
			end
			for _, name in ipairs({ "CommunityCards", "PendingCommunityCards" }) do M.list(part(page, name)) end
			inset(page).GuildDescription = words(page.InsetFrame, "Search for a guild")
			inset(page, "DisabledFrame").Title = words(page.DisabledFrame, "Off")
			join(page)
			sideTab(page, "ClubFinderSearchTab"):SetPoint("TOPLEFT", page, "TOPRIGHT", 9, 47)
			sideTab(page, "ClubFinderPendingTab", page.ClubFinderSearchTab)
			function page:UpdatePendingTab() self.ClubFinderPendingTab:SetEnabled(client.pending or false) end
			function page:UpdateType() self:UpdatePendingTab() end
			page:UpdateType()
		end
	end

	-- ------------------------------------------------------------- dialogs
	local stream = M.dialog(w, nil, "EditStreamDialog", "BG")
	stream.TitleLabel, stream.NameEdit, stream.TypeCheckbox = words(stream, "Channel"), M.field(stream), M.check(stream)
	stream.Accept, stream.Delete, stream.Cancel = M.button(stream, "Okay"), M.button(stream, "Delete"), M.button(stream, "Cancel")
	local notify = M.dialog(w, nil, "NotificationSettingsDialog")
	notify.BG = atlas(notify, "Color")
	inset(notify, "Selector")
	notify.Selector.OkayButton = M.button(notify.Selector, "Okay")
	notify.ScrollFrame = scrolling(notify, "ScrollFrame")
	local recruit = M.dialog(w, nil, "RecruitmentDialog", "BG")
	recruit.ShouldListClub, recruit.Accept = child(recruit), M.button(recruit, "Okay")
	recruit.ShouldListClub.Button = M.check(recruit.ShouldListClub, "Label")
	local member = M.dialog(w, nil, "GuildMemberDetailFrame", "Border")
	member.Name, member.CloseButton, member.RemoveButton = words(member, "Someone", WHITE), M.round(member), M.button(member, "Remove")
	for _, key in ipairs({ "NoteBackground", "OfficerNoteBackground" }) do inset(member, key); member[key].PersonalNoteText = words(member[key], "Note") end
	for _, key in ipairs({ "GuildNameChangeFrame", "CommunityNameChangeFrame", "GuildPostingChangeFrame", "CommunityPostingChangeFrame" }) do
		local f = M.dialog(w, nil, key)
		f.paper, f.CloseButton, f.Button, f.EditBox = atlas(f, "paper"), M.round(f), M.button(f, "Change"), M.field(f)
	end
	M.dialog(env.UIParent, "CommunitiesSettingsDialog", nil, "BG").Accept = nil
	env.CommunitiesSettingsDialog.Accept = M.button(env.CommunitiesSettingsDialog, "Okay")
	local ticket = M.dialog(env.UIParent, "CommunitiesTicketManagerDialog")
	ticket.Background, ticket.Icon, ticket.Copy = atlas(ticket, "Color"), atlas(ticket, "Icon1"), M.button(ticket, "Copy")
	local manager = part(ticket, "InviteManager")
	manager.ArtOverlay = child(manager)
	columns(manager); M.list(manager)
	manager.ScrollBox.Background = atlas(manager.ScrollBox, "marble")
	for _, name in ipairs({ "CommunitiesGuildTextEditFrame", "CommunitiesGuildLogFrame" }) do
		local f = M.dialog(env.UIParent, name)
		f.paper, f.cross, f.close = atlas(f, "TranslucentFrame"), M.round(f), M.button(f, "Close")
		inset(f, "Container")
		scrolling(f.Container, "ScrollFrame")
	end
	local filters = M.dialog(env.UIParent, "CommunitiesGuildNewsFiltersFrame")
	filters.paper, filters.CloseButton = atlas(filters, "TranslucentFrame"), M.round(filters)
	filters.GuildNewsFilterButtons = { M.check(filters), M.check(filters) }

	-- ------------------------------------------------------------- pages
	local MODES = { CHAT = { "CommunitiesList", "Chat", "ChatEditBox" }, ROSTER = { "CommunitiesList", "MemberList" }, GUILD_APPLICANT_LIST = { "CommunitiesList", "ApplicantList" },
		INVITATION = { "CommunitiesList", "InvitationFrame" }, TICKET = { "CommunitiesList", "TicketFrame" }, GUILD_FINDER = { "CommunitiesList", "GuildFinderFrame" },
		COMMUNITY_FINDER = { "CommunitiesList", "CommunityFinderFrame" }, GUILD_BENEFITS = { "CommunitiesList", "GuildBenefitsFrame" },
		GUILD_INFO = { "CommunitiesList", "GuildDetailsFrame" }, GUILD_PREFERRED_PLAY_SETTINGS = { "CommunitiesList", "GuildPreferredPlaySettingsFrame" }, MINIMIZED = { "Chat", "ChatEditBox" } }
	client.guildModes = MODES
	function w:UpdateCommunitiesTabs()
		for _, key in ipairs({ "RosterTab", "GuildBenefitsTab", "GuildInfoTab" }) do self[key]:SetShown(client.inGuild ~= false) end
		self.GuildPreferredPlaySettingsTab:Hide()
		self.ChatTab.IconOverlay:SetShown(client.chatLocked or false)
	end
	function w:ValidateDisplayMode() end
	function client:guild(mode)
		for _, list in pairs(MODES) do for _, key in ipairs(list) do if w[key] then w[key]:Hide() end end end
		for _, key in ipairs(MODES[mode]) do if w[key] then w[key]:Show() end end
		w.PortraitOverlay:SetShown(mode ~= "MINIMIZED")
		w:Show()
		w:UpdateCommunitiesTabs()
		w:ValidateDisplayMode()
		self:settle()
		return w
	end

	-- ------------------------------------------------------------- rows
	local make = {}
	local function row(box, height, texts)
		local b = client.windowButton(box, nil, 200, height)
		for _, key in ipairs(texts) do b[key] = words(b, key, WHITE) end
		return b
	end
	function make.club(box)
		local b = row(box, 68, { "Name" })
		for _, key in ipairs({ "Background", "Selection", "NewCommunityFlash", "Icon", "GuildTabardBackground", "GuildTabardBorder" }) do b[key] = atlas(b, key) end
		return b
	end
	function make.member(box)
		local b = row(box, 20, { "Level", "Zone", "Rank", "Note", "GuildInfo" })
		b.NameFrame, b.Class = child(b), atlas(b, "classes")
		b.expanded, b.info = true, { classID = 8 }
		function b:GetMemberInfo() return self.info end
		function b:RefreshExpandedColumns() self.Class:SetTexCoord(0, 0.25, 0, 0.25) end
		b.NameFrame.Name = words(b.NameFrame, "Someone", { 0.78, 0.61, 0.43 })
		b.CancelInvitationButton = M.round(b)
		local head = client.windowButton(b, nil, 200, 20)
		b.ProfessionHeader = head
		for _, key in ipairs({ "Left", "Right", "Middle", "ExpandedIcon", "CollapsedIcon", "Icon" }) do head[key] = atlas(head, key) end
		head.Name, head.AllRecipes = words(head, "Cooking"), M.button(head, "All")
		return b
	end
	function make.applicant(box)
		local b = row(box, 20, { "Level", "Name", "ItemLevel", "Note", "RequestStatus" })
		b.CancelInvitationButton, b.InviteButton = M.round(b), M.stretch(b, "Invite")
		b.RoleIcon1 = atlas(b, "UI-LFG-RoleIcon-Healer-Micro-GroupFinder")
		b.Class, b.Info = atlas(b, "classes"), { classID = 8 }
		function b:UpdateMemberInfo(info) self.Info = info; self.Class:SetTexCoord(0, 0.25, 0, 0.25) end
		return b
	end
	function make.perk(box)
		local b = row(box, 44, { "Name" })
		b.Left, b.Right, b.Icon, b.NormalBorder, b.DisabledBorder = atlas(b, "l"), atlas(b, "r"), atlas(b, "Icon1"), child(b), child(b)
		return b
	end
	function make.reward(box)
		local b = row(box, 47, { "Name", "SubText" })
		b.Icon, b.Lock, b.DisabledBG = atlas(b, "Icon2"), atlas(b, "lock"), atlas(b, "dark")
		return b
	end
	function make.news(box) local b = row(box, 18, { "text", "dash" }); b.header, b.icon = atlas(b, "header"), atlas(b, "icon"); return b end
	function make.community(box) local b = row(box, 80, { "Name", "Description" }); b.Background, b.HighlightBackground = atlas(b, "card"), b:GetHighlightTexture(); return b end
	function make.ticket(box) local b = row(box, 20, { "Creator", "Link" }); b.Stripe, b.CopyLinkButton, b.RevokeButton = atlas(b, "stripe"), M.stretch(b, "Copy"), M.round(b); return b end
	-- mark: what the game's data for each row has set, such as "setJoinCommunity".
	function client:guildRows(box, kind, fill, count, mark)
		local list = {}
		for i = 1, count or 2 do list[i] = { new = make[kind], fill = function(row) if mark then box.data[i][mark] = true end; if fill then fill(row) end end } end
		self:rows(box, list)
		self:settle()
		return box.rows
	end
end
