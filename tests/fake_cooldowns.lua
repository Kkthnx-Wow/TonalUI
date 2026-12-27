-- The game's own display of cooldowns and its settings, built like Blizzard_CooldownViewer, and the bars
-- that count down to a match, Blizzard_FrameXML/Timer.lua.
-- client:cooldowns(name, count, hidden) fills one display as RefreshLayout does, name = "Essential", "Utility", "BuffIcon" or "BuffBar".
-- client:cooldownSettings(page, search) opens the window, page = "spells", "auras" or "groupBuffs".
-- client:countdown(seconds) starts a bar.
return function(Fake, client, env)
	local B, M = client.build, client.parts
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local ORANGE, GRAY = { 1, 0.5, 0.25 }, { 0.5, 0.5, 0.5 }
	local function both(w, x, y) w:SetPoint("TOPLEFT", x, y); w:SetPoint("BOTTOMRIGHT", -x, -y); return w end
	-- The game loads it before any addon.
	local wait = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn) if name == "Blizzard_CooldownViewer" then fn() else wait(name, fn) end end
	-- Only boxes to tick know a picture for ticked.
	local function plain(b) b.GetCheckedTexture, b.GetDisabledCheckedTexture = nil, nil; return b end
	-- What the game makes later belongs to it as well.
	local function later(make) return function(...) local first = #client.widgets; local w = make(...); client:remember(first); return w end end
	local function pool(make)
		local p, free, live = {}, {}, {}
		p.all = {}
		function p:Acquire(...) local w = table.remove(free); if not w then w = make(...); self.all[#self.all + 1] = w end live[w] = true; w:Show(); return w end
		function p:ReleaseAll() for w in pairs(live) do w:Hide(); free[#free + 1] = w end live = {} end
		function p:EnumerateActive() return pairs(live) end
		function p:GetNumActive() local n = 0; for _ in pairs(live) do n = n + 1 end return n end
		return p
	end

	-- ---------------------------------------------------------------- the displays
	-- A picture with the game's mask, which rounds nothing for us.
	local function icon(frame)
		local t = pic(frame, nil)
		t.masks = { frame:CreateMaskTexture() }
		t.mask = t.masks[1]
		local add, remove = t.AddMaskTexture, t.RemoveMaskTexture
		function t:AddMaskTexture(m) add(self, m); table.insert(self.masks, m) end
		function t:RemoveMaskTexture(m) remove(self, m); for i, one in ipairs(self.masks) do if one == m then table.remove(self.masks, i) end end end
		function t:GetNumMaskTextures() return #self.masks end
		function t:GetMaskTexture(i) return self.masks[i] end
		both(pic(frame, "IconOverlay", "OVERLAY"), -8, 7)
		return t
	end
	local function count(frame, size) local t = at(words(frame, "", B.WHITE, size), "BOTTOMRIGHT", -2, 2); return t end
	local function sweep(frame)
		local c = child(frame, "Cooldown"); c:SetAllPoints(frame); c.swipe, c.swipeColor = false, false
		function c:SetSwipeColor(r, g, b) self.swipeColor = { r, g, b } end
		return c
	end
	local function debuff(frame) local d = both(child(frame), -3, 3); d.Texture = pic(d, "Dispel"); d:Hide(); return d end
	local MAKE = {}
	local function spell(size, font)
		return function(viewer)
			local f = child(viewer, "Frame", nil, size, size)
			f.Icon = icon(f)
			f.OutOfRange = pic(f, "OORshadow", "OVERLAY"); f.OutOfRange:Hide()
			f.Cooldown = sweep(f)
			f.CooldownFlash = child(f); f.CooldownFlash:SetPoint("TOPLEFT", 0, 1); f.CooldownFlash:SetPoint("BOTTOMRIGHT", 0, 1)
			f.ChargeCount = child(f); f.ChargeCount:SetAllPoints(f); f.ChargeCount.Current = count(f.ChargeCount, font)
			return f
		end
	end
	MAKE.Essential, MAKE.Utility = spell(50, 14), spell(30, 12)
	function MAKE.BuffIcon(viewer)
		local f = child(viewer, "Frame", nil, 40, 40)
		f.Icon, f.Cooldown, f.DebuffBorder = icon(f), sweep(f), debuff(f)
		f.Applications = child(f); f.Applications:SetAllPoints(f); f.Applications.Applications = count(f.Applications, 14)
		return f
	end
	function MAKE.BuffBar(viewer)
		local f = child(viewer, "Frame", nil, 220, 30)
		f.Icon = at(child(f, "Frame", nil, 30, 30), "LEFT"); f.Icon.Icon = icon(f.Icon); f.Icon.Applications = count(f.Icon, 12)
		f.DebuffBorder = debuff(f.Icon)
		local bar = child(f, "StatusBar", nil, 188, 19); f.Bar = bar
		bar:SetPoint("LEFT", f.Icon, "RIGHT", 2, 0); bar:SetPoint("RIGHT")
		bar:SetStatusBarTexture("CoolDownManager-Bar"); bar:SetStatusBarColor(unpack(ORANGE)); bar:SetMinMaxValues(0, 10)
		bar.BarBG, bar.Pip = pic(bar, "BarBG", "BACKGROUND"), pic(bar, "BarPip", "OVERLAY", 8, 30)
		bar.Name, bar.Duration = words(bar, "", B.WHITE, 14), words(bar, "", B.WHITE, 14)
		bar.Name:SetPoint("LEFT", 5, 0); bar.Name:SetPoint("RIGHT", -25, 0); bar.Name:SetJustifyH("LEFT"); bar.Duration:SetPoint("RIGHT", -8, 0)
		return f
	end
	local NAMES = { "Renew", "Power Word: Fortitude", "Inner Fire", "Shadow Protection" }
	local PLACE = { Essential = { 0, -40 }, Utility = { 0, -100 }, BuffIcon = { 0, 30 }, BuffBar = { 0, 90 } }
	for name in pairs(MAKE) do
		local make
		local viewer = at(child(env.UIParent, "Frame", name .. "CooldownViewer", 10, 10), "CENTER", unpack(PLACE[name]))
		make = later(function(v) local f = MAKE[name](v); f.viewerFrame = v; return f end)
		viewer.itemFramePool = pool(function() return make(viewer) end)
		function viewer:OnAcquireItemFrame(item) item.viewerFrame = self end
		function viewer:AnchorPandemicStateFrame(frame, item)
			local on, x, y = item.Bar or item, item.Bar and 9 or 6, item.Bar and 10 or 6
			frame:SetPoint("TOPLEFT", on, "TOPLEFT", -x, y); frame:SetPoint("BOTTOMRIGHT", on, "BOTTOMRIGHT", x, -y)
		end
		function viewer:SetupPandemicStateFrameForItem(item) local frame = child(item); self:AnchorPandemicStateFrame(frame, item); return frame end
	end
	function client:cooldowns(name, number, hidden)
		local viewer, hide = env[name .. "CooldownViewer"], hidden and Fake.hide or function(v) return v end
		viewer.itemFramePool:ReleaseAll()
		local list = {}
		for i = 1, number do
			local f = viewer.itemFramePool:Acquire()
			viewer:OnAcquireItemFrame(f)
			list[i] = f
			f:ClearAllPoints()
			if name == "BuffBar" then
				f:SetPoint("BOTTOM", viewer, "BOTTOM", 0, (i - 1) * 33)
				f.Icon.Icon:SetTexture(hide("Icon" .. i)); f.Icon.Applications:SetText(hide(i > 1 and i or ""))
				f.Bar:SetValue(hide(10 - i * 2)); f.Bar.Name:SetText(hide(NAMES[(i - 1) % 4 + 1])); f.Bar.Duration:SetText(hide(10 - i * 2)); f.Bar.Pip:SetShown(true)
			else
				local step = f:GetWidth() + 1
				f:SetPoint("CENTER", viewer, "CENTER", (i - (number + 1) / 2) * step, 0)
				f.Icon:SetTexture(hide("Icon" .. i))
				local text = f.ChargeCount and f.ChargeCount.Current or f.Applications.Applications
				text:SetText(hide(i % 2 == 0 and i or ""))
				if i == 1 then f.Cooldown:SetSwipeColor(1, 0.95, 0.57) else f.Cooldown:SetSwipeColor(0, 0, 0) end
				if f.OutOfRange then f.OutOfRange:SetShown(i == 3) end
				if f.DebuffBorder then f.DebuffBorder:SetShown(i == 3) end
			end
		end
		return list, viewer
	end

	-- ---------------------------------------------------------------- the window
	local w = B.window("CooldownViewerSettings", 399, 609)
	w:SetTitle("Cooldown Settings")
	function w:SetPortraitToSpecIcon() self.PortraitContainer.portrait:SetTexCoord(0, 1, 0, 1); self.PortraitContainer.portrait:SetTexture("Specialization") end
	w.Background = pic(w, "character-panel-background", "BACKGROUND")
	local last
	for i, key in ipairs({ "SpellsTab", "AurasTab", "GroupBuffsTab" }) do
		local t = child(w, "Frame", nil, 60, 55); w[key] = t
		if last then t:SetPoint("TOP", last, "BOTTOM", 0, -3) else t:SetPoint("TOPLEFT", w, "TOPRIGHT", 0, -28) end
		t.Background, t.Icon, t.SelectedTexture, t.TabGlow = pic(t, "sidetab", "BACKGROUND"), pic(t, "Icon" .. i, "ARTWORK", 32, 32), pic(t, "sidetab-selected", "OVERLAY"), pic(t, "sidetab-selected", "OVERLAY")
		t.Icon:SetPoint("CENTER", -3, 0); t.TabGlow:SetAlpha(0)
		t.HighlightTexture = pic(t, "sidetab-hover", "HIGHLIGHT")
		if i < 3 then t.NewOptionsFrame = at(pic(t, "communities-icon-notification", "ARTWORK", 14, 14), "TOPRIGHT"); t.NewOptionsFrame:SetShown(false) end
		function t:SetChecked(on) self.SelectedTexture:SetShown(on) end
		last = t
	end
	function w:UpdateGroupBuffsTabState()
		local tab, off = self.GroupBuffsTab, client.fewBuffs or false
		if off and not tab.isTabDisabled then tab.isTabDisabled = true; tab.Icon:SetAlpha(0.5)
		elseif not off and tab.isTabDisabled then tab.isTabDisabled = false; tab.Icon:SetAlpha(1) end
	end
	w.GroupBuffsTab.isTabDisabled, w.displayMode = false, "spells"
	local search = at(M.field(w), "TOPLEFT", 72, -30); search:SetSize(290, 30); w.SearchBox = search
	search.searchIcon = pic(search, "glass", "OVERLAY", 10, 10); search.Instructions = at(words(search, "Search", GRAY), "LEFT", 16, 0)
	search.clearButton = at(client.windowButton(search, nil, 17, 17), "RIGHT"); search.clearButton.Icon = pic(search.clearButton, "x"); search.clearButton:Hide()
	local cog = client.windowButton(w, nil, 15, 16); cog:SetPoint("LEFT", search, "RIGHT", 5, 0); cog.words:SetText(""); cog.Icon = pic(cog, "cog"); w.SettingsDropdown = cog
	local function scroll(parent, key)
		local s, inner = B.scroll(parent, nil, nil, 352, 500)
		s.ScrollBar:ClearAllPoints(); s.ScrollBar:SetPoint("TOPLEFT", s, "TOPRIGHT", 6, 0); s.ScrollBar:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", 6, 0)
		parent[key] = s; s.Content = inner; inner:SetPoint("TOPLEFT")
		return s
	end
	scroll(w, "CooldownScroll"); w.CooldownScroll:SetPoint("TOPLEFT", 17, -72); w.CooldownScroll:SetPoint("BOTTOMRIGHT", -30, 29)
	local filter = child(w); w.GroupBuffFilter = filter; filter:SetPoint("TOPLEFT", 17, -72); filter:SetPoint("BOTTOMRIGHT", -30, 29); filter:Hide()
	scroll(filter, "Scroll"); filter.Scroll:SetAllPoints(filter)
	w.LayoutDropdown = M.dropdown(w, "Default Layout"); w.LayoutDropdown:ClearAllPoints(); w.LayoutDropdown:SetPoint("BOTTOMLEFT", 5, 3); w.LayoutDropdown:SetWidth(220)
	w.UndoButton = B.button(w, nil, "Revert Changes", 164, 22); w.UndoButton:SetPoint("BOTTOMRIGHT", -3, 4)

	local function item(parent, bar)
		local f = child(parent, "Frame", nil, bar and 317 or 38, 38)
		f.Icon = bar and at(pic(f, nil, "ARTWORK", 38, 38), "TOPLEFT") or pic(f, nil)
		f.Highlight = pic(f, "ButtonHilight-Square", "HIGHLIGHT"); f.Highlight:ClearAllPoints(); f.Highlight:SetAllPoints(f.Icon); f.Highlight:SetBlendMode("ADD")
		if bar then
			f.Bar = child(f, "StatusBar", nil, 274, 19); f.Bar:SetPoint("LEFT", f.Icon, "RIGHT", 5, 0); f.Bar:SetPoint("RIGHT")
			f.Bar:SetStatusBarTexture("CoolDownManager-Bar"); f.Bar:SetMinMaxValues(0, 1); f.Bar:SetValue(1)
			f.Bar.FillTexture = f.Bar:GetStatusBarTexture()
			pic(f.Bar, "BarBG", "BACKGROUND")
			f.Bar.Name = words(f.Bar, "", B.WHITE, 14); f.Bar.Name:SetPoint("LEFT", 5, 0); f.Bar.Name:SetPoint("RIGHT", -25, 0); f.Bar.Name:SetJustifyH("LEFT")
		end
		f.data, f.known, f.FilterOverlay, f.BarFilterOverlay, f.Icon.secret = false, false, false, false, false
		function f:RefreshIconState()
			self.Icon:SetDesaturated(not self.known)
			if self.Bar then self.Bar.FillTexture:SetVertexColor(unpack(self.known and ORANGE or GRAY)) end
		end
		function f:Fill(data)
			self.data = data or false
			self.known = data ~= nil and not data.unknown
			if data then
				self.Icon:SetTexture(data.hidden and Fake.hide(data.icon) or data.icon)
				-- A hidden picture hides which atlas it is as well.
				self.Icon.secret = data.hidden or false
				self:RefreshIconState()
			else
				self.Icon.secret = false
				self.Icon:SetAtlas("cdm-empty"); self.Icon:SetDesaturated(false)
			end
			if self.Bar then self.Bar.Name:SetText(data and data.name or ""); self.Bar.FillTexture:SetAlpha(data and 1 or 0) end
		end
		-- An atlas keeps the corners of the picture before it, unless told otherwise.
		local set = f.Icon.SetAtlas
		function f.Icon:SetTexCoord(l, r, t, b) self.l, self.r, self.t, self.b = l, r, t, b end
		function f.Icon:SetAtlas(name, _, _, reset) set(self, name); if reset then self:SetTexCoord(0, 1, 0, 1) end end
		local get = f.Icon.GetAtlas
		function f.Icon:GetAtlas() if self.secret then return Fake.hide("Icon") end return get(self) end
		local function shade(self, key, over, on)
			if on and not self[key] then self[key] = self:CreateTexture(nil, "OVERLAY", nil, 7); self[key]:SetColorTexture(0, 0, 0, 0.8); self[key]:SetAllPoints(over) end
			if self[key] then self[key]:SetShown(on) end
		end
		function f:ApplyFilter(passes)
			shade(self, "FilterOverlay", self.Icon, not passes)
			if self.Bar then shade(self, "BarFilterOverlay", self.Bar, not passes and self.data ~= false) end
		end
		return f
	end
	item = later(item)
	local function group(parent, bar)
		local g = child(parent, "Frame", nil, 344, 100)
		local h = at(child(g, "Button", nil, 344, 22), "TOPLEFT"); g.Header = h
		for _, key in ipairs({ "Left", "Right", "Middle" }) do h[key] = pic(h, "ListExpand", "BACKGROUND"); h["Highlight" .. key] = pic(h, "ListExpand", "HIGHLIGHT") end
		h.Name = at(words(h), "LEFT", 10, 0); h.Name:SetPoint("RIGHT", -20, 0); h.Name:SetJustifyH("LEFT")
		function h:CheckHighlightTitle() self.Name:SetTextColor(unpack(B.GOLD)) end
		function h:UpdateCollapsedState(on) self.Right:SetAtlas(on and "ListExpand_Right" or "ListExpand_Right_Expanded") end
		h:SetScript("OnEnter", function(self) self:CheckHighlightTitle(true) end); h:SetScript("OnLeave", function(self) self:CheckHighlightTitle(false) end)
		g.list, g.tall = {}, 46
		g.Container = at(child(g, "Frame", nil, 315, 70), "TOPLEFT", 13, -37)
		g.itemPool = pool(function() return item(g.Container, bar) end)
		function g:SetCollapsed(on) self.Header:UpdateCollapsedState(on); self.Container:SetShown(not on); self:SetHeight(on and 22 or 37 + self.tall) end
		function g:ApplyFilter()
			for f in self.itemPool:EnumerateActive() do f:ApplyFilter(not client.cooldownSearch or (f.data and f.data.name:find(client.cooldownSearch) ~= nil)) end
		end
		function g:RefreshLayout()
			self.itemPool:ReleaseAll()
			for i = 1, math.max(1, #self.list) do
				local f = self.itemPool:Acquire()
				f:Fill(self.list[i]); f:ClearAllPoints()
				if bar then f:SetPoint("TOPLEFT", 0, -(i - 1) * 46) else f:SetPoint("TOPLEFT", ((i - 1) % 7) * 46, -math.floor((i - 1) / 7) * 46) end
			end
			self.tall = bar and math.max(1, #self.list) * 46 or math.ceil(math.max(1, #self.list) / 7) * 46
			self:SetHeight(37 + self.tall)
			self:ApplyFilter()
		end
		return g
	end
	group = later(group)

	local function list(first, number, more)
		local all = {}
		for i = 1, number do all[i] = { icon = "Icon" .. (first + i) % 9 + 1, name = NAMES[(i - 1) % 4 + 1], unknown = more and i > 2 } end
		return all
	end
	local PAGES = {
		spells = { { "Essential Cooldowns", list(0, 9) }, { "Utility Cooldowns", list(3, 4) }, { "Not Displayed", list(5, 5, true), folded = true } },
		auras = { { "Tracked Buffs", {} }, { "Tracked Bars", list(1, 3, true), bar = true }, { "Not Displayed", {}, bar = true } },
	}
	client.cooldownPages = PAGES
	w.categoryPool = pool(function(bar) return group(w.CooldownScroll.Content, bar) end)
	-- One pool for each template, as CreateFramePoolCollection has.
	do
		local icons, bars = w.categoryPool, pool(function() return group(w.CooldownScroll.Content, true) end)
		w.categoryPool = { icons = icons, bars = bars }
		function w.categoryPool:Acquire(bar) return (bar and bars or icons):Acquire(false) end
		function w.categoryPool:ReleaseAll() icons:ReleaseAll(); bars:ReleaseAll() end
		function w.categoryPool:EnumerateActive()
			local all = {}
			for _, p in ipairs({ icons, bars }) do for g in p:EnumerateActive() do all[g] = true end end
			return pairs(all)
		end
	end
	for _, key in ipairs({ "shownSection", "hiddenSection" }) do
		filter[key] = group(filter.Scroll.Content)
		filter[key].Header.Name:SetText(key == "shownSection" and "Shown" or "Hidden"); filter[key].tall = 46
	end
	filter.shownSection:SetPoint("TOPLEFT"); filter.hiddenSection:SetPoint("TOPLEFT", filter.shownSection, "BOTTOMLEFT", 0, -18)
	function filter:Refresh()
		self.shownSection.list, self.hiddenSection.list = client.fewBuffs and {} or list(2, 6), {}
		self.shownSection:RefreshLayout(); self.hiddenSection:RefreshLayout()
	end
	function w:RefreshVisibleCategories() for g in self.categoryPool:EnumerateActive() do g:RefreshLayout() end end
	function w:ApplyFilter()
		for g in self.categoryPool:EnumerateActive() do g:ApplyFilter() end
		filter.shownSection:ApplyFilter(); filter.hiddenSection:ApplyFilter()
	end
	function w:RefreshLayout()
		self.categoryPool:ReleaseAll()
		local above
		for _, data in ipairs(PAGES[self.displayMode] or {}) do
			local g = self.categoryPool:Acquire(data.bar)
			g.list = data[2]; g.Header.Name:SetText(data[1]); g.Header:CheckHighlightTitle()
			g:ClearAllPoints(); if above then g:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -18) else g:SetPoint("TOPLEFT") end
			g:RefreshLayout(); g:SetCollapsed(data.folded or false)
			above = g
		end
		self:UpdateGroupBuffsTabState(); filter:Refresh()
	end
	-- The game hands this function itself to its event for new data, before any addon loads (CooldownViewerSettings.lua:946).
	local raw = w.RefreshLayout
	function client:cooldownData() raw(w) end
	function client:cooldownSettings(page, text)
		client.cooldownSearch = text
		w.displayMode = page or "spells"
		w.SpellsTab:SetChecked(w.displayMode == "spells"); w.AurasTab:SetChecked(w.displayMode == "auras"); w.GroupBuffsTab:SetChecked(w.displayMode == "groupBuffs")
		w.CooldownScroll:SetShown(w.displayMode ~= "groupBuffs"); filter:SetShown(w.displayMode == "groupBuffs")
		w.LayoutDropdown:SetWidth(220)
		w:Show(); w:RefreshLayout()
		return w
	end

	-- ---------------------------------------------------------------- its small windows
	local function border(d, key) d[key] = child(d); d[key]:SetAllPoints(d); d[key]:SetFrameLevel(d:GetFrameLevel()); for _ = 1, 9 do pic(d[key], "DiamondMetal") end end
	local function dialog(name, width, height, key)
		local d = at(child(env.UIParent, "Frame", name, width, height), "CENTER"); d:SetFrameLevel(20); d:Hide(); border(d, key); return d
	end
	local function under(t, above, y) t:ClearAllPoints(); t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, y); return t end
	local function alert(name, height, rows)
		local d = dialog(name, 310, height, "BG")
		d.Icon = at(pic(d, "Icon4", "BORDER", 64, 64), "TOPLEFT", 20, -20)
		d.Title = words(d, "Add Alert", B.WHITE, 18); d.Title:SetPoint("TOPLEFT", d.Icon, "TOPRIGHT", 10, -10)
		d.Name = under(words(d, "Power Word: Shield", B.GOLD, 16), d.Title, -10)
		d.CloseButton = at(plain(client.windowButton(d, nil, 24, 24)), "TOPRIGHT"); d.CloseButton.words:SetText("")
		d.AddButton = at(plain(B.button(d, nil, "Add Alert", 164, 22)), "BOTTOM", 0, 20)
		-- CooldownViewerEditAlertBase.lua:22: beside the window, a tab and 7 further.
		d:ClearAllPoints(); d:SetPoint("TOPLEFT", w, "TOPRIGHT", w.SpellsTab:GetWidth() + 7, 0)
		local above = d.Icon
		for i, row in ipairs(rows) do
			d[row[1]] = under(words(d, row[3], B.GOLD, 18), above, i == 1 and -30 or -30)
			d[row[2]] = under(M.dropdown(d, row[4]), d[row[1]], -5); d[row[2]]:SetSize(268, 25)
			above = d[row[2]]
		end
		return d
	end
	alert("CooldownViewerSettingsEditAlert", 385, { { "PrimaryLabel", "TypeDropdown", "Alert Type", "Sound" }, { "EventLabel", "EventDropdown", "When", "Available" }, { "PayloadLabel", "PayloadDropdown", "Sound", "Bell" } })
	alert("GroupBuffFilterEditVisualAlert", 230, { { "PrimaryLabel", "VisualDropdown", "Visual", "Glow" } })
	local function named(name, height)
		local d = dialog(name, 320, height, "Border")
		d.Title = at(words(d, "Name the New Layout", B.WHITE), "TOP", 0, -20)
		d.LayoutNameEditBox = M.field(d); d.LayoutNameEditBox:ClearAllPoints(); d.LayoutNameEditBox:SetSize(260, 32)
		d.CharacterSpecificLayoutCheckButton = child(d, "Frame", nil, 200, 32); d.CharacterSpecificLayoutCheckButton:SetPoint("TOP", d.LayoutNameEditBox, "BOTTOM", 0, -2)
		local tick = M.check(d.CharacterSpecificLayoutCheckButton, "none"); tick.none:SetText(""); tick.none = nil; d.CharacterSpecificLayoutCheckButton.Button = tick
		d.CharacterSpecificLayoutCheckButton.Label = at(words(d.CharacterSpecificLayoutCheckButton, "Character Specific Layout", B.GOLD), "LEFT", 32, 0)
		-- EditModeCheckButtonMixin, each time it shows.
		function d.CharacterSpecificLayoutCheckButton:UpdateDisplay() self.Label:SetTextColor(unpack(self.Button:IsEnabled() and B.WHITE or GRAY)) end
		d:SetScript("OnShow", function(self) self.CharacterSpecificLayoutCheckButton:UpdateDisplay() end)
		d.AcceptButton = at(plain(B.button(d, nil, "Save", 130, 22)), "BOTTOMLEFT", 25, 25); d.CancelButton = at(plain(B.button(d, nil, "Cancel", 130, 22)), "BOTTOMRIGHT", -25, 25)
		return d
	end
	local name = named("CooldownViewerLayoutDialog", 150); name.LayoutNameEditBox:SetPoint("TOP", 0, -40)
	local import = named("CooldownViewerImportLayoutDialog", 370); import.Title:SetText("Import Layout")
	import.EditBoxLabel, import.NameEditBoxLabel = at(words(import, "Import Text", B.GOLD), "TOPLEFT", 22, -40), at(words(import, "Layout Name", B.GOLD), "TOPLEFT", 22, -250)
	local box, paper = child(import, "ScrollFrame", nil, 270, 175), nil
	box:SetPoint("TOP", 0, -60); import.ImportBox = box
	for _, key in ipairs({ "TopLeftTex", "TopRightTex", "TopTex", "BottomLeftTex", "BottomRightTex", "BottomTex", "LeftTex", "RightTex", "MiddleTex" }) do box[key] = pic(box, "Common-Input-Border", "BACKGROUND") end
	paper = child(box, "EditBox", nil, 252, 175); paper.font, paper.fontSize = "Fonts\\FRIZQT__.TTF", 12
	box.CharCount = words(box, ""); box.CharCount:Hide()
	box.EditBox = paper; box.ScrollBar = B.bar(box); box.ScrollBar:SetPoint("RIGHT"); box:SetScrollChild(paper); paper:SetPoint("TOPLEFT")
	paper.Instructions = at(words(paper, "Paste the text here", GRAY), "TOPLEFT")
	import.LayoutNameEditBox:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -24)

	-- ---------------------------------------------------------------- the bar before a match
	local tracker = at(child(env.UIParent, "Frame", "TimerTracker", 1, 1), "TOP", 0, -155)
	tracker.timerList = {}
	local start = later(function(index)
		local t = child(env.UIParent, "Frame", "TimerTrackerTimer" .. index, 206, 26)
		t:SetPoint("TOP", 0, -155 - 24 * index)
		t.bar = child(t, "StatusBar", "TimerTrackerTimer" .. index .. "StatusBar", 195, 13); t.bar:SetPoint("TOP", 0, -2)
		t.free = false
		pic(t.bar, "Black", "BACKGROUND")
		t.bar:SetStatusBarTexture("UI-StatusBar"); t.bar:SetStatusBarColor(1, 0, 0)
		t.bar.timeText = at(words(t.bar, "", B.WHITE, 10), "CENTER"); pic(t.bar, "UI-CastingBar-Border", "OVERLAY", 256, 64):SetPoint("TOP", 0, 25)
		return t
	end)
	env.TimerTracker_StartTimerOfType = function(self, _, seconds, whole)
		local t
		for _, one in ipairs(self.timerList) do if one.free then t = one end end
		if not t then t = start(#self.timerList + 1); self.timerList[#self.timerList + 1] = t end
		t.free = false; t:Show()
		t.bar:SetMinMaxValues(0, whole); t.bar:SetValue(seconds); t.bar.timeText:SetText(string.format("%d:%02d", seconds / 60, seconds % 60))
	end
	function client:countdown(seconds) env.TimerTracker_StartTimerOfType(tracker, 1, seconds, 60); return tracker.timerList[#tracker.timerList] end

	client:remember(before)
end
