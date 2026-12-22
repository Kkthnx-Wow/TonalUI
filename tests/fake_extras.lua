-- The bag bar, speech bubbles and the quest tracker.
-- client:speak(text, options), client:quest({ title, objectives, selected, item, progress }), client:layoutTracker().
return function(Fake, client, env, options)
	local function nothing() end
	local function texture(frame, name, layer)
		local made = frame:CreateTexture(nil, layer)
		made:SetTexture(name)
		made:SetAllPoints(frame)
		return made
	end
	local function states(button)
		local parts = {}
		for _, kind in ipairs({ "Normal", "Pushed", "Highlight" }) do
			parts[kind] = texture(button, "Game" .. kind, kind == "Highlight" and "HIGHLIGHT" or nil)
			parts[kind]:SetShown(kind == "Normal")
			button["Get" .. kind .. "Texture"] = function() return parts[kind] end
			button["Set" .. kind .. "Texture"] = function(_, path) parts[kind]:SetTexture(path) end
		end
	end

	-- Bags
	local bar = env.BagsBar
	local last
	local function bag(name, wide)
		local b = env[name] or env.CreateFrame("Button", name, bar)
		b:SetSize(wide or 45, 45)
		b:ClearAllPoints()
		if last then b:SetPoint("RIGHT", last, "LEFT", 0, 0) else b:SetPoint("RIGHT", bar, "RIGHT", 0, 0) end
		last = b
		states(b)
		b.icon, b.SquareMask = texture(b, "Icon" .. #name % 7 + 1), b:CreateMaskTexture()
		b.icon:AddMaskTexture(b.SquareMask)
		b.SlotHighlightTexture = texture(b, "GameHighlight")
		b.SlotHighlightTexture:Hide()
		b.Count = b:CreateFontString(nil, nil, "NumberFontNormal")
		b.Count:SetPoint("BOTTOMRIGHT", -2, 2)
		function b:UpdateTextures()
			self:GetNormalTexture():SetTexture("GameNormal")
			self:GetHighlightTexture():SetTexture("GameHighlight")
			self.SlotHighlightTexture:SetTexture("GameHighlight")
		end
		return b
	end
	bag("MainMenuBarBackpackButton").FreeSlots = env.MainMenuBarBackpackButton:CreateFontString(nil, nil, "NumberFontNormal")
	env.MainMenuBarBackpackButton.FreeSlots:SetPoint("CENTER", 0, -10)
	for i = 0, 3 do bag("CharacterBag" .. i .. "Slot") end
	bag("KeyRingButton", 33)
	bar.BorderArt = texture(bar, "stone")
	local function pool() return { lines = {}, EnumerateActive = function(self) return pairs(self.lines) end } end
	bar.HorizontalDividersPool, bar.VerticalDividersPool = pool(), pool()
	function bar:UpdateDividers() self.HorizontalDividersPool.lines = { [env.CreateFrame("Frame", nil, self)] = true } end
	bar:UpdateDividers()
	env.GetCursorInfo = function() return client.carried end
	function client:carry(what) self.carried = what; self:event("CURSOR_CHANGED") end

	-- Bubbles
	env.ChatBubbleFont = { GetFont = function(self) return self.path or "Fonts\\FRIZQT__.TTF", 13, "" end, SetFont = function(self, path) self.path = path end, SetFontHeight = function() end }
	client.bubbles = {}
	env.C_ChatBubbles = { GetAllChatBubbles = function(all) assert(not all); return client.hideBubbles and Fake.hide({}) or client.bubbles end }
	env.GetTime = env.GetTime or function() return client.time end
	function client:speak(text, how)
		how = how or {}
		self:event(how.event or "CHAT_MSG_SAY", text)
		local bubble = how.again or env.CreateFrame("Frame", nil, env.UIParent)
		if not how.again then
			local holder = env.CreateFrame("Frame", nil, bubble)
			holder.Center, holder.Tail = texture(holder, "stone"), texture(holder, "stone")
			holder.String = holder:CreateFontString(nil, nil, "ChatBubbleFont")
			holder.String:SetWidth(how.width or 180)
			holder.String:SetPoint("CENTER", env.UIParent, "CENTER", how.x or 0, how.y or 200)
			holder.String:SetTextColor(1, 1, 1)
			holder:SetPoint("TOPLEFT", holder.String, "TOPLEFT", -16, 16)
			holder:SetPoint("BOTTOMRIGHT", holder.String, "BOTTOMRIGHT", 16, -16)
			bubble.holder = holder
			if how.forbidden then
				function bubble:IsForbidden() return true end
				function bubble:GetChildren() error("a forbidden bubble was touched") end
			end
			self.bubbles[#self.bubbles + 1] = bubble
		end
		bubble.holder.String:SetText(text)
		return bubble
	end

	-- The tracker. Writing into it would spoil its buttons, so that fails here.
	local HEADER = { r = 0.75, g = 0.61, b = 0 }
	env.OBJECTIVE_TRACKER_COLOR = { Header = HEADER, HeaderHighlight = { r = 1, g = 0.82, b = 0 } }
	for size = 12, 22 do
		env["ObjectiveTrackerFont" .. size] = { GetFont = function(self) return self.path or "Fonts\\FRIZQT__.TTF", size, "" end, SetFont = function(self, path) self.path = path end, SetFontHeight = function() end }
	end
	if options.noTracker then return end
	local tracker = env.CreateFrame("Frame", "ObjectiveTrackerFrame", env.RightManagedFrameContainer)
	tracker:SetSize(260, 600)
	tracker:SetPoint("TOPRIGHT", env.RightManagedFrameContainer, "TOPRIGHT", 0, 0)
	tracker.NineSlice = env.CreateFrame("Frame", nil, tracker)
	tracker.NineSlice.Center = texture(tracker.NineSlice, "stone")
	tracker.NineSlice:SetPoint("TOPLEFT", -30, 0)
	tracker.NineSlice:SetPoint("TOPRIGHT", 5, 0)
	local function header(parent, text, high, size)
		local h = env.CreateFrame("Frame", nil, parent)
		h:SetSize(260, high)
		h:SetPoint("TOPLEFT")
		h.Background = texture(h, "stone")
		h.Text = h:CreateFontString(nil, nil, "x")
		h.Text:SetFont(env["ObjectiveTrackerFont" .. size]:GetFont())
		h.Text:SetTextColor(1, 0.82, 0)
		h.Text:SetPoint("LEFT", 7, 0)
		h.Text:SetText(text)
		h.MinimizeButton = env.CreateFrame("Button", nil, h)
		h.MinimizeButton:SetSize(16, 16)
		h.MinimizeButton:SetPoint("RIGHT", 1, 0)
		states(h.MinimizeButton)
		h.MinimizeButton:SetScript("OnClick", function() if parent.SetCollapsed then parent:SetCollapsed(not parent.folded) else parent.folded = not parent.folded; client:layoutTracker() end end)
		function parent:IsCollapsed() return self.folded or false end
		return h
	end
	tracker.Header = header(tracker, "All Objectives", 32, 14)
	local module = env.CreateFrame("Frame", "QuestObjectiveTracker", tracker)
	module:SetSize(260, 10)
	module:SetPoint("TOPLEFT", 0, -38)
	module.Header = header(module, "Quests", 26, 14)
	module.usedProgressBars, module.usedTimerBars = {}, {}
	function module:SetCollapsed(on) self.folded = on; client:layoutTracker() end
	-- The game does this when you enter the world, after the addons were told of the login.
	function module:SetContainer(container) self:SetParent(container) end
	function module:LayoutBlock(block) block:Show(); return true end
	function module:GetProgressBar(key)
		if not self.usedProgressBars[key] then
			local holder = env.CreateFrame("Frame", nil, self)
			holder:SetSize(192, 25)
			local bar = env.CreateFrame("StatusBar", nil, holder)
			bar:SetSize(180, 15)
			bar:SetPoint("RIGHT", 15, 0)
			bar:SetStatusBarTexture("bar")
			bar:SetMinMaxValues(0, 100)
			bar.BorderLeft, bar.ground = texture(bar, "stone"), texture(bar, "stone", "BACKGROUND")
			holder.Bar = bar
			self.usedProgressBars[key] = holder
		end
		return self.usedProgressBars[key]
	end
	function module:GetTimerBar(key) self.usedTimerBars[key] = self.usedTimerBars[key] or self:GetProgressBar("timer" .. key); return self.usedTimerBars[key] end
	local blocks = {}
	client.blocks = blocks
	function client:quest(q)
		local block = env.CreateFrame("Frame", nil, module)
		block.quest = q
		block.HeaderText = block:CreateFontString(nil, nil, "x")
		block.HeaderText:SetPoint("TOPLEFT")
		block.HeaderText:SetText(q[1])
		block.HeaderText.colorStyle = q.hard and { r = 1, g = 0.1, b = 0.1 } or HEADER
		function block:UpdateHighlight()
			local c = self.over and env.OBJECTIVE_TRACKER_COLOR.HeaderHighlight or q.hard and self.HeaderText.colorStyle or HEADER
			self.HeaderText.colorStyle = c
			self.HeaderText:SetTextColor(c.r, c.g, c.b)
		end
		block:UpdateHighlight()
		local button = env.CreateFrame("Button", nil, block)
		button:SetSize(20, 20)
		button:SetPoint("TOPRIGHT", block.HeaderText, "TOPLEFT", -7, 5)
		states(button)
		button.NormalTexture, button.PushedTexture = button:GetNormalTexture(), button:GetPushedTexture()
		button.HighlightTexture, button.Glow = texture(button, "glow"), texture(button, "glow")
		button.selected = q.selected
		function button:IsSelected() return self.selected or false end
		function button:UpdateButtonAlpha() self.NormalTexture:SetAlpha(1) end
		function button:UpdateButtonStyle() self:UpdateButtonAlpha(); self.Glow:SetShown(self.selected) end
		block.poiButton = button
		if q.item then
			local item = env.CreateFrame("Button", nil, block)
			item:SetSize(26, 26)
			item:SetPoint("TOPRIGHT", -4, 0)
			states(item)
			item.NormalTexture, item.icon = item:GetNormalTexture(), texture(item, "Icon3")
			block.ItemButton = item
		end
		blocks[#blocks + 1] = block
		self:layoutTracker()
		return block
	end
	function client:layoutTracker()
		local y = 36
		for i, block in ipairs(blocks) do
			block:SetPoint("TOPLEFT", module, "TOPLEFT", 20, -y)
			block.HeaderText:SetFont(env.ObjectiveTrackerFont12:GetFont())
			local high = 18
			for at, words in ipairs(block.quest[2] or {}) do
				block[at] = block[at] or block:CreateFontString(nil, nil, "x")
				block[at]:SetFont(env.ObjectiveTrackerFont12:GetFont())
				block[at]:SetTextColor(0.8, 0.8, 0.8)
				block[at]:SetText(words)
				block[at]:SetPoint("TOPLEFT", 8, -high)
				high = high + 16
			end
			if block.quest.progress then
				local holder = module:GetProgressBar(i)
				holder.Bar:SetValue(block.quest.progress)
				holder:SetPoint("TOPLEFT", block, "TOPLEFT", 0, -high)
				high = high + 25
			end
			block:SetSize(240, high)
			module:LayoutBlock(block)
			y = y + high + 10
		end
		module:SetHeight(module.folded and 26 or y)
		tracker.NineSlice:SetPoint("BOTTOM", module, "BOTTOM", 0, -10)
		module:SetShown(not tracker.folded)
	end
	client:layoutTracker()

	-- The warning that the world refreshes, and toasts: client:refreshWarning("...").
	local function toast(name, wide, high)
		local frame = env.CreateFrame("Button", name, env.UIParent)
		frame:SetSize(wide, high)
		frame:SetPoint("BOTTOMLEFT", 30, 55)
		texture(frame, "stone")
		frame:Hide()
		return frame
	end
	local warning, fold, friend = toast("ShardTransferImminentFrame", 250, 34), toast("ShardTransferImminentMinimizeButton", 24, 24), toast("BNToastFrame", 250, 50)
	warning.Text = warning:CreateFontString(nil, nil, "x")
	warning.Text:SetPoint("TOPLEFT", 10, -10)
	fold:SetScript("OnClick", function() warning:SetShown(not warning:IsShown()) end)
	friend.IconTexture = texture(friend, "face")
	friend.CloseButton = env.CreateFrame("Button", nil, friend)
	friend.CloseButton:SetSize(18, 18)
	friend.CloseButton:SetPoint("TOPRIGHT", -4, -3)
	texture(friend.CloseButton, "stone")
	function client:refreshWarning(words) warning.Text:SetText(words); warning:Show(); fold:Show() end
	-- The stack of toasts by the chat. The game hangs it on the column of buttons left of the chat.
	local stack = env.CreateFrame("Frame", "ChatAlertFrame", env.UIParent)
	stack:SetSize(30, 10)
	stack:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", -22, 300)
	friend:ClearAllPoints()
	friend:SetPoint("BOTTOMLEFT", stack, "BOTTOMLEFT")
	env.AlertFrame_ShowNewAlert = function(frame) frame:Show() end
	-- As BNToastMixin:ShowToast: the kind is set, then the toast shows.
	function client:friendToast(kind)
		-- The numbers are local to BNet.lua, not globals.
		friend.toastType = ({ ONLINE = 1, OFFLINE = 2, BROADCAST = 3, PENDING_INVITES = 4, NEW_INVITE = 5, CLUB_INVITATION = 6, CLUB_FINDER_INVITATION = 7 })[kind]
		env.AlertFrame_ShowNewAlert(friend)
	end
	-- The game's column of toasts in the middle, as AlertFrames.lua: a queue keeps its toasts in
	-- a pool, the column anchors them upward from its base, then the toast shows and its glow
	-- and shine show again.
	local column = env.CreateFrame("Frame", "AlertFrame", env.UIParent)
	column:SetSize(10, 10)
	column:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 128)
	local active, spare = {}, {}
	local loot = { alertFramePool = { EnumerateActive = function() return pairs(active) end }, GetAlertContainer = function() return column end }
	column.alertFrameSubSystems = { loot }
	function column:UpdateAnchors()
		local below = self
		for frame in pairs(active) do
			frame:ClearAllPoints()
			frame:SetPoint("BOTTOM", below, "TOP", 0, 10)
			below = frame
		end
	end
	local function newLoot()
		local frame = env.CreateFrame("Button", nil, env.UIParent)
		frame:SetSize(276, 96)
		frame.queue = loot
		frame.Background = texture(frame, "LootToast")
		frame.glow = texture(frame, "loottoast-glow", "OVERLAY")
		frame.shine = frame:CreateTexture(nil, "OVERLAY")
		frame.shine:SetSize(171, 75)
		frame.shine:SetPoint("BOTTOMLEFT", 0, 8)
		frame.lootItem = env.CreateFrame("Button", nil, frame)
		frame.lootItem:SetSize(52, 52)
		frame.lootItem:SetPoint("LEFT", 18, 0)
		frame.lootItem.Icon = texture(frame.lootItem, "item")
		frame.ItemName = frame:CreateFontString(nil, nil, "x")
		frame.ItemName:SetPoint("LEFT", 80, 0)
		frame:SetScript("OnHide", function(self)
			active[self] = nil
			spare[#spare + 1] = self
			column:UpdateAnchors()
		end)
		return frame
	end
	function client:lootToast(name)
		local frame = table.remove(spare) or newLoot()
		frame.ItemName:SetText(name)
		frame.Background:SetTexture("LootToast")
		active[frame] = true
		column:UpdateAnchors()
		frame:SetParent(env.UIParent)
		env.AlertFrame_ShowNewAlert(frame)
		frame.glow:Show()
		frame.shine:Show()
		return frame
	end
end
