-- The game's window of the Legacy, built like Blizzard_LegacySystem, and the two dressing rooms of
-- Blizzard_UIPanels_Game/Mainline/DressUpFrames.xml.
-- client:legacy(page) loads it the first time and opens "track", "challenges" or "tree".
-- client:dressUp(small, sets) opens the large room, client:dressUpBeside() the small one.
return function(_, client, env, options)
	local M = client.parts
	local child, atlas, words = M.child, M.atlas, M.words
	local WHITE, GOLD, GREY = { 1, 1, 1 }, { 1, 0.82, 0 }, { 0.5, 0.5, 0.5 }

	local function put(w, ...) w:ClearAllPoints(); w:SetPoint(...); return w end
	local function named(frame, key, ...) frame[key] = atlas(frame, ...); return frame[key] end
	local function press(parent, width, height, kind) return client.windowButton(parent, nil, width, height, kind) end
	local function level(frame, more) frame:SetFrameLevel(frame:GetParent():GetFrameLevel() + more); return frame end
	local function between(box, l, t, r, b) box:ClearAllPoints(); box:SetPoint("TOPLEFT", l, t); box:SetPoint("BOTTOMRIGHT", r, b); return box end
	-- What the game holds by its corners only tells no size before its window was seen (an error
	-- at login in the game, 2026-12-21).
	local function late(frame, window)
		local width, height, seen = frame.GetWidth, frame.GetHeight, false
		local function laid() seen = seen or window:IsShown(); return seen end
		function frame:GetWidth() return laid() and width(self) or 0 end
		function frame:GetHeight() return laid() and height(self) or 0 end
		function frame:GetSize() return self:GetWidth(), self:GetHeight() end
		return frame
	end
	local function searchBox(parent, width, height)
		local box = child(parent, "EditBox", nil, width, height)
		box.font, box.fontSize = "Fonts\\FRIZQT__.TTF", 12
		for _, key in ipairs({ "Left", "Middle", "Right", "searchIcon" }) do named(box, key, key) end
		box.Instructions = words(box, "Search")
		box.clearButton = press(box, 17, 17)
		named(box.clearButton, "Icon", "clear")
		return box
	end

	local waiting = {}
	local before = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_LegacySystem" then return before(name, fn) end
		if env.LegacySystemFrame then fn() else waiting[#waiting + 1] = fn end
	end

	-- ------------------------------------------------------------- shared
	local function progress(parent, over, bottom)
		local bar = late(child(parent, "StatusBar"), env.LegacySystemFrame)
		bar:SetPoint("TOPLEFT", over, "TOPLEFT"); bar:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", 0, bottom)
		bar:SetStatusBarTexture("Legacy-Progressbar-Fill")
		named(bar, "ProgressBarFrame", "Legacy-Progressbar-Frame", "OVERLAY")
		bar.Text = words(bar, "", WHITE)
		return bar
	end
	local function shield(parent)
		local b = child(parent, "Button", nil, 46, 64)
		named(b, "Icon", "Icon4", "BACKGROUND", 46, 66)
		b.Points = put(words(b, "11", WHITE, 14), "TOPRIGHT", -2, -31)
		b.Points:SetSize(42, 16); b.Points:SetJustifyH("CENTER")
		return b
	end

	-- ------------------------------------------------------------- the rewards
	local function track(w)
		local page = child(w)
		between(page, 5, 0, -5, 6)
		named(page, "Background", "Legacy-Rewards-Tracker-background", "BACKGROUND")
		put(named(page, "Icon", "Icon4", nil, 90, 100), "TOP", 0, -50)
		page.Points = put(words(page, "27", WHITE, 32), "CENTER", page.Icon, "CENTER", 0, -10)
		page.PointsLabel = put(words(page, "Legacy points", WHITE, 16), "TOP", page.Icon, "BOTTOM")
		put(named(page, "ProgressBarBackground", "Legacy-Progressbar-BG", nil, 850, 12), "TOP", page.PointsLabel, "BOTTOM", 0, -55)
		page.LegacyRewardProgressBar = progress(page, page.ProgressBarBackground, 3)
		page.LegacyRewardProgressBar:SetMinMaxValues(0, 100)
		local frame = level(child(page, nil, nil, 849, 270), 2)
		page.LegacyRewardProgressFrame = frame
		put(frame, "TOP", page.LegacyRewardProgressBar, "BOTTOM", 0, 2)
		frame.ClipFrame = child(frame)
		frame.ClipFrame:SetAllPoints(frame)
		frame.ClipFrame.clips = true
		for key, side in pairs({ LeftButton = -1, RightButton = 1 }) do
			frame[key] = put(press(frame, 22, 34), side < 0 and "RIGHT" or "LEFT", frame, side < 0 and "LEFT" or "RIGHT")
			frame["Jump" .. key] = put(press(frame, 22, 22), side < 0 and "RIGHT" or "LEFT", frame[key], side < 0 and "LEFT" or "RIGHT")
		end
		local elements
		function frame:GetElements() return elements end
		local function card(i)
			local c = child(frame.ClipFrame, "Frame", nil, 216, 241)
			c.RewardCardBG, c.Highlight = c:CreateTexture(nil, "BACKGROUND"), c:CreateTexture(nil, "BACKGROUND")
			c.RewardCardBG:SetAllPoints(c); c.Highlight:SetAllPoints(c); c.Highlight:Hide()
			put(named(c, "Icon", "Icon" .. i, "ARTWORK", 64, 64), "TOP", 0, -60)
			put(named(c, "LevelSquare", "Legacy-Rewards-Tracker-Diamond", "OVERLAY", 48, 40), "TOP", 0, 18)
			put(named(c, "EarnedCheckmark", "worldquest-tracker-checkmark", "OVERLAY", 26, 22), "TOPRIGHT", -20, -15)
			put(named(c, "IconBorder", "frame", "OVERLAY", 80, 80), "CENTER", c.Icon, "CENTER")
			c.Level = put(words(c, tostring(i * 10)), "CENTER", c.LevelSquare, "CENTER")
			c.RewardName = put(words(c, ({ "Traveler's Tabard", "Title: the Patient and the Long Remembered", "Bank slot", "Riding Horse" })[i], WHITE, 14), "TOP", c.IconBorder, "BOTTOM", 0, -10)
			c.RewardName:SetWidth(120); c.RewardName:SetJustifyH("CENTER")
			function c:Refresh(have)
				local earned = i <= have
				local art = i == have and "Legacy-Rewards-Tracker-Cards-Green" or earned and "Legacy-Rewards-Tracker-Cards" or "Legacy-Rewards-Tracker-Cards-Disable"
				self.RewardCardBG:SetAtlas(art); self.Highlight:SetAtlas(art)
				self.LevelSquare:SetAtlas("Legacy-Rewards-Tracker-Diamond"); self.IconBorder:SetAtlas("Legacy-Rewards-Tracker-Icons-Frame")
				self.Level:SetTextColor(unpack(earned and WHITE or GREY)); self.RewardName:SetTextColor(unpack(earned and WHITE or GREY))
				self.EarnedCheckmark:SetShown(earned)
			end
			return c
		end
		function page:OnTrackUpdate(have) for _, c in ipairs(elements) do c:Refresh(have) end end
		function client:rewards(have)
			if not elements then
				elements = {}
				for i = 1, 4 do elements[i] = put(card(i), "LEFT", i == 1 and frame.ClipFrame or elements[i - 1], i == 1 and "LEFT" or "RIGHT", i == 1 and 0 or -5, 0) end
			end
			page.LegacyRewardProgressBar:SetValue(have * 25 - 8)
			page:OnTrackUpdate(have)
			self:settle()
			return elements
		end
		return page
	end

	-- ------------------------------------------------------------- the challenges
	local function category(box)
		local b = press(box, 302, 25)
		b:GetNormalTexture():SetAtlas("common-button-list-collapseExpand")
		b.ButtonText = b.words
		b.ButtonText:SetJustifyH("LEFT")
		b.CollapseButton = put(press(b, 20, 20), "RIGHT", -6, 0)
		b.ButtonText:ClearAllPoints(); b.ButtonText:SetPoint("LEFT", 8, 0); b.ButtonText:SetPoint("RIGHT", b.CollapseButton, "LEFT", -4, 0)
		named(b.CollapseButton, "Icon", "common-button-list-minus")
		function b.CollapseButton:UpdateCollapsedState(shut) self.Icon:SetAtlas(shut and "common-button-list-plus" or "common-button-list-minus") end
		named(b, "NotificationIcon", "UI-HUD-MicroMenu-Communities-Icon-Notification", nil, 14, 14)
		function b:CheckHighlightTitle() self.ButtonText:SetTextColor(unpack(self.selected and WHITE or GOLD)) end
		function b:SetSelected(on)
			self.selected = on
			self:CheckHighlightTitle()
			self:GetNormalTexture():SetAtlas(on and "Legacy-Challenge-Left-Sub-Tab-selected" or "Legacy-Challenge-Left-Sub-Tab")
		end
		return b
	end
	local LINES = { "Background", "BackgroundMiddle", "BackgroundTop", "BackgroundBottom" }
	local function challenge(box)
		local b = child(box, "Button", nil, 516, 122)
		for _, key in ipairs(LINES) do named(b, key, "Legacy-Challenge-Cards", "BACKGROUND") end
		named(b, "SelectedOverlay", "Legacy-Challenge-Cards-selected", "BORDER")
		named(b, "TitleBar", "Legacy-Challenge-Cards-Ribbon-Brown", "ARTWORK", 431, 45)
		b.TitleBar:ClearAllPoints(); b.TitleBar:SetPoint("TOPLEFT", 5, -4); b.TitleBar:SetPoint("TOPRIGHT", -80, -4)
		b.Label = put(words(b, "", WHITE, 16), "TOPLEFT", b.TitleBar, "TOPLEFT", 70, -18)
		for _, key in ipairs({ "Description", "HiddenDescription" }) do
			b[key] = put(words(b, "", WHITE, 12), "TOPLEFT", b.TitleBar, "BOTTOMLEFT", 72, -2)
			b[key]:SetWidth(400); b[key]:SetJustifyH("LEFT")
		end
		put(named(b, "PlusMinus", "128-redbutton-plus", "OVERLAY", 20, 20), "TOPLEFT", 76, -49)
		b.Icon = put(child(b, "Frame", nil, 60, 60), "TOPLEFT", 12, -18)
		named(b.Icon, "texture", "Icon2", "ARTWORK", 50, 50)
		b.Icon.TextureMask = b.Icon:CreateMaskTexture()
		b.Icon.TextureMask:SetAllPoints(b.Icon.texture)
		b.Icon.texture:AddMaskTexture(b.Icon.TextureMask)
		named(b.Icon, "frame", "Legacy-Tree-Frame-icon-frame", "OVERLAY", 64, 64)
		local s = put(child(b, "Button", nil, 64, 64), "TOPRIGHT", -6, -2)
		b.Shield = s
		put(named(s, "Icon", "Icon4", "BACKGROUND", 35, 51), "TOPRIGHT", -8, -24)
		s.Points = put(words(s, "10", GOLD, 14), "CENTER", s.Icon, "CENTER", -1, -4)
		put(named(s, "CheckBackground", "Legacy-Challenge-Cards-Date-BG", "OVERLAY", 90, 20), "TOPRIGHT", 0, -1)
		put(named(s, "Check", "worldquest-tracker-checkmark", "OVERLAY", 13, 11), "TOPRIGHT", -4, -4)
		s.DateCompleted = put(words(s, "12/21/26"), "RIGHT", s.Check, "LEFT")
		b.Tracked = put(M.check(b), "TOPRIGHT", -8, -8)
		b.Tracked:SetSize(15, 15)
		b.Tracked.Text:SetText("Track"); put(b.Tracked.Text, "RIGHT", b.Tracked, "LEFT")
		function b:UpdatePlusMinusTexture()
			self.PlusMinus:SetShown(self.steps)
			self.PlusMinus:SetAtlas(self.collapsed and "128-redbutton-plus" or "128-redbutton-minus")
			for _, key in ipairs({ "Description", "HiddenDescription" }) do self[key]:SetPoint("TOPLEFT", self.TitleBar, "BOTTOMLEFT", self.steps and 95 or 72, -2) end
		end
		function b:RefreshStateArt()
			for _, key in ipairs(LINES) do self[key]:SetAtlas(self.completed and "Legacy-Challenge-Cards" or "Legacy-Challenge-Cards-Disable") end
			self.SelectedOverlay:SetShown(self.chosen)
			local color = (self.completed or self.chosen) and WHITE or GREY
			for _, key in ipairs({ "Label", "Description", "HiddenDescription" }) do self[key]:SetTextColor(unpack(color)) end
		end
		-- { name, text, done = , shared = , steps = , open = }
		function b:Init(data)
			self.completed, self.accountWide, self.steps, self.chosen = data.done or false, data.shared or false, data.steps ~= nil, data.open or false
			self.collapsed = not data.open
			self.Label:SetText(data[1]); self.Description:SetText(data[2]); self.HiddenDescription:SetText(data[2])
			self.Description:SetShown(self.collapsed); self.HiddenDescription:SetShown(not self.collapsed)
			for i, key in ipairs(LINES) do self[key]:SetShown((i == 1) == self.collapsed) end
			for _, key in ipairs({ "CheckBackground", "Check", "DateCompleted" }) do self.Shield[key]:SetShown(self.completed) end
			self.Tracked:SetShown(self.chosen and not self.completed)
			self:SetHeight(122)
			self:RefreshStateArt()
			self:UpdatePlusMinusTexture()
			if data.open then self:SetHeight(122 + env.LegacyChallengeObjectives:Display(self, data.steps)) end
		end
		return b
	end
	local function objectives()
		local list = child(env.UIParent, "Frame", "LegacyChallengeObjectives")
		list.criteriaPool = M.pool()
		local made = {}
		function list:Display(owner, steps)
			self:SetParent(owner)
			self:ClearAllPoints()
			self:SetPoint("TOP", owner.HiddenDescription, "BOTTOM", 0, -23); self:SetPoint("LEFT", owner, "LEFT"); self:SetPoint("RIGHT", owner, "RIGHT")
			self.criteriaPool.active = {}
			local high = math.ceil(#steps / 2) * 35 - 5
			self:SetHeight(high)
			for i, step in ipairs(steps) do
				local c = made[i]
				if not c then
					c = child(self, "Frame", nil, 180, 30)
					named(c, "Background", "Legacy-Challenge-Cards-Bar", "BACKGROUND")
					named(c, "ProgressBarBackground", "Legacy-Progressbar-BG", "BORDER", 1, 16)
					put(c.ProgressBarBackground, "LEFT"); c.ProgressBarBackground:SetPoint("RIGHT")
					put(named(c, "Check", "worldquest-tracker-checkmark", nil, 10, 9), "RIGHT", -6, 0)
					c.Name = words(c, "", WHITE, 11)
					c.Name:ClearAllPoints(); c.Name:SetPoint("LEFT", 6, 0); c.Name:SetPoint("RIGHT", -24, 0); c.Name:SetJustifyH("LEFT")
					c.ProgressBar = progress(c, c.ProgressBarBackground, 3)
					made[i] = c
				end
				local count = step.count
				c.Name:SetText(step[1]); c.Name:SetTextColor(unpack(step.done and WHITE or GREY)); c.Name:SetShown(not count)
				c.Check:SetShown(step.done and not count or false); c.Background:SetShown(not count)
				c.ProgressBarBackground:SetShown(count ~= nil); c.ProgressBar:SetShown(count ~= nil)
				if count then c.ProgressBar:SetMinMaxValues(0, count[2]); c.ProgressBar:SetValue(count[1]); c.ProgressBar.Text:SetText(count[1] .. " / " .. count[2]) end
				c:SetSize((owner:GetWidth() - 50) / 2, 30)
				local corner = i % 2 == 1 and "TOPLEFT" or "TOPRIGHT"
				put(c, corner, self, corner, i % 2 == 1 and 20 or -20, -math.floor((i - 1) / 2) * 35)
				self.criteriaPool.active[c] = true
			end
			return high
		end
	end
	local function challenges(w)
		local page = child(w)
		page:SetAllPoints(w)
		named(page, "Background", "Legacy-Challenge-BG", "BACKGROUND")
		local list = child(page, "Frame", nil, 330, 487)
		page.CategoryList = put(list, "TOPLEFT", 6, -80)
		list.NoResultsText = words(list, "No challenges"); list.NoResultsText:Hide()
		list.FilterDropdown = put(M.dropdown(list, "Filter"), "TOPRIGHT", -8, -9)
		local filter = list.FilterDropdown
		filter.Arrow:SetTexture(nil); filter.Arrow = nil
		filter:SetSize(92, 18)
		put(filter.Text, "TOP")
		filter.ResetButton = put(press(filter, 23, 23), "CENTER", filter, "TOPRIGHT", -3, 0)
		filter.ResetButton:Hide()
		list.SearchBox = searchBox(list, 1, 20)
		put(list.SearchBox, "TOPLEFT", 13, -8); list.SearchBox:SetPoint("RIGHT", filter, "LEFT", -4, 0)
		late(list.SearchBox, w)
		if client.fieldSign then client.fieldSign(list.SearchBox, "GamepadFocusIcon", "PADBACK", 28); client.fieldSign(filter, "GamepadFocusIcon", "PADFORWARD", 28) end
		between(M.list(list), 8, -35, -20, 5)
		list.ScrollBar.Background:SetTexture(nil); list.ScrollBar.Background = nil
		list.ScrollBox.pad = { 5, 0, 5, 1 }
		put(list.ScrollBar, "TOPLEFT", list.ScrollBox, "TOPRIGHT"); list.ScrollBar:SetPoint("BOTTOMLEFT", list.ScrollBox, "BOTTOMRIGHT")
		local pane = put(child(page, "Frame", nil, 560, 490), "BOTTOMRIGHT", -24, 8)
		page.DetailPane = pane
		between(M.list(pane), 4, -3, 0, 5)
		pane.ScrollBar.Background:SetTexture(nil); pane.ScrollBar.Background = nil
		pane.ScrollBox.pad = { 0, 0, 0, 5 }
		put(pane.ScrollBar, "TOPLEFT", pane, "TOPRIGHT", 6, -8); pane.ScrollBar:SetPoint("BOTTOMLEFT", pane, "BOTTOMRIGHT", 6, 6)
		local sum = put(child(page, "Frame", nil, 520, 36), "TOPLEFT", 280, -25)
		page.LegacyChallengePointSummary = sum
		named(sum, "ProgressBarBackground", "Legacy-Progressbar-BG", nil, 1, 16)
		put(sum.ProgressBarBackground, "LEFT", -6, -3); sum.ProgressBarBackground:SetPoint("RIGHT", 0, -3)
		sum.PointsBar = progress(sum, sum.ProgressBarBackground, 3)
		sum.PointsBar:SetMinMaxValues(0, 100); sum.PointsBar:SetValue(27); sum.PointsBar.Text:SetText("27 / 100")
		sum.Shield = put(level(shield(sum), 5), "RIGHT", sum, "LEFT", 14, 4)
		page.VerticalDivider = put(child(page, "Frame", nil, 12, 503), "TOPLEFT", 328, -72)
		atlas(page.VerticalDivider, "Legacy-Tree-Frame-divider-Vertical", "BACKGROUND")
		-- kinds: { { "Name", folder = true, shut = true, chosen = true, news = true } }
		function client:challengeLists(kinds, rows)
			local left, right = {}, {}
			for i, kind in ipairs(kinds or {}) do
				left[i] = { new = category, fill = function(row)
					row.ButtonText:SetText(kind[1])
					row.CollapseButton:UpdateCollapsedState(kind.shut); row.CollapseButton:SetShown(kind.folder or false); row.NotificationIcon:SetShown(kind.news or false)
					if kind.folder then put(row.NotificationIcon, "RIGHT", row.CollapseButton, "LEFT", -4, 0) else put(row.NotificationIcon, "RIGHT", -10, 2) end
					row:SetSelected(kind.chosen or false)
				end }
			end
			for i, data in ipairs(rows or {}) do right[i] = { new = challenge, fill = function(row) row:Init(data) end } end
			self:rows(list.ScrollBox, left)
			self:rows(pane.ScrollBox, right)
			self:settle()
			return list.ScrollBox.rows, pane.ScrollBox.rows
		end
		return page
	end

	-- ------------------------------------------------------------- the tree
	local function ringed(parent, size, ring, icon)
		local b = press(parent, size, size, "CheckButton")
		b:GetNormalTexture():SetAtlas(icon)
		b.NormalTexture, b.HighlightTexture = b:GetNormalTexture(), b:GetHighlightTexture()
		b.HighlightTexture:SetAlpha(0.5)
		b:GetCheckedTexture():SetAlpha(0)
		named(b, "Ring", "Legacy-Tree-Frame-Card-Ring", "OVERLAY", ring, ring)
		b.CircleMask = b:CreateMaskTexture()
		b.CircleMask:SetAllPoints(b)
		b.NormalTexture:AddMaskTexture(b.CircleMask)
		return b
	end
	local function tree(w)
		local page = child(w)
		page:SetAllPoints(w)
		named(page, "Background", "Legacy-Tree-Frame-background", "BACKGROUND")
		local side = put(child(page, "Frame", nil, 142, 230), "TOPLEFT", -2, -205)
		page.LegacyTreeSelectionPanel, side.TreeSelections = side, put(child(side), "TOP")
		side.treeButtons = {}
		for i = 1, 3 do
			local b = put(ringed(side.TreeSelections, 67, 70, "Icon" .. i), "TOP", 0, -(i - 1) * 82)
			named(b, "Background", "Legacy-Tree-Frame-Card", "BACKGROUND", 142, 93)
			named(b, "SelectedGlow", "Legacy-Tree-Frame-Card-Glow", "BACKGROUND", 60, 90)
			function b:RefreshSelectionVisuals() self.HighlightTexture:SetAtlas("Legacy-Tree-Frame-Card-Ring"); self.SelectedGlow:SetShown(self:GetChecked()) end
			side.treeButtons[i] = b
		end
		function side:UpdateSelection(n) for i, b in ipairs(self.treeButtons) do b:SetChecked(i == n); b:RefreshSelectionVisuals() end end
		side:UpdateSelection(1)
		local sum = put(child(page, "Frame", nil, 212, 36), "TOPLEFT", 155, -22)
		page.LegacyTreePointSummary = sum
		sum.AvailablePointsLabel = put(words(sum, "3 points available", WHITE, 16), "LEFT", 15, -6)
		put(named(sum, "Border", "Legacy-Tree-Frame-Points-Bar", "BACKGROUND", 180, 37), "LEFT", 0, -8)
		sum.Shield = put(shield(sum), "RIGHT", sum, "LEFT", 18, 0)
		local panel = put(child(page, "Frame", nil, 775, 550), "BOTTOMRIGHT", -6, 8)
		page.LegacyTreeTraitPanel = panel
		local icon = put(ringed(panel, 110, 130, "Icon1"), "LEFT", 55, 20)
		panel.SelectedTreeIcon = icon
		icon.SelectedTreeLabel = put(words(icon, "Wayfarer", WHITE, 20), "BOTTOM", icon, "TOP", 0, 32)
		local spent = put(level(child(panel, "Frame", nil, 30, 30), 5), "CENTER", icon, "BOTTOM", 0, -3)
		panel.SpentPointsFrame = spent
		named(spent, "Background", "Legacy-Tree-Frame-level-circle", "BACKGROUND", 44, 44)
		spent.Text = words(spent, "12", WHITE, 24)
		panel.ApplyButton = put(M.button(panel, "Apply Changes", 164), "BOTTOM", 0, 10)
		panel.ApplyButton.YellowGlow = child(panel.ApplyButton)
		panel.ApplyButton.YellowGlow:SetAllPoints(panel.ApplyButton)
		atlas(panel.ApplyButton.YellowGlow, "newplayertutorial-yellowGlow-redbutton-middle")
		panel.ResetButton = put(press(panel, 25, 25), "LEFT", panel.ApplyButton, "RIGHT", 14, 0)
		panel.UndoButton = put(press(panel, 25, 25), "CENTER", panel.ResetButton, "CENTER")
		named(panel.ResetButton, "Icon", "talents-button-reset"); named(panel.UndoButton, "Icon", "Legacy-Tree-Frame-reset-button")
		panel.UndoButton:Hide()
		panel.SearchBox = put(searchBox(panel, 184, 30), "TOPRIGHT", -10, -15)
		if client.fieldSign then client.fieldSign(panel.SearchBox, "GamepadFocusIcon", "PADBACK", 28) end
		for i = 1, 4 do
			local node = put(press(panel, 40, 40), "CENTER", 60 + (i - 1) % 2 * 120, i > 2 and -60 or 60)
			node.Icon = atlas(node, "Icon" .. i)
			panel["node" .. i] = node
		end
		page.VerticalDivider = put(child(page, "Frame", nil, 12, 503), "TOPLEFT", 128, -72)
		named(page.VerticalDivider, "VerticalDivider", "Legacy-Tree-Frame-divider-Vertical", "BACKGROUND")
		return page
	end

	-- ------------------------------------------------------------- the window
	local PAGES = { track = 1, challenges = 2, tree = 3 }
	local function load()
		local w = M.window("LegacySystemFrame", 920, 575)
		w.PortraitContainer.portrait:SetAtlas("Icon4")
		w.PortraitContainer.portrait:SetSize(45, 62)
		w.TitleContainer.TitleText:ClearAllPoints()
		w.TitleContainer.TitleText:SetPoint("LEFT"); w.TitleContainer.TitleText:SetPoint("RIGHT")
		w.Tabs = {}
		for i = 1, 3 do
			local t = child(w, "Frame", nil, 43, 55)
			named(t, "Background", "common-sidetab", "BACKGROUND"); named(t, "Icon", "Icon" .. i, "ARTWORK", 30, 30)
			named(t, "SelectedTexture", "common-sidetab-selected", "OVERLAY"); named(t, "TabGlow", "common-sidetab-selected", "OVERLAY")
			t.TabGlow:SetAlpha(0)
			named(t, "HighlightTexture", "common-sidetab-hover", "HIGHLIGHT")
			if i == 1 then t:SetPoint("TOPLEFT", w, "TOPRIGHT", 0, -60) else t:SetPoint("TOPLEFT", w.Tabs[i - 1], "BOTTOMLEFT", 0, -2) end
			w.Tabs[i] = t
		end
		objectives()
		w.RewardTrackPage, w.ChallengesPage, w.TreePage = track(w), challenges(w), tree(w)
		w.Pages = { w.RewardTrackPage, w.ChallengesPage, w.TreePage }
		for _, fn in ipairs(waiting) do fn() end
	end
	function client:legacy(name)
		if not env.LegacySystemFrame then load() end
		local w = env.LegacySystemFrame
		w.TitleContainer.TitleText:SetText(({ track = "Legacy Rewards", challenges = "Legacy Challenges", tree = "Legacy Tree" })[name])
		for i, page in ipairs(w.Pages) do page:SetShown(i == PAGES[name]); w.Tabs[i].SelectedTexture:SetShown(i == PAGES[name]) end
		w:Show()
		self:settle()
		return w
	end

	-- ------------------------------------------------------------- the dressing rooms
	if options.noDressUp then return end
	local function scene(parent, room)
		local s = late(child(parent, "Frame"), parent)
		for _, key in ipairs({ "BGTopLeft", "BGTopRight", "BGBottomLeft", "BGBottomRight" }) do
			if room then named(s, key, "room", "BACKGROUND") end
		end
		local c = put(child(s, "Frame", nil, 136, 32), "TOP", 0, -10)
		s.ControlFrame = c
		for i, key in ipairs({ "zoomInButton", "zoomOutButton", "rotateLeftButton", "rotateRightButton", "resetButton" }) do
			c[key] = put(press(c, 32, 32), "LEFT", (i - 1) * 26, 0)
			named(c[key], "Icon", "common-icon", "OVERLAY", 16, 16)
		end
		return s
	end
	local w = M.window("DressUpFrame", 450, 545)
	w.TitleContainer.TitleText:SetText("Dressing Room")
	w.Inset = child(w)
	w.Inset:SetAllPoints(w)
	named(w.Inset, "Bg", "marble", "BACKGROUND")
	w.Inset.NineSlice = child(w.Inset)
	atlas(w.Inset.NineSlice, "InsetFrame")
	named(w, "ModelBackground", "dressingroom-background-warrior", "BACKGROUND")
	local size = put(child(w, "Frame", nil, 24, 24), "RIGHT", w.CloseButton, "LEFT")
	w.MaximizeMinimizeFrame = size
	for _, key in ipairs({ "MaximizeButton", "MinimizeButton" }) do size[key] = late(press(size, 1, 1), w); size[key]:SetAllPoints(size) end
	w.ModelScene = between(scene(w, true), 7, -63, -9, 28)
	w.CustomSetDropdown = put(M.dropdown(w, "Custom sets"), "TOP", -39, -31)
	w.CustomSetDropdown.SaveButton = put(M.button(w.CustomSetDropdown, "Save", 88), "LEFT", w.CustomSetDropdown, "RIGHT", 5, 0)
	w.ToggleCustomSetDetailsButton = put(press(w, 27, 25), "TOPRIGHT", -11, -30)
	local cancel = put(M.button(w, "Close", 80, "DressUpFrameCancelButton"), "BOTTOMRIGHT", -7, 4)
	w.ResetButton = put(M.button(w, "Reset", 80), "RIGHT", cancel, "LEFT")
	w.LinkButton = put(M.button(w, "Link Custom Set", 159), "BOTTOMLEFT", 2, 4)

	local details = child(w, "Frame", nil, 313, 473)
	w.CustomSetDetailsPanel = details
	named(details, "BlackBackground", "Color", "BACKGROUND"); named(details, "ClassBackground", "class", "BORDER"); atlas(details, "dressingroom-sideframe", "OVERLAY")
	details.ClassBackground:SetAlpha(0.25)
	details.slotPool = M.pool()
	local made, worn = {}, {}
	function details:Refresh()
		self.slotPool.active = {}
		for i, data in ipairs(worn) do
			local s = made[i]
			if not s then
				s = child(self, "Frame", nil, 272, 24)
				put(named(s, "Icon", "Icon1", "BORDER", 20, 20), "LEFT")
				s.Name = words(s, "", GOLD, 12)
				s.Name:ClearAllPoints(); s.Name:SetPoint("LEFT", s.Icon, "RIGHT", 7, 0); s.Name:SetPoint("RIGHT"); s.Name:SetJustifyH("LEFT"); s.Name:SetWordWrap(false)
				put(named(s, "IconBorder", "dressingroom-itemborder-blue", "ARTWORK", 20, 20), "CENTER", s.Icon, "CENTER")
				put(named(s, "HiddenIcon", "transmog-icon-hidden", "OVERLAY", 26, 22), "CENTER", s.Icon, "CENTER"); s.HiddenIcon:Hide()
				function s:SetDetails(item)
					self.Name:SetText(item[1]); self.Name:SetTextColor(unpack(item[3] or GREY)); self.Name:SetAlpha(item[3] and 1 or 0.7)
					self.Icon:SetTexture(item[2]); self.IconBorder:SetAtlas("dressingroom-itemborder-blue")
				end
				put(s, "TOPLEFT", 18, -38 - (i - 1) * 24)
				made[i] = s
			end
			self.slotPool.active[s] = true
			s:SetDetails(data)
		end
	end

	local sets = child(w, "Frame", nil, 400, 473)
	w.SetSelectionPanel = sets
	named(sets, "BlackBackground", "Color", "BACKGROUND"); named(sets, "Border", "dressingroom-sideframe", "OVERLAY")
	sets.SetName = put(words(sets, "Battlegear of Might", WHITE, 16), "CENTER", sets, "TOP", 0, -50)
	between(M.list(sets), 13, -80, -10, 8)
	sets.ScrollBox.pad = { 0, 0, 0, 0 }
	sets.ScrollBar:Hide()
	sets:Hide()
	local function piece(box)
		local b = child(box, "Button", nil, 350, 32)
		named(b, "BackgroundTexture", "petlist-buttonbackground", "BACKGROUND")
		put(named(b, "Icon", "Icon3", "BORDER", 24, 24), "LEFT", 16, 0)
		named(b, "SelectedTexture", "petlist-buttonselect"); named(b, "HighlightTexture", "petlist-buttonhighlight"); b.HighlightTexture:Hide()
		put(named(b, "IconBorder", "loottoast-itemborder-green", nil, 26, 26), "CENTER", b.Icon, "CENTER")
		b.ItemSlot = put(words(b, "Chest"), "RIGHT", -12, 0)
		b.ItemName = words(b, "", GOLD, 14)
		b.ItemName:ClearAllPoints(); b.ItemName:SetPoint("LEFT", b.Icon, "RIGHT", 8, 0); b.ItemName:SetPoint("RIGHT", b.ItemSlot, "LEFT", -4, 0); b.ItemName:SetJustifyH("LEFT")
		return b
	end
	function w:ConfigureSize(small)
		self:SetSize(small and 334 or 450, small and 423 or 545)
		self.CustomSetDetailsPanel:SetPoint("TOPLEFT", self, "TOPRIGHT", small and -4 or -9, small and -1 or -29)
		self.SetSelectionPanel:SetPoint("TOPLEFT", self, "TOPRIGHT", -7, small and -1 or -30)
		self.CustomSetDropdown:SetPoint("TOP", small and -37 or -39, -31)
		self.CustomSetDropdown:SetWidth(small and 130 or 203)
	end
	w:ConfigureSize(false)
	function client:dressUp(small, set)
		small, set = small or false, set or false
		w:ConfigureSize(small)
		size.MaximizeButton:SetShown(small); size.MinimizeButton:SetShown(not small)
		worn = { { "Helm of Might", "Icon1", { 0.64, 0.21, 0.93 } }, { "(Shoulder)", nil }, { "Bracers of the Long and Winding Road to Ironforge", "Icon3", { 0, 0.44, 0.87 } }, { "Unknown", "Icon2", GOLD } }
		details:SetShown(not set); sets:SetShown(set)
		details:Refresh()
		if set then
			local rows = {}
			for i, name in ipairs({ "Helm of Might", "Breastplate of Might", "Pauldrons of Might" }) do
				rows[i] = { new = piece, fill = function(row) row.ItemName:SetText(name); row.SelectedTexture:SetShown(i == 1) end }
			end
			self:rows(sets.ScrollBox, rows)
		end
		w:Show()
		self:settle()
		return w
	end

	local s = child(env.UIParent, "Frame", "SideDressUpFrame", 187, 389)
	put(s, "TOPLEFT", 500, -116)
	s:SetFrameLevel(10)
	s:Hide()
	atlas(s, "Interface\\AuctionFrame\\AuctionHouseDressUpFrame-Top", "BACKGROUND", 256, 256); atlas(s, "Interface\\AuctionFrame\\AuctionHouseDressUpFrame-Bottom", "BACKGROUND", 256, 256)
	named(s, "BGTopLeft", "room"); named(s, "BGBottomLeft", "room")
	s.ModelScene = between(scene(s, false), 5, -13, -11, 40)
	s.ResetButton = put(M.button(s, "Reset", 80), "BOTTOM", 0, 15)
	local close = put(client.windowButton(s, "SideDressUpFrameCloseButton", 24, 24), "CENTER", s, "TOPRIGHT", -15, -16)
	atlas(close, "corner", "BACKGROUND", 32, 32)
	function client:dressUpBeside() s:Show(); self:settle(); return s end
end
