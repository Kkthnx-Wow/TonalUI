-- The game's world map with its quest log, built like Blizzard_WorldMap and the quest log of
-- Blizzard_UIPanels_Game on Forever. Call client:worldMap() before the addon is loaded: the parts
-- of quests are shared with other windows of the game, so they only stand in where asked for.
-- client:quests{ { head = "Zone", collapsed = true }, { "Title", tracked = true, steps = { "0/8" } } },
-- client:showQuest{ objectives = { "a", { "b", done = true } }, rewards = { { "Icon1", r, g, b } } },
-- client:popupQuest(quest), client:offerQuest(quest) for the window of someone who offers it.
return function(Fake, client, env, options)
	local GOLD, PAPER = { 1, 0.82, 0 }, { 0.18, 0.12, 0.06 }
	local function color(r, g, b) return { GetRGB = function() return r, g, b end } end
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
	-- A font string that remembers its font object, as the quest texts need.
	local function words(frame, text, size, tint)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		local font, set = { file = f.font, size = f.fontSize }, f.SetFont
		f.object = font
		function f:SetFont(...) self.object = nil; return set(self, ...) end
		function f:GetFontObject() return self.object end
		function f:SetFontObject(new) set(self, new.file, new.size); self.object = new end
		-- The game's fonts throw a shadow.
		f.shadow = { 1, -1 }
		function f:SetShadowOffset(x, y) self.shadow = { x, y } end
		function f:GetShadowOffset() return unpack(self.shadow) end
		f:SetText(text or "")
		f:SetTextColor(unpack(tint or GOLD))
		return f
	end
	local function button(parent, width, height, text, key)
		local b = client.windowButton(parent, nil, width, height)
		if key then b[key] = b.words end
		b:SetText(text or "")
		return b
	end
	-- UIPanelButtonTemplate
	local function panelButton(parent, width, height, text)
		local b = button(parent, width, height, text)
		b.Left, b.Right, b.Middle = picture(b, "left", "BACKGROUND"), picture(b, "right", "BACKGROUND"), picture(b, "middle", "BACKGROUND")
		return b
	end
	local function scrollFrame(parent, name, child_)
		local f = child(parent, "ScrollFrame", name)
		f.ScrollBar = child(f, "Frame", nil, 8, 100)
		local bar = f.ScrollBar
		at(bar, "TOPLEFT", f, "TOPRIGHT", 8, 0); at(bar, "BOTTOMLEFT", f, "BOTTOMRIGHT", 8, 0)
		bar.Track = child(bar, "Frame", nil, 8, 80)
		at(bar.Track, "TOP", 0, -10); at(bar.Track, "BOTTOM", 0, 10)
		picture(bar.Track, "track")
		bar.Track.Thumb = at(child(bar.Track, "Button", nil, 8, 30), "TOP")
		picture(bar.Track.Thumb, "thumb")
		bar.Back, bar.Forward = child(bar, "Button"), child(bar, "Button")
		picture(bar.Back, "up"); picture(bar.Forward, "down")
		local content = child(f, "Frame", nil, 298, 400)
		f[child_] = content
		f:SetScrollChild(content)
		return f
	end
	local function borderFrame(parent)
		local f = child(parent)
		at(f, "TOPLEFT", -3, 7); at(f, "BOTTOMRIGHT", 3, -6)
		f.Border, f.TopDetail = picture(f, "questlog-frame", "BORDER"), picture(f, "questlog-frame-filigree")
		return f
	end
	local function pool(make)
		local p = { active = {}, free = {} }
		function p:Acquire()
			local w = table.remove(self.free) or make()
			self.active[w] = true
			w:Show()
			return w
		end
		function p:ReleaseAll() for w in pairs(self.active) do w:Hide(); self.free[#self.free + 1] = w end; self.active = {} end
		function p:EnumerateActive() return pairs(self.active) end
		return p
	end
	-- PortraitFrameTemplate
	local function window(name, parent, width, height)
		local w = child(parent, "Frame", name, width, height)
		w.NineSlice = child(w)
		w.NineSlice:SetAllPoints(w)
		w.Bg, w.TopTileStreaks = picture(w, "rock", "BACKGROUND"), picture(w, "streaks", "BACKGROUND")
		w.PortraitContainer = at(child(w), "TOPLEFT")
		w.PortraitContainer.portrait = at(picture(w.PortraitContainer, "Icon1", "OVERLAY", 62, 62), "TOPLEFT", -5, 7)
		w.PortraitContainer.CircleMask = w.PortraitContainer:CreateMaskTexture()
		w.TitleContainer = child(w, nil, nil, 1, 20)
		at(w.TitleContainer, "TOPLEFT", 58, -1); at(w.TitleContainer, "TOPRIGHT", -24, -1)
		w.TitleContainer.TitleText = at(words(w.TitleContainer, "Map & Quest Log"), "TOP", 0, -5)
		w.CloseButton = at(button(w, 28, 28), "TOPRIGHT", 0, 3)
		return w
	end

	local function navigation(map)
		local bar = child(map)
		map.NavBar = bar
		at(bar, "TOPLEFT", map.TitleCanvasSpacerFrame, "TOPLEFT", 64, -25); at(bar, "BOTTOMRIGHT", map.TitleCanvasSpacerFrame, "BOTTOMRIGHT", -50, 9)
		picture(bar, "bar", "BACKGROUND")
		bar.InsetBorderLeft = picture(bar, "inset", "BORDER")
		bar.overlay = child(bar)
		bar.overlay:SetAllPoints(bar)
		picture(bar.overlay, "overlay", "OVERLAY")
		bar.overflow = at(button(bar, 44, 30), "LEFT")
		bar.overflow:Hide()
		bar.home = at(button(bar, 100, 30, "World", "text"), "LEFT")
		picture(bar.home, "ShadowOverlay-Left", "OVERLAY", 30, 30)
		bar.navList, bar.freeButtons = { bar.home }, {}
		function env.NavBar_AddButton(self, data)
			local b = table.remove(self.freeButtons)
			if not b then
				b = button(self, 80, 30, "", "text")
				b.text:ClearAllPoints(); at(b.text, "LEFT", 20, 0)
				b.arrowUp, b.arrowDown, b.selected = picture(b, "up", "OVERLAY"), picture(b, "down", "OVERLAY"), picture(b, "selected", "OVERLAY")
				local menu = at(button(b, 27, 31), "RIGHT", b, "TOPRIGHT", -2, -15)
				b.MenuArrowButton, menu.Art = menu, picture(menu, "SquareButtonTextures", "OVERLAY", 12, 12)
				menu.NormalTexture, menu.PushedTexture = menu:GetNormalTexture(), menu:GetPushedTexture()
				menu:SetScript("OnEnter", function(m) m.NormalTexture:SetAlpha(1); m.PushedTexture:SetAlpha(1) end)
			end
			b:SetText(data.name)
			b:SetWidth(b.text:GetStringWidth() + 53)
			b:SetPoint("LEFT", self.navList[#self.navList], "RIGHT")
			self.navList[#self.navList + 1] = b
			for i, each in ipairs(self.navList) do each:SetEnabled(i < #self.navList) end
			b:Show()
		end
	end

	local function overlays(map)
		local canvas = map.ScrollContainer
		local floor = at(button(map, 160, 25), "TOPLEFT", canvas, "TOPLEFT", 2, 0)
		floor.Background, floor.Arrow, floor.Text = picture(floor, "dropdown", "BACKGROUND"), picture(floor, "arrow", "OVERLAY", 20, 20), words(floor, "Floor 1")
		local filter = at(button(map, 32, 32), "LEFT", map.NavBar, "RIGHT", 10, -2)
		filter.Icon, filter.ResetButton = picture(filter, "common-dropdown-a-button"), at(button(filter, 23, 23), "CENTER", filter, "TOPRIGHT", -5, -7)
		filter:SetScript("OnMouseDown", function(self) self.Icon:SetAtlas("common-dropdown-a-button-pressed") end)
		local pin = at(button(map, 32, 32), "TOPLEFT", canvas, "TOPLEFT", 3, 0)
		for _, key in ipairs({ "Background", "Icon", "IconOverlay", "Border", "ActiveTexture" }) do pin[key] = picture(pin, key) end
		pin.ActiveTexture:Hide()
		function pin:SetActive(on) self.isActive = on; self.ActiveTexture:SetShown(on) end
		pin:SetScript("OnClick", function(self) self:SetActive(not self.isActive) end)
		local side = at(child(map, nil, nil, 32, 32), "BOTTOMRIGHT", canvas, "BOTTOMRIGHT", -2, 1)
		for _, key in ipairs({ "OpenButton", "CloseButton" }) do
			side[key] = at(button(side, 32, 32), "CENTER")
			picture(side[key], "MapCornerShadow-Right", "BACKGROUND", 40, 40)
		end
		side.OpenButton:Hide()
		-- The button for a spell on the map is protected.
		local action = child(map, "Frame", nil, 40, 40)
		picture(action, "spell")
		map.overlayFrames = { floor, filter, pin, action, map.NavBar, side }
		map.WorldMapTrackingOptionsButton, map.WorldMapTrackingPinButton, map.SidePanelToggle = filter, pin, side
	end

	-- ----------------------------------------------------------------- the list
	local function header(contents)
		local h = button(contents, 289, 22, "", "ButtonText")
		local fold = at(button(h, 16, 16), "RIGHT", -6, 0)
		h.CollapseButton, fold.Icon = fold, picture(fold, "common-button-list-minus")
		function h:CheckHighlightTitle(over) self.ButtonText:SetTextColor(unpack(over and { 1, 1, 1 } or { 0.5, 0.5, 0.5 })) end
		h:SetScript("OnEnter", function(self) self:CheckHighlightTitle(true) end)
		h:SetScript("OnLeave", function(self) self:CheckHighlightTitle(false) end)
		return h
	end
	local function title(contents)
		local r = button(contents, 290, 40)
		r:GetNormalTexture():SetTexture(nil)
		r.Text, r.TagText = at(words(r, ""), "TOPLEFT", 31, -8), words(r, "")
		r.TagTexture, r.StorylineTexture, r.TaskIcon = picture(r, "tag", nil, 18, 18), picture(r, "story", nil, 20, 20), picture(r, "task", nil, 18, 18)
		r.HighlightTexture = picture(r, "questlog-quest-glow-yellow", "BORDER")
		r.HighlightTexture:Hide()
		r.Checkbox = at(child(r, "Frame", nil, 14, 14), "TOPRIGHT", 0, -8)
		picture(r.Checkbox, "questlog-icon-ticksquare", "BACKGROUND")
		r.Checkbox.CheckMark = picture(r.Checkbox, "questlog-icon-checkmark-yellow")
		r:SetScript("OnEnter", function(self) self.HighlightTexture:Show() end)
		r:SetScript("OnLeave", function(self) self.HighlightTexture:Hide() end)
		return r
	end
	local function step(contents)
		local s = child(contents, "Frame", nil, 220, 16)
		s.Dash, s.Text = at(words(s, "- "), "TOPLEFT"), at(words(s, "", 12, { 0.8, 0.8, 0.8 }), "TOPLEFT", 10, 0)
		return s
	end

	local function questList(log)
		local holder = child(log)
		log.QuestsFrame = holder
		at(holder, "TOPLEFT"); at(holder, "BOTTOMRIGHT", -22, 0)
		local list = scrollFrame(holder, "QuestScrollFrame", "Contents")
		holder.ScrollFrame = list
		at(list, "TOPLEFT", 0, -29); at(list, "BOTTOMRIGHT")
		list.Background, list.Edge = picture(list, "QuestLog-main-background", "BACKGROUND"), picture(list, "questlog_line_scrollbar", "OVERLAY")
		list.NoSearchResultsText, list.EmptyText = words(list, "Nothing found"), words(list, "No quests")
		list.BorderFrame = borderFrame(list)
		list.BorderFrame.Shadow = picture(list.BorderFrame, "questlog-frame-gradient-bottom", "BACKGROUND")
		local box = child(list, "EditBox", nil, 200, 20)
		list.SearchBox = at(box, "BOTTOMLEFT", list, "TOPLEFT", 6, 7)
		box.fontSize, box.font = 12, "Fonts\\FRIZQT__.TTF"
		box.Left, box.searchIcon, box.Instructions = picture(box, "left", "BACKGROUND"), picture(box, "search", "OVERLAY", 10, 10), words(box, "Search")
		box.clearButton = button(box, 17, 17)
		if client.fieldSign then client.fieldSign(list, "GamepadSearchFocusIcon", "PADBACK", 22, box) end
		box.clearButton.Icon = picture(box.clearButton, "clear")
		list.SettingsDropdown = at(button(list, 15, 16), "TOPRIGHT", 19, 25)
		list.SettingsDropdown.Icon = picture(list.SettingsDropdown, "questlog-icon-setting")
		local count = at(child(list, "Frame", "QuestLogCount", 100, 20), "TOPLEFT", box, "TOPRIGHT", 3, 0)
		count.Left = picture(count, "left", "BACKGROUND")
		env.QuestLogQuestCount = at(words(count, "Quests: 3/25"), "TOPRIGHT", -5, -5)

		local contents = list.Contents
		contents.Separator, contents.StoryHeader = child(contents, nil, nil, 304, 15), child(contents, nil, nil, 304, 69)
		contents.Separator.Divider = picture(contents.Separator, "QuestLog-frame-devider")
		local story = contents.StoryHeader
		story.Background, story.Divider, story.HighlightTexture = picture(story, "StoryHeader-BG", "BACKGROUND"), picture(story, "devider"), picture(story, "StoryHeader-BG")
		story.Text, story.Progress = words(story, "Loch Modan"), words(story, "1/4")
		list.headerFramePool = pool(function() return header(contents) end)
		list.titleFramePool = pool(function() return title(contents) end)
		list.objectiveFramePool = pool(function() return step(contents) end)
		client.listed = {}
		function env.QuestLogQuests_Update()
			list.headerFramePool:ReleaseAll(); list.titleFramePool:ReleaseAll(); list.objectiveFramePool:ReleaseAll()
			local y, lines = 0, {}
			for i, quest in ipairs(client.listed) do
				local line
				if quest.head then
					line = list.headerFramePool:Acquire()
					line:SetText(quest.head)
					line:CheckHighlightTitle(false)
					line.CollapseButton.collapsed = quest.collapsed or false
					line.CollapseButton.Icon:SetAtlas("common-button-list-minus")
					line.CollapseButton:SetHighlightAtlas("common-button-list-minus")
				else
					line = list.titleFramePool:Acquire()
					line.Text:SetText(quest[1])
					line.Text:SetTextColor(unpack(quest.color or { 0.25, 0.75, 0.25 }))
					line.Checkbox.CheckMark:SetShown(quest.tracked or false)
					for _, text in ipairs(quest.steps or {}) do list.objectiveFramePool:Acquire().Text:SetText(text) end
				end
				line:SetPoint("TOPLEFT", 4, -y)
				y = y + line:GetHeight()
				lines[i] = line
			end
			client.lines = lines
		end
	end

	-- ----------------------------------------------------------------- one quest
	local function rewardButton(parent)
		local b = button(parent, 134, 30)
		b:GetNormalTexture():SetTexture(nil)
		b.Icon = at(picture(b, "Icon1", "BACKGROUND", 30, 30), "TOPLEFT")
		b.NameFrame = at(picture(b, "QuestItemBorder", "BACKGROUND", 100, 30), "LEFT", b.Icon, "RIGHT", 2, 0)
		b.Name, b.Count = words(b, "", 10, { 1, 1, 1 }), words(b, "")
		b.IconBorder = picture(b, "WhiteIconFrame", "OVERLAY", nil, nil, 1)
		b.IconBorder:Hide()
		b:Hide()
		return b
	end
	local function rewardsFrame(name, singles)
		local f = child(env.UIParent, "Frame", name, 285, 100)
		for _, key in ipairs({ "ItemChooseText", "ItemReceiveText", "PlayerTitleText", "QuestSessionBonusReward" }) do f[key] = words(f, key, 12, PAPER) end
		f.RewardButtons = { rewardButton(f) }
		for _, key in ipairs(singles) do f[key] = rewardButton(f) end
		for _, key in ipairs({ "spellRewardPool", "followerRewardPool", "reputationRewardPool" }) do f[key] = pool(function() return rewardButton(f) end) end
		f.spellHeaderPool = pool(function() return words(f, "You learn", 12, PAPER) end)
		return f
	end

	local function questTexts()
		for _, name in ipairs({ "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader", "QuestInfoDescriptionText", "QuestInfoObjectivesText",
			"QuestInfoGroupSize", "QuestInfoRewardText", "QuestInfoQuestType", "QuestInfoSpellObjectiveLearnLabel", "QuestInfoRequiredMoneyText", "QuestInfoTimerText" }) do
			env[name] = words(env.UIParent, name, name:find("Header") and 18 or 13, PAPER)
		end
		env.QuestInfoSealFrame, env.QuestInfoObjectivesFrame = child(env.UIParent), child(env.UIParent)
		env.QuestInfoSealFrame.Text = words(env.QuestInfoSealFrame, "", 18, PAPER)
		env.QuestInfoObjectivesFrame.Objectives = {}
		env.QUEST_OBJECTIVE_COMPLETED_FONT_COLOR, env.QUEST_OBJECTIVE_COMPLETED_FONT_COLOR_DARK_BACKGROUND = color(0.2, 0.2, 0.2), color(0.6, 0.6, 0.6)
		local small = rewardsFrame("MapQuestInfoRewardsFrame", { "XPFrame", "HonorFrame", "ArtifactXPFrame", "WarModeBonusFrame", "MoneyFrame", "SkillPointFrame", "TitleFrame" })
		small.Header = child(small)
		local large = rewardsFrame("QuestInfoRewardsFrame", { "XPFrame", "HonorFrame", "SkillPointFrame", "TitleFrame" })
		large.Header, large.XPFrame.ReceiveText = words(large, "Rewards", 18, PAPER), words(large.XPFrame, "Experience", 12, PAPER)
		function env.SetItemButtonQuality(b, r, g, blue)
			b.IconBorder:SetShown(r ~= nil)
			b.IconBorder:SetVertexColor(r or 1, g or 1, blue or 1, 1)
		end
		function env.SetItemButtonNameFrameVertexColor(b, r, g, blue) b.NameFrame:SetVertexColor(r, g, blue, 1) end
		function env.QuestInfo_Display(_, parent, _, _, mapView)
			local objectives = env.QuestInfoObjectivesFrame.Objectives
			for i, what in ipairs(client.quest.objectives or {}) do
				local line = objectives[i] or words(env.QuestInfoObjectivesFrame, "", 12)
				objectives[i] = line
				line:SetText(type(what) == "table" and what[1] or what)
				line:SetTextColor(unpack(type(what) == "table" and { 0.2, 0.2, 0.2 } or PAPER))
			end
			local rewards = mapView and small or large
			for i, reward in ipairs(client.quest.rewards or {}) do
				local b = rewards.RewardButtons[i] or rewardButton(rewards)
				rewards.RewardButtons[i] = b
				b:SetPoint("TOPLEFT", 0, -32 * i)
				b.Icon:SetTexture(reward[1])
				b:Show()
				env.SetItemButtonQuality(b, reward[2], reward[3], reward[4])
				env.SetItemButtonNameFrameVertexColor(b, 1, 1, 1)
			end
			env.QuestInfoTitleHeader:SetParent(parent)
		end
	end

	local function questDetails(log)
		local d = child(log.QuestsFrame, "Frame", nil, 308, 502)
		log.QuestsFrame.DetailsFrame, log.DetailsFrame = d, d
		at(d, "TOPRIGHT", 0, -1)
		d:Hide()
		d.Bg, d.SealMaterialBG = picture(d, "QuestDetailsBackgrounds", "BACKGROUND"), picture(d, "seal", "BORDER")
		d.BorderFrame, d.BackFrame = borderFrame(d), at(child(d, nil, nil, 307, 52), "TOPLEFT")
		picture(d.BackFrame, "questlog-reward-top-frame", "BORDER")
		d.BackFrame.BackButton = at(panelButton(d.BackFrame, 90, 22, "Back"), "LEFT", 11, 4)
		d.RewardsFrameContainer = at(child(d, nil, nil, 307, 100), "BOTTOMLEFT", 0, 23)
		local r = at(child(d.RewardsFrameContainer, nil, nil, 307, 275), "TOPLEFT")
		d.RewardsFrameContainer.RewardsFrame = r
		r.Bottom, r.Top, r.Background, r.Label = picture(r, "bottom"), picture(r, "top"), picture(r, "tile", "BACKGROUND"), at(words(r, "Rewards", 18), "TOP", 0, -22)
		d.ScrollFrame = at(scrollFrame(d, "QuestMapDetailsScrollFrame", "Contents"), "TOPLEFT", 5, -43)
		d.ScrollFrame:SetSize(298, 430)
		d.AbandonButton = at(panelButton(d, 105, 22, "Abandon"), "BOTTOMLEFT", -3, -2)
		d.ShareButton = at(panelButton(d, 103, 22, "Share"), "LEFT", d.AbandonButton, "RIGHT")
		picture(d.ShareButton, "UI-Frame-BtnDivMiddle", "OVERLAY", 9, 14)
		d.TrackButton = at(panelButton(d, 105, 22, "Track"), "LEFT", d.ShareButton, "RIGHT")
		d:SetScript("OnShow", function(self) self.Bg:SetAtlas("QuestDetailsBackgrounds") end)
	end

	local function popup()
		local w = window("QuestLogPopupDetailFrame", env.UIParent, 338, 496)
		at(w, "TOPLEFT", 16, -116)
		w:Hide()
		w.TitleContainer.TitleText:SetText("")
		w.MaterialTopLeft, w.book = picture(w, "material", "BORDER"), picture(w, "UI-QuestLog-BookIcon", "OVERLAY", 64, 64, -1)
		w.Inset = child(w)
		w.Inset.Bg, w.Inset.NineSlice = picture(w.Inset, "marble", "BACKGROUND"), child(w.Inset)
		w.ScrollFrame = at(scrollFrame(w, "QuestLogPopupDetailFrameScrollFrame", "ScrollChild"), "TOPLEFT", 8, -65)
		w.ScrollFrame:SetSize(298, 403)
		w.ShowMapButton = at(button(w, 110, 32), "TOPRIGHT", -24, -25)
		w.ShowMapButton.Texture = at(picture(w.ShowMapButton, "UI-QuestMap_Button", nil, 48, 32), "RIGHT")
		w.ShowMapButton.Text = at(words(w.ShowMapButton, "Show Map"), "RIGHT", w.ShowMapButton.Texture, "LEFT")
		w.AbandonButton = at(panelButton(w, 110, 21, "Abandon"), "BOTTOMLEFT", 4, 5)
		w.TrackButton = at(panelButton(w, 100, 21, "Track"), "BOTTOMRIGHT", -8, 5)
		w.ShareButton = panelButton(w, 1, 21, "Share")
		at(w.ShareButton, "LEFT", w.AbandonButton, "RIGHT"); at(w.ShareButton, "RIGHT", w.TrackButton, "LEFT")
	end

	function client:worldMap()
		local map = child(env.UIParent, "Frame", "WorldMapFrame", 1035, 534)
		at(map, "TOPLEFT", 16, -116)
		map:SetFrameLevel(10)
		map.TitleCanvasSpacerFrame = at(child(map, nil, nil, 697, 67), "TOPLEFT", 2, 0)
		map.ScrollContainer = child(map, "ScrollFrame")
		map.GetMapID = map.GetMapID or function() return 1 end
		map.ScrollContainer.GetNormalizedCursorPosition = function() return 0.5, 0.25 end
		at(map.ScrollContainer, "TOPLEFT", map.TitleCanvasSpacerFrame, "BOTTOMLEFT"); at(map.ScrollContainer, "BOTTOMLEFT", 0, 2)
		at(map.ScrollContainer, "RIGHT", map.TitleCanvasSpacerFrame)
		map.ScrollContainer.tile = picture(map.ScrollContainer, "tile")
		local border = window(nil, map)
		map.BorderFrame, map.FocusFrameParent = border, "BorderFrame"
		client.focusGlow(border)
		-- Blizzard_WorldMap.xml:85.
		border:SetFrameStrata("HIGH")
		border:SetAllPoints(map)
		border.Bg:SetParent(map)
		border.InsetBorderTop, border.Underlay = picture(border, "inset", "BACKGROUND", 9, 3), picture(border, "Underlay")
		border.Underlay:Hide()
		border.MaximizeMinimizeFrame = at(child(border, nil, nil, 28, 28), "RIGHT", border.CloseButton, "LEFT", -1, 0)
		for _, key in ipairs({ "MaximizeButton", "MinimizeButton" }) do
			border.MaximizeMinimizeFrame[key] = button(border.MaximizeMinimizeFrame)
			border.MaximizeMinimizeFrame[key]:SetAllPoints(border.MaximizeMinimizeFrame)
			-- Before the map was shown the game knows no size for what only has corners.
			border.MaximizeMinimizeFrame[key].GetHeight = function() return 0 end
		end
		border.Tutorial = at(button(border, 64, 64), "TOPLEFT", 43, 19)
		for _, key in ipairs({ "I", "Ring", "BigIPulse", "RingPulse" }) do border.Tutorial[key] = picture(border.Tutorial, key) end
		map.BlackoutFrame = child(map)
		map.BlackoutFrame.EnableMouse = function(self, on) self.mouse = on end
		-- Blizzard_WorldMap.lua:21-73 and 470-490, UIParentPanelManager.lua:139-143.
		-- The large map has a place of its own, which the game does not lay out again. Only when it opens again
		-- it goes through the left one (UIParentPanelManager.lua:633-753).
		local apart = false
		env.UpdateUIPanelPositions = function() if not apart then map:ClearAllPoints(); map:SetPoint("TOPLEFT", 16, -116) end end
		function client:reopenMap() map:Hide(); apart = false; env.UpdateUIPanelPositions(); map:Show() end
		-- In the game offsets and answers are in the units of the frame, so its scale counts for both.
		local where = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, CENTER = { 0.5, 0.5 } }
		function map:GetCenter()
			local point, p = next(self.points)
			local s, at, on = self:GetScale(), where[point], where[p.relPoint]
			local l, b, r, t = p.rel:rect()
			local x, y = l + (r - l) * on[1] + p.x * s, b + (t - b) * on[2] + p.y * s
			return x / s + (0.5 - at[1]) * self:GetWidth(), y / s + (0.5 - at[2]) * self:GetHeight()
		end
		function map:IsMaximized() return self.isMaximized == true end
		function map:SynchronizeDisplayState()
			self.BlackoutFrame:SetShown(self:IsMaximized())
			apart = self:IsMaximized()
			if self:IsMaximized() then self:ClearAllPoints(); self:SetPoint("TOP") else env.UpdateUIPanelPositions(self) end
		end
		function map:Maximize()
			self.isMaximized = true
			border.PortraitContainer.portrait:Hide(); border.Tutorial:Hide()
			local w, h = env.UIParent:GetSize()
			self:SetSize(math.min(w - 30, (h - 67) * 702 / (534 - 67)), h)
			env.UpdateUIPanelPositions(self); self:SynchronizeDisplayState()
		end
		function map:Minimize()
			self.isMaximized, apart = false, false
			border.PortraitContainer.portrait:Show(); border.Tutorial:Show(); self:SetSize(1035, 534)
			env.UpdateUIPanelPositions(self); self:SynchronizeDisplayState()
		end
		navigation(map)
		overlays(map)

		local log = child(map, "Frame", "QuestMapFrame", 330, 1)
		at(log, "TOPRIGHT", -3, -25); at(log, "BOTTOMRIGHT", -3, 3)
		questTexts()
		questList(log)
		questDetails(log)
		popup()
		return map
	end
	function client:quests(list) self.listed = list; env.QuestLogQuests_Update(); return self.lines end
	function client:showQuest(quest)
		self.quest = quest
		local d = env.QuestMapFrame.DetailsFrame
		env.QuestInfo_Display({}, d.ScrollFrame.Contents)
		env.QuestInfo_Display({}, d.RewardsFrameContainer.RewardsFrame, nil, nil, true)
		env.QuestScrollFrame:Hide()
		d:Show()
		return d
	end
	function client:popupQuest(quest)
		self.quest = quest
		env.QuestInfo_Display({}, env.QuestLogPopupDetailFrame.ScrollFrame.ScrollChild)
		env.QuestLogPopupDetailFrame:Show()
		env.QuestLogPopupDetailFrame.Bg:SetAtlas("QuestBG-Parchment")
	end
	function client:offerQuest(quest)
		self.quest = quest
		self.offer = self.offer or child(env.UIParent)
		env.QuestInfo_Display({}, self.offer)
	end
end
