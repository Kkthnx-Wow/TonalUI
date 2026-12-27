-- The game's bank, built like Blizzard_UIPanels_Game/Camelot/BankFrame and Mainline/BankFrameTemplates.
-- client.bank = { slots, bags = bought bank bags, most = bank bags there can be, cost, pages, items = { [i] = item } }.
-- client:openBank() opens it, client:fillBank() refreshes every slot, client:bankPage(n) turns to a page,
-- client:closeBank() closes it. Fake.new{ noPurchaseButton = true } leaves out the button to buy bags. Slots come from a pool and are made on the first visit, as in the game.
return function(_, client, env, options)
	local GOLD = { 1, 0.82, 0 }
	env.Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
	client.bank = { slots = 28, bags = 1, most = 7, cost = 100000, pages = 1, items = {} }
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
	-- What the game's CreateFramePool gives: frames made when first needed, and kept.
	local function pool(make, reset)
		local p = { made = {}, active = {} }
		function p:Acquire()
			for _, f in ipairs(self.made) do
				if not self.active[f] then self.active[f] = true; return f end
			end
			local f = make()
			self.made[#self.made + 1] = f
			self.active[f] = true
			return f
		end
		function p:ReleaseAll()
			for f in pairs(self.active) do if reset then reset(f) end; f:Hide(); f:ClearAllPoints() end
			self.active = {}
		end
		function p:EnumerateActive() return pairs(self.active) end
		function p:GetNumActive() local n = 0; for _ in pairs(self.active) do n = n + 1 end; return n end
		return p
	end
	local function coins(parent)
		local m = child(parent, "Frame", nil, 128, 13)
		local last
		for _, def in ipairs({ { "CopperButton", "0", { 0.75, 0.45, 0.25 } }, { "SilverButton", "0", { 0.75, 0.75, 0.78 } }, { "GoldButton", "10", { 0.95, 0.75, 0.2 } } }) do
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

	-- ------------------------------------------------------------- the window
	local w = child(env.UIParent, "Frame", "BankFrame", 480, 460)
	w:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 16, -116)
	w:SetFrameLevel(3)
	w:Hide()
	w.NineSlice, w.Bg, w.TopTileStreaks = child(w), child(w), child(w)
	for _, f in ipairs({ w.NineSlice, w.Bg, w.TopTileStreaks }) do f:SetAllPoints(w) end
	atlas(w.NineSlice, "GameFrame"); atlas(w.Bg, "UI-Background-Rock"); atlas(w.TopTileStreaks, "TopTileStreaks")
	w.Background = atlas(w, "bank-frame-background", "BACKGROUND")
	local divider = atlas(w, "bank-divider", "ARTWORK", 400, 8)
	divider:ClearAllPoints(); divider:SetPoint("BOTTOM", 0, 220)
	w.PortraitContainer = child(w, "Frame", nil, 1, 1)
	w.PortraitContainer:SetPoint("TOPLEFT"); w.PortraitContainer:SetFrameLevel(400)
	w.PortraitContainer.portrait = atlas(w.PortraitContainer, "Icon5", "OVERLAY", 62, 62)
	w.TitleContainer = child(w, "Frame", nil, 1, 20)
	w.TitleContainer:SetPoint("TOPLEFT", 58, -1); w.TitleContainer:SetPoint("TOPRIGHT", -24, -1); w.TitleContainer:SetFrameLevel(510)
	w.TitleContainer.TitleText = words(w.TitleContainer, "Bank")
	w.CloseButton = client.windowButton(w, "BankFrameCloseButton", 28, 28)
	w.CloseButton:SetPoint("TOPRIGHT", 0, 3); w.CloseButton:SetFrameLevel(510)
	w.CloseButton:SetScript("OnClick", function() client:closeBank() end)
	local box = child(w, "EditBox", "BankItemSearchBox", 110, 20)
	box:SetPoint("TOPRIGHT", -56, -33)
	atlas(box, "common-search-border-left", "BACKGROUND")
	box.searchIcon = atlas(box, "common-search-magnifyingglass", "OVERLAY", 10, 10)
	box.Instructions = words(box, "Search", 10, { 0.35, 0.35, 0.35 })
	box.Instructions:SetPoint("TOPLEFT", 16, 0); box.Instructions:SetPoint("BOTTOMRIGHT", -20, 0)
	box.clearButton = child(box, "Button", nil, 17, 17)
	box.clearButton:SetPoint("RIGHT", -3, 0)
	box.clearButton.Icon = atlas(box.clearButton, "common-search-clearbutton", "ARTWORK", 10, 10)
	box.clearButton:Hide()
	w.BankItemSearchBox = box
	w.BagCost = words(w, "Costs:", 14)
	w.BagCost:SetPoint("BOTTOMLEFT", 101, 45)
	w.BagText = words(w, "Bag Slots:", 16)
	w.BagText:SetSize(120, 40); w.BagText:SetPoint("BOTTOMLEFT", 15, 67)

	-- ------------------------------------------------------------- the panel
	local panel = child(w, "Frame", "BankPanel", 480, 460)
	panel:SetPoint("LEFT")
	panel:SetFrameLevel(w:GetFrameLevel())
	w.BankPanel = panel
	panel.NineSlice = child(panel); panel.NineSlice:SetPoint("TOPLEFT", 0, -20); panel.NineSlice:SetPoint("BOTTOMRIGHT", 0, 30)
	atlas(panel.NineSlice, "InsetFrame")
	panel.EdgeShadows = child(panel); panel.EdgeShadows:SetAllPoints(panel.NineSlice)
	for _, name in ipairs({ "bank-frame-shadow-corner", "!bank-frame-vert-shadow", "_bank-frame-horiz-shadow" }) do atlas(panel.EdgeShadows, name, "OVERLAY") end
	-- 394 wide with the buttons to move gold, 180 without, as UpdateMoneyDisplayAnchoring sets it.
	local money = child(panel, "Frame", nil, 180, 25)
	money:SetPoint("BOTTOMRIGHT", -3, 3)
	money.Border = child(money, "Frame", nil, 178, 19); money.Border:SetPoint("LEFT")
	atlas(money.Border, "ThinGoldEdge", "BACKGROUND")
	money.MoneyDisplay = coins(money); money.MoneyDisplay:SetPoint("RIGHT", money.Border)
	money.WithdrawButton = client.windowButton(money, nil, 80, 21)
	money.WithdrawButton:SetText("Withdraw"); money.WithdrawButton:SetPoint("LEFT", money.Border, "RIGHT", 5, 1); money.WithdrawButton:Hide()
	money.DepositButton = client.windowButton(money, nil, 80, 21)
	money.DepositButton:SetText("Deposit"); money.DepositButton:SetPoint("LEFT", money.WithdrawButton, "RIGHT", 1, 0); money.DepositButton:Hide()
	panel.MoneyFrame = money
	panel.AutoSortButton = client.windowButton(panel, nil, 28, 26)
	panel.AutoSortButton:SetPoint("LEFT", box, "RIGHT", 8, -1)
	panel.AutoSortButton:SetScript("OnClick", function() client.bankSorted = true end)
	panel.MoneyDisplay = coins(panel)
	panel.MoneyDisplay:SetPoint("TOPLEFT", w.BagCost, "TOPRIGHT", 8, 0)
	if not options.noPurchaseButton then
		panel.PurchaseButton = client.windowButton(panel, "BankFramePurchaseButton", 124, 21)
		panel.PurchaseButton:SetText("Purchase")
		panel.PurchaseButton:SetPoint("TOPLEFT", panel.MoneyDisplay, "TOPRIGHT", 8, 4)
		panel.PurchaseButton:SetScript("OnClick", function() client.bankBought = true end)
	end

	-- ------------------------------------------------------------- slots
	-- The game's mixin: each slot copies its functions when it is made.
	env.CamelotBankPanelItemButtonMixin = {}
	local mixin = env.CamelotBankPanelItemButtonMixin
	function mixin:Refresh()
		local item = client.bank.items[self.containerSlotID]
		self.itemInfo = item and { iconFileID = item.icon, stackCount = item.count or 1, quality = item.quality, isLocked = item.locked } or nil
		self.questItemInfo = { isQuestItem = item and item.quest or false, questID = item and item.starts and 12 or nil, isActive = false }
		self.IconQuestTexture:SetShown(item ~= nil and (item.quest or item.starts) or false)
		if self.itemInfo then self.icon:SetTexture(item.icon) end
		self.icon:SetShown(item ~= nil)
		self.Count:SetShown(item ~= nil and (item.count or 1) > 1)
		self.Count:SetText(item and item.count or "")
		self.IconBorder:SetShown(item ~= nil and item.color ~= nil)
		if item and item.color then self.IconBorder:SetVertexColor(unpack(item.color)) end
		self.ItemContextOverlay:SetShown(item ~= nil and item.out or false)
		self:GetNormalTexture():SetAtlas(item and "bank-frame-bag-slotframe" or "bank-frame-item-slotframe")
	end
	local function slot()
		local b = client.windowButton(panel, nil, 37, 37)
		b:SetFrameLevel(10)
		for k, v in pairs(mixin) do b[k] = v end
		b.Background = atlas(b, "bags-item-bankslot64", "BACKGROUND")
		b.icon = atlas(b, nil, "BORDER")
		b.Count = words(b, "", 14, { 1, 1, 1 })
		b.Count:SetPoint("BOTTOMRIGHT", -5, 2)
		for _, name in ipairs({ "IconBorder", "IconQuestTexture", "BagIndicator", "ItemContextOverlay" }) do
			b[name] = atlas(b, name, "OVERLAY", 37, 37)
			b[name]:Hide()
		end
		b.Cooldown = child(b, "Cooldown")
		b.Cooldown:SetAllPoints(b)
		b:SetScript("OnClick", function(self, key) client.usedBankItem = { self.containerSlotID, key } end)
		return b
	end
	panel.itemButtonPool = pool(slot, function(b) b.isInitialized = false end)
	panel.currentPage = 1
	function panel:EnumerateValidItems() return self.itemButtonPool:EnumerateActive() end
	function panel:GenerateItemSlotsForSelectedTab()
		self.itemButtonPool:ReleaseAll()
		local first = (self.currentPage - 1) * 88
		local shown = math.min(88, client.bank.slots - first)
		local rows = math.ceil(shown / 8)
		w:SetSize(480, 460 + math.max(0, rows - 6) * 47)
		self:SetSize(480, 460 + math.max(0, rows - 6) * 47)
		for i = 1, shown do
			local b = self.itemButtonPool:Acquire()
			b:SetPoint("TOPLEFT", self, "TOPLEFT", 47 + (i - 1) % 8 * 50, -63 - math.floor((i - 1) / 8) * 47)
			b.containerSlotID, b.isInitialized = first + i, true
			function b:GetBankTabID() return 6 end
			b:Show()
			b:Refresh()
		end
		w:RefreshPageTabs(self.currentPage)
	end
	function panel:RefreshAllItemsForSelectedTab() for b in self.itemButtonPool:EnumerateActive() do b:Refresh() end end

	-- ------------------------------------------------------------- bank bags
	local function bagSlot()
		-- The game draws these at a scale of 0.75, which the stand-in leaves out for frames,
		-- so size and places are given in the window's units.
		local b = child(w, "Button", nil, 27.75, 27.75)
		b:SetFrameLevel(10)
		b.Background = atlas(b, "bank-frame-bag-slot-bg", "BACKGROUND")
		b.icon = atlas(b, nil, "BORDER")
		b.Count = words(b, "", 14, { 1, 1, 1 })
		b.IconBorder = atlas(b, "WhiteIconFrame", "OVERLAY")
		b.IconBorder:Hide()
		b.DisabledOverlay = atlas(b, "bankslot-icon-lock", "ARTWORK")
		b.HighlightTexture = atlas(b, "CheckButtonHilight", "HIGHLIGHT")
		local normal = atlas(b, "bank-frame-bag-slotframe")
		function b:GetNormalTexture() return normal end
		function b:SetHighlightTexture(path) self.highlight = path end
		function b:GetHighlightTexture() return self.HighlightTexture end
		function b:GetPushedTexture() return nil end
		function b:SetItemInternal(item)
			self.item = item
			self.icon:SetTexture(item and "Icon6" or nil)
		end
		function b:SetItemLocation(location) self:SetItemInternal(location) end
		return b
	end
	w.itemButtonBagPool = pool(bagSlot)
	function w:RefreshBagButtons()
		self.itemButtonBagPool:ReleaseAll()
		local last
		for n = 2, client.bank.most do
			local b = self.itemButtonBagPool:Acquire()
			if last then b:SetPoint("TOPLEFT", last, "TOPLEFT", 37.5, 0) else b:SetPoint("LEFT", self, "BOTTOMLEFT", 150, 86.25) end
			b:Show()
			b.DisabledOverlay:SetShown(n > client.bank.bags)
			b:SetItemLocation(n <= client.bank.bags and "bag" .. n or nil)
			last = b
		end
		local full = client.bank.bags >= client.bank.most
		panel.MoneyDisplay:SetShown(not full)
		self.BagCost:SetShown(not full)
		if panel.PurchaseButton then panel.PurchaseButton:SetShown(not full) end
	end

	-- ------------------------------------------------------------- pages
	local function tab()
		local t = child(w, "Frame", nil, 43, 50)
		t.Background = atlas(t, "common-sidetab", "BACKGROUND")
		t.Icon = atlas(t, nil, "ARTWORK", 30, 30)
		t.Icon:ClearAllPoints(); t.Icon:SetPoint("CENTER", -3, 0)
		t.Mask = t:CreateMaskTexture()
		t.Icon:AddMaskTexture(t.Mask)
		t.SelectedTexture = atlas(t, "common-sidetab-selected", "OVERLAY")
		t.TabGlow = atlas(t, "common-sidetab-selected", "OVERLAY")
		t.TabGlow:SetAlpha(0)
		t.HighlightTexture = atlas(t, "common-sidetab-hover", "HIGHLIGHT")
		-- The game moves the icon to the tab's middle on press and release.
		t:SetScript("OnMouseDown", function(self) self.Icon:SetPoint("CENTER", -4, 0) end)
		t:SetScript("OnMouseUp", function(self) self.Icon:SetPoint("CENTER", -4, 0); client:bankPage(self.pageNumber) end)
		return t
	end
	w.bankPageTabPool = pool(tab)
	function w:RefreshPageTabs(current)
		self.bankPageTabPool:ReleaseAll()
		local last
		for n = 1, math.max(1, math.ceil(client.bank.slots / 88)) do
			local t = self.bankPageTabPool:Acquire()
			if last then t:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2) else t:SetPoint("TOPLEFT", self, "TOPRIGHT", 0, -60) end
			t.pageNumber, t.bankType = n, 0
			t.Icon:SetTexture("Icon" .. n)
			-- SetChecked: the game's fillToInterior puts the icon back to its size and crop.
			t.Icon:SetSize(50, 50); t.Icon:SetTexCoord(0.03125, 0.96875, 0.03125, 0.96875)
			t.SelectedTexture:SetShown(n == current)
			t:Show()
			last = t
		end
	end

	function client:openBank()
		w:Show()
		w:RefreshPageTabs(1)
		w:RefreshBagButtons()
		panel.currentPage = 1
		panel:GenerateItemSlotsForSelectedTab()
		self:settle()
		return w
	end
	function client:fillBank() panel:RefreshAllItemsForSelectedTab(); self:settle() end
	function client:bankPage(n) panel.currentPage = n; panel:GenerateItemSlotsForSelectedTab(); self:settle() end
	function client:closeBank()
		w:Hide()
		w.itemButtonBagPool:ReleaseAll()
		w.bankPageTabPool:ReleaseAll()
		panel.itemButtonPool:ReleaseAll()
	end
end
