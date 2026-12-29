-- The part of the stand-in client that knows action slots, pages, key bindings and the game's own bars.
-- client.actions[slot] = { icon, spell, cooldown = { start, stop }, charging, count, range, usable, noMana, current }.
-- client.keys[command] = { key, ... }. client.page, client.form, client.vehicle drive the state conditions.
return function(Fake, client, env, options)
	local hide = Fake.hide
	local function nothing() end
	client.actions, client.keys, client.page, client.form, client.ranges = options.actions or {}, options.keys or {}, 1, 0, {}

	for _, name in ipairs({ "format", "strmatch", "tinsert" }) do env[name] = ({ format = string.format, strmatch = string.match, tinsert = table.insert })[name] end
	env.securecallfunction = function(fn, ...) return fn(...) end
	env.hooksecurefunc = function(object, name, fn)
		if type(object) == "string" then object, name, fn = env, object, name end
		local old = assert(object[name], "nothing to hook: " .. tostring(name))
		object[name] = function(...)
			local result = { old(...) }
			-- The game's own code may do in combat what a hook on it may not.
			local combat = client.combat
			if client.fighting then client.combat = true end
			fn(...)
			client.combat = combat
			return unpack(result)
		end
	end
	client.cvars = { timeMgrUseLocalTime = true, Sound_EnableAllSound = true, Sound_MasterVolume = "0.6", autoLootDefault = true, countdownForCooldowns = true, lockActionBars = true, ActionButtonUseKeyDown = true }
	env.GetCVarBool = function(name) return client.cvars[name] end
	env.C_CVar = { GetCVar = function(name) return client.cvars[name] end, GetCVarBool = env.GetCVarBool, SetCVar = function(name, value)
		assert(not client.combat or name:find("^Sound_"), "SetCVar in combat")
		assert(type(value) == "string")
		if value ~= "0" and value ~= "1" or name == "chatClassColorOverride" then client.cvars[name] = value else client.cvars[name] = value == "1" end
		client:event("CVAR_UPDATE", name)
		return true
	end }
	env.ACTIONBAR_HOTKEY_FONT_COLOR = { GetRGB = function() return 1, 1, 1 end }
	env.NUM_ACTIONBAR_BUTTONS = 12
	env.C_RestrictedActions = env.C_RestrictedActions or {}
	env.C_RestrictedActions.IsAddOnRestrictionActive = env.C_RestrictedActions.IsAddOnRestrictionActive or function() return client.combat or false end
	env.InputUtil = { IsGamepadUIEnabled = function() return options.gamepad or false end }
	env.C_SpellActivationOverlay = { IsSpellOverlayed = function(id) return client.proc == id end }
	env.GameTooltip = env.CreateFrame("Frame", "GameTooltip")
	env.GameTooltip.IsForbidden, env.GameTooltip.GetOwner, env.GameTooltip.SetOwner, env.GameTooltip.SetAction = function() return false end, nothing, nothing, nothing
	env.GameTooltip_SetDefaultAnchor = nothing
	env.C_Spell = env.C_Spell or {}
	env.C_Spell.GetSpellTexture, env.C_Spell.GetSpellLevelLearned = function(id) if client.spells[id] then return "Spell" .. id end end, nothing
	-- options.flyouts = { { spell, ... }, ... }: the lists of spells. An action opens one with flyout = 1.
	local flyouts = options.flyouts or {}
	env.GetNumFlyouts = function() return #flyouts end
	env.GetFlyoutID = function(index) return index end
	env.GetFlyoutInfo = function(id) return "Flyout" .. id, "", #flyouts[id], true end
	env.GetFlyoutSlotInfo = function(id, i) return flyouts[id][i], nil, true, "Spell" .. flyouts[id][i] end
	local ticker = env.C_Timer.NewTimer
	env.C_Timer.NewTicker = function(seconds, fn)
		local object = ticker(seconds, nothing)
		local timer = client.timers[#client.timers]
		timer.every, timer.tick = seconds, fn
		return object
	end

	-- Actions. What has to do with time is hidden.
	local function at(slot) return client.actions[slot] end
	local api = {
		HasAction = function(slot) return at(slot) ~= nil end,
		GetActionTexture = function(slot) return at(slot) and at(slot).icon end,
		GetActionInfo = function(slot) if at(slot) and at(slot).flyout then return "flyout", at(slot).flyout end if at(slot) then return "spell", at(slot).spell or slot, "spell" end end,
		GetActionText = function(slot) return at(slot) and at(slot).macro end,
		GetActionCount = function(slot) return at(slot).count or 0 end,
		GetActionDisplayCount = function(slot) return hide(at(slot).count or "") end,
		GetActionCooldown = function() error("cooldowns are only read as durations") end,
		GetActionCooldownDuration = function(slot) return { of = at(slot).cooldown } end,
		GetActionChargeDuration = function(slot) return { of = at(slot).charging } end,
		GetActionLossOfControlCooldownInfo = function() return { isActive = false, shouldReplaceNormalCooldown = false } end,
		GetActionLossOfControlCooldownDuration = function() end,
		IsUsableAction = function(slot) return at(slot).usable ~= false, at(slot).noMana or false end,
		IsCurrentAction = function(slot) return at(slot).current or false end,
		IsAttackAction = function(slot) return at(slot).attack or false end,
		IsActionInRange = function(slot) return at(slot) and at(slot).range end,
		EnableActionRangeCheck = function(slot, on) client.ranges[slot] = on or nil end,
		GetOverrideBarIndex = function() return 33 end,
		GetVehicleBarIndex = function() return 31 end,
		GetTempShapeshiftBarIndex = function() return 32 end,
		GetSpell = nothing,
	}
	for _, name in ipairs({ "IsAutoRepeatAction", "IsAutoCastPetAction", "IsEquippedAction", "IsConsumableAction", "IsStackableAction", "IsItemAction" }) do
		api[name] = function() return false end
	end
	env.C_ActionBar = api

	-- State drivers
	local drivers = {}
	local matches
	function matches(condition)
		local first, rest = condition:match("^(.-),(.+)$")
		if first then return matches(first) and matches(rest) end
		if condition == "nopet" then return client.units.pet == nil end
		local name, value = condition:match("^(%a+):?(%d*)$")
		if name == "bar" then return client.page == tonumber(value) end
		if name == "bonusbar" then return client.form == tonumber(value) end
		if name == "vehicleui" then return client.vehicle or false end
		if name == "combat" then return client.combat end
		if name == "mounted" then return client.riding or false end
		assert(name == "overridebar" or name == "possessbar" or name == "shapeshift", "unknown condition " .. condition)
		return false
	end
	local function pick(conditions)
		for part in (conditions .. ";"):gmatch("%s*(.-);") do
			local any, result = false, part:gsub("%[(.-)%]", ""):match("^%s*(.-)%s*$")
			for condition in part:gmatch("%[(.-)%]") do any = any or matches(condition) end
			if any or not part:find("%[") then return result end
		end
	end
	env.SecureCmdOptionParse = pick
	local function apply(d)
		local value = pick(d.conditions)
		if d.state == "visibility" then
			local was = d.frame.protected
			d.frame.protected = false
			d.frame:SetShown(value == "show")
			d.frame.protected = was
		elseif d.value ~= value then
			d.value = value
			-- What the library's own snippet does.
			local secure = client.secure
			client.secure = true
			d.frame:SetAttribute("actionpage", tonumber(value))
			client.secure = secure
		end
	end
	env.RegisterStateDriver = function(frame, state, conditions)
		assert(not client.combat, "blocked in combat: RegisterStateDriver")
		local d = { frame = frame, state = state, conditions = conditions }
		drivers[#drivers + 1] = d
		apply(d)
	end
	env.UnregisterStateDriver = function(frame, state)
		for i = #drivers, 1, -1 do
			if drivers[i].frame == frame and drivers[i].state == state then table.remove(drivers, i) end
		end
	end
	function client:drive() for _, d in ipairs(drivers) do apply(d) end end
	env.SecureHandlerWrapScript = function() assert(not client.combat, "blocked in combat: wrap") end
	env.SecureHandlerSetFrameRef = env.SecureHandlerWrapScript

	-- Bindings. New overrides announce themselves, as in the game.
	client.overrides, client.routes = {}, 0
	env.GetBindingKey = function(command) return unpack(client.keys[command] or {}) end
	env.GetBindingText = function(key) return key end
	env.C_KeyBindings = { GetBindingContextForAction = nothing }
	env.GetBindingAction = function(key)
		for command, keys in pairs(client.keys) do
			for _, k in ipairs(keys) do if k == key then return command end end
		end
		return ""
	end
	env.GetBindingName = function(command) return "<" .. command .. ">" end
	env.SetBinding = function(key, command)
		assert(not client.combat, "blocked in combat: SetBinding")
		if key == "REFUSED" then return false end
		for _, keys in pairs(client.keys) do
			for i = #keys, 1, -1 do if keys[i] == key then table.remove(keys, i) end end
		end
		if command then
			client.keys[command] = client.keys[command] or {}
			table.insert(client.keys[command], key)
		end
		client:event("UPDATE_BINDINGS")
		return true
	end
	local function copy(from)
		local to = {}
		for command, keys in pairs(from) do to[command] = { unpack(keys) } end
		return to
	end
	client.kept = copy(client.keys)
	env.GetCurrentBindingSet = function() return 2 end
	env.SaveBindings = function(set) assert(set == 2); client.kept = copy(client.keys) end
	env.LoadBindings = function(set)
		assert(set == 2 and not client.combat)
		client.keys = copy(client.kept)
		client:event("UPDATE_BINDINGS")
	end
	local mouse = { LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3", Button4 = "BUTTON4" }
	env.GetConvertedKeyOrButton = function(key) return mouse[key] or key end
	env.IsKeyPressIgnoredForBinding = function(key)
		return key == "UNKNOWN" or key == "BUTTON1" or key == "BUTTON2" or key:find("^[LR]?SHIFT$") ~= nil
	end
	env.CreateKeyChordStringUsingMetaKeyState = function(key) return (client.held or "") .. key end
	env.ClearOverrideBindings = function(owner)
		assert(not client.combat, "blocked in combat: ClearOverrideBindings")
		for key, o in pairs(client.overrides) do if o.owner == owner then client.overrides[key] = nil end end
		client:event("UPDATE_BINDINGS")
	end
	env.SetOverrideBindingClick = function(owner, _, key, name, mouse)
		assert(not client.combat, "blocked in combat: SetOverrideBindingClick")
		assert(env[name] and mouse == "Keybind")
		client.overrides[key] = { owner = owner, name = name }
		client.routes = client.routes + 1
		assert(client.routes < 1000, "bindings never settle")
		client:event("UPDATE_BINDINGS")
	end

	-- Widgets
	client.special = client.special or {}
	client.special.CheckButton = function(b)
		local function part(key, layer)
			return function(self, path, blend)
				self[key] = self[key] or self:CreateTexture(nil, layer)
				self[key]:SetAllPoints(self)
				self[key]:SetTexture(path)
				self[key].painted = self[key].painted or { 1, 1, 1 }
				assert(blend == nil or blend == "ADD" or blend == "BLEND")
				self[key]:SetShown(false)
			end
		end
		for name, layer in pairs({ Normal = "ARTWORK", Pushed = "ARTWORK", Highlight = "HIGHLIGHT", Checked = "ARTWORK", DisabledChecked = "ARTWORK" }) do
			b["Set" .. name .. "Texture"] = part(name, layer)
			b["Get" .. name .. "Texture"] = function(self) return self[name] end
		end
		function b:SetID(id) self.id = id end
		function b:GetID() return self.id end
		function b:SetChecked(on) self.on = on; self.Checked:SetShown(on) end
		function b:GetChecked() return self.on or false end
	end
	client.special.Frame = function(f)
		function f:CreateAnimationGroup()
			return { SetLooping = function(_, how) assert(how == "BOUNCE") end, Play = function(self) self.playing = true end, Stop = function(self) self.playing = false end,
				CreateAnimation = function(_, kind)
					assert(kind == "Alpha")
					return { SetFromAlpha = nothing, SetToAlpha = nothing, SetDuration = nothing, SetSmoothing = nothing }
				end }
		end
	end
	client.special.Cooldown = function(c)
		c.numbers = c:CreateFontString(nil, "OVERLAY")
		c.numbers:SetPoint("CENTER")
		c.numbers.painted = { 1, 1, 1 }
		c.SetDrawSwipe, c.SetUseCircularEdge = nothing, nothing
		function c:GetCountdownFontString() return self.numbers end
		function c:SetHideCountdownNumbers(on) self.noNumbers = on end
		function c:SetCooldownFromDurationObject(duration)
			assert(type(duration) == "table", "bad argument #2 (duration)")
			self.running = duration.of
			if not self.numbers.font then self.numbers:SetFont("Fonts\\FRIZQT__.TTF", 12) end
			self.numbers:SetText(duration.of and not self.noNumbers and tostring(duration.of.stop - client.time) or "")
		end
		function c:Clear()
			self.running = nil
			if self.numbers.font then self.numbers:SetText("") end
		end
	end

	-- The game's own bars. client:stack() is the game putting them where it thinks they belong,
	-- which it may do in combat: the sums of EditModeManagerFrame:UpdateBottomActionBarPositions.
	env.PRIMARY_AND_SECONDARY_STATUS_TRACKING_BAR_SPACER_Y, env.BOTTOM_ACTION_BARS_SPACER_Y, env.BOTTOM_ACTION_BAR_DEFAULT_OFFSET_X = -1, 4, 30
	env.RIGHT_CONTAINER_OFFSET_Y = -260
	-- What the game does itself, also in a fight. A hook on it still knows of the fight.
	function client:asGame(fn)
		local combat, fighting = self.combat, self.fighting
		self.combat, self.fighting = false, combat or fighting
		fn()
		self.combat, self.fighting = combat, fighting
	end
	local function secure(fn) client:asGame(fn) end
	local function stock(name, width, height, free)
		local f = env.CreateFrame(name:find("Button$") and "Button" or "Frame", name, env.UIParent, not free and "SecureFrameTemplate" or nil)
		f:SetSize(width, height)
		f.default = not (options.moved and options.moved[name])
		function f:IsInDefaultPosition() return self.default end
		f.SetPointBase, f.ClearAllPointsBase, f.HideBase = f.SetPoint, f.ClearAllPoints, f.Hide
		f.SetPoint = function(self, ...) self:SetPointBase(...) end
		f:SetPointBase("BOTTOMLEFT", env.UIParent, "BOTTOM", 0, 0)
		return f
	end
	for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft", "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7",
		"OverrideActionBar", "PetActionBar", "StanceBar", "PossessActionBar" }) do
		stock(name, 400, 40)
	end
	stock("MicroMenuContainer", 352, 41)
	stock("BagsBar", 270, 45, true)
	stock("MainStatusTrackingBarContainer", 1192, 17, true):SetShown(options.experience ~= nil)
	stock("SecondaryStatusTrackingBarContainer", 1192, 17, true):SetShown(options.experience == 2)
	stock("MainMenuBarVehicleLeaveButton", 32, 32, true):SetParent(env.MainActionBar)
	-- The buttons the game keeps, with the parts of its ActionButtonTemplate.
	-- Writing a field into one of them would block the game in combat, so that fails here.
	local function keyed(frame, keys)
		for key, part in pairs(keys) do frame[key] = part end
	end
	local function template(name, parent)
		local b = env.CreateFrame("CheckButton", name, parent, "SecureFrameTemplate")
		b:SetSize(30, 30)
		for _, kind in ipairs({ "Normal", "Pushed", "Highlight", "Checked" }) do b["Set" .. kind .. "Texture"](b, "Game" .. kind) end
		local cut = b:CreateMaskTexture()
		local icon = b:CreateTexture(nil, "BACKGROUND")
		icon:SetAllPoints(b)
		icon:AddMaskTexture(cut)
		local over = env.CreateFrame("Frame", nil, b)
		over:Hide()
		keyed(b, { icon = icon, IconMask = cut, AutoCastOverlay = over })
		keyed(over, { Corners = over:CreateTexture(), Shine = over:CreateTexture() })
		over:SetPoint("CENTER")
		over:SetSize(31, 31)
		for _, part in ipairs({ over.Corners, over.Shine }) do part:SetAllPoints(over) end
		for _, key in ipairs({ "SlotArt", "SlotBackground", "Flash", "Border" }) do
			b[key] = b:CreateTexture(nil, "BACKGROUND")
			b[key]:SetAtlas("Game" .. key)
			b[key]:SetAllPoints(b)
		end
		b.Flash:Hide()
		b.Border:Hide()
		for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do b[key] = env.CreateFrame("Cooldown", nil, b) end
		b.HotKey, b.Count = b:CreateFontString(nil, "OVERLAY", "x"), b:CreateFontString(nil, "OVERLAY", "x")
		b.HotKey:SetPoint("TOPRIGHT", -3, -4)
		b.Count:SetPoint("BOTTOMRIGHT", -3, 1)
		env[name] = b
		return b
	end
	client.forms, client.pets = options.forms or 3, options.pets or 8
	for bar, kind in pairs({ PetActionBar = { "PetActionButton", 10, client.pets }, StanceBar = { "StanceButton", 10, client.forms }, PossessActionBar = { "PossessButton", 2, 2 } }) do
		local f, places = env[bar], bar == "PetActionBar" and 10 or kind[3]
		f:SetSize(places * 32 - 2, 30)
		f:SetFrameLevel(70)
		f.actionButtons = {}
		for i = 1, kind[2] do
			local place = env.CreateFrame("Frame", bar .. "ButtonContainer" .. i, f)
			place:SetSize(30, 30)
			place:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", (i - 1) * 32, 0)
			place:SetShown(i <= places)
			local b = template(kind[1] .. i, place)
			b:SetPoint("CENTER")
			b:SetID(i)
			b:SetShown(i <= kind[3])
			b.icon:SetTexture("Icon" .. i % 7 + 1)
			b.icon.painted = { 1, 1, 1 }
			f.actionButtons[i] = b
			if bar == "PetActionBar" then
				function b:SetHotkeys()
					local key = env.GetBindingKey("BONUSACTIONBUTTON" .. self:GetID())
					self.HotKey:SetText(key and "game:" .. key or "")
				end
				b:SetHotkeys()
				b:RegisterEvent("UPDATE_BINDINGS")
				b:SetScript("OnEvent", function(self) self:SetHotkeys() end)
			end
		end
	end
	local leave = env.MainMenuBarVehicleLeaveButton
	client.special.CheckButton(leave)
	for _, kind in ipairs({ "Normal", "Pushed", "Highlight" }) do leave["Set" .. kind .. "Texture"](leave, "Game" .. kind) end
	function leave:IsEnabled() return self.enabled end
	function leave:SetEnabled(on) self.enabled = on end
	function leave:Update()
		self:SetEnabled(true)
		self:SetHighlightTexture("GameHighlight", "ADD")
	end
	leave:SetScript("OnClick", function(self) self:SetEnabled(false) end)

	-- The shaman's bar. client:totems(slots, summon, recall) is what the character has learned.
	env.NUM_MULTI_CAST_PAGES, env.NUM_MULTI_CAST_BUTTONS_PER_PAGE = 3, 4
	local totems = stock("MultiCastActionBarFrame", 230, 38)
	totems.numActiveSlots = 0
	totems:Hide()
	local function plain(name, parent, width, height)
		local b = env.CreateFrame("CheckButton", name, parent)
		b:SetSize(width, height)
		b:SetHighlightTexture("GameHighlight", "ADD")
		env[name] = b
		return b
	end
	for _, name in ipairs({ "Summon", "Recall" }) do
		local full = "MultiCast" .. name .. "SpellButton"
		template(full, totems).icon:SetTexture("Icon" .. #name % 7 + 1)
		env[full].icon.painted = { 1, 1, 1 }
		env[full .. "Highlight"] = env[full]:CreateTexture(nil, "OVERLAY")
		env[full .. "Highlight"]:SetAtlas("GameFrame")
	end
	env.MultiCastSummonSpellButton:SetPoint("BOTTOMLEFT", 3, 3)
	for i = 1, 4 do
		local b = plain("MultiCastSlotButton" .. i, totems, 30, 30)
		b.background, b.overlayTex = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "OVERLAY")
		b.background:SetAllPoints(b)
		b.background:SetAtlas("GameElement")
		b.overlayTex:SetAtlas("GameFrame")
		if i > 1 then b:SetPoint("LEFT", env["MultiCastSlotButton" .. i - 1], "RIGHT", 8, 0) end
	end
	for i = 1, 12 do
		local b = template("MultiCastActionButton" .. i, totems)
		b:SetAllPoints(env["MultiCastSlotButton" .. (i - 1) % 4 + 1])
		b.overlayTex = b:CreateTexture(nil, "OVERLAY")
		b.overlayTex:SetAtlas("GameFrame")
		b:SetShown(i <= 4)
		b.icon:SetTexture(i ~= 2 and "Icon" .. i % 7 + 1 or nil)
		b.icon.painted = { 1, 1, 1 }
	end
	env.MultiCastActionBarFrame_Update = function(self)
		local summon, recall = env.MultiCastSummonSpellButton, env.MultiCastRecallSpellButton
		self.numActiveSlots = client.learned[1]
		self:SetShown(client.learned[1] > 0)
		summon:SetShown(client.learned[2])
		recall:SetShown(client.learned[3])
		for i = 1, 4 do
			env["MultiCastSlotButton" .. i]:SetShown(i <= client.learned[1])
			env["MultiCastActionButton" .. i]:SetShown(i <= client.learned[1])
		end
		env.MultiCastSlotButton1:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", client.learned[2] and 41 or 3, 3)
		if client.learned[1] > 0 then recall:SetPoint("LEFT", env["MultiCastSlotButton" .. client.learned[1]], "RIGHT", 8, 0) end
	end
	function client:totems(...)
		self.learned = { ... }
		secure(function() env.MultiCastActionBarFrame_Update(totems) end)
	end
	local list = env.CreateFrame("Frame", "MultiCastFlyoutFrame", totems)
	list:SetSize(32, 100)
	list:Hide()
	list.top, list.middle = list:CreateTexture(), list:CreateTexture()
	list.top:SetAtlas("GameList")
	list.middle:SetAtlas("GameList")
	plain("MultiCastFlyoutFrameCloseButton", list, 28, 18):SetPoint("TOP")
	plain("MultiCastFlyoutFrameOpenButton", totems, 28, 18):Hide()
	for _, name in ipairs({ "Close", "Open" }) do env["MultiCastFlyoutFrame" .. name .. "Button"]:SetNormalTexture("GameArrow") end
	env.MultiCastFlyoutFrame_ToggleFlyout = function(self, _, parent)
		self.buttons = self.buttons or {}
		for i = #self.buttons + 1, 3 do
			local b = plain("MultiCastFlyoutButton" .. i, self, 24, 24)
			b:SetPoint("BOTTOM", self, "BOTTOM", 0, 4 + (i - 1) * 26)
			b.icon = b:CreateTexture(nil, "BACKGROUND")
			b.icon:SetAllPoints(b)
			b.icon:SetTexture("Icon" .. i + 2)
			b.icon.painted = { 1, 1, 1 }
			self.buttons[i] = b
		end
		self:SetPoint("BOTTOM", parent, "TOP")
		self:Show()
	end
	-- From here on every new field in one of these frames is a fault, unless the game wrote it.
	function client:guard()
		self.guarded = {}
		for _, name in ipairs({ "PetActionBar", "PetActionButton1", "PetActionBarButtonContainer1", "StanceBar", "StanceButton1", "PossessActionBar", "PossessButton1",
			"MultiCastActionBarFrame", "MultiCastActionButton1", "MultiCastSlotButton1", "MultiCastFlyoutFrame", "MultiCastFlyoutFrameOpenButton", "MainMenuBarVehicleLeaveButton" }) do
			local had = {}
			for key in pairs(env[name]) do had[key] = true end
			self.guarded[name] = had
		end
	end
	client:guard()
	client.learned = { 0, false, false }
	env.PossessActionBar:Hide()
	env.OverrideActionBar:Hide()
	-- With another visibility than "Always" the game's bar says it shows although it does not.
	if options.secondInCombat then env.MultiBarBottomLeft.IsShown = function() return true end end
	env.LE_ACTIONBAR_STATE_MAIN, env.LE_ACTIONBAR_STATE_OVERRIDE = 1, 2
	env.ActionBarController_GetCurrentActionBarState = function() return client.overridden and 2 or 1 end
	if options.pet == false then env.PetActionBar:Hide() end

	local raw = {}
	for _, name in ipairs({ "MainActionBar", "SecondaryStatusTrackingBarContainer", "MainStatusTrackingBarContainer", "MultiBarBottomRight", "MultiBarBottomLeft", "StanceBar",
		"PetActionBar", "PossessActionBar", "MainMenuBarVehicleLeaveButton", "MultiCastActionBarFrame" }) do raw[#raw + 1] = env[name] end
	function client:stack()
		local up, base = 0, env.MainActionBar
		for i, bar in ipairs(raw) do
			if bar:IsShown() and bar.default then
				secure(function() bar:ClearAllPointsBase() end)
				-- What an addon hooked onto it runs under the rules of combat.
				local real = bar.SetPointBase
				bar.SetPointBase = function(...)
					local args = { ... }
					bar.SetPointBase = real
					secure(function() real(unpack(args)) end)
				end
				if bar == base then
					bar:SetPoint("BOTTOMRIGHT", env.MicroMenuContainer, "BOTTOMLEFT", -4.5, -4)
				else
					bar:SetPoint("BOTTOMLEFT", base, "BOTTOMLEFT", i > 5 and 30 or 0, up)
				end
				up = up + bar:GetHeight() + (i == 2 and raw[3]:IsShown() and -1 or 4)
			end
		end
		env.BottomManagedFrameContainer:ClearAllPoints()
		env.BottomManagedFrameContainer:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, 60)
	end
	function client:show(name, on)
		secure(function() env[name]:SetShown(on) end)
		self:stack()
	end
	env.CreateFrame("Frame", "BottomManagedFrameContainer", env.UIParent):SetSize(573, 60)
	env.CreateFrame("Frame", "RightManagedFrameContainer", env.UIParent):SetSize(260, 600)
	env.RightManagedFrameContainer:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -5, -260)

	-- The game's buttons take the range checks of their slots with them.
	local adopt = env.MainActionBar.SetParent
	env.MainActionBar.SetParent = function(...)
		adopt(...)
		for slot = 1, 12 do client.ranges[slot] = nil end
	end
	env.EditModeManagerFrame = { IsEditModeActive = function() return client.editing or false end }
	local listeners = {}
	env.EventRegistry = { RegisterCallback = function(_, event, fn, owner)
		assert(event == "EditMode.Enter" or event == "EditMode.Exit" or event == "SetItemRef" or event == "ContainerFrameItemButton.OnItemClicked"
			or event == "ChatFrame.OnHyperlinkEnter" or event == "ChatFrame.OnHyperlinkLeave")
		listeners[event] = listeners[event] or {}
		table.insert(listeners[event], function(...) fn(owner, ...) end)
	end }
	function client:link(link)
		for _, fn in ipairs(listeners.SetItemRef or {}) do fn(link, link, "LeftButton") end
	end
	-- The pointer comes to a link in a chat window, or leaves it (ChatFrame.lua:27-33).
	function client:pointLink(frame, link)
		for _, fn in ipairs(listeners[link and "ChatFrame.OnHyperlinkEnter" or "ChatFrame.OnHyperlinkLeave"] or {}) do fn(frame, link, link, frame, 0, 0, 10, 10) end
	end
	function client:edit(on)
		self.editing = on
		if on then env.MainActionBar:Show(); self:stack() end
		for _, fn in ipairs(listeners[on and "EditMode.Enter" or "EditMode.Exit"] or {}) do fn() end
		self:update(0.01)
	end

	for _, name in ipairs({ "ActionBarController", "ActionBarButtonEventsFrame", "ActionBarActionEventsFrame", "ActionBarButtonRangeCheckFrame", "ActionBarButtonUsableWatcherFrame" }) do
		env.CreateFrame("Frame", name):RegisterEvent("ACTIONBAR_PAGE_CHANGED")
	end
	env.ActionBarController:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
	env.ActionBarController:RegisterEvent("PLAYER_ENTERING_WORLD")
end
