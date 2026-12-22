-- What the game writes over the world, built like Blizzard_UIErrorsFrame, ZoneText.xml, Blizzard_RaidWarning,
-- Blizzard_ActionStatus, Blizzard_MirrorTimer, Blizzard_SwingTimer and Blizzard_QueueStatusFrame.
-- client:place(zone, sub, info, kind): kind is a key of KINDS. client:warn(text, color), client:unwarn(). client:status(text).
-- client:breath(i, label, value, most). client:swing(hand, share, left, far). client:queue({ { title, status = ... } or { title, roles, need } }).
return function(Fake, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local KINDS = { friendly = { 0.1, 1, 0.1 }, hostile = { 1, 0.1, 0.1 }, contested = { 1, 0.7, 0 }, plain = { 1, 0.9294, 0.7607 } }
	local function atlas(frame, name, layer, w, h) local t = pic(frame, nil, layer, w, h); t:SetAtlas(name); return t end
	local function font(text, flags, size) text:SetFont("Fonts\\FRIZQT__.TTF", size, flags); return text end
	local function writer(w) for method, script in pairs({ SetValue = "OnValueChanged", SetMinMaxValues = "OnMinMaxChanged" }) do
		local real = w[method]
		w[method] = function(self, ...) real(self, ...); if self.scripts[script] then self.scripts[script](self, ...) end end
	end
	function w:GetMinMaxValues() return self.least, self.most end
	function w:GetValue() return self.value end
	return w end

	-- ---------------------------------------------------------------- errors
	local errs = at(child(env.UIParent, "Frame", "UIErrorsFrame", 512, 60), "TOP", 0, -122)
	errs:SetFrameStrata("DIALOG")
	errs.line = at(words(errs, "", { 1, 0.1, 0.1 }, 16), "TOP")
	for _, method in ipairs({ "SetFont", "GetFont", "SetShadowColor", "SetShadowOffset", "GetShadowOffset" }) do
		errs[method] = function(self, ...) return self.line[method](self.line, ...) end
	end
	function errs:AddMessage(text, r, g, b) self.line:SetText(text); self.line:SetTextColor(r, g, b) end

	-- ---------------------------------------------------------------- places
	local zone = at(child(env.UIParent, "Frame", "ZoneTextFrame", 128, 128), "TOP", 0, -128)
	local sub = at(child(env.UIParent, "Frame", "SubZoneTextFrame", 128, 128), "BOTTOM", 0, 512)
	local function line(frame, name, size, under)
		local f = font(words(frame, "", KINDS.plain, size, name), "OUTLINE, THICKOUTLINE", size); f:SetWidth(512); f:SetJustifyH("CENTER")
		return under and at(f, "TOP", env[under], "BOTTOM") or at(f, "CENTER")
	end
	line(zone, "ZoneTextString", 32); line(zone, "PVPInfoTextString", 22, "ZoneTextString")
	line(sub, "SubZoneTextString", 26, "ZoneTextString"); line(sub, "PVPArenaTextString", 22, "SubZoneTextString")
	zone:Hide(); sub:Hide()
	local kind, info = "plain", ""
	env.SetZoneText = function()
		local c = KINDS[kind]
		env.PVPInfoTextString:SetText(info); env.PVPInfoTextString:SetTextColor(unpack(c))
		env.ZoneTextString:SetTextColor(unpack(c)); env.SubZoneTextString:SetTextColor(unpack(c))
		env.SubZoneTextString:SetPoint("TOP", info == "" and env.ZoneTextString or env.PVPInfoTextString, "BOTTOM", 0, 0)
	end
	function client:place(name, part, about, how)
		kind, info = how or "plain", about or ""
		env.ZoneTextString:SetText(name); env.SubZoneTextString:SetText(part or "")
		env.SetZoneText(true); zone:Show(); sub:Show()
	end
	local follow = child(env.UIParent, "Frame", "AutoFollowStatus"); follow:SetAllPoints(env.UIParent); follow:Hide()
	at(words(follow, "", B.GOLD, 20, "AutoFollowStatusText"), "CENTER")
	function client:follow(text) env.AutoFollowStatusText:SetText(text); follow:Show() end

	-- -------------------------------------------------------------- warnings
	local raid = at(child(env.UIParent, "Frame", "RaidWarningFrame", 800, 100), "TOP", 0, -182)
	raid:SetFrameStrata("HIGH"); raid:Hide()
	local free, live = {}, {}
	function raid:AddMessage(text, color)
		local f = table.remove(free)
		if not f then f = words(self, "", B.GOLD, 20); f:SetWidth(800); f:SetJustifyH("CENTER"); f.SetTextHeight = function(s, size) s.height20 = size end end
		-- The text may be hidden from addons, so reading it is a mistake.
		f:SetText(text); f:SetTextColor(color[1], color[2], color[3]); f:SetTextHeight(20)
		f.GetText = function() error("read a hidden text") end
		f:Show(); live[#live + 1] = f
		for i, s in ipairs(live) do s:ClearAllPoints(); if i == 1 then s:SetPoint("TOP") else s:SetPoint("TOP", live[i - 1], "BOTTOM") end end
		self:Show()
		return f
	end
	function client:warn(text, color) raid:AddMessage(text, color or { 1, 0.28, 0 }); return live[#live] end
	function client:unwarn() for _, f in ipairs(live) do f:Hide(); free[#free + 1] = f end live = {}; raid:Hide() end

	local status = child(env.UIParent, "Frame", "ActionStatus"); status:SetAllPoints(env.UIParent); status:SetFrameStrata("TOOLTIP"); status:Hide()
	status.Text = at(words(status, "", B.GOLD, 16), "CENTER")
	function client:status(text) status.Text:SetText(text); status:Show(); return status end

	-- ---------------------------------------------------------------- breath
	local box = at(child(env.UIParent, "Frame", "MirrorTimerContainer", 206, 96), "TOP", 0, -100)
	box.mirrorTimers = {}
	for i = 1, 3 do
		local t = at(child(box, "Frame", nil, 206, 32), "TOP", 0, -32 * (i - 1)); box.mirrorTimers[i] = t; t:Hide()
		local bar = at(child(t, "StatusBar", nil, 195, 13), "TOP", 0, -2); t.StatusBar = writer(bar); bar:SetFrameLevel(t:GetFrameLevel())
		bar:SetStatusBarTexture("ui-castingbar-filling-standard")
		t.TextBorder = atlas(t, "ui-castingbar-textbox", "BACKGROUND"); atlas(t, "ui-castingbar-background", "BACKGROUND")
		t.Border = atlas(t, "ui-castingbar-frame", "OVERLAY")
		t.Text = words(t, "", B.WHITE, 10)
		at(t.Text, "TOPLEFT", bar, "BOTTOMLEFT"); at(t.Text, "BOTTOMRIGHT", t.TextBorder, "BOTTOMRIGHT", 0, 2)
	end
	function client:breath(i, label, value, most)
		local t = box.mirrorTimers[i]
		t.StatusBar:SetStatusBarTexture("ui-castingbar-filling-applyingcrafting")
		t.StatusBar:SetMinMaxValues(0, most); t.StatusBar:SetValue(value); t.Text:SetText(label); t:Show()
		return t
	end

	-- ---------------------------------------------------------------- swings
	for i, hand in ipairs({ "MainHand", "OffHand", "Ranged" }) do
		local s = at(child(env.UIParent, "Frame", "SwingTimer" .. hand .. "Frame", 213, 15), "BOTTOM", 0, 420 + 19 * i); s:Hide()
		s.Background, s.Border = atlas(s, "ui-swingtimerbar-background", "BACKGROUND"), atlas(s, "ui-swingtimerbar-frame", "BACKGROUND")
		local bar = child(s, "StatusBar"); s.StatusBar = bar
		at(bar, "TOPLEFT", 5, -4); at(bar, "BOTTOMRIGHT", -5, 4); bar:SetStatusBarTexture("ui-swingtimerbar-filling-" .. hand:lower())
		bar.Pip, bar.TypeLabelShadow = at(atlas(bar, "ui-swingtimerbar-pip", "OVERLAY", 6, 12), "RIGHT", bar:GetStatusBarTexture(), "RIGHT"), atlas(bar, "ui-swingtimerbar-textshadow-left", "OVERLAY")
		bar.TypeLabel = at(words(bar, ({ "Main Hand", "Off Hand", "Ranged" })[i], B.WHITE, 10), "LEFT", 10, 0)
		bar.TimeLabel = at(words(bar, "0.0", B.WHITE, 10), "RIGHT", -10, 0)
		function s:ApplyRangePresentation(far)
			for _, part in ipairs({ self.Background, self.Border, bar }) do part:SetAlpha(far and 0.4 or 1) end
			for _, label in ipairs({ bar.TypeLabel, bar.TimeLabel }) do label:SetTextColor(unpack(far and { 1, 0.125, 0.125 } or B.WHITE)) end
		end
	end
	function client:swing(hand, share, left, far)
		local s = env["SwingTimer" .. hand .. "Frame"]
		s:Show(); s.StatusBar:SetValue(share); s.StatusBar.TimeLabel:SetText(left); s:ApplyRangePresentation(far)
		return s
	end

	-- ----------------------------------------------------------------- queue
	local queue = env.QueueStatusFrame
	queue:SetSize(275, 50); at(queue, "TOPRIGHT", -260, -200); queue:SetFrameStrata("TOOLTIP"); queue:SetFrameLevel(5); queue:Hide()
	queue.NineSlice = child(queue); queue.NineSlice:SetAllPoints(queue); pic(queue.NineSlice, "Tooltip")
	local pool, list = {}, {}
	local ATLAS = { TANK = "UI-LFG-RoleIcon-Tank", HEALER = "UI-LFG-RoleIcon-Healer", DAMAGER = "UI-LFG-RoleIcon-DPS" }
	local function newEntry()
		local e = child(queue, "Frame", nil, 275, 150)
		e.Title = at(words(e, "", B.WHITE, 16), "TOPLEFT", 10, -10)
		e.Status = at(words(e), "TOPLEFT", e.Title, "BOTTOMLEFT"); e.SubTitle = at(words(e), "TOPLEFT", e.Title, "BOTTOMLEFT", 0, -5)
		for i = 1, 3 do e["RoleIcon" .. i] = at(atlas(e, "UI-LFG-RoleIcon-Generic", nil, 23, 23), "TOPRIGHT", -7 - 23 * (i - 1), -8) end
		e.TimeInQueue, e.AverageWait, e.ExtraText = words(e), words(e), words(e, "", { 0.5, 0.5, 0.5 }, 10)
		e.EntrySeparator = pic(e, "Color", nil, 267, 2); at(e.EntrySeparator, "TOPLEFT", 4, 0)
		for i, key in ipairs({ "TanksFound", "HealersFound", "DamagersFound" }) do
			local f = child(e, "Frame", nil, 40, 40); e[key] = f
			f.RoleIcon = atlas(f, "UI-LFG-RoleIcon-Generic"); f.Count = at(words(f, "", B.WHITE), "TOP", f, "BOTTOM", 0, -2)
			at(f, "TOP", e, "TOP", (i - 2) * 50, -55)
		end
		return e
	end
	function queue:Update()
		local high = 4
		for i, d in ipairs(list) do
			local e = pool[i] or newEntry(); pool[i] = e
			e:ClearAllPoints(); e:SetPoint("TOP", 0, 4 - high); e:Show()
			e.EntrySeparator:SetShown(i > 1)
			e.Title:SetText(d[1]); e.Status:SetText(d.status or ""); e.SubTitle:SetText(d.sub or "")
			e.Status:SetShown(not d.need); e.ExtraText:Hide(); e.AverageWait:Hide()
			for n = 1, 3 do local role = d.roles and d.roles[n]; e["RoleIcon" .. n]:SetShown(role ~= nil); if role then e["RoleIcon" .. n]:SetAtlas(ATLAS[role]) end end
			for key, role in pairs({ TanksFound = "TANK", HealersFound = "HEALER", DamagersFound = "DAMAGER" }) do
				e[key]:SetShown(d.need ~= nil)
				if d.need then e[key].RoleIcon:SetAtlas(ATLAS[role] .. (d.need[role] > 0 and "-Disabled" or "")); local most = role == "DAMAGER" and 3 or 1; e[key].Count:SetText(most - d.need[role] .. "/" .. most) end
			end
			local tall = d.need and 150 or 64
			e.TimeInQueue:ClearAllPoints(); at(e.TimeInQueue, "TOPLEFT", 10, -tall + 24); e.TimeInQueue:SetText("Time in queue: 4 Min")
			e:SetHeight(tall); high = high + tall
		end
		for i = #list + 1, #pool do pool[i]:Hide() end
		self:SetHeight(high)
	end
	function client:queue(all) list = all; queue:Show(); queue:Update(); return queue, pool end

	-- ---------------------------------------------------------------- stunned and silenced
	local loss = at(child(env.UIParent, "Frame", "LossOfControlFrame", 256, 58), "CENTER"); loss:Hide()
	loss.blackBg, loss.RedLineTop, loss.RedLineBottom = pic(loss, "Loc-ShadowBG"), pic(loss, "Loc-RedLine"), pic(loss, "Loc-RedLine")
	loss.Icon = at(pic(loss, nil, "ARTWORK", 48, 48), "CENTER")
	loss.AbilityName = at(words(loss, "", { 1, 0.82, 0 }, 22), "CENTER")
	loss.Cooldown = child(loss, "Cooldown", nil); loss.Cooldown:SetAllPoints(loss.Icon)
	loss.Cooldown.swipe, loss.Cooldown.swipeColor = false, false
	loss.TimeLeft = child(loss, "Frame", nil, 200, 20)
	loss.TimeLeft.NumberText = at(words(loss.TimeLeft, "8.8", B.WHITE, 20), "LEFT")
	loss.TimeLeft.SecondsText = at(words(loss.TimeLeft, "seconds", B.WHITE, 20), "LEFT", loss.TimeLeft, "CENTER", -64, 0)
	function loss:SetUpDisplay(_, data)
		self.AbilityName:SetText(data.displayText); self.Icon:SetTexture(data.iconTexture)
		self.TimeLeft.NumberText:SetText(data.timeRemaining)
		local wide = self.AbilityName:GetWidth()
		local longest = math.max(wide, self.TimeLeft.NumberText:GetStringWidth() + 6 + self.TimeLeft.SecondsText:GetStringWidth())
		local x = (wide - longest) / 2 + 27
		self.AbilityName:SetPoint("CENTER", x, 11); self.Icon:SetPoint("CENTER", -((6 + longest) / 2), 0)
		self.TimeLeft:SetPoint("CENTER", x + (200 - wide) / 2, -12)
		self:Show()
	end
	function client:hold(text, left) loss:SetUpDisplay(true, { displayText = text, iconTexture = "Interface\\Icons\\INV_Misc_QuestionMark", timeRemaining = left }); return loss end

	-- ---------------------------------------------------------------- bubbles that explain
	local ROTATE = { Down = 1, Left = 2, Up = 3, Right = 4 }
	local SPOT = { Down = { "BOTTOMLEFT", 35, -5 }, Up = { "TOPLEFT", 35, 5 }, Left = { "LEFT", -5, 0 }, Right = { "RIGHT", 5, 0 } }
	local tips = {}
	env.HelpTip = { ArrowRotation = ROTATE, framePool = { EnumerateActive = function()
		local active = {}
		for _, t in ipairs(tips) do if t:IsShown() then active[t] = true end end
		return pairs(active)
	end } }
	local function newTip()
		local t = child(env.UIParent, "Frame", nil, 226, 10); t:Hide()
		t.BG, t.GlowTop = pic(t, "Color"), pic(t, "HelpPlate")
		t.BG:SetAllPoints(t); t.GlowTop:SetSize(226, 8)
		t.Text = at(words(t, "", B.WHITE), "LEFT", 15, 1); t.Text:SetWidth(190)
		t.Arrow = child(t, "Frame", nil, 61, 61); t.Arrow.Arrow, t.Arrow.Glow = pic(t.Arrow, "HelpPlate"), pic(t.Arrow, "HelpPlate")
		t.CloseButton = at(child(t, "Button", nil, 18, 18), "TOPRIGHT", -2, -2); t.CloseButton.Texture = pic(t.CloseButton, "X")
		t.OkayButton = at(child(t, "Button", nil, 110, 22), "BOTTOM", 0, 12); t.OkayButton:SetText("Got it"); t.OkayButton:Hide()
		function t:RotateArrow(way) self.Arrow.rotation = way end
		function t:ApplyText() self.Text:SetText(self.info.text); self.Text:SetTextColor(1, 1, 1) end
		function t:MatchesSystem(system) return self.info.system == system end
		tips[#tips + 1] = t
		return t
	end
	function env.HelpTip:Show(parent, info)
		local t
		for _, one in ipairs(tips) do if not one:IsShown() then t = one end end
		t = t or newTip()
		t.info = info
		t:ClearAllPoints(); t:SetPoint("CENTER", parent, "CENTER", info.x or 0, info.y or 0)
		t:RotateArrow(ROTATE[info.way]); t.Arrow:ClearAllPoints(); t.Arrow:SetPoint("CENTER", t, unpack(SPOT[info.way]))
		t:ApplyText(); t.OkayButton:SetShown(info.button or false); t.CloseButton:SetShown(not info.button)
		t:SetHeight(31 + (info.button and 30 or 0) + t.Text:GetHeight()); t:Show()
		return true
	end
	function client:explain(text, way, more)
		local info = more or {}; info.text, info.way = text, way
		env.HelpTip:Show(env.UIParent, info)
		for _, t in ipairs(tips) do if t.info == info then return t end end
	end
	client:remember(before)
end
