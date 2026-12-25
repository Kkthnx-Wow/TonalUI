-- The bonus roll, the game's announcements in the middle of the screen and the lines beside its friends button, built like
-- Blizzard_UIPanels_Game/Mainline/GroupLootFrame, Blizzard_FrameXML/EventToastManager and Blizzard_QuickJoin/QuickJoinToast.
-- client:bonus({ icon, chest = true, spec, count, cost, left }), client:bonusRolling(), client:bonusWon(text).
-- client:announce(kind, info): kind is a key of Enum.EventToastDisplayType, info what C_EventToastManager hands out.
-- client:quickToast(text, second).
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local GREEN = { 0.1, 1, 0.1 }
	local function atlas(frame, name, layer, w, h, level) local t = pic(frame, nil, layer, w, h, level); t:SetAtlas(name); return t end
	local function put(w, ...) w:ClearAllPoints(); w:SetPoint(...); return w end

	-- ------------------------------------------------------------ bonus roll
	local roll = at(child(env.UIParent, "Frame", "BonusRollFrame", 286, 76), "BOTTOM", 0, 300)
	roll:SetFrameStrata("DIALOG"); roll:SetFrameLevel(5); roll:Hide()
	roll.Background = pic(roll, "LootToast", "BACKGROUND")
	roll.LootSpinnerBG = at(pic(roll, "LootToast", "BORDER", 42, 42), "TOPLEFT", 11, -12)
	roll.IconBorder = at(pic(roll, "LootToast", "OVERLAY", 42, 42, 1), "CENTER", roll.LootSpinnerBG, "CENTER")
	roll.SpecIcon = at(pic(roll, nil, "OVERLAY", 24, 24, 2), "TOPLEFT", -2, 3)
	roll.SpecRing = at(pic(roll, "MiniMap-TrackingBorder", "OVERLAY", 64, 64, 3), "TOPLEFT", -10, 10)
	roll.WhiteFade = pic(roll, "White", "OVERLAY", nil, nil, 4); roll.WhiteFade:SetAlpha(0)
	local rolling, prompt = child(roll), child(roll)
	roll.RollingFrame, roll.PromptFrame = rolling, prompt
	for _, f in ipairs({ rolling, prompt }) do f:SetAllPoints(roll); f:SetFrameLevel(5); f:Hide() end
	rolling.Label = at(words(rolling, "Rolling!", B.GOLD, 16), "TOPLEFT", 60, -15); rolling.Label:SetSize(135, 38)
	rolling.LootSpinner = at(pic(rolling, "Spinner", nil, 64, 64), "CENTER", roll.LootSpinnerBG, "CENTER")
	rolling.LootSpinnerFinal = at(pic(rolling, "LootToast", nil, 31, 30), "CENTER", roll.LootSpinnerBG, "CENTER"); rolling.LootSpinnerFinal:Hide()
	rolling.LootSpinnerFinalText = at(words(rolling, "Rolling!", B.GOLD, 16), "TOPLEFT", 60, -15); rolling.LootSpinnerFinalText:SetSize(135, 38); rolling.LootSpinnerFinalText:SetAlpha(0)
	rolling.DieIcon = at(pic(rolling, "Dice", nil, 36, 36), "TOPRIGHT", -30, -15); rolling.DieIcon:SetAlpha(0.5)
	prompt.Icon = at(pic(prompt, nil, nil, 45, 45), "TOPLEFT", 9, -11)
	-- How the picture is cut. An atlas brings its own cut.
	prompt.Icon.cut = 1
	function prompt.Icon:SetTexCoord(l, r) self.cut = r - l end
	local setAtlas = prompt.Icon.SetAtlas
	function prompt.Icon:SetAtlas(...) setAtlas(self, ...); self.cut = 1 end
	prompt.EncounterJournalLinkButton = at(child(prompt, "Button", nil, 185, 40), "TOPLEFT", 11, -13)
	local info = at(child(prompt, "Frame", nil, 135, 38), "TOPLEFT", 60, -15); prompt.InfoFrame = info
	info.Label, info.Cost = words(info, "Bonus Loot", B.GOLD, 16), words(info, "", B.WHITE)
	at(info.Label, "TOPLEFT"); at(info.Label, "BOTTOMRIGHT", info, "RIGHT"); at(info.Cost, "TOPLEFT", info, "LEFT"); at(info.Cost, "BOTTOMRIGHT")
	info.Label:SetJustifyH("LEFT"); info.Cost:SetJustifyH("LEFT")
	local timer = at(child(prompt, "StatusBar", nil, 190, 9), "BOTTOMLEFT", 6, 6); prompt.Timer = timer
	timer:SetStatusBarTexture("Skills"); timer.Bar = timer:GetStatusBarTexture()
	for method, script in pairs({ SetValue = "OnValueChanged", SetMinMaxValues = "OnMinMaxChanged" }) do
		local real = timer[method]
		timer[method] = function(self, ...) real(self, ...); if self.scripts[script] then self.scripts[script](self, ...) end end
	end
	function timer:GetMinMaxValues() return self.least, self.most end
	function timer:GetValue() return self.value end
	for key, x in pairs({ RollButton = -48, PassButton = -11 }) do
		local b = at(client.windowButton(prompt, nil, 32, 32), "TOPRIGHT", x, -16); prompt[key] = b
		b:GetNormalTexture():SetTexture(key == "RollButton" and "UI-GroupLoot-Dice-Up" or "UI-GroupLoot-Pass-Up")
	end
	local hoist = child(roll); hoist:SetAllPoints(roll); roll.BlackBackgroundHoist = hoist
	hoist.Background = pic(hoist, "Color", "BACKGROUND"); hoist.Background:SetAllPoints(timer)
	local count = at(child(roll, "Frame", nil, 82, 18), "BOTTOMRIGHT", -6, 6); roll.CurrentCountFrame = count
	count.Text = words(count, "", B.WHITE); count.Text:SetAllPoints(count); count.Text:SetJustifyH("RIGHT")
	roll:SetScript("OnShow", function(self)
		self.LootSpinnerBG:Hide(); self.IconBorder:Hide()
		timer:SetFrameLevel(self:GetFrameLevel() - 1); hoist:SetFrameLevel(timer:GetFrameLevel() - 1)
	end)
	function client:bonus(d)
		prompt.Icon:SetAtlas("BonusLoot-Chest")
		if not d.chest then prompt.Icon:SetTexture(d.icon) end
		info.Cost:SetText("Cost: " .. (d.cost or 1)); count.Text:SetText((d.count or 3) .. " left")
		timer:SetMinMaxValues(0, 180); timer:SetValue(d.left or 180)
		prompt.RollButton:SetEnabled(true); prompt:Show(); prompt:SetAlpha(1); rolling:Hide()
		roll.SpecIcon:SetTexture(d.spec); roll.SpecIcon:SetShown(d.spec ~= nil); roll.SpecRing:SetShown(d.spec ~= nil)
		roll:Show()
		return roll
	end
	-- Where the animations of a roll end.
	function client:bonusRolling()
		roll.LootSpinnerBG:Show(); roll.IconBorder:Show(); rolling.LootSpinner:Show(); rolling.LootSpinnerFinal:Hide(); rolling:Show(); prompt:SetAlpha(0); prompt:Hide()
	end
	function client:bonusWon(text)
		rolling.LootSpinner:Hide(); rolling.LootSpinnerFinal:Show(); rolling.LootSpinnerFinalText:SetText(text)
		rolling.Label:SetAlpha(0); rolling.LootSpinnerFinalText:SetAlpha(1)
	end

	-- --------------------------------------------------------- announcements
	env.Enum.EventToastDisplayType = { NormalSingleLine = 0, NormalBlockText = 1, NormalTitleAndSubTitle = 2, NormalTextWithIcon = 3, LargeTextWithIcon = 4, NormalTextWithIconAndRarity = 5, Scenario = 6, ChallengeMode = 7,
		ScenarioClickExpand = 8, WeeklyRewardUnlock = 9, WeeklyRewardUpgrade = 10, FlightpointDiscovered = 11, CapstoneUnlocked = 12, SingleLineWithIcon = 13, Scoreboard = 14, HouseUpgradeAvailable = 15 }
	-- ResizeLayoutFrame: as large as all that shows on it and is not left out.
	local function measure(self)
		self:SetSize(1, 1)
		local l, b, r, t
		for _, part in ipairs(self.children) do
			if part.shown and not part.ignoreInLayout then
				if part.Layout then part:Layout() end
				local pl, pb, pr, pt = part:rect()
				l, b, r, t = math.min(l or pl, pl), math.min(b or pb, pb), math.max(r or pr, pr), math.max(t or pt, pt)
			end
		end
		self:SetSize(self.fixedWidth or l and r - l or 1, math.max(self.minimumHeight or 1, l and t - b or 1))
	end
	local m = at(child(env.UIParent, "Frame", "EventToastManagerFrame", 418, 72), "TOP", 0, -190)
	m:SetFrameStrata("HIGH"); m:Hide(); m.currentDisplayingToast = false; m.fixedWidth, m.minimumHeight, m.Layout = 418, 72, measure
	m.BlackBG = at(atlas(m, "levelup-shadow-upper", "BACKGROUND", 418, 72), "BOTTOM"); m.BlackBG:SetAlpha(0.6)
	m.GLine2, m.GLine = at(atlas(m, "levelup-bar-gold", "BACKGROUND", 418, 7, 2), "TOP"), at(atlas(m, "levelup-bar-gold", "BACKGROUND", 418, 7, 2), "BOTTOM")
	m.HideButton = at(child(m, "Button", nil, 277, 130), "TOP", m, "BOTTOM", 0, -5); m.HideButton:Hide()
	for _, key in ipairs({ "BlackBG", "GLine", "GLine2", "HideButton" }) do m[key].ignoreInLayout = true end
	function m:SetupGLineAtlas() self.GLine:SetAtlas("levelup-bar-gold"); self.GLine2:SetAtlas("levelup-bar-gold") end
	function m:SetupBlackBGAtlas() self.BlackBG:SetAtlas("levelup-shadow-upper"); self.BlackBG:SetAlpha(0.6) end
	function m:SetColorTint(c) c = c or { r = 1, g = 1, b = 1 }; self.GLine:SetVertexColor(c.r, c.g, c.b); self.GLine2:SetVertexColor(c.r, c.g, c.b) end

	local GIGANTIC, LARGE, HUGE = { "Fonts\\FRIZQT__.TTF", 32, B.GOLD }, { "Fonts\\FRIZQT__.TTF", 16, B.WHITE }, 20
	local function base()
		local f = child(m); f:SetAlpha(0); f.Layout = measure
		for key, text in pairs({ TitleTextMouseOverFrame = "Title", SubTitleMouseOverFrame = "SubTitle" }) do
			local over = child(f); over.ignoreInLayout = true; f[key] = over
			over:SetScript("OnShow", function(self) if f[text] then self:SetAllPoints(f[text]) end end)
		end
		f.WidgetContainer = child(f); f.WidgetContainer:Hide()
		return f
	end
	local function withIcon(size, x, y, point)
		local f = base()
		f.Icon = at(pic(f, nil, nil, size, size), point or "LEFT", x or 0, y or 0)
		f.IconBorder = pic(f, "WhiteIconFrame", "OVERLAY"); f.IconBorder:SetAllPoints(f.Icon); f.IconBorder:Hide()
		f.SubIcon = at(pic(f, nil, "OVERLAY", 22, 22, 2), "CENTER", f.Icon, "BOTTOMLEFT", 2, 2)
		return f
	end
	local function fillIcon(f, d)
		f.Icon:SetTexture(d.iconFileID); f.Title:SetText(d.title); f.SubTitle:SetText(d.subtitle or "")
		f.SubIcon:SetShown(d.subIcon ~= nil); if d.subIcon then f.SubIcon:SetAtlas(d.subIcon) end
		f.InstructionalText:SetText(d.instructionText or "")
	end
	local function large()
		local f = withIcon(36, 0, -20, "TOPLEFT")
		f.Title, f.SubTitle = at(words(f, "", B.WHITE, 16), "TOPLEFT", f.Icon, "TOPRIGHT", 10, 6), at(words(f, "", B.GOLD, 32), "BOTTOMLEFT", f.Icon, "BOTTOMRIGHT", 10, -6)
		f.InstructionalText = at(words(f, "", B.WHITE), "TOP", f.SubTitle, "BOTTOM", 0, -10)
		return f
	end
	local function titled(fonts, extra)
		return function()
			local f = base()
			if fonts.sub then f.SubTitle = at(words(f, "", B.WHITE, 16), "TOP", 0, -3) end
			f.Title = words(f, "", B.GOLD, fonts.size)
			if fonts.sub then at(f.Title, "TOP", f.SubTitle, "BOTTOM", 0, -3) else at(f.Title, fonts.point or "TOP", 0, -3) end
			if extra then extra(f) end
			return f
		end
	end
	local make = {
		NormalSingleLine = titled({ size = 32 }),
		NormalBlockText = titled({ size = HUGE, point = "CENTER" }, function(f) f.Title:SetSize(400, 0) end),
		NormalTitleAndSubTitle = titled({ size = 32, sub = true }, function(f) f.CustomBackground = at(pic(f, nil, "BACKGROUND", 300, 200), "CENTER"); f.CustomBackground:Hide() end),
		NormalTextWithIcon = function()
			local f = withIcon(36, 0, -2)
			f.Title = at(words(f, "", B.GOLD, 16), "BOTTOMLEFT", f.Icon, "BOTTOMRIGHT", 10, 4); f.SubTitle = at(words(f, "", GREEN), "BOTTOMLEFT", f.Title, "TOPLEFT", 0, 1)
			f.InstructionalText = at(words(f, "", B.WHITE), "TOP", f.SubTitle, "BOTTOM", 0, -45); f.InstructionalText.ignoreInLayout = true
			return f
		end,
		LargeTextWithIcon = large,
		NormalTextWithIconAndRarity = function()
			local f = withIcon(36, 0, -2)
			f.Title, f.SubTitle = at(words(f, "", B.WHITE, 16), "TOPLEFT", f.Icon, "TOPRIGHT", 10, 12), at(words(f, "", B.GOLD, HUGE), "LEFT", f.Icon, "RIGHT", 10, 1)
			f.RarityIcon = at(pic(f, "PetBattle-StatIcons", nil, 16, 16), "BOTTOMLEFT", f.Icon, "BOTTOMRIGHT", 10, -8); f.RarityValue = at(words(f, "", B.WHITE), "LEFT", f.RarityIcon, "RIGHT", 2, 0)
			f.InstructionalText = at(words(f, "", B.WHITE), "TOP", f.Title, "BOTTOM", 0, -10)
			return f
		end,
		FlightpointDiscovered = function()
			local f = withIcon(36, 0, -2)
			f.Title, f.SubTitle = words(f, "", B.GOLD, 25), words(f, "", B.WHITE, 14); f.SubTitle:SetJustifyV("TOP")
			f.InstructionalText = at(words(f, "", B.WHITE), "TOP", f.SubTitle, "BOTTOM", 0, -10)
			f.TopIcon = at(atlas(f, "UI-Flightpoint-Discovery-Toast-Frame", nil, 40, 40), "CENTER", m.GLine2, "CENTER", 0, 2)
			f.Filigree = at(atlas(f, "UI-World-Quest-filigree", nil, 60, 14), "CENTER", m.GLine, "CENTER", 0, -3)
			f.FiligreeGlow = at(atlas(f, "UI-World-Quest-filigree-glow", "BACKGROUND", 60, 14), "CENTER", f.Filigree, "CENTER")
			put(f.Title, "TOP", f.TopIcon, "BOTTOM", 0, -1); at(put(f.SubTitle, "TOP", f.Title, "BOTTOM", 0, -5), "BOTTOM", m.GLine, "TOP", 0, 7)
			return f
		end,
		CapstoneUnlocked = function()
			local f = base()
			f.Spacer = at(pic(f, "space", nil, 32, 26), "TOPLEFT"); f.Spacer:SetAlpha(0)
			f.Icon = at(pic(f, nil, nil, 40, 40), "TOPLEFT", f.Spacer, "BOTTOMLEFT")
			f.Title = at(words(f, "", B.GOLD, 32), "TOPLEFT", f.Icon, "TOPRIGHT", 4, 0); f.SubTitle = at(words(f, "", B.WHITE, HUGE), "TOPLEFT", f.Title, "BOTTOMLEFT", 0, -5)
			f.BottomSpacer = at(pic(f, "space", nil, 32, 20), "TOP", f.SubTitle, "BOTTOM"); f.BottomSpacer:SetAlpha(0)
			return f
		end,
		SingleLineWithIcon = function() local f = base(); f.Icon = at(pic(f, nil, nil, 24, 24), "LEFT"); f.Title = at(words(f, "", B.GOLD, HUGE), "LEFT", f.Icon, "RIGHT", 10, 0); return f end,
		ChallengeMode = titled({ size = 32, sub = true }),
	}
	local pools = {}
	function m:DisplayToast()
		for _, pool in pairs(pools) do for _, f in ipairs(pool) do f:Hide(); f:SetAlpha(0); f.busy = nil end end
		local d = client.announced
		local pool = pools[d.kind] or {}; pools[d.kind] = pool
		local f, from = pool[1], #client.widgets
		if not f then f = make[d.kind](); f.toastInfo, pool[1] = false, f; client:remember(from) end
		self.currentDisplayingToast, f.toastInfo = f, d
		put(f, "CENTER", self, "CENTER")
		f:Hide()
		if f.InstructionalText then fillIcon(f, d)
		else
			f.Title:SetText(d.title)
			if d.kind == "NormalTitleAndSubTitle" then f.Title:SetFontObject(GIGANTIC); f.SubTitle:SetFontObject(LARGE); f.CustomBackground:SetShown(d.custom or false); if d.custom then f.CustomBackground:SetAtlas(d.custom) end end
			if f.SubTitle then f.SubTitle:SetText(d.subtitle or "") end
			if d.kind == "CapstoneUnlocked" then f.Icon:SetAtlas(d.subIcon) elseif f.Icon then f.Icon:SetTexture(d.iconFileID) end
		end
		if f.RarityValue then
			f.IconBorder:SetShown(d.quality ~= nil); f.RarityValue:SetShown(d.quality ~= nil); f.RarityValue:SetText(d.qualityString or "")
			if d.quality then f.IconBorder:SetVertexColor(d.quality[1], d.quality[2], d.quality[3]); f.RarityValue:SetTextColor(d.quality[1], d.quality[2], d.quality[3]) end
		end
		f:Show(); f:Layout()
		self:SetupGLineAtlas(); self:SetupBlackBGAtlas()
		self:SetColorTint(d.colorTint)
		self:Show(); self:Layout()
	end
	function client:announce(kind, d)
		d.kind, d.displayType = kind, env.Enum.EventToastDisplayType[kind]
		self.announced = d
		m:DisplayToast()
		-- Where the animation ends that lets it come in.
		m.currentDisplayingToast:SetAlpha(1)
		return m.currentDisplayingToast, m
	end

	-- ---------------------------------------------------------- friends button
	-- The game stacks it on ChatAlertFrame, as the lowest one.
	local friends = env.QuickJoinToastButton
	friends:SetSize(32, 32); put(friends, "BOTTOMLEFT", env.ChatAlertFrame, "BOTTOMLEFT")
	for _, t in ipairs({ friends.Toast, friends.Toast2 }) do
		t:SetSize(301, 32); at(t, "LEFT", friends, "RIGHT", -13, -1)
		t.Background = atlas(t, "quickjoin-toast-background", "BACKGROUND"); t.Background:SetAlpha(0)
		t.Text = at(words(t, "", { 0.8, 0.8, 0.8 }, 11), "LEFT", 18, 2); t.Text:SetSize(272, 11); t.Text:SetJustifyH("LEFT"); t.Text:SetAlpha(0)
		t.Line = at(atlas(t, "quickjoin-toast-lines", "OVERLAY", 280, 32), "CENTER", 0, 2); t.Line:SetAlpha(0)
	end
	function client:quickToast(text, second)
		local t = second and friends.Toast2 or friends.Toast
		t.Text:SetText(text); t.Text:SetAlpha(1); t.Background:SetAlpha(1)
		return t
	end
	client:remember(before)
end
