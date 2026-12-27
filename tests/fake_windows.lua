-- The game's character window and its menu, built like Blizzard_UIPanels_Game/Camelot and Blizzard_GameMenu.
-- client:character(page), client:gear(slot, icon, r, g, b), client:rows(list, rows), client:gameMenu(words, disabled).
return function(Fake, client, env, options)
	local GOLD = { 1, 0.82, 0 }
	local function at(w, ...) w:SetPoint(...); return w end
	local function atlas(frame, name, layer, width, height)
		local t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetAtlas(name)
		if width then t:SetSize(width, height) else t:SetAllPoints(frame) end
		return t
	end
	local function words(frame, text, color, size)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		return f
	end
	local function child(parent, kind, name, width, height)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		f:SetSize(width or 1, height or 1)
		return f
	end
	local function method(w, name, fn) w[name] = fn or function() end end
	local function button(parent, name, width, height, kind)
		local b = child(parent, kind or "Button", name, width, height)
		for _, state in ipairs({ "Normal", "Pushed", "Highlight", "Checked", "DisabledChecked" }) do
			local t = atlas(b, "Game" .. state, state == "Highlight" and "HIGHLIGHT" or "ARTWORK")
			t:SetShown(state == "Normal")
			b["Get" .. state .. "Texture"] = function() return t end
			b["Set" .. state .. "Texture"] = function(_, path) t:SetTexture(path) end
			b["Set" .. state .. "Atlas"] = function(_, name) t:SetAtlas(name) end
			b["Set" .. state .. "FontObject"] = function(self, font) self[state .. "Font"] = font; self:showFont() end
		end
		b.SetDisabledFontObject = function(self, font) self.DisabledFont = font; self:showFont() end
		b.words = words(b)
		at(b.words, "CENTER")
		function b:GetFontString() return self.words end
		function b:GetText() return self.words.text end
		function b:SetText(text) self.words:SetText(text) end
		function b:showFont()
			local font = self.enabled and self.NormalFont or self.DisabledFont
			if font then self.words:SetFont(font.font, font.fontSize, ""); self.words:SetTextColor(unpack(font.painted)) end
		end
		function b:SetEnabled(on)
			if on ~= self.enabled then
				self.enabled = on
				local fn = self.scripts[on and "OnEnable" or "OnDisable"]
				if fn then fn(self) end
			end
			self:showFont()
		end
		Fake.switches(b)
		function b:SetChecked(on) self.checked = on; self:GetCheckedTexture():SetShown(on) end
		function b:GetChecked() return self.checked end
		return b
	end
	-- For the other stand-ins of the game's windows.
	client.windowButton = button
	-- The game's glow around the window that the controller is in (FocusEffects.lua:40, FocusEffectTemplates.xml:11).
	-- header: the frame that gets a second picture. dialog: the kind of its questions, which lies at the very back.
	function client.focusGlow(frame, header, dialog)
		local glow = child(frame)
		glow:SetPoint("TOPLEFT", -6, 6); glow:SetPoint("BOTTOMRIGHT", 6, -6)
		glow.GlowTexture = atlas(glow, "GameGlow", "BACKGROUND")
		glow.GlowTexture:SetVertexColor(1, 0.9, 0.4)
		if header then
			glow.HeaderGlowTexture = atlas(glow, "GameGlow", "BACKGROUND")
			glow.HeaderGlowTexture:SetAllPoints(header)
		end
		if dialog then glow:SetFrameStrata("BACKGROUND") end
		glow:SetFrameLevel(dialog and 0 or 505)
		glow:Hide()
		frame.FrameGlow = glow
		return glow
	end
	env.CreateFont = env.CreateFont or function(name)
		local font = {}
		function font:SetFont(path, size) self.font, self.fontSize = path, path:find("TonalUI", 1, true) and math.max(size, 14) or size end
		function font:SetFontHeight(size) self.fontSize = size end
		function font:GetFont() return self.font, self.fontSize, "" end
		function font:SetTextColor(r, g, b) self.painted = { r, g, b } end
		env[name] = font
		return font
	end
	env.ScrollUtil = env.ScrollUtil or {}
	env.ScrollUtil.AddInitializedFrameCallback = function(box, fn, owner) assert(owner); box.told[#box.told + 1] = function(row, data) fn(owner, row, data) end end

	-- ----------------------------------------------------------------- shared
	local function scrollBar(parent, box)
		local bar = child(parent, "Frame", nil, 8, 1)
		at(bar, "TOPLEFT", box, "TOPRIGHT", 5, -2); at(bar, "BOTTOMLEFT", box, "BOTTOMRIGHT", 5, 4)
		bar.Track = child(bar, "Frame", nil, 8, 1)
		at(bar.Track, "TOP", 0, -19); at(bar.Track, "BOTTOM", 0, 19)
		atlas(bar.Track, "track")
		bar.Track.Thumb = child(bar.Track, "Button", nil, 8, 80)
		at(bar.Track.Thumb, "TOP")
		atlas(bar.Track.Thumb, "thumb")
		bar.Back, bar.Forward = child(bar, "Button"), child(bar, "Button")
		bar.Back.Texture, bar.Forward.Texture = atlas(bar.Back, "up"), atlas(bar.Forward, "down")
		return bar
	end
	local function list(pane, l, t, r, b, host)
		local box = child(pane)
		box:SetPoint("TOPLEFT", host or pane, "TOPLEFT", l, t)
		box:SetPoint("BOTTOMRIGHT", host or pane, "BOTTOMRIGHT", r, b)
		box.told, box.rows, box.data, box.pad = {}, {}, {}, { 0, 0, 0, 0 }
		atlas(child(box), "UI-Character-Info-ScrollLine-Long", nil, 300, 8)
		function box:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
		function box:FindElementData(i) return self.data[i] end
		function box:FindElementDataIndex(data) for i, d in ipairs(self.data) do if d == data then return i end end end
		pane.ScrollBox, pane.ScrollBar = box, scrollBar(pane, box)
		return box
	end
	client.meterList = list
	-- Rows are kept and filled again, as in the game.
	function client:rows(box, makers)
		local y, pad = box.pad[1], box.pad
		box.data = {}
		for i, make in ipairs(makers) do box.data[i] = { isHeader = make.header or false } end
		for i, make in ipairs(makers) do
			local row = box.rows[i] or make.new(box)
			box.rows[i] = row
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", pad[2], -y); row:SetPoint("TOPRIGHT", -pad[3], -y)
			make.fill(row)
			y = y + row:GetHeight() + pad[4]
			for _, fn in ipairs(box.told) do fn(row, box.data[i]) end
		end
	end
	local function bar(parent, width)
		local b = child(parent, "Frame", nil, width or 160, 29)
		atlas(b, "common-stat-bar-BG", "BACKGROUND")
		b.FillArea = child(b)
		at(b.FillArea, "TOPLEFT", 6, 0); at(b.FillArea, "BOTTOMRIGHT", -6, 0)
		b.Fill = atlas(b, "common-stat-bar-white", "BORDER", 10, 15)
		at(b.Fill, "LEFT", b.FillArea, "LEFT")
		b.Mask = b:CreateMaskTexture()
		b.Mask:SetAllPoints(b)
		b.Fill:AddMaskTexture(b.Mask)
		b.Text = words(b, "", { 1, 1, 1 })
		at(b.Text, "CENTER")
		function b:SetFillPercent(p) self.Fill:SetShown(p > 0); self.Fill:SetWidth(p * self.FillArea:GetWidth()) end
		return b
	end
	client.statBar = bar
	local function side(parent)
		local p = child(parent)
		at(p, "TOPLEFT", env.CharacterFrame.RightPaneHost, "TOPLEFT", 16, -14); at(p, "BOTTOMRIGHT", env.CharacterFrame.RightPaneHost, "BOTTOMRIGHT", -12, 14)
		p:SetFrameStrata("HIGH")
		p.Title, p.Subtitle, p.EmptyText = words(p, "", nil, 14), words(p, "", { 1, 1, 1 }), words(p)
		at(p.Title, "TOP"); at(p.Subtitle, "TOP", p.Title, "BOTTOM", 0, -3); at(p.EmptyText, "CENTER", 0, 30)
		p.Divider = atlas(p, "UI-Character-Info-ScrollLine", "BORDER", 195, 8)
		at(p.Divider, "TOP", p.Subtitle, "BOTTOM", 0, -4)
		p.Description = child(p, nil, nil, 1, 60)
		at(p.Description, "TOP", p.Divider, "BOTTOM", 0, -6); at(p.Description, "LEFT"); at(p.Description, "RIGHT", -14, 0)
		p.Description.ScrollBox = child(p.Description)
		local holder = child(p.Description.ScrollBox)
		p.Description.ScrollBox.FontStringContainer = holder
		holder.FontString = words(holder, "", { 1, 1, 1 })
		holder.FontString:SetWidth(185); at(holder.FontString, "TOPLEFT", p.Description, "TOPLEFT"); holder.FontString:SetJustifyH("LEFT")
		p.DescriptionScrollBar = scrollBar(p, p.Description)
		p.DescriptionScrollBar:Hide()
		-- Without a size until the game lays it out for the first time.
		p.Content = child(p)
		p.Content.fixedWidth = 195
		at(p.Content, "TOP", p.Description, "BOTTOM", 0, -6)
		p.Footer = child(p, nil, nil, 1, 80)
		at(p.Footer, "BOTTOMLEFT"); at(p.Footer, "BOTTOMRIGHT")
		p.used = 0
		function p:AcquireRow(kind)
			self.Content:SetSize(195, 10)
			local row = child(self.Content, nil, nil, 195, kind == "category" and 40 or 16)
			at(row, "TOPLEFT", 0, -self.used)
			self.used = self.used + row:GetHeight() + 2
			if kind == "category" then row.Background = atlas(row, "UI-Character-Info-Title", "BACKGROUND") end
			row.Label = words(row)
			at(row.Label, kind == "category" and "CENTER" or "LEFT")
			if kind == "icon" then row.IconSlot, row.Icon = atlas(row, "slot", "BACKGROUND", 34, 34), at(atlas(row, "Icon2", "ARTWORK", 32, 32), "LEFT", 1, 0); row:SetHeight(34); row.Label:ClearAllPoints(); at(row.Label, "LEFT", 40, 0); self.used = self.used + 18 end
			if kind ~= "category" then row.Value = words(row); at(row.Value, "RIGHT") end
			return row
		end
		function p:AddRow(label, value, color)
			local row = self:AcquireRow()
			row.Label:SetText(label); row.Label:SetTextColor(unpack(color or GOLD))
			row.Value:SetText(value); row.Value:SetTextColor(1, 1, 1)
			return row
		end
		function p:AddCategory(text) local row = self:AcquireRow("category"); row.Label:SetText(text); return row end
		function p:LayoutRows() end
		return p
	end
	local function check(parent, label, above, y)
		local c = button(parent, nil, 26, 26, "CheckButton")
		if above then at(c, "TOPLEFT", above, "BOTTOMLEFT", 0, -2) else at(c, "TOPLEFT", parent.Footer, "TOPLEFT", -4, 0) end
		c.Label = words(c, label)
		at(c.Label, "LEFT", c, "RIGHT", 2, 0)
		return c
	end
	local function threeSlice(parent, width, height, text)
		local b = button(parent, nil, width, height)
		b.Left, b.Right, b.Center = atlas(b, "128-RedButton-Left", "BACKGROUND"), atlas(b, "128-RedButton-Right", "BACKGROUND"), atlas(b, "_128-RedButton-Center", "BACKGROUND")
		b:SetText(text)
		return b
	end

	-- ----------------------------------------------------------------- the window
	local window = child(env.UIParent, "Frame", "CharacterFrame", 631, 484)
	at(window, "CENTER", 0, 20)
	window:SetFrameLevel(3)
	window:Hide()
	window.NineSlice = child(window)
	window.NineSlice:SetAllPoints(window)
	atlas(window.NineSlice, "GameFrame")
	window.PortraitContainer = child(window)
	client.focusGlow(window)
	at(window.PortraitContainer, "TOPLEFT")
	window.PortraitContainer:SetFrameLevel(400)
	window.PortraitContainer.portrait = atlas(window.PortraitContainer, "Icon4", "OVERLAY", 62, 62)
	at(window.PortraitContainer.portrait, "TOPLEFT", -5, 7)
	window.PortraitContainer.CircleMask = window.PortraitContainer:CreateMaskTexture()
	window.PortraitContainer.CircleMask:SetTexture("CircleMask")
	window.PortraitContainer.CircleMask:SetAllPoints(window.PortraitContainer.portrait)
	window.PortraitContainer.portrait:AddMaskTexture(window.PortraitContainer.CircleMask)
	window.TitleContainer = child(window, nil, nil, 1, 20)
	at(window.TitleContainer, "TOPLEFT", 58, -1); at(window.TitleContainer, "TOPRIGHT", -24, -1)
	window.TitleContainer:SetFrameLevel(510)
	window.TitleContainer.TitleText = words(window.TitleContainer, "")
	window.CloseButton = button(window, "CharacterFrameCloseButton", 24, 24)
	at(window.CloseButton, "TOPRIGHT")
	window.CloseButton:SetFrameLevel(510)
	window.LeftPaneHost = child(window, nil, "CharacterFrameLeftPaneHost", 398, 1)
	at(window.LeftPaneHost, "TOPLEFT", 0, -20); at(window.LeftPaneHost, "BOTTOMLEFT")
	atlas(window.LeftPaneHost, "UI-Character-Info-General-BG", "BACKGROUND")
	window.RightPaneHost = child(window, nil, "CharacterFrameRightPaneHost", 233, 1)
	at(window.RightPaneHost, "TOPLEFT", window.LeftPaneHost, "TOPRIGHT"); at(window.RightPaneHost, "BOTTOMLEFT", window.LeftPaneHost, "BOTTOMRIGHT")
	atlas(window.RightPaneHost, "UI-Character-Info-Stat-BG", "BACKGROUND")
	window.RightPaneHost.StoneBg = atlas(window.RightPaneHost, "UI-Character-Info-Stat-StoneBG3", "ARTWORK", 233, 56)
	at(window.RightPaneHost.StoneBg, "TOPLEFT")
	local divider = child(window.RightPaneHost)
	divider:SetFrameLevel(505)
	atlas(divider, "common-framedivider")
	window.RightPaneToggleButton = button(window, nil, 28, 28)
	at(window.RightPaneToggleButton, "TOPRIGHT", window.LeftPaneHost, "TOPRIGHT", -6, -6)
	window.RightPaneToggleButton:SetFrameLevel(510)
	method(window, "UpdateRightPaneToggleButton", function(self) self.RightPaneToggleButton:GetNormalTexture():SetTexture("arrow") end)
	local TITLES = { PaperDollFrame = "Tester Realm", ReputationFrame = "Reputation", SkillsFrame = "Skills", PVPRankFrame = "PvP", TokenFrame = "Currency", StatisticsFrame = "Statistics" }
	-- CharacterFrame.lua:232-240: the specialization with the gear, else the face.
	method(window, "UpdatePortrait", function(self)
		local portrait = self.PortraitContainer.portrait
		if self.activeSubframe == "PaperDollFrame" then portrait:SetTexCoord(0, 1, 0, 1); portrait:SetTexture("Specialization") else portrait:SetTexture("Face") end
	end)
	method(window, "UpdateTitle", function(self) self.TitleContainer.TitleText:SetText(TITLES[self.activeSubframe] or ""); self.TitleContainer.TitleText:SetTextColor(unpack(GOLD)) end)
	function client:collapse(on)
		window.RightPaneHost:SetShown(not on)
		env.PaperDollSidebarTabs:SetShown(not on)
		env.CharacterStatsPaneScrollBox:SetShown(not on)
		window:SetSize(on and 398 or 631, 484)
		window:UpdateRightPaneToggleButton()
	end

	window.ModeTabs = child(window, nil, nil, 64, 384)
	at(window.ModeTabs, "TOPLEFT", window, "TOPRIGHT", 0, -30)
	window.ModeTabs.Tabs = {}
	for i = 1, 6 do
		local tab = child(window.ModeTabs, "Frame", "CharacterFrameModeTab" .. i, 64, 55)
		at(tab, "TOPLEFT", window.ModeTabs, "TOPLEFT", 0, -(i - 1) * 57)
		for key, layer in pairs({ Background = "BACKGROUND", Icon = "ARTWORK", SelectedTexture = "OVERLAY", TabGlow = "OVERLAY", HighlightTexture = "HIGHLIGHT" }) do tab[key] = atlas(tab, "common-sidetab", layer) end
		tab.HighlightTexture:Hide()
		method(tab, "SetChecked", function(self, on) self.SelectedTexture:SetShown(on) end)
		window.ModeTabs.Tabs[i] = tab
	end
	method(window, "UpdateTabLayout", function(self)
		local above
		for _, tab in ipairs(self.ModeTabs.Tabs) do
			tab:ClearAllPoints()
			if tab:IsShown() then
				if above then tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2) else tab:SetPoint("TOPLEFT", self.ModeTabs, "TOPLEFT") end
				above = tab
			end
		end
	end)
	local PAGES = { "PaperDollFrame", "ReputationFrame", "SkillsFrame", "PVPRankFrame", "TokenFrame", "StatisticsFrame" }
	for _, name in ipairs(PAGES) do
		local page = child(window, nil, name)
		page:SetAllPoints(window)
		page:SetFrameLevel(3)
		page:Hide()
	end

	-- ----------------------------------------------------------------- gear
	local doll = env.PaperDollFrame
	doll.TopBackgroundStripHost = child(doll, nil, nil, 1, 36)
	at(doll.TopBackgroundStripHost, "TOPLEFT", window.LeftPaneHost, "TOPLEFT"); at(doll.TopBackgroundStripHost, "TOPRIGHT", window.LeftPaneHost, "TOPRIGHT")
	atlas(doll.TopBackgroundStripHost, "rock")
	for name, key in pairs({ PaperDollLevelInfo = "CharacterLevelText", PaperDollPetLevelInfo = "PetCharacterLevelText" }) do
		local line = child(doll, nil, name, 220, 20)
		line:SetFrameStrata("HIGH")
		at(line, "CENTER", doll.TopBackgroundStripHost, "CENTER", 0, -2)
		env[key] = words(line, "Level 60 Mage")
		at(env[key], "CENTER")
	end
	env.PaperDollPetLevelInfo:Hide()
	local scene = child(doll)
	doll.CharacterModelScene = scene
	at(scene, "TOPLEFT", window.LeftPaneHost, "TOPLEFT", 0, -36); at(scene, "BOTTOMRIGHT", window.LeftPaneHost, "BOTTOMRIGHT")
	for _, key in ipairs({ "BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight", "BackgroundOverlay" }) do scene[key] = atlas(scene, "room", "BACKGROUND") end
	-- client.races: { player = "Scourge", target = "Orc" }.
	client.races = { player = "NightElf", target = "Orc" }
	env.UnitRace = function(u) assert(u, "no unit"); if client.races[u] then return "a race", client.races[u], 1 end end
	env.C_Texture = env.C_Texture or {}
	local info = env.C_Texture.GetAtlasInfo
	env.C_Texture.GetAtlasInfo = function(name) if name:find("^bags%-item%-slot%-") then return { file = name, width = 64, height = 64, leftTexCoord = 0, rightTexCoord = 0.5, topTexCoord = 0, bottomTexCoord = 0.5 } end if name:find("^transmog%-background") then return not name:find("murloc") and { width = 294, height = 494 } or nil end return info and info(name) end
	env.SetPaperDollBackground = function(model, u) model.BackgroundTopLeft:SetTexture("room1"); model.BackgroundOverlay:SetAlpha(0.85) end
	function client:room() env.SetPaperDollBackground(scene, "player") end
	scene.ControlFrame = child(scene, nil, nil, 120, 32)
	at(scene.ControlFrame, "TOP", window.LeftPaneHost, "TOP", 0, -40)
	for i, key in ipairs({ "zoomInButton", "zoomOutButton", "rotateLeftButton", "rotateRightButton", "resetButton" }) do
		local b = button(scene.ControlFrame, nil, 32, 32)
		at(b, "LEFT", (i - 1) * 26 - 6, 0)
		b.Icon = atlas(b, "Icon3", "OVERLAY", 16, 16)
		at(b.Icon, "CENTER")
		scene.ControlFrame[key] = b
	end
	env.PetPaperDollFrameExpBar = bar(scene, 257)
	at(env.PetPaperDollFrameExpBar, "BOTTOM", window.LeftPaneHost, "BOTTOM", 0, 20)
	env.PetPaperDollFrameExpBar:Hide()
	-- The game shows it whenever the mood changes, on every page.
	local face = at(child(scene, nil, "PetPaperDollPetHappinessInfo", 24, 23), "TOPLEFT", window.LeftPaneHost, "TOPLEFT", 22, -60)
	face.Texture = atlas(face, "UI-PetHappiness", "BACKGROUND")
	face:Hide()
	function face:UpdateHappiness() self:SetShown(client.mood ~= nil) end
	function client:petPage(on) env.PaperDollItemsFrame:SetShown(not on); face:UpdateHappiness(); env.PetPaperDollFrameExpBar:SetShown(on) end

	local gear, slots = {}, {}
	env.GetInventoryItemTexture = function(unit, id) assert(unit == "player"); return gear[id] and gear[id].icon end
	env.PaperDollItemSlotButton_Update = function(b)
		local item = gear[b:GetID()]
		b.icon:SetTexture(item and item.icon or "EmptySlot")
		b.IconBorder:SetShown(item ~= nil and item.color ~= nil)
		if item and item.color then b.IconBorder:SetTexture("WhiteIconFrame"); b.IconBorder:SetVertexColor(unpack(item.color)) end
	end
	env.EquipmentFlyoutPopoutButton_RefreshVisualState = function(b)
		b:SetNormalAtlas("pull"); b:SetPushedAtlas("pull"); b:SetHighlightAtlas("pull")
		local upright = b:GetParent().flyoutDirection == "UP"
		b:SetSize(upright and 43 or 20, upright and 20 or 43)
	end
	local items = child(doll, nil, "PaperDollItemsFrame")
	items:SetAllPoints(doll)
	items:SetFrameLevel(100)
	local function slot(name, id, size)
		local b = button(items, "Character" .. name .. "Slot", size or 37, size or 37)
		b:SetScript("OnClick", function() client.usedSlot = id end)
		function b:GetID() return id end
		b.icon, b.IconBorder = atlas(b, "EmptySlot", "BORDER"), atlas(b, "WhiteIconFrame", "OVERLAY")
		b.Count = words(b, "", { 1, 1, 1 })
		at(b.Count, "BOTTOMRIGHT", -5, 2)
		if size then
			atlas(b, "UI-Character-Info-GearSlotSmall", "BACKGROUND")
			atlas(child(b), "UI-Character-Info-GearSlot-Arrow", nil, 10, 10)
		else
			b.BorderFrame = child(b)
			at(b.BorderFrame, "CENTER")
			at(atlas(b.BorderFrame, "UI-Character-Info-GearSlot", "BACKGROUND", 46, 46), "CENTER")
			b.Cooldown = child(b, "Cooldown")
			b.Cooldown:SetAllPoints(b)
			b.ignoreTexture = atlas(b, "leave", "OVERLAY", 40, 40)
			b.ignoreTexture:Hide()
			b.flyoutDirection = id > 16 and "UP" or id > 8 and "LEFT" or "RIGHT"
			b.popoutButton = button(b, nil, 20, 43)
			b.popoutButton:SetFrameLevel(b:GetFrameLevel() - 3)
			local way = b.flyoutDirection
			if way == "UP" then at(b.popoutButton, "BOTTOM", b, "TOP", 0, 5) elseif way == "LEFT" then at(b.popoutButton, "RIGHT", b, "LEFT", -5, 0) else at(b.popoutButton, "LEFT", b, "RIGHT", 5, 0) end
			b.popoutButton:Hide()
			env.EquipmentFlyoutPopoutButton_RefreshVisualState(b.popoutButton)
		end
		slots[id] = b
		env.PaperDollItemSlotButton_Update(b)
		return b
	end
	for i, name in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist" }) do at(slot(name, i), "TOPLEFT", window.LeftPaneHost, "TOPLEFT", 24, -60 - (i - 1) * 43) end
	for i, name in ipairs({ "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1" }) do at(slot(name, 8 + i), "TOPRIGHT", window.LeftPaneHost, "TOPRIGHT", -20, -60 - (i - 1) * 43) end
	for i, name in ipairs({ "MainHand", "SecondaryHand", "Ranged" }) do at(slot(name, 16 + i), "BOTTOM", window.LeftPaneHost, "BOTTOM", -60 + (i - 1) * 43, 30) end
	at(slot("Ammo", 0, 27), "LEFT", slots[19], "RIGHT", 19, 0)
	function client:gear(id, icon, ...)
		gear[id] = icon and { icon = icon, color = (...) and { ... } } or nil
		env.PaperDollItemSlotButton_Update(slots[id])
		return slots[id]
	end

	-- The list of items beside a slot.
	local flyout = child(doll, nil, "EquipmentFlyoutFrame", 43, 43)
	flyout:Hide()
	flyout:SetFrameStrata("HIGH")
	flyout.Highlight = atlas(flyout, "light", "OVERLAY", 50, 50)
	flyout.buttons = {}
	flyout.buttonFrame = child(flyout)
	flyout.buttonFrame.bg1 = atlas(flyout.buttonFrame, "back", "BACKGROUND")
	local pages = child(flyout, nil, nil, 214, 41)
	flyout.NavigationFrame = pages
	at(pages, "TOPLEFT", flyout.buttonFrame, "BOTTOMLEFT", -5, 0)
	pages.BottomBackground = atlas(pages, "back", "BACKGROUND")
	pages.PreviousPageText, pages.NextPageText = at(words(pages, "Prev", { 1, 1, 1 }), "LEFT", 36, 1), at(words(pages, "Next", { 1, 1, 1 }), "RIGHT", -33, 1)
	pages.PrevButton, pages.NextButton = at(button(pages, nil, 32, 32), "LEFT", 6, 1), at(button(pages, nil, 32, 32), "RIGHT", -3, 1)
	env.EquipmentFlyout_UpdateItems = function()
		local shown, count = flyout.items, #flyout.items
		for i = 1, count do
			local b = flyout.buttons[i]
			if not b then
				b = button(flyout.buttonFrame, nil, 37, 37)
				b.icon, b.IconBorder, b.Count = atlas(b, "EmptySlot", "BORDER"), atlas(b, "WhiteIconFrame", "OVERLAY"), words(b, "", { 1, 1, 1 })
				at(b.Count, "BOTTOMRIGHT", -5, 2)
				b.cooldown = child(b, "Cooldown")
				b.cooldown:SetAllPoints(b)
				at(b, "TOPLEFT", 3 + (i - 1) % 5 * 41, -3 - math.floor((i - 1) / 5) * 42)
				flyout.buttons[i] = b
			end
			b.icon:SetTexture(shown[i].icon)
			b:GetNormalTexture():SetVertexColor(1, 1, 1)
			b.IconBorder:SetShown(shown[i].color ~= nil)
			if shown[i].color then b.IconBorder:SetVertexColor(unpack(shown[i].color)) end
		end
		pages:SetShown(flyout.paged or false)
		pages.PrevButton:SetEnabled(false)
		local wide = math.min(count, 5)
		flyout.buttonFrame:SetSize(wide * 41 - 1, 43 + math.floor((count - 1) / 5) * 42)
		at(flyout, "TOPLEFT", flyout.button, "TOPLEFT", -3, 3)
		at(flyout.buttonFrame, "TOPLEFT", flyout.button.popoutButton, "TOPRIGHT", 0, -3)
	end
	function client:flyout(id, list, paged)
		for _, b in pairs(slots) do if b.popoutButton then b.popoutButton:Show(); env.EquipmentFlyoutPopoutButton_RefreshVisualState(b.popoutButton) end end
		flyout.button, flyout.items, flyout.paged = slots[id], list, paged
		slots[id].popoutButton.flyoutLocked = true
		env.EquipmentFlyoutPopoutButton_RefreshVisualState(slots[id].popoutButton)
		env.EquipmentFlyout_UpdateItems()
		flyout:Show()
		return flyout
	end

	local sides = child(window, nil, "PaperDollSidebarTabs", 233, 85)
	at(sides, "TOP", window.RightPaneHost, "TOP", 0, -4)
	sides:Hide()
	for i = 1, 4 do
		local tab = button(sides, "PaperDollSidebarTab" .. i, 42, 42, "CheckButton")
		at(tab, "TOP", (i - 2) * 42, -5)
		tab.Icon = atlas(tab, "SideIcon", "BACKGROUND")
		tab:SetChecked(i == 1)
		tab:SetShown(i < 4)
	end
	env.CharacterStatsPaneScrollBox, env.CharacterStatsPanePetScrollBox = child(window), child(window)
	doll.TitleManagerPane, doll.EquipmentManagerPane = child(doll), child(doll)
	for i, pane in ipairs({ env.CharacterStatsPaneScrollBox, env.CharacterStatsPanePetScrollBox, doll.TitleManagerPane, doll.EquipmentManagerPane }) do
		at(pane, "TOPLEFT", window.RightPaneHost.StoneBg, "BOTTOMLEFT"); at(pane, "BOTTOMRIGHT", window.RightPaneHost, "BOTTOMRIGHT")
		pane.Border = atlas(pane, "common-insideframe", "BORDER")
		pane:Hide()
		if i == 4 then list(pane, 5, -8, -20, 105).pad = { 0, 3, 0, 2 } else list(pane, 10, -8, -30, 30).pad = { i == 3 and 4 or 0, i == 3 and 2 or 0, 0, 0 } end
	end
	local function stat(height, title)
		return { new = function(box)
			local row = child(box, nil, nil, 187, height)
			row.Background = atlas(row, "UI-Character-Info-Line-Bounce2", "BACKGROUND")
			if title then
				row.Title = words(row, "", { 1, 1, 1 })
				at(row.Title, "CENTER", 0, 1)
			else
				row.Label, row.Value = words(row), words(row, "", { 1, 1, 1 })
				at(row.Label, "LEFT", 11, 0); at(row.Value, "RIGHT", -8, 0)
			end
			return row
		end }
	end
	function client:stats(data)
		local made = {}
		for i, entry in ipairs(data) do
			local m = stat(entry[2] and 23 or 40, not entry[2])
			m.header = not entry[2]
			m.fill = function(row)
				row.Background:SetShown(i % 2 == 1)
				if row.Title then row.Title:SetText(entry[1]) else row.Label:SetText(entry[1]); row.Value:SetText(entry[2]) end
			end
			made[i] = m
		end
		self:rows(env.CharacterStatsPaneScrollBox.ScrollBox, made)
	end
	local sets = doll.EquipmentManagerPane
	sets.EquipSet, sets.SaveSet = threeSlice(sets, 99, 28, "Equip"), threeSlice(sets, 99, 28, "Save")
	at(sets.EquipSet, "BOTTOM", -50, 20); at(sets.SaveSet, "BOTTOM", 50, 20)
	env.PAPERDOLL_NEWEQUIPMENTSET = "New Set"
	sets.NewSet = button(sets, nil, 180, 34)
	at(sets.NewSet, "BOTTOM", 0, 50)
	sets.NewSet.StateTexture = atlas(sets.NewSet, "common-button-tertiary-normal", "BACKGROUND")
	at(words(sets.NewSet, "New Set", { 0, 1, 0 }), "LEFT", 35, 0)
	function client:sets(names)
		local made = {}
		for i, entry in ipairs(names) do
			made[i] = { new = function(box)
				local row = button(box, nil, 169, 44)
				row.normal = row:GetNormalTexture(); row.normal:Hide()
				atlas(row, "UI-Character-Info-OutfitCard", "BACKGROUND")
				row.HighlightBar, row.SelectedBar = atlas(row, "UI-Character-Info-OutfitCard-Hover", "BACKGROUND"), atlas(row, "UI-Character-Info-OutfitCard-Selected", "BACKGROUND")
				row.HighlightBar:Hide()
				row.icon = atlas(row, "Icon2", "ARTWORK", 36, 36)
				at(row.icon, "LEFT", 4, 0)
				atlas(row, "UI-Character-Info-OutfitIcon-Frame", "ARTWORK", 40, 40)
				row.text = words(row, "")
				at(row.text, "LEFT", 55, 0)
				row.Check = at(atlas(row, "UI-Character-Info-Icon-Tick", "BORDER", 16, 16), "RIGHT", -23, 0)
				row.DeleteButton, row.EditButton = at(button(row, nil, 14, 14), "BOTTOMRIGHT", -21, 2), button(row, nil, 16, 16)
				at(row.EditButton, "RIGHT", row.DeleteButton, "LEFT", -1, 0)
				for _, b in ipairs({ row.DeleteButton, row.EditButton }) do b:GetNormalTexture():Hide(); b.texture = atlas(b, "tool") end
				return row
			end, fill = function(row)
				row.Check:SetShown(entry.worn or false)
				row.DeleteButton:SetShown(entry.over or false); row.EditButton:SetShown(entry.over or false)
				row.text:SetText(entry.name); row.text:SetTextColor(unpack(entry.lost and { 1, 0.1, 0.1 } or GOLD)); row.SelectedBar:SetShown(entry.selected or false)
			end }
		end
		self:rows(sets.ScrollBox, made)
	end
	function client:titles(names)
		local made = {}
		for i, name in ipairs(names) do
			made[i] = { new = function(box)
				local row = button(box, nil, 169, 22)
				row:GetNormalTexture():Hide()
				row.Stripe, row.Check, row.SelectedBar = atlas(row, "stripe", "BACKGROUND"), atlas(row, "check", "BORDER", 16, 16), atlas(row, "bar", "OVERLAY")
				at(row.Check, "LEFT", 8, 0)
				row.text = words(row, "")
				at(row.text, "LEFT", row.Check, "RIGHT", 3, 0)
				return row
			end, fill = function(row) row.text:SetText(name); row.Check:SetShown(i == 1); row.SelectedBar:SetShown(i == 1) end }
		end
		self:rows(doll.TitleManagerPane.ScrollBox, made)
	end

	-- The window that names a set.
	local popup = child(doll, nil, "GearManagerPopupFrame", 525, 495)
	popup:SetFrameLevel(50)
	popup:Hide()
	at(popup, "TOPLEFT", doll, "TOPRIGHT", 0, 5)
	popup.BG = atlas(popup, "black", "BACKGROUND")
	local box = child(popup)
	box:SetAllPoints(popup)
	popup.BorderBox = box
	atlas(box, "SelectionFrame", "BORDER")
	box.EditBoxHeaderText = at(words(box, "Enter Set Name (Max 16 Characters):", { 1, 1, 1 }, 10), "TOPLEFT", 24, -21)
	box.IconSelectionText = at(words(box, "Choose an Icon:", { 1, 1, 1 }, 10), "TOPLEFT", 24, -79)
	box.IconSelectorEditBox = at(child(box, "EditBox", nil, 182, 20), "TOPLEFT", 29, -35)
	atlas(box.IconSelectorEditBox, "field", "BACKGROUND")
	box.IconSelectorEditBox:SetFont("game", 14, "")
	box.IconTypeDropdown = at(button(box, nil, 120, 25), "TOPRIGHT", -44, -68); box.IconTypeDropdown:SetWidth(150)
	box.IconTypeDropdown.Text = at(words(box.IconTypeDropdown, "All Icons", { 1, 1, 1 }, 10), "LEFT", 9, 0)
	box.CancelButton, box.OkayButton = at(threeSlice(box, 78, 22, "Cancel"), "BOTTOMRIGHT", -11, 13), threeSlice(box, 78, 22, "Okay")
	at(box.OkayButton, "RIGHT", box.CancelButton, "LEFT", -2, 0)
	local area = at(child(box, nil, nil, 275, 45), "TOPRIGHT", -13, -13)
	box.SelectedIconArea = area
	area.SelectedIconButton = at(button(area, nil, 36, 36), "TOPRIGHT", -4.5, -3.5)
	area.SelectedIconButton.Icon = area.SelectedIconButton:GetNormalTexture()
	area.SelectedIconButton.Icon:SetTexture("Icon3")
	area.SelectedIconText = at(child(area, nil, nil, 100, 24), "TOPRIGHT", -46, -10.5)
	area.SelectedIconText.SelectedIconHeader = at(words(area.SelectedIconText, "Current Icon", nil, 10), "TOPRIGHT")
	popup.IconSelector = at(child(popup, nil, nil, 494, 361), "TOPLEFT", 21, -97)
	popup.IconSelector:SetFrameStrata("HIGH")
	list(popup.IconSelector, 0, 0, -10, 0)
	local choices = popup.IconSelector.ScrollBox
	local ready = false
	choices.ForEachFrame = function(self, fn) assert(ready, "the list is not made yet"); for i, b in ipairs(self.rows) do fn(b, self.data[i]) end end
	popup.IconSelector:SetScript("OnShow", function()
		if ready then return end
		ready = true
		for i = 1, 70 do
			local b = button(choices, nil, 36, 36)
			at(b, "TOPLEFT", 5 + (i - 1) % 10 * 46, -5 - math.floor((i - 1) / 10) * 46)
			b.Icon = b:GetNormalTexture()
			b.Icon:SetTexture("Icon" .. i % 7 + 1)
			b.SelectedTexture = atlas(b, "selected", "OVERLAY")
			b.SelectedTexture:SetShown(i == 3)
			choices.rows[i], choices.data[i] = b, i
		end
	end)
	function client:naming() popup:Show(); return popup end

	-- ----------------------------------------------------------------- the other pages
	for _, name in ipairs({ "ReputationFrame", "SkillsFrame", "TokenFrame", "StatisticsFrame" }) do
		local box = list(env[name], 10, -40, -25, 15, window.LeftPaneHost)
		box:SetFrameStrata("HIGH")
		box.pad = { 10, 10, 10, 3 }
	end
	local dropdown = button(env.ReputationFrame, nil, 110, 24)
	at(dropdown, "TOPRIGHT", window.LeftPaneHost, "TOPRIGHT", -42, -10)
	dropdown.Text = words(dropdown, "All", { 1, 1, 1 }, 10)
	at(dropdown.Text, "LEFT", 9, 0)
	env.ReputationFrame.filterDropdown = dropdown
	local detail = side(env.ReputationFrame)
	env.ReputationFrame.ReputationDetailFrame = detail
	detail.StandingBar = bar(detail, 180)
	at(detail.StandingBar, "TOP", detail.Divider, "BOTTOM", 0, -6)
	at(detail.Description, "TOP", detail.StandingBar, "BOTTOM", 0, -8)
	detail.AtWarCheckbox = check(detail, "At War")
	detail.MakeInactiveCheckbox = check(detail, "Move to Inactive", detail.AtWarCheckbox)
	detail.WatchFactionCheckbox = check(detail, "Show as Experience Bar", detail.MakeInactiveCheckbox)
	detail.ViewRenownButton = threeSlice(detail, 140, 18, "View Renown")
	at(detail.ViewRenownButton, "TOP", detail.WatchFactionCheckbox, "BOTTOM", 60, -8); detail.ViewRenownButton:Hide()
	method(detail, "Refresh", function(self) self.AtWarCheckbox.Label:SetTextColor(1, 0.1, 0.1); self.MakeInactiveCheckbox.Label:SetTextColor(unpack(GOLD)) end)
	env.SkillsFrame.SkillDetailFrame = side(env.SkillsFrame)
	env.SkillsFrame.SkillDetailFrame.RankBar = bar(env.SkillsFrame.SkillDetailFrame, 180)
	local honor = env.PVPRankFrame
	honor.SeasonTimerField = words(honor, "12 days left")
	at(honor.SeasonTimerField, "TOPRIGHT", window.LeftPaneHost, "TOPRIGHT", -46, -18)
	honor.MainInfoFrame = child(honor, nil, nil, 398, 135)
	at(honor.MainInfoFrame, "TOPLEFT", window.LeftPaneHost, "TOPLEFT", 0, -60)
	for key, def in pairs({ CurrentSeasonField = { "Season 1", 20 }, CurrentRankField = { "Rank 7: Knight", 46 }, CurrentRankProgressField = { "1200 / 2000", 272 } }) do honor.MainInfoFrame[key] = at(words(honor.MainInfoFrame, def[1]), "TOP", 0, -def[2]) end
	honor.MainInfoFrame.Line = atlas(honor.MainInfoFrame, "UI-Character-Info-Honor-LevelBG")
	honor.DetailFrame = side(honor)
	local dial = at(child(honor.MainInfoFrame, "Cooldown", nil, 154, 154), "TOP", 0, -95)
	honor.MainInfoFrame.RankProgressBarDisplay = dial
	at(atlas(dial, "UI-Character-Info-Honor-Bar-BG-Glow", "BACKGROUND", 275, 295), "CENTER")
	dial.Background, dial.Bar = at(atlas(dial, "UI-Character-Info-Honor-Bar-BG-Horde", "BACKGROUND", 115, 115), "CENTER"), at(atlas(dial, "UI-Character-Info-Honor-Bar", "BORDER", 235, 209), "CENTER", 0, -1)
	dial.FactionBadge = at(atlas(dial, "Icon6", "ARTWORK", 72, 84), "CENTER")
	-- As the game fills it: the sign of the faction without a rank, else the badge of the rank.
	function dial:UpdateFactionBadge(rank)
		local faction = env.UnitFactionGroup("player")
		self.FactionBadge:SetAtlas("UI-Character-Info-Honor-Icon-" .. (rank and rank > 0 and rank or faction))
		self.FactionBadge:SetSize(72, 84)
	end
	local rank = at(child(dial, "Button", nil, 36, 36), "BOTTOM", 0, -1)
	dial.NextRewardLevel = rank
	rank.IconCover, rank.RingBorder = atlas(rank, "cover", "BACKGROUND", 36, 36), atlas(rank, "UI-Character-Info-Honor-RewardRing", "BORDER", 48, 48)
	at(rank.IconCover, "CENTER"); at(rank.RingBorder, "CENTER")
	rank.CircleMask = rank:CreateMaskTexture(); rank.CircleMask:SetTexture("Circle"); rank.CircleMask:SetAllPoints(rank.IconCover); rank.IconCover:AddMaskTexture(rank.CircleMask)
	rank.LevelLabel = at(words(rank, "7", nil, 16), "CENTER")
	local token = side(env.TokenFrame)
	env.TokenFrame.DetailFrame = token
	token.InactiveCheckbox = check(token, "Unused")
	token.BackpackCheckbox = check(token, "Show on Backpack", token.InactiveCheckbox)
	token.CurrencyTransferToggleButton = threeSlice(token, 140, 22, "Transfer")
	at(token.CurrencyTransferToggleButton, "TOP", token.BackpackCheckbox, "BOTTOM", 60, -8)

	local function entry(row, color)
		row.Content = child(row)
		row.Content:SetAllPoints(row)
		local light = child(row.Content)
		light:SetAllPoints(row.Content)
		light:SetAlpha(0)
		light.Left, light.Right, light.Middle = atlas(light, "side", "BACKGROUND"), atlas(light, "side", "BACKGROUND"), atlas(light, "middle", "BACKGROUND")
		row.Content.BackgroundHighlight = light
		row.Content.Name = words(row.Content, "", { 1, 1, 1 })
		at(row.Content.Name, "LEFT", color or 25, 0)
	end
	-- kind: "header", "faction", "skill", "token" or "statistic".
	function client:page(name, data)
		local made = {}
		for i, e in ipairs(data) do
			made[i] = { new = function(box)
				local row = button(box, nil, 300, e.kind == "header" and 28 or 30)
				row:GetNormalTexture():Hide()
				if e.kind == "header" then
					atlas(row, "common-button-list-collapseExpand", "BACKGROUND")
					row.StateIcon = atlas(row, "common-button-list-minus", "BORDER", 14, 14)
					at(row.StateIcon, "RIGHT", -8, -1)
					row.Name = words(row)
					at(row.Name, "LEFT", 10, 0)
					return row
				end
				entry(row, e.kind ~= "faction" and 2 or nil)
				if e.sub then row.ToggleCollapseButton = at(button(row, nil, 20, 20), "LEFT", 2, 0) end
				if e.kind == "faction" or e.kind == "skill" then
					local b = bar(row.Content)
					at(b, "RIGHT", -3, 0)
					row.Content[e.kind == "faction" and "ReputationBar" or "SkillsBar"] = b
				elseif e.kind == "token" then
					row.Content.CurrencyIcon = at(atlas(row.Content, "Icon5", "BORDER", 20, 20), "RIGHT", -20, 0)
					row.Content.WatchedCurrencyCheck = at(atlas(row.Content, "check", "BORDER", 16, 16), "RIGHT", -3, 0)
					row.Content.Count = at(words(row.Content, "", { 1, 1, 1 }), "RIGHT", row.Content.CurrencyIcon, "LEFT", -5, 0)
				elseif e.kind == "statistic" then
					row.Content.Value = at(words(row.Content, "", { 1, 1, 1 }), "RIGHT", -12, 0)
				end
				return row
			end, fill = function(row)
				if row.StateIcon then
					row.Name:SetText(e.name)
					row.StateIcon:SetAtlas(e.closed and "common-button-list-plus" or "common-button-list-minus")
					return
				end
				if row.ToggleCollapseButton then row.ToggleCollapseButton:GetNormalTexture():SetAtlas(e.closed and "campaign_headericon_closed" or "campaign_headericon_open") end
				row.Content.Name:SetText(e.name)
				row.Content.BackgroundHighlight:SetAlpha(e.selected and 0.2 or 0)
				local b = row.Content.ReputationBar or row.Content.SkillsBar
				if b then
					if row.Content.SkillsBar then b.Fill:SetAtlas("common-stat-bar-blue") end
					b.Fill:SetVertexColor(unpack(e.color or { 1, 1, 1 }))
					b:SetFillPercent(e.share or 0.5)
					b.Text:SetText(e.text or "")
				end
				if row.Content.Count then row.Content.Count:SetText(e.text) end
				if row.Content.Value then row.Content.Value:SetText(e.text) end
			end }
		end
		self:rows(env[name].ScrollBox, made)
	end
	-- which: 1 values, 2 sets or titles as in the game's own order of panes.
	function client:pane(which)
		env.CharacterStatsPaneScrollBox:SetShown(which == 1)
		doll.TitleManagerPane:SetShown(which == 3); doll.EquipmentManagerPane:SetShown(which == 2)
		for i = 1, 4 do env["PaperDollSidebarTab" .. i]:SetChecked(i == which) end
	end
	function client:character(name)
		name = name or "PaperDollFrame"
		window:Show()
		window.activeSubframe = name
		for i, page in ipairs(PAGES) do
			env[page]:SetShown(page == name)
			window.ModeTabs.Tabs[i]:SetChecked(page == name)
		end
		window.RightPaneHost.StoneBg:SetShown(name == "PaperDollFrame")
		sides:SetShown(name == "PaperDollFrame")
		env.CharacterStatsPaneScrollBox:SetShown(name == "PaperDollFrame")
		doll.TitleManagerPane:Hide(); doll.EquipmentManagerPane:Hide()
		window:UpdatePortrait()
		window:UpdateTitle()
	end

	-- ----------------------------------------------------------------- the menu
	for name, text in pairs({ MAINMENU_BUTTON = "Game Menu", GAMEMENU_OPTIONS = "Options", BLIZZARD_STORE = "Shop", ADDONS = "AddOns", HUD_EDIT_MODE_MENU = "Edit Mode", GAMEMENU_SUPPORT = "Support",
		MACROS = "Macros", LOG_OUT = "Log Out", EXIT_GAME = "Exit Game", RETURN_TO_GAME = "Return to Game" }) do env[name] = env[name] or text end
	local menu = child(env.UIParent, "Frame", "GameMenuFrame", 256, 1)
	env.GameMenuFrame = menu
	menu:SetFrameStrata("DIALOG")
	menu:SetFrameLevel(3)
	at(menu, "CENTER")
	menu:Hide()
	env.HideUIPanel = env.HideUIPanel or function(frame) frame:Hide() end
	menu.Border, menu.Header = child(menu), child(menu, nil, nil, 200, 39)
	menu.Border:SetAllPoints(menu)
	menu.Border:SetFrameLevel(3)
	atlas(menu.Border, "GameFrame")
	at(menu.Header, "TOP", 0, 11)
	atlas(menu.Header, "GameHeader")
	menu.Header.Text = words(menu.Header, "Game Menu")
	at(menu.Header.Text, "TOP", 0, -13)
	client.focusGlow(menu, menu.Header)
	local pool, active, count = {}, {}, 0
	menu.buttonPool = { EnumerateActive = function() return pairs(active) end }
	function menu:AddButton(text, gap, disabled)
		local b = table.remove(pool) or threeSlice(self, 200, 36, "")
		active[b] = true
		count = count + 1
		b.layoutIndex, b.topPadding = count, gap and 20 or 0
		b:SetText(text)
		b:SetEnabled(not disabled)
		b.scripts.OnEnter, b.scripts.OnLeave = nil, nil
		b:Show()
		return b
	end
	function menu:Layout()
		local rows, y = {}, 48
		for b in pairs(active) do rows[b.layoutIndex] = b end
		for _, b in ipairs(rows) do
			y = y + b.topPadding
			b:ClearAllPoints()
			b:SetPoint("TOP", 0, -y)
			y = y + 36
		end
		self:SetHeight(y + 34)
	end
	function client:gameMenu(disabled)
		for b in pairs(active) do b:Hide(); pool[#pool + 1] = b end
		active, count = {}, 0
		menu:Show()
		local made = {}
		for _, e in ipairs({ { "Options" }, { "Shop" }, { "AddOns", true }, { "Edit Mode" }, { "Support" }, { "Macros" }, { "Log Out", true, disabled }, { "Exit Game", false, disabled }, { "Return to Game", true } }) do
			made[e[1]] = menu:AddButton(e[1], e[2], e[3])
		end
		menu:Layout()
		return menu, made
	end
end
