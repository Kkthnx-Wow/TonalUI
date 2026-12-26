-- The game's window for the guild and communities in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end

local function same(role, T, part, what)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01, what); near(part.painted[2], g, 0.01, what); near(part.painted[3], b, 0.01, what)
end

test("the guild window opens on every page without an error", function()
	local client = start()
	for mode in pairs(client.guildModes) do client:guild(mode); noErrors(client) end
end)

test("the frame of the guild window is ours, and the title moves when it is small", function()
	local client, T = start()
	local w = client:guild("CHAT")
	for _, art in ipairs({ w.NineSlice, w.Bg, w.TopTileStreaks, w.Inset, w.Chat.InsetFrame, w.ChatEditBox.Left, w.InviteButton.Left, w.StreamDropdown.Background }) do equal(art.alpha, 0) end
	equal(glyph(w.CloseButton).icon, "close")
	equal(glyph(w.MaximizeMinimizeFrame.MinimizeButton).icon, "remove")
	local title = w.TitleContainer.TitleText
	local large = title:GetLeft() - w:GetLeft()
	near(large, T.Character.WORDS, 0.1)
	client:guild("MINIMIZED")
	equal(title:GetLeft() - w:GetLeft() < large, true)
	client:guild("CHAT")
	near(title:GetLeft() - w:GetLeft(), large, 0.1)
	noErrors(client)
end)

test("the tabs of the guild window stand on a rail of the height they need", function()
	local client, T = start()
	local w = client:guild("CHAT")
	local icons = {}
	for i, key in ipairs({ "ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab" }) do
		icons[i] = glyph(w[key]).icon
		equal(w[key].Icon.alpha, 0); equal(w[key].border.alpha, 0)
	end
	equal(table.concat(icons, " "), "chat groups star info tune")
	local function rail() for _, part in ipairs(w.children) do if part.isFrame and part.width == 60 and part.kind == "Frame" and part ~= w.PortraitContainer then return part end end end
	local tall = rail():GetHeight()
	client.inGuild, client.chatLocked = false, true
	client:guild("CHAT")
	equal(rail():GetHeight() < tall, true)
	near(glyph(w.ChatTab).alpha, T.Controls.DisabledContent, 0.001)
	noErrors(client)
end)

test("the list of communities stays ours when the game sets its pictures again", function()
	local client, T = start()
	local w = client:guild("CHAT")
	local green = false
	local function fill(row)
		row.Selection:SetAtlas("communities-nav-button-green-pressed")
		row.Name:SetTextColor(unpack(green and { 0.1, 1, 0.1 } or { 1, 0.82, 0 }))
	end
	local row = client:guildRows(w.CommunitiesList.ScrollBox, "club", fill)[1]
	equal(row.Background.alpha, 0)
	equal(row.Selection.atlas, nil)
	same("nightContainer", T, row.Selection, "selected")
	same("onNightVariant", T, row.Name, "name")
	local parts = #row.children
	green = true
	client:guildRows(w.CommunitiesList.ScrollBox, "club", fill)
	equal(#row.children, parts)
	equal(row.Selection.atlas, nil)
	near(row.Name.painted[1], 0.1, 0.01, "a color with a meaning stays")
	noErrors(client)
end)

test("the entries to join or find a community have our signs and color", function()
	local client, T = start()
	local w = client:guild("CHAT")
	local box, usable = w.CommunitiesList.ScrollBox, true
	local function fill(row) row:SetEnabled(usable); row.Name:SetTextColor(unpack(usable and { 0.1, 1, 0.1 } or { 0.5, 0.5, 0.5 })) end
	for mark, icon in pairs({ setJoinCommunity = "add", setFindCommunity = "search", setGuildFinder = "groups" }) do
		usable = true
		local row = client:guildRows(box, "club", fill, 1, mark)[1]
		equal(glyph(row).icon, icon); equal(glyph(row):IsShown(), true)
		equal(row.Icon.alpha, 0); equal(row.GuildTabardBorder.alpha, 0)
		same("nightPrimary", T, row.Name, "name")
		usable = false
		client:guildRows(box, "club", fill, 1, mark)
		near(glyph(row).alpha, T.Controls.DisabledContent, 0.001)
		near(row.Name.painted[1], 0.5, 0.01, "grey stays")
	end
	-- The same row holds a community again.
	usable = true
	local row = client:guildRows(box, "club", function(row) fill(row); row.Name:SetTextColor(1, 0.82, 0) end, 1)[1]
	equal(glyph(row):IsShown(), false)
	equal(row.Icon.alpha, 1); equal(row.GuildTabardBorder.alpha, 1)
	same("onNightVariant", T, row.Name, "name of a community")
	equal(row.Name.shadow[1], 0)
	noErrors(client)
end)

test("the portrait is round and lies where our other windows have it", function()
	local client = start()
	local w = client:guild("CHAT")
	local mask, portrait = w.PortraitOverlay.CircleMask, w.PortraitOverlay.Portrait
	near(mask:GetWidth(), 40, 0.01); near(mask:GetHeight(), 40, 0.01)
	near(mask:GetLeft() - w:GetLeft(), 8, 0.01); near(w:GetTop() - mask:GetTop(), 9, 0.01)
	equal(portrait:GetWidth() > mask:GetWidth(), true, "the edge of the picture is cut off")
end)

test("without a guild the page has a panel beside that of the list", function()
	local client = start()
	local w = client:guild("GUILD_FINDER")
	local function panel(frame) for _, part in ipairs(frame.children) do if part.kind == "Frame" and part ~= frame.NineSlice and part.children[1] and part.children[1].role == "nightRaised" then return part end end end
	local page, list = panel(w.GuildFinderFrame.DisabledFrame), panel(w.CommunitiesList)
	near(w:GetRight() - page:GetRight(), 8, 0.01); near(page:GetBottom() - w:GetBottom(), 8, 0.01)
	near(w:GetTop() - page:GetTop(), 56, 0.01)
	equal(list ~= nil, true)
	noErrors(client)
end)

test("the button to make the window small is only faint while the game has it off", function()
	local client, T = start()
	local w = client:guild("CHAT")
	local small = w.MaximizeMinimizeFrame.MinimizeButton
	equal(glyph(small).alpha, glyph(w.CloseButton).alpha)
	equal(glyph(small).role, glyph(w.CloseButton).role)
	small:SetEnabled(false)
	near(glyph(small).alpha, T.Controls.DisabledContent, 0.001)
end)

test("members and applicants keep the colors of classes, and columns made later are dressed", function()
	local client, T = start()
	local w = client:guild("ROSTER")
	local list = w.MemberList
	local row = client:guildRows(list.ScrollBox, "member", function(row) row.Zone:SetText(Fake.hide("Durotar")); row.Zone:SetTextColor(0.5, 0.5, 0.5) end)[1]
	near(row.NameFrame.Name.painted[1], 0.78, 0.01, "class")
	near(row.Zone.painted[1], 0.5, 0.01, "offline")
	same("onNight", T, row.Level, "level")
	equal(row:GetNormalTexture().alpha, 0)
	list.ColumnDisplay:LayoutColumns({ "Name", "Level", "Zone" })
	for _, head in ipairs(list.ColumnDisplay.made) do equal(head.Left.alpha, 0) end
	client:guild("GUILD_APPLICANT_LIST")
	local wants = client:guildRows(w.ApplicantList.ScrollBox, "applicant")[1]
	equal(wants.InviteButton.MiddleMiddle.alpha, 0)
	equal(glyph(wants.CancelInvitationButton).icon, "close")
	same("onNight", T, wants.InviteButton.Text, "invite")
	-- The guild is full.
	client:guildRows(w.ApplicantList.ScrollBox, "applicant", function(row) row.InviteButton:SetEnabled(false) end)
	same("nightFaint", T, wants.InviteButton.Text, "a full guild")
	noErrors(client)
end)

test("perks, rewards, information and news", function()
	local client, T = start()
	local w = client:guild("GUILD_BENEFITS")
	local page = w.GuildBenefitsFrame
	local perk = client:guildRows(page.Perks.ScrollBox, "perk")[1]
	equal(perk.Left.alpha, 0); equal(perk.Icon.alpha, 1)
	local reward = client:guildRows(page.Rewards.ScrollBox, "reward", function(row) row.Icon:SetVertexColor(1, 0, 0); row.Name:SetTextColor(0.5, 0.5, 0.5) end)[1]
	near(reward.Icon.painted[2], 0, 0.01, "what cannot be bought stays red")
	near(reward.Name.painted[1], 0.5, 0.01, "not earned")
	equal(reward.Lock.alpha, 1)
	same("nightFill", T, page.FactionFrame.Bar.Progress, "reputation")
	client:guild("GUILD_INFO")
	local news = client:guildRows(w.GuildDetailsFrame.News.ScrollBox, "news")[1]
	equal(news.header.alpha, 0); equal(news.icon.alpha, 1)
	equal(w.GuildDetailsFrame.Info.BG.alpha, 0)
	noErrors(client)
end)

test("invitations and the finder", function()
	local client, T = start()
	local w = client:guild("INVITATION")
	equal(w.InvitationFrame.paper.alpha, 0); equal(w.InvitationFrame.Icon.alpha, 1); equal(w.InvitationFrame.IconRing.alpha, 1)
	same("night", T, w.InvitationFrame.AcceptButton.words, "accept")
	client:guild("GUILD_FINDER")
	local page = w.GuildFinderFrame
	equal(page.GuildCards.Cards[1].CardBackground.alpha, 0)
	equal(page.GuildCards.Cards[1].GuildBannerEmblemLogo.alpha, 1)
	equal(page.OptionsList.ClubSizeDropdown.Background.alpha, 0)
	equal(page.InsetFrame.alpha, 1, "it holds a text")
	near(glyph(page.ClubFinderPendingTab).alpha, T.Controls.DisabledContent, 0.001)
	client.pending = true
	page:UpdatePendingTab()
	equal(glyph(page.ClubFinderPendingTab).alpha, 1)
	client:guildRows(w.CommunityFinderFrame.CommunityCards.ScrollBox, "community")
	noErrors(client)
end)

test("every dialog of the guild window is dressed", function()
	local client, T, env = start()
	local w = env.CommunitiesFrame
	equal(w.EditStreamDialog.BG.children[1].alpha, 0)
	equal(w.NotificationSettingsDialog.BG.alpha, 0)
	equal(w.NotificationSettingsDialog.Selector.NineSlice.alpha, 0)
	equal(w.GuildMemberDetailFrame.NoteBackground.NineSlice.alpha, 0)
	equal(w.GuildNameChangeFrame.paper.alpha, 0)
	same("night", T, env.CommunitiesSettingsDialog.Accept.words, "okay")
	local ticket = env.CommunitiesTicketManagerDialog
	equal(ticket.Background.alpha, 0); equal(ticket.Icon.alpha, 1)
	client:guildRows(ticket.InviteManager.ScrollBox, "ticket")
	for _, name in ipairs({ "CommunitiesGuildTextEditFrame", "CommunitiesGuildLogFrame" }) do
		equal(env[name].paper.alpha, 0)
		equal(glyph(env[name].cross).icon, "close")
		equal(glyph(env[name].close), nil, "the button with words keeps them")
	end
	equal(env.CommunitiesGuildNewsFiltersFrame.paper.alpha, 0)
	noErrors(client)
end)

test("a window without the finder is dressed as well", function()
	local client = start({ noFinder = true })
	local w = client:guild("ROSTER")
	equal(w.MemberList.InsetFrame.alpha, 0)
	noErrors(client)
end)

test("the guild window does not need the social one to be on", function()
	local client = start({ set = { ["friends.on"] = false } })
	equal(client:guild("CHAT").NineSlice.alpha, 0)
	noErrors(client)
end)

test("switched off, the guild window stays the game's", function()
	local client, _, env = start({ set = { ["guild.on"] = false } })
	local w = client:guild("CHAT")
	equal(w.NineSlice.alpha, 1); equal(w.ChatTab.Icon.alpha, 1)
	equal(w.ChatTab:GetLeft(), w:GetRight())
	equal(env.CommunitiesSettingsDialog.BG.children[1].alpha, 1)
	noErrors(client)
end)

test("nothing is written into the frames of the guild window", function()
	local own = {}
	for key in ("NormalFont HighlightFont DisabledFont height width l b r t version measuring font fontSize flags painted insets"):gmatch("%S+") do own[key] = true end
	local on, off = start().env.CommunitiesFrame, start({ set = { ["guild.on"] = false } }).env.CommunitiesFrame
	for _, key in ipairs({ "MemberList", "Chat", "ChatTab", "CommunitiesList", "GuildFinderFrame", "PortraitOverlay", "GuildDetailsFrame", "RecruitmentDialog" }) do
		for field in pairs(on[key]) do if not own[field] then equal(off[key][field] ~= nil, true, key .. "." .. tostring(field)) end end
	end
	for field in pairs(on) do if not own[field] then equal(off[field] ~= nil, true, tostring(field)) end end
end)

test("members and applicants have our class icons, and one the game hides keeps the game's", function()
	local client = start()
	local w = client:guild("ROSTER")
	local function ours(row, class)
		assert(row.Class.texture:find("Classes\\" .. class .. "-", 1, true), row.Class.texture)
		equal((row.Class:GetTexCoord()), 0)
		equal(select(2, row.Class:GetTexCoord()), 1, "the whole picture")
	end
	local row = client:guildRows(w.MemberList.ScrollBox, "member")[1]
	ours(row, "MAGE")
	-- Scrolled: the row is filled with someone else.
	row.info = { classID = 1 }
	row:RefreshExpandedColumns()
	ours(row, "WARRIOR")
	row.info = { classID = Fake.hide(8) }
	row:RefreshExpandedColumns()
	assert(row.Class.texture:find("UI-CharacterCreate-Classes", 1, true), row.Class.texture)
	equal(select(2, row.Class:GetTexCoord()), 0.25, "where the game says")
	client:guild("GUILD_APPLICANT_LIST")
	local wants = client:guildRows(w.ApplicantList.ScrollBox, "applicant")[1]
	ours(wants, "MAGE")
	wants:UpdateMemberInfo({ classID = 1 })
	ours(wants, "WARRIOR")
	noErrors(client)
end)
