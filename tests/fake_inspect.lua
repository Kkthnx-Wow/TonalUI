-- The game's inspect window, built like Blizzard_InspectUI on Forever. The game loads it only when
-- someone is inspected: client:inspect(page, data) loads it the first time, then shows the page.
-- data: { far = true when too far away to draw, guild = name or nil, gear = { [slot id] = { icon, r, g, b } } }.
return function(Fake, client, env, options)
	local GOLD = { 1, 0.82, 0 }
	local function at(w, ...) w:SetPoint(...); return w end
	local function child(parent, kind, name, width, height)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		f:SetSize(width or 1, height or 1)
		return f
	end
	local function picture(frame, name, layer, width, height, level)
		local t = frame:CreateTexture(nil, layer or "ARTWORK", nil, level)
		t:SetAtlas(name)
		if width then t:SetSize(width, height) else t:SetAllPoints(frame) end
		return t
	end
	local function words(frame, text, size, color)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		return f
	end

	-- Callbacks for game addons that load later.
	local waiting = {}
	env.EventUtil = env.EventUtil or {}
	env.EventUtil.ContinueOnAddOnLoaded = env.EventUtil.ContinueOnAddOnLoaded or function(name, fn)
		waiting[name] = waiting[name] or {}
		table.insert(waiting[name], fn)
	end

	local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0",
		"Trinket1", "MainHand", "SecondaryHand", "Ranged" }
	local gear, guild, far = {}, nil, false

	local function load()
		local window = child(env.UIParent, "Frame", "InspectFrame", 338, 424)
		at(window, "TOPLEFT", 16, -116)
		window:SetFrameLevel(10)
		window:Hide()
		window.NineSlice = child(window)
		window.NineSlice:SetAllPoints(window)
		picture(window.NineSlice, "UI-Frame-Metal")
		window.Bg = at(picture(window, "UI-Background-Rock", "BACKGROUND", 334, 401), "TOPLEFT", 2, -21)
		window.TopTileStreaks = at(picture(window, "_UI-Frame-TopTileStreaks", "BACKGROUND", 330, 43), "TOPLEFT", 6, -21)
		window.PortraitContainer = child(window)
		at(window.PortraitContainer, "TOPLEFT")
		window.PortraitContainer:SetFrameLevel(400)
		window.PortraitContainer.portrait = at(picture(window.PortraitContainer, "Icon2", "OVERLAY", 62, 62), "TOPLEFT", -5, 7)
		window.PortraitContainer.CircleMask = window.PortraitContainer:CreateMaskTexture()
		window.PortraitContainer.CircleMask:SetTexture("CircleMask")
		window.PortraitContainer.CircleMask:SetAllPoints(window.PortraitContainer.portrait)
		window.PortraitContainer.portrait:AddMaskTexture(window.PortraitContainer.CircleMask)
		window.TitleContainer = child(window, nil, nil, 1, 20)
		at(window.TitleContainer, "TOPLEFT", 58, -1); at(window.TitleContainer, "TOPRIGHT", -24, -1)
		window.TitleContainer:SetFrameLevel(510)
		window.TitleContainer.TitleText = words(window.TitleContainer, "Torvald", 12, { 1, 1, 1 })
		at(window.TitleContainer.TitleText, "TOP", 0, -5)
		window.CloseButton = client.windowButton(window, "InspectFrameCloseButton", 28, 28)
		at(window.CloseButton, "TOPRIGHT", 0, 3)
		window.CloseButton:SetFrameLevel(510)
		local inset = child(window, "Frame", "InspectFrameInset")
		window.Inset = inset
		at(inset, "TOPLEFT", 4, -60); at(inset, "BOTTOMRIGHT", -6, 4)
		inset.Bg = picture(inset, "UI-Background-Marble", "BACKGROUND", nil, nil, -5)
		inset.NineSlice = child(inset)
		inset.NineSlice:SetAllPoints(inset)
		picture(inset.NineSlice, "InsetFrame")

		-- The side tabs: gear, PvP and guild. The game sets icon size and crop on each check.
		window.ModeTabs = at(child(window, "Frame", "InspectUITabs", 64, 384), "TOPLEFT", window, "TOPRIGHT", 0, -30)
		window.ModeTabs.Tabs = {}
		for i, key in ipairs({ "CharacterTab", "PvPTab", "GuildTab" }) do
			local tab = child(window.ModeTabs, "Frame", "InspectFrameModeTab" .. i, 64, 55)
			tab.Background = picture(tab, "common-sidetab", "BACKGROUND")
			tab.Icon = at(picture(tab, "Icon" .. i, "ARTWORK", 50, 50), "CENTER", -4, 0)
			tab.SelectedTexture = picture(tab, "common-sidetab-selected", "OVERLAY")
			tab.TabGlow = picture(tab, "common-sidetab-glow", "OVERLAY")
			tab.HighlightTexture = picture(tab, "common-sidetab-hover", "HIGHLIGHT")
			function tab:GetID() return i end
			function tab:SetChecked(on)
				self.SelectedTexture:SetShown(on)
				self.Icon:SetSize(50, 50); self.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
			end
			tab:SetScript("OnMouseUp", function() client:inspectPage(i) end)
			window.ModeTabs.Tabs[i], window.ModeTabs[key] = tab, tab
			at(tab, "TOPLEFT", window.ModeTabs, "TOPLEFT", 0, -(i - 1) * 55)
		end
		function window:UpdateTabs() self.ModeTabs.GuildTab:SetShown(guild ~= nil) end

		-- ------------------------------------------------------------- gear
		local doll = child(window, "Frame", "InspectPaperDollFrame")
		doll:SetAllPoints(window)
		doll.LevelTextWrapper = at(child(doll, "Frame", nil, 220, 18), "TOP", 0, -40)
		env.InspectLevelText = at(words(doll.LevelTextWrapper, "Level 60 |cffc69b6dWarrior|r", 14), "TOP")
		doll.ViewButton = client.windowButton(doll, nil, 160, 22)
		at(doll.ViewButton, "TOP", 0, -39)
		doll.ViewButton:Hide()
		local model = at(child(doll, "PlayerModel", "InspectModelFrame", 231, 320), "TOPLEFT", 52, -66)
		for _, key in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight" }) do model[key] = picture(model, "room", "BACKGROUND") end
		model.BackgroundOverlay = picture(model, "shade", "BORDER")
		model.BackgroundOverlay:SetAlpha(0.85)
		for _, key in ipairs({ "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Left", "Right", "Top", "Bottom" }) do picture(model, "Char-Inner-" .. key, "OVERLAY", 10, 10) end
		local controls = at(child(model, "Frame", "InspectModelFrameControlFrame", 112, 23), "TOP", 0, -2)
		model.controlFrame = controls
		for _ = 1, 3 do picture(controls, "UI-ModelControlPanel", "BACKGROUND", 23, 23) end
		local before
		for _, key in ipairs({ "ZoomInButton", "ZoomOutButton", "PanButton", "RotateLeftButton", "RotateRightButton", "RotateResetButton" }) do
			local b = client.windowButton(controls, "InspectModelFrameControlFrame" .. key, 18, 18)
			b.bg, b.icon = picture(b, "UI-ModelControlPanel", "BACKGROUND", 16, 16), picture(b, "UI-ModelControlPanel", "ARTWORK", 16, 16)
			if before then at(b, "LEFT", before, "RIGHT") else at(b, "LEFT", 2, 0) end
			before = b
		end
		controls:Hide()
		env.InspectFaction = at(picture(doll, "Alliance-Logo", "OVERLAY", 256, 256), "CENTER", 0, -10)
		env.InspectFaction:Hide()

		local items = child(doll, "Frame", "InspectPaperDollItemsFrame")
		items:SetAllPoints(doll)
		env.INSPECTPAPERDOLLFRAME_SLOTS = {}
		local made = {}
		for i, name in ipairs(SLOTS) do
			local slotName = "Inspect" .. name .. "Slot"
			env.INSPECTPAPERDOLLFRAME_SLOTS[i] = slotName
			local b = client.windowButton(items, slotName, 37, 37)
			b:SetFrameLevel(100)
			function b:GetID() return i end
			b.icon, b.IconBorder = picture(b, "EmptySlot", "BORDER"), picture(b, "WhiteIconFrame", "OVERLAY")
			b.IconBorder:Hide()
			b.Count = at(words(b, "", 12, { 1, 1, 1 }), "BOTTOMRIGHT", -5, 2)
			b.BorderFrame = at(child(b), "CENTER")
			at(picture(b.BorderFrame, "UI-Character-Info-GearSlot", "BACKGROUND", 46, 46), "CENTER")
			b:GetNormalTexture():SetSize(64, 64)
			b.backgroundTextureName = "Slot" .. name
			made[i] = b
			if i == 1 then at(b, "TOPLEFT", inset, "TOPLEFT", 4, -2)
			elseif i == 9 then at(b, "TOPRIGHT", inset, "TOPRIGHT", -4, -2)
			elseif i == 17 then at(b, "BOTTOMLEFT", doll, "BOTTOMLEFT", 108, 16)
			elseif i > 17 then at(b, "TOPLEFT", made[i - 1], "TOPRIGHT", 5, 0)
			else at(b, "TOPLEFT", made[i - 1], "BOTTOMLEFT", 0, -4) end
		end
		env.InspectPaperDollItemSlotButton_Update = function(b)
			local item = gear[b:GetID()]
			if item then
				b.icon:SetTexture(item[1])
				b.hasItem = 1
				b.IconBorder:SetVertexColor(item[2] or 1, item[3] or 1, item[4] or 1)
				b.IconBorder:SetShown(item[2] ~= nil)
			else
				b.icon:SetTexture(b.backgroundTextureName)
				b.IconBorder:Hide()
				b.hasItem = nil
			end
			b:GetNormalTexture():SetAlpha(1)
		end

		-- ------------------------------------------------------------- PvP
		local honor = child(window, "Frame", "InspectPVPFrame")
		honor:SetAllPoints(window)
		honor:Hide()
		honor.SeasonTimerField = words(honor, "")
		honor.SeasonTimerField:Hide()
		local info = child(honor, "Frame")
		honor.MainInfoFrame = info
		at(info, "TOPLEFT", inset, "TOPLEFT", 4, -4); at(info, "BOTTOMRIGHT", inset, "BOTTOMRIGHT", -4, 4)
		info.CurrentSeasonField = at(words(info, "Season 1", 14), "TOP", 0, -20)
		info.CurrentRankField = at(words(info, "Rank 7: Knight", 16, { 1, 1, 1 }), "TOP", info.CurrentSeasonField, "BOTTOM", 0, 10 - 26)
		info.CurrentRankProgressField = at(words(info, "1200 / 2000"), "TOP", info.CurrentRankField, "BOTTOM", 0, -190)
		info.HonorableKillsField = at(words(info, "Honorable Kills"), "TOP", info.CurrentRankProgressField, "BOTTOM", 0, -8)
		info.LifetimeHKsField = at(words(info, "Lifetime: 412"), "TOP", info.HonorableKillsField, "BOTTOM", 0, -6)
		info.TodayHKsField = at(words(info, "Today: 3"), "TOP", info.LifetimeHKsField, "BOTTOM", 0, -6)
		info.Line = at(picture(info, "UI-Character-Info-Honor-LevelBG", "BACKGROUND", 200, 40), "BOTTOM", info.CurrentRankField, "BOTTOM", 0, -10)
		local dial = at(child(info, "Cooldown", nil, 139, 139), "TOP", 0, -90)
		info.RankProgressBarDisplay = dial
		at(picture(dial, "UI-Character-Info-Honor-Bar-BG-Glow", "BACKGROUND", 250, 265), "CENTER")
		dial.Background = at(picture(dial, "UI-Character-Info-Honor-Bar-BG-Alliance", "BACKGROUND", 104, 104), "CENTER")
		dial.Bar = at(picture(dial, "UI-Character-Info-Honor-Bar", "BORDER", 212, 188), "CENTER")
		dial.FactionBadge = at(picture(dial, "Icon6", "ARTWORK", 65, 76), "CENTER")
		-- As the game fills it: the sign of the faction without a rank, else the badge of the rank.
		function dial:UpdateFactionBadge(rank)
			local faction = env.UnitFactionGroup(window.unit)
			self.FactionBadge:SetAtlas("UI-Character-Info-Honor-Icon-" .. (rank and rank > 0 and rank or faction))
			self.FactionBadge:SetSize(72, 84)
		end
		local rank = at(child(dial, "Button", nil, 36, 36), "BOTTOM", 0, -1)
		dial.NextRewardLevel = rank
		rank.IconCover, rank.RingBorder = at(picture(rank, "cover", "BACKGROUND", 36, 36), "CENTER"), at(picture(rank, "UI-Character-Info-Honor-RewardRing", "BORDER", 48, 48), "CENTER")
		rank.LevelLabel = at(words(rank, "7", 16), "CENTER")

		-- ------------------------------------------------------------- guild
		local page = child(window, "Frame", "InspectGuildFrame")
		page:SetAllPoints(window)
		page:Hide()
		env.InspectGuildFrameBG = at(picture(page, "GuildInspect-BG", "BACKGROUND", 321, 334), "TOPLEFT", inset, "TOPLEFT", 4, -4)
		env.InspectGuildFrameBanner = at(picture(page, "GuildInspect-Banner", "BACKGROUND", 118, 144, 1), "TOPLEFT", inset, "TOPLEFT", 104, -4)
		env.InspectGuildFrameBannerBorder = at(picture(page, "GuildInspect-BannerBorder", "BACKGROUND", 118, 144, 2), "TOPLEFT", env.InspectGuildFrameBanner)
		env.InspectGuildFrameTabardLeftIcon = at(picture(page, "Tabard-Left", "ARTWORK", 50, 125), "TOPLEFT", env.InspectGuildFrameBanner, "TOPLEFT", 10, -1)
		env.InspectGuildFrameTabardRightIcon = at(picture(page, "Tabard-Right", "ARTWORK", 50, 125), "LEFT", env.InspectGuildFrameTabardLeftIcon, "RIGHT", -1, 0)
		page.guildName = at(words(page, "", 16), "TOP", page, "CENTER", 0, -18)
		page.guildName:SetWidth(300)
		page.guildLevel = at(words(page, ""), "TOP", page.guildName, "BOTTOM", 0, -5)
		page.guildNumMembers = at(words(page, ""), "TOP", page.guildLevel, "BOTTOM", 0, -110)

		local pages = { doll, honor, page }
		function client:inspectPage(n)
			for i, p in ipairs(pages) do p:SetShown(i == n) end
			for i, tab in ipairs(window.ModeTabs.Tabs) do tab:SetChecked(i == n) end
			-- The guild page shows the bar of buttons, so the inset ends higher.
			inset:SetPoint("BOTTOMRIGHT", -6, n == 3 and 26 or 4)
			if n == 1 then
				-- Too far away: the sign of the faction in place of the model.
				model:SetShown(not far); env.InspectFaction:SetShown(far)
				env.InspectFaction:SetTexture("Interface\\Timer\\" .. (env.UnitFactionGroup(window.unit) == "Horde" and "Horde" or "Alliance") .. "-Logo")
				if far then doll:GetScript("OnShow")(doll) end
				for _, b in ipairs(made) do env.InspectPaperDollItemSlotButton_Update(b) end
				env.SetPaperDollBackground(model, window.unit)
			elseif n == 3 then
				page.guildName:SetText(guild or "")
				page.guildLevel:SetText("Alliance guild")
				page.guildNumMembers:SetText("42 members")
			end
		end
		for _, fn in ipairs(waiting.Blizzard_InspectUI or {}) do fn() end
		waiting.Blizzard_InspectUI = nil
	end

	function client:inspect(page, data)
		data = data or {}
		gear, guild, far = data.gear or {}, data.guild, data.far or false
		if not env.InspectFrame then load() end
		env.InspectFrame.unit = data.unit or "target"
		env.InspectFrame:Show()
		env.InspectFrame:UpdateTabs()
		self:inspectPage(page or 1)
		return env.InspectFrame
	end
end
