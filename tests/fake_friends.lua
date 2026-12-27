-- The game's social window, built like Blizzard_SocialUI/Mainline, and the dialogs of Blizzard_AddFriend.
-- client:social(page) opens it on a page ("Friends", "RaidList" ...), client:people(page, cards) fills a list,
-- client:raid(members) fills the raid page. options.noSocial leaves the window out.
-- client.parts has small makers of the game's parts, for the guild window's stand-in as well.
return function(_, client, env, options)
	local GOLD, WHITE = { 1, 0.82, 0 }, { 1, 1, 1 }
	local M = {}
	client.parts = M
	-- Every frame of the game knows its kind.
	local create = env.CreateFrame
	function env.CreateFrame(kind, ...)
		local f = create(kind, ...)
		f.GetObjectType = f.GetObjectType or function() return kind end
		return f
	end
	function M.at(w, ...) w:SetPoint(...); return w end
	local at = M.at
	function M.child(parent, kind, name, width, height)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		f:SetSize(width or 1, height or 1)
		return f
	end
	local child = M.child
	function M.atlas(frame, name, layer, width, height)
		local t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetAtlas(name)
		if width then t:SetSize(width, height); t:SetPoint("CENTER") else t:SetAllPoints(frame) end
		return t
	end
	local atlas = M.atlas
	function M.words(frame, text, color, size)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		f:SetPoint("CENTER")
		-- The game's fonts have a shadow.
		f.shadow = { 1, -1 }
		function f:SetShadowOffset(x, y) self.shadow = { x, y } end
		return f
	end
	local words = M.words
	-- Only boxes to tick know a picture for ticked.
	local function typed(b, kind)
		function b:GetObjectType() return kind end
		if kind ~= "CheckButton" then b.GetCheckedTexture, b.GetDisabledCheckedTexture = nil, nil end
		return b
	end
	-- UIPanelButtonTemplate: three pieces and words.
	function M.button(parent, text, width, name)
		local b = typed(client.windowButton(parent, name, width or 100, 22), "Button")
		b.Left, b.Middle, b.Right = atlas(b, "left"), atlas(b, "middle"), atlas(b, "right")
		b:SetText(text)
		return at(b, "BOTTOM")
	end
	-- One picture for the whole button, as AddFriendButtonTemplate.
	function M.whole(parent, text)
		local b = typed(client.windowButton(parent, nil, 131, 22), "Button")
		b.Text = b.words
		b:SetText(text)
		return at(b, "BOTTOM")
	end
	function M.stretch(parent, text)
		local b = typed(client.windowButton(parent, nil, 60, 20), "Button")
		b.MiddleMiddle, b.Text = atlas(b, "stretch"), b.words
		b:SetText(text)
		return at(b, "TOPRIGHT")
	end
	function M.round(parent, name)
		local b = typed(client.windowButton(parent, name, 24, 24), "Button")
		b.Icon = atlas(b, "sign")
		return at(b, "TOPRIGHT")
	end
	function M.check(parent, key)
		local b = typed(client.windowButton(parent, nil, 24, 24, "CheckButton"), "CheckButton")
		b[key or "Text"] = words(b, "Yes")
		return at(b, "LEFT")
	end
	function M.dropdown(parent, text)
		local b = typed(client.windowButton(parent, nil, 120, 25), "DropdownButton")
		b.Background, b.Arrow, b.Text = atlas(b, "dropdown"), atlas(b, "arrow"), words(b, text or "All")
		return at(b, "TOPLEFT")
	end
	function M.field(parent, name)
		local b = at(typed(child(parent, "EditBox", name, 150, 20), "EditBox"), "CENTER")
		b.font, b.fontSize = "Fonts\\FRIZQT__.TTF", 12
		b.Left, b.Middle, b.Right = atlas(b, "left"), atlas(b, "middle"), atlas(b, "right")
		return b
	end
	function M.scrollBar(parent)
		local bar = at(child(parent, "Frame", nil, 8, 100), "RIGHT")
		bar.Track = at(child(bar, "Frame", nil, 8, 60), "CENTER")
		atlas(bar.Track, "track")
		bar.Track.Thumb = at(child(bar.Track, "Button", nil, 8, 30), "TOP")
		atlas(bar.Track.Thumb, "thumb")
		bar.Back, bar.Forward = child(bar, "Button"), child(bar, "Button")
		bar.Back.Texture, bar.Forward.Texture = atlas(bar.Back, "up"), atlas(bar.Forward, "down")
		bar.Background = atlas(bar, "marble")
		return bar
	end
	function M.list(pane, box, bar)
		local b = child(pane)
		b:SetPoint("TOPLEFT", 10, -60); b:SetPoint("BOTTOMRIGHT", -20, 30)
		b.told, b.rows, b.data, b.pad = {}, {}, {}, { 0, 0, 0, 3 }
		function b:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
		pane[box or "ScrollBox"], pane[bar or "ScrollBar"] = b, M.scrollBar(pane)
		return b
	end
	-- A dialog with a border of its own.
	function M.dialog(parent, name, key, borderKey)
		local d = child(parent, "Frame", name, 300, 200)
		at(d, "CENTER")
		d:Hide()
		if borderKey then
			d[borderKey] = child(d)
			d[borderKey]:SetAllPoints(d)
			atlas(d[borderKey], "DialogBorder")
		end
		if key then parent[key] = d end
		return d
	end
	function M.pool()
		local p = { active = {} }
		function p:EnumerateActive() return pairs(self.active) end
		return p
	end
	-- PortraitFrameTemplate.
	function M.window(name, width, height)
		local w = child(env.UIParent, "Frame", name, width, height)
		at(w, "TOPLEFT", 16, -116)
		w:SetFrameLevel(10)
		w:Hide()
		w.NineSlice = child(w)
		w.NineSlice:SetAllPoints(w)
		atlas(w.NineSlice, "UI-Frame-Metal")
		w.Bg, w.TopTileStreaks = atlas(w, "UI-Background-Rock", "BACKGROUND"), atlas(w, "_UI-Frame-TopTileStreaks", "BORDER")
		w.PortraitContainer = at(child(w), "TOPLEFT")
		local p = w.PortraitContainer
		p.portrait = atlas(p, "Icon2", "OVERLAY", 62, 62)
		p.CircleMask = p:CreateMaskTexture()
		p.CircleMask:SetAllPoints(p.portrait)
		p.portrait:AddMaskTexture(p.CircleMask)
		w.TitleContainer = at(child(w, nil, nil, 200, 20), "TOP")
		w.TitleContainer.TitleText = words(w.TitleContainer, "Title", WHITE)
		w.CloseButton = typed(client.windowButton(w, nil, 24, 24), "Button")
		at(w.CloseButton, "TOPRIGHT")
		return w
	end

	for name, size in pairs({ UserScaledFontHeader = 14, UserScaledFontBody = 12 }) do
		env.CreateFont(name):SetFont("Fonts\\FRIZQT__.TTF", size)
	end
	env.SocialUITabType = { Friends = 1, FriendRequests = 2, QuickJoin = 3, RaidList = 4, RecruitAFriend = 5, RecentAllies = 6 }
	local PAGES = { "Friends", "RecentAllies", "QuickJoin", "FriendRequests", "RecruitAFriend", "RaidList" }
	local KEYS = { Friends = "FriendsList", RecentAllies = "RecentAlliesList", QuickJoin = "QuickJoinFrame", FriendRequests = "FriendRequestsList",
		RecruitAFriend = "RecruitAFriendFrame", RaidList = "RaidFrame" }

	-- ------------------------------------------------------------- dialogs
	local add = M.dialog(env.UIParent, "AddFriendFrame", nil, "Border")
	add.CloseButton = M.round(add)
	add.InfoFrame = child(add)
	add.InfoFrame.OkayButton = M.whole(add.InfoFrame, "Okay")
	add.EntryFrame = child(add)
	M.round(add.EntryFrame, "AddFriendEntryFrameInfoButton")
	add.EntryFrame.EditBoxContainer = child(add.EntryFrame)
	local entry = add.EntryFrame.EditBoxContainer
	entry.NameEditBox = M.field(entry, "AddFriendNameEditBox")
	entry.AcceptButton, entry.CancelButton = M.whole(entry, "Send"), M.whole(entry, "Cancel")
	add.EntryFrame.ErrorMessage = words(add.EntryFrame, "No such player", { 1, 0.1, 0.1 })
	local invite = M.dialog(env.UIParent, "BattleNetInviteFrame", nil, "Border")
	invite.InviteText = words(invite, "Invite")
	invite.SendButton, invite.CancelButton = M.button(invite, "Send"), M.button(invite, "Cancel")
	local others = M.dialog(env.UIParent, "FriendsFriendsFrame", nil, "Border")
	others.Title, others.FriendsDropdown = words(others, "Friends of"), M.dropdown(others)
	others.SendRequestButton, others.CloseButton = M.button(others, "Send"), M.button(others, "Close")
	others.ScrollFrameBorder = child(others)
	M.list(others)
	if options.noSocial then return end

	-- ------------------------------------------------------------- the window
	local w = M.window("SocialUIFrame", 410, 675)
	w.TopFade, w.BottomFade = atlas(w, "fade"), atlas(w, "fade")
	local bar = at(child(w, nil, nil, 413, 50), "TOP", 0, -22)
	w.BattleNetBar, bar.Background = bar, atlas(bar, "bar")
	local c = at(child(bar, nil, nil, 400, 32), "LEFT")
	bar.ControlsContainer, c.BattleNetBackground = c, atlas(c, "battlenet")
	c.OnlineStatusDropdown, c.BattleNetMenuButton = M.dropdown(c, "on"), M.round(c)
	local tag = at(child(c), "CENTER")
	c.PersonalBattleTagDisplay, tag.DisplayText = tag, words(tag, "Me#1234", WHITE)
	function c:LayoutPersonalBattleTagDisplayText() tag.DisplayText:ClearAllPoints(); tag.DisplayText:SetPoint("CENTER", self.BattleNetBackground) end
	tag.CopyBattleTagToClipboardButton, tag.BattleNetUnavailableNoticeButton = M.round(tag), M.round(tag)

	local function contacts(key)
		local page = child(w)
		w[key] = page
		page:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, 5); page:SetPoint("BOTTOMRIGHT")
		page.TopDivider, page.BottomDivider = atlas(page, "divider"), atlas(page, "divider")
		page.FriendsDisabledText = words(page, "Off")
		page.ActionButton = M.button(page, "Add friend")
		page.ActionButton.Center, page.ActionButton.Middle = page.ActionButton.Middle, nil
		local filter = at(child(page, nil, nil, 400, 50), "TOP")
		page.FilterBar, filter.SearchFilterDropdown = filter, M.dropdown(filter)
		filter.SearchFilterDropdown.ResetButton = M.round(filter.SearchFilterDropdown)
		local search = at(child(filter, "EditBox", nil, 150, 20), "RIGHT")
		filter.SearchBar, search.font, search.fontSize = search, "Fonts\\FRIZQT__.TTF", 12
		search.Background, search.searchIcon, search.Instructions = atlas(search, "field"), atlas(search, "magnifier"), words(search, "Search")
		search.clearButton = M.round(search)
		M.list(page)
		return page
	end
	for _, key in ipairs({ "FriendsList", "RecentAlliesList", "QuickJoinFrame", "FriendRequestsList" }) do contacts(key) end
	if not options.noRecruits then
		local page = contacts("RecruitAFriendFrame")
		local claim = at(child(page, nil, nil, 380, 90), "TOP")
		page.RewardClaiming, claim.Background = claim, atlas(claim, "paper")
		for _, key in ipairs({ "MonthCount", "EarnInfo", "NextRewardName" }) do claim[key] = child(claim); claim[key].Text = words(claim[key], key) end
		claim.ClaimOrViewRewardButton = M.button(claim, "Claim")
		M.list(page, "NoRecruitsScrollBox", "NoRecruitsScrollBar")
		page.Header, page.Count = words(page, "Recruits"), words(page, "0")
	end
	local warning = child(w.FriendRequestsList)
	warning:SetAllPoints(w.FriendRequestsList)
	w.FriendRequestsList.RealIDWarning = warning
	warning.black = atlas(warning, "Color", "BACKGROUND")
	warning.PlayerIcon, warning.BattleNetIcon = atlas(warning, "player"), atlas(warning, "battlenet")
	warning.ContinueButton, warning.ScrollBar = M.button(warning, "Continue"), M.scrollBar(warning)

	-- ------------------------------------------------------------- the raid
	local raid = child(w)
	raid:SetPoint("TOPLEFT", bar, "BOTTOMLEFT"); raid:SetPoint("BOTTOMRIGHT")
	w.RaidFrame, raid.RaidDescription = raid, words(raid, "A raid is")
	raid.AllAssistCheckButton = M.check(raid)
	raid.AllAssistCheckButton.AllText = words(raid.AllAssistCheckButton, "All")
	for _, key in ipairs({ "TankFrame", "HealerFrame", "DamagerFrame" }) do raid[key] = child(raid); raid[key].Count, raid[key].Icon = words(raid[key], "0", WHITE), atlas(raid[key], "UI-LFG-RoleIcon-" .. ({ TankFrame = "Tank", HealerFrame = "Healer", DamagerFrame = "DPS" })[key]) end
	raid.RaidInfoButton, raid.ConvertToRaidButton = M.button(raid, "Raid info"), M.button(raid, "Convert")
	raid.groups, raid.players = {}, {}
	function raid:UpdateContents(members)
		if not self.groups[1] then
			local group = at(child(self, nil, nil, 195, 135), "CENTER")
			atlas(group, "group", "BACKGROUND")
			group.GroupNumberText = words(group, "Group 1")
			self.groups[1] = group
		end
		for i = 1, members or 0 do
			if not self.players[i] then
				local b = env.CreateFrame("Button", nil, self.groups[1], "SecureUnitButtonTemplate")
				b.Background = atlas(b, "member", "BACKGROUND")
				b.CharacterName, b.CharacterLevel, b.CharacterClass = words(b, "", { 0.78, 0.61, 0.43 }), words(b, "60"), words(b, "Warrior")
				self.players[i] = b
			end
		end
	end

	-- ------------------------------------------------------------- beside it
	local ignore = M.window("SocialUIIgnoreList", 300, 400)
	w.IgnoreListFrame, ignore.Inset = ignore, child(ignore)
	ignore.BlockButton, ignore.UnblockButton = M.button(ignore, "Block"), M.button(ignore, "Unblock")
	M.list(ignore)
	local info = M.dialog(w, nil, "RaidInfoFrame", "Border")
	info.CloseButton = M.round(info)
	info.ExtendButton = M.button(info, "Extend")
	M.list(info)
	local cast = M.dialog(w, nil, "BattleNetBroadcastFrame", "Border")
	cast.Title, cast.EditBox = words(cast, "Broadcast"), M.field(cast)
	cast.EditBox.Left, cast.EditBox.TopLeftBorder = nil, cast.EditBox.Left
	cast.UpdateButton, cast.CancelButton = M.button(cast, "Update"), M.button(cast, "Cancel")
	local notice = M.dialog(w, nil, "BattleNetUnavailableNoticeFrame", "Border")
	notice.Text = words(notice, "Not here")

	-- ------------------------------------------------------------- tabs
	w.socialTabPool = M.pool()
	local tabs = {}
	function w:RefreshTabs()
		self.socialTabPool.active = {}
		local last
		for i, name in ipairs(PAGES) do
			if self[KEYS[name]] then
				local t = tabs[i]
				if not t then
					t = child(self, "Button", nil, 43, 55)
					t.Background, t.Icon = atlas(t, "common-sidetab", "BACKGROUND"), atlas(t, "sign", "ARTWORK", 30, 30)
					t.SelectedTexture, t.TabGlow = atlas(t, "common-sidetab-selected", "OVERLAY"), atlas(t, "glow", "OVERLAY")
					t.HighlightTexture = atlas(t, "common-sidetab-hover", "HIGHLIGHT")
					t.Count = words(t, "3")
					t:SetScript("OnClick", function() client:social(name) end)
					tabs[i] = t
				end
				t.tabData = { tabType = env.SocialUITabType[name], tabOrder = i }
				t:ClearAllPoints()
				if last then t:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -3) else t:SetPoint("TOPLEFT", self, "TOPRIGHT", 0, -122) end
				t.enabled = not (name == "RaidList" and client.noRaid)
				self.socialTabPool.active[t], last = true, t
			end
		end
	end
	function client:social(name)
		w:RefreshTabs()
		for key, page in pairs(KEYS) do if w[page] then w[page]:SetShown(key == name) end end
		for _, t in pairs(tabs) do t.SelectedTexture:SetShown(t.tabData.tabType == env.SocialUITabType[name]) end
		w:Show()
		self:settle()
		return w
	end
	function client:raid(members) raid:UpdateContents(members); self:settle(); return raid end

	-- ------------------------------------------------------------- rows
	local make = {}
	function make.header(box)
		local b = typed(client.windowButton(box, nil, 380, 24), "Button")
		b.ButtonText = b.words
		b.CollapseButton = M.round(b)
		function b:UpdateCollapsedState(folded) self.CollapseButton.Icon:SetAtlas(folded and "common-button-list-plus" or "common-button-list-minus") end
		function b:CheckHighlightTitle(over) self.ButtonText:SetTextColor(unpack(over and WHITE or { 0.5, 0.5, 0.5 })) end
		b:UpdateCollapsedState(false)
		return b
	end
	local function party(b)
		local p = M.round(b)
		p.ActionIcon = atlas(p, "friends-icon-friendsAvailable")
		function p:RefreshIcon(grouped) self.ActionIcon:SetAtlas("friends-icon-friends" .. (grouped and "InGroup" or "Available") .. (self:IsEnabled() and "" or "-dis")) end
		b.PartyButton = p
	end
	local function presence(b)
		b.PresenceHolder = child(b, "Frame", nil, 19, 19)
		b.PresenceHolder.PresenceIcon = atlas(b.PresenceHolder, "friends-status-online")
		function b:LayoutScaledPresenceHolderAnchors() self.PresenceHolder:ClearAllPoints(); self.PresenceHolder:SetPoint("CENTER", self, "TOPLEFT", 3, -4) end
		b:LayoutScaledPresenceHolderAnchors()
	end
	local function card(box, texts)
		local b = typed(client.windowButton(box, nil, 380, 60), "Button")
		b.Background = atlas(b, "friends-card-default", "BACKGROUND")
		for _, key in ipairs(texts) do b[key] = words(b, key, WHITE) end
		return b
	end
	function make.friend(box)
		local b = card(box, { "FriendName", "Name", "Level", "Class", "Location" })
		party(b); presence(b)
		b.FriendName:ClearAllPoints(); b.FriendName:SetPoint("TOPLEFT", b.PresenceHolder, "BOTTOMRIGHT", -4, 3)
		return b
	end
	function make.ally(box) local b = card(box, { "Name", "Level", "Class", "MostRecentInteraction", "Location" }); party(b); presence(b); return b end
	function make.request(box)
		local b = card(box, { "RequestTimestamp", "Name", "FriendType" })
		b.AcceptButton, b.DeclineButton = M.round(b), M.round(b)
		b.AcceptButton.Text = words(b.AcceptButton, "Accept")
		return b
	end
	function make.recruit(box) local b = card(box, { "Name", "CharacterName", "InfoText" }); presence(b); return b end
	function make.queue(box)
		local b = child(box, "Frame", nil, 380, 60)
		b.Background, b.Highlight, b.Selected = atlas(b, "card"), atlas(b, "light"), atlas(b, "selected")
		b.Members, b.Queues = { words(b, "One") }, { words(b, "Deadmines") }
		b.SetSelected = function(self, on) self.Selected:SetShown(on); self.Highlight:SetAlpha(on and 0 or 0.5) end
		b:SetSelected(false)
		return b
	end
	function make.spacer(box) return child(box, "Frame", nil, 380, 5) end
	function make.line(box) local b = typed(client.windowButton(box, nil, 200, 20), "Button"); b.Name = words(b, "Someone"); return b end
	-- cards: { { kind, fill = function(row) end } }
	function client:people(box, cards)
		local list = {}
		for i, def in ipairs(cards) do list[i] = { header = def[1] == "header", new = make[def[1]], fill = def.fill or function() end } end
		self:rows(box, list)
		self:settle()
		return box.rows
	end
end
