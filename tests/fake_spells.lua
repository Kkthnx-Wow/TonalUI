-- The game's spellbook and talents, built like Blizzard_PlayerSpells on Forever. The game loads them
-- when they are opened: client:spellbook(page, data) does that the first time, then shows the page.
-- page: "book" or "talents". data: { spells = { { name, icon, passive = true } }, tabs = { icons } }.
return function(Fake, client, env, options)
	local GOLD = { 1, 0.82, 0 }
	local function at(w, ...) w:SetPoint(...); return w end
	local function child(parent, kind, width, height, name)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		f:SetSize(width or 1, height or 1)
		return f
	end
	local function picture(frame, key, layer, width, height)
		local t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetAtlas("Game" .. key)
		if width then t:SetSize(width, height) else t:SetAllPoints(frame) end
		frame[key] = t
		return t
	end
	local function words(frame, key, text, size, color)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		if key then frame[key] = f end
		return f
	end
	local function button(frame, key, width, height)
		local b = client.windowButton(frame, nil, width, height)
		if key then frame[key] = b end
		return b
	end

	-- What waits for a part of the game that loads later. Others keep what they had.
	local waiting = {}
	local before = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_PlayerSpells" then return before(name, fn) end
		if env.PlayerSpellsFrame then fn() else waiting[#waiting + 1] = fn end
	end

	-- What was written into the frames of the game: every key that frame has in one client and the
	-- same frame lacks in another, where the option is off. What a widget keeps for itself is no key
	-- of the game's.
	local OWN = {}
	for key in ("version l b r t width height measuring NormalFont HighlightFont DisabledFont swipe swipeColor font fontSize flags mask gray slice justify noWrap insets fill texture atlas painted protected scrollOwner push"):gmatch("%S+") do OWN[key] = true end
	function Fake.written(on, off, path, seen, list)
		path, seen, list = path or "", seen or {}, list or {}
		if seen[on] then return list end
		seen[on] = true
		for key, value in pairs(on) do
			if type(key) == "string" and not OWN[key] and key ~= "parent" and key ~= "children" and key ~= "points" and key ~= "scripts" then
				if off[key] == nil then
					list[#list + 1] = path .. "." .. key
				elseif type(value) == "table" and value.kind and type(off[key]) == "table" then
					Fake.written(value, off[key], path .. "." .. key, seen, list)
				end
			end
		end
		return list
	end

	-- For the window of the professions as well.
	function client.windowFrame(name, width, height)
		local window = child(env.UIParent, "Frame", width, height, name)
		at(window, "TOPLEFT", 16, -116)
		window:SetFrameLevel(10)
		window:Hide()
		window.NineSlice = child(window)
		window.NineSlice:SetAllPoints(window)
		picture(window.NineSlice, "Border")
		picture(window, "Bg", "BACKGROUND"); picture(window, "TopTileStreaks", "BACKGROUND")
		local holder = at(child(window), "TOPLEFT")
		window.PortraitContainer = holder
		at(picture(holder, "portrait", "OVERLAY", 62, 62), "TOPLEFT", -5, 7)
		holder.CircleMask = holder:CreateMaskTexture()
		window.TitleContainer = at(child(window, nil, 1, 20), "TOPLEFT", 58, -1)
		at(window.TitleContainer, "TOPRIGHT", -24, -1)
		at(words(window.TitleContainer, "TitleText", "Spellbook"), "TOP", 0, -5)
		at(button(window, "CloseButton", 24, 24), "TOPRIGHT", 0, 0)
		return window
	end
	function client.windowHelp(page)
		local b = at(button(page, nil, 64, 64), "TOPLEFT", 38, 42)
		picture(b, "I"); picture(b, "Ring")
		return b
	end
	function client.windowSearch(page, high)
		local box = child(page, "EditBox", 200, high)
		at(box, "TOPRIGHT", -60, -26)
		box.font, box.fontSize = "Fonts\\FRIZQT__.TTF", 12
		for _, key in ipairs({ "Left", "Middle", "Right", "searchIcon" }) do picture(box, key) end
		words(box, "Instructions", "Search")
		picture(button(box, "clearButton", 17, 17), "Icon")
		page.SearchBox = box
		return box
	end

	local function mix(frame, mixin) for k, v in pairs(mixin) do frame[k] = v end return frame end

	local function tabSystem(page, key, width)
		local system = child(page, nil, 1, 32)
		page[key] = system
		system.tabs = {}
		local free = {}
		function system:RemoveAllTabs() for _, tab in ipairs(self.tabs) do tab:Hide(); free[#free + 1] = tab end self.tabs = {} end
		function system:AddTab(text, icon)
			local tab = table.remove(free)
			if not tab then
				tab = button(self, nil, width, 32)
				for _, part in ipairs({ "Left", "Middle", "Right", "LeftActive", "SquareBackground", "SquareBackgroundActive" }) do picture(tab, part, "BACKGROUND") end
				tab.IconMask = tab:CreateMaskTexture()
				at(picture(tab, "Icon", "ARTWORK", 36, 35), "BOTTOM")
				tab.Icon:AddMaskTexture(tab.IconMask)
				tab.Text = tab.words
				function tab:UpdateTabText()
					local text = self.tabText
					if self.isActive then text = text .. " |A:Talents-Checkmark-c60:20:15|a" elseif not self.enabled then text = text .. " |A:Talents-lock-c60:10:14|a" end
					self.Text:SetText(self.forceDisabled and "|cff808080" .. text .. "|r" or text)
				end
				function tab:SetTabSelected(on)
					self.isSelected = on
					self:SetEnabled(not on and not self.forceDisabled)
					self.Text:ClearAllPoints(); self.Text:SetPoint("CENTER", 0, -3)
					self.Icon:SetPoint("CENTER", 0, 0)
				end
				tab:SetScript("OnClick", function(clicked) system:Select(clicked) end)
			end
			self.tabs[#self.tabs + 1] = tab
			tab:Show()
			at(tab, "TOPLEFT", (#self.tabs - 1) * (width + 4), 0)
			tab.tabIcon = icon
			if icon then tab.Icon:SetTexture(icon) else tab.Icon:Hide(); tab.tabText = text; tab:SetText(text) end
			tab.SquareBackground:SetAtlas("GameSquare")
			tab:SetTabSelected(false)
			return #self.tabs
		end
		function system:Select(tab) for _, other in ipairs(self.tabs) do other:SetTabSelected(other == tab) end end
		return system
	end

	local function searchList(page)
		local box = child(page, nil, 176, 27)
		page.SearchPreviewContainer = box
		at(box, "TOPLEFT", page.SearchBox, "BOTTOMLEFT")
		picture(box, "Background"); picture(box, "BorderAnchor")
		box.OverflowCount = child(box)
		words(box.OverflowCount, "Text", "2 more")
		local list = child(box)
		list.told, list.rows, list.data, list.pad = {}, {}, {}, { 0, 0, 0, 0 }
		function list:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
		box.ScrollBox = list
		local active = {}
		box.suggestedResultButtonsPool = { EnumerateActive = function() return pairs(active) end }
		function box:UpdateResultsDisplay()
			local b = button(self, nil, 176, 27)
			picture(b, "HighlightTexture"); picture(b, "Icon"); words(b, "Text", "Fire")
			active[b] = true
			self.suggested = b
			client:rows(list, { { new = function(parent)
				local row = child(parent, "Button", 176, 27)
				picture(row, "HighlightTexture"); picture(row, "IconFrame"); picture(row, "Icon"); words(row, "Name", "Fireball")
				return row
			end, fill = function() end } })
		end
	end

	local function newSpell(parent, mixin)
		local item = mix(child(parent, nil, 200, 60), mixin)
		picture(item, "Backplate"):SetAlpha(0.33)
		item.TextContainer = child(item)
		item.Name, item.SubName, item.RequiredLevel = words(item.TextContainer), words(item.TextContainer), words(item.TextContainer)
		local b = button(item, "Button", 40, 40)
		at(b, "LEFT")
		for _, key in ipairs({ "TrainableShadow", "BorderShadow", "Icon", "Border", "TrainableBackplate", "IconHighlight", "BorderSheen", "LevelLinkIconCover",
			"ClickBindingIconCover", "AssistedCombatIconCover", "GlyphIcon", "LevelLinkLock", "ActionBarHighlight" }) do picture(b, key, "ARTWORK", 36, 36):SetPoint("CENTER") end
		b.ActionBarHighlight:ClearAllPoints()
		b.ActionBarHighlight:SetPoint("TOPLEFT", -4, 3); b.ActionBarHighlight:SetPoint("BOTTOMRIGHT", 3, -3)
		b.IconMask = b:CreateMaskTexture()
		b.Icon:AddMaskTexture(b.IconMask)
		b.AutoCastOverlay = child(b)
		picture(b.AutoCastOverlay, "Shine"); picture(b.AutoCastOverlay, "Corners")
		b.Cooldown, b.FxModelScene = child(b, "Cooldown"), child(b, "ModelScene")
		return item
	end

	local function load()
		env.SpellBookItemMixin = {
			ApplyBorderArt = function(self, atlas) self.Button.Border:SetAtlas(atlas) end,
			UpdateVisuals = function(self)
				self.Name:SetText(self.spellBookItemInfo.name)
				self.Button.Icon:SetTexture(self.spellBookItemInfo.iconID)
				self.Button.IconMask:Show()
				self.Button.IconHighlight:SetAtlas("GameHover")
				self.isUnlearned = self.spellBookItemInfo.unlearned or false
				self:ApplyBorderArt("GameBorder")
				self.measured = self.Name:GetStringWidth()
			end,
		}
		env.SpellBookOutfitItemMixin = mix({}, env.SpellBookItemMixin)
		env.SpellBookOutfitItemMixin.UpdateVisuals = function(self)
			self.Name:SetText("Outfit")
			self.Button.IconMask:Hide()
			self.Button.IconHighlight:SetAtlas("GameHover")
			self:ApplyBorderArt("GameBorder")
		end

		local window = client.windowFrame("PlayerSpellsFrame", 577, 720)
		local size = at(child(window, nil, 24, 24), "RIGHT", window.CloseButton, "LEFT")
		window.MaximizeMinimizeButton = size
		window.spellBookTabID = 2
		function window:GetTab() return self.tab end
		function window:GetClassID() return 8 end
		function window:SetTalentPortrait()
			self.PortraitContainer.portrait:SetTexture("Interface/TargetingFrame/UI-Classes-Circles")
			self.PortraitContainer.portrait:SetTexCoord(0.25, 0.5, 0, 0.25)
		end
		function window:SetSpellBookPortrait()
			self.PortraitContainer.portrait:SetTexCoord(0, 1, 0, 1)
			self.PortraitContainer.portrait:SetTexture("Book")
		end
		function window:UpdatePortrait()
			if self.tab == self.spellBookTabID then self:SetSpellBookPortrait() else self:SetTalentPortrait() end
		end
		button(size, "MaximizeButton", 24, 24):SetAllPoints(size); button(size, "MinimizeButton", 24, 24):SetAllPoints(size)

		-- ------------------------------------------------------------- the book
		local page = at(child(window, nil, 574, 702), "BOTTOMLEFT", 0, 4)
		window.SpellBookFrame = page
		for _, key in ipairs({ "TopBar", "BookBGHalved", "BookBGLeft", "BookBGRight", "BookCornerFlipbook", "Bookmark" }) do picture(page, key, "BACKGROUND") end
		page.HelpPlateButton = client.windowHelp(page)
		at(tabSystem(page, "CategoryTabSystem", 44), "TOPLEFT", 70, -26)
		at(button(page, "SettingsDropdown", 15, 16), "TOPRIGHT", -20, -27)
		picture(page.SettingsDropdown, "Icon")
		client.windowSearch(page, 30)
		if client.fieldSign then client.fieldSign(page, "SearchBoxIcon", "PADBACK", 22, page.SearchBox) end
		searchList(page)
		local assistant = child(page, nil, 150, 40)
		page.AssistedCombatRotationSpellFrame = assistant
		picture(assistant, "Divider"); words(assistant, "Label", "Rotation")
		assistant.Button = env.CreateFrame("Button", nil, assistant, "SecureFrameTemplate")
		assistant.Button:SetSize(30, 30)
		picture(assistant.Button, "Icon"); picture(assistant.Button, "Border"); picture(assistant.Button, "LockIcon")
		local pages = child(page)
		page.PagedSpellsFrame = pages
		pages.PagingControls = child(pages, nil, 100, 32)
		words(pages.PagingControls, "PageText", "Page 1")
		button(pages.PagingControls, "PrevPageButton", 32, 32); button(pages.PagingControls, "NextPageButton", 32, 32)
		local spells, header, outfit = {}, nil, nil
		pages.data = {}
		function pages:DisplayViewsForCurrentPage()
			self.frames = {}
			if not header then
				header = child(self)
				words(header, "Text", "Fire", 20); picture(header, "Border", nil, 300, 8); picture(header, "Backplate")
				outfit = newSpell(self, env.SpellBookOutfitItemMixin)
			end
			self.frames[1] = header
			for i, data in ipairs(self.data) do
				spells[i] = spells[i] or newSpell(self, env.SpellBookItemMixin)
				spells[i].spellBookItemInfo = { name = data[1], iconID = data[2], isPassive = data.passive or false, unlearned = data.unlearned }
				spells[i]:UpdateVisuals()
				self.frames[#self.frames + 1] = spells[i]
			end
			outfit:UpdateVisuals()
			self.frames[#self.frames + 1] = outfit
		end

		-- ------------------------------------------------------------- the talents
		local tree = at(child(window, nil, 577, 681), "BOTTOM", 0, 4)
		window.TalentsFrame = tree
		tree:Hide()
		at(picture(tree, "BackgroundBorder", "BACKGROUND", 560, 603), "TOP", 0, -46)
		for _, key in ipairs({ "Background", "ClassBackground", "OverlayBackgroundRight", "OverlayBackgroundMid", "BackgroundFlash", "Clouds1", "Clouds2", "AirParticlesClose",
			"AirParticlesFar", "ActivationExpandFx", "ActivationClassFx", "ActivationTitansFX", "DividerHorizontalLeft", "DividerHorizontalRight" }) do picture(tree, key, "BACKGROUND") end
		at(picture(tree, "DividerVerticalLeft", "BACKGROUND", 9, 500), "TOP", -95, -100); at(picture(tree, "DividerVerticalRight", "BACKGROUND", 9, 500), "TOP", 95, -100)
		tree.specBackgrounds = { tree.ClassBackground, tree.OverlayBackgroundRight, tree.OverlayBackgroundMid }
		tree.classActivationTextures = { tree.ActivationClassFx }
		function tree:UpdateSpecBackground() for _, t in ipairs(self.specBackgrounds) do t:SetAtlas("GameScene") end self.BackgroundFlash:SetAtlas("GameScene") end
		function tree:UpdateClassVisuals() self.ActivationClassFx:SetAtlas("GameFx") end
		at(tabSystem(tree, "TabSystem", 150), "BOTTOMLEFT", tree.BackgroundBorder, "TOPLEFT", 70, -4)
		tree.TabSystem:AddTab("Primary"); tree.TabSystem:AddTab("Secondary")
		tree.TabSystem:Select(tree.TabSystem.tabs[1])
		-- Which set is in use, and whether there is a second one.
		function tree:UpdateTabs(active, open)
			local first, second = unpack(self.TabSystem.tabs)
			second.forceDisabled = not open
			second:SetEnabled(open and not second.isSelected)
			second:UpdateTabText()
			first.isActive, second.isActive = active == 1, active == 2
			first:UpdateTabText(); second:UpdateTabText()
		end
		tree:UpdateTabs(1, true)
		tree.ClassCurrencyDisplay = child(tree)
		picture(tree.ClassCurrencyDisplay, "Border"); words(tree.ClassCurrencyDisplay, "UnspentLabel", "Unspent")
		tree.ClassCurrencyDisplay.CurrentAmountContainer = child(tree.ClassCurrencyDisplay)
		words(tree.ClassCurrencyDisplay.CurrentAmountContainer, "CurrencyAmount", "0", 32, { 0.5, 0.5, 0.5 })
		tree.ActiveSpec = child(tree)
		words(tree.ActiveSpec, "ActiveLabel", "Active", 16, { 0.1, 1, 0.1 })
		local function command(parent, key)
			local b = button(parent, key, 164, 22)
			picture(b, "Left")
			b.YellowGlow = child(b)
			picture(b.YellowGlow, "Middle")
		end
		command(tree.ActiveSpec, "ActivateButton"); command(tree, "ApplyButton"); at(tree.ApplyButton, "BOTTOM", 0, 8); command(tree, "InspectCopyButton")
		for _, key in ipairs({ "ResetButton", "UndoButton", "SearchOptionsDropdown" }) do picture(button(tree, key, 25, 25), "Icon") end
		client.windowSearch(tree, 30)
		if client.fieldSign then client.fieldSign(tree, "SearchBoxIcon", "PADBACK", 22, tree.SearchBox) end
		searchList(tree)
		local headers = {}
		function tree:RefreshTreeHeaders()
			self.treeHeaders = {}
			for i, name in ipairs({ "Arcane", "Fire", "Frost" }) do
				local h = headers[i]
				if not h then
					h = child(self, nil, 48, 48)
					at(h, "TOPLEFT", i * 150, -80)
					at(picture(h, "Icon", nil, 36, 36), "CENTER")
					h.roundMask = h:CreateMaskTexture()
					h.Icon:AddMaskTexture(h.roundMask)
					function h.Icon:GetNumMaskTextures() return self.mask and 1 or 0 end
					function h.Icon:GetMaskTexture(i) return i == 1 and self.mask or nil end
					picture(h, "MainRing"); picture(h, "Divider"); at(picture(h, "TextBackground", nil, 30, 20), "CENTER", 14, -12)
					words(h, "Name", nil, 16); words(h, "Text")
					headers[i] = h
				end
				h.Name:SetText(name); h.Text:SetText(tostring(i)); h.Text:SetTextColor(0.1, 1, 0.1)
				self.treeHeaders[i] = h
			end
		end
		function tree:talent() local t = child(self, "Button", 40, 40); picture(t, "StateBorder"); return t end
	end

	function client:spellbook(page, data)
		data = data or {}
		if not env.PlayerSpellsFrame then
			-- The game may build its own windows in combat.
			client:asGame(function()
				load()
				-- early: the game showed the spells before it told anyone that it was loaded.
				if data.early then
					local pages = env.PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame
					pages.data = data.early
					pages:DisplayViewsForCurrentPage()
				end
			end)
			for _, fn in ipairs(waiting) do fn() end
		end
		local window = env.PlayerSpellsFrame
		local book, tree = window.SpellBookFrame, window.TalentsFrame
		window.shown = true
		book.shown, tree.shown = page ~= "talents", page == "talents"
		window.tab = page == "talents" and 1 or 2
		window:UpdatePortrait()
		if page == "talents" then
			tree:UpdateSpecBackground(); tree:UpdateClassVisuals(); tree:RefreshTreeHeaders()
			tree.SearchPreviewContainer:UpdateResultsDisplay()
		else
			book.CategoryTabSystem:RemoveAllTabs()
			for _, icon in ipairs(data.tabs or { "Icon1", "Icon2", "Icon3" }) do book.CategoryTabSystem:AddTab(nil, icon) end
			book.CategoryTabSystem:Select(book.CategoryTabSystem.tabs[1])
			book.PagedSpellsFrame.data = data.spells or { { "Fireball", "Icon4" }, { "Arcane Mind", "Icon5", passive = true } }
			book.PagedSpellsFrame:DisplayViewsForCurrentPage()
			book.SearchPreviewContainer:UpdateResultsDisplay()
		end
		return window
	end
end
