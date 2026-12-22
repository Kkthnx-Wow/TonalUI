-- The game's small windows, built like their XML: StackSplitFrame (Blizzard_FrameXML/Camelot), ReadyCheck, RolePoll (Mainline),
-- LFGInvitePopup (Blizzard_LFGUtil), Petition, GuildRegistrar and Tabard (Blizzard_UIPanels_Game/Mainline), GhostFrame and Blizzard_DeathRecap.
-- client:split(count, minimum), client:readyCheck(name), client:rolePoll(can), client:groupInvite(name, can, several), client:petition(data),
-- client:registrar(page), client:tabard(can), client:ghost(), client:recap(events), which loads the last one as the game does.
return function(Fake, client, env, options)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local INK, BLACK = B.INK, { 0, 0, 0 }

	local waiting, wait = {}, env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_DeathRecap" then return wait(name, fn) end
		if env.DeathRecapFrame then fn() else waiting[#waiting + 1] = fn end
	end
	local function atlas(frame, name, layer, width, height) local t = pic(frame, name, layer, width, height); t:SetAtlas(name); return t end
	-- DialogBorderTemplate: useParentLevel, a background and eight edges.
	local function border(parent)
		local b = child(parent); b:SetAllPoints(parent); b:SetFrameLevel(parent:GetFrameLevel())
		for _, key in ipairs({ "Bg", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }) do b[key] = pic(b, "DiamondMetal") end
		parent.Border = b
	end
	local function dialog(name, width, height)
		local w = at(child(env.UIParent, "Frame", name, width, height), "TOP", 0, -135)
		w:SetFrameStrata("DIALOG"); w:SetFrameLevel(20); w:Hide()
		return w
	end
	local function small(parent, name, size) local b = client.windowButton(parent, name, size, size); b.words:SetText(""); return b end
	local function scrollBar(w)
		w.ScrollBar = B.bar(w)
		at(w.ScrollBar, "TOPLEFT", w.Paper, "TOPRIGHT", 8, -6); at(w.ScrollBar, "BOTTOMLEFT", w.Paper, "BOTTOMRIGHT", 5, 4)
	end

	-- ------------------------------------------------------------ StackSplit
	local split = at(child(env.UIParent, "Frame", "StackSplitFrame", 172, 96), "CENTER")
	split:SetFrameStrata("HIGH"); split:SetFrameLevel(20); split:Hide()
	split.SingleItemSplitBackground = pic(split, "UI-MoneyFrame", "BACKGROUND", 256, 32)
	split.MultiItemSplitBackground = atlas(split, "UI-MoneyFrame-Large", "BACKGROUND", 172, 120); split.MultiItemSplitBackground:Hide()
	split.StackSplitText = at(words(split, "", B.WHITE), "RIGHT", -50, 18)
	split.StackItemCountText = at(words(split), "BOTTOM", split.StackSplitText, "BOTTOM", 0, -25); split.StackItemCountText:Hide()
	split.LeftButton, split.RightButton = at(small(split, nil, 16), "RIGHT", split, "CENTER", -59, 18), at(small(split, nil, 16), "LEFT", split, "CENTER", 64, 18)
	split.OkayButton, split.CancelButton = B.button(split, nil, "Okay", 64, 24), B.button(split, nil, "Cancel", 64, 24)
	function split:ChooseFrameType(minimum)
		local many = minimum ~= 1
		self:SetSize(172, many and 120 or 96)
		self.SingleItemSplitBackground:SetShown(not many); self.MultiItemSplitBackground:SetShown(many); self.StackItemCountText:SetShown(many)
		self.StackSplitText:ClearAllPoints()
		if many then self.StackSplitText:SetPoint("CENTER", self, "CENTER", 5, 30) else self.StackSplitText:SetPoint("RIGHT", self, "RIGHT", -50, 18) end
		if many then self.StackSplitText:SetText("1 Stack(s)"); self.StackItemCountText:SetText(minimum .. " total") end
		self.OkayButton:ClearAllPoints(); self.OkayButton:SetPoint("RIGHT", self, "BOTTOM", -3, many and 40 or 32)
		self.CancelButton:ClearAllPoints(); self.CancelButton:SetPoint("LEFT", self, "BOTTOM", 5, many and 40 or 32)
	end
	function client:split(minimum)
		split.StackSplitText:SetText("1")
		split.LeftButton:SetEnabled(false); split.RightButton:SetEnabled(true)
		split:ChooseFrameType(minimum or 1); split:Show()
		return split
	end

	-- ------------------------------------------------------------ ReadyCheck
	local ready = at(child(env.UIParent, "Frame", "ReadyCheckFrame", 323, 112), "CENTER", 0, -10); ready:SetFrameStrata("DIALOG"); ready:SetFrameLevel(20); ready:Hide()
	local asked = child(ready, "Frame", "ReadyCheckListenerFrame"); asked:SetAllPoints(ready); asked:Hide()
	asked.Bg = pic(asked, "UI-DialogBox-Background-Dark", "BACKGROUND")
	asked.Text = at(words(asked, "", B.GOLD, 12, "ReadyCheckFrameText"), "TOP", 20, -37); asked.Text:SetWidth(240)
	asked.NineSlice = child(asked); pic(asked.NineSlice, "Metal")
	asked.TitleContainer = child(asked, nil, nil, 0, 20); at(asked.TitleContainer, "TOPLEFT", 58, -1); at(asked.TitleContainer, "TOPRIGHT", -24, -1)
	asked.TitleContainer.TitleText = at(at(at(words(asked.TitleContainer, "Ready Check"), "TOP", 0, -5), "LEFT"), "RIGHT")
	asked.PortraitContainer = at(child(asked), "TOPLEFT")
	asked.PortraitContainer.Portrait = at(pic(asked.PortraitContainer, "Face", "BACKGROUND", 54, 54), "TOPLEFT", 0, 3)
	asked.PortraitContainer.Portrait:SetVertexColor(0.6, 0.5, 0.4)
	asked.YesButton = at(B.button(asked, "ReadyCheckFrameYesButton", "Ready", 119, 24), "BOTTOMRIGHT", asked, "BOTTOM", 11, 16)
	asked.NoButton = at(B.button(asked, "ReadyCheckFrameNoButton", "Not Ready", 119, 24), "BOTTOMLEFT", asked, "BOTTOM", 22, 16)
	function client:readyCheck(name)
		ready:Show()
		if name then asked.Text:SetFormattedText("%s has initiated a ready check.\nDungeon Difficulty: Normal", name); asked:Show() else asked:Hide() end
		return asked
	end

	-- ----------------------------------------------------------------- roles
	local ROLES = { { "Tank", "Tank" }, { "Healer", "Healer" }, { "DPS", "DPS" } }
	local function role(popup, name, i, x, y)
		local kind = ROLES[i]
		local b = small(popup, name .. "RoleButton" .. kind[1], 70)
		for _, state in ipairs({ "Pushed", "Highlight", "Checked", "DisabledChecked" }) do b["Get" .. state .. "Texture"]():SetTexture(nil) end
		if i == 1 then at(b, "TOPLEFT", x, y) else at(b, "LEFT", env[name .. "RoleButton" .. ROLES[i - 1][1]], "RIGHT", 15, 0) end
		b:SetNormalAtlas("UI-LFG-RoleIcon-" .. kind[2])
		return b
	end
	local function mark(b, width, height, scale, box, tick)
		local c = client.windowButton(b, nil, width, height, "CheckButton")
		c:SetScale(scale)
		c.words:SetText("")
		c:SetNormalAtlas(box); c:GetHighlightTexture():SetAtlas(box); c:SetCheckedAtlas(tick)
		c:SetChecked(false)
		b.checkButton = c
		return c
	end
	local poll = dialog("RolePollPopup", 306, 160)
	at(words(poll, "Select Your Role", B.WHITE), "TOP", 0, -15)
	border(poll)
	poll.CloseButton = at(small(poll, "RolePollPopupCloseButton", 24), "TOPRIGHT", -2, -2)
	for i in ipairs(ROLES) do
		local c = at(mark(role(poll, "RolePollPopup", i, 35, -35), 24, 24, 1, "common-radiobutton-circle", "common-radiobutton-dot"), "BOTTOMLEFT", -5, -5)
		c.GetPushedTexture, c.GetDisabledCheckedTexture = function() end, function() end
	end
	poll.acceptButton = at(B.button(poll, "RolePollPopupAcceptButton", "Accept", 115), "BOTTOM", 0, 15)
	local function set(b, faint) b:SetNormalAtlas(b:GetNormalTexture().game .. (faint and "-Disabled" or "")) end
	for _, kind in ipairs(ROLES) do env["RolePollPopupRoleButton" .. kind[1]]:GetNormalTexture().game = "UI-LFG-RoleIcon-" .. kind[2] end
	env.RolePollPopupRoleButton_Enable = function(b, recommended) b:SetEnabled(true); set(b, not recommended); b.checkButton:SetEnabled(true); b.checkButton:Show() end
	env.RolePollPopupRoleButton_Disable = function(b) b:SetEnabled(false); set(b, true); b.checkButton:SetEnabled(false); b.checkButton:Hide() end
	-- can: the roles of the class, by the end of the button's name. chosen: the one with the mark.
	function client:rolePoll(can, chosen)
		for _, kind in ipairs(ROLES) do
			local b = env["RolePollPopupRoleButton" .. kind[1]]
			env["RolePollPopupRoleButton_" .. (can[kind[1]] and "Enable" or "Disable")](b, can[kind[1]] == true)
			b.checkButton:SetChecked(chosen == kind[1])
		end
		poll.acceptButton:SetEnabled(chosen ~= nil)
		poll:Show()
		return poll
	end

	local invite = dialog("LFGInvitePopup", 306, 180)
	at(words(invite, "", B.WHITE, 12, "LFGInvitePopupText"), "TOP", 0, -15); env.LFGInvitePopupText:SetSize(240, 38); env.LFGInvitePopupText:SetJustifyH("CENTER")
	invite.QueueWarningText = at(words(invite, "", B.WHITE), "TOP", 0, -138); invite.QueueWarningText:SetWidth(240); invite.QueueWarningText:SetJustifyH("CENTER"); invite.QueueWarningText:Hide()
	border(invite)
	for i, kind in ipairs(ROLES) do
		local b = role(invite, "LFGInvitePopup", i, 35, -55)
		local off = atlas(b, "UI-LFG-RoleIcon-" .. kind[2] .. "-Disabled"); off:Hide()
		b.GetDisabledTexture = function() return off end
		b:HookScript("OnDisable", function(self) off:Show(); self:GetNormalTexture():Hide() end)
		b:HookScript("OnEnable", function(self) off:Hide(); self:GetNormalTexture():Show() end)
		at(mark(b, 30, 29, 0.7, "checkbox-minimal", "checkmark-minimal"), "BOTTOMLEFT", -5, -4)
		b.lockedIndicator, b.alert = at(child(b, nil, nil, 17, 21), "CENTER", b.checkButton, "CENTER"), at(child(b, nil, nil, 28, 28), "TOPRIGHT", 5, 5)
		b.lockedIndicator:Hide(); b.alert:Hide()
	end
	at(B.button(invite, "LFGInvitePopupAcceptButton", "Accept", 115), "BOTTOMRIGHT", invite, "BOTTOM", -3, 15)
	at(B.button(invite, "LFGInvitePopupDeclineButton", "Decline", 115), "LEFT", env.LFGInvitePopupAcceptButton, "RIGHT", 6, 0)
	env.SetCheckButtonIsRadio = env.SetCheckButtonIsRadio or function(c, radio)
		for _, state in ipairs({ "Normal", "Highlight", "Checked", "Pushed", "DisabledChecked" }) do c["Set" .. state .. "Texture"](c, "Interface\\Buttons\\UI-" .. (radio and "RadioButton" or "CheckBox-" .. state)) end
	end
	env.LFGInvitePopup_Update = function(name, tank, healer, damager, several)
		env.LFGInvitePopupText:SetFormattedText("%s invites you to a group.", name)
		for kind, can in pairs({ Tank = tank, Healer = healer, DPS = damager }) do
			local b = env["LFGInvitePopupRoleButton" .. kind]
			b:SetEnabled(can); b.checkButton:SetEnabled(can)
			env.SetCheckButtonIsRadio(b.checkButton, not several)
			b.checkButton:SetChecked(false)
		end
	end
	function client:groupInvite(name, can, several, warning)
		env.LFGInvitePopup_Update(name, can.Tank or false, can.Healer or false, can.DPS or false, several or false)
		for kind in pairs(can) do env["LFGInvitePopupRoleButton" .. kind].checkButton:SetChecked(true); if not several then break end end
		if warning then
			invite.QueueWarningText:SetText(warning); invite.QueueWarningText:Show()
			invite:SetHeight(180 + invite.QueueWarningText:GetHeight() + 8)
		end
		invite:Show()
		return invite
	end

	-- ------------------------------------------------- petition and registrar
	local function paper(name)
		local w = B.window(name, 338, 424)
		w.TitleContainer.TitleText:SetText("")
		w.Paper = at(atlas(w, "QuestBG-Parchment", "BACKGROUND", 299, 334), "TOPLEFT", 7, -62); w.Bg = w.Paper
		w.PortraitContainer.portrait:SetTexture(nil)
		return w
	end
	local petition = paper("PetitionFrame")
	env.PetitionFramePortrait = at(pic(petition, "GuildCharter-Icon", "OVERLAY", 58, 58), "TOPLEFT", -5, 5); env.PetitionFramePortrait:SetVertexColor(0.6, 0.5, 0.4)
	local last
	for _, line in ipairs({ { "CharterTitle", 18, 0 }, { "CharterName", 13, 0 }, { "MasterTitle", 18, -5 }, { "MasterName", 13, 0 }, { "MemberTitle", 18, -5 }, { "MemberName1", 13, 0 }, { "MemberName2", 13, 0 }, { "MemberName3", 13, 0 },
		{ "MemberName4", 13, 0 }, { "MemberName5", 13, 0 }, { "MemberName6", 13, 0 }, { "MemberName7", 13, 0 }, { "MemberName8", 13, 0 }, { "MemberName9", 13, 0 }, { "Instructions", 13, -10 } }) do
		local text = words(petition, "", line[2] == 18 and BLACK or INK, line[2], "PetitionFrame" .. line[1])
		text:SetWidth(285); text:SetJustifyH("LEFT")
		if last then at(text, "TOPLEFT", last, "BOTTOMLEFT", 0, line[3]) else at(text, "TOPLEFT", 12, -80) end
		last = text
	end
	scrollBar(petition)
	local holder = at(child(petition, "Frame", "PetitionNpcNameFrame", 300, 14), "TOP", 10, -5); holder:SetFrameLevel(12)
	words(holder, "", B.WHITE, 12, "PetitionFrameNpcNameText"):SetSize(245, 16)
	at(B.button(petition, "PetitionFrameCancelButton", "Close", 75), "BOTTOMRIGHT", -6, 4)
	at(B.button(petition, "PetitionFrameSignButton", "Sign Charter", 110), "BOTTOMLEFT", 4, 4)
	at(B.button(petition, "PetitionFrameRequestButton", "Request Signature", 140), "BOTTOMLEFT", 4, 4)
	at(at(B.button(petition, "PetitionFrameRenameButton", "Rename Guild", 10), "LEFT", env.PetitionFrameRequestButton, "RIGHT", -3, 0), "RIGHT", env.PetitionFrameCancelButton, "LEFT", 0, 0)
	function client:petition(data)
		env.PetitionFrameNpcNameText:SetText(data.title)
		env.PetitionFrameCharterTitle:SetText("Guild Name:"); env.PetitionFrameCharterName:SetText(data.name)
		env.PetitionFrameMasterTitle:SetText("Guild Master:"); env.PetitionFrameMasterName:SetText(data.master)
		env.PetitionFrameMemberTitle:SetText("Members:")
		for i = 1, 9 do env["PetitionFrameMemberName" .. i]:SetText(data[i] or "<not yet signed>") end
		env.PetitionFrameInstructions:SetText(data.mine and "To invite others to join, target them and click 'Request Signature'." or "Click 'Sign Charter' to become a founding member of this guild.")
		env.PetitionFrameSignButton:SetShown(not data.mine); env.PetitionFrameRequestButton:SetShown(data.mine or false); env.PetitionFrameRenameButton:SetShown(data.mine or false)
		petition:Show()
		return petition
	end

	local registrar = paper("GuildRegistrarFrame")
	env.GuildRegistrarFramePortrait = at(pic(registrar, "Face", "BACKGROUND", 60, 60), "TOPLEFT", 7, -6); env.GuildRegistrarFramePortrait:SetVertexColor(0.6, 0.5, 0.4)
	at(words(registrar, "", INK, 13, "GuildRegistrarText"), "TOPLEFT", 10, -10)
	scrollBar(registrar)
	holder = at(child(registrar, "Frame", "GuildRegistrarNpcNameFrame", 300, 14), "TOP", 0, -4)
	at(words(holder, "", B.WHITE, 12, "GuildRegistrarFrameNpcNameText"), "CENTER")
	local greet, buy = child(registrar, "Frame", "GuildRegistrarGreetingFrame"), child(registrar, "Frame", "GuildRegistrarPurchaseFrame")
	greet:SetAllPoints(registrar); buy:SetAllPoints(registrar)
	at(words(greet, "Available Services", BLACK, 18, "AvailableServicesText"), "TOPLEFT", 20, -70); env.AvailableServicesText:SetWidth(300); env.AvailableServicesText:SetJustifyH("LEFT")
	at(B.button(greet, "GuildRegistrarFrameGoodbyeButton", "Cancel", 75), "BOTTOMRIGHT", registrar, "BOTTOMRIGHT", -6, 4)
	for i, text in ipairs({ "Purchase a Guild Charter", "Register a Guild Charter" }) do
		local b = client.windowButton(greet, "GuildRegistrarButton" .. i, 300, 16)
		for _, state in ipairs({ "Normal", "Pushed" }) do b["Get" .. state .. "Texture"]():SetTexture(nil) end
		b.Icon = at(pic(b, "AvailableQuestIcon", "BACKGROUND", 16, 16), "LEFT", 4, 0)
		b.words = at(words(b, text, INK, 13), "TOPLEFT", 20, 0); b.words:SetWidth(275); b.words:SetJustifyH("LEFT")
		if i == 1 then at(b, "TOPLEFT", env.AvailableServicesText, "BOTTOMLEFT", -10, -10) else at(b, "TOPLEFT", env.GuildRegistrarButton1, "BOTTOMLEFT") end
	end
	at(words(buy, "To create a guild you must purchase a guild charter from me, get nine signatures of players, and return it.", INK, 13, "GuildRegistrarPurchaseText"), "TOPLEFT", 20, -70)
	env.GuildRegistrarPurchaseText:SetWidth(270); env.GuildRegistrarPurchaseText:SetJustifyH("LEFT")
	at(words(buy, "Cost:", B.GOLD, 12, "GuildRegistrarCostLabel"), "TOPLEFT", env.GuildRegistrarPurchaseText, "BOTTOMLEFT", 0, -5)
	local function money(parent, name)
		local m = B.money(parent, name)
		at(m.CopperButton, "RIGHT"); at(m.SilverButton, "RIGHT", m.CopperButton, "LEFT", -4, 0); at(m.GoldButton, "RIGHT", m.SilverButton, "LEFT", -4, 0)
		for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
			for _, state in ipairs({ "Pushed", "Highlight" }) do m[key]["Get" .. state .. "Texture"]():SetTexture(nil) end
			local coin = m[key]:GetNormalTexture(); coin:ClearAllPoints(); coin:SetPoint("RIGHT"); coin:SetSize(13, 13); coin:SetAtlas("coin-" .. key:sub(1, -7):lower())
			m[key].words:ClearAllPoints(); m[key].words:SetPoint("RIGHT", -15, 0)
		end
		return m
	end
	at(money(buy, "GuildRegistrarMoneyFrame"), "LEFT", env.GuildRegistrarCostLabel, "RIGHT", 15, 0)
	at(B.button(buy, "GuildRegistrarFrameCancelButton", "Cancel", 75), "BOTTOMRIGHT", registrar, "BOTTOMRIGHT", -6, 4)
	at(B.button(buy, "GuildRegistrarFramePurchaseButton", "Purchase", 85), "BOTTOMLEFT", registrar, "BOTTOMLEFT", 6, 4)
	local box = at(child(buy, "EditBox", "GuildRegistrarFrameEditBox", 130, 32), "TOPLEFT", env.GuildRegistrarCostLabel, "BOTTOMLEFT", 0, -5)
	at(pic(box, "UI-ChatInputBorder-Left", "BACKGROUND", 75, 32), "LEFT", -10, 0); at(pic(box, "UI-ChatInputBorder-Right", "BACKGROUND", 75, 32), "RIGHT", 10, 0)
	box:SetFont("Game", 14, "")
	function client:registrar(name, buying)
		env.GuildRegistrarFrameNpcNameText:SetText(name)
		greet:SetShown(not buying); buy:SetShown(buying or false)
		registrar:Show()
		return registrar
	end

	-- ---------------------------------------------------------------- tabard
	local tabard = B.window("TabardFrame", 338, 424)
	tabard.TitleContainer.TitleText:SetText(""); tabard.PortraitContainer.portrait:SetTexture(nil)
	env.TabardFramePortrait = at(pic(tabard, "Face", "BACKGROUND", 60, 60), "TOPLEFT", 7, -6); env.TabardFramePortrait:SetVertexColor(0.6, 0.5, 0.4)
	for i, part in ipairs({ "TopLeft", "Top", "TopRight", "LeftTop", "LeftBottom", "RightTop", "RightBottom", "BottomLeft", "Bottom", "BottomRight" }) do
		env["TabardFrameOuterFrame" .. part] = at(pic(tabard, "TabardFrameOuterFrame", "OVERLAY", i == 2 and 280 or 20, 39), "TOPLEFT", i == 3 and 308 or 8, -63)
	end
	local function emblem(name, height, ...) local t = at(pic(tabard, "Emblem", "OVERLAY", 100, height), ...); t:SetAlpha(0.4); function t:GetAlpha() return self.alpha end; env["TabardFrameEmblem" .. name] = t end
	emblem("TopRight", 119, "TOPRIGHT", env.TabardFrameOuterFrameTopRight, "TOPRIGHT", 9, 6)
	emblem("BottomRight", 74, "TOP", env.TabardFrameEmblemTopRight, "BOTTOM"); emblem("TopLeft", 119, "RIGHT", env.TabardFrameEmblemTopRight, "LEFT"); emblem("BottomLeft", 74, "TOP", env.TabardFrameEmblemTopLeft, "BOTTOM")
	at(words(tabard, "", B.GOLD, 12, "TabardFrameNameText"), "CENTER", 6, 202); env.TabardFrameNameText:SetSize(109, 16)
	at(words(tabard, "", B.WHITE, 12, "TabardFrameGreetingText"), "TOP", 15, -28); env.TabardFrameGreetingText:SetWidth(250); function env.TabardFrameGreetingText:SetMaxLines() end
	local model = at(child(tabard, "Frame", "TabardModel", 303, 317), "BOTTOM", 0, 38)
	at(small(model, "TabardCharacterModelRotateLeftButton", 35), "BOTTOMLEFT", tabard, "BOTTOMLEFT", 14, 33)
	at(small(model, "TabardCharacterModelRotateRightButton", 35), "TOPLEFT", env.TabardCharacterModelRotateLeftButton, "TOPRIGHT", -5, 0)
	local cost = at(child(tabard, "Frame", "TabardFrameCostFrame", 170, 23), "TOPRIGHT", env.TabardFrameOuterFrameTopRight, "TOPRIGHT", -7, -5)
	cost.NineSlice = child(cost); cost.NineSlice:SetAllPoints(cost); pic(cost.NineSlice, "Tooltip")
	at(money(cost, "TabardFrameCostMoneyFrame"), "RIGHT")
	at(words(env.TabardFrameCostMoneyFrame, "Cost:", B.WHITE, 12, "TabardFrameCostLabel"), "RIGHT", env.TabardFrameCostMoneyFrame, "LEFT", -5, 1)
	local parts = child(tabard, "Frame", "TabardFrameCustomizationFrame", 0, 0); parts:SetFrameLevel(12)
	env.TabardFrameCustomizationBorder = at(pic(parts, "TabardFrameCustomizationFrame", "BACKGROUND", 256, 256), "BOTTOMRIGHT", tabard, "BOTTOMRIGHT", 26, -28)
	for i, text in ipairs({ "Icon", "Icon Color", "Border", "Border Color", "Background" }) do
		local name = "TabardFrameCustomization" .. i
		local row = child(parts, "Frame", name, 164, 20)
		if i == 1 then at(row, "TOPLEFT", env.TabardFrameCustomizationBorder, "TOPLEFT", 48, -65) else at(row, "TOPLEFT", env["TabardFrameCustomization" .. i - 1], "BOTTOMLEFT", 0, -5) end
		env[name .. "Middle"] = at(pic(row, "LabelFrame", "BACKGROUND", 95, 64), "TOP", 0, 17)
		env[name .. "Left"], env[name .. "Right"] = at(pic(row, "LabelFrame", "BACKGROUND", 25, 64), "RIGHT", env[name .. "Middle"], "LEFT"), at(pic(row, "LabelFrame", "BACKGROUND", 25, 64), "LEFT", env[name .. "Middle"], "RIGHT")
		at(words(row, text, B.WHITE, 10, name .. "Text"), "CENTER", env[name .. "Middle"], "CENTER", 0, 2); env[name .. "Text"]:SetSize(85, 10); env[name .. "Text"]:SetJustifyH("CENTER")
		at(small(row, name .. "LeftButton", 32), "RIGHT", env[name .. "Left"], "LEFT", 21, 2); at(small(row, name .. "RightButton", 32), "LEFT", env[name .. "Right"], "RIGHT", -19, 2)
	end
	local inset = B.inset(tabard, "TabardFrameMoneyInset"); at(inset, "BOTTOMLEFT", 4, 4); at(inset, "TOPRIGHT", tabard, "BOTTOMLEFT", 170, 25)
	local edge = B.edge(tabard, "TabardFrameMoneyBg"); at(edge, "TOPRIGHT", tabard, "BOTTOMLEFT", 166, 24); at(edge, "BOTTOMLEFT", 7, 6)
	at(money(tabard, "TabardFrameMoneyFrame"), "BOTTOMRIGHT", tabard, "BOTTOMLEFT", 175, 8)
	at(B.button(tabard, "TabardFrameAcceptButton", "Accept", 80), "CENTER", tabard, "TOPLEFT", 213, -409); at(B.button(tabard, "TabardFrameCancelButton", "Cancel", 80), "CENTER", tabard, "TOPLEFT", 294, -409)
	function client:tabard(can)
		env.TabardFrameNameText:SetText("Garyl Thatcher")
		env.TabardFrameGreetingText:SetText(can and "Choose a design for your guild's tabard. It can be changed later." or "You must be a guild leader to create a tabard.")
		env.TabardFrameAcceptButton:SetEnabled(can or false)
		tabard:Show()
		return tabard
	end

	-- ----------------------------------------------------------------- ghost
	local ghost = at(client.windowButton(env.UIParent, "GhostFrame", 1, 46), "TOP", 0, -60); ghost:Hide(); ghost.words:SetText("")
	for _, part in ipairs({ "Left", "Right", "Middle" }) do env["GhostFrame" .. part] = pic(ghost, "SilverButtonUp", "BACKGROUND"); pic(ghost, "SilverButtonHighlight", "HIGHLIGHT") end
	local contents = at(child(ghost, "Frame", "GhostFrameContentsFrame", 130, 46), "TOPLEFT")
	local back = at(words(contents, "Return to Graveyard", B.GOLD, 12, "GhostFrameContentsFrameText"), "LEFT", 46, 0); back:SetWidth(76); back:SetJustifyH("LEFT")
	env.GhostFrameContentsFrameIcon = at(pic(contents, "Icon6", "ARTWORK", 36, 36), "RIGHT", env.GhostFrameContentsFrameText, "LEFT", -5, 0)
	ghost:SetScript("OnShow", function(self) self:SetWidth(130) end); ghost:SetScript("OnHide", function(self) self:SetWidth(1) end)
	ghost:SetScript("OnClick", function() client.released = (client.released or 0) + 1 end)
	function client:ghost() ghost:Show(); return ghost end
	client:remember(before)

	-- ----------------------------------------------------------- death recap
	local function loadRecap()
		local first = #client.widgets
		local w = at(child(env.UIParent, "Frame", "DeathRecapFrame", 410, 326), "CENTER"); w:SetFrameStrata("HIGH"); w:SetFrameLevel(20); w:Hide()
		for _, part in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }) do env["DeathRecapFrameBorder" .. part] = pic(w, "RaidBorder", "BORDER") end
		w.Background, w.BackgroundInnerGlow = pic(w, "Black", "BACKGROUND"), atlas(w, "deathrecap-background-innerglow", "BACKGROUND")
		w.Title = at(words(w, "Death Recap"), "TOPLEFT", 12, -9)
		w.Divider = pic(w, "UI-TooltipDivider", "ARTWORK", 0, 12); w.Divider:ClearAllPoints(); at(w.Divider, "TOPLEFT", 4, -20); at(w.Divider, "TOPRIGHT", -4, -20)
		w.Unavailable = at(words(w, "Death recap unavailable."), "CENTER"); w.Unavailable:Hide()
		w.CloseXButton = at(small(w, nil, 24), "TOPRIGHT", 2, 1)
		w.DragButton = at(at(child(w, "Button"), "TOPLEFT"), "BOTTOMRIGHT", w, "TOPRIGHT", 0, -32)
		client.meterList(w, 24, -37, -42, 40)
		w.ScrollBox.pad = { 0, 0, 0, 2 }
		w.CloseButton = at(B.button(w, nil, "Close", 144, 21), "BOTTOM", 0, 15)
		client:remember(first)
		for _, fn in ipairs(waiting) do fn() end
	end
	local function entry(parent)
		local row = child(parent, "Frame", nil, 1, 32)
		local d = child(row, "Frame", nil, 140, 1); at(d, "TOPLEFT"); at(d, "BOTTOMLEFT")
		row.DamageInfo = d
		d.TombstoneIcon = at(atlas(d, "deathrecap-icon-tombstone", nil, 20, 20), "LEFT")
		d.AvoidableIcon, d.DeadlyIcon = at(atlas(d, "damagemeters-avoidabledamage-icon", nil, 16, 16), "LEFT", d.TombstoneIcon, "RIGHT", 5, 0), nil
		d.DeadlyIcon = at(atlas(d, "icons_16x16_deadly", nil, 16, 16), "LEFT", d.AvoidableIcon, "RIGHT", 5, 0)
		d.Amount, d.AmountLarge = at(words(d, "", { 0.75, 0.05, 0.05 }), "RIGHT"), at(words(d, "", { 1, 0.07, 0.07 }, 18), "RIGHT")
		local s = child(row); at(s, "TOPLEFT", d, "TOPRIGHT", 16, 0); at(s, "BOTTOMRIGHT")
		row.SpellInfo = s
		s.Icon = at(pic(s, nil, "ARTWORK", 32, 32), "LEFT")
		s.Name = at(words(s), "BOTTOMLEFT", s.Icon, "RIGHT", 8, 1); s.Caster = at(words(s, "", { 0.5, 0.5, 0.5 }, 10), "TOPLEFT", s.Icon, "RIGHT", 8, -2)
		s.IconBorder = atlas(s, "deathrecap-iconborder", "OVERLAY", 34, 34); s.IconBorder:ClearAllPoints(); at(s.IconBorder, "CENTER", s.Icon, "CENTER")
		return row
	end
	-- events: { { amount, spell, caster, icon, avoidable, deadly } }, the first one killed.
	function client:recap(events)
		if not env.DeathRecapFrame then loadRecap() end
		local w, rows, most = env.DeathRecapFrame, {}, 1
		for i, e in ipairs(events) do if e[1] > events[most][1] then most = i end end
		for i, e in ipairs(events) do
			rows[i] = { new = entry, fill = function(row)
				local d, s = row.DamageInfo, row.SpellInfo
				d.Amount:SetText("-" .. e[1]); d.AmountLarge:SetText("-" .. e[1]); d.Amount:SetShown(i ~= most); d.AmountLarge:SetShown(i == most)
				d.TombstoneIcon:SetShown(i == 1); d.AvoidableIcon:SetShown(e.avoidable or false); d.DeadlyIcon:SetShown(e.deadly or false)
				s.Name:SetText(e[2]); s.Caster:SetText(e[3]); s.Icon:SetTexture(e[4])
			end }
		end
		w:Show()
		client:rows(w.ScrollBox, rows)
		w.Unavailable:SetShown(#events == 0)
		return w
	end
	if options.recapLoaded then loadRecap() end
end
