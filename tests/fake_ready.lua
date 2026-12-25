-- The game's windows that ask you to come along, built like their XML and filled like their Lua: PVPReadyDialog and PVPFramePopup
-- (Blizzard_LFGUtil/Mainline/PVPHelper), PVPReadyPopup (PvpPopup beside it) and GuildInviteFrame (Blizzard_FrameXML).
-- client:battleground({ map, game = "Capture the Flag", kind = "BATTLEGROUND", rated = true, role = "HEALER", says = "the title in another language" }) opens the first, client:challenge(name, map, seconds) the second,
-- client:gather({ { "TANK", accepted, wanted, declined } }) the third, or gather(accepted, wanted) without roles. client:guildInvite({ name, guild, points = 40, old = "The old guild" }) opens the last.
-- client.ported is what AcceptBattlefieldPort was told. The game allows it only in a click on its own button.
return function(_, client, env, options)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local pad, before = options.gamepad, #client.widgets
	local ATLAS = { TANK = "UI-LFG-RoleIcon-Tank", HEALER = "UI-LFG-RoleIcon-Healer", DAMAGER = "UI-LFG-RoleIcon-DPS", NONE = "UI-LFG-RoleIcon-Generic" }
	local ROLES = { TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage", NONE = "None" }
	local function border(w)
		w.Border = child(w); w.Border:SetAllPoints(w); w.Border:SetFrameLevel(w:GetFrameLevel())
		for _ = 1, 9 do pic(w.Border, "DiamondMetal") end
	end
	local function dialog(name, width, height)
		local w = at(child(env.UIParent, "Frame", name, width, height), "TOP", 0, -135)
		w:SetFrameStrata("DIALOG"); w:SetFrameLevel(20); w:Hide()
		return w
	end
	local function closer(w, size)
		local b = client.windowButton(w, nil, size, size); b:SetText("")
		b:SetFrameLevel(510)
		b.Disable = function(self) self:SetEnabled(false) end
		return b
	end
	-- An addon that runs the click itself is no click of the player.
	local clicked = false
	local function press(b, fn) b:SetScript("OnClick", function(self) clicked = true; fn(self); clicked = false end) end
	local function port(index, accept) assert(clicked, "ADDON_ACTION_FORBIDDEN: AcceptBattlefieldPort"); client.ported = { index, accept }; return true end

	-- ------------------------------------------------------ the battleground is ready
	local w = dialog("PVPReadyDialog", 306, 210)
	w.background = at(pic(w, "UI-LFG-BACKGROUND-RANDOMDUNGEON", "BACKGROUND", 294, 118), "TOP", 0, -11)
	w.label = at(words(w, "", B.WHITE), "TOP", 0, -15); w.label:SetWidth(200); w.label:SetJustifyH("CENTER")
	w.bottomArt = at(pic(w, "UI-LFG-DividerLine", "OVERLAY", 287, 4), "TOP", w.background, "BOTTOM", 0, 1)
	w.roleDescription = at(words(w, "Your Role", B.WHITE, 9), "BOTTOMRIGHT", w, "BOTTOMLEFT", 108, 93)
	w.roleLabel = at(words(w, "", B.GOLD, 16), "TOPRIGHT", w.roleDescription, "BOTTOMRIGHT", 0, 0)
	border(w)
	w.closeButton = at(closer(w, 20), "TOPRIGHT", -1, -1)
	w.enterButton = B.button(w, "PVPReadyDialogEnterBattleButton", "Enter", 115)
	w.leaveButton = at(B.button(w, "PVPReadyDialogLeaveQueueButton", "Leave Queue", 115), "BOTTOMLEFT", w, "BOTTOM", 7, 25)
	w.roleIcon = at(child(w, nil, nil, 67, 67), "BOTTOM", -1, 54)
	w.roleIcon.texture = pic(w.roleIcon, "Generic")
	w.instanceInfo = at(child(w, nil, nil, 170, 50), "TOP", 0, -30)
	w.instanceInfo.underline = at(pic(w.instanceInfo, "UI-LFG-SEPARATOR", "BACKGROUND", 170, 40), "TOP")
	w.instanceInfo.name = at(words(w.instanceInfo, "", B.GOLD, 16), "BOTTOM", w.instanceInfo.underline, "TOP", 0, -30); w.instanceInfo.name:SetWidth(280)
	w.instanceInfo.statusText = at(words(w.instanceInfo, "", B.GOLD), "BOTTOM")
	client.focusGlow(w)
	press(w.closeButton, function() w:Hide() end)
	press(w.enterButton, function() if port(w.activeIndex, true) then w:Hide() end end)
	press(w.leaveButton, function() if port(w.activeIndex, false) then w:Hide() end end)
	w.activeIndex = 0
	-- PVPHelper.lua:355-448, in the same order.
	env.PVPReadyDialog_Display = function(self, index, name, rated, kind, game, role)
		w.activeIndex = index
		local high, needs = 150, kind == "BATTLEGROUND" and not rated
		if needs then
			high = high + 20
			self.roleIcon.texture:SetAtlas(ATLAS[role]); self.roleLabel:SetText(ROLES[role])
		end
		self.roleDescription:SetShown(needs); self.roleLabel:SetShown(needs); self.roleIcon:SetShown(needs)
		local arena = kind == "ARENA" or kind == "ARENASKIRMISH"
		self.leaveButton:SetShown(needs or kind == "WARGAME")
		self.background:SetTexCoord(0, 1, 0, 0.8); self.background:SetTexture("PvpBg-" .. kind)
		self.label:SetText(client.readySays or arena and "Your Arena is ready!" or rated and "Your Rated Battleground is ready!" or "Your Battleground is ready!")
		self.enterButton:ClearAllPoints()
		if self.leaveButton:IsShown() then self.enterButton:SetPoint("BOTTOMRIGHT", self, "BOTTOM", -7, 25) else self.enterButton:SetPoint("BOTTOM", self, "BOTTOM", 0, 25) end
		self.instanceInfo:SetShown(not arena)
		if not arena then high = high + 40 end
		self.instanceInfo.name:SetText(name); self.instanceInfo.statusText:SetText(game)
		self:SetHeight(high)
		self:Show()
	end
	-- SetupGamepad (PVPHelper.lua:510-575). The dialog takes the focus only when the player gives it (skipGamepadAutoFocus).
	-- w:Press(button, true) presses the key of a button on the controller, w:Press(button, false) lets go.
	local timers, icons = {}, {}
	local function signs(on) for _, icon in pairs(icons) do env.GamepadMode.SetGamepadIconShown(icon, on) end end
	function client:readySigns()
		if not pad or icons[w.enterButton] then return end
		icons[w.enterButton] = env.GamepadMode.AddGamepadIconToButton(w.enterButton, "PAD1", { isHoldAction = true })
		icons[w.leaveButton] = env.GamepadMode.AddGamepadIconToButton(w.leaveButton, "PAD2", { isHoldAction = true })
		signs(false)
		w.closeButton:Hide()
	end
	client.signs = icons
	function w:FocusGamepad() signs(true) end
	function w:UnfocusGamepad() signs(false) end
	function w:Press(button, down)
		if not button:IsShown() then return end
		if down then
			icons[button]:BeginHold(0.5)
			timers[button] = env.C_Timer.NewTimer(0.5, function() client:click(button); timers[button] = nil end)
		elseif timers[button] then
			timers[button]:Cancel(); timers[button] = nil
			icons[button]:EndHold()
		end
	end
	function client:battleground(match)
		self:readySigns()
		client.readySays = match.says
		env.PVPReadyDialog_Display(w, 1, match[1], match.rated or false, match.kind or "BATTLEGROUND", match.game or "", match.role or "NONE")
		return w
	end

	-- ------------------------------------------------------------------ war game
	local war = dialog("PVPFramePopup", 306, 193)
	at(pic(war, "PVP-Conquest-Misc", "BORDER", 293, 128), "TOP", 0, -11)
	war.ringIcon = at(pic(war, nil, "ARTWORK", 60, 60), "BOTTOM", -4, 61)
	at(pic(war, "PVP-Conquest-Misc", "OVERLAY", 70, 71), "CENTER", war.ringIcon, "CENTER")
	war.title = at(words(war, "", B.WHITE), "TOP", 0, -24); war.title:SetSize(240, 48); war.title:SetJustifyH("CENTER")
	war.timer = at(words(war, "", B.WHITE, 9), "RIGHT", -40, 0)
	border(war)
	war.minimizeButton = at(closer(war, 32), "TOPRIGHT", -4, -6)
	at(B.button(war, "PVPFramePopupAcceptButton", "Accept", 115), "BOTTOMRIGHT", war, "BOTTOM", -7, 25)
	at(B.button(war, "PVPFramePopupDeclineButton", "Decline", 115), "BOTTOMLEFT", war, "BOTTOM", 7, 25)
	function client:challenge(name, map, seconds)
		war.title:SetText("|cffffd200" .. name .. "|r has challenged your group to a War Game in |cffffd200" .. map .. "|r!")
		war.timer:SetText(seconds .. " Sec")
		war.minimizeButton:Disable()
		war.ringIcon:SetTexture("Interface\\BattlefieldFrame\\UI-Battlefield-Icon")
		war:Show()
		return war
	end

	-- ------------------------------------------------------- who is ready already
	local group = dialog("PVPReadyPopup", 306, 223)
	local status = at(child(group, "Frame", "ReadyStatus", 306, 130), "TOP")
	status.ReadyCheck = at(words(status, "Ready Check", B.WHITE), "TOP", 0, -15)
	border(status)
	status.CloseButton = at(closer(status, 20), "TOPRIGHT", -1, -1)
	local function counted(parent)
		local b = child(parent, nil, nil, 55, 55); b:SetFrameStrata("DIALOG"); b:Hide()
		b.Texture = pic(b, ATLAS.NONE)
		b.StatusIcon = at(pic(b, "UI-LFG-DeclineMark", "OVERLAY", 32, 32), "BOTTOMLEFT", 4, -3)
		b.Count = at(words(b, "", B.WHITE), "TOP", b, "BOTTOM", 0, -2)
		return b
	end
	env.PvpRoleButtonWithCountMixin = {}
	function env.PvpRoleButtonWithCountMixin:Setup(info)
		self.Texture:SetAtlas(ATLAS[info[1]]); self.Count:SetText(info[2] .. "/" .. info[3])
		self:SetFrameLevel(self:GetParent():GetFrameLevel() + 1)
		self.StatusIcon:SetAtlas((info[4] or 0) > 0 and "UI-LFG-DeclineMark" or info[2] == info[3] and "UI-LFG-ReadyMark" or "UI-LFG-PendingMark")
		self:Show()
	end
	local alone = at(counted(group), "CENTER", 0, 40); group.RolelessButton = alone
	-- The pool makes a button when it is first needed, and that takes over the mixin as it is then.
	local made = {}
	function client:gather(roles, wanted)
		for _, b in ipairs(made) do b:Hide(); b:ClearAllPoints() end
		alone:Hide()
		if type(roles) == "number" then
			alone.Count:SetText(roles .. "/" .. wanted); alone.StatusIcon:Hide(); alone:Show()
		else
			for i, info in ipairs(roles) do
				if not made[i] then made[i] = counted(group); made[i].Setup = env.PvpRoleButtonWithCountMixin.Setup end
				if i == 1 then made[i]:SetPoint("LEFT", (306 - 55 * #roles - 22 * (#roles - 1)) / 2, 40) else made[i]:SetPoint("LEFT", made[i - 1], "RIGHT", 22, 0) end
				made[i]:Setup(info)
			end
		end
		group:Show()
		return group, made
	end

	-- ------------------------------------------------------- invitation to a guild
	local guild = at(child(env.UIParent, "Frame", "GuildInviteFrame", 310, 188), "CENTER"); guild:SetFrameStrata("DIALOG"); guild:SetFrameLevel(20); guild:Hide()
	for _ = 1, 9 do pic(guild, "DialogBorder", "BORDER") end
	local function named(part, name) env["GuildInviteFrame" .. name] = part; return part end
	local ground = at(named(pic(guild, "GuildExtra", "BACKGROUND", 287, 116), "Background"), "TOP", 0, -12)
	local cloth = at(named(pic(guild, "GuildFrame", "BORDER", 62, 62), "TabardBackground"), "BOTTOM", ground, "BOTTOM", -1, -4)
	local emblem = at(named(pic(guild, "GuildEmblemsLG_01", "ARTWORK", 56, 64), "TabardEmblem"), "CENTER", cloth, "CENTER")
	local edge = at(named(pic(guild, "GuildFrame", "ARTWORK", 61, 60, 1), "TabardBorder"), "TOPLEFT", cloth, "TOPLEFT", 1, -1)
	at(named(pic(guild, "GuildExtra", "OVERLAY", 118, 76), "TabardRing"), "BOTTOM", ground, "BOTTOM", 0, -12)
	local inviter = at(named(words(guild, "", B.WHITE, 10), "InviterName"), "TOP", 0, -28); inviter:SetSize(230, 10)
	local text = at(named(words(guild, "invites you to join the guild:", B.WHITE, 10), "InviteText"), "TOP", inviter, "TOP", 0, -10); text:SetSize(230, 10)
	local guildName = at(named(words(guild), "GuildName"), "TOP", text, "TOP", 0, -12)
	local warning = named(words(guild, "", B.WHITE), "WarningText"); warning:SetHeight(50)
	at(warning, "TOPLEFT", ground, "BOTTOMLEFT", 12, 0); at(warning, "TOPRIGHT", ground, "BOTTOMRIGHT", -12, 0)
	guild.Points = at(child(guild, nil, nil, 10, 10), "TOPRIGHT", -54, -86)
	guild.Points.Title = at(words(guild.Points, "Achievements", B.WHITE, 10), "BOTTOM", guild.Points, "TOP", -13, 0)
	guild.Points.Text = at(words(guild.Points, "", { 0, 1, 0 }, 16), "TOP", -28, -3)
	guild.Points.Icon = at(pic(guild.Points, "Shields", "OVERLAY", 30, 30), "LEFT", guild.Points.Text, "RIGHT", 4, 0)
	at(B.button(guild, "GuildInviteFrameJoinButton", "Join Guild", 110), "BOTTOMLEFT", 24, 24)
	at(B.button(guild, "GuildInviteFrameDeclineButton", "Decline Invitation", 140), "BOTTOMRIGHT", -24, 24)
	client.focusGlow(guild)
	-- GuildInviteFrame.lua:93-115.
	local join, decline = env.GuildInviteFrameJoinButton, env.GuildInviteFrameDeclineButton
	function guild:FocusGamepad() for _, b in ipairs({ join, decline }) do env.GamepadMode.SetGamepadIconShown(icons[b], true) end end
	function client:guildInvite(data)
		if pad and not icons[join] then
			for b, key in pairs({ [join] = "PAD1", [decline] = "PAD2" }) do
				icons[b] = env.GamepadMode.AddGamepadIconToButton(b, key)
				env.GamepadMode.SetGamepadIconShown(icons[b], false)
			end
		end
		inviter:SetText(data[1]); guildName:SetText(data[2])
		if data.says then text:SetText(data.says) end
		guild.Points:SetShown(data.points ~= nil); guild.Points.Text:SetText(data.points or "")
		emblem:SetTexture("GuildEmblemsLG_01"); emblem:SetVertexColor(0.9, 0.8, 0.3); edge:SetVertexColor(0.7, 0.2, 0.2); cloth:SetVertexColor(0.1, 0.2, 0.5)
		emblem:SetWidth(emblem:GetHeight() * 7 / 8)
		warning:SetText(data.old and "You will lose your reputation with " .. data.old .. "." or "")
		guild:SetHeight(data.old and 220 or 188)
		guild:Show()
		return guild
	end
	client:remember(before)
end
