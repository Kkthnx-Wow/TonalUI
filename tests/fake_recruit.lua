-- The windows of Recruit a Friend, built like Blizzard_RecruitAFriend/RecruitAFriendFrame.
-- client:rewards({ { icon, months, claimed, can, time } }, versions, chosen). client:recruitment({ url, used, uses } or nil, full).
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local GREEN, GRAY, RED, BLUE, PURPLE = { 0.1, 1, 0.1 }, { 0.5, 0.5, 0.5 }, { 1, 0.1, 0.1 }, { 0, 0.8, 1 }, { 0.64, 0.21, 0.93 }
	local function border(w) w.Border = child(w); w.Border:SetAllPoints(w); w.Border:SetFrameLevel(w:GetFrameLevel()); for _ = 1, 9 do pic(w.Border, "DiamondMetal", "BORDER") end end
	local function pool(make)
		local p = { free = {}, live = {} }
		function p:Acquire() local f, from = table.remove(self.free), #client.widgets; if not f then f = make(); client:remember(from) end self.live[f] = true; f:ClearAllPoints(); return f end
		function p:ReleaseAll() for f in pairs(self.live) do f:Hide(); self.free[#self.free + 1] = f end self.live = {} end
		function p:EnumerateActive() return pairs(self.live) end
		return p
	end
	local function holder(parent, text, width, height, color, size)
		local f = child(parent, nil, nil, width, height)
		f.Text = at(words(f, text, color, size), "CENTER"); f.Text:SetWidth(width)
		return f
	end

	-- The game loads it at the start.
	local wait = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn) if name == "Blizzard_RecruitAFriend" then fn() else wait(name, fn) end end

	-- ------------------------------------------------------------ rewards
	local w = at(child(env.UIParent, "Frame", "RecruitAFriendRewardsFrame", 400, 460), "TOP", 0, -135)
	w:SetFrameStrata("DIALOG"); w:SetFrameLevel(5); w:Hide()
	w.Background = at(pic(w, "Parchment", "BACKGROUND", 380, 441), "CENTER")
	for _, key in ipairs({ "TopLeft", "TopRight", "BottomRight", "BottomLeft" }) do w["Bracket_" .. key] = at(pic(w, "Bracket", "BACKGROUND", 40, 40, 1), key:upper(), w.Background, key:upper()) end
	w.Watermark = at(pic(w, "Watermark", "BACKGROUND", 100, 100, 1), "BOTTOMRIGHT", -33, 28)
	w.Title = at(holder(w, "Recruit A Friend Rewards", 350, 20), "TOP", w.Background, "TOP", 0, -27)
	w.Description = at(holder(w, "", 330, 40, B.WHITE, 10), "TOP", w.Title, "BOTTOM", 0, -8)
	border(w)
	w.CloseButton = at(client.windowButton(w, nil, 24, 24), "TOPRIGHT", -7, -7)
	local claim = at(B.button(w, nil, "Claim Reward", 140, 22), "BOTTOM", 0, 22); w.ClaimLegacyRewardsButton = claim; claim:Hide()
	claim.YellowGlow = child(claim); claim.YellowGlow:SetAlpha(0); at(claim.YellowGlow, "LEFT", -12, 0); at(claim.YellowGlow, "RIGHT", 12, 0)
	for _, key in ipairs({ "Left", "Right", "Middle" }) do claim.YellowGlow[key] = pic(claim.YellowGlow, "yellowGlow") end
	w.VersionInfoButton = at(client.windowButton(w, nil, 48, 48), "BOTTOMRIGHT", -10, 10)
	w.rewardPool = pool(function()
		local f = child(w, nil, nil, 36, 36)
		local b = at(client.windowButton(f, nil, 36, 36), "LEFT"); f.Button = b
		b:GetNormalTexture():Hide()
		b.Icon, b.IconBorder = pic(b), pic(b, "WhiteIconFrame", "OVERLAY", nil, nil, 1)
		b.IconOverlay = pic(b, "Color", "OVERLAY", nil, nil, 2); b.CheckMark = at(pic(b, "Checkmark", "OVERLAY", 20, 18, 3), "BOTTOMLEFT")
		f.Months = at(child(f, nil, nil, 150, 12), "LEFT", b, "RIGHT", 7, 0)
		f.Months.Text = at(words(f.Months, ""), "CENTER"); f.Months.Text:SetSize(150, 12); f.Months.Text:SetJustifyH("LEFT")
		return f
	end)
	w.rewardTabPool = pool(function()
		local t = client.windowButton(w, nil, 32, 32, "CheckButton")
		t.Tab = at(pic(t, "SpellBook-SkillLineTab", "BORDER", 64, 64), "TOPLEFT", -3, 11)
		t.Icon = pic(t); t.BorderGlow = pic(t, "CheckButtonHilight", "OVERLAY"); t.BorderGlow:SetAlpha(0)
		t:GetNormalTexture():Hide()
		return t
	end)
	local list, versions, chosen
	function w:SetUpTabs()
		self.rewardTabPool:ReleaseAll()
		if versions < 2 then return end
		local last
		for i = 1, versions do
			local t = self.rewardTabPool:Acquire()
			if last then at(t, "TOPLEFT", last, "BOTTOMLEFT", 0, -17) else at(t, "TOPLEFT", self, "TOPRIGHT", -3, -35) end
			t.Icon:SetAtlas("recruitafriend_v" .. i .. "_tab_icon"); t:SetChecked(i == chosen); t:Show(); last = t
		end
	end
	function w:Refresh()
		self.Background:SetAtlas("RecruitAFriend_RewardPane_Parchment_Generic"); self.Watermark:SetAtlas("watermark")
		self.Description.Text:SetText("Recruit friends and earn a reward for every month they play.")
		self.rewardPool:ReleaseAll()
		local last
		for i, d in ipairs(list) do
			local f, right = self.rewardPool:Acquire(), 1 + (#list - 1) / 2
			if i == 1 then at(f, "TOPLEFT", self.Background, "TOPLEFT", 34, -98)
			elseif i == right then at(f, "TOPLEFT", self.Background, "TOPLEFT", 195, -98)
			elseif i == #list then at(f, "BOTTOM", self.Background, "BOTTOM", -60, 44)
			else at(f, "TOPLEFT", last, "BOTTOMLEFT", 0, -9) end
			local b, locked = f.Button, not d.claimed and not d.can
			b.Icon:SetTexture(d[1]); b.Icon:SetDesaturated(locked); b.IconOverlay:SetShown(locked); b.CheckMark:SetShown(d.claimed or false)
			b.IconBorder:SetDesaturated(locked)
			local c = locked and B.WHITE or d.time and BLUE or PURPLE
			b.IconBorder:SetVertexColor(c[1], c[2], c[3])
			f.Months.Text:SetTextColor(unpack(d.claimed and GREEN or d.can and B.WHITE or GRAY)); f.Months.Text:SetText(d[2])
			f:Show(); last = f
		end
		claim:SetShown(chosen < versions)
		self:SetSize(400, 460)
	end
	w:SetScript("OnShow", function(self) self:Refresh() end)
	function client:rewards(rows, many, open)
		w:Hide()
		list, versions = rows, many or 1
		chosen = open or versions
		w:SetUpTabs(); w:Show()
		return w
	end

	-- --------------------------------------------------------- the link
	local r = at(child(env.UIParent, "Frame", "RecruitAFriendRecruitmentFrame", 600, 275), "TOP")
	r:SetFrameStrata("DIALOG"); r:SetFrameLevel(5); r:Hide()
	local function line(key, text, color, size, width) r[key] = words(r, text, color, size); r[key]:SetWidth(width); return r[key] end
	at(line("Title", "Recruitment", B.WHITE, 16, 400), "TOP", 0, -40)
	at(line("Description", "", B.GOLD, 14, 450), "TOP", r.Title, "BOTTOM", 0, -30)
	at(line("FactionAndRealm", "", B.WHITE, 12, 450), "TOP", r.Description, "BOTTOM", 0, -20)
	at(line("InfoText1", "", GRAY, 12, 400), "BOTTOM", 0, 55)
	at(line("InfoText2", "", B.WHITE, 12, 400), "TOP", r.InfoText1, "BOTTOM", 0, -10)
	border(r)
	r.CloseButton = at(client.windowButton(r, nil, 24, 24), "TOPRIGHT", -5, -5)
	local make = at(B.button(r, nil, "Generate Link", 165, 21), "BOTTOMRIGHT", -20, 80); r.GenerateOrCopyLinkButton = make
	local box = at(child(r, "EditBox", nil, 370, 32), "RIGHT", make, "LEFT", -10, 1); r.EditBox = box
	box:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
	for _, key in ipairs({ "Left", "Right", "Middle" }) do box[key] = pic(box, "Common-Input-Border", "BACKGROUND") end
	box.Instructions = words(box, "No active link", GRAY, 11); at(box.Instructions, "LEFT"); at(box.Instructions, "RIGHT"); box.Instructions:SetJustifyH("LEFT")
	function r:UpdateRecruitmentInfo(link, full)
		self.Description:SetText("Send this link to your friends. Up to 4 of them can use it in 30 days.")
		self.FactionAndRealm:SetText("New recruits will be Horde")
		box.Instructions:SetShown(link == nil); box:SetText(link and link.url or "")
		self.InfoText1:SetShown(full or link ~= nil); self.InfoText2:SetShown(link ~= nil and not full)
		if full then self.InfoText1:SetText("You have 10 of 10 recruits"); self.InfoText1:SetTextColor(unpack(RED))
		elseif link then
			self.InfoText1:SetText("The link expires 14/1/27"); self.InfoText1:SetTextColor(1, 1, 1)
			self.InfoText2:SetText(link.used .. "/" .. link.uses .. " uses"); self.InfoText2:SetTextColor(unpack(link.used < link.uses and B.WHITE or RED))
		end
		make:SetText(link and "Copy Link" or "Generate Link"); make:SetEnabled(not full and (not link or link.used < link.uses))
	end
	function client:recruitment(link, full) r:UpdateRecruitmentInfo(link, full); r:Show(); return r end
	client:remember(before)
end
