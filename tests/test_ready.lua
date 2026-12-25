-- The game's windows that ask you to come along, in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	if options.early then options.early(client.env) end
	client.coldFonts = options.cold
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local MATCH = { "Warsong Gulch", game = "Capture the Flag", role = "HEALER" }

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end

local function role(T, part, name, label)
	local r, g, b = T.Theme.Color(name)
	near(part.painted[1], r, 0.01, label); near(part.painted[2], g, 0.01, label); near(part.painted[3], b, 0.01, label)
end

local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end

local function cardOf(window)
	for _, part in ipairs(window.children) do if part.shadow and part.shape then return part end end
end

local function inside(window, part, label)
	local l, b, r, t = window:rect()
	local pl, pb, pr, pt = part:rect()
	assert(pl >= l + 15.99 and pr <= r - 15.99 and pb >= b + 15.99 and pt <= t - 9.99, label .. " stands outside the card")
end

-- From the top down, each below the one before.
local function below(parts)
	for i = 2, #parts do
		assert(parts[i]:GetTop() <= parts[i - 1]:GetBottom() + 0.01, "part " .. i .. " covers the one above")
	end
end

test("the ready window of a battleground is our card", function()
	local client, T, env = start()
	for _ = 1, 2 do
		local w = client:battleground(MATCH)
		local info = w.instanceInfo
		equal(cardOf(w).shape.radius, 28)
		for _, art in ipairs({ w.background, w.bottomArt, info.underline }) do equal(art.alpha, 0) end
		for _, art in ipairs({ w.Border:GetRegions() }) do equal(art.alpha, 0) end
		role(T, w.label, "onNight"); role(T, info.name, "onNight"); role(T, info.statusText, "onNightVariant")
		role(T, w.roleDescription, "onNightVariant"); role(T, w.roleLabel, "onNight")
		assert(w.roleIcon.texture.texture:find("HEALER"), "our picture of the role, each time")
		assert(shape(w.enterButton, "nightPrimary"), "filled")
		assert(shape(w.leaveButton, "nightRaised"), "as in the ready check")
		near(w.leaveButton:GetLeft() - w.enterButton:GetRight(), 8, 0.01)
		near(w.enterButton:GetLeft() - w:GetLeft(), w:GetRight() - w.leaveButton:GetRight(), 0.01, "as far from both sides")
		for name, part in pairs({ label = w.label, map = info.name, game = info.statusText, icon = w.roleIcon, role = w.roleLabel, enter = w.enterButton, leave = w.leaveButton }) do inside(w, part, name) end
		below({ w.label, info.name, info.statusText, w.roleIcon, w.enterButton })
		assert(w.roleLabel:GetLeft() > w.roleIcon:GetRight())
		assert(w.closeButton:GetLeft() >= w.label:GetRight(), "the title leaves room for closing")
		w:Hide()
	end
	noErrors(client)
end)

test("without a way to leave, the button to enter stands in the corner of our card", function()
	local client = start()
	for _, match in ipairs({ { "Warsong Gulch", rated = true }, { "", kind = "ARENA" } }) do
		local w = client:battleground(match)
		equal(w.leaveButton:IsShown(), false)
		near(w:GetRight() - w.enterButton:GetRight(), w.enterButton:GetBottom() - w:GetBottom(), 0.01)
		inside(w, w.enterButton, "enter")
		below({ w.label, w.enterButton })
	end
	noErrors(client)
end)

-- BATTLEGROUND_IS_READY, RATED_BATTLEGROUND_IS_READY, ARENA_IS_READY and GUILD_INVITATION of the game.
local TITLES = {
	enUS = { "Your Battleground is ready!", "Your Rated Battleground is ready!", "Your Arena is ready!", "invites you to join the guild:" },
	deDE = { "Euer Schlachtfeld ist bereit!", "Euer gewertetes Schlachtfeld ist bereit!", "Eure Arena ist bereit!", "lädt Euch in die Gilde ein:" },
	frFR = { "Champ de bataille prêt", "Votre champ de bataille coté est prêt !", "Votre arène est prête !", "vous invite à rejoindre la guilde :" },
	ruRU = { "Вы можете войти на поле боя!", "Вы можете войти на рейтинговое поле боя!", "Вы можете начать бой на арене!", "приглашает вас вступить в гильдию:" },
}

test("the ready window is as high as what is in it, in every language", function()
	local client = start()
	local before
	for _, name in ipairs({ "enUS", "deDE", "frFR", "ruRU" }) do
		local says = TITLES[name]
		for i, match in ipairs({ MATCH, { "Warsong Gulch", game = "Capture the Flag", rated = true }, { "", kind = "ARENA" },
			{ "The Battle for the Long and Winding Valley of Frozen Winter Winds", game = "Capture the Flag", role = "TANK" } }) do
			match.says = says[i == 4 and 1 or i]
			local w = client:battleground(match)
			local last = w.roleIcon:IsShown() and w.roleIcon or w.instanceInfo:IsShown() and w.instanceInfo.statusText or w.label
			below({ w.label, w.enterButton }); below({ last, w.enterButton })
			near(last:GetBottom() - w.enterButton:GetTop(), 24, 0.51, name .. " " .. i)
			near(w.enterButton:GetBottom() - w:GetBottom(), 24, 0.01)
			if i == 1 then before = w:GetHeight() elseif i == 4 then assert(w:GetHeight() > before, "a long name takes a second line") end
			w:Hide()
		end
	end
	noErrors(client)
end)

test("before the fonts are read the ready window leaves a line for every text", function()
	local client = start()
	local w = client:battleground(MATCH)
	local high = w:GetHeight()
	for _, text in ipairs({ w.label, w.instanceInfo.name, w.instanceInfo.statusText }) do text.GetStringHeight = function() return 0 end end
	w = client:battleground(MATCH)
	near(w:GetHeight(), high, 8, "without the air between lines")
	noErrors(client)
end)

test("an invitation to a guild without points and warning is as high as its words", function()
	local client, _, env = start()
	for _, name in ipairs({ "enUS", "deDE", "frFR", "ruRU" }) do
		local w = client:guildInvite({ "Seriane Vale", "The Lamplighters", says = TITLES[name][4] })
		local cloth, guild, join = env.GuildInviteFrameTabardBackground, env.GuildInviteFrameGuildName, env.GuildInviteFrameJoinButton
		near(math.min(cloth:GetBottom(), guild:GetBottom()) - join:GetTop(), 24, 0.51, name)
		if name == "enUS" then near(w:GetHeight(), 156, 0.01) end
		w:Hide()
	end
	near(client:guildInvite({ "Seriane Vale", "The Lamplighters", points = 40 }):GetHeight(), 188, 0.01, "the points need the game's height"); env.GuildInviteFrame:Hide()
	near(client:guildInvite({ "Seriane Vale", "The Lamplighters", old = "Dawnwatch" }):GetHeight(), 220, 0.01, "so does the warning")
	noErrors(client)
end)

-- ENTER_LFG, LEAVE_QUEUE, GUILD_INVITE_JOIN, GUILD_INVITE_DECLINE, ACCEPT, DECLINE, READY and NOT_READY of the game.
local SAYS = {
	deDE = { "Betreten", "Abbrechen", "Beitritt", "Ablehnen", "Annehmen", "Ablehnen", "Bereit", "Nicht bereit" },
	enUS = { "Enter", "Leave Queue", "Join Guild", "Decline Invitation", "Accept", "Decline", "Ready", "Not Ready" },
	esES = { "Entrar", "Abandonar cola", "Unirse", "Rechazar invitación", "Aceptar", "Rechazar", "Listo", "No estoy listo" },
	frFR = { "Entrée", "Quitter la file", "Rejoindre", "Refuser l'invitation", "Accepter", "Refuser", "Prêt", "Pas prêt" },
	koKR = { "입장", "대기 취소", "길드 가입", "길드 초대 거절", "수락", "거절", "준비", "준비되지 않음" },
	ptBR = { "Entrar", "Sair da fila", "Aceitar", "Recusar", "Aceitar", "Recusar", "Pronto", "Ainda não." },
	ruRU = { "Войти", "Выйти из очереди", "Вступить", "Отказаться", "Принять", "Отказаться", "Готов", "Не готов" },
	zhCN = { "进入", "离开队列", "加入公会", "拒绝邀请", "接受", "拒绝", "就绪", "未准备就绪" },
	zhTW = { "進入", "離開佇列", "加入公會", "拒絕邀請", "接受", "拒絕", "準備完成", "還沒準備好" },
}
local BUTTONS = { "PVPReadyDialogEnterBattleButton", "PVPReadyDialogLeaveQueueButton", "GuildInviteFrameJoinButton", "GuildInviteFrameDeclineButton", "PVPFramePopupAcceptButton", "PVPFramePopupDeclineButton", "ReadyCheckFrameYesButton", "ReadyCheckFrameNoButton" }

-- sign: what the controller's sign takes of the button, with the air beside it. air: what is left at both ends.
local function everyWord(sign, air, cold)
	for name, says in pairs(SAYS) do
		local client = start({ gamepad = sign > 0, early = function(env) for i, key in ipairs(BUTTONS) do env[key]:SetText(says[i]) end end, cold = cold })
		client.coldFonts = false
		client:readyCheck("Seriane Vale"); client:battleground(MATCH); client:guildInvite({ "Seriane Vale", "The Lamplighters" })
		for i, key in ipairs(BUTTONS) do
			local b = client.env[key]
			-- The war game has no signs.
			local room = b:GetWidth() - b.words:GetStringWidth() - (key:find("PVPFrame") and 0 or sign)
			assert(room >= 2 * air, ("%s, %s: %.1f of air"):format(name, says[i], room / 2))
		end
	end
end

test("the buttons hold the game's words in every language", function() everyWord(0, 8) end)
test("the buttons hold them beside the signs of the controller too", function() everyWord(20, 5) end)
-- The first login after a start of the game knows no widths of words yet.
test("they do so when the fonts were not read yet at login", function() everyWord(20, 5, true) end)

test("with the controller both answers show our sign, and holding fills its ring", function()
	local client, T = start({ gamepad = true, set = { ["pad.on"] = true } })
	local w = client:battleground(MATCH)
	local signs = {}
	for _, b in ipairs({ w.enterButton, w.leaveButton }) do
		signs[b] = T.Hints.Sign(client.signs[b])
		equal(signs[b]:IsVisible(), false, "without the focus")
	end
	w:FocusGamepad()
	for b, sign in pairs(signs) do
		equal(sign:IsVisible(), true); equal(#client:hintArt(client.signs[b]), 0)
		assert(client.signs[b]:GetRight() <= b.words:GetLeft() - 2.99, "beside the words")
	end
	local fill = signs[w.enterButton].sign.hold.fill
	w:Press(w.enterButton, true); client:update(0.25); near(client:swept(fill), 0.5, 0.001)
	near(fill.swipeColor[1], (T.Theme.Color("night")), 0.01, "it shows on the filled button")
	w:Press(w.leaveButton, true)
	near(signs[w.leaveButton].sign.hold.fill.swipeColor[1], (T.Theme.Color("nightPrimary")), 0.01)
	w:Press(w.leaveButton, false)
	w:Press(w.enterButton, false); equal(client:swept(fill), nil); equal(client.ported, nil, "let go too early")
	w:Press(w.enterButton, true); client:update(0.51); equal(client.ported[2], true); equal(w:IsShown(), false)
	noErrors(client)
end)

test("entering is the player's own click on the game's button, in combat too", function()
	local client = start()
	client.combat = true
	local count = #client.widgets
	local w = client:battleground(MATCH)
	equal(#client.widgets, count, "nothing new in a fight")
	client:click(w.leaveButton)
	equal(client.ported[2], false)
	client:battleground(MATCH)
	client:click(w.enterButton)
	equal(client.ported[2], true)
	equal(w:IsShown(), false)
	noErrors(client)
end)

test("with the controller the windows have our ring in place of the game's", function()
	local client, T = start({ gamepad = true })
	for name, w in pairs({ battleground = client:battleground(MATCH), guild = client:guildInvite({ "Seriane Vale", "The Lamplighters" }) }) do
		local glow, card, ring = w.FrameGlow, cardOf(w), nil
		glow:Show()
		equal(glow.GlowTexture.alpha, 0, name)
		for _, layer in ipairs(glow.children) do
			for _, part in ipairs(layer.children or {}) do
				if part.texture and part.texture:find("Ring") then ring = part end
			end
		end
		equal(ring:IsVisible(), true, name)
		for i, side in ipairs({ ring:rect() }) do near(side, (select(i, card:rect())), 0.01, name .. ", side " .. i) end
		role(T, ring, "nightPrimary", name)
		glow:Hide()
		equal(ring:IsVisible(), false, name)
	end
	-- The game puts its own button away then.
	equal(client.env.PVPReadyDialog.closeButton:IsShown(), false)
	noErrors(client)
end)

test("a challenge to a war game keeps the colors of its names", function()
	local client, T, env = start()
	local w = client:challenge("Torvald Marr", "Warsong Gulch", 27)
	assert(w.title.text:find("|cffffd200", 1, true))
	role(T, w.title, "onNight"); role(T, w.timer, "onNightVariant")
	equal(w.ringIcon.alpha, 1)
	assert(w.title:GetLeft() > w.ringIcon:GetRight() and w.title:GetRight() <= w.minimizeButton:GetLeft())
	below({ w.title, w.timer, env.PVPFramePopupAcceptButton })
	near(env.PVPFramePopupDeclineButton:GetLeft() - env.PVPFramePopupAcceptButton:GetRight(), 8, 0.01)
	inside(w, w.timer, "timer")
	near(env.PVPFramePopupAcceptButton:GetWidth(), env.PVPFramePopupDeclineButton:GetWidth(), 0.01)
	-- Neither answer looks like the better one.
	assert(shape(env.PVPFramePopupAcceptButton, "nightRaised") and shape(env.PVPFramePopupDeclineButton, "nightRaised"))
	noErrors(client)
end)

test("who is ready has our pictures of the roles, also those the game makes in a fight", function()
	local client, T, env = start()
	client.combat = true
	for _ = 1, 2 do
		local w, made = client:gather({ { "TANK", 1, 1 }, { "HEALER", 1, 3, 1 }, { "DAMAGER", 4, 6 } })
		for i, name in ipairs({ "TANK", "HEALER", "DAMAGER" }) do
			assert(made[i].Texture.texture:find(name), name)
			role(T, made[i].Count, "onNight")
		end
		equal(made[2].StatusIcon.atlas, "UI-LFG-DeclineMark", "the game's sign stays")
		local card = cardOf(env.ReadyStatus)
		near(card:GetBottom(), env.ReadyStatus:GetBottom(), 0.01, "no larger than what the game shows")
		assert(made[1]:GetFrameLevel() > card:GetFrameLevel())
		assert(made[1].Count:GetBottom() >= card:GetBottom() + 8)
		assert(made[1]:GetTop() <= env.ReadyStatus.ReadyCheck:GetBottom())
		equal(w:IsShown(), true)
	end
	local w = client:gather(7, 10)
	role(T, w.RolelessButton.Count, "onNight")
	noErrors(client)
end)

test("an invitation to a guild shows its tabard beside the words", function()
	local client, T, env = start()
	for _, data in ipairs({ { "Seriane Vale", "The Lamplighters" }, { "Seriane Vale", "The Lamplighters", old = "Dawnwatch", points = 40 } }) do
		local w = client:guildInvite(data)
		local cloth, name = env.GuildInviteFrameTabardBackground, env.GuildInviteFrameGuildName
		for _, part in ipairs({ "TabardBackground", "TabardEmblem", "TabardBorder" }) do equal(env["GuildInviteFrame" .. part].alpha, 1, part) end
		equal(env.GuildInviteFrameTabardRing.alpha, 0); equal(env.GuildInviteFrameBackground.alpha, 0)
		role(T, env.GuildInviteFrameInviterName, "onNight"); role(T, env.GuildInviteFrameInviteText, "onNightVariant"); role(T, name, "onNight")
		below({ env.GuildInviteFrameInviterName, env.GuildInviteFrameInviteText, name })
		assert(name:GetLeft() > cloth:GetRight())
		inside(w, cloth, "tabard"); inside(w, name, "name")
		if data.old then
			below({ cloth, env.GuildInviteFrameWarningText, env.GuildInviteFrameJoinButton })
			below({ cloth, w.Points.Icon }); below({ name, w.Points.Icon })
			assert(w.Points.Text:GetLeft() > w.Points.Title:GetRight() and w.Points.Icon:GetLeft() > w.Points.Text:GetRight())
			inside(w, w.Points.Title, "points")
			below({ w.Points.Icon, env.GuildInviteFrameWarningText })
		end
		near(env.GuildInviteFrameDeclineButton:GetLeft() - env.GuildInviteFrameJoinButton:GetRight(), 8, 0.01)
	end
	noErrors(client)
end)

test("switched off, these windows stay as they are", function()
	local client, _, env = start({ set = { ["dialogs.on"] = false } })
	local w = client:battleground(MATCH)
	client:challenge("Torvald Marr", "Warsong Gulch", 27); client:gather({ { "TANK", 1, 1 } }); client:guildInvite({ "Seriane Vale", "The Lamplighters" })
	equal(w.background.alpha, 1); equal(cardOf(w), nil)
	equal(w.roleIcon.texture.atlas, "UI-LFG-RoleIcon-Healer")
	equal(env.PVPReadyDialogEnterBattleButton.Left.alpha, 1)
	equal(env.GuildInviteFrameBackground.alpha, 1)
	noErrors(client)
end)
