-- The game's chat windows: client:say(text, frame), client:openChat(name, docked), client:typing(channelColor).
return function(Fake, client, env, options)
	local function nothing() end
	env.CHAT_FRAMES = {}
	env.CHAT_FRAME_TEXTURES = { "Background", "TopTexture", "ResizeButton" }
	env.TIMESTAMP_FORMAT_HHMM_24HR, env.TIMESTAMP_FORMAT_HHMM_AMPM = "%H:%M ", "%I:%M %p "
	env.ACCEPT = env.ACCEPT or "Accept"
	client.cvars.showTimestamps, client.cvars.chatClassColorOverride = "none", "0"
	client.cvars.chatMouseScroll = not options.noWheel
	local docked, selected = {}, nil

	local dock = env.CreateFrame("Frame", "GENERAL_CHAT_DOCK_FRAME", env.UIParent)
	env.GENERAL_CHAT_DOCK = dock
	dock:SetSize(200, 26)
	local more = env.CreateFrame("Button", nil, dock)
	more:SetSize(16, 16)
	more:SetPoint("BOTTOMRIGHT")
	local arrow, glow = more:CreateTexture(), more:CreateTexture()
	function more:GetNormalTexture() return arrow end
	function more:GetHighlightTexture() return glow end
	more.list = env.CreateFrame("Frame", nil, more)
	more.list.NineSlice = env.CreateFrame("Frame", nil, more.list)
	more.list:Hide()
	more:Hide()
	dock.overflowButton = more
	local strip = env.CreateFrame("ScrollFrame", nil, dock)
	strip:SetSize(0, 31)
	strip.child = env.CreateFrame("Frame", nil, strip)
	strip.child:SetSize(1, 26)
	strip:SetScrollChild(strip.child)
	dock.scrollFrame = strip
	env.FCFDockScrollFrame_JumpToTab = function(which) which:SetHorizontalScroll(0) end
	env.FCFDock_GetSelectedWindow = function(which) assert(which == dock); return selected end
	env.FCFDock_GetChatFrames = function(which) assert(which == dock); return docked end
	env.ChatFrameUtil = { IsTabAlerting = function(tab) return tab.alerting or false end,
		SendTell = function(name) client.tell = name end, SendBNetTell = function(name) client.tell = "bn:" .. name end }
	env.FCFTab_UpdateColors = function(tab) tab.Text:SetTextColor(1, 0.82, 0) end
	env.FCF_StartAlertFlash = function(frame) env[frame:GetName() .. "Tab"].alerting = true end
	env.FCF_StopAlertFlash = function(frame) env[frame:GetName() .. "Tab"].alerting = false end
	env.FCF_FadeInChatFrame, env.FCF_FadeOutChatFrame = nothing, nothing
	local function colors()
		for _, frame in ipairs(docked) do
			env.FCFTab_UpdateColors(env[frame:GetName() .. "Tab"], frame == selected)
			frame:SetShown(frame == selected)
		end
		env.FCFDock_UpdateTabs(dock)
	end
	-- Two tabs that stay, then a strip with the rest, all of one width.
	env.FCFDock_UpdateTabs = function(which)
		local fixed, moving
		for _, frame in ipairs(docked) do
			local tab = env[frame:GetName() .. "Tab"]
			tab:ClearAllPoints()
			if frame.isStaticDocked then
				if fixed then tab:SetPoint("LEFT", fixed, "RIGHT", 1, 0) else tab:SetPoint("BOTTOMLEFT", which, "BOTTOMLEFT", 0, 0) end
				fixed = tab
			else
				tab:SetParent(strip.child)
				if moving then tab:SetPoint("LEFT", moving, "RIGHT", 1, 0) else tab:SetPoint("LEFT", strip.child, "LEFT", 0, -1) end
				tab:SetWidth(60); tab.Text:SetWidth(40)
				moving = tab
			end
		end
		if fixed then strip:SetPoint("LEFT", fixed, "RIGHT") end
		strip:SetPoint("BOTTOMRIGHT", which, "BOTTOMRIGHT", 0, -1)
		env.FCFDockScrollFrame_JumpToTab(strip)
	end
	env.FCFDock_AddChatFrame = function(_, frame) docked[#docked + 1] = frame; frame.isDocked = 1; colors() end
	env.FCFDock_RemoveChatFrame = function(_, frame)
		for i, other in ipairs(docked) do if other == frame then table.remove(docked, i) end end
		frame.isDocked = nil
		colors()
		frame:Show()
	end
	function client:selectChat(frame) selected = frame; colors() end

	local function build(i, title)
		local name = "ChatFrame" .. i
		local frame = env.CreateFrame("ScrollingMessageFrame", name, env.UIParent)
		frame:SetSize(430, 120)
		frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 35, 50)
		frame.isStaticDocked = i < 3
		frame.lines, frame.offset, frame.calls = {}, 0, {}
		-- What it shows, as ChatFrameMixin keeps it. A group the client lacks is skipped.
		frame.messageTypeList, frame.channelList, frame.title = {}, {}, title
		function frame:AddMessageGroup(group) if not client.missingGroups or not client.missingGroups[group] then table.insert(self.messageTypeList, group) end end
		function frame:RemoveAllMessageGroups() self.messageTypeList = {} end
		function frame:AddChannel(channel) table.insert(self.channelList, channel) end
		function frame:RemoveAllChannels() self.channelList = {} end
		frame.font, frame.fontSize = "Fonts\\ARIALN.TTF", 14
		function frame:SetFont(path, size, flags) assert(path and size and flags); self.font, self.fontSize, self.flags = path, size, flags end
		function frame:GetFont() return self.font, self.fontSize, self.flags or "" end
		-- Whoever reads further up stays there. It is drawn a frame later, so after every hook on this.
		function frame:AddMessage(...)
			self.lines[#self.lines + 1] = { n = select("#", ...), ... }
			if #self.lines > 128 then table.remove(self.lines, 1) end
			if self.offset ~= 0 then self.offset = self.offset + 1 end
		end
		-- Behind the oldest line, and only while there is room (CircularBuffer.lua, PushBack).
		function frame:BackFillMessage(...) if #self.lines < 128 then table.insert(self.lines, 1, { n = select("#", ...), ... }) end end
		function frame:Clear() self.lines, self.offset = {}, 0 end
		function frame:SetMaxLines() error("breaks the game's battleground summary") end
		function frame:GetID() return i end
		function frame:GetNumMessages() return #self.lines end
		function frame:GetMessageInfo(at) return unpack(self.lines[at], 1, self.lines[at].n) end
		function frame:TransformMessages(predicate, transform)
			for at, line in ipairs(self.lines) do
				if predicate(unpack(line, 1, line.n)) then self.lines[at] = (function(...) return { n = select("#", ...), ... } end)(transform(unpack(line, 1, line.n))) end
			end
		end
		-- As when a whisper gets a window of its own (FloatingChatFrame.lua:947).
		function frame:RemoveMessagesByPredicate(predicate)
			local left = {}
			for _, line in ipairs(self.lines) do if not predicate(unpack(line, 1, line.n)) then left[#left + 1] = line end end
			self.lines = left
		end
		function frame:AddOnDisplayRefreshedCallback(fn) self.calls[#self.calls + 1] = fn end
		function frame:refreshed() for _, fn in ipairs(self.calls) do fn(self) end end
		function frame:AtBottom() return self.offset == 0 end
		function frame:scrollBy(by) self.offset = by; self:refreshed() end
		-- As ScrollingMessageFrame.lua: 9 lines fit, and the wheel goes three (ScrollUtil.lua:197-204).
		function frame:GetPagingScrollAmount() return 8 end
		function frame:ScrollByAmount(by) self:scrollBy(math.max(0, math.min(self.offset + by, #self.lines - 1))) end
		function frame:ScrollToTop() self:scrollBy(math.max(#self.lines - 1, 0)) end
		-- Without that option of the game the window has no script for it (ChatFrameOverrides.lua:39).
		if not options.noWheel then frame:SetScript("OnMouseWheel", function(_, way) frame:ScrollByAmount(way * 3) end) end
		for _, part in ipairs(env.CHAT_FRAME_TEXTURES) do
			env[name .. part] = part == "ResizeButton" and env.CreateFrame("Button", nil, frame) or frame:CreateTexture()
			if part ~= "ResizeButton" then env[name .. part]:SetTexture("stone") end
		end
		frame.buttonFrame = env.CreateFrame("Frame", nil, frame)
		frame.ScrollBar = env.CreateFrame("Frame", nil, frame)
		function frame:ScrollToBottom() self:scrollBy(0) end
		frame.ScrollToBottomButton = env.CreateFrame("Button", nil, frame)
		frame.ScrollToBottomButton:SetScript("OnClick", function(self) self:GetParent():ScrollToBottom() end)
		frame.ScrollToBottomButton:CreateTexture():SetTexture("stone")
		local tab = env.CreateFrame("Button", name .. "Tab", dock)
		tab:SetSize(64, 32)
		tab:CreateTexture():SetTexture("stone")
		tab.Text = tab:CreateFontString(nil, nil, "GameFontNormalSmall")
		tab.label = tab.Text
		tab.Text:SetText(title)
		tab.Text:SetPoint("CENTER", 0, -5)
		env.CreateFrame("Frame", name .. "TabFlash", tab)
		local box = env.CreateFrame("EditBox", name .. "EditBox", frame)
		frame.editBox = box
		box:SetSize(430, 32)
		box:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, 0)
		box.focusLeft = box:CreateTexture()
		box.focusLeft:SetTexture("stone")
		box.header = box:CreateFontString(nil, nil, "GameFontNormalSmall")
		box.header:SetText("Say: ")
		box.header:SetPoint("LEFT", 15, 0)
		box:Hide()
		box.altArrows = true
		function box:SetAltArrowKeyMode(on) assert(type(on) == "boolean"); self.altArrows = on end
		function box:GetAltArrowKeyMode() return self.altArrows end
		function box:UpdateHeader() self.focusLeft:SetVertexColor(unpack(client.channel or { 1, 1, 1 })); self:SetTextInsets(60, 13, 0, 0); self:SetTextColor(1, 1, 1); self.header:SetTextColor(1, 1, 1) end
		function box:GetDisplayText() return client.secretTyping and Fake.hide(self.text) or self.text end
		function box:GetVisibleTextByteLimit() return 255 end
		env.CHAT_FRAMES[#env.CHAT_FRAMES + 1] = name
		return frame
	end

	local first = build(1, "General")
	first.SetPointBase, first.ClearAllPointsBase = first.SetPoint, first.ClearAllPoints
	function first:UpdateClampOffsets() end
	selected = first
	env.FCFDock_AddChatFrame(dock, first)
	env.FCFDock_AddChatFrame(dock, build(2, "Combat Log"))
	env.COMBAT_LOG = "Combat Log"
	env.FCF_SetWindowName = function(frame, title)
		if not title or title == "" then title = env.COMBAT_LOG end
		frame.name = title
		env[frame:GetName() .. "Tab"].Text:SetText(title)
	end

	env.FCF_GetChatWindowInfo = function(id)
		local frame = env["ChatFrame" .. id]
		return env[frame:GetName() .. "Tab"].Text:GetText(), 14, 0, 0, 0, 0.25, frame:IsShown(), nil, frame.isDocked
	end

	-- Windows beyond the second are closed and kept for later, as FCF_ResetChatWindows does.
	local closed = {}
	env.FCF_OpenNewWindow = function(title)
		local frame = table.remove(closed, 1)
		if frame then
			frame.title = title
			env[frame:GetName() .. "Tab"].Text:SetText(title)
			frame:Show()
		else
			frame = build(#env.CHAT_FRAMES + 1, title)
		end
		env.FCFDock_AddChatFrame(dock, frame)
		return frame
	end
	env.FCF_ResetChatWindows = function()
		client.chatReset = (client.chatReset or 0) + 1
		for i = #docked, 3, -1 do
			local frame = docked[i]
			env.FCFDock_RemoveChatFrame(dock, frame)
			frame:Hide()
			frame:RemoveAllMessageGroups()
			frame:RemoveAllChannels()
			table.insert(closed, 1, frame)
		end
		for i = 1, 2 do
			local frame = env["ChatFrame" .. i]
			frame:RemoveAllMessageGroups()
			frame:RemoveAllChannels()
		end
	end
	-- A window that stands alone, made small (FloatingChatFrame.lua:1946-1987).
	env.FCF_MinimizeFrame = function(frame)
		if not frame.minFrame then
			frame.minFrame = env.CreateFrame("Button", frame:GetName() .. "Minimized", env.UIParent)
			frame.minFrame:SetSize(180, 32)
			frame.minFrame:SetPoint("CENTER")
		end
		frame.minimized = true
		frame.minFrame:Show()
		frame:Hide()
	end
	env.FCF_MaximizeFrame = function(frame) frame.minimized = false; frame.minFrame:Hide(); frame:Show() end
	env.FCF_SetLocked = function(frame, on) frame.locked = on end
	env.FCF_SelectDockFrame = function(frame) selected = frame end
	env.C_ChatInfo = env.C_ChatInfo or {}
	env.C_ChatInfo.GetChannelShortcutForChannelID = function(id) return ({ [1] = "General", [2] = "Trade" })[id] or "" end
	env.FCF_OpenTemporaryWindow = env.FCF_OpenNewWindow
	client.env.EditModeManagerFrame.UpdateLayoutInfo = client.env.EditModeManagerFrame.UpdateLayoutInfo or nothing
	for _, name in ipairs({ "ChatFrameMenuButton", "ChatFrameChannelButton" }) do
		local button = env.CreateFrame("Button", name, env.UIParent)
		button:SetSize(30, 30)
		button:SetScript("OnClick", function() client.opened = name end)
	end
	local friends = env.QuickJoinToastButton
	friends.Toast, friends.Toast2 = env.CreateFrame("Frame", nil, friends), env.CreateFrame("Frame", nil, friends)
	function client:say(text, frame) (frame or first):AddMessage(text, 1, 1, 1); (frame or first):refreshed() end
	-- A line as the game writes it (ChatFrameOverrides.lua:560-688). kind: "GUILD", "CHANNEL" and so on. of: guid, frame, channel.
	local GET = ({ deDE = { GUILD = "[Gilde]", OFFICER = "[Offizier]", PARTY = "[Gruppe]", PARTY_LEADER = "[Gruppenanführer]", RAID = "[Schlachtzug]", RAID_LEADER = "[Schlachtzugsleiter]", INSTANCE_CHAT = "[Instanz]", INSTANCE_CHAT_LEADER = "[Instanzanführer]" } })[options.locale]
		or { GUILD = "[Guild]", OFFICER = "[Officer]", PARTY = "[Party]", PARTY_LEADER = "[Party Leader]", RAID = "[Raid]", RAID_LEADER = "[Raid Leader]", INSTANCE_CHAT = "[Instance]", INSTANCE_CHAT_LEADER = "[Instance Leader]" }
	for kind, words in pairs(GET) do env["CHAT_" .. kind .. "_GET"] = "|Hchannel:" .. kind:gsub("_LEADER", "") .. "|h" .. words .. "|h %s: " end
	env.CHAT_CHANNEL_GET, env.CHAT_SAY_GET, env.CHAT_WHISPER_GET = "%s: ", "%s says: ", "%s whispers: "
	function client:chat(kind, text, sender, of)
		of = of or {}
		local line = env["CHAT_" .. kind .. "_GET"]:format("|Hplayer:" .. sender .. ":1:" .. kind .. "|h[|cffc79c6e" .. sender .. "|r]|h") .. text
		if kind == "CHANNEL" then line = "|Hchannel:channel:2|h[" .. (of.channel or "2. Trade - City") .. "]|h " .. line end
		local args = { n = 17, text, sender }
		args[12] = of.guid or "guid-" .. sender
		local frame = of.frame or first
		if of.hidden then line, args[1], args[2], args[12] = Fake.hide(line), Fake.hide(text), Fake.hide(sender), Fake.hide(args[12]) end
		frame:AddMessage(line, 1, 1, 1, 3, 7, 8, "CHAT_MSG_" .. kind, args, function() end)
		frame:refreshed()
		return frame.lines[#frame.lines][1]
	end
	function client:typing(frame, text, color)
		self.channel = color or { 1, 1, 1 }
		frame.editBox:Show()
		frame.editBox:SetText(text)
		frame.editBox:UpdateHeader()
	end

	-- The combat log, which the game loads late.
	function client:combatLog()
		local row = env.CreateFrame("Frame", "CombatLogQuickButtonFrame_Custom", env.ChatFrame2Tab)
		row:SetHeight(24)
		row:SetPoint("BOTTOMLEFT", env.ChatFrame2, "TOPLEFT", 0, 3); row:SetPoint("BOTTOMRIGHT", env.ChatFrame2, "TOPRIGHT", 0, 3)
		env.CombatLogQuickButtonFrame_CustomTexture = row:CreateTexture()
		env.CombatLogQuickButtonFrame_CustomTexture:SetTexture("stone")
		env.CreateFrame("StatusBar", "CombatLogQuickButtonFrame_CustomProgressBar", row):Hide()
		env.CreateFrame("Button", "CombatLogQuickButtonFrame_CustomAdditionalFilterButton", row):Hide()
		env.CombatLogQuickButtonFrame_CustomAdditionalFilterButton:SetSize(28, 28)
		env.Blizzard_CombatLog_Filters = { currentFilter = 1 }
		local last
		for i, name in ipairs({ "My actions", "What happened to me?" }) do
			local b = env.CreateFrame("Button", "CombatLogQuickButtonFrameButton" .. i, row)
			b:SetSize(80, 20); b:SetID(i); b.id = i
			function b:GetID() return i end
			b.label = b:CreateFontString(nil, nil, "GameFontNormalSmall"); b.label:SetText(name); b.label:SetPoint("CENTER")
			function b:GetTextWidth() return self.label:GetStringWidth() end
			function b:SetNormalFontObject(font) self.label.font, self.label.fontSize, self.label.painted = font:GetFont(); self.label.painted = font.painted end
			function b:SetHighlightFontObject() end
			function b:LockHighlight() end
			function b:UnlockHighlight() end
			b:SetPoint("LEFT", last or row, last and "RIGHT" or "LEFT", 3, 0)
			last = b
		end
		client:event("ADDON_LOADED", "Blizzard_CombatLog")
		return row
	end
	function client:filter(at)
		env.Blizzard_CombatLog_Filters.currentFilter = at
		for i = 1, 2 do local b = env["CombatLogQuickButtonFrameButton" .. i]; if i == at then b:LockHighlight() else b:UnlockHighlight() end end
	end
end
