-- The game's gossip, quest and book windows, built like Blizzard_UIPanels_Game/Mainline, and the
-- parts that fake_merchant.lua and fake_mail.lua share with them: client.build.
-- client:gossip(text, lines): lines = { { text, faint = true } }. client:talkTo(page, data): page is
-- "Greeting", "Detail", "Progress" or "Reward". client:questLog(): the game shows the same texts in
-- its quest log. client:book(text, page, more, large). client:stray(): keys written into the game's frames.
return function(Fake, client, env, options)
	local GOLD, WHITE, INK, TITLE = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.18, 0.12, 0.06 }, { 0, 0, 0 }
	local B = { GOLD = GOLD, WHITE = WHITE, INK = INK }
	client.build = B
	local before = #client.widgets

	function B.at(w, ...) w:SetPoint(...); return w end
	function B.child(parent, kind, name, width, height)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		f:SetSize(width or 1, height or 1)
		return f
	end
	function B.pic(frame, name, layer, width, height, level)
		local t = frame:CreateTexture(nil, layer or "ARTWORK", nil, level)
		t:SetTexture(name)
		if width then t:SetSize(width, height) else t:SetAllPoints(frame) end
		return t
	end
	-- A font string of the game. A font object is a table with a font and a color.
	function B.words(frame, text, color, size, name)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f.object = { f.font, f.fontSize, color or GOLD }
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		function f:GetFontObject() return self.object end
		function f:SetFontObject(o) self.object = o; self:SetFont(o[1], o[2], ""); self:SetTextColor(unpack(o[3])) end
		function f:SetFixedColor(on) assert(type(on) == "boolean"); self.fixed = on end
		if name then env[name] = f end
		return f
	end
	local at, child, pic, words = B.at, B.child, B.pic, B.words

	-- SharedXML: ButtonFrameTemplate, buttons, tabs, scroll frames.
	function B.window(name, width, height)
		local w = child(env.UIParent, "Frame", name, width, height)
		at(w, "TOPLEFT", 16, -116)
		w:SetFrameLevel(10); w:Hide()
		w.NineSlice = child(w); w.NineSlice:SetAllPoints(w); pic(w.NineSlice, "Metal")
		w.Bg, w.TopTileStreaks = pic(w, "Rock", "BACKGROUND"), pic(w, "Streaks", "BACKGROUND")
		w.PortraitContainer = at(child(w), "TOPLEFT"); w.PortraitContainer:SetFrameLevel(400)
		w.PortraitContainer.portrait = at(pic(w.PortraitContainer, "Face", "OVERLAY", 62, 62), "TOPLEFT", -5, 7)
		w.PortraitContainer.CircleMask = w.PortraitContainer:CreateMaskTexture()
		w.TitleContainer = child(w, nil, nil, 1, 20)
		at(w.TitleContainer, "TOPLEFT", 58, -1); at(w.TitleContainer, "TOPRIGHT", -24, -1)
		w.TitleContainer.TitleText = at(words(w.TitleContainer, "", WHITE), "TOP", 0, -5)
		function w:SetTitle(text) self.TitleContainer.TitleText:SetText(text) end
		w.CloseButton = at(client.windowButton(w, name .. "CloseButton", 28, 28), "TOPRIGHT", 0, 3)
		w.Inset = B.inset(w, name .. "Inset")
		at(w.Inset, "TOPLEFT", 4, -60); at(w.Inset, "BOTTOMRIGHT", -6, 26)
		return w
	end
	function B.inset(parent, name)
		local i = child(parent, "Frame", name)
		i.Bg = pic(i, "Marble", "BACKGROUND")
		i.NineSlice = child(i); i.NineSlice:SetAllPoints(i); pic(i.NineSlice, "Inset")
		return i
	end
	function B.edge(parent, name) local e = child(parent, "Frame", name); for _ = 1, 3 do pic(e, "GoldEdge") end return e end
	function B.button(parent, name, text, width, height)
		local b = client.windowButton(parent, name, width, height or 22)
		b.Left, b.Middle, b.Right = pic(b, "Up"), pic(b, "Up"), pic(b, "Up")
		b:SetText(text)
		b.Text = b.words
		function b:Enable() self:SetEnabled(true) end
		function b:Disable() self:SetEnabled(false) end
		return b
	end
	function B.arrow(parent, name, text)
		local b = B.button(parent, name, "", 32, 32)
		words(b, text)
		return b
	end
	function B.bar(parent)
		local bar = child(parent, "Frame", nil, 8, 100)
		bar.Track = child(bar); pic(bar.Track, "track")
		bar.Track.Thumb = child(bar.Track, "Button", nil, 8, 40); pic(bar.Track.Thumb, "thumb")
		bar.Back, bar.Forward = child(bar, "Button"), child(bar, "Button")
		pic(bar.Back, "up"); pic(bar.Forward, "down")
		return bar
	end
	function B.scroll(parent, name, childName, width, height)
		local s = child(parent, "ScrollFrame", name, width or 300, height or 403)
		s.ScrollBar = B.bar(s)
		local inner = child(s, "Frame", childName, width or 300, height or 403)
		s:SetScrollChild(inner)
		return s, inner
	end
	function B.tab(parent, name, text)
		local t = B.button(parent, name, text, 80, 32)
		for _, key in ipairs({ "LeftActive", "MiddleActive", "RightActive" }) do t[key] = pic(t, "TabActive"); t[key]:Hide() end
		return t
	end
	local function tabState(selected, enabled, y)
		return function(tab)
			for _, key in ipairs({ "Left", "Middle", "Right" }) do tab[key]:SetShown(not selected); tab[key .. "Active"]:SetShown(selected) end
			if enabled then tab:Enable() else tab:Disable() end
			tab.Text:SetPoint("CENTER", tab, "CENTER", 0, y)
		end
	end
	env.PanelTemplates_SelectTab = env.PanelTemplates_SelectTab or tabState(true, false, -3)
	env.PanelTemplates_DeselectTab = env.PanelTemplates_DeselectTab or tabState(false, true, 2)
	env.PanelTemplates_SetDisabledTabState = env.PanelTemplates_SetDisabledTabState or tabState(false, false, 2)
	function B.setTab(tabs, open)
		for i, tab in ipairs(tabs) do
			if i == open then env.PanelTemplates_SelectTab(tab) else env.PanelTemplates_DeselectTab(tab) end
		end
	end

	-- Blizzard_MoneyFrame. The color is a font of the game.
	env.MoneyFrame_Update = env.MoneyFrame_Update or function(frame)
		frame = type(frame) == "string" and env[frame] or frame
		for _, key in ipairs({ "Gold", "Silver", "Copper" }) do local t = frame[key .. "Button"]:GetNormalTexture(); if t then t:SetAtlas("coin-" .. key:lower()) end end
	end
	function B.money(parent, name)
		local m = child(parent, "Frame", name, 128, 13)
		for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do
			m[key] = client.windowButton(m, nil, 32, 13); m[key]:SetText("1")
		end
		return m
	end
	env.SetMoneyFrameColorByFrame = function(money, color)
		local font = { font = "Game", fontSize = 12, painted = color == "red" and { 1, 0.1, 0.1 } or color == "gray" and { 0.5, 0.5, 0.5 } or WHITE }
		for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do money[key]:SetNormalFontObject(font) end
	end
	env.SetMoneyFrameColor = function(name, color) env.SetMoneyFrameColorByFrame(type(name) == "string" and env[name] or name, color) end

	-- Blizzard_ItemButton.
	env.SetItemButtonTexture = function(button, texture)
		local icon = button.icon or button.Icon
		icon:SetShown(texture ~= nil); icon:SetTexture(texture)
		icon.crop = nil
	end
	env.SetItemButtonQuality = function(button, color)
		button.IconBorder:SetShown(color ~= nil)
		if color then button.IconBorder:SetVertexColor(color[1], color[2], color[3], 1) end
	end
	-- In the game three colors also set the opacity again.
	env.SetItemButtonNameFrameVertexColor = function(button, r, g, b) (button.NameFrame or env[button:GetName() .. "NameFrame"]):SetVertexColor(r, g, b, 1) end
	env.SetItemButtonTextureVertexColor = function(button, r, g, b) (button.icon or button.Icon):SetVertexColor(r, g, b) end
	function B.item(parent, name)
		local b = client.windowButton(parent, name, 37, 37)
		b.icon = pic(b, nil, "BORDER")
		b.Count = words(b, "", WHITE)
		b.IconBorder = pic(b, "WhiteFrame", "OVERLAY"); b.IconBorder:Hide()
		b.IconOverlay = pic(b, nil, "OVERLAY"); b.IconOverlay:Hide()
		return b
	end
	function B.large(parent, name, noBorder)
		local b = child(parent, "Button", name, 147, 41)
		b.Icon = at(pic(b, nil, "BACKGROUND", 39, 39), "TOPLEFT")
		b.NameFrame = at(pic(b, "NameFrame", "BACKGROUND", 128, 64), "LEFT", b.Icon, "RIGHT", -10, 0)
		b.Name = words(b, "", WHITE)
		b.Count = words(b, "", WHITE)
		if not noBorder then
			b.IconBorder, b.IconOverlay, b.IconOverlay2 = pic(b, "White", "OVERLAY"), pic(b, nil, "OVERLAY"), pic(b, nil, "OVERLAY")
			for _, key in ipairs({ "IconBorder", "IconOverlay", "IconOverlay2" }) do b[key]:Hide() end
		end
		return b
	end
	local function pool(make)
		local p = { free = {}, live = {} }
		function p:Acquire() local f = table.remove(self.free) or make(); self.live[f] = true; return f end
		function p:ReleaseAll() for f in pairs(self.live) do f:Hide(); self.free[#self.free + 1] = f end self.live = {} end
		function p:EnumerateActive() return pairs(self.live) end
		return p
	end

	-- What the widgets of the stand-in write themselves.
	local own = {}
	for key in ("points parent shown width height alpha scale level strata text painted font fontSize flags object fixed mask version l b r t measuring mask masks slice texture "
		.. "atlas gray layer sub gradient enabled checked NormalFont HighlightFont DisabledFont justify noWrap insets clips value least most how timer attributes scroll across crop"):gmatch("%S+") do own[key] = true end
	local keys = {}
	function client:remember(first) for i = first + 1, #self.widgets do local w, k = self.widgets[i], {}; for key in pairs(w) do k[key] = true end keys[w] = k end end
	function client:stray()
		local found = {}
		for w, k in pairs(keys) do for key in pairs(w) do if not k[key] and not own[key] then found[#found + 1] = tostring(w.frameName or w.kind) .. "." .. tostring(key) end end end
		return found
	end

	-- ---------------------------------------------------------------- gossip
	local function friendship(window)
		local bar = child(window, "Frame", nil, 230, 14)
		at(bar, "TOPLEFT", 80, -41); bar:Hide()
		window.FriendshipStatusBar = bar
	end
	local gossip = B.window("GossipFrame", 338, 496)
	gossip.Background = pic(gossip, "QuestBG-Parchment", "BACKGROUND")
	friendship(gossip)
	local pane = child(gossip, "Frame", nil, 384, 512)
	at(pane, "TOPLEFT"); pane.MaterialTopLeft = pic(pane, "Material", "BORDER")
	gossip.GreetingPanel = pane
	pane.GoodbyeButton = at(B.button(pane, nil, "Goodbye", 78), "BOTTOMRIGHT", gossip, "BOTTOMRIGHT", -6, 4)
	pane.ScrollBox = at(child(pane, "Frame", nil, 300, 403), "TOPLEFT", 8, -65)
	pane.ScrollBar = B.bar(pane)
	local box = pane.ScrollBox
	box.told, box.rows, box.data, box.pad = {}, {}, {}, { 0, 0, 0, 0 }
	function box:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
	local strings = {}
	local function titleButton(parent)
		local b = client.windowButton(parent, nil, 300, 16)
		b.Icon = pic(b, "Bullet", "BACKGROUND", 16, 16)
		b.words = words(b, "", INK)
		return b
	end
	function gossip:UpdateFontStrings() for _, s in ipairs(strings) do s:SetFixedColor(false); s:SetTextColor(unpack(INK)) end end
	function gossip:UpdateTheme() self:UpdateFontStrings() end
	function client:gossip(text, lines, friend)
		local makers = { { new = function(parent)
			local f = child(parent, "Frame", nil, 270, 10); f.GreetingText = words(f, "", INK); strings[#strings + 1] = f.GreetingText
			return f
		end, fill = function(f) f.GreetingText:SetText(text) end }, { new = function(parent) return child(parent, "Frame", nil, 5, 15) end, fill = function() end } }
		for _, line in ipairs(lines) do
			makers[#makers + 1] = { new = function(parent) local b = titleButton(parent); strings[#strings + 1] = b.words; return b end,
				fill = function(b) b:SetText(line[1]); local v = line.faint and 0.5 or 1; b.Icon:SetVertexColor(v, v, v) end }
		end
		gossip:Show()
		gossip.FriendshipStatusBar:SetShown(friend or false)
		self:rows(box, makers)
		gossip:SetTitle("Innkeeper")
		gossip:UpdateTheme()
		return gossip
	end

	-- ----------------------------------------------------------- quest parts
	local home = child(env.UIParent, "Frame", "QuestInfoFrame"); home:Hide()
	for name, color in pairs({ QuestInfoTitleHeader = TITLE, QuestInfoDescriptionHeader = TITLE, QuestInfoObjectivesHeader = TITLE, QuestInfoDescriptionText = INK,
		QuestInfoObjectivesText = INK, QuestInfoGroupSize = INK, QuestInfoRewardText = INK, QuestInfoQuestType = INK, QuestInfoRequiredMoneyText = INK }) do
		words(home, name, color, 13, name)
	end
	local list = child(home, "Frame", "QuestInfoObjectivesFrame"); list.Objectives = { words(list, "", INK), words(list, "", INK) }
	local special = child(home); words(special, "Learn", INK, 12, "QuestInfoSpellObjectiveLearnLabel")
	B.large(special, "QuestInfoSpellObjectiveFrame", true):Hide()
	words(child(home, "Frame", "QuestInfoTimerFrame"), "", TITLE, 12, "QuestInfoTimerText")
	local seal = child(home, "Frame", "QuestInfoSealFrame"); seal.Text, seal.Texture = words(seal, "", INK), pic(seal, "Seal")
	local rewards = child(home, "Frame", "QuestInfoRewardsFrame", 285, 100)
	for _, key in ipairs({ "Header", "ItemChooseText", "ItemReceiveText", "PlayerTitleText", "QuestSessionBonusReward" }) do rewards[key] = words(rewards, key, INK) end
	rewards.XPFrame = child(rewards); rewards.XPFrame.ReceiveText, rewards.XPFrame.ValueText = words(rewards.XPFrame, "Experience:", INK), words(rewards.XPFrame, "", WHITE)
	rewards.RewardButtons = { B.large(rewards, "QuestInfoRewardsFrameQuestInfoItem1") }
	at(rewards.RewardButtons[1], "TOPLEFT"):Hide()
	for _, key in ipairs({ "SkillPointFrame", "ArtifactXPFrame", "WarModeBonusFrame", "HonorFrame" }) do rewards[key] = B.large(rewards); rewards[key]:Hide() end
	local title = B.large(rewards, nil, true)
	title.FrameLeft, title.NameFrame = title.NameFrame, nil
	title:Hide(); rewards.TitleFrame = title
	rewards.ItemHighlight = child(rewards, "Frame", "QuestInfoItemHighlight", 256, 64)
	pic(rewards.ItemHighlight, "UI-QuestItemHighlight", "BACKGROUND"); rewards.ItemHighlight:Hide()
	rewards.spellRewardPool = pool(function() return B.large(rewards, nil, true) end)
	rewards.reputationRewardPool = pool(function() return B.large(rewards, nil, true) end)
	rewards.spellHeaderPool = pool(function() return words(rewards, "", INK) end)
	local data = {}
	local DONE, BRIGHT = { 0.25, 0.25, 0.25 }, { 0.5, 0.9, 0.5 }
	env.QUEST_OBJECTIVE_COMPLETED_FONT_COLOR = { GetRGB = function() return unpack(DONE) end }
	env.QUEST_OBJECTIVE_COMPLETED_FONT_COLOR_DARK_BACKGROUND = { GetRGB = function() return unpack(BRIGHT) end }
	-- data.items = { { icon, color, usable = false, late = true } }, data.spell, data.title
	local function fill(button, item)
		env.SetItemButtonQuality(button, item[2])
		env.SetItemButtonTexture(button, item[1])
		local v = item.usable == false and 0 or 1
		env.SetItemButtonTextureVertexColor(button, v == 0 and 0.9 or 1, v, v)
		env.SetItemButtonNameFrameVertexColor(button, v == 0 and 0.9 or 1, v, v)
	end
	env.QuestInfo_ShowRewards = function()
		for i = 1, #rewards.RewardButtons do rewards.RewardButtons[i]:Hide() end
		for i, item in ipairs(data.items or {}) do
			local b = rewards.RewardButtons[i] or B.large(rewards)
			rewards.RewardButtons[i] = b
			at(b, "TOPLEFT", 0, -(i - 1) * 43); b:Show()
			if not item.late then fill(b, item) end
		end
		rewards.spellRewardPool:ReleaseAll(); rewards.spellHeaderPool:ReleaseAll()
		if data.spell then
			local header = rewards.spellHeaderPool:Acquire(); header:Show(); header:SetText("You will learn:"); header:SetTextColor(unpack(INK))
			local b = rewards.spellRewardPool:Acquire(); at(b, "TOPLEFT", 0, -200); b:Show(); b.Icon:SetTexture(data.spell)
		end
		title:ClearAllPoints(); at(title, "TOPLEFT", 0, -300); title:SetShown(data.title ~= nil)
	end
	function client:lateItems() for i, item in ipairs(data.items) do if item.late then fill(rewards.RewardButtons[i], item) end end end
	local parts = {}
	for _, w in ipairs(home.children) do parts[#parts + 1] = w end
	-- The game colors the texts only when the paper is another one than before.
	local paper
	env.QuestInfo_Display = function(_, parent, _, material)
		if paper ~= material then
			paper = material
			for _, name in ipairs({ "QuestInfoTitleHeader", "QuestInfoDescriptionHeader", "QuestInfoObjectivesHeader" }) do env[name]:SetTextColor(unpack(TITLE)) end
			for _, name in ipairs({ "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoGroupSize", "QuestInfoRewardText" }) do env[name]:SetTextColor(unpack(INK)) end
		end
		env.QuestInfoQuestType:SetTextColor(unpack(INK))
		for i, text in ipairs(list.Objectives) do text:SetTextColor(unpack(data.done == i and DONE or INK)) end
		env.QuestInfo_ShowRewards()
		for _, part in ipairs(parts) do part:SetParent(parent) end
	end

	-- ---------------------------------------------------------- quest window
	local quest = B.window("QuestFrame", 338, 496)
	env.QuestFramePortrait = at(pic(quest, "NpcFace", "ARTWORK", 60, 60), "TOPLEFT", 7, -6)
	friendship(quest)
	local pages = {}
	for _, page in ipairs({ "Reward", "Progress", "Detail", "Greeting" }) do
		local p = child(quest, "Frame", "QuestFrame" .. page .. "Panel", 384, 512)
		at(p, "TOPLEFT"); p:Hide()
		p.Bg, p.MaterialTopLeft, p.SealMaterialBG = pic(p, "Parchment", "BACKGROUND"), pic(p, "Material", "BORDER"), pic(p, "SealBG", "BORDER")
		at((B.scroll(p, "Quest" .. page .. "ScrollFrame", "Quest" .. page .. "ScrollChildFrame")), "TOPLEFT", quest, "TOPLEFT", 5, -65)
		pages[page] = p
	end
	B.button(pages.Reward, "QuestFrameCompleteQuestButton", "Complete Quest", 120)
	B.button(pages.Progress, "QuestFrameGoodbyeButton", "Cancel", 78)
	B.button(pages.Progress, "QuestFrameCompleteButton", "Continue", 120)
	B.button(pages.Detail, "QuestFrameDeclineButton", "Decline", 78)
	B.button(pages.Detail, "QuestFrameAcceptButton", "Accept", 77)
	B.button(pages.Greeting, "QuestFrameGreetingGoodbyeButton", "Goodbye", 78)
	local progress, greeting = env.QuestProgressScrollChildFrame, env.QuestGreetingScrollChildFrame
	for name, color in pairs({ QuestProgressTitleText = TITLE, QuestProgressText = INK, QuestProgressRequiredItemsText = TITLE, QuestProgressRequiredMoneyText = INK }) do words(progress, name, color, 12, name) end
	for name, color in pairs({ GreetingText = INK, CurrentQuestsText = TITLE, AvailableQuestsText = TITLE }) do words(greeting, name, color, 12, name) end
	env.QuestGreetingFrameHorizontalBreak = pic(greeting, "Break", nil, 256, 32)
	B.money(progress, "QuestProgressRequiredMoneyFrame")
	for i = 1, 6 do
		local b = at(B.large(progress, "QuestProgressItem" .. i), "TOPLEFT", 0, -100 - 44 * i)
		env["QuestProgressItem" .. i .. "Name"] = b.Name; b:Hide()
	end
	env.QuestFrame_SetTitleTextColor = function(text) text:SetTextColor(unpack(TITLE)) end
	env.QuestFrame_SetTextColor = function(text) text:SetTextColor(unpack(INK)) end
	env.QuestFrameProgressItems_Update = function()
		env.QuestProgressRequiredMoneyText:SetTextColor(0.2, 0.2, 0.2)
		env.SetMoneyFrameColor("QuestProgressRequiredMoneyFrame", data.poor and "red" or "white")
		for i = 1, 6 do
			local b, item = env["QuestProgressItem" .. i], (data.items or {})[i]
			b:SetShown(item ~= nil)
			if item then env.SetItemButtonTexture(b, item[1]) end
		end
	end
	local titles = pool(function() return titleButton(pages.Greeting) end)
	pages.Greeting.titleButtonPool = titles
	local function only(page) for name, p in pairs(pages) do if name ~= page then p:Hide() end end end
	env.QuestFrameGreetingPanel_OnShow = function()
		titles:ReleaseAll(); only("Greeting")
		env.QuestFrame_SetTextColor(env.GreetingText); env.QuestFrame_SetTitleTextColor(env.CurrentQuestsText); env.QuestFrame_SetTitleTextColor(env.AvailableQuestsText)
		for _, line in ipairs(data.lines or {}) do
			local b = titles:Acquire()
			b.words:SetFixedColor(false); b.words:SetTextColor(unpack(INK))
			local v = line.faint and 0.5 or 1
			b.Icon:SetVertexColor(v, v, v); b:SetText(line[1]); b:Show()
		end
	end
	-- The XML holds these functions themselves, so a hook on the name is not heard here.
	pages.Greeting:SetScript("OnShow", env.QuestFrameGreetingPanel_OnShow)
	pages.Detail:SetScript("OnShow", function() only("Detail"); env.QuestInfo_Display({}, env.QuestDetailScrollChildFrame, nil, "Parchment") end)
	pages.Reward:SetScript("OnShow", function() only("Reward"); env.QuestInfo_Display({}, env.QuestRewardScrollChildFrame, nil, "Parchment") end)
	pages.Progress:SetScript("OnShow", function()
		only("Progress")
		env.QuestFrame_SetTitleTextColor(env.QuestProgressTitleText); env.QuestFrame_SetTextColor(env.QuestProgressText); env.QuestFrame_SetTitleTextColor(env.QuestProgressRequiredItemsText)
		env.QuestFrameProgressItems_Update()
	end)
	quest:SetScript("OnHide", function() only() end)
	function client:talkTo(page, what)
		data = what or {}
		pages[page]:Hide(); pages[page]:Show()
		quest:SetTitle("Marshal"); quest:Show()
		return quest
	end
	local log = child(env.UIParent, "Frame", nil, 338, 496)
	function client:questLog() env.QuestInfo_Display({}, log, nil, "Parchment") end

	-- ----------------------------------------------------------------- books
	local book = B.window("ItemTextFrame", 338, 424)
	client.bookIcon = pic(book, "Spellbook-Icon", "OVERLAY", 53, 51)
	env.ItemTextFramePageBg, env.ItemTextMaterialTopLeft = pic(book, "Parchment", "BACKGROUND"), pic(book, "Material")
	words(book, "", GOLD, 12, "ItemTextCurrentPage"); env.ItemTextCurrentPage:Hide()
	local scroll, inner = B.scroll(book, "ItemTextScrollFrame", "ItemTextPageScrollChild")
	at(scroll, "TOPLEFT", 6, -63)
	function B.html(parent, name)
		local page = child(parent, "Frame", name, 270, 304)
		page.fonts, page.colors = {}, {}
		for _, tag in ipairs({ "P", "H1", "H2", "H3" }) do page.fonts[tag], page.colors[tag] = { "Game", 13 }, INK end
		function page:GetFont(tag) local f = assert(self.fonts[tag]); return f[1], f[2], "" end
		function page:SetFont(tag, path, size, flags) assert(self.fonts[tag] and size > 0 and flags); self.fonts[tag] = { path, size } end
		function page:SetTextColor(tag, r, g, b) assert(self.fonts[tag] and r and g and b); self.colors[tag] = { r, g, b } end
		return page
	end
	local page = B.html(inner, "ItemTextPageText")
	local status = child(book, "StatusBar", "ItemTextStatusBar", 250, 21)
	status:SetStatusBarTexture("BarFill"); client.bookBorder = pic(status, "BarBorder", "OVERLAY"); status:Hide()
	B.arrow(book, "ItemTextPrevPageButton", "Prev"); B.arrow(book, "ItemTextNextPageButton", "Next")
	book:SetScript("OnEvent", function(self, event)
		if event == "ITEM_TEXT_BEGIN" then
			self:SetTitle("Letter")
			env.ItemTextCurrentPage:Hide()
			for tag in pairs(page.fonts) do page.fonts[tag], page.colors[tag] = { "Game", 13 }, INK end
		else
			self:SetSize(client.reading.large and 520 or 338, client.reading.large and 560 or 424)
			env.ItemTextCurrentPage:SetText(client.reading.page)
			env.ItemTextCurrentPage:SetShown(client.reading.more or client.reading.page > 1)
			env.ItemTextPrevPageButton:SetShown(client.reading.page > 1); env.ItemTextNextPageButton:SetShown(client.reading.more)
			self:Show()
		end
	end)
	function client:book(number, more, large)
		self.reading = { page = number, more = more or false, large = large }
		book.scripts.OnEvent(book, "ITEM_TEXT_BEGIN"); book.scripts.OnEvent(book, "ITEM_TEXT_READY")
		return book
	end
	client:remember(before)
end
