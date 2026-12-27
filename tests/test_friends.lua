-- The game's social window and its dialogs in our look.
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

local function glyph(frame, icon)
	for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon and (not icon or part.icon == icon) then return part end end
end

local function same(role, T, part, what)
	local r, g, b = T.Theme.Color(role)
	near(part.painted[1], r, 0.01, what); near(part.painted[2], g, 0.01, what); near(part.painted[3], b, 0.01, what)
end

test("the social window gets our card, title, close button and top bar", function()
	local client, T, env = start()
	local w = client:social("Friends")
	noErrors(client)
	for _, art in ipairs({ w.NineSlice, w.Bg, w.TopTileStreaks, w.TopFade, w.BattleNetBar.Background, w.BattleNetBar.ControlsContainer.BattleNetBackground }) do equal(art.alpha, 0) end
	equal(w.TitleContainer.TitleText.fontSize, T.Character.TITLE)
	equal(glyph(w.CloseButton).icon, "close")
	equal(glyph(w.BattleNetBar.ControlsContainer.BattleNetMenuButton).icon, "menu")
	equal(w.FriendsList.ActionButton.Left.alpha, 0)
	equal(env.FriendsFrame, nil)
end)

test("the tabs become a rail with our icons, also after the game hands them out again", function()
	local client, T = start()
	local w = client:social("Friends")
	local icons = {}
	for tab in w.socialTabPool:EnumerateActive() do
		icons[tab.tabData.tabOrder] = glyph(tab).icon
		equal(tab.Icon.alpha, 0)
		equal(tab.TabGlow.alpha, 0)
	end
	equal(table.concat(icons, " "), "person handshake swords mail star groups")
	client.noRaid = true
	client:social("RecentAllies")
	for tab in w.socialTabPool:EnumerateActive() do
		local n = 0
		for _, part in ipairs(tab.children) do if part.icon then n = n + 1 end end
		equal(n, 1, "one icon")
		local raid = tab.tabData.tabOrder == 6
		near(glyph(tab).alpha, raid and T.Controls.DisabledContent or 1, 0.001)
	end
	noErrors(client)
end)

test("cards of every kind are dressed once and follow the game when filled again", function()
	local client, T, env = start()
	local w = client:social("Friends")
	local online = { "friend", fill = function(row) row.Background:SetAtlas("friends-card-default"); row.Class:SetTextColor(0.78, 0.61, 0.43); row.Name:SetText(Fake.hide("Secret")) end }
	local offline = { "friend", fill = function(row) row.Background:SetAtlas("friends-card-disabled") end }
	local rows = client:people(w.FriendsList.ScrollBox, { { "header" }, online, { "spacer" }, offline })
	noErrors(client)
	local header, first, last = rows[1], rows[2], rows[4]
	equal(first.Background.alpha, 0)
	near(first.Class.painted[1], 0.78, 0.01, "the class keeps its color")
	same("onNight", T, first.Name, "name")
	equal(first.FriendName.fontSize, 14)
	equal(first.Name.fontSize, 12)
	equal(first.PartyButton.ActionIcon.alpha, 0)
	equal(first.PartyButton:GetNormalTexture().alpha, 0)
	local function body(row) for _, part in ipairs(row.children) do if part.isFrame and part.kind == "Frame" and part ~= row.PresenceHolder then return part.children[1] end end end
	equal(body(first).alpha, 1)
	equal(body(last).alpha, 0.5)
	local parts = #first.children
	-- The same row holds someone who left, and the player chose larger texts.
	env.UserScaledFontBody:SetFont("Fonts\\FRIZQT__.TTF", 16)
	online.fill = offline.fill
	client:people(w.FriendsList.ScrollBox, { { "header" }, online, { "spacer" }, offline })
	equal(#first.children, parts)
	equal(body(first).alpha, 0.5)
	equal(first.Name.fontSize, 16)
	-- The heading.
	header:UpdateCollapsedState(true)
	equal(glyph(header).icon, "keyboard_arrow_down")
	header:UpdateCollapsedState(false)
	equal(glyph(header).icon, "keyboard_arrow_up")
	header:CheckHighlightTitle(false)
	same("onNightVariant", T, header.ButtonText, "heading")
	noErrors(client)
end)

test("the button to invite has our sign, faint when it cannot be used", function()
	local client, T = start()
	local w = client:social("Friends")
	local button = client:people(w.FriendsList.ScrollBox, { { "friend" } })[1].PartyButton
	equal(glyph(button).icon, "add")
	equal(glyph(button).alpha, 1)
	button:SetEnabled(false)
	button:RefreshIcon()
	near(glyph(button).alpha, T.Controls.DisabledContent, 0.001)
	button:SetEnabled(true)
	button:RefreshIcon(true)
	equal(glyph(button).icon, "group")
	equal(glyph(button).alpha, 1)
	noErrors(client)
end)

test("the dot for online lies inside the card, before the name, also when it is filled again", function()
	local client = start()
	local w = client:social("Friends")
	local cards = { { "friend", fill = function(row) row:LayoutScaledPresenceHolderAnchors() end } }
	for _ = 1, 3 do
		local row = client:people(w.FriendsList.ScrollBox, cards)[1]
		local dot = row.PresenceHolder.PresenceIcon
		equal(dot:GetLeft() >= row:GetLeft(), true)
		equal(dot:GetTop() <= row:GetTop(), true)
		equal((dot:GetLeft() + dot:GetRight()) / 2 < row.FriendName:GetLeft(), true)
		near(row.FriendName:GetLeft() - row:GetLeft(), 22.5, 0.1)
	end
	noErrors(client)
end)

test("the rows above the cards share their height and their ends", function()
	local client = start()
	local w = client:social("Friends")
	local page, controls = w.FriendsList, w.BattleNetBar.ControlsContainer
	local filter, search = page.FilterBar.SearchFilterDropdown, page.FilterBar.SearchBar
	near(search:GetHeight(), filter:GetHeight(), 0.01)
	near(search:GetTop(), filter:GetTop(), 0.01)
	near(search:GetLeft() - page.FilterBar:GetLeft(), 15, 0.01)
	near(controls.OnlineStatusDropdown:GetHeight(), controls.BattleNetMenuButton:GetHeight(), 0.01)
	equal(controls.OnlineStatusDropdown:GetBottom() >= search:GetTop(), true, "the rows do not touch")
	controls:LayoutPersonalBattleTagDisplayText()
	near(controls.PersonalBattleTagDisplay.DisplayText:GetLeft() - controls.PersonalBattleTagDisplay:GetLeft(), 12, 0.01)
	noErrors(client)
end)

test("texts lose the shadow of the game's fonts", function()
	local client = start()
	local w = client:social("Friends")
	local row = client:people(w.FriendsList.ScrollBox, { { "friend" } })[1]
	for _, text in ipairs({ w.TitleContainer.TitleText, row.FriendName, row.Location, w.FriendsList.FilterBar.SearchFilterDropdown.Text,
		w.FriendsList.FilterBar.SearchBar.Instructions, w.RaidFrame.RaidDescription }) do equal(text.shadow[1], 0); equal(text.shadow[2], 0) end
end)

test("allies, requests, groups to join and recruits", function()
	local client, T = start()
	local w = client:social("RecentAllies")
	client:people(w.RecentAlliesList.ScrollBox, { { "ally" } })
	local request = client:people(w.FriendRequestsList.ScrollBox, { { "request" } })[1]
	local queue = client:people(w.QuickJoinFrame.ScrollBox, { { "queue" } })[1]
	client:people(w.RecruitAFriendFrame.ScrollBox, { { "recruit" } })
	noErrors(client)
	same("night", T, request.AcceptButton.Text, "accept")
	equal(glyph(request.DeclineButton).icon, "close")
	-- The game adds a text to a card later.
	queue.Members[2] = client.parts.words(queue, "Two")
	client:people(w.QuickJoinFrame.ScrollBox, { { "queue" } })
	equal(queue.Members[2].font, queue.Members[1].font)
	equal(queue.Highlight.alpha, 0.08)
	queue:SetSelected(true); equal(queue.Highlight.alpha, 0)
	queue:SetSelected(false); equal(queue.Highlight.alpha, 0.08, "the game's light is stronger")
	local warning = w.FriendRequestsList.RealIDWarning
	equal(warning.black.alpha, 0)
	equal(warning.PlayerIcon.alpha, 1)
	noErrors(client)
end)

test("the raid page is dressed while it fills in combat", function()
	local client = start()
	local w = client:social("RaidList")
	client.combat = true
	local raid = client:raid(5)
	noErrors(client)
	equal(#raid.players, 5)
	for key, role in pairs({ TankFrame = "TANK", HealerFrame = "HEALER", DamagerFrame = "DAMAGER" }) do
		assert(tostring(raid[key].Icon.texture):find("Roles\\" .. role, 1, true), key)
	end
	for _, button in ipairs(raid.players) do
		equal(button.Background.alpha, 0)
		near(button.CharacterName.painted[1], 0.78, 0.01, "class color")
		for _, part in ipairs(button.children) do equal(part.isFrame, false, "no frame of ours in a protected button") end
	end
	local parts = #raid.players[1].children
	client:raid(5)
	equal(#raid.players[1].children, parts)
	equal(w:IsShown(), true)
end)

test("the windows beside it and the dialogs", function()
	local client, T, env = start()
	local w = client:social("Friends")
	equal(w.IgnoreListFrame.NineSlice.alpha, 0)
	client:people(w.IgnoreListFrame.ScrollBox, { { "line" } })
	client:people(env.FriendsFriendsFrame.ScrollBox, { { "line" } })
	for _, d in ipairs({ w.RaidInfoFrame, w.BattleNetBroadcastFrame, w.BattleNetUnavailableNoticeFrame, env.AddFriendFrame, env.BattleNetInviteFrame, env.FriendsFriendsFrame }) do
		equal(d.Border.children[1].alpha, 0)
		-- They are as large as their children, so the card hangs on the border.
		equal(#d.Border.children > 1, true)
	end
	local entry = env.AddFriendFrame.EntryFrame
	local box = entry.EditBoxContainer
	equal(box.NameEditBox.Left.alpha, 0)
	same("night", T, box.AcceptButton.words, "the main button")
	same("onNight", T, box.CancelButton.words, "the other button")
	same("night", T, env.AddFriendFrame.InfoFrame.OkayButton.words, "okay")
	equal(box.CancelButton:GetNormalTexture().alpha, 0)
	near(entry.ErrorMessage.painted[2], 0.1, 0.01, "an error stays red")
	equal(glyph(env.AddFriendEntryFrameInfoButton).icon, "info")
	noErrors(client)
end)

test("a page the game does not make leaves the others alone", function()
	local client = start({ noRecruits = true })
	local w = client:social("Friends")
	noErrors(client)
	equal(w.RaidFrame.RaidInfoButton.Left.alpha, 0)
	client = start({ noSocial = true })
	noErrors(client)
	equal(client.env.AddFriendFrame.Border.children[1].alpha, 0)
end)

test("switched off, the social window stays the game's", function()
	local client, _, env = start({ set = { ["friends.on"] = false } })
	local w = client:social("Friends")
	equal(w.NineSlice.alpha, 1)
	equal(w.CloseButton:GetNormalTexture().alpha, 1)
	equal(env.AddFriendFrame.Border.children[1].alpha, 1)
	noErrors(client)
end)

test("nothing is written into the game's frames", function()
	-- What the stand-in keeps on a widget for itself.
	local own = {}
	for key in ("NormalFont HighlightFont DisabledFont height width l b r t version measuring font fontSize flags painted insets"):gmatch("%S+") do own[key] = true end
	local on, off = start(), start({ set = { ["friends.on"] = false } })
	for _, name in ipairs({ "SocialUIFrame", "AddFriendFrame" }) do
		for _, key in ipairs({ "", "FriendsList", "RaidFrame", "CloseButton", "BattleNetBar", "EntryFrame" }) do
			local a, b = on.env[name], off.env[name]
			if key ~= "" then a, b = a[key], b[key] end
			if a then
				for field in pairs(a) do if not own[field] then equal(b[field] ~= nil, true, name .. "." .. key .. "." .. tostring(field)) end end
			end
		end
	end
end)
