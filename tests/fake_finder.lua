-- The game's window to look for a group, built like Blizzard_GroupFinder_VanillaStyle/Mainline.
-- client:finder(page) loads it the first time and shows page 1 (listing), 2 (browsing) or 3 (who).
-- client:kinds(list) shows { { id, name } }, client:activities(rows) fills the list of activities,
-- client:locked(lines) the page for members, client:listings(rows) the search, client:who(rows) the
-- who list. Needs client.parts from fake_friends.lua and the callbacks of fake_inspect.lua.
return function(_, client, env, _)
	local M = client.parts
	local at, child, words = M.at, M.child, M.words
	local GOLD, WHITE, GREY, GONE = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.5, 0.5, 0.5 }, { 0.3, 0.3, 0.3 }

	-- The callbacks for addons that load later live in fake_inspect.lua, so ours are kept here.
	local waiting, register = {}, env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name == "Blizzard_GroupFinder_VanillaStyle" then waiting[#waiting + 1] = fn else register(name, fn) end
	end

	local function art(frame, key, layer, width, height)
		local t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetAtlas(key)
		if width then t:SetSize(width, height or width); t:SetPoint("CENTER") else t:SetAllPoints(frame) end
		if key then frame[key] = t end
		return t
	end
	local function label(frame, key, color, size)
		local f = words(frame, key, color, size)
		frame[key] = f
		return f
	end
	local function box(parent, size)
		return client.windowButton(parent, nil, size, size, "CheckButton")
	end
	-- A row of a list has no picture of its own as a button, only a light.
	local function rowOf(list, width, height)
		local row = client.windowButton(list, nil, width, height)
		row:GetNormalTexture():SetAlpha(0)
		return row
	end
	local function put(text, ...) text:ClearAllPoints(); text:SetPoint(...); return text end
	local function page(name, window)
		local p = child(window, "Frame", name)
		p:SetAllPoints(window)
		p:Hide()
		p.NineSlice = child(p)
		art(p.NineSlice, "UI-Frame-Metal")
		p.PortraitContainer = at(child(p), "TOPLEFT")
		art(p.PortraitContainer, "portrait")
		p.TitleContainer = child(p, nil, nil, 1, 20)
		at(p.TitleContainer, "TOPLEFT", 58, -1); at(p.TitleContainer, "TOPRIGHT", -24, -1)
		label(p.TitleContainer, "TitleText")
		p.TitleContainer.TitleText:SetText("Looking For Group")
		art(p, "Bg", "BACKGROUND"); art(p, "TopTileStreaks", "BORDER")
		return p
	end
	-- left, top, right, bottom: the places of the game, as it sets them while the list can scroll.
	local function list(parent, left, top, right, bottom)
		local b = M.list(parent)
		b:SetPoint("TOPLEFT", left, top); b:SetPoint("BOTTOMRIGHT", right, bottom)
		parent.ScrollBar.Background:SetAlpha(0)
		parent.ScrollBar:ClearAllPoints()
		at(parent.ScrollBar, "TOPLEFT", b, "TOPRIGHT", 5, -4); at(parent.ScrollBar, "BOTTOMLEFT", b, "BOTTOMRIGHT", 5, 2)
		art(child(b), "shadow")
		return b
	end

	-- ------------------------------------------------------------- listing
	local function listing(window)
		local p = page("LFGListingFrame", window)
		for _, key in ipairs({ "RolesSection", "Inset", "DividerFrame" }) do p[key] = child(p); art(p[key], "art") end
		p.BackButton, p.PostButton = M.button(p, "Back", 111), M.button(p, "List Self", 109)
		local solo = at(child(p, nil, nil, 230, 48), "TOPLEFT", 70, -41)
		p.SoloRoleButtons = solo
		for i, key in ipairs({ "Tank", "Healer", "DPS" }) do
			local b = at(client.windowButton(solo, nil, 64, 64), "TOPLEFT", (i - 1) * 104, 0)
			art(b, "Background", "BACKGROUND", 80); art(b, "cover", "OVERLAY"):Hide()
			b.CheckButton = at(box(b, 24), "BOTTOMLEFT", -5, -5)
			solo[key] = b
		end
		local group = at(child(p, nil, nil, 192, 48), "TOPLEFT", 105, -41)
		p.GroupRoleButtons = group
		group:Hide()
		group.RoleIcon = at(client.windowButton(group, nil, 64, 64), "TOPRIGHT", 20, 0)
		art(group.RoleIcon, "Background", "BACKGROUND", 80)
		group.RolePollButton, group.RoleDropdown = M.button(group, "Role check", 120), M.dropdown(group, "Tank")
		p.NewPlayerFriendlyButton = at(client.windowButton(p, nil, 84, 84), "TOPRIGHT", -3, -30)
		p.NewPlayerFriendlyButton.newcomer = art(p.NewPlayerFriendlyButton, nil, "OVERLAY", 20)
		p.NewPlayerFriendlyButton.newcomer:SetAtlas("newplayerchat-chaticon-newcomer")
		function env.LFGListingRoleIcon_UpdateRoleTexture(icon)
			local role = env.UnitGroupRolesAssigned("player")
			icon:SetShown(role ~= "NONE")
			if role ~= "NONE" then icon:GetNormalTexture():SetTexCoord(0, 0.25, 0, 0.25) end
		end
		p.NewPlayerFriendlyButton.CheckButton = at(box(p.NewPlayerFriendlyButton, 24), "BOTTOMLEFT", 6, 5)

		local kinds = child(p)
		p.CategoryView = kinds
		at(kinds, "TOPLEFT", 8, -124); at(kinds, "BOTTOMRIGHT", -8, 40)
		local function category()
			local b = client.windowButton(kinds, nil, 420, 67)
			art(b, "Icon", "BACKGROUND"); art(b, "Cover")
			b.Label = put(b.words, "LEFT", 20, 0)
			-- As large as what lies in it, so nothing of ours may be in it.
			b.measures = true
			return b
		end
		kinds.CategoryButtons = { at(category(), "TOP", 0, -8) }
		function env.LFGListingCategorySelection_UpdateCategoryButtons(self)
			local buttons = self.CategoryButtons
			for i, kind in ipairs(client.finderKinds or {}) do
				if not buttons[i] then buttons[i] = at(category(), "TOP", buttons[i - 1], "BOTTOM", 0, -4) end
				buttons[i].categoryID = kind[1]
				buttons[i]:SetText(kind[2])
				buttons[i]:Show()
			end
			for i = #(client.finderKinds or {}) + 1, #buttons do buttons[i]:Hide() end
		end
		kinds:SetScript("OnShow", function(self) env.LFGListingCategorySelection_UpdateCategoryButtons(self) end)

		local view = child(p)
		p.ActivityView = view
		at(view, "TOPLEFT", 7, -125); at(view, "BOTTOMRIGHT", -7, 40)
		view:Hide()
		view:SetScript("OnShow", function() end)
		art(view, "BarTop", "OVERLAY"); art(view, "BarMiddle", "OVERLAY")
		view.PlayStyleDropdown, view.VoiceChatDropdown = M.dropdown(view, "Style"), put(M.dropdown(view, "None"), "BOTTOMRIGHT", -20, 12)
		view.PlayStyleDropdown:SetWidth(210); view.VoiceChatDropdown:SetWidth(220)
		put(label(view, "VoiceChatLabel"), "RIGHT", view.VoiceChatDropdown, "LEFT", -8, 0)
		view.LevelRangesCheckbox = at(child(view, nil, nil, 148, 30), "TOPRIGHT", -42, -5)
		put(label(view.LevelRangesCheckbox, "Text"), "RIGHT")
		view.LevelRangesCheckbox.Checkbox = at(box(view.LevelRangesCheckbox, 26), "LEFT", view.LevelRangesCheckbox.Text, "RIGHT", 2, -1)
		view.LevelRangesCheckbox.measures = true
		list(view, 0, -45, -28, 124)
		local comment = at(child(view, "ScrollFrame", nil, 394, 47), "BOTTOM", 0, 55)
		view.Comment = comment
		art(comment, "TopLeftTex", "BACKGROUND"); art(comment, "MiddleTex", "BACKGROUND")
		comment.EditBox = child(comment, "EditBox", nil, 376, 1)
		comment.EditBox.font, comment.EditBox.fontSize = "Fonts\\FRIZQT__.TTF", 10
		-- As the game does it: an addon may not write into it.
		function comment.EditBox:SetText() error("only the player may write here") end
		at(comment.EditBox, "TOPLEFT")
		put(label(comment.EditBox, "Instructions", { 0.35, 0.35, 0.35 }), "TOPLEFT")
		comment.ScrollBar = child(comment, "Frame", nil, 16, 20)
		for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do comment.ScrollBar[key] = client.windowButton(comment.ScrollBar, nil, 16, 16) end
		art(comment.ScrollBar, "ThumbTexture")

		local locked = child(p)
		p.LockedView = locked
		at(locked, "TOPLEFT", 22, -128)
		locked:Hide()
		label(locked, "ErrorText"); label(locked, "ActivityText")
		locked.framePool = M.pool()
		function env.LFGListingLockedView_SetLineContent(_, line, text)
			line.Text:SetText(text)
			line:SetSize(line.Text:GetWidth(), line.Text:GetHeight())
		end

		-- The two functions that fill a row. The game sets its own pictures and fonts each time.
		local function font(text, color) text.font, text.fontSize = "Fonts\\FRIZQT__.TTF", 12; text:SetTextColor(unpack(color)) end
		function env.LFGListingActivityView_InitActivityGroupButton(row, data, closed)
			row.ExpandOrCollapseButton:SetNormalTexture("Interface\\Buttons\\" .. (closed and "UI-PlusButton-Up" or "UI-MinusButton-Up"))
			row.CheckButton:SetChecked(data.ticked ~= nil)
			row.CheckButton:SetCheckedTexture("Interface\\Buttons\\" .. (data.ticked == "some" and "UI-MultiCheck-Up" or "UI-CheckBox-Check"))
			row.NameButton.Name:SetText(data.name)
			font(row.NameButton.Name, { 0.7, 0.7, 0.7 })
			row.NameButton:SetWidth(row.NameButton.Name:GetWidth())
			row.Level:Hide()
		end
		function env.LFGListingActivityView_InitActivityButton(row, data)
			row.ExpandOrCollapseButton:Hide()
			row.CheckButton:SetChecked(data.ticked ~= nil)
			row.CheckButton:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
			row.NameButton.Name:SetText(data.name)
			font(row.NameButton.Name, data.color or GOLD); font(row.Level, data.color or GOLD)
			row.NameButton:SetWidth(row.NameButton.Name:GetWidth())
			row.Level:SetText(data.level)
			row.Level:Show()
		end
	end

	-- ------------------------------------------------------------- browsing
	local function browse(window)
		local p = page("LFGBrowseFrame", window)
		art(p, "BackgroundArt", "BACKGROUND"); art(p, "BarTop", "OVERLAY"); art(p, "BarMiddle", "OVERLAY")
		p.Inset = child(p); art(p.Inset, "CustomBG")
		label(p, "NoResultsFound", GREY):Hide()
		p.CategoryDropdown, p.ActivityDropdown = M.dropdown(p, "Category"), M.dropdown(p, "Activities")
		put(p.CategoryDropdown, "TOPLEFT", 70, -43); p.CategoryDropdown:SetWidth(118)
		put(p.ActivityDropdown, "LEFT", p.CategoryDropdown, "RIGHT", 15, 0); p.ActivityDropdown:SetWidth(167)
		p.ActivityDropdown.ResetButton = M.round(p.ActivityDropdown)
		p.RefreshButton = at(client.windowButton(p, nil, 32, 32), "TOPLEFT", 379, -40)
		art(p.RefreshButton, "Icon", nil, 16)
		p.OptionsButton = at(client.windowButton(p, nil, 16, 16), "TOPRIGHT", -12, -32)
		art(p.OptionsButton, "Icon", nil, 16)
		p.OptionsButton:SetScript("OnEnter", function(self) self.Icon:SetAlpha(1) end)
		list(p, 7, -112, -22, 40)
		local spinner = at(child(p, nil, nil, 48, 48), "CENTER")
		p.SearchingSpinner = spinner
		label(spinner, "Label")
		spinner:Hide()
		spinner.BackgroundFrame, spinner.AnimFrame = child(spinner), child(spinner)
		art(spinner.BackgroundFrame, "Background"); art(spinner.BackgroundFrame, "Framing")
		art(spinner.AnimFrame, "Circle"); art(spinner.AnimFrame, "Spark")
		p.SendMessageButton, p.GroupInviteButton = M.button(p, "Send message", 111), M.button(p, "Invite", 109)

		function env.LFGBrowseUtil_MapRoleStatesToRoleIcons(icons, tank, healer, damage)
			local n = 0
			for i, on in ipairs({ tank or false, healer or false, damage or false }) do
				if on then n = n + 1; icons[n]:SetAtlas("groupfinder-icon-role-micro-" .. ({ "tank", "heal", "dps" })[i]); icons[n]:Show() end
			end
			for i = n + 1, #icons do icons[i]:Hide() end
		end
		function env.LFGBrowseGroupDataDisplayEnumerate_Update(self, kinds)
			for i, icon in ipairs(self.Icons) do icon:SetAtlas(kinds[i] or "groupfinder-icon-emptyslot") end
		end
		function env.LFGBrowseSearchEntry_Update(row)
			local data = row.info
			row.ClassIcon:SetAtlas("groupfinder-icon-class-mage")
			env.LFGBrowseUtil_MapRoleStatesToRoleIcons(row.DataDisplay.Solo.Roles, data.tank, data.healer, data.damage)
			if data.kinds then env.LFGBrowseGroupDataDisplayEnumerate_Update(row.DataDisplay.Enumerate, data.kinds) end
			local color = data.gone and GONE or data.class or GOLD
			row.Name:SetText(data.name); row.Name:SetTextColor(unpack(color))
			row.Level:SetText("Lvl 20"); row.Level:SetTextColor(unpack(data.gone and GONE or GREY))
			row.ActivityName:SetText("Deadmines"); row.ActivityName:SetTextColor(unpack(data.gone and GONE or data.matches or GREY))
			for _, key in ipairs({ "Comment", "Solo", "RoleCount", "Enumerate", "PlayerCount" }) do row.DataDisplay[key]:SetShown(key == (data.show or "Solo")) end
			row.DataDisplay.Solo.RolesText:SetTextColor(unpack(data.gone and GONE or WHITE))
			row.DataDisplay.DelistButton:SetShown(data.own or false)
		end

		local tip = at(child(env.UIParent, "Frame", "LFGBrowseSearchEntryTooltip", 200, 100), "TOPLEFT")
		tip:Hide()
		tip.NineSlice = child(tip); art(tip.NineSlice, "tooltip")
		for key, color in pairs({ Delisted = { 1, 0.1, 0.1 }, NewPlayerFriendlyText = { 0.1, 1, 0.1 }, Comment = { 0.83, 0.83, 0.83 }, MemberCount = GOLD, CompletedEncounterHeader = GOLD, VoiceChat = GOLD }) do label(tip, key, color) end
		local function member() local f = child(tip, nil, nil, 174, 14); label(f, "Name", { 0.78, 0.61, 0.43 }); label(f, "Level", GREY); art(f, "Role", nil, 16):SetAtlas("groupfinder-icon-role-large-tank"); f.Roles = { f.Role }; return f end
		tip.Leader = member()
		tip.memberPool, tip.activityPool, tip.completedEncounterPool = M.pool(), M.pool(), M.pool()
		function env.LFGBrowseSearchEntryTooltip_UpdateAndShow(self)
			local mate, text = member(), words(self, "The Temple of Atal'Hakkar and a very long name after it", GREY)
			self.memberPool.active, self.activityPool.active = { [mate] = true }, { [text] = true }
			self:Show()
			self:SetWidth(200)
			client.tipLine, client.tipMate = text, mate
		end
	end

	-- ------------------------------------------------------------- who
	local function who(window)
		local p = page("LFGWhoListFrame", window)
		label(p, "WhoFrameTotals")
		for _, key in ipairs({ "BackgroundArt", "headerBackground", "insideFrame", "BarTop", "BarMiddle" }) do art(p, key, "BACKGROUND") end
		local search = at(child(p, "EditBox", "WhoFrameEditBox", 255, 20), "TOPLEFT", 56, -40)
		p.EditBox, search.font, search.fontSize = search, "Fonts\\FRIZQT__.TTF", 12
		art(search, "searchIcon"); art(search, "Left"); label(search, "Instructions", GREY, 10)
		search.clearButton = M.round(search)
		p.WhoSearch = at(client.windowButton(p, nil, 36, 36), "LEFT", search, "RIGHT", -6, -1)
		art(p.WhoSearch, "Icon", "OVERLAY", 20)
		p.FilterDropdown = M.dropdown(p, "Filter")
		p.FilterDropdown.Arrow:SetAlpha(0)
		put(p.FilterDropdown, "LEFT", p.WhoSearch, "RIGHT", 5, 0); p.FilterDropdown:SetWidth(95)
		list(p, 16, -106, -32, 48)
	end

	local function load()
		local window = child(env.UIParent, "Frame", "LFGParentFrame", 458, 535)
		at(window, "TOPLEFT", 16, -116)
		window:SetFrameLevel(10)
		window:Hide()
		at(client.windowButton(window, "LFGParentFrameCloseButton", 24, 24), "TOPRIGHT")
		local eye = at(client.windowButton(window, "LFGParentFramePortrait", 64, 64), "CENTER", window, "TOPLEFT", 25, -22)
		art(eye, "texture")
		listing(window); browse(window); who(window)
		local pages = { env.LFGListingFrame, env.LFGBrowseFrame, env.LFGWhoListFrame }
		local tabs = {}
		function window:open(n)
			for i, p in ipairs(pages) do p:SetShown(i == n); tabs[i].SelectedTexture:SetShown(i == n) end
		end
		for i, key in ipairs({ "ListingTab", "BrowsingTab", "WhoListingTab" }) do
			local tab = child(window, "Frame", nil, 43, 55)
			for _, part in ipairs({ "Background", "Icon", "SelectedTexture", "TabGlow", "HighlightTexture" }) do art(tab, part) end
			if i == 1 then at(tab, "TOPLEFT", window, "TOPRIGHT", 0, -60) else at(tab, "TOPLEFT", tabs[i - 1], "BOTTOMLEFT", 0, -2) end
			tab:SetScript("OnMouseUp", function() window:open(i) end)
			tabs[i], window[key] = tab, tab
		end
		for _, fn in ipairs(waiting) do fn() end
	end

	function client:finder(n)
		if not env.LFGParentFrame then load() end
		env.LFGParentFrame:Show()
		env.LFGParentFrame:open(n or 1)
		self:settle()
		return env.LFGParentFrame
	end

	local function view(name)
		local p = env.LFGListingFrame
		for _, key in ipairs({ "CategoryView", "ActivityView", "LockedView" }) do p[key]:SetShown(key == name) end
		return p[name]
	end
	function client:kinds(kinds)
		self.finderKinds = kinds
		view("CategoryView")
		env.LFGListingCategorySelection_UpdateCategoryButtons(env.LFGListingFrame.CategoryView)
		return env.LFGListingFrame.CategoryView.CategoryButtons
	end
	-- Fills the rows of a list again, and tells who listens, as the game's lists do.
	local function fill(list, rows, new, each)
		local defs = {}
		for i, data in ipairs(rows) do defs[i] = { new = function(b) return new(b, data) end, fill = function(row) each(row, data) end } end
		client:rows(list, defs)
		client:settle()
		return list.rows
	end
	function client:activities(rows, plain)
		local list = view(nil) or env.LFGListingFrame.ActivityView
		list.ScrollBox:SetShown(not plain)
		view("ActivityView")
		return fill(list.ScrollBox, rows, function(b)
			local row = child(b, nil, nil, 295, 22)
			row.Level = put(words(row, ""), "RIGHT")
			row.ExpandOrCollapseButton = at(client.windowButton(row, nil, 16, 16), "LEFT")
			row.CheckButton = at(box(row, 30), "LEFT", row.ExpandOrCollapseButton, "RIGHT", 4, 0)
			row.NameButton = at(child(row, "Button", nil, 0, 22), "LEFT", row.CheckButton, "RIGHT")
			row.NameButton.Name = put(words(row.NameButton, ""), "LEFT")
			return row
		end, function(row, data)
			if data.level then env.LFGListingActivityView_InitActivityButton(row, data) else env.LFGListingActivityView_InitActivityGroupButton(row, data, data.closed) end
		end)
	end
	function client:locked(lines)
		local p = view("LockedView")
		for _, text in ipairs(lines) do
			local line = child(p, "Button")
			line.Text = words(line, "")
			p.framePool.active[line] = true
			env.LFGListingLockedView_SetLineContent(p, line, text)
		end
		return p
	end
	local function entry(b, data)
		local row = rowOf(b, 312, data.heading and 36 or 72)
		art(row, "ResultBG", "BACKGROUND")
		if data.heading then
			put(label(row, "CategoryLabel"), "LEFT", 12, -4)
			art(row, "ExpandIcon"):Hide(); art(row, "CollapseIcon"); art(row, "Highlight", "HIGHLIGHT")
			row:SetScript("OnClick", function(self)
				if self.ExpandIcon:IsShown() then self.ExpandIcon:Hide(); self.CollapseIcon:Show() else self.ExpandIcon:Show(); self.CollapseIcon:Hide() end
			end)
			return row
		end
		art(row, "Highlight", "BACKGROUND"):Hide(); art(row, "Selected", "OVERLAY"):Hide()
		for _, key in ipairs({ "Name", "Level", "ActivityName" }) do label(row, key) end
		put(row.Name, "TOPLEFT", 13, -14); put(row.Level, "BOTTOMLEFT", row.Name, "BOTTOMRIGHT", 4, 0)
		put(row.ActivityName, "TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)
		put(label(row, "PlaystyleLabel", { 0.1, 1, 0.1 }), "TOPLEFT", row.ActivityName, "BOTTOMLEFT", 0, -2)
		local d = at(child(row, nil, nil, 200, 32), "RIGHT", -2, -1)
		row.DataDisplay = d
		label(d, "Comment", { 0.83, 0.83, 0.83 })
		for _, key in ipairs({ "Solo", "RoleCount", "Enumerate", "PlayerCount" }) do d[key] = child(d); d[key]:SetAllPoints(d) end
		d.Solo.Roles, d.Enumerate.Icons = {}, {}
		for i = 1, 3 do d.Solo.Roles[i] = art(d.Solo, nil, nil, 23) end
		for i = 1, 5 do d.Enumerate.Icons[i] = art(d.Enumerate, nil, nil, 27) end
		art(row, "ClassIcon", nil, 24); art(row, "NewPlayerFriendlyIcon", nil, 20):SetAtlas("newplayerchat-chaticon-newcomer")
		for key, sign in pairs({ TankIcon = "tank", HealerIcon = "heal", DamagerIcon = "dps" }) do art(d.RoleCount, key, nil, 17):SetAtlas("groupfinder-icon-role-large-" .. sign) end
		label(d.Solo, "RolesText", WHITE); label(d.PlayerCount, "Count", WHITE)
		for _, key in ipairs({ "TankCount", "HealerCount", "DamagerCount" }) do label(d.RoleCount, key, WHITE) end
		d.DelistButton = at(client.windowButton(d, nil, 24, 22), "RIGHT", -8, 0)
		art(d.DelistButton, "Icon")
		return row
	end
	function client:listings(rows)
		return fill(env.LFGBrowseFrame.ScrollBox, rows, entry, function(row, data)
			row.info = data
			if not data.heading then env.LFGBrowseSearchEntry_Update(row) end
		end)
	end
	function client:who(rows)
		return fill(env.LFGWhoListFrame.ScrollBox, rows, function(b)
			local row = rowOf(b, 269, 69)
			art(row, "Background", "BACKGROUND"); art(row, "Selected", "BACKGROUND"):Hide()
			for _, key in ipairs({ "Name", "Level", "Race", "Class", "Variable", "GuildName" }) do label(row, key) end
			put(row.Name, "TOPLEFT", 10, -8); put(row.Level, "TOPLEFT", row.Name, "BOTTOMLEFT", 0, -6); put(row.Race, "LEFT", row.Level, "RIGHT", 10, 0)
			put(row.Class, "LEFT", row.Race, "RIGHT", 10, 0); put(row.Variable, "TOPLEFT", row.Level, "BOTTOMLEFT", 0, -6); put(row.GuildName, "LEFT", row.Variable, "RIGHT", 10, 0)
			row.InviteButton = at(client.windowButton(row, nil, 36, 36), "RIGHT", -20, 0)
			art(row.InviteButton, "Icon", "OVERLAY", 20)
			return row
		end, function(row, data)
			row.Name:SetText(data.name)
			row.Class:SetText("Class"); row.Class:SetTextColor(unpack(data.class))
			row.Selected:SetShown(data.chosen or false)
		end)
	end
end
