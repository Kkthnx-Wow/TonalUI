-- The game's group panel, built like Blizzard_CompactRaidFrames/Mainline/Blizzard_CompactRaidFrameManager on Forever.
-- client:manager({ raid, leader, dungeon, target, mark, closed }) shows it for that place in the group, as the game does.
-- The panel itself is protected, as the party frames can hang on it.
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local function atlas(frame, name, layer, w, h) local t = pic(frame, nil, layer, w, h); t:SetAtlas(name); return t end
	local function button(parent, w, h, name, kind) local b = client.windowButton(parent, name, w, h, kind); b.words:SetText(""); return b end

	local panel = at(child(env.UIParent, "Frame", "CompactRaidFrameManager", 222, 140), "TOPLEFT", -200, -140)
	panel:SetFrameLevel(1); panel.protected = true; panel:Hide()
	panel.Background = pic(panel, "GM-bg")
	local display = child(panel, "Frame", "CompactRaidFrameManagerDisplayFrame"); display:SetAllPoints(panel); display:Hide()
	panel.displayFrame = display
	panel.toggleButtonForward, panel.toggleButtonBack = at(button(panel, 16, 35), "RIGHT", -7, 0), at(button(panel, 16, 35), "RIGHT", -7, -20)
	display.label, display.memberCountLabel = at(words(display, "RAID"), "TOPLEFT", 10, -15), at(words(display, "10/10"), "TOPRIGHT", -30, -15)
	local function dropdown(width) local d = button(display, width, 25); d.Text = words(d, "Party"); at(d.Text, "LEFT", 8, 0); return d end
	display.ModeControlDropdown, display.RestrictPingsDropdown = at(dropdown(100), "TOPLEFT", 10, -10), dropdown(158)
	at(button(display, 16, 16, "CompactRaidFrameManagerDisplayFrameOptionsButton"), "TOPRIGHT", -12, -13)
	display.RestrictPingsLabel = words(display, "Restrict Pings To:"); display.RestrictPingsLabel:SetWidth(158)

	local options = child(display, "Frame", nil, 222, 95); display.filterOptions = options
	for _, key in ipairs({ "filterRoleTank", "filterRoleHealer", "filterRoleDamager" }) do options[key] = button(options, 64, 26) end
	options.filterGroupButtons = {}
	for i = 1, 8 do
		local b = button(options, 45, 34)
		b.PlayerIndicator = atlas(b, "GM-indicator-player", "OVERLAY", 8, 8)
		options.filterGroupButtons[i] = b
	end
	local ACTIONS = { "difficulty", "editMode", "settings", "hiddenModeToggle", "everyoneIsAssistButton", "readyCheckButton", "rolePollButton", "countdownButton" }
	for _, key in ipairs(ACTIONS) do
		display[key] = button(display, 40, 40, nil, key == "everyoneIsAssistButton" and "CheckButton" or nil)
		if key ~= "everyoneIsAssistButton" then display[key].GetCheckedTexture = nil end
	end

	local markers = child(display, "Frame", nil, 222, 99); display.raidMarkers = markers
	markers.BG = pic(markers, "GM-tab-body", "BACKGROUND", 194, 85)
	markers.raidMarkerUnitTab, markers.raidMarkerGroundTab = button(markers, 70, 15), button(markers, 70, 15)
	markers.Tabs = { markers.raidMarkerUnitTab, markers.raidMarkerGroundTab }
	markers.activeTab = markers.Tabs[1]
	function markers:SetTab(tab)
		self.activeTab = tab
		for _, t in ipairs(self.Tabs) do t:GetNormalTexture():SetAtlas(t == tab and "GM-tab-selected" or "GM-tab-inActive") end
	end
	for _, key in ipairs({ "1", "2", "3", "4", "5", "6", "7", "8", "Remove", "Reset" }) do
		local b = button(markers, 35, 35); markers["raidMarker" .. key] = b
		b.backgroundTexture = atlas(b, "GM-button-marker-available", "BACKGROUND", 44, 44)
		b.markerTexture = atlas(b, "GM-raidMarker" .. key, "ARTWORK", 26, 26)
	end

	local bottom = child(panel, "Frame", nil, 160, 53); panel.BottomButtons = bottom
	B.button(bottom, "CompactRaidFrameManagerLeavePartyButton", "Leave Party", 160, 24)
	B.button(bottom, "CompactRaidFrameManagerLeaveInstanceGroupButton", "Leave Instance Group", 160, 24)

	-- The game may touch its protected panel in combat too.
	local function game(fn) local now = client.combat; client.combat = false; fn(); client.combat = now end
	local state = {}
	function env.CompactRaidFrameManager_UpdateRaidIcons()
		for i = 1, 8 do
			local b = markers["raidMarker" .. i]
			b:SetEnabled(state.target or false)
			b.backgroundTexture:SetAtlas(not state.target and "GM-button-marker-disabled" or i == state.mark and "GM-button-marker-selected" or "GM-button-marker-available")
		end
		markers.raidMarkerReset:SetEnabled(state.mark ~= nil); markers.raidMarkerRemove:SetEnabled(state.mark ~= nil)
	end
	function env.CompactRaidFrameManager_UpdateFilterInfo()
		for i, b in ipairs(options.filterGroupButtons) do
			b:SetEnabled(i <= 2); b:GetNormalTexture():SetAtlas(i == 1 and "common-button-tertiary-selected" or "common-button-tertiary-normal")
		end
	end
	function env.CompactRaidFrameManager_UpdateOptionsFlowContainer()
		local lead, raid = state.leader or false, state.raid or false
		panel.Background:SetAtlas("GM-bgOpen")
		if not panel.line then panel.line = atlas(panel, "GM-bgOpen-divider-vertical") end
		display.ModeControlDropdown:SetShown(lead); options:SetShown(raid)
		local shown = { editMode = true, settings = raid, hiddenModeToggle = raid, everyoneIsAssistButton = raid, readyCheckButton = lead, rolePollButton = lead, countdownButton = lead }
		for i, key in ipairs(ACTIONS) do display[key]:SetShown(shown[key] or false); display[key]:ClearAllPoints(); at(display[key], "TOPLEFT", 10 + i * 5, -48) end
		markers:SetShown(not raid or lead); display.RestrictPingsLabel:SetShown(lead); display.RestrictPingsDropdown:SetShown(lead)
		bottom:ClearAllPoints(); at(bottom, "TOPLEFT", panel, "TOPLEFT", 27, -250); bottom:Show()
		game(function() panel:SetHeight(320) end)
	end
	function client:manager(set)
		state = set
		game(function() panel:Show(); panel:ClearAllPoints(); at(panel, "TOPLEFT", set.closed and -200 or 0, -140) end)
		display:SetShown(not set.closed); panel.toggleButtonBack:SetShown(not set.closed); panel.toggleButtonForward:SetShown(set.closed or false)
		env.CompactRaidFrameManagerLeaveInstanceGroupButton:SetEnabled(set.dungeon or false)
		env.CompactRaidFrameManager_UpdateOptionsFlowContainer()
		env.CompactRaidFrameManager_UpdateRaidIcons(); env.CompactRaidFrameManager_UpdateFilterInfo()
		return panel
	end
end
