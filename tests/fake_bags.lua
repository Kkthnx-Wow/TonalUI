-- The game's bag windows, built like Blizzard_UIPanels_Game/Mainline/ContainerFrame.
-- client.items[bag][slot] = { icon, color, count, quest, starts, new, out }, client.sizes[bag] = slots.
-- client:openBags(whole) opens one window for all, or one for each, and client:fillBags() fills them again.
return function(Fake, client, env)
	local GOLD = { 1, 0.82, 0 }
	client.items, client.sizes = {}, { [0] = 16, 8, 10, 12, 14, 0 }
	local function child(parent, kind, name, width, height)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		if width then f:SetSize(width, height) end
		return f
	end
	local function atlas(frame, name, layer, width, height)
		local t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetAtlas(name)
		if width then t:SetSize(width, height); t:SetPoint("CENTER") else t:SetAllPoints(frame) end
		return t
	end
	local function words(frame, text, size, color)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		return f
	end
	local function states(b)
		for _, state in ipairs({ "Normal", "Pushed", "Highlight" }) do
			local t = atlas(b, "Game" .. state, state == "Highlight" and "HIGHLIGHT" or "ARTWORK")
			t:SetShown(state == "Normal")
			b["Get" .. state .. "Texture"] = function() return t end
			b["Set" .. state .. "Texture"] = function(_, path) t:SetTexture(path) end
		end
	end
	local C = env.C_Container
	C.GetContainerItemQuestInfo = function(bag, slot)
		local item = client.items[bag] and client.items[bag][slot] or {}
		return { isQuestItem = item.quest or false, questID = item.starts and 12 or nil, isActive = false }
	end
	C.SortBags = function() client.sorted = true end

	-- One slot. The game hands these out again for other slots and other windows.
	local function slot(window)
		local b = child(window, "Button", nil, 37, 37)
		b:SetFrameLevel(10)
		states(b)
		b.icon, b.EmptyBagIcon = atlas(b, "bags-item-slot64", "BORDER"), atlas(b, "Icon2")
		b.EmptyBagIcon:Hide()
		b.Count = words(b, "", 14, { 1, 1, 1 })
		b.Count:SetPoint("BOTTOMRIGHT", -5, 2)
		for _, name in ipairs({ "IconBorder", "IconQuestTexture", "NewItemTexture", "flash", "BagIndicator", "ItemContextOverlay" }) do
			b[name] = atlas(b, name, "OVERLAY", 37, 37)
			b[name]:Hide()
		end
		b.flash:Show(); b.flash:SetAlpha(0)
		b.Cooldown = child(b, "Cooldown")
		b.Cooldown:SetAllPoints(b)
		function b:HasItem() return self.hasItem end
		function b:GetBagID() return self.bag end
		function b:GetID() return self.slot end
		b:SetScript("OnClick", function(self, key) client.usedItem = { self.bag, self.slot, key } end)
		return b
	end
	local function fill(b, whole)
		local item = client.items[b.bag] and client.items[b.bag][b.slot]
		b.hasItem = item and 1 or nil
		if item then b.icon:SetTexture(item.icon) else b.icon:SetAtlas(whole and "bags-item-slot-blank" or "bags-item-slot64") end
		b.icon:SetTexCoord(0, 1, 0, 1)
		b.IconBorder:SetShown(item ~= nil and item.color ~= nil)
		if item and item.color then b.IconBorder:SetTexture("WhiteIconFrame"); b.IconBorder:SetVertexColor(unpack(item.color)) end
		b.Count:SetShown(item ~= nil and (item.count or 1) > 1)
		if item and item.count then b.Count:SetText(item.count) end
		b.IconQuestTexture:SetShown(item ~= nil and (item.quest or item.starts) or false)
		b.IconQuestTexture:SetTexture(item and item.starts and "QuestBang" or "QuestBorder")
		b.NewItemTexture:SetShown(item ~= nil and item.new or false)
		if item and item.new then b.NewItemTexture:SetAtlas("bags-glow-white") end
		b.EmptyBagIcon:SetShown(whole and not item)
		b.EmptyBagIcon:SetAlpha(0.1)
		b.ItemContextOverlay:SetColorTexture(0, 0, 0); b.ItemContextOverlay:SetAlpha(0.8)
		b.ItemContextOverlay:SetAllPoints(b)
		b.ItemContextOverlay:SetShown(item ~= nil and item.out or false)
	end

	local function money(parent, high)
		local m = child(parent, "Frame", nil, 128, high)
		m.Border = child(m, "Frame", nil, 1, 17)
		m.Border:SetPoint("LEFT"); m.Border:SetPoint("RIGHT")
		atlas(m.Border, "common-coinbox", "BACKGROUND")
		local last
		for _, def in ipairs({ { "CopperButton", "42", { 0.75, 0.45, 0.25 } }, { "SilverButton", "18", { 0.75, 0.75, 0.78 } }, { "GoldButton", "1,234", { 0.95, 0.75, 0.2 } } }) do
			local b = child(m, "Button", nil, 32, 13)
			local coin = atlas(b, "coin", "ARTWORK", 13, 13)
			coin.painted = def[3]
			coin:ClearAllPoints(); coin:SetPoint("RIGHT")
			b.Text = words(b, def[2], 12, { 1, 1, 1 })
			b.Text:SetPoint("RIGHT", -13, 0)
			function b:SetNormalFontObject(font) self.Text:SetFont(font:GetFont()); self.Text:SetTextColor(unpack(font.painted)); self:SetWidth(self.Text:GetStringWidth() + 13) end
			b:SetPoint("RIGHT", last or m, last and "LEFT" or "RIGHT", last and -4 or -13, 0)
			m[def[1]], last = b, b
		end
		return m
	end

	local shown, scale = {}, 1
	local function build(name, parent, index)
		local w = child(parent, "Frame", name, 178, 256)
		w:SetFrameLevel(3)
		w:Hide()
		w.Items, w.kept = {}, {}
		w.NineSlice, w.Bg, w.PortraitContainer, w.TitleContainer = child(w), child(w), child(w, "Frame", nil, 1, 1), child(w, "Frame", nil, 1, 20)
		w.NineSlice:SetAllPoints(w); w.Bg:SetAllPoints(w)
		atlas(w.NineSlice, "GameFrame"); atlas(w.Bg, "GameGround")
		w.PortraitContainer:SetPoint("TOPLEFT"); w.PortraitContainer:SetFrameLevel(400)
		w.PortraitContainer.portrait = atlas(w.PortraitContainer, "Icon" .. index % 7 + 1, "OVERLAY", 36, 36)
		w.TitleContainer:SetPoint("TOPLEFT", 35, -1); w.TitleContainer:SetPoint("TOPRIGHT", -24, -1); w.TitleContainer:SetFrameLevel(510)
		w.TitleContainer.TitleText = words(w.TitleContainer, index == 0 and "Combined Backpack" or index == 1 and "Backpack" or "Small Brown Pouch")
		w.PortraitButton = child(w, "Button", nil, 50, 40)
		w.PortraitButton:SetPoint("TOPLEFT", -7, 2)
		w.PortraitButton.Highlight = atlas(w.PortraitButton, "bags-roundhighlight", "HIGHLIGHT")
		w.CloseButton = child(w, "Button", nil, 24, 24)
		states(w.CloseButton)
		w.CloseButton:SetPoint("TOPRIGHT"); w.CloseButton:SetFrameLevel(510)
		if index > 0 then
			w.FilterIcon = child(w, "Frame", nil, 28, 28)
			w.FilterIcon.Icon = atlas(w.FilterIcon, "bags-icon")
			w.FilterIcon:Hide()
		end
		if index < 2 then
			w.MoneyFrame = money(w, index == 0 and 16 or 13)
			function w:UpdateCurrencyFrames()
				local tokens = env.BackpackTokenFrame
				self.MoneyFrame:ClearAllPoints()
				if tokens and tokens:IsShown() then
					tokens:SetParent(self); tokens:ClearAllPoints()
					tokens:SetPoint("BOTTOMLEFT", 8, 8); tokens:SetPoint("BOTTOMRIGHT", -8, 8)
					self.MoneyFrame:SetPoint("BOTTOMRIGHT", tokens, "TOPRIGHT", 0, 3); self.MoneyFrame:SetPoint("BOTTOMLEFT", tokens, "TOPLEFT", 0, 3)
				else
					self.MoneyFrame:SetPoint("BOTTOMLEFT", 8, 8); self.MoneyFrame:SetPoint("BOTTOMRIGHT", -8, 8)
				end
			end
		end
		function w:UpdateItemSlots()
			for _, b in ipairs(self.Items) do b:Hide() end
			self.Items = {}
			for bag = index == 0 and 4 or index - 1, index == 0 and 0 or index - 1, -1 do
				for at = client.sizes[bag], 1, -1 do
					local i = #self.Items + 1
					self.kept[i] = self.kept[i] or slot(self)
					local b = self.kept[i]
					b.bag, b.slot, b.hasItem = bag, at, nil
					b:Show()
					self.Items[i] = b
				end
			end
		end
		function w:UpdateItems() for _, b in ipairs(self.Items) do fill(b, index == 0) end end
		function w:UpdateSearchBox()
			local box, sort = env.BagItemSearchBox, env.BagItemAutoSortButton
			if index < 2 then
				box:SetParent(self); box:ClearAllPoints()
				box:SetPoint("TOPLEFT", self, "TOPLEFT", index == 0 and 62 or 42, -37); box:SetWidth(index == 0 and 330 or 96)
				box:Show()
				sort:SetParent(self); sort:SetPoint("TOPRIGHT", self, "TOPRIGHT", -9, -34); sort:Show()
			end
		end
		-- ContainerFrame.lua:959
		function w:UpdateFrameSize()
			local tokens = env.BackpackTokenFrame
			local rows = math.ceil(#self.Items / (index == 0 and 10 or 4))
			local extra = index < 2 and tokens and tokens:IsShown() and 17 or 0
			self:SetSize(index == 0 and 430 or 178, rows * 42 - 5 + (index == 0 and 103 or index == 1 and 100 or 57) + extra)
		end
		function w:open()
			self:UpdateItemSlots()
			self:Show()
			if self.UpdateCurrencyFrames then self:UpdateCurrencyFrames() end
			local across = index == 0 and 10 or 4
			self:UpdateFrameSize()
			for i, b in ipairs(self.Items) do
				local x, y = (i - 1) % across * -42, math.floor((i - 1) / across) * 42
				b:ClearAllPoints()
				if self.MoneyFrame then b:SetPoint("BOTTOMRIGHT", self.MoneyFrame, "TOPRIGHT", x, 4 + y) else b:SetPoint("BOTTOMRIGHT", -7 + x, 9 + y) end
			end
			self:UpdateSearchBox()
			self:UpdateItems()
		end
		return w
	end

	local box = child(env.UIParent, "EditBox", "BagItemSearchBox", 150, 18)
	box:SetFrameLevel(5)
	box:Hide()
	atlas(box, "SearchLeft", "BACKGROUND")
	box.searchIcon = atlas(box, "common-search-magnifyingglass", "OVERLAY", 10, 10)
	box.Instructions = words(box, "Search", 10, { 0.35, 0.35, 0.35 })
	box.Instructions:SetPoint("TOPLEFT", 16, 0); box.Instructions:SetPoint("BOTTOMRIGHT", -20, 0)
	box.clearButton = child(box, "Button", nil, 17, 17)
	box.clearButton:SetPoint("RIGHT", -3, 0)
	box.clearButton.Icon = atlas(box.clearButton, "common-search-clearbutton", "ARTWORK", 10, 10)
	box.clearButton:Hide()
	-- What the game does on every letter.
	function client:search(text)
		box:SetText(text)
		box.Instructions:SetShown(text == "")
		box.searchIcon:SetVertexColor(1, 1, 1)
		box.searchIcon:SetAlpha(1)
		box.clearButton:SetShown(text ~= "")
	end
	local sort = child(env.UIParent, "Button", "BagItemAutoSortButton", 28, 26)
	states(sort)
	sort:SetFrameLevel(5)
	sort:SetScript("OnClick", function() env.C_Container.SortBags() end)
	sort:Hide()

	local all = { [0] = build("ContainerFrameCombinedBags", env.UIParent, 0) }
	local holder = child(env.UIParent, "Frame", "ContainerFrameContainer")
	holder:SetAllPoints(env.UIParent)
	for i = 1, 7 do all[i] = build("ContainerFrame" .. i, holder, i) end
	env.UpdateContainerFrameAnchors = function()
		for i, w in ipairs(shown) do
			w:SetScale(scale)
			w:ClearAllPoints()
			if i == 1 then w:SetPoint("BOTTOMRIGHT", w:GetParent(), "BOTTOMRIGHT", -10, 85) else w:SetPoint("BOTTOMRIGHT", shown[i - 1], "TOPRIGHT", 0, 8) end
		end
	end
	function client:openBags(whole, only)
		for _, w in ipairs(shown) do w:Hide() end
		shown = {}
		for i = whole and 0 or 1, whole and 0 or only or 5 do
			if whole or client.sizes[i - 1] > 0 then shown[#shown + 1] = all[i]; all[i]:open() end
		end
		env.UpdateContainerFrameAnchors()
		return shown
	end
	function client:fillBags() for _, w in ipairs(shown) do w:UpdateItems() end end
	function client:watchTokens(list)
		local f = env.BackpackTokenFrame or child(env.UIParent, "Frame", "BackpackTokenFrame", 1, 17)
		if not f.Border then
			f.Border = child(f, "Frame", nil, 1, 17)
			f.Border:SetPoint("LEFT"); f.Border:SetPoint("RIGHT")
			atlas(f.Border, "common-currencybox", "BACKGROUND")
			function f:Update()
				self.Tokens = {}
				for i, token in ipairs(self.list) do
					local b = child(self, "Button", nil, 50, 12)
					b:SetPoint("RIGHT", -17 - (i - 1) * 50, -1)
					b.Icon = atlas(b, "Icon" .. i, "ARTWORK", 12, 12)
					b.Icon:ClearAllPoints(); b.Icon:SetPoint("RIGHT", 4, 1)
					b.Count = words(b, token, 10, { 1, 1, 1 })
					b.Count:SetPoint("RIGHT", b.Icon, "LEFT")
					self.Tokens[i] = b
				end
			end
		end
		f.list = list
		f:Update()
		return f
	end

	-- The game's item button. Like ContainerFrame.lua:1838-1847, it finds its bag through its
	-- parent's ID when none was set on it. client.written lists any field written into one.
	client.written = {}
	local make = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local w = make(kind == "ItemButton" and "Button" or kind, name, parent, template)
		function w:SetID(id) self.id = id end
		function w:GetID() return self.id or 0 end
		if template == "ContainerFrameItemButtonTemplate" then
			w:SetSize(37, 37)
			local parts = {}
			for _, state in ipairs({ "Normal", "Pushed", "Highlight" }) do
				local t = w:CreateTexture(nil, state == "Highlight" and "HIGHLIGHT" or "ARTWORK")
				t:SetAtlas("Game" .. state)
				parts[state] = t
				w["Get" .. state .. "Texture"] = function() return parts[state] end
				w["Set" .. state .. "Texture"] = function(_, path) parts[state]:SetTexture(path) end
			end
			w.icon = w:CreateTexture(nil, "BORDER")
			w.icon:SetAllPoints(w)
			for _, part in ipairs({ "IconBorder", "IconQuestTexture", "NewItemTexture", "flash", "ItemContextOverlay" }) do
				w[part] = w:CreateTexture(nil, "OVERLAY")
				w[part]:Hide()
			end
			-- Shown, as in ContainerFrame.xml:121; and the template itself is hidden (:77).
			w.BattlepayItemTexture = w:CreateTexture(nil, "OVERLAY")
			w:Hide()
			w.Count = w:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
			w.Count.fontSize = 12
			w.Cooldown = make("Cooldown", nil, w)
			w.Cooldown:SetAllPoints(w)
			function w:SetBagID(id) self.bagID = id end
			function w:GetBagID() return self.bagID or self:GetParent():GetID() end
			function w:UpdateCooldown() client.written[#client.written + 1] = "UpdateCooldown" end
			-- Fields written after this count.
			setmetatable(w, { __index = getmetatable(w) and getmetatable(w).__index, __newindex = function(t, k, v)
				client.written[#client.written + 1] = k
				rawset(t, k, v)
			end })
		end
		return w
	end
	env.CooldownFrame_Set = env.CooldownFrame_Set or function() end
end
