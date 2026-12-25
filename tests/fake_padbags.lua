-- The game's one large bag window as it is with a controller, built like Blizzard_UIPanels_Game/Mainline/ContainerFrame, Blizzard_MainMenuBarBagButtons
-- and Blizzard_GamepadSmartNavigation in build 71619. Not part of Fake.new: a test calls require("fake_padbags")(client, options) after fake_inventory, whose data it shows, and before the addon.
-- options.protected = true: the window and its buttons are protected, so an addon may not move them in a fight. Not known of the game, so both have to work.
-- options.lacks = name: that method of the window (or of a bag button, or that global function) is not there for an addon, as after an update of the game.
-- options.mouse = true: the session begins with the mouse. client:padSwitch(true or false) turns the controller's interface on or off during the session.
-- client.restricted = true: the game still refuses calls to its navigation although the fight is over. client:padFrames counts frames an addon made on item buttons.
-- options.prompts: the hints below the window, for other languages.
-- options.extended = true: the backpack shows four slots more that open with an authenticator (CF:120-135).
-- options.late = true: the game fills the buttons a frame later, as it does while items are still on their way.
-- client:padBags(true or false) opens and closes. client:padCollapse(bag) is X on a bag button. client:padWalk("down", ...) presses the d-pad and returns the chosen button,
-- client:padChoose(button), client:padUse() is X on an item and leaves { bag, slot } in client.padUsed, client:padStep(1 or -1) is RB or LB. client:padFight(on) begins or ends a fight.
-- client:padSlot(bag, slot) is its button. client.refused lists what the game refused an addon ("Interface action failed"), client.padWritten the fields an addon wrote.
--
-- Three rules of the game are kept strictly. The navigation takes no call of an addon in a fight, also not from the game's own hook on CreateFrame.
-- No addon may choose a button or use an item. No addon may write a field into the window, its bar or its buttons.
-- Buttons come late, from a pool, and the pool hands them out for other slots than before.
return function(client, options)
	options = options or {}
	local env, getinfo = client.env, debug.getinfo
	local C, window, nav = env.C_Container, env.ContainerFrameCombinedBags, env.SmartNavigation
	local WHITE, SIZE, STEP, ACROSS, ROOM = { 1, 1, 1 }, 37, 42, 10, 7
	local ORDER = { 5, 4, 3, 2, 1, 0, -1 }
	-- What the stand-in keeps about the place of a widget. Written so often that nobody is asked who it was.
	local PLACE = { l = true, b = true, r = true, t = true, version = true, measuring = true }
	client.refused, client.padWritten = {}, {}
	env.C_RestrictedActions = env.C_RestrictedActions or {}
	env.C_RestrictedActions.IsAddOnRestrictionActive = function() return (client.combat or client.restricted) and true or false end
	client.mouse, client.padFrames = options.mouse or false, 0
	local function pad() return not client.mouse end
	env.InputUtil.IsGamepadUIEnabled = pad
	env.Enum.AddOnRestrictionType = env.Enum.AddOnRestrictionType or { Combat = 0 }

	-- The game no longer trusts a call once a function of an addon lies below it.
	local function tainted()
		local level = 3
		while true do
			local info = getinfo(level, "S")
			if not info then return false end
			if info.what ~= "C" and not info.source:find("tests[/\\]") then return true end
			level = level + 1
		end
	end
	-- SecureHelper.lua:26-28, 162-191. never: not even out of a fight (EnsureIsSecure).
	local function wrap(name, fn, never)
		return function(...)
			if (never or client.combat or client.restricted) and tainted() then
				client.refused[#client.refused + 1] = name
				return
			end
			return fn(...)
		end
	end
	-- A guarded widget is empty, so every write is noticed, also over a field that is there.
	-- A value the game wrote while a function of an addon lay below it is not trusted either. client.padStained lists those of a widget.
	local stains = {}
	client.padStained = function(w)
		local list = {}
		for key in pairs(stains[w] or {}) do list[#list + 1] = key end
		table.sort(list)
		return table.concat(list, " ")
	end
	-- What a press reads (CF:1503-1622, 1824-1847) and what the layout of the game reads.
	local READ = { hasItem = true, bagID = true, slotID = true, bag = true, extended = true, isCollapsed = true, Items = true }
	local function guard(w)
		local store = {}
		stains[w] = {}
		for key, value in pairs(w) do store[key] = value end
		for key in pairs(store) do w[key] = nil end
		return setmetatable(w, { __index = store, __newindex = function(_, key, value)
			if not PLACE[key] and not getinfo(2, "S").source:find("tests[/\\]") then client.padWritten[#client.padWritten + 1] = tostring(key) end
			if READ[key] then stains[w][key] = tainted() or nil end
			store[key] = value
		end })
	end

	-- Only the game may move what is protected in a fight. The rest of the stand-in refuses by the same mark, so it is lifted for the game.
	local function shield(w)
		if not options.protected then return end
		w.protected = true
		w.IsProtected = function() return true end
		for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "Show", "Hide", "SetShown", "SetParent" }) do
			local real = w[name]
			w[name] = function(self, ...)
				if client.combat and tainted() then error("blocked in combat: " .. name, 2) end
				local was = self.protected
				self.protected = false
				real(self, ...)
				self.protected = was
			end
		end
	end

	-- -----------------------------------------------------------------------
	-- Parts
	-- -----------------------------------------------------------------------

	local function atlas(frame, name, layer, sub)
		local t = frame:CreateTexture(nil, layer or "ARTWORK", nil, sub)
		t:SetAtlas(name)
		t:SetAllPoints(frame)
		return t
	end
	local function words(frame, size, layer)
		local t = frame:CreateFontString(nil, layer or "ARTWORK", "NumberFontNormal")
		t.fontSize = size
		t:SetText("")
		t:SetTextColor(unpack(WHITE))
		return t
	end
	local function itemButton(parent)
		local b = env.CreateFrame("Button", nil, parent)
		b:SetSize(SIZE, SIZE)
		for state, name in pairs({ Normal = "ItemSlotFrame_Default", Pushed = "ItemSlotFrame_Pressed", Disabled = "ItemSlotFrame_Disabled", Highlight = "ItemSlotFrame_Hover" }) do
			local t = atlas(b, name, state == "Highlight" and "HIGHLIGHT" or "ARTWORK")
			t:SetShown(state == "Normal" or state == "Highlight")
			b["Get" .. state .. "Texture"] = function() return t end
			b["Set" .. state .. "Texture"] = function(_, path) t:SetTexture(path) end
			b["Set" .. state .. "Atlas"] = function(_, wanted) t:SetAtlas(wanted) end
		end
		b.icon, b.Count = atlas(b, "bags-item-slot64", "BORDER"), words(b, 14)
		b.Count:SetPoint("BOTTOMRIGHT", -5, 2)
		b.IconBorder, b.ItemContextOverlay = atlas(b, "WhiteIconFrame", "OVERLAY"), atlas(b, "Overlay", "OVERLAY", 4)
		b.IconBorder:Hide(); b.ItemContextOverlay:Hide()
		function b:SetHighlightLocked(on) self.locked = on end
		function b:IsRectValid() return next(self.points) ~= nil end
		return b
	end
	local function match(b, ok)
		b.ItemContextOverlay:SetColorTexture(0, 0, 0); b.ItemContextOverlay:SetAlpha(0.8); b.ItemContextOverlay:SetAllPoints(b)
		b.ItemContextOverlay:SetShown(not ok)
	end

	-- ContainerFrameItemButtonTemplate with what its OnLoad does for a controller (CF:1664-1677).
	local function newItem()
		local b = itemButton(window)
		b:SetFrameLevel(10)
		b:Hide()
		b.Highlight, b.EmptyBagIcon = atlas(b, "ItemSlotState_Focused", "HIGHLIGHT"), atlas(b, "Icon2", "BORDER")
		for key, name in pairs({ IconQuestTexture = "QuestBorder", flash = "bags-glow-flash", NewItemTexture = "bags-glow-green", BattlepayItemTexture = "store", BagIndicator = "ItemSlotState_Focused", UpgradeIcon = "bags-greenarrow", JunkIcon = "bags-junkcoin", ExtendedSlot = "Quickslot" }) do
			b[key] = atlas(b, name, "OVERLAY", 2)
			b[key]:SetShown(key == "flash")
		end
		b.flash:SetAlpha(0)
		b.Cooldown = env.CreateFrame("Cooldown", nil, b)
		b.Cooldown:SetAllPoints(b)
		function b:HasItem() return self.hasItem end
		function b:GetBagID() return self.bagID end
		function b:GetID() return self.slotID end
		function b:IsExtended() return self.extended end
		guard(b)
		shield(b)
		return b
	end

	for _, key in ipairs({ "open", "kept", "UpdateItemSlots", "UpdateItems", "UpdateSearchBox" }) do window[key] = nil end
	window.Items = {}
	window:SetSize(430, 200)
	window.PortraitButton.smartNavigationIgnoreGrid = true
	function window.PortraitButton:SetHighlightLocked(on) self.locked = on end
	function window.PortraitButton:IsRectValid() return true end
	window.CloseButton:Hide()
	env.BagItemAutoSortButton:Hide()
	local box = env.BagItemSearchBox
	box.smartNavigationIgnored = true
	for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do window.MoneyFrame[key].smartNavigationIgnored = true end

	local count = env.CreateFrame("Frame", nil, window)
	count:SetSize(100, 100); count:SetFrameStrata("HIGH")
	count:SetPoint("BOTTOM", window.PortraitContainer.portrait, "BOTTOM")
	count.Count = words(count, 12, "OVERLAY")
	count.Count:SetPoint("BOTTOM", 0, 5)
	window.CountContainer = count
	-- InputIconTextureFrameTemplate, shown by the footer as long as the window has the controller.
	local sign = env.CreateFrame("Frame", nil, window)
	sign:SetSize(18, 18); sign:SetPoint("RIGHT", box, "LEFT", -7, 0)
	sign.mappedButtonKey = "PADBACK"
	sign.NormalTexture = atlas(sign, "gamepad-xbox1-view-normal")
	sign:Hide()
	window.SearchBoxIcon = sign

	-- -----------------------------------------------------------------------
	-- The row of bag buttons (Camelot/MainMenuBarBagButtons.xml:99-142 and .lua, Shared/MainMenuBarBagButtons.lua:195-300)
	-- -----------------------------------------------------------------------

	local bar = env.CreateFrame("Frame", "GamepadBagBar", window)
	bar:SetSize(215, 50)
	bar.BagButtonArray = {}
	local ICONS = { [0] = "Icon1", "Icon2", "Icon3", "Icon4", "Icon5", "Icon6", [-1] = "Icon7" }
	for _, bag in ipairs({ 0, 1, 2, 3, 4, 5, -1 }) do
		local b = itemButton(bar)
		b.bag, b.isBag, b.isCollapsed = bag, 1, bag == -1 or nil
		b.SlotHighlightTexture, b.AnimIcon = atlas(b, "ui-hud-actionbar-iconframe-bags", "OVERLAY"), atlas(b, "Fly", "OVERLAY")
		b.AnimIcon:Hide()
		b.SquareMask = b:CreateMaskTexture()
		b.icon:AddMaskTexture(b.SquareMask)
		if bag == 0 then b.FreeSlots = words(b, 12); b.FreeSlots:Hide() end
		b.BagDropdownButton = env.CreateFrame("Button", nil, b)
		b.BagDropdownButton.smartNavigationIgnored = true
		function b:GetBagID() return self.bag end
		function b:GetID() return self.bag <= 0 and self.bag or self.bag + 30 end
		function b:HasBag() return self.bag <= 0 or (C.GetContainerNumSlots(self.bag) or 0) > 0 end
		local function borders(self)
			local kind = self.isCollapsed and "Collapsed" or "Expanded"
			if self:HasBag() then
				self:GetNormalTexture():SetAtlas("BagSlotFrame_" .. kind .. "_Default"); self:GetPushedTexture():SetAtlas("BagSlotFrame_" .. kind .. "_Pushed")
				self:GetDisabledTexture():SetAtlas("BagSlotFrame_" .. kind .. "_Disabled"); self:GetHighlightTexture():SetAtlas("BagSlotFrame_" .. kind .. "_Hover")
			end
			self.SlotHighlightTexture:SetShown(not self:HasBag())
			self:UpdateItemCount()
		end
		if options.lacks ~= "UpdateBorderAtlases" then b.UpdateBorderAtlases = borders end
		function b:UpdateTextures()
			if self:HasBag() then self.icon:SetTexture(ICONS[self.bag]) else self.icon:SetAtlas("bag-main-slot") end
			self:SetNormalAtlas("ui-hud-actionbar-iconframe-bags"); self:SetPushedAtlas("ui-hud-actionbar-iconframe-bags")
			local light = self:GetHighlightTexture()
			light:SetAllPoints(self); light:SetBlendMode("ADD"); light:SetAlpha(0.4); light:SetAtlas("ui-hud-actionbar-iconframe-bags")
			self.SlotHighlightTexture:SetAtlas("ui-hud-actionbar-iconframe-bags")
			local dress = self.UpdateBorderAtlases
			if dress then dress(self) else borders(self) end
		end
		function b:UpdateItemCount()
			if self.bag == -1 or not self:HasBag() then return end
			self.Count:SetText(("(%s)"):format((C.GetContainerNumFreeSlots(self.bag))))
			self.Count:Show()
		end
		bar.BagButtonArray[#bar.BagButtonArray + 1] = b
		b:SetScript("OnShow", b.UpdateItemCount)
		b:RegisterEvent("BAG_UPDATE_DELAYED")
		b:SetScript("OnEvent", function(self) self:UpdateTextures() end)
		b:UpdateTextures()
	end
	-- Shared/MainMenuBarBagButtons.lua:291-299: with the mouse there is none, and the buttons stay where they were.
	function bar:GetBagButton(bag)
		if client.mouse then return nil end
		if bag == -1 then return env.GetCVarBool("showKeyring") and self.BagButtonArray[7] or nil end
		return self.BagButtonArray[bag + 1]
	end
	window.GamepadBagBar = bar

	-- GetKeyRingSize (Camelot/MainMenuBarBagButtons.lua:64-92): the last key, then up to a full row of four.
	local function sizeOf(bag)
		if bag ~= -1 then return C.GetContainerNumSlots(bag) end
		if not env.GetCVarBool("showKeyring") then return 0 end
		local all, most, keys = C.GetContainerNumSlots(-1), 0, 0
		for i = 1, all do if C.GetContainerItemInfo(-1, i) then most, keys = i, keys + 1 end end
		if most % 4 ~= 0 or keys >= most then most = most + 4 - most % 4 end
		return math.min(most, all)
	end

	-- -----------------------------------------------------------------------
	-- The navigation (Blizzard_GamepadSmartNavigation)
	-- -----------------------------------------------------------------------

	local panel, current -- of the window, as long as it is shown
	local WAYS = { up = { 0, 1 }, down = { 0, -1 }, left = { -1, 0 }, right = { 1, 0 } }
	local function ignored(b)
		while b do if b.smartNavigationIgnored then return true end; b = b:GetParent() end
	end
	local function valid(b)
		if ignored(b) or not b:IsVisible() or not next(b.points) then return false end
		return true, b:GetCenter()
	end
	-- Utility.lua:279-336
	local function find(frame, list)
		for _, child in ipairs({ frame:GetChildren() }) do
			if child.kind == "Button" or child.kind == "EditBox" or child:GetScript("OnMouseUp") or child:GetScript("OnMouseDown") then list[#list + 1] = child end
			find(child, list)
		end
		return list
	end
	local function updateGrid()
		panel.grid = nil
		if not panel.useGrid then return end
		local list, last = {}, nil
		panel.grid = {}
		for _, b in ipairs(panel.buttons) do if valid(b) and not b.smartNavigationIgnoreGrid then list[#list + 1] = b end end
		table.sort(list, function(a, b)
			local _, ax, ay = valid(a)
			local _, bx, by = valid(b)
			if ax == bx then return ay > by end
			return ax < bx
		end)
		for _, b in ipairs(list) do
			local _, x = valid(b)
			if x ~= last then panel.grid[#panel.grid + 1] = {} end
			table.insert(panel.grid[#panel.grid], b)
			last = x
		end
	end
	nav.RefreshButtonGroups = wrap("RefreshButtonGroups", function(_, frame)
		if not panel or panel.frame ~= frame then return end
		client.padRefreshed = (client.padRefreshed or 0) + 1
		panel.buttons = find(frame, {})
		updateGrid()
	end)
	nav.SetUseGridNavigation = wrap("SetUseGridNavigation", function(_, frame, on)
		if panel and panel.frame == frame then panel.useGrid = on; updateGrid() end
	end)
	function nav:GetCurrentButton() return current end
	nav.SelectButton = wrap("SelectButton", function(_, b)
		if current == b then return end
		if current then
			current:SetHighlightLocked(false)
			if current.scripts.OnLeave then current.scripts.OnLeave(current) end
		end
		current = b
		nav:SetShown(b ~= nil)
		if b then
			b:SetHighlightLocked(true)
			if b.scripts.OnEnter then b.scripts.OnEnter(b) end
			nav:ClearAllPoints(); nav:SetPoint("RIGHT", b, "LEFT")
		end
	end, true)
	env.SMART_NAV_INPUT_DIRECTION = { UP = { dirKey = "up" }, DOWN = { dirKey = "down" }, LEFT = { dirKey = "left" }, RIGHT = { dirKey = "right" } }
	env.SmartNavigation_AddJumpNavigationOverride = wrap("AddJumpNavigationOverride", function(b, way, to) b["smartNavigationOverride-" .. way.dirKey] = to end)
	env.SmartNavigation_ClearJumpNavigationOverridesInDirection = wrap("ClearJumpNavigationOverridesInDirection", function(b, way) b["smartNavigationOverride-" .. way.dirKey] = nil end)
	-- SmartNavigation.lua:260-264: an addon that makes a frame below the window calls the navigation without knowing.
	local create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local made, at = create(kind, name, parent, template), parent
		if parent and parent.slotID and tainted() then client.padFrames = client.padFrames + 1 end
		while at do
			if panel and panel.frame == at then nav:RefreshButtonGroups(at) break end
			at = at:GetParent()
		end
		return made
	end

	-- SmartNavigation.lua:1250-1330, 1386-1470 and 1472-1580
	local function inDirection(from, x, y, shiftX, shiftY)
		local best, nearest
		local cx, cy = from:GetCenter()
		cx, cy = cx + shiftX, cy + shiftY
		for _, b in ipairs(panel.buttons) do
			local ok, bx, by = valid(b)
			if ok and b ~= from then
				local dx, dy = bx - cx, by - cy
				local far = math.sqrt(dx * dx + dy * dy)
				if far > 0 and math.acos(math.max(-1, math.min(1, (dx * x + dy * y) / far))) <= math.pi / 4 + 1e-6 and (not best or far < best) then best, nearest = far, b end
			end
		end
		return nearest
	end
	local function inGrid(from, x, y)
		local grid, cx, cy = panel.grid, 1, 1
		for i, column in ipairs(grid) do for j, b in ipairs(column) do if b == from then cx, cy = i, j end end end
		local function clamp(value, most) return math.max(1, math.min(most, value)) end
		local nx, ny = cx + x, cy - y
		ny = ny + #grid[clamp(nx, #grid)] - #grid[cx]
		local found = grid[nx] and grid[nx][ny]
		if not found then
			if x == 0 then
				nx, ny = cx, y > 0 and #grid[cx] or 1
			else
				nx = nx < 1 and #grid or nx > #grid and 1 or nx
				ny = clamp(ny + #grid[nx] - #grid[cx], #grid[nx])
			end
			found = grid[nx][ny]
		end
		return found or from
	end
	local function navigate(way)
		local jump, x, y = current["smartNavigationOverride-" .. way], unpack(WAYS[way])
		if jump and valid(jump) then nav:SelectButton(jump) return end
		if panel.useGrid then nav:SelectButton(inGrid(current, x, y)) return end
		local to = inDirection(current, x, y, 0, 0) or inDirection(current, x, y, -x * client.width, -y * client.height)
		if to then nav:SelectButton(to) end
	end

	-- -----------------------------------------------------------------------
	-- The window (CF is ContainerFrame.lua)
	-- -----------------------------------------------------------------------

	-- The game calls its own parts by what they are now. What options.lacks names still works, but no addon finds it.
	local lost = {}
	local function run(name) return (window[name] or lost[name])(window) end
	local function anchors() (env.UpdateContainerFrameAnchors or lost.UpdateContainerFrameAnchors)() end
	local pool, active = {}, {}
	-- CF:1046-1078. What went back last comes out first, so a button rarely gets its slot again.
	function window:UpdateItemSlots()
		for _, b in ipairs(active) do b:Hide(); b:ClearAllPoints(); pool[#pool + 1] = b end
		active, self.Items = {}, {}
		for _, bag in ipairs(ORDER) do
			local size = sizeOf(bag)
			for slot = size + (bag == 0 and options.extended and 4 or 0), 1, -1 do
				local b = table.remove(pool) or newItem()
				active[#active + 1], self.Items[#self.Items + 1] = b, b
				b.bagID, b.slotID, b.extended = bag, slot, slot > size
				b:Show()
			end
		end
	end
	local function shownSlots()
		local shown = 0
		for _, bag in ipairs(ORDER) do
			local b = bar:GetBagButton(bag)
			if client.mouse or b and not b.isCollapsed then shown = shown + sizeOf(bag) end
		end
		return shown
	end
	-- CF:1080-1105 with SortItems, CF:1002-1015
	function window:UpdateItemLayout()
		local list = {}
		for _, b in ipairs(self.Items) do
			local of = bar:GetBagButton(b.bagID)
			if not (of and of.isCollapsed) then list[#list + 1] = b end
		end
		for _, bag in ipairs(ORDER) do list[#list + 1] = bar:GetBagButton(bag) end
		local function rank(b) return b:GetBagID() == -1 and 6 or b:GetBagID() end
		table.sort(list, function(a, b)
			if (a.extended or false) ~= (b.extended or false) then return b.extended end
			if rank(a) ~= rank(b) then return rank(a) > rank(b) end
			if a.isBag ~= b.isBag then return b.isBag ~= nil end
			return a:GetID() > b:GetID()
		end)
		for i, b in ipairs(list) do
			b:ClearAllPoints()
			b:SetPoint("BOTTOMRIGHT", self.MoneyFrame, "TOPRIGHT", (i - 1) % ACROSS * -STEP, 4 + math.floor((i - 1) / ACROSS) * STEP)
		end
	end
	-- CF:908-962, 2981-2999, 3009-3011
	function window:UpdateFrameSize()
		local rows = math.ceil((shownSlots() + (pad() and ROOM or 0)) / ACROSS)
		self:SetSize(ACROSS * STEP - 5 + 15, rows * STEP - 5 + (pad() and 63 or 75) + run("CalculateExtraHeight"))
	end
	function window:CalculateExtraHeight()
		local tokens = env.BackpackTokenFrame
		return 16 + 12 + (tokens and tokens:IsShown() and 17 or 0)
	end
	function window:UpdateFilterIcon() end
	function window:UpdateSearchBox()
		box:SetParent(self); box:ClearAllPoints()
		box:SetPoint("TOPLEFT", self, "TOPLEFT", 62, -37)
		box:Show()
		if client.mouse then
			local sort = env.BagItemAutoSortButton
			box:SetWidth(330)
			sort:SetParent(self); sort:ClearAllPoints(); sort:SetPoint("TOPRIGHT", self, "TOPRIGHT", -9, -34); sort:Show()
			return
		end
		box:SetPoint("TOPRIGHT", self, "TOPRIGHT", -12, -37)
		env.BagItemAutoSortButton:ClearAllPoints(); env.BagItemAutoSortButton:Hide()
		nav:RefreshButtonGroups(self)
	end
	function window:UpdateItems()
		for _, b in ipairs(self.Items) do
			local info = C.GetContainerItemInfo(b.bagID, b.slotID)
			local quest = info and C.GetContainerItemQuestInfo(b.bagID, b.slotID)
			local color = info and info.quality and info.quality > 1 and env.ITEM_QUALITY_COLORS[info.quality]
			b.hasItem = info and 1 or nil
			if info then b.icon:SetTexture("Icon" .. info.itemID % 7 + 1) else b.icon:SetAtlas("bags-item-slot-blank") end
			b.icon:SetTexCoord(0, 1, 0, 1); b.icon:SetDesaturated(info and info.isLocked or false)
			b.Count:SetText(info and info.stackCount or ""); b.Count:SetShown(info ~= nil and info.stackCount > 1)
			b.IconBorder:SetShown(color and true or false)
			if color then b.IconBorder:SetTexture("WhiteIconFrame"); b.IconBorder:SetVertexColor(color.r, color.g, color.b) end
			b.IconQuestTexture:SetShown(quest and (quest.isQuestItem or quest.questID ~= nil) or false)
			b.NewItemTexture:SetShown(info ~= nil and env.C_NewItems.IsNewItem(b.bagID, b.slotID))
			b.NewItemTexture:SetAtlas("bags-glow-white")
			b.EmptyBagIcon:SetShown(not info); b.EmptyBagIcon:SetAlpha(0.1)
			match(b, not (info and info.isFiltered))
		end
	end
	function window:Update()
		run("UpdateFilterIcon")
		run("UpdateSearchBox")
		if options.late then env.C_Timer.After(0, function() if self:IsShown() then run("UpdateItems") end end) else run("UpdateItems") end
		if client.mouse then return end
		local free = 0
		for bag = 0, 5 do free = free + (C.GetContainerNumFreeSlots(bag) or 0) end
		self.CountContainer.Count:SetText(("(%s)"):format(free))
		self.footer:Refresh()
	end
	-- CF:1328-1410
	env.UpdateContainerFrameAnchors = function()
		if not window:IsShown() then return end
		local scale = 1
		while scale > 0.75 and client.height / scale - 85 / scale < window:GetHeight() do scale = scale - 0.01 end
		window:SetScale(math.max(scale, 0.75))
		window:ClearAllPoints()
		window:SetPoint("BOTTOMRIGHT", window:GetParent(), "BOTTOMRIGHT", (pad() and -20 or -10) / scale, 85 / scale)
	end
	local function generate()
		run("UpdateItemSlots")
		window:Show()
		run("UpdateCurrencyFrames")
		run("UpdateFrameSize")
		run("UpdateItemLayout")
		window:Update()
		anchors()
	end
	-- FrameControlsManager.lua:71-112 and CF:3592-3603
	local function focus()
		if client.mouse then return end
		panel = { frame = window, buttons = find(window, {}), useGrid = true }
		updateGrid()
		local pack = bar:GetBagButton(0)
		env.SmartNavigation_AddJumpNavigationOverride(pack, env.SMART_NAV_INPUT_DIRECTION.UP, window.PortraitButton)
		env.SmartNavigation_AddJumpNavigationOverride(window.PortraitButton, env.SMART_NAV_INPUT_DIRECTION.DOWN, pack)
		nav:SelectButton(pack)
		window.footer:Show()
		sign:Show()
	end
	-- CF:2857-2874
	window:SetScript("OnShow", function(self)
		run("UpdateFrameSize")
		run("UpdateItemLayout")
		anchors()
		run("UpdateCurrencyFrames")
		focus()
		env.C_Timer.After(0, function()
			if self:IsShown() then
				nav:RefreshButtonGroups(self)
			end
		end)
	end)
	window:SetScript("OnHide", function(self)
		if self:IsShown() then return end
		nav:SelectButton(nil)
		panel = nil
		self.footer:Hide()
		sign:Hide(); box:ClearAllPoints(); box:Hide()
	end)

	-- BagUpdaterFrame: a frame after the event.
	local dirty = false
	local updater = env.CreateFrame("Frame")
	updater:RegisterEvent("BAG_UPDATE"); updater:RegisterEvent("BAG_CONTAINER_UPDATE"); updater:RegisterEvent("INVENTORY_SEARCH_UPDATE"); updater:RegisterEvent("ITEM_LOCK_CHANGED")
	updater:SetScript("OnEvent", function(_, event, bag, slot)
		if not window:IsShown() then return end
		if event == "BAG_UPDATE" and not dirty then
			dirty = true
			env.C_Timer.After(0, function() dirty = false; if window:IsShown() then window:Update() end end)
		elseif event == "BAG_CONTAINER_UPDATE" then
			generate()
		elseif event == "INVENTORY_SEARCH_UPDATE" then
			for _, b in ipairs(window.Items) do local info = C.GetContainerItemInfo(b.bagID, b.slotID); match(b, not (info and info.isFiltered)) end
		elseif event == "ITEM_LOCK_CHANGED" and slot then
			local b = client:padSlot(bag, slot)
			if b then b.icon:SetDesaturated((C.GetContainerItemInfo(bag, slot) or {}).isLocked or false) end
		end
	end)
	C.UseContainerItem = wrap("UseContainerItem", function(bag, slot) client.padUsed = { bag, slot } end, true)

	-- CF:3376-3540. What the button offers changes with it; here it only changes between an item and a bag.
	window.footer = client:hintBar(window, options.prompts or { { "PAD1", "Select" }, { "PAD3", "Use" }, { "PAD4", "More Actions" }, { "PAD2", "Close" } })
	-- CF:3542, with the field of PromptedBindingFooter.lua:266
	window.gamepadFooter = { inputLegend = window.footer.legend }

	-- -----------------------------------------------------------------------
	-- For the tests
	-- -----------------------------------------------------------------------

	function client:padBags(on)
		if on then generate() else window:Hide() end
		return window
	end
	function client:padSlot(bag, slot)
		for _, b in ipairs(window.Items) do if b.bagID == bag and b.slotID == slot then return b end end
	end
	function client:padCollapse(bag)
		local b = bar:GetBagButton(bag)
		b.isCollapsed = not b.isCollapsed
		b:UpdateTextures()
		if window:IsVisible() then generate() end
	end
	function client:padWalk(...)
		for _, way in ipairs({ ... }) do navigate(way) end
		return current
	end
	function client:padChoose(b) nav:SelectButton(b) return current end
	function client:padStep(by)
		local bag = current:GetBagID() + by
		if bag > 5 then bag = env.GetCVarBool("showKeyring") and -1 or 0 elseif bag < (env.GetCVarBool("showKeyring") and -1 or 0) then bag = 5 end
		nav:SelectButton(bar:GetBagButton(bag))
		return current
	end
	function client:padUse() C.UseContainerItem(current:GetBagID(), current:GetID()) return self.padUsed end
	function client:padFight(on)
		if on then self:event("PLAYER_REGEN_DISABLED") end
		self.combat = on
		if not on then self:event("PLAYER_REGEN_ENABLED") end
	end
	-- Everything the d-pad can reach from a button, by asking from each one again.
	function client:padReach(from)
		local seen, open = { [from] = true }, { from }
		while #open > 0 do
			local b = table.remove(open)
			for way in pairs(WAYS) do
				nav:SelectButton(b)
				navigate(way)
				if not seen[current] then seen[current] = true; open[#open + 1] = current end
			end
		end
		nav:SelectButton(from)
		return seen
	end
	-- INPUT_DEVICE_INTERFACE_TRANSITION, CF:3082-3112
	function client:padSwitch(on)
		client.mouse = not on
		window.CloseButton:SetShown(not on)
		window.CountContainer.Count:SetShown(on)
		if window:IsVisible() then
			run("UpdateFrameSize"); run("UpdateItemLayout"); anchors()
		end
		client:event("INPUT_DEVICE_INTERFACE_TRANSITION", on and 1 or 0, on and 0 or 1)
		if not on then panel = nil; window.footer:Hide(); sign:Hide() end
	end
	function client:padGrid() return panel and panel.useGrid end

	-- A window that is shown and comes under a visible parent runs its OnShow, below whoever moved it.
	local adopt = window.SetParent
	client.padShown = {}
	window.SetParent = function(self, parent)
		local before = self:IsVisible()
		adopt(self, parent)
		if self:IsVisible() and not before then self:GetScript("OnShow")(self) end
	end
	window:HookScript("OnShow", function() client.padShown[#client.padShown + 1] = tainted() and "addon" or "game" end)

	-- fake_inventory opens the window by showing it.
	env.ToggleBackpack = function() client:padBags(not window:IsShown()) end
	env.ToggleBag, env.ToggleAllBags = env.ToggleBackpack, env.ToggleBackpack
	if options.lacks then
		for _, holder in ipairs({ window, env }) do
			lost[options.lacks] = holder[options.lacks] or lost[options.lacks]
			holder[options.lacks] = nil
		end
	end
	for _, w in ipairs({ window, bar, unpack(bar.BagButtonArray) }) do guard(w); shield(w) end
	return window
end
