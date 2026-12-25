-- The part of the stand-in client that knows the wheels of the controller and the screen for assigning spells. Only with options.gamepad and options.wheels.
-- options.wheels = { edit = false } leaves out that screen, which costs time to make.
-- client:padSpells(button, spells) opens the wheel of a button, or closes it when it is open. spells = { { icon = "Icon1", active, usable = false, mana = false, cooldown = { start, stop }, count, at = place }, ... }.
-- client:padPetWheel(button, commands) the one with what a pet is told, client:padPetSpells(button, spells) the one with what it can do. Theirs are { icon, active, auto = true or "on", usable }.
-- client:padChoose(place) moves the stick to one of the eight places, clockwise from the top, or nil to let go of it without choosing. client:padAura(place, on) switches a spell on or off while the wheel is open.
-- client:padWheelOf(kind) gives the wheel: "spells", "pet" or "petspells".
-- client:padMenu(open), client:padMenuPage(number or "emotes"), client:padMenuChoose(place) with the places of the game (1 is the east, against the clock), client:padMenuPart(name, field, value) changes
-- one of client.menuParts: off, down, pulse, notice. client:padMenuQueue(on) for a search for a group. client:padMenuSecond() is what runs each second.
-- client:padMenuName(name, label) gives a part another name.
-- client:padEdit("bind", "move" or nil) opens the screen for assigning spells or closes it, client:padEditTrigger(which) and client:padEditPage(page) are the triggers and pages there.
-- client:padEditAction(button, action) puts an action on a button there without telling it, client:padEditFlyout(button, on) gives it the arrow of a wheel, client:padEditPlain() takes the lights of its clusters away, client:padEditLose() a picture of one slot.
-- client:padWheelArt(frame) lists what still shows the game's art below a frame, client:padEditArt() the same for the screen for assigning spells.
-- What the game makes late is late here too: the buttons of a spell wheel come when it opens, those of a pet when its wheel shows.
-- GP is Blizzard_GamepadActionBars, GR is Blizzard_Gamepad/UI/Radials/GamepadRadial. The functions have the game's names and call each other by name as the game does.
return function(Fake, client, env, options)
	local getinfo = debug.getinfo
	local cos, sin, pi, rad, floor = math.cos, math.sin, math.pi, math.rad, math.floor

	-- -----------------------------------------------------------------------
	-- Who is at work, as in fake_gamepad.lua
	-- -----------------------------------------------------------------------

	local entries, addons, building = {}, {}, true
	local function entry(fn) entries[fn] = true; return fn end
	local function isAddon(source)
		if addons[source] == nil then addons[source] = not (source:find("fake[%w_]*%.lua$") or source:find("render[%w_]*%.lua$")) end
		return addons[source]
	end
	local function byGame()
		if building then return true end
		local level = 3
		while true do
			local info = getinfo(level, "Sf")
			if not info then return false end
			if entries[info.func] then return true end
			if info.what ~= "C" and isAddon(info.source) then return false end
			level = level + 1
		end
	end
	local stores = {}
	local function write(w, key, value)
		if isAddon(getinfo(2, "S").source) then error("a field of the game written by an addon: " .. tostring(key), 2) end
		stores[w][key] = value
	end
	local function guard(w)
		local store = {}
		for key, value in pairs(w) do store[key] = value end
		for key in pairs(store) do w[key] = nil end
		stores[w] = store
		return setmetatable(w, { __index = store, __newindex = write })
	end
	local PROTECTED = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetParent", "SetScale", "SetFrameLevel", "SetFrameStrata", "SetID", "Show", "Hide", "SetShown",
		"SetEnabled", "Enable", "Disable", "SetAttribute", "EnableMouse", "RegisterForClicks" }
	local function protect(w)
		local store = stores[w]
		for _, name in ipairs(PROTECTED) do
			local real = store[name]
			if real then
				store[name] = function(self, ...)
					if client.combat and not byGame() then error("blocked in combat: " .. name, 2) end
					local was = store.protected
					store.protected = false
					local ok, err = pcall(real, self, ...)
					store.protected = was
					if not ok then error(err, 0) end
				end
			end
		end
		store.protected = true
	end
	-- No frame of ours may be made on the game's in combat.
	local create = env.CreateFrame
	local function refuse(parent)
		while parent do
			if stores[parent] and client.combat and not byGame() then error("a part made in combat", 3) end
			parent = parent.parent
		end
	end
	-- 1 is a pixel at 1080p. options.pad.scale is that of UIParent. What hangs on nothing has no scale but its own, as a wheel before it first opens.
	local parentScale, alone = options.pad and options.pad.scale or 1, {}
	local function scaleOf(self)
		local ofGame = false
		while self do
			if alone[self] then return self.scale and self.scale / (768 / 1080) or 1 end
			if self == env.UIParent then return ofGame and parentScale or 1 end
			ofGame, self = ofGame or stores[self] ~= nil, self:GetParent()
		end
		return 1
	end
	env.CreateFrame = function(kind, name, parent, template)
		refuse(parent)
		local made = create(kind, name, parent, template)
		made.GetEffectiveScale = scaleOf
		function made:SetIgnoreParentScale(on) alone[self] = on or nil end
		-- The chevron turns, and the pictures want to know how far.
		local texture = made.CreateTexture
		function made:CreateTexture(...)
			local t = texture(self, ...)
			function t:SetRotation(radians) self.turned = radians end
			function t:GetRotation() return self.turned or 0 end
			return t
		end
		return made
	end

	-- -----------------------------------------------------------------------
	-- Parts
	-- -----------------------------------------------------------------------

	-- w -> its name. Only the game's own pictures are in here.
	local arts, always = {}, {}
	local function widget(kind, parent, key, width, height, name)
		local f = create(kind, name, parent)
		f.artName, f.GetEffectiveScale = key, scaleOf
		if width then f:SetSize(width, height) end
		for _, method in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture" }) do
			local real = f[method]
			f[method] = function(self, ...) refuse(self); return real(self, ...) end
		end
		if key then parent[key] = f end
		return guard(f)
	end
	local function picture(parent, key, atlas, layer, sub, hidden)
		local t = parent:CreateTexture(nil, layer, nil, sub)
		local list = {}
		function t:AddMaskTexture(m) list[#list + 1] = m; self.mask = m; self.masks = list end
		function t:RemoveMaskTexture(m)
			for i = #list, 1, -1 do if list[i] == m then table.remove(list, i) end end
			self.mask = list[#list]
		end
		function t:SetRotation(radians) self.turned = radians end
		function t:GetRotation() return self.turned or 0 end
		if atlas then t:SetAtlas(atlas) end
		t.painted = { 1, 1, 1 }
		t:SetShown(not hidden)
		arts[#arts + 1] = { at = t, name = key }
		if key then parent[key] = t end
		return guard(t)
	end
	local function words(parent, key, size)
		local t = parent:CreateFontString(nil, "OVERLAY", "x")
		t.fontSize = size or 12
		parent[key] = guard(t)
		return t
	end
	local function mask(parent, key, atlas, on)
		local m = parent:CreateMaskTexture()
		m:SetAtlas(atlas); m:SetAllPoints(parent)
		parent[key] = guard(m)
		for _, t in ipairs(on) do t:AddMaskTexture(m) end
		return m
	end
	local function pool(make)
		local free, used, p = {}, {}, {}
		function p:Acquire()
			local b = table.remove(free) or make()
			used[#used + 1] = b
			return b
		end
		function p:ReleaseAll()
			for i = #used, 1, -1 do used[i]:Hide(); used[i]:ClearAllPoints(); free[#free + 1] = used[i] end
			used = {}
		end
		return p
	end

	-- -----------------------------------------------------------------------
	-- A button of a wheel (GP/FlyoutRadial.lua:1-231 and .xml, ActionButtonTemplate.xml)
	-- -----------------------------------------------------------------------

	local STYLE = {}
	for name, kind in pairs({ Circle = "circular", Square = "square" }) do
		local slot = "gamepad-flyout-" .. kind .. "-slot-"
		STYLE[name] = { backgroundAtlas = "gamepad-flyout-" .. kind .. "-base", backdropAtlas = slot .. "backdrop", cooldownSwipeTexture = kind == "circular" and "Interface\\CharacterFrame\\TempPortraitAlphaMask" or nil,
			disabledAtlas = slot .. "disabled", downAtlas = slot .. "down", downMaskAtlas = slot .. "down-mask", maskAtlas = slot .. "mask", normalAtlas = slot .. "normal", overOverlayAtlas = slot .. "over-border",
			selectedAtlas = slot .. "selected", selectedOverlayAtlas = slot .. "highlight", iconSize = 36, pushedIconOffset = -2, offsetRadius = 60,
			cardinalArrowOffset = kind == "circular" and 38 or 40, diagonalArrowOffset = kind == "circular" and 38 or 36 }
	end

	local Button = {}
	function Button:UpdateButtonArt()
		if not self.style then return end
		local style = self.style
		for _, one in ipairs({ { self.icon, nil, "BORDER" }, { self.CheckedTexture, style.selectedAtlas, "BACKGROUND" }, { self.CheckedOverlayTexture, style.selectedOverlayAtlas },
			{ self.DisabledTexture, style.disabledAtlas, "BACKGROUND" }, { self.IconMask, style.maskAtlas }, { self.HighlightTexture, style.overOverlayAtlas, "ARTWORK" },
			{ self.NormalTexture, style.normalAtlas, "BACKGROUND" }, { self.PushedTexture, style.downAtlas, "BACKGROUND" },
			{ self.AutoCastOverlay.Corners, "gamepad-actionbar-slot-petautocastcorners" }, { self.AutoCastOverlay.Mask, "gamepad-actionbar-slot-petautocast-mask" } }) do
			one[1]:ClearAllPoints()
			one[1]:SetPoint("CENTER")
			-- true: with the size of the atlas, which is not in the code.
			if one[2] then one[1]:SetAtlas(one[2], true); one[1]:SetSize(36, 36) end
			if one[3] then one[1]:SetDrawLayer(one[3]) end
		end
		if style.cooldownSwipeTexture then stores[self.cooldown].swipe = style.cooldownSwipeTexture end
		self.icon:SetSize(style.iconSize, style.iconSize)
		self.AutoCastOverlay:SetAllPoints()
		self:UpdateState()
		self.SlotArt:Hide()
		self.SlotBackground:Hide()
	end
	function Button:UpdateMouseState()
		if self.isMouseOver and self.isMouseDown then
			self.HighlightTexture:Hide()
			self.IconMask:SetAtlas(self.style.downMaskAtlas, true)
			self.icon:SetPoint("CENTER", 0, self.style.pushedIconOffset)
		else
			self.HighlightTexture:SetShown(self.isSelected or self.isMouseOver or false)
			self.IconMask:SetAtlas(self.style.maskAtlas, true)
			self.icon:SetPoint("CENTER")
		end
	end
	function Button:UpdateState()
		local active = self.spell and self.spell.active or false
		self:SetChecked(active)
		self.CheckedOverlayTexture:SetShown(active)
		if self.pet then
			self.AutoCastOverlay:SetShown(self.spell.auto ~= nil)
			self.AutoCastOverlay.Shine:SetShown(self.spell.auto == "on")
		end
	end
	-- SpellFlyout.lua, ActionButton.lua:721-734 and PetActionFlyoutButton.lua:118.
	function Button:UpdateUsable()
		if self.spell.usable ~= false then self.icon:SetVertexColor(1, 1, 1)
		elseif self.spell.mana == false and not self.pet then self.icon:SetVertexColor(0.5, 0.5, 1)
		else self.icon:SetVertexColor(0.4, 0.4, 0.4) end
	end
	function Button:UpdateCooldown() self.cooldown:SetCooldownFromDurationObject({ of = self.spell.cooldown }) end
	function Button:UpdateCount() self.Count:SetText(self.spell.count and tostring(self.spell.count) or "") end

	local function newButton(wheel, pet)
		local b = widget("CheckButton", wheel, nil, 32, 32)
		picture(b, "icon", nil, "BACKGROUND")
		picture(b, "SlotBackground", "UI-HUD-ActionBar-IconFrame-Background", "BACKGROUND")
		picture(b, "SlotArt", "ui-hud-actionbar-iconframe-slot", "BACKGROUND")
		picture(b, "Flash", "UI-HUD-ActionBar-IconFrame-Flash", "ARTWORK", 1, true)
		picture(b, "Border", "UI-HUD-ActionBar-IconFrame-Border", "OVERLAY", 0, true)
		picture(b, "NewActionTexture", "UI-HUD-ActionBar-IconFrame-Mouseover", "OVERLAY", 1, true)
		picture(b, "SpellHighlightTexture", "UI-HUD-ActionBar-IconFrame-Mouseover", "OVERLAY", 1, true)
		picture(b, "LevelLinkLockIcon", "QuestSharing-Padlock", "OVERLAY", 1, true)
		picture(b, "Arrow", "UI-HUD-ActionBar-Flyout", "ARTWORK", 0, true)
		picture(b, "DisabledTexture", nil, "ARTWORK", 0, true)
		picture(b, "CheckedOverlayTexture", nil, "OVERLAY", 0, true)
		for _, key in ipairs({ "icon", "SlotBackground", "SlotArt", "Flash", "Border", "NewActionTexture", "SpellHighlightTexture" }) do b[key]:SetAllPoints(b) end
		mask(b, "IconMask", "UI-HUD-ActionBar-IconFrame-Mask", pet and { b.icon, b.Flash } or { b.icon })
		for _, kind in ipairs({ "Normal", "Pushed", "Highlight", "Checked" }) do
			local t = picture(b, kind .. "Texture", nil, "ARTWORK", 0, kind == "Checked" or kind == "Highlight" or kind == "Pushed")
			b[kind] = t
			b["Get" .. kind .. "Texture"] = function() return t end
			t:SetAllPoints(b)
		end
		always[b.Pushed] = true
		words(b, "Name", 10); words(b, "HotKey"); words(b, "Count")
		b.Count:SetPoint("BOTTOMRIGHT", -5, 5)
		for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do
			local c = widget("Cooldown", b, key)
			c:SetFrameLevel(b:GetFrameLevel())
			c:SetAllPoints(b.icon)
			guard(c.numbers)
		end
		local function layer(parent, key)
			local f = widget("Frame", parent, key)
			f:SetAllPoints(parent)
			return f
		end
		local auto = layer(b, "AutoCastOverlay")
		picture(auto, "Corners", nil, "OVERLAY", 1); picture(auto, "Shine", "gamepad-actionbar-petautocast-ants", "OVERLAY"):SetAllPoints(b)
		mask(auto, "Mask", "UI-HUD-ActionBar-PetAutoCast-Mask", { auto.Shine })
		auto:Hide()
		local cast, aim, display = layer(b, "SpellCastAnimFrame"), layer(b, "TargetReticleAnimFrame"), layer(b, "InterruptDisplay")
		picture(aim, "Base", "UI-HUD-ActionBar-Target", "OVERLAY"); picture(aim, "Highlight", "UI-HUD-ActionBar-Target-Glow", "OVERLAY")
		cast:Hide(); aim:Hide(); display:Hide()
		for method, fn in pairs(Button) do b[method] = fn end
		b.pet = pet
		if pet then
			b.Flash:ClearAllPoints(); b.Flash:SetPoint("CENTER"); b.Flash:SetScale(1.5)
		end
		protect(b)
		b:Hide()
		return b
	end

	-- -----------------------------------------------------------------------
	-- A wheel (GP/FlyoutRadial.lua:233-470)
	-- -----------------------------------------------------------------------

	local function offset(radius, i)
		local angle = pi / 4 * (i - 1)
		return floor(radius * sin(angle) + 0.5), floor(radius * cos(angle) + 0.5)
	end

	local Wheel = {}
	function Wheel:UpdateLayout(flyoutButton)
		self.style = flyoutButton.activeButtonShape == "Square" and STYLE.Square or STYLE.Circle
		for i, backdrop in ipairs(self.SlotBackdrops) do
			backdrop:ClearAllPoints()
			backdrop:SetPoint("CENTER", offset(self.style.offsetRadius, i))
			backdrop:SetAtlas(self.style.backdropAtlas, true)
		end
		for _, button in ipairs(self.buttons) do
			button.style = self.style
			button:UpdateButtonArt()
			button:UpdateMouseState()
		end
		self:SetFrameStrata("DIALOG")
		self:UpdateBackground()
		self:Layout()
		self.SelectionIndicator:SetWidth(math.min(flyoutButton:GetWidth(), self.style.iconSize))
	end
	function Wheel:UpdateBackground() self.Background:SetAtlas(self.style.backgroundAtlas, true) end
	-- With every opening the game goes through all children and pictures of a wheel, right before calls that are not allowed for addons in combat
	-- (Blizzard_Flyout/Flyout.lua:223, Blizzard_SharedXML/LayoutFrame.lua:33). One of ours has no place among them.
	local function walk(wheel)
		for _, list in ipairs({ { wheel:GetChildren() }, { wheel:GetRegions() } }) do
			for _, child in ipairs(list) do
				if not stores[child] and child ~= wheel.flyoutButton then error("a part of an addon on a wheel of the game") end
			end
		end
	end
	function Wheel:Layout()
		walk(self)
		for _, backdrop in ipairs(self.SlotBackdrops) do backdrop:Show() end
		for _, button in ipairs(self.buttons) do
			if button:IsShown() then
				button:ClearAllPoints()
				button:SetPoint("CENTER", offset(self.style.offsetRadius, button.layoutIndex))
				self.SlotBackdrops[button.layoutIndex]:Hide()
			end
		end
	end
	function Wheel:UpdateSelection(place)
		self.SelectionIndicator:Show()
		local out = place % 2 == 1 and self.style.cardinalArrowOffset or self.style.diagonalArrowOffset
		self.SelectionArrow:ClearAllPoints()
		self.SelectionArrow:SetPoint("CENTER", self, "CENTER", offset(out, place))
		self.SelectionArrow.Texture:SetRotation(pi / 2 - pi / 4 * (place - 1))
		local new
		for _, button in ipairs(self.buttons) do if button.layoutIndex == place and button:IsShown() then new = button end end
		self:SetSelection(new)
	end
	function Wheel:SetSelection(button)
		if self.selection == button then return end
		if self.selection then
			self.selection.isSelected = false
			self.selection:UpdateMouseState()
			if not button then self.SelectionArrow:Hide() end
		end
		if button then
			button.isSelected = true
			button:UpdateMouseState()
			self.SelectionArrow:Show()
		end
		self.selection = button
	end
	-- The button that opened the wheel becomes its child, so that it lies above its ground. Here only out of combat, because it belongs to another stand-in.
	function Wheel:AttachToButton(button)
		-- Flyout.lua:213, which FlyoutRadial.lua:200 calls first.
		local strata, level = self:GetFrameStrata(), self:GetFrameLevel()
		self.flyoutButton = button
		self:SetParent(button)
		self:UpdateBackground()
		self:Show()
		walk(self)
		self.prevButtonParent = button:GetParent()
		self:SetParent(env.UIParent)
		self:SetFrameStrata(strata)
		self:SetFrameLevel(level)
		if not client.combat then button:SetParent(self) end
		self:ClearAllPoints()
		self:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
		self.SelectionArrow:Hide()
		self.SelectionIndicator:Hide()
	end
	function Wheel:Close()
		if not self:IsShown() then return end
		self:Hide()
		local button = self.flyoutButton
		self.flyoutButton = nil
		if button:GetParent() == self then button:SetParent(self.prevButtonParent) end
	end

	local function newWheel(name)
		-- Without a parent, as in the XML (GP/SpellFlyoutRadial.xml:12, Camelot/PetClassFlyouts.xml:18 and 72).
		local w = widget("Frame", nil, nil, 200, 200, name)
		w:SetFrameStrata("DIALOG"); w:SetFrameLevel(10)
		picture(w, "Background", nil, "BACKGROUND"):SetPoint("CENTER")
		w.SlotBackdrops = {}
		for i = 1, 8 do w.SlotBackdrops[i] = picture(w, "SlotBackdrop" .. i, nil, "BACKGROUND", 1) end
		picture(w, "SelectionIndicator", "gamepad-flyout-selection-indicator", "BACKGROUND", 2, true):SetPoint("CENTER")
		local arrow = widget("Frame", w, "SelectionArrow", 21, 35)
		picture(arrow, "Texture", "gamepad-largecursor", "OVERLAY"):SetAllPoints(arrow)
		-- An atlas is a part of a larger file.
		arrow.Texture:SetTexCoord(0.25, 0.5, 0.25, 0.5)
		arrow:Hide()
		for method, fn in pairs(Wheel) do w[method] = fn end
		w:SetScript("OnHide", function(self) if self.selection then self:SetSelection(nil) end end)
		protect(w)
		w:Hide()
		return w
	end

	local wheels = { spells = newWheel("GamepadSpellFlyout"), pet = newWheel("GamepadPetActionFlyout"), petspells = newWheel("GamepadPetSpellFlyout") }
	local spells, pet, petspells = wheels.spells, wheels.pet, wheels.petspells
	spells.buttonPool = pool(function() return newButton(spells) end)
	petspells.buttonPool = pool(function() return newButton(petspells, true) end)
	petspells.buttons = {}
	-- Camelot/PetClassFlyouts.xml: these six are there from the start.
	pet.buttons = {}
	for i, place in ipairs({ 1, 2, 3, 5, 6, 7 }) do
		local b = newButton(pet, true)
		b.layoutIndex, b.spell, pet.buttons[i] = place, {}, b
	end
	pet.buttons[1].CheckedTexture:SetAlpha(0.5)
	pet.buttons[1].CheckedOverlayTexture:SetAlpha(0.5)

	local function fill(button, spell)
		button.spell = spell
		button.icon:SetTexture(spell.icon)
		button.icon:Show()
	end
	-- Blizzard_ActionBar/Shared/SpellFlyout.lua:278-385
	function spells:Toggle(flyoutButton, list)
		if self:IsShown() then
			local same = self.flyoutButton == flyoutButton
			self:Close()
			if same then return end
		end
		self.buttons = {}
		self.buttonPool:ReleaseAll()
		for i, spell in ipairs(list) do
			local button = self.buttonPool:Acquire()
			table.insert(self.buttons, button)
			button:Show()
			button.layoutIndex = spell.at or i
			fill(button, spell)
			button:UpdateCooldown()
			button:UpdateState()
			button:UpdateUsable()
			button:UpdateCount()
		end
		self:UpdateLayout(flyoutButton)
		self:AttachToButton(flyoutButton)
	end
	-- Camelot/PetActionFlyout.lua:20-50. What the buttons show of the pet comes when they are shown.
	local function refreshPet(button)
		button:UpdateCooldown()
		button:UpdateState()
		button:UpdateUsable()
	end
	local attach = Wheel.AttachToButton
	function pet:AttachToButton(button)
		self:UpdateButtons()
		self:UpdateLayout(button)
		attach(self, button)
		for _, one in ipairs(self.buttons) do if one:IsShown() then refreshPet(one) end end
	end
	function pet:UpdateButtons()
		for i, button in ipairs(self.buttons) do
			button:Hide()
			if self.list[i] then fill(button, self.list[i]); button:Show() end
		end
	end
	-- Camelot/PetSpellFlyout.lua:13-50
	function petspells:AttachToButton(button)
		self:UpdateLayout(button)
		attach(self, button)
	end
	function petspells:UpdateButtons()
		self.buttonPool:ReleaseAll()
		self.buttons = {}
		for i, spell in ipairs(self.list) do
			local button = self.buttonPool:Acquire()
			button.layoutIndex = spell.at or i
			fill(button, spell)
			button:Show()
			refreshPet(button)
			self.buttons[i] = button
		end
	end
	petspells:SetScript("OnShow", function(self)
		self:UpdateButtons()
		self:UpdateLayout(self.flyoutButton)
	end)

	-- -----------------------------------------------------------------------
	-- The menu wheel (GR.lua and .xml). Not protected.
	-- -----------------------------------------------------------------------

	env.RADIAL_LABEL_TARGET_EMOTES, env.FRAME_LABEL_MAIN_MENU = "Target Emotes", "Main Menu"
	-- What each part does belongs to the game. Here is how it looks: its label, its picture, and what the test makes of it.
	local parts = {}
	for name, label in pairs({ bags = "Bags", professions = "Professions", character = "Character", talents = "Talents", quests = "Map and Quests", chat = "Chat", gamemenu = "Game Menu", spellbook = "Spellbook",
		groupfinder = "Group Finder", legacy = "Legacy", shop = "Shop", communities = "Guild", social = "Social", viewbuffs = "View Buffs", minimapsettings = "Minimap Tracking", collections = "Collections",
		stopwatch = "Clock", calendar = "Calendar" }) do
		local atlas = "gamepad-radial-icon-" .. name
		parts[name] = { label = label, up = atlas, down = atlas .. "-down", disabled = atlas .. "-disabled" }
	end
	parts.pvp = { label = "Toggle PvP", up = "Crosshair_PVP_128", down = "Crosshair_PVP_128", disabled = "Crosshair_UnablePVP_128" }
	client.menuParts = parts
	local PAGES = {
		{ "groupfinder", "legacy", "shop", "communities", "social", "viewbuffs", "minimapsettings", "collections" },
		{ "bags", "professions", "character", "talents", "quests", "chat", "gamemenu", "spellbook" },
		{ "stopwatch", "calendar", nil, nil, "pvp" },
	}
	local EMOTES = { header = env.RADIAL_LABEL_TARGET_EMOTES }
	for i, label in ipairs({ "Dance", "Point", "Wave", "Kneel", "Train", "Chicken", "Angry", "Cheer" }) do EMOTES[i] = "emote" .. i; parts["emote" .. i] = { label = label, file = 3750314 } end

	local radial = widget("Frame", env.UIParent, nil, 400, 590, "GamepadRadial")
	radial:SetFrameStrata("DIALOG")
	radial:SetPoint("CENTER", 312, 0)
	words(radial, "HeaderText", 16):SetPoint("BOTTOM", radial, "TOP", 0, 25)
	local function size(t, width, height) t:SetSize(width, height or width); return t end
	size(picture(radial, "PageIndicatorCenter", "gamepad-radialgamemenu-cursorbg-neutral", "OVERLAY"), 15):SetPoint("TOP", radial.HeaderText, "BOTTOM", 0, -24)
	size(picture(radial, "PageIndicatorLeft", "gamepad-radialgamemenu-cursorbg-neutral", "OVERLAY"), 15):SetPoint("RIGHT", radial.PageIndicatorCenter, "LEFT", -5, 0)
	size(picture(radial, "PageIndicatorRight", "gamepad-radialgamemenu-cursorbg-inactive", "OVERLAY"), 15):SetPoint("LEFT", radial.PageIndicatorCenter, "RIGHT", 5, 0)
	-- The three with the size of their atlas, which is not in the code, are made up.
	size(picture(radial, "Background", "gamepad-radial-menu-wheelbg", "OVERLAY", -3), 420):SetPoint("CENTER", 0, 10)
	size(picture(radial, "SegmentHighlight", "gamepad-radial-menu-selected", "OVERLAY", -2), 120):SetPoint("CENTER", radial.Background)
	size(picture(radial, "PageIndicatorBackground", "gamepad-radial-menu-toptext", "OVERLAY", -2), 200, 70):SetPoint("TOP", radial.HeaderText, "BOTTOM", 0, 4)

	-- A sign of the controller (Blizzard_SharedXML/Shared/InputIcons/InputIconTexture.xml)
	local manager = env.InputDeviceIconSetManager
	local SIGNS = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture", "LoadBar", "HoldIndicatorBG", "LoadBarBG", "LoadBarGlow", "HoldIndicator", "SpinnerTip" }
	local function inputIcon(parent, key, button, width)
		local f = widget("Frame", parent, key, width, width)
		f.mappedButtonKey = button
		for i, part in ipairs(SIGNS) do picture(f, part, "gamepad-" .. part, "ARTWORK", 0, i > 1):SetAllPoints(f) end
		function f:RefreshIconTextures() for i = 1, 5 do self[SIGNS[i]]:SetAtlas("gamepad-" .. manager:GetActiveInputDeviceIconSet() .. "-" .. self.mappedButtonKey .. "-" .. i) end end
		function f:SetPressable() self.NormalTexture:Show() end
		manager:RegisterActiveInputDeviceIconSetUpdatedCallback(f.RefreshIconTextures, f)
		f:RefreshIconTextures()
		return f
	end
	env.GAMEPAD_DPAD, env.GAMEPAD_DPAD_HORIZONTAL = "DIRPAD", "DIRPADHORIZONTAL"
	inputIcon(radial, "PageLeftInputPrompt", "PADLSHOULDER", 26):SetPoint("RIGHT", radial.PageIndicatorLeft, "LEFT", -3, -2)
	inputIcon(radial, "PageRightInputPrompt", "PADRSHOULDER", 26):SetPoint("LEFT", radial.PageIndicatorRight, "RIGHT", 3, -2)

	local context = widget("Frame", radial, "ContextActionSelector")
	context:SetPoint("TOPLEFT", radial, "BOTTOMLEFT"); context:SetPoint("BOTTOMRIGHT", 0, -10)
	size(picture(context, "RadialSelectorBackground", "gamepad-radial-menu-bottomtext", "OVERLAY", -1), 240, 100):SetPoint("CENTER")
	size(picture(context, "ContextIcon", nil, "OVERLAY", 0, true), 38):SetPoint("CENTER", context.RadialSelectorBackground, "TOP")
	for key, at in pairs({ IndicatorTop = { 0, 30 }, IndicatorRight = { 100, 0 }, IndicatorBottom = { 0, -30 }, IndicatorLeft = { -100, 0 } }) do
		local f = widget("Frame", context, key, 20, 20)
		f:SetPoint("CENTER", at[1], at[2])
		size(picture(f, "Highlight", "options_list_active", "OVERLAY", 0, true), 100, 20):SetPoint("CENTER")
		size(words(f, "Label"), 150, 75):SetPoint("CENTER")
	end
	inputIcon(context, "InputIndicator", "DIRPAD", 30):SetPoint("CENTER")
	local QUEUE = { icon = "gamepad-radial-icon-groupfinder", IndicatorBottom = "Queue Options" }
	local DEFAULT = { IndicatorTop = "Target Emotes", IndicatorBottom = "Sit or Stand" }
	function context:SetMenuOptions(wanted)
		wanted = wanted or DEFAULT
		if self.options == wanted then return end
		self.options = wanted
		for _, key in ipairs({ "IndicatorTop", "IndicatorRight", "IndicatorBottom", "IndicatorLeft" }) do
			self[key]:SetShown(wanted[key] ~= nil)
			if wanted[key] then self[key].Label:SetText(wanted[key]) end
		end
		if wanted.icon then self.ContextIcon:SetAtlas(wanted.icon); self.ContextIcon:Show() else self.ContextIcon:Hide() end
	end
	context:SetMenuOptions()

	-- Blizzard_SharedXMLBase/FrameUtil.lua:463-500. Each frame while it runs the game writes an opacity.
	local flashing = {}
	env.UIFrameFlash = function(frame) flashing[frame] = true; frame:SetAlpha(0.3) end
	env.UIFrameFlashStop = function(frame) if flashing[frame] then flashing[frame] = nil; frame:SetAlpha(1) end end

	local LABELS = { { 60, 0 }, { 30, 45 }, { 0, 60 }, { -30, 45 }, { -60, 0 }, { -30, -45 }, { 0, -60 }, { 30, -45 } }
	local Segment, queued = {}, false
	function Segment:GetID() return self.id end
	function Segment:IsEnabled() return self.handler ~= nil and not self.handler.off end
	function Segment:Activate() if self.handler and self.handler == parts.groupfinder and queued then context:SetMenuOptions(QUEUE) end end
	function Segment:Deactivate() if self.handler == parts.groupfinder then context:SetMenuOptions() end end
	function Segment:SetIcon(icon)
		local reach = type(icon) == "string" and 50 or 20
		if type(icon) == "string" then
			self.SegmentIcon:SetAtlas(icon)
			-- The atlas is 128 across here, which the game brings to 57 with a scale.
			self.SegmentIcon:SetScale(57 / 128); self.SegmentIcon:SetSize(128, 128)
		else
			self.SegmentIcon:SetTexture(icon); self.SegmentIcon:SetScale(1); self.SegmentIcon:SetSize(38, 38)
		end
		local angle = rad((self.id - 1) * 45)
		self.SegmentIcon:ClearAllPoints()
		self.SegmentIcon:SetPoint("CENTER", -reach * cos(angle), -reach * sin(angle))
		self.IconLabel:ClearAllPoints()
		self.IconLabel:SetPoint("CENTER", self.SegmentIcon, "CENTER", LABELS[self.id][1], LABELS[self.id][2])
	end
	-- The one of the game menu does the same and never greys its picture (GR.lua:273-317).
	function Segment:UpdateIcon()
		local part, enabled = self.handler, self:IsEnabled()
		self:SetIcon(part.file or part.loading or not enabled and part.disabled or part.down and part.open and part.down or part.up)
		if enabled then self.IconLabel:SetTextColor(1, 0.82, 0) else self.IconLabel:SetTextColor(0.5, 0.5, 0.5) end
		self.SegmentIcon:SetDesaturated(not enabled)
		self.SegmentDisabled:SetShown(not enabled)
	end
	function Segment:SetHandler(part)
		if self.handler then
			self.NotificationOverlay:Hide()
			env.UIFrameFlashStop(self.SegmentIcon)
		end
		self.handler = part
		if not part then self:Hide() return end
		self:UpdateIcon()
		if part.notice then self.NotificationOverlay:Show() end
		if part.pulse then env.UIFrameFlash(self.SegmentIcon, 1, 1, -1, true, 0, 0, "microbutton") end
		self.IconLabel:SetText(part.label)
		self:Show()
	end
	radial.SegmentList = {}
	for i, at in ipairs({ { 150, 0 }, { 112, 112 }, { 0, 150 }, { -112, 112 }, { -150, 0 }, { -112, -112 }, { 0, -150 }, { 112, -112 } }) do
		local s = widget("Frame", radial, "Segment" .. i, 60, 60)
		s.id, s.radial, radial.SegmentList[i] = i, radial, s
		s:SetPoint("CENTER", radial.Background, "CENTER", at[1], at[2])
		size(words(s, "TextContainerLabel"), 90, 40):Hide()
		size(words(s, "IconLabel"), 80, 40):SetPoint("CENTER", 0, -35)
		size(picture(s, "SegmentIcon", "gamepad-radialgamemenu-icon-main-bags", "OVERLAY"), 45):SetPoint("CENTER")
		size(picture(s, "NotificationOverlay", "UI-HUD-MicroMenu-Communities-Icon-Notification", "OVERLAY", 1, true), 21):SetPoint("BOTTOM", s.SegmentIcon, "CENTER", 0, 25)
		size(picture(s, "SegmentDisabled", "gamepad-radial-menu-disabled", "OVERLAY", -1), 120):SetPoint("CENTER", radial.Background, "CENTER", at[1], at[2])
		for method, fn in pairs(Segment) do s[method] = fn end
	end
	function radial:SetPagingIconVisibility(on)
		for _, key in ipairs({ "PageIndicatorLeft", "PageIndicatorCenter", "PageIndicatorRight", "PageLeftInputPrompt", "PageRightInputPrompt", "PageIndicatorBackground" }) do self[key]:SetShown(on) end
	end
	function radial:ActivateRadial(page)
		self.currentMainMenuPageIndex = type(page) == "number" and page or nil
		if self.currentMainMenuPageIndex then
			for i, indicator in ipairs(self.pageIndicators) do indicator:SetAtlas("gamepad-radialgamemenu-cursorbg-" .. (i == page and "neutral" or "inactive")) end
		end
		self:SetPagingIconVisibility(self.currentMainMenuPageIndex ~= nil)
		page = type(page) == "number" and PAGES[page] or page
		self.HeaderText:SetText(page.header or env.FRAME_LABEL_MAIN_MENU)
		self.currentPage = page
		for i, segment in ipairs(self.SegmentList) do segment:SetHandler(parts[page[i]]); segment:Deactivate() end
		if self:IsSelecting() then self:BeginSelection(self.currentIndex) end
	end
	function radial:IsSelecting() return self.currentIndex ~= 0 end
	function radial:BeginSelection(i)
		local segment = self.SegmentList[i]
		if not self:IsSelecting() then self.SegmentHighlight:Show() end
		if self.currentIndex ~= i then
			if self.currentIndex ~= 0 then self.SegmentList[self.currentIndex]:Deactivate() end
			self.currentIndex = i
			local _, on, _, x, y = segment:GetPoint()
			self.SegmentHighlight:ClearAllPoints()
			self.SegmentHighlight:SetPoint("CENTER", on, "CENTER", x, y)
			self.SegmentHighlight:SetDesaturated(not segment:IsEnabled())
			self.SegmentHighlight:Show()
		end
		segment:Activate()
	end
	function radial:EndSelection()
		if not self:IsSelecting() then return end
		self.SegmentList[self.currentIndex]:Deactivate()
		self.currentIndex = 0
		self.SegmentHighlight:Hide()
	end
	radial:SetScript("OnShow", function(self)
		self.currentIndex = 0
		-- Only from here on.
		self.pageIndicators = { self.PageIndicatorLeft, self.PageIndicatorCenter, self.PageIndicatorRight }
		self:ActivateRadial(2)
		self.SegmentHighlight:Hide()
	end)
	radial:SetScript("OnHide", function(self) for _, segment in ipairs(self.SegmentList) do segment:SetHandler(nil) end end)
	radial:Hide()

	-- -----------------------------------------------------------------------
	-- The screen for assigning spells (GP/ActionBarEditFrame.lua and .xml)
	-- -----------------------------------------------------------------------

	-- Its clusters are the same as those on the screen, so the stand-in for those runs a second time. It only sees copies of client and env, or it would write over the first.
	local edit, second
	if options.wheels.edit ~= false then
		local world = setmetatable({}, { __index = env })
		second = setmetatable({}, { __index = client })
		local kept = {}
		world.CreateFrame = function(kind, name, parent, template)
			if name then kept[name] = env[name] or false end
			local made = create(kind, name, parent, template)
			if name then env[name] = kept[name] or nil end
			return made
		end
		world.EventRegistry = { RegisterCallback = function() end }
		require("fake_gamepad")(Fake, second, world, { gamepad = true, pad = { icons = options.pad and options.pad.icons, prompts = false, highlight = true, empty = true, x = 0, y = 25 } })
		local unit = second:padBar("topBar"):GetParent():GetParent()
		edit = unit:GetParent()
		edit.GetActionBars = nil
		-- What only the unit on the screen has (GP/MainActionBarFrame.xml).
		local nowhere = create("Frame")
		nowhere:Hide()
		for _, key in ipairs({ "LeftClassAction", "RightClassAction", "LeftInputPrompt", "RightInputPrompt" }) do unit[key]:SetParent(nowhere) end
		unit.LeftShoulderBackground, unit.RightShoulderBackground, unit.LeftClassAction, unit.RightClassAction = nil, nil, nil, nil
		for _, region in ipairs({ unit:GetRegions() }) do region:Hide() end
		env.GamepadActionBarEditFrame, env.GamepadActionBarEditFramePageUnit = edit, unit
		edit:SetFrameStrata("HIGH")
		edit:Hide()

		-- ActionBarTemplates.xml:33-130. Their opacity comes from animations.
		local DUST = { "AnimEditDustRight", "AnimEditBgRight", "AnimEditDustLeft", "AnimEditBgLeft", "EditBackgroundFocus", "FocusParticles1", "FocusParticles2", "FocusParticles3" }
		for _, bar in pairs(unit.actionBars) do
			bar.showCheckedStateOnOnExpand = true
			local back = widget("Frame", bar, "EditModeFocusBackground", 1, 1)
			back:SetPoint("CENTER")
			for _, key in ipairs(DUST) do size(picture(back, key, "gamepad-actionbar-fx-" .. key, "BACKGROUND", 0, true), 200, 120):SetPoint("CENTER") end
			for _, side in ipairs({ "Left", "Right" }) do
				local single = widget("Frame", bar[side], "EditModeFocusParticlesSingle", 148, 116)
				single:SetPoint("CENTER")
				for i = 1, 3 do size(picture(single, "FocusParticles" .. i, "gamepad-actionbar-fx-particlessingle" .. i, "BACKGROUND", 0, true), 128, 84):SetPoint("CENTER") end
				single:Hide()
			end
			local function dust(on)
				for _, key in ipairs(DUST) do
					back[key]:SetShown(on)
					-- The animation writes it past SetAlpha.
					stores[back[key]].alpha = on and 0.7 or 0
				end
				for _, side in ipairs({ "Left", "Right" }) do
					local single = bar[side].EditModeFocusParticlesSingle
					single:SetShown(on)
					for i = 1, 3 do single["FocusParticles" .. i]:SetShown(on); stores[single["FocusParticles" .. i]].alpha = 0.7 end
				end
			end
			-- ActionBarStyles.lua:374-398: rings and their places come last, after the buttons have grown.
			local expand, collapse = bar.ExpandActionButtons, bar.CollapseActionButtons
			function bar:ExpandActionButtons()
				expand(self)
				for _, button in ipairs(self.actionButtons) do button.CheckedTexture:SetShown(not (button.PermaboundOverlay and button.PermaboundOverlay:IsShown())) end
				dust(true)
			end
			-- No code of the game hides the ring here. The state of the buttons does, which it asks for with every trigger.
			function bar:CollapseActionButtons()
				collapse(self)
				for _, button in ipairs(self.actionButtons) do button.CheckedTexture:SetShown(button:GetChecked()) end
				dust(false)
			end
			-- PageUnit.lua:713 and ActionBarButton.lua:606-640
			local function nothing() end
			for _, button in ipairs(bar.actionButtons) do
				for _, key in ipairs({ "SpellCastAnimFrame", "InterruptDisplay", "Flash", "RangeIndicator", "Border", "AutoCastOverlay" }) do
					button[key]:Hide()
					button[key].Show, button[key].SetShown = nothing, nothing
				end
				button.icon.SetVertexColor = nothing
				-- Not known of the game, so the harder case: checking a button that is so already leaves its ring as it was shown by hand.
				local check = button.SetChecked
				function button:SetChecked(on)
					local was, shown = self:GetChecked() or false, self.CheckedTexture:IsShown()
					check(self, on)
					if was == (on or false) then self.CheckedTexture:SetShown(shown) end
				end
			end
		end
		-- ActionBarEditFrame.lua:537-580
		local right = unit.actionBars.topBar.Right
		for i, atlas in pairs({ false, "crosshair_inspect_32", "128-redbutton-exit", "gamepad-ability-icon-jump" }) do
			local button = right["ActionButton" .. i]
			if atlas then button.SpecialActionIcon:SetAtlas(atlas) end
			button.SpecialActionIcon:Show()
			button.SpecialActionIcon:SetDesaturated(true)
			button.PermaboundOverlay:Show()
		end
		-- The display of the pages shows all the time, with the keys that turn them.
		local tracker = unit.PageTracker
		local prompt = widget("Frame", tracker, "SwitchPagePrompt", 104, 24)
		prompt:SetPoint("RIGHT", tracker, "LEFT", -5, 0)
		inputIcon(prompt, "InputIcon1", "PADLSHOULDER", 24):SetPoint("TOPLEFT")
		inputIcon(prompt, "IconDivider1", "PLUS", 8):SetPoint("LEFT", prompt.InputIcon1, "RIGHT", 4, 0)
		inputIcon(prompt, "InputIcon2", "PADRSHOULDER", 24):SetPoint("LEFT", prompt.IconDivider1, "RIGHT", 4, 0)
		inputIcon(prompt, "IconDivider2", "PLUS", 8):SetPoint("LEFT", prompt.InputIcon2, "RIGHT", 4, 0)
		inputIcon(prompt, "InputIcon3", "DIRPADHORIZONTAL", 24):SetPoint("LEFT", prompt.IconDivider2, "RIGHT", 4, 0)
		tracker:Show()
		-- ActionBarEditFrame.lua:291
		tracker:SetPoint("BOTTOM", unit.TopCenteredAnchor, "TOP", 60, 20)

		size(picture(edit, "Background", nil, "BACKGROUND"), client.width + 12, client.height + 12):SetPoint("CENTER", env.UIParent)
		edit.Background:SetColorTexture(0, 0, 0, 1)
		local function border(parent, key)
			local f = widget("Frame", parent, key)
			f:SetAllPoints(parent)
			f:SetFrameLevel(parent:GetFrameLevel())
			for _, name in ipairs({ "Bg", "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }) do
				picture(f, name, "Interface\\DialogFrame\\" .. name, "BACKGROUND", -5):SetAllPoints(f)
			end
		end
		local function glow(parent)
			local f = widget("Frame", parent, "HighlightFrame")
			f:SetPoint("TOPLEFT", -6, 6); f:SetPoint("BOTTOMRIGHT", 6, -6)
			picture(f, "GlowTexture", "gamepad-uiframediamondmetal-focus-small", "BACKGROUND", -8):SetAllPoints(f)
		end
		local function info(key, height, title, text, field)
			local f = widget("Frame", edit, key, 485, height)
			-- The middle of the screen in the game is that of UIParent.
			f:SetPoint("CENTER", env.UIParent, "CENTER", 0, 75)
			border(f, "Border"); glow(f)
			local box = widget("Frame", f, "TitleBox")
			box:SetPoint("CENTER", f, "TOP", 0, -7)
			border(box, "Border"); glow(box)
			words(box, "TitleText", 18):SetPoint("CENTER", box.Border)
			box.TitleText:SetText(title)
			box:SetSize(box.TitleText:GetWidth() + 60, box.TitleText:GetHeight() + 34)
			words(f, field, 16):SetPoint("TOP", 0, -50)
			f[field]:SetText(text)
			f:Hide()
			return f
		end
		local bind = info("BindingInfoFrame", 180, "Assign Action", "Press a button to assign this action to it", "BindInstructionText")
		words(bind, "ActionName", 18):SetPoint("CENTER", 0, -5)
		size(picture(bind, "ActionIcon", nil, "ARTWORK"), 40):SetPoint("TOP", bind.ActionName, "BOTTOM", 0, -10)
		info("EditActionBarsInfoFrame", 110, "Edit Action Bars", "Press a button to pick up its action", "PickupInstructionText")

		-- Another controller tells both.
		local device = client.padDevice
		client.padDevice = function(self, set) device(self, set); second:padDevice(set) end
	end

	building = false

	-- -----------------------------------------------------------------------
	-- What the tests do
	-- -----------------------------------------------------------------------

	function client:padWheelOf(kind) return assert(wheels[kind], "no such wheel: " .. tostring(kind)) end
	local shown = function() for _, w in pairs(wheels) do if w:IsShown() then return w end end error("no wheel is open") end
	client.padSpells = entry(function(self, button, list)
		self:padWheel(button, not spells:IsShown())
		spells:Toggle(button, list)
		return nil
	end)
	local function petEntry(wheel)
		return entry(function(self, button, list)
			if wheel:IsShown() then wheel:Close() else wheel.list = list; wheel:AttachToButton(button) end
			return nil
		end)
	end
	client.padPetWheel, client.padPetSpells = petEntry(pet), petEntry(petspells)
	client.padChoose = entry(function(_, place)
		local wheel = shown()
		if place then wheel:UpdateSelection(place) else wheel:SetSelection(nil) end
		return nil
	end)
	client.padAura = entry(function(_, place, on)
		for _, button in ipairs(shown().buttons) do if button.layoutIndex == place then button.spell.active = on; button:UpdateState() end end
		return nil
	end)
	-- The mouse on a button of a wheel: "over", "down" or nil.
	client.padMouse = entry(function(_, button, what)
		button.isMouseOver, button.isMouseDown = what ~= nil, what == "down"
		button:UpdateMouseState()
		return nil
	end)
	client.padMenu = entry(function(_, open) radial:SetShown(open); return nil end)
	client.padMenuPage = entry(function(_, page) radial:ActivateRadial(page == "emotes" and EMOTES or page); return nil end)
	client.padMenuChoose = entry(function(_, place) if place then radial:BeginSelection(place) else radial:EndSelection() end return nil end)
	client.padMenuSecond = entry(function() for _, segment in ipairs(radial.SegmentList) do if segment.handler == parts.gamemenu then segment:UpdateIcon() end end return nil end)
	client.padMenuQueue = function(_, on) queued = on end
	client.padMenuPart = entry(function(_, name, field, value)
		local part = assert(parts[name], "no such part: " .. tostring(name))
		part[field] = value
		for _, segment in ipairs(radial.SegmentList) do
			if segment.handler == part then
				segment:UpdateIcon()
				if field == "notice" then segment.NotificationOverlay:SetShown(value) end
				if field == "pulse" then env[value and "UIFrameFlash" or "UIFrameFlashStop"](segment.SegmentIcon, 1, 1, -1, true, 0, 0, "microbutton") end
			end
		end
		return nil
	end)
	client.padMenuName = entry(function(_, name, label)
		parts[name].label = label
		for _, segment in ipairs(radial.SegmentList) do if segment.handler == parts[name] then segment:SetHandler(parts[name]) end end
		return nil
	end)
	client.padMenuPress = entry(function(_, key, down) context[key].Highlight:SetShown(down); return nil end)
	client.padEdit = entry(function(_, mode, action)
		local main = env.GamepadMainActionBarFrame
		edit.BindingInfoFrame:SetShown(mode == "bind")
		edit.EditActionBarsInfoFrame:SetShown(mode == "move")
		if mode == "bind" and action then
			edit.BindingInfoFrame.ActionName:SetText(action.name)
			edit.BindingInfoFrame.ActionIcon:SetTexture(action.icon)
		end
		if mode and not edit:IsShown() then
			edit:Show()
			edit.PageUnit:SetCurrentPage(main.PageUnit:GetCurrentPage())
			main:Hide()
			second:trigger(nil)
		elseif not mode and edit:IsShown() then
			edit:Hide()
			main:Show()
			client:trigger(nil)
		end
		return nil
	end)
	client.padEditTrigger = entry(function(_, which) second:trigger(which); return nil end)
	client.padEditPage = entry(function(_, page) second:padPage(page); return nil end)

	-- As if a later version of the game had these no more.
	function client:padLose()
		spells.SelectionArrow = false
		radial.ContextActionSelector = false
		edit.PageUnit.PageTracker.SwitchPagePrompt = false
	end
	-- One slot of the left cluster lacks a picture.
	function client:padEditLose() local button = edit.PageUnit.actionBars.leftBar.Left.ActionButton1; (stores[button] or button).Flash = nil end
	function client:padEditPlain()
		for _, bar in pairs(edit.PageUnit.actionBars) do
			(stores[bar] or bar).EditModeFocusBackground = nil
			for _, side in ipairs({ bar.Left, bar.Right }) do (stores[side] or side).EditModeFocusParticlesSingle = nil end
		end
	end
	function client:padEditFlyout(button, on) second:padFlyout(button, on) end
	function client:padEditAction(button, action) second.actions[button:GetID()] = action end
	-- Placing and coloring costs the stand-in tables that the game does not need. After this it does neither.
	function client:padQuiet(names)
		local function nothing() end
		local function show(self, shown) (stores[self] or self).shown = shown end
		for _, w in ipairs(self.widgets) do
			if not w.isFrame and w.kind ~= "MaskTexture" then
				for _, key in ipairs(names) do
					if w[key] then rawset(stores[w] or w, key, key == "SetShown" and show or nothing) end
				end
			elseif w.isFrame and not stores[w] then
				rawset(w, "SetShown", show)
				rawset(w, "SetPoint", nothing)
			end
		end
	end

	local KEPT = { icon = true, ActionIcon = true, LevelLinkLockIcon = true }
	local function games(t)
		local file = t:GetTexture()
		return type(file) == "number" or type(file) == "string" and file ~= "" and file ~= "Color" and not file:find("TonalUI", 1, true) and not file:find("WHITE8X8", 1, true)
	end
	function client:padWheelArt(root)
		local list = {}
		for _, art in ipairs(arts) do
			local w, on = art.at, not KEPT[art.name] and games(art.at)
			while on and w and w ~= root do
				if w:GetAlpha() == 0 or not always[w] and not w:IsShown() then on = false end
				w = w:GetParent()
			end
			if on and w == root then list[#list + 1] = art.name end
		end
		table.sort(list)
		return list
	end
	function client:padEditArt()
		local list = self:padWheelArt(edit)
		for _, where in ipairs({ false, "around" }) do
			for _, name in ipairs(second:padArt(where or nil)) do
				-- What was put away above.
				if not name:find("ClassAction") and not name:find("InputPrompt") then list[#list + 1] = name end
			end
		end
		return list
	end
end
