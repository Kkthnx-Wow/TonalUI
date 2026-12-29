-- Callboard's own UI files from the folder beside ours, on the stand-in client. B.there is false without them.
-- Call B.add(client) after client:loadAll() and before the login. What it finds in the group finder and in chat comes
-- from b.state. Change that, then call b.refresh(). b.open() opens the window, b.prompt() its small box for a text.
local FOLDER = "../Callboard/"
local FILES = { "Core/Core", "Locales/Text", "Locales/deDE", "Core/Data", false, "UI/Rows", "UI/FilterMenu", "UI/Prompt", "UI/Window", "UI/SideTab", "UI/Minimap", "UI/Alerts" }

local B = {}
local try = io.open(FOLDER .. "UI/Window.lua")
B.there = try ~= nil
if try then try:close() end

local function nothing() end
local GOLD, WHITE = { 1, 0.82, 0 }, { 1, 1, 1 }

-- Long and short names, every kind of row: who, what is taken, who fills it, and why it fits.
function B.entries()
	local function group(id, name, class, title, filled, more)
		local count = filled[1] + filled[2] + filled[3]
		local e = { kind = "group", source = "listing", activities = { title }, rank = { tie = id, first = title }, name = name, class = class, numMembers = count, maxMembers = 5,
			filled = { tank = filled[1], healer = filled[2], dps = filled[3] }, who = filled.who, ranged = filled.ranged or 0, reasons = {}, at = 940 }
		for key, value in pairs(more or {}) do e[key] = value end
		return e
	end
	local function player(id, name, class, roles, more)
		local e = { kind = "player", source = "chat", activities = { "Scarlet Monastery" }, rank = { tie = id, first = "Scarlet Monastery" }, name = name, class = class, roles = roles, reasons = {}, at = 700 }
		for key, value in pairs(more or {}) do e[key] = value end
		return e
	end
	return {
		groups = {
			group("g1", "Torvald Marr", "WARRIOR", "Scarlet Monastery - Cathedral", { 1, 0, 3, ranged = 1, who = { tank = { "WARRIOR" }, healer = {}, dps = { "ROGUE", "PALADIN", "MAGE" } } }, { reasons = { "needs healer", "you have this quest" }, playstyle = 2, isNew = true }),
			group("g2", "Aelwyn", "PRIEST", "Razorfen Downs", { 0, 1, 2, ranged = 2, who = { tank = {}, healer = { "PRIEST" }, dps = { "HUNTER", "WARLOCK" } } }, { reasons = { "needs healer", "friend" }, welcomesNew = true }),
			group("g3", "Bramblefoot Hale", "DRUID", "Zul'Farrak", { 1, 1, 3, ranged = 0, who = { tank = { "DRUID" }, healer = { "SHAMAN" }, dps = { "ROGUE", "ROGUE", "WARRIOR" } } }, { reasons = { "your level" }, faded = true }),
			group("g4", "Kess Vale", "ROGUE", "Molten Core", { 2, 6, 14 }, { maxMembers = 40, note = "Need two more healers, fast run, bring your own flasks please" }),
		},
		players = {
			player("p1", "Seriane Vale", "MAGE", { dps = true }, { level = 38, reasons = { "right level" }, chatText = "LFG SM cath, mage with water" }),
			player("p2", "Ilo Marsh", "PALADIN", { tank = true, healer = true }, { source = "listing", level = 40, zone = "Hillsbrad", reasons = { "guild" } }),
			player("p3", "Dara Finch", "WARRIOR", { dps = true }, { source = "listing", level = 41 }),
		},
		recent = {}, sellers = {}, hidden = 0, otherLevels = 0, listingState = "ready", category = 2,
	}
end

function B.add(client, set)
	local env, parts = client.env, client.parts
	local b = { calls = {}, state = { result = B.entries(), search = "ready", age = 12, canSearch = true, stale = false, filters = 0, actions = {}, picks = {} } }
	for key, value in pairs(set or {}) do b.state[key] = value end
	local s = b.state
	client.addons.Callboard = true

	-- ------------------------------------------------------------- the game's fonts and functions
	local function named(name) return { font = "Fonts\\FRIZQT__.TTF", fontSize = name:find("Small") and 10 or 12, painted = name:find("Highlight") and WHITE or name:find("Disable") and { 0.5, 0.5, 0.5 } or GOLD } end
	local function text(f, name)
		local font = named(name)
		f.font, f.fontSize, f.painted = font.font, font.fontSize, font.painted
		-- The fonts of the game have a shadow.
		f:SetShadowOffset(1, -1)
		f:SetJustifyH("CENTER")
		function f:SetFontObject(new) new = type(new) == "string" and named(new) or new; self:SetFont(new.font, new.fontSize, ""); self:SetTextColor(unpack(new.painted)) end
		function f:SetMaxLines(n) self.lines = n; if n == 1 then self:SetWordWrap(false) end end
		function f:AdjustPointsOffset(x, y) for _, p in pairs(self.points) do p.x, p.y = p.x + x, p.y + y end; client.version = client.version + 1 end
		return f
	end
	local theirs = setmetatable({ _G = env }, { __index = env, __newindex = env })
	for name, word in pairs({ TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage", CANCEL = "Cancel", CLOSE = "Close", INVITE = "Invite", WHISPER = "Whisper", LFG_LIST_NEW_PLAYER_FRIENDLY_HEADER = "Welcomes new players",
		GROUP_FINDER_GENERAL_PLAYSTYLE2 = "Relaxed" }) do rawset(theirs, name, word) end
	rawset(theirs, "SOUNDKIT", setmetatable({}, { __index = function() return 1 end }))
	rawset(theirs, "PlaySound", nothing)
	rawset(theirs, "debugprofilestop", function() return 0 end)
	rawset(theirs, "strtrim", function(words) return (words:gsub("^%s+", ""):gsub("%s+$", "")) end)
	rawset(theirs, "time", function() return client.time end)
	rawset(theirs, "IsInInstance", nothing)
	rawset(theirs, "IsInGroup", nothing)
	rawset(theirs, "HideUIPanel", function(frame) frame:Hide() end)
	rawset(theirs, "CreateAtlasMarkup", function(name, wide, high) return ("|A:%s:%d:%d:0:0|a"):format(name, high, wide) end)
	rawset(theirs, "GetClassColorObj", function(class)
		local c = env.RAID_CLASS_COLORS[class]
		return { WrapTextInColorCode = function(_, words) return ("|cff%02x%02x%02x%s|r"):format(c.r * 255 + 0.5, c.g * 255 + 0.5, c.b * 255 + 0.5, words) end }
	end)
	rawset(theirs, "CreateAnchor", function(point, x, y) return { point, x, y } end)
	rawset(theirs, "CreateDataProvider", function(items) return items end)
	rawset(theirs, "ScrollBoxConstants", { RetainScrollPosition = true })

	-- ------------------------------------------------------------- the game's templates
	local make = {}
	function make.PortraitFrameTemplate()
		local f = parts.window(nil, 458, 535)
		f:ClearAllPoints()
		f:SetFrameLevel(1)
		f:Show()
		text(f.TitleContainer.TitleText, "GameFontNormal")
		function f:SetTitle(words) self.TitleContainer.TitleText:SetText(words) end
		function f:SetTitleOffsets(left, right) local t = self.TitleContainer; t:ClearAllPoints(); t:SetPoint("TOPLEFT", self, "TOPLEFT", left, -1); t:SetPoint("TOPRIGHT", self, "TOPRIGHT", right, -1) end
		function f:SetPortraitToAsset(path) self.PortraitContainer.portrait:SetTexture(path) end
		f.SetResizable = nothing
		return f
	end
	function make.UIPanelButtonTemplate(parent)
		local f = parts.button(parent, "", 100)
		f:ClearAllPoints()
		f.Text = text(f.words, "GameFontNormal")
		-- A font object carries its own size, so nothing lifts it to 14.
		local show = f.showFont
		function f:showFont() show(self); local font = self.enabled and self.NormalFont or self.DisabledFont; if font then self.words:SetFontHeight(font.fontSize) end end
		f.SetMotionScriptsWhileDisabled = nothing
		function f:LockHighlight() self.locked = true end
		function f:UnlockHighlight() self.locked = false end
		return f
	end
	function make.UICheckButtonTemplate(parent)
		local f = parts.check(parent)
		f:ClearAllPoints()
		text(f.Text, "GameFontNormalSmall"):SetText("")
		function f:SetHitRectInsets(_, right) self.reach = -right end
		return f
	end
	local function menu(f)
		f.IsMenuOpen = function() return false end
		f.GenerateMenu = function(self) if self.saying then self.Text:SetText(self.saying()) end end
		function f:SetDefaultText(words) self.Text:SetText(words) end
		function f:SetSelectionText(fn) self.saying = fn end
		function f:SetupMenu(fn) self.generator = fn; self:GenerateMenu() end
		return f
	end
	function make.WowStyle1DropdownTemplate(parent)
		local f = parts.dropdown(parent, "")
		f:ClearAllPoints()
		text(f.Text, "GameFontHighlight")
		f.Text:ClearAllPoints(); f.Text:SetPoint("LEFT", 9, 0); f.Text:SetPoint("RIGHT", -20, 0)
		f.Text:SetJustifyH("LEFT"); f.Text:SetWordWrap(false)
		-- The game colors the words with every change of the state (MenuTemplates.lua).
		function f:OnButtonStateChanged() self.Text:SetTextColor(unpack(self.enabled and WHITE or { 0.5, 0.5, 0.5 })); self.Arrow:SetAtlas("common-dropdown-a-button") end
		f:SetScript("OnEnable", function(self) self:OnButtonStateChanged() end)
		f:SetScript("OnDisable", function(self) self:OnButtonStateChanged() end)
		return menu(f)
	end
	-- Without an arrow. The button is as wide as its words and 60 more.
	function make.WowStyle1FilterDropdownTemplate(parent)
		local f = parts.dropdown(parent, "")
		f:ClearAllPoints()
		f.Arrow:Hide(); f.Arrow = nil
		f:SetSize(135, 18)
		text(f.Text, "GameFontHighlight")
		f.Text:ClearAllPoints(); f.Text:SetPoint("TOP")
		function f:OnButtonStateChanged() self.Background:SetAtlas("common-dropdown-b-button") end
		f.ResetButton = client.windowButton(f, nil, 23, 23)
		f.ResetButton:SetPoint("CENTER", f, "TOPRIGHT", -3, 0)
		function f:SetIsDefaultCallback(fn) self.isDefault = fn end
		function f:SetDefaultCallback(fn) self.ResetButton:SetScript("OnClick", fn) end
		function f:ValidateResetState() self.ResetButton:SetShown(not self.isDefault()) end
		function f:SetText(words) self.Text:SetText(words); self:SetWidth(self.Text:GetStringWidth() + 60) end
		return menu(f)
	end
	function make.MinimalScrollBar(parent)
		local f = parts.scrollBar(parent)
		f:ClearAllPoints()
		f.Background:Hide()
		f.Track:ClearAllPoints(); f.Track:SetPoint("TOP", 0, -19); f.Track:SetPoint("BOTTOM", 0, 19)
		return f
	end
	function make.LoadingSpinnerTemplate(parent)
		local f = parts.child(parent, nil, nil, 48, 48)
		f.BackgroundFrame, f.AnimFrame = parts.child(f), parts.child(f)
		for _, one in ipairs({ f.BackgroundFrame, f.AnimFrame }) do one:SetAllPoints(f) end
		f.BackgroundFrame.Background, f.BackgroundFrame.Framing = parts.atlas(f.BackgroundFrame, "spinner-dark"), parts.atlas(f.BackgroundFrame, "spinner-ring")
		f.AnimFrame.Circle, f.AnimFrame.Spark = parts.atlas(f.AnimFrame, "spinner-circle"), parts.atlas(f.AnimFrame, "spinner-spark")
		return f
	end
	function make.PanelResizeButtonTemplate(parent)
		local f = client.windowButton(parent, nil, 16, 16)
		f.Init = nothing
		return f
	end
	function make.DialogBorderTemplate(parent)
		local f = parts.child(parent)
		f:SetAllPoints(parent)
		f:SetFrameLevel(parent:GetFrameLevel())
		f.Bg, f.TopEdge = parts.atlas(f, "UI-DialogBox-Background", "BACKGROUND"), parts.atlas(f, "UI-DialogBox-Border", "BORDER")
		return f
	end
	function make.InputBoxTemplate(parent)
		local f = parts.field(parent)
		f:ClearAllPoints()
		return f
	end
	function make.LargeSideTabButtonTemplate(parent)
		local f = parts.child(parent, "Button", nil, 43, 55)
		f.Background, f.Icon = parts.atlas(f, "common-sidetab", "BACKGROUND"), parts.atlas(f, "sign", "ARTWORK", 30, 30)
		f.SelectedTexture, f.TabGlow = parts.atlas(f, "common-sidetab-selected", "OVERLAY"), parts.atlas(f, "glow", "OVERLAY")
		f.HighlightTexture = parts.atlas(f, "common-sidetab-hover", "HIGHLIGHT")
		function f:SetChecked(on) self.SelectedTexture:SetShown(on); self.Icon:SetSize(30, 30) end
		return f
	end

	-- ------------------------------------------------------------- Callboard's own templates (UI/Rows.xml, UI/Alerts.xml)
	local function strip(f, layer, name, top)
		local t = f:CreateTexture(nil, layer)
		t:SetAtlas(name)
		t:SetPoint("TOPLEFT", 3, top); t:SetPoint("BOTTOMRIGHT", -3, 0)
		return t
	end
	local function label(f, key, font, side)
		f[key] = text(f:CreateFontString(nil, "ARTWORK", font), font)
		f[key]:SetJustifyH(side or "LEFT")
		return f[key]
	end
	function make.CallboardHeaderTemplate(parent)
		local f = parts.child(parent, "Button", nil, 312, 32)
		strip(f, "BACKGROUND", "common-button-list-collapseExpand", -6)
		label(f, "Label", "GameFontNormal"):SetPoint("LEFT", 14, -3)
		f.ExpandIcon, f.CollapseIcon = parts.atlas(f, "common-button-list-plus", nil, 12, 12), parts.atlas(f, "common-button-list-minus", nil, 12, 12)
		for _, sign in ipairs({ f.ExpandIcon, f.CollapseIcon }) do sign:ClearAllPoints(); sign:SetPoint("CENTER", f, "RIGHT", -18, -3) end
		strip(f, "HIGHLIGHT", "common-button-list-collapseExpand", -6)
		return f
	end
	function make.CallboardRowTemplate(parent)
		local f = parts.child(parent, "Button", nil, 312, 52)
		strip(f, "BACKGROUND", "groupfinder-highlightbar", -2)
		f.Selected = strip(f, "BORDER", "groupfinder-highlightbar-yellow", -2)
		f.Selected:SetAlpha(0.5); f.Selected:Hide()
		f.Arrows, f.Slots, f.Classes = {}, {}, {}
		for i = 1, 5 do
			local x = -186 + (i - 1) * 18
			local function icon(list, size, dx, dy, hidden)
				local t = f:CreateTexture(nil, "ARTWORK")
				t:SetSize(size, size); t:SetPoint("TOPRIGHT", x + dx, dy); t:SetShown(not hidden)
				list[i] = t
				return t
			end
			icon(f.Arrows, 10, -4, -25, true):SetAtlas("auctionhouse-icon-buyallarrow")
			icon(f.Slots, 18, 0, -8)
			icon(f.Classes, 16, -1, -33, true)
		end
		label(f, "Size", "GameFontHighlight", "RIGHT"):SetPoint("TOPRIGHT", -210, -9); f.Size:SetSize(44, 16)
		label(f, "Title", "GameFontNormal"):SetPoint("TOPLEFT", 14, -9); f.Title:SetPoint("TOPRIGHT", f.Size, "TOPLEFT", -6, 0); f.Title:SetHeight(16); f.Title:SetWordWrap(false)
		label(f, "Line", "GameFontHighlightSmall"):SetPoint("BOTTOMLEFT", 14, 8); f.Line:SetPoint("BOTTOMRIGHT", -114, 8); f.Line:SetHeight(14); f.Line:SetWordWrap(false)
		strip(f, "HIGHLIGHT", "groupfinder-highlightbar-blue", -2):SetAlpha(0.4)
		f.Action = make.UIPanelButtonTemplate(f)
		f.Action:SetSize(96, 24); f.Action:SetPoint("RIGHT", -10, -1)
		text(f.Action.Text, "GameFontNormalSmall")
		-- NewFeatureLabelTemplate at 0.8. Frames have no scale here, so its words and offsets are made smaller instead.
		local new, by = parts.child(f, nil, nil, 40, 20), 0.8
		f.New = new
		new:Hide()
		new.GetScale = function() return by end
		local place = new.SetPoint
		function new:SetPoint(point, rel, to, x, y) place(self, point, rel, to, x * by, y * by) end
		for _, key in ipairs({ "BGLabel", "Label" }) do
			local words = label(new, key, "GameFontHighlight", "CENTER")
			local face, wide, high = words.SetFont, words.GetStringWidth, words.SetFontHeight
			function words:SetFont(path, size, flags) return face(self, path, size * by, flags) end
			function words:SetFontHeight(size) high(self, size * by) end
			function words:GetFont() return self.font, self.fontSize / by, "" end
			function words:GetStringWidth() return wide(self) / by end
			words.fontSize = 12 * by
			-- It gives the text the width that its words need at that moment.
			function words:SetTextToFit(new) self:SetWidth(0); self:SetText(new); self:SetWidth(wide(self)) end
			words:SetTextToFit("NEW")
			words:SetPoint("LEFT", 20 * by, 0)
		end
		new.Glow = parts.atlas(new, "collections-newglow", "OVERLAY")
		new:SetScript("OnShow", function(self) self.Glow:SetAlpha(1) end)
		return f
	end

	-- A list as ScrollBox.lua: told when it takes a frame, then the frame is filled, then told again.
	function make.WowScrollBoxList(parent)
		local f = parts.child(parent)
		f:SetClipsChildren(true)
		f.told, f.taken, f.rows, f.data, f.spare = {}, {}, {}, {}, {}
		function f:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
		function f:ScrollToElementDataByPredicate(fn) for i, item in ipairs(self.data) do if fn(item) then b.scrolled = i end end end
		function f:SetDataProvider(data)
			for _, row in ipairs(self.rows) do row:Hide(); local list = self.spare[row.template]; list[#list + 1] = row end
			self.rows, self.data = {}, data
			local y = 0
			for i, item in ipairs(data) do
				self.factory(function(template, init)
					self.spare[template] = self.spare[template] or {}
					local row = table.remove(self.spare[template])
					local new = not row
					row = row or make[template](self)
					row.template, self.rows[i] = template, row
					row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y); row:SetPoint("TOPRIGHT", 0, -y); row:Show()
					y = y + row:GetHeight()
					for _, fn in ipairs(self.taken) do fn(row, item, new) end
					init(row, item)
					for _, fn in ipairs(self.told) do fn(row, item) end
				end, item)
			end
		end
		return f
	end
	env.ScrollUtil.AddAcquiredFrameCallback = function(box, fn, owner) assert(owner); box.taken[#box.taken + 1] = function(row, data, new) fn(owner, row, data, new) end end
	rawset(theirs, "CreateScrollBoxListLinearView", function() return { SetElementFactory = function(self, fn) self.factory = fn end } end)
	rawset(theirs, "ScrollUtil", { InitScrollBoxListWithScrollBar = function(list, _, view) list.factory = view.factory end,
		AddManagedScrollBarVisibilityBehavior = function(list, bar, with) for _, a in ipairs(with) do list:SetPoint(a[1], a[2], a[3]) end; b.bar = bar end })

	-- ------------------------------------------------------------- making frames
	-- The function of the game, so that a hook on it sees Callboard's frames, with everything of the template in them.
	local plain, inside = env.CreateFrame, false
	env.CreateFrame = function(kind, name, parent, template)
		if not inside then return plain(kind, name, parent, template) end
		inside = false
		local f = template and assert(make[template], "no stand-in for " .. template)(parent) or plain(kind, name, parent)
		-- The name comes last: what a template brings is made without telling anyone.
		if name then env[name], f.frameName = f, name end
		f.SetHighlightTexture = f.SetHighlightTexture or nothing
		local create = f.CreateFontString
		function f:CreateFontString(a, layer, font) local made = create(self, a, layer, font); return font and text(made, font) or made end
		return f
	end
	rawset(theirs, "CreateFrame", function(...)
		inside = true
		return env.CreateFrame(...)
	end)

	-- ------------------------------------------------------------- the toasts
	rawset(theirs, "AlertFrame_OnClick", nothing)
	local column = env.AlertFrame
	function column:AddQueuedAlertFrameSubSystem(template, setUp)
		assert(template == "CallboardAlertTemplate")
		local active = {}
		local system = { alertFramePool = { EnumerateActive = function() return pairs(active) end }, GetAlertContainer = function() return column end }
		self.alertFrameSubSystems[#self.alertFrameSubSystems + 1] = system
		function system:AddAlert(data)
			local f = plain("Button", nil, env.UIParent)
			f:SetSize(312, 89)
			f.queue = system
			f.Icon = parts.atlas(f, "icon", "BACKGROUND", 64, 64)
			f.Icon:ClearAllPoints(); f.Icon:SetPoint("LEFT", 18, 0)
			f.Icon.SetMask = nothing
			f.paper = parts.atlas(f, "recipetoast-bg", "BACKGROUND", 311, 78)
			f.Title, f.Name = text(parts.words(f, ""), "GameFontNormal"), text(parts.words(f, ""), "GameFontHighlightSmall")
			f.Title:ClearAllPoints(); f.Title:SetPoint("TOPLEFT", 98, -15); f.Title:SetPoint("TOPRIGHT", -24, -15)
			f.Name:ClearAllPoints(); f.Name:SetPoint("TOPLEFT", 98, -33); f.Name:SetPoint("BOTTOMRIGHT", -24, 15)
			f:Hide()
			if setUp(f, data) == false then return end
			active[f] = true
			env.AlertFrame_ShowNewAlert(f)
			b.toast = f
			return f
		end
		b.toasts = system
		return system
	end

	-- ------------------------------------------------------------- what Callboard knows
	local ns = {}
	b.ns = ns
	local function call(name) return function(...) b.calls[#b.calls + 1] = { name, ... } end end
	local function fill()
		ns.Listings = { State = function() return s.search end, Age = function() return s.age end, CanSearch = function() return s.canSearch end, WasRefused = function() return false end, Members = function() return {} end,
			ClassesByRole = function(entry) return entry.who or { tank = {}, healer = {}, dps = {} }, entry.ranged or 0 end }
		ns.Board = { RANGED = { MAGE = true, HUNTER = true, WARLOCK = true }, Expire = nothing, Build = function() return s.result end, ActiveFilters = function() return s.filters end, Counts = function() return {} end,
			Reasons = function(entry) return entry.reasons end, RowID = function(entry) return entry.rank.tie end, ShownAs = function(entry) return entry end, Matches = function() return true end }
		ns.Context = { Build = function() return { category = 2, picks = s.picks, roles = s.roles or { healer = true }, leading = s.leading, needs = s.needs, level = 38 } end, IsStale = function() return s.stale end, HasAllLanguages = function() return true end,
			OtherLanguages = function() return {} end, AllPicks = function() return s.picks end, Picks = function() return s.picks end, Search = call("Search"), ToggleRole = call("ToggleRole"), ClearFilters = call("ClearFilters") }
		ns.Activities = { HasCategory = function() return not s.noCategory end, WhyEmpty = nothing, Request = nothing, Categories = function() return {} end, InCategory = function() return {} end, FitsLevel = function() return true end,
			Info = function(id) return { name = id, minLevel = 0, maxLevel = 0, maxMembers = 5 } end }
		ns.Contacts = { Action = function(entry) local a = s.actions[entry.name]; return { text = a or (entry.kind == "player" and ns.L.INVITE or ns.L.ASK), enabled = not a } end, PostWait = function() return 0 end, CanPost = function() return true end,
			WhispersToo = nothing, Ask = call("Ask"), Invite = call("Invite"), Post = nothing }
		ns.People = { Known = nothing, InGroup = nothing }
		ns.Messages = { Message = function() return "Hi" end, Advert = function() return "LF1M healer for Scarlet Monastery - Cathedral" end }
		ns.Access, ns.RowMenu, ns.OpenSettings = { Lock = nothing }, { Open = call("menu"), Hide = call("hide") }, nothing
	end
	for _, file in ipairs(FILES) do
		if file then
			local chunk = assert(loadfile(FOLDER .. file .. ".lua"))
			setfenv(chunk, theirs)
			chunk("Callboard", ns)
		else
			fill()
		end
	end
	ns.SetCharacter("category", 2)

	function b.refresh()
		ns.Window.QueueRefresh(true)
		client:update(0.1)
	end
	function b.open(id)
		ns.Window.Open(id, "groups")
		client:update(0.1)
		local w = env.CallboardFrame
		w.Category.Text:SetText("Dungeons")
		return w
	end
	function b.prompt()
		ns.Prompt.Show(ns.L.POST_IN:format("LookingForGroup"), ns.Messages.Advert(), ns.L.POST, nothing, function(words) return ns.L.POST_NOTE:format("LookingForGroup"), words ~= "" end, 32)
		client:update(0.1)
		return env.CallboardPrompt
	end
	-- The row that shows this entry, by its place in the lists of B.entries().
	function b.row(id) for i, item in ipairs(env.CallboardFrame.List.data) do if item.id == id then return env.CallboardFrame.List.rows[i], item end end end
	function b.grip() for _, f in ipairs(env.CallboardFrame.children) do if f.resizeStoppedCallback then return f end end end
	return b
end

return B
