-- The part of the stand-in client that knows the game's controller bars. Only with options.gamepad.
-- options.pad = { icons = "Letters", compact = false, prompts = false, highlight = true, empty = true, x = 0, y = 110, callbacks = "first", large = true, late = false, scale = 1, stance = true }.
-- scale: of all that hangs on UIParent. stance = false: the cluster for stances has no place, and so no parent.
-- callbacks: when those of an addon run, before the game's or "last". The game has no order, so both have to work.
-- large: whether the signs of the controller have the large size of 76x75 (see RefreshIconTextures). Unknown, so the size that covers more is the normal one.
-- late: the settings of the game are not loaded yet when the addon starts. client:padLoaded() loads them.
-- client:trigger("left", "right", "both" or nil), client:padPress(button, down), client:padDevice(set), client:padPage(n), client:padBar(name),
-- client:padAction(button, action) with an action as in client.actions, and for this file also equipped, marked, fresh, locked = true, pet = true or "on", control = { start, stop }.
-- client:padCast(button, "cast", "channel", "interrupt" or nil for a cast that is done), client:padAim(button, on), client:padWindow(open) for a window that has the controller.
-- client:padAlert(button, on) for a highlighted spell, client:padPet(button, pet) with { icon, active, attack, usable } for a possessed creature, client:padTaxi(on), client:padRange(button, checks, inRange).
-- client:padWheel(button, open) for a square button of a small cluster, only its size.
-- client:padShoot(on) for auto shot or the wand, client:padAssist(there) for a target that has one, client:padSwap() for d-pad and face buttons swapped on hostile targets, client:padStance("Left", ... or nil) for the place of the stances.
-- client:padPoint(up) places the pointer of windows, client:padPointer(atlas or nil) gives it another picture, client:padPointerActive(on), client:padSpellAim(on) for a spell that waits for a target.
-- client:padSetting("prompts", "highlight" or "expand", on) is a change in Edit Mode.
-- client:padTarget("friendly", "hostile", "both" or nil) holds LB or RB. pad.marker = "last" or client:padMarker("last", nil, "last, hidden" or "hidden"): the next press clears the marker of the target.
-- client:padUnit("pet", "focus", "party" or "ranged", there), client:padClass(side, { flyout, pet = nil, true or "on", usable, inRange } or nil) for the class button after login, pad.class = side for one from the start.
-- client:padFlyout(button, on) gives a button the arrow of a wheel, client:padAssisted(button, on) the frame of the rotation helper, client:padHold(icon, on) lets a sign ask for a long press.
-- client:padSpecial(on) for the page of a possessed creature, client:padEmpty(page, on) for a page without actions, client:padOverride(on) for a possessed creature in place of the left cluster.
-- pad.legend = true makes the box of hints. client:padLegend(group or nil) shows one of its groups.
-- client:padLose(frame, key) takes a part away, as if the game had not made it.
-- client:padArt() for what still shows the game's art. Its animations run on client:update.
-- GP is Blizzard_GamepadActionBars. The functions have the game's names and call each other by name as the game does, so hooks run where they run there.
--
-- Two rules of the game are kept strictly. In combat an addon may not call a protected function on these frames, and it may never write a field into them.
-- Who is at work is read from the call stack: the game, if nothing but the stand-in lies between the call and one of the entries below.
return function(Fake, client, env, options)
	local pad = options.pad or {}
	local getinfo = debug.getinfo
	local GROUPS = { "Left", "Right" }

	-- -----------------------------------------------------------------------
	-- Who is at work
	-- -----------------------------------------------------------------------

	local entries, outside, origins, building = {}, {}, {}, true
	local function entry(fn) entries[fn] = true; return fn end
	-- "own" is this file, "client" the rest of the stand-in and what draws its pictures, "addon" everything else.
	local function origin(source)
		local known = origins[source]
		if not known then
			known = source:find("fake_gamepad%.lua$") and "own" or (source:find("fake[%w_]*%.lua$") or source:find("render[%w_]*%.lua$")) and "client" or "addon"
			origins[source] = known
		end
		return known
	end
	local function byGame()
		if building then return true end
		local level = 3
		while true do
			local info = getinfo(level, "Sf")
			if not info or outside[info.func] then return false end
			if entries[info.func] then return true end
			if info.what ~= "C" and origin(info.source) == "addon" then return false end
			level = level + 1
		end
	end
	-- Runs what an addon gave the game. Not as the last call, or it would vanish from the stack.
	local function theirs(fn, ...)
		fn(...)
		return nil
	end
	outside[theirs] = true
	local hook = env.hooksecurefunc
	-- Scripts of an addon the same, on any frame, because its own may hang on these.
	local function tame(w)
		local set, get, add, given = w.SetScript, w.GetScript, w.HookScript, {}
		local function wrapped(fn)
			if not fn or origin(getinfo(fn, "S").source) ~= "addon" then return fn end
			local function run(...) theirs(fn, ...) end
			given[run] = fn
			return run
		end
		function w:SetScript(script, fn) set(self, script, wrapped(fn)) end
		function w:HookScript(script, fn) add(self, script, wrapped(fn)) end
		function w:GetScript(script)
			local fn = get(self, script)
			return given[fn] or fn
		end
		return w
	end
	local create = env.CreateFrame
	env.CreateFrame = function(...) return tame(create(...)) end
	env.hooksecurefunc = function(object, name, fn)
		if type(object) == "string" then return hook(object, function(...) theirs(name, ...) end) end
		return hook(object, name, function(...) theirs(fn, ...) end)
	end

	-- A guarded widget is empty, so every write is noticed, also over a field that is there.
	local stores = {}
	local PLACE = { l = true, b = true, r = true, t = true, version = true, measuring = true }
	local function write(w, key, value)
		if not PLACE[key] then
			local by = origin(getinfo(2, "S").source)
			if by == "addon" or by == "own" and not byGame() then error("a field of the game written by an addon: " .. tostring(key), 2) end
		end
		stores[w][key] = value
	end
	local function guard(w)
		local store = {}
		for key, value in pairs(w) do store[key] = value end
		for key in pairs(store) do w[key] = nil end
		stores[w] = store
		return setmetatable(w, { __index = store, __newindex = write })
	end

	-- IsProtectedFunction in SimpleFrame, SimpleScriptRegion, SimpleScriptRegionResizing and SimpleButtonAPIDocumentation.lua, as far as the stand-in has them.
	-- SetAttribute and SetMovable have no such mark there and are refused all the same.
	local PROTECTED = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "AdjustPointsOffset", "ClearPoint", "ClearPointsOffset", "SetPointsOffset",
		"EnableMouse", "EnableMouseMotion", "EnableMouseWheel", "FocusEnter", "FocusExit", "MouseDown", "MouseUp", "SetCollapsesLayout", "SetMouseClickEnabled", "SetMouseMotionEnabled",
		"SetParent", "SetPassThroughButtons", "SetPropagateMouseClicks", "SetPropagateMouseMotion", "SetRoundLayoutToNearestPixel",
		"AddRoleset", "ClearAttribute", "ClearAttributes", "EnableGamePadButton", "EnableGamePadStick", "EnableKeyboard", "Hide", "Lower", "Raise", "RemoveRoleset", "ResizeToBoundsRect",
		"SetClampRectInsets", "SetClampedToScreen", "SetFixedFrameLevel", "SetFixedFrameStrata", "SetFrameLevel", "SetFrameStrata", "SetHitRectInsets", "SetHyperlinksEnabled", "SetID",
		"SetIgnoreParentScale", "SetRolesets", "SetScale", "SetShown", "SetToplevel", "SetUsingParentLevel", "Show", "StartMoving", "StartSizing", "StopMovingOrSizing",
		"Disable", "Enable", "RegisterForClicks", "RegisterForMouse", "SetEnabled", "SetMovable", "SetAttribute" }
	local function protect(w)
		local store = stores[w]
		for _, name in ipairs(PROTECTED) do
			local real = store[name]
			if real then
				store[name] = function(self, ...)
					if client.combat and not byGame() then error("blocked in combat: " .. name, 2) end
					-- The rest of the stand-in refuses by these two. Only this one frame is let go, so hooks on it still find a fight.
					local was, secure = store.protected, client.secure
					store.protected = false
					if name == "SetAttribute" then client.secure = true end
					local ok, err = pcall(real, self, ...)
					store.protected, client.secure = was, secure
					if not ok then error(err, 0) end
				end
			end
		end
	end

	-- -----------------------------------------------------------------------
	-- Animations
	-- -----------------------------------------------------------------------

	-- { at = picture, from, to, length, delay, final = keeps the last opacity, loop = there and back again, done = function }. Without a picture only a time.
	-- They write the opacity past SetAlpha, as the game does, so no hook hears of it, and after everything an addon does in the same frame.
	local running, armed, arm = {}, false, nil
	local function stop(anim)
		for i, one in ipairs(running) do
			if one == anim then
				table.remove(running, i)
				if anim.at then stores[anim.at].alpha = anim.final and anim.to or anim.rest end
				return
			end
		end
	end
	local function play(anim)
		stop(anim)
		anim.start = client.time
		if anim.at then anim.rest = anim.at:GetAlpha(); stores[anim.at].alpha = anim.from end
		running[#running + 1] = anim
		arm()
	end
	local function advance(now)
		for _, anim in ipairs({ unpack(running) }) do
			local share = (now - anim.start - (anim.delay or 0)) / anim.length
			if anim.loop then
				share = share % 2
				stores[anim.at].alpha = anim.from + (anim.to - anim.from) * (share > 1 and 2 - share or share)
			elseif share >= 1 - 1e-6 then
				stop(anim)
				if anim.done then anim.done() end
			elseif anim.at then
				stores[anim.at].alpha = anim.from + (anim.to - anim.from) * math.max(share, 0)
			end
		end
	end
	local newTimer = env.C_Timer.NewTimer
	local step = entry(function()
		armed = false
		advance(client.time)
		if #running > 0 then arm() end
		return nil
	end)
	function arm()
		if not armed then armed = true; newTimer(0, step) end
	end
	-- One whose opacity still moves counts as visible, whatever it is at the moment.
	local function moving(w)
		for _, anim in ipairs(running) do if anim.at == w then return true end end
		return false
	end

	-- -----------------------------------------------------------------------
	-- Parts
	-- -----------------------------------------------------------------------

	-- Every picture with its name and the part it hangs on. The part itself may be hidden: the next trigger shows it.
	local arts, names, always, around = {}, {}, {}, {}
	local root, group
	local function name(w, parent, key) names[w] = (names[parent] and names[parent] .. "." or "") .. key end
	local function put(parent, key, w)
		name(w, parent, key)
		parent[key] = guard(w)
		return w
	end
	local function frame(parent, key, width, height, kind, template)
		local f = put(parent, key, env.CreateFrame(kind or "Frame", nil, parent, template))
		if width then f:SetSize(width, height) end
		-- What hangs on nothing has no scale but its own.
		function f:GetEffectiveScale()
			local top = self
			while top:GetParent() do top = top:GetParent() end
			return top == env.UIParent and pad.scale or 1
		end
		return f
	end
	-- In the game masks add up, and a hidden one does not cut. mask is the last one that does, for the pictures.
	local function masked(t)
		local list = {}
		function t:AddMaskTexture(m) assert(m.kind == "MaskTexture"); list[#list + 1] = m end
		function t:RemoveMaskTexture(m)
			assert(m.kind == "MaskTexture")
			for i = #list, 1, -1 do if list[i] == m then table.remove(list, i) end end
		end
		function t:GetNumMaskTextures() return #list end
		function t:GetMaskTexture(i) return list[i] end
		setmetatable(stores[guard(t)], { __index = function(_, key)
			if key ~= "mask" then return nil end
			for i = #list, 1, -1 do if list[i]:IsShown() then return list[i] end end
		end })
		return t
	end
	-- A key in brackets is only for the list: such a picture has no name in the game.
	local function picture(parent, key, atlas, layer, sub, hidden)
		local t = parent:CreateTexture(nil, layer, nil, sub)
		name(t, parent, key)
		if atlas then t:SetAtlas(atlas) end
		t:SetAllPoints(parent)
		t:SetShown(not hidden)
		arts[#arts + 1] = { at = t, name = names[t], root = root, group = group }
		masked(t)
		if key:sub(1, 1) ~= "(" then parent[key] = t end
		return t
	end
	local function mask(parent, key, atlas, on, inset)
		local m = parent:CreateMaskTexture()
		name(m, parent, key)
		m:SetAtlas(atlas)
		m:SetPoint("TOPLEFT", inset or 0, -(inset or 0)); m:SetPoint("BOTTOMRIGHT", -(inset or 0), inset or 0)
		parent[key] = guard(m)
		for _, t in ipairs(on) do t:AddMaskTexture(m) end
		return m
	end
	local function words(parent, key, layer)
		local t = parent:CreateFontString(nil, layer or "OVERLAY", "x")
		name(t, parent, key)
		parent[key] = guard(t)
		return t
	end
	local function spread(part, out, down)
		part:SetPoint("TOPLEFT", -out, down or out); part:SetPoint("BOTTOMRIGHT", out, -(down or out))
	end

	-- -----------------------------------------------------------------------
	-- The signs of the controller (Blizzard_SharedXML/Shared/InputIcons)
	-- -----------------------------------------------------------------------

	-- GamepadConstants.lua:7-41
	for key, value in pairs({ FACE_LEFT = "PAD3", FACE_TOP = "PAD4", FACE_RIGHT = "PAD2", FACE_BOTTOM = "PAD1", DPAD_LEFT = "PADDLEFT", DPAD_TOP = "PADDUP", DPAD_RIGHT = "PADDRIGHT",
		DPAD_BOTTOM = "PADDDOWN", SHOULDER_LEFT = "PADLSHOULDER", SHOULDER_RIGHT = "PADRSHOULDER", TRIGGER_LEFT = "PADLTRIGGER", TRIGGER_RIGHT = "PADRTRIGGER",
		STICK_RIGHT = "PADRSTICKAXIS", STICK_LEFT_PRESS = "PADLSTICK", STICK_RIGHT_PRESS = "PADRSTICK", MENU_LEFT = "PADBACK", PROMPT_DIVIDER_PLUS = "PLUS" }) do
		env["GAMEPAD_" .. key] = value
	end
	-- InputIconTexture.lua:114-556. The order of the keys and of the five states is that of KEYS and PARTS.
	local KEYS = { "PADDLEFT", "PADDUP", "PADDRIGHT", "PADDDOWN", "PAD3", "PAD4", "PAD2", "PAD1", "PADLTRIGGER", "PADRTRIGGER", "PADLSHOULDER", "PADRSHOULDER",
		"PADRSTICKAXIS", "PADLSTICK", "PADRSTICK", "PADBACK" }
	local PARTS = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture" }
	-- Those for a long press (InputIconTexture.xml:15-55), drawn on every sign and only shown where the game asks for one.
	local HOLDING = { "LoadBar", "HoldIndicatorBG", "LoadBarBG", "LoadBarGlow", "HoldIndicator", "SpinnerTip" }
	local XBOX = { "gamepad-xbox1-", { "dpadleft", "dpadup", "dpadright", "dpaddown", "buttonx", "buttony", "buttonb", "buttona", "trigger-lt", "trigger-rt", "trigger-lb", "trigger-rb", "stick-r", "stick-l3", "stick-r3", "view" },
		{ "normal", "over", "down", "focus", "disabled" } }
	local SIGNS = { Generic = XBOX, Letters = XBOX,
		Shapes = { "gamepad-ps-", { "dpadleft", "dpadup", "dpadright", "dpaddown", "buttonsquare", "buttontriangle", "buttoncircle", "buttoncrox", "triggerl2", "triggerr2", "triggerl1", "triggerr1", "stickr", "stickl3", "stickr3", "touchpad" }, XBOX[3] },
		Reverse = { "gamepad-switch-128x-", { "dpad-left", "dpad-up", "dpad-right", "dpad-down", "face-y", "face-x", "face-a", "face-b", "zl", "zr", "shoulder-l", "shoulder-r", "stick-r", "stick-l3", "stick-r3", "minus" },
			{ "normal", "hover", "pressed", "selected", "disabled" } } }
	local place = {}
	for i, key in ipairs(KEYS) do place[key] = i end

	-- CallbackRegistry.lua:115-140, 180-215: one callback for each owner, and between owners no order.
	local last = pad.callbacks or "first"
	assert(last == "first" or last == "last", "no such order of callbacks: " .. tostring(last))
	last = last == "last"
	local function register(list, fn, owner, ...)
		assert(type(fn) == "function" and owner ~= nil, "a callback needs a function and an owner")
		for i = #list, 1, -1 do if list[i].owner == owner then table.remove(list, i) end end
		list[#list + 1] = { fn = fn, owner = owner, addon = origin(getinfo(fn, "S").source) == "addon", count = select("#", ...), ... }
	end
	-- Our own functions are part of the game here, the others are not.
	local function tell(list)
		for pass = 1, 2 do
			for _, one in ipairs({ unpack(list) }) do
				if one.addon and (pass == 2) == last then
					theirs(one.fn, one.owner, unpack(one, 1, one.count))
				elseif not one.addon and (pass == 1) == last then
					one.fn(one.owner, unpack(one, 1, one.count))
				end
			end
		end
	end

	local set, listeners = pad.icons or "Generic", {}
	assert(SIGNS[set], "no such controller: " .. tostring(set))
	local manager = guard(env.CreateFrame("Frame", "InputDeviceIconSetManager"))
	function manager:GetActiveInputDeviceIconSet() return set end
	-- The function itself is kept, so a hook on its name comes too late (InputDeviceIconSetManager.lua, spec 4.3).
	function manager:RegisterActiveInputDeviceIconSetUpdatedCallback(fn, owner, ...) register(listeners, fn, owner, ...) end

	-- InputIconTexture.lua:596-795. Of a long press only that its pictures come.
	local USABLE = { Pressable = 1, Focused = 4, Disabled = 5 }
	local function inputIcon(parent, key, button, width)
		local f = frame(parent, key, width or 24, width or 24)
		f.mappedButtonKey, f.useDropShadow = env[button], true
		f.textureStateTextures = {}
		for i, part in ipairs(PARTS) do f.textureStateTextures[i] = picture(f, part, nil, "ARTWORK", 0, true) end
		for _, part in ipairs(HOLDING) do picture(f, part, "gamepad-press&hold-" .. part, "ARTWORK", 0, true) end
		-- The glow gets its opacity from an animation, which writes past SetAlpha.
		local glowing = { at = f.LoadBarGlow, from = 0, to = 1, length = 0.5, final = true }
		function f:RefreshIconTextures()
			local signs, at = SIGNS[set], place[self.mappedButtonKey]
			for i, texture in ipairs(self.textureStateTextures) do
				texture:SetAtlas(at and signs[1] .. signs[2][at] .. "-" .. signs[3][i] or "gamepad-symbols-plus")
				-- ApplyTextureLayout: only signs of 76x75 reach out. Which are that large is in the atlas, not in the code.
				texture:ClearAllPoints()
				if pad.large == false or not at then texture:SetAllPoints(self) else spread(texture, 5) end
			end
			for _, part in ipairs(HOLDING) do self[part]:SetShown(self.isHoldAction or false) end
			if self.isHoldAction then play(glowing) end
		end
		function f:SetIsHoldAction(on) self.isHoldAction = on; self:RefreshIconTextures() end
		function f:SetInputKey(wanted) assert(place[wanted] or wanted == "PLUS", "no such key: " .. tostring(wanted)); self.mappedButtonKey = wanted; self:RefreshIconTextures() end
		function f:SetTextureState(state)
			if self.textureState == state or self.usableState ~= "Pressable" and state ~= USABLE[self.usableState] then return end
			if self.textureState then self.textureStateTextures[self.textureState]:Hide() end
			self.textureStateTextures[state]:Show()
			self.textureState = state
		end
		function f:SetUsableState(state)
			if self.usableState == state then return end
			self.usableState = state
			self:SetTextureState(USABLE[state])
		end
		function f:SetPressable() self:SetUsableState("Pressable") end
		function f:SetFocused() self:SetUsableState("Focused") end
		function f:SetDisabled() self:SetUsableState("Disabled") end
		manager:RegisterActiveInputDeviceIconSetUpdatedCallback(f.RefreshIconTextures, f)
		f:RefreshIconTextures()
		f:SetPressable()
		return f
	end
	-- Two signs with a plus between them (InputPrompts.lua:1-20 and .xml:75-101).
	local function twoIcons(parent, key, first, second)
		local f = frame(parent, key, 72, 24)
		inputIcon(f, "InputIcon1", first):SetPoint("LEFT")
		-- The plus is such a sign, too (InputPrompts.lua:130).
		local plus = inputIcon(f, "IconDivider1", "GAMEPAD_PROMPT_DIVIDER_PLUS", 16)
		plus:SetPoint("LEFT", f.InputIcon1, "RIGHT", 4, 0)
		inputIcon(f, "InputIcon2", second):SetPoint("LEFT", plus, "RIGHT", 4, 0)
		f.InputIcons = { f.InputIcon1, f.InputIcon2 }
		for _, what in ipairs({ "SetPressable", "SetFocused", "SetDisabled" }) do
			f[what] = function(self) for _, icon in ipairs(self.InputIcons) do icon[what](icon) end end
		end
		return f
	end

	-- -----------------------------------------------------------------------
	-- One button (GP/ActionBarButton.lua and .xml, ActionButtonTemplate.xml)
	-- -----------------------------------------------------------------------

	local api = env.C_ActionBar
	local pushed, buttons, pulses, effects, home = {}, {}, {}, {}, {}
	-- GP/ActionBarButton.lua:43-83. The square ones are the same for every controller.
	local SQUARE = { "dpadleft", "dpadup", "dpadright", "dpaddown" }
	local ROUND = { Generic = { "xbox-x", "xbox-y", "xbox-b", "xbox-a" }, Letters = { "xbox-x", "xbox-y", "xbox-b", "xbox-a" },
		Reverse = { "xbox-y", "xbox-x", "xbox-a", "xbox-b" }, Shapes = { "ps-square", "ps-triangle", "ps-circle", "ps-cross" } }
	-- How much larger glow, fill, mask of the fill and mask of the end are than the button (:209-225).
	local CAST = { Circle = { small = { -6, -6, -6, 2 }, large = { -8, -8, -6, 3 } }, Square = { small = { -4, -4, 10, 11 }, large = { -6, -6, 10, 17 } } }

	local Button = {}
	function Button:UpdateEmptySlotBackgroundTexture()
		local i = self.buttonIndexOnActionBar
		if self.activeButtonShape == "Square" then
			self.SlotArt:SetAtlas(SQUARE[i] and "gamepad-actionbar-squareslot-generic-" .. SQUARE[i] .. "-normal")
		else
			local sign = ROUND[manager:GetActiveInputDeviceIconSet()][i - 4]
			self.SlotArt:SetAtlas(sign and "gamepad-actionbar-circleslot-" .. sign .. "-normal")
		end
	end
	local function shape(self, kind, border, inset, interrupt, corners)
		local slot = "gamepad-actionbar-" .. kind:lower() .. "slot-"
		self.IconMask:Hide()
		self.CircleMask:SetShown(kind == "Circle")
		self.CircleShadow:SetShown(kind == "Circle")
		self.SquareMask:SetShown(kind == "Square")
		self.SquareShadow:SetShown(kind == "Square")
		self.activeButtonShape = kind
		self:UpdateEmptySlotBackgroundTexture()
		self:SetNormalAtlas(slot .. "border-normal")
		self:SetPushedAtlas(slot .. "border-pressed")
		self.HighlightTexture:SetAtlas(slot .. "border-hover")
		self:SetCheckedTexture(slot .. "border-selected")
		-- The game leaves the square one alone.
		if kind == "Circle" then self.cooldown:SetSwipeTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
		self.SpellHighlightTexture:SetAtlas(slot .. "border-hover")
		self.Border:SetAtlas(border)
		self.TargetReticleAnimFrame.Base:SetAtlas(slot .. "aoetarget")
		self.TargetReticleAnimFrame.Mask:SetAtlas(slot .. "aoetarget-mask")
		self.InterruptDisplay.Base.Base:SetAtlas(slot .. "interrupt")
		self.InterruptDisplay.Highlight.Mask:SetAtlas(slot .. (kind == "Circle" and "interrupt-mask" or "interrupt_mask"))
		local base, highlight = self.InterruptDisplay.Base, self.InterruptDisplay.Highlight
		base:ClearAllPoints()
		spread(base, -inset)
		highlight.Mask:ClearAllPoints()
		spread(highlight.Mask, interrupt)
		self:UpdateInterruptHighlightAnimAnchors()
		self.AutoCastOverlay.Corners:SetAtlas(slot .. "petautocastcorners")
		self.AutoCastOverlay.Corners:ClearAllPoints()
		spread(self.AutoCastOverlay.Corners, -corners)
		self.AutoCastOverlay.Mask:SetAtlas(slot .. "petautocast-mask")
	end
	function Button:SetShapeToCircle() shape(self, "Circle", "gamepad-actionbar-circleslot-iconframe-border", 3, 3, 3) end
	function Button:SetShapeToSquare() shape(self, "Square", "UI-HUD-ActionBar-IconFrame-Border", 1, 4, 4) end
	function Button:IsCollapsed() return self.collapsed end
	local function follow(self)
		self:UpdateCastingAnimSizeAndPositioning(self.isCastingAnimFillingFromRight)
		self:UpdateInterruptHighlightAnimAnchors()
		self:UpdateAutoCastAnchors()
	end
	function Button:Collapse() self.collapsed = true; follow(self) end
	function Button:Expand() self.collapsed = false; follow(self) end
	function Button:UpdateInterruptHighlightAnimAnchors() self.InterruptDisplay.Highlight.HighlightTexture:SetPoint("CENTER", 0, self:GetHeight()) end
	function Button:UpdateAutoCastAnchors()
		self.AutoCastOverlay.Mask:ClearAllPoints()
		spread(self.AutoCastOverlay.Mask, self.collapsed and 2 or 4)
	end
	function Button:UpdateCastingAnimSizeAndPositioning(fromRight)
		local by = CAST[self.activeButtonShape][self:IsCollapsed() and "small" or "large"]
		local width, height = self:GetSize()
		local fill, burst = self.SpellCastAnimFrame.Fill, self.SpellCastAnimFrame.EndBurst
		for i, part in ipairs({ fill.InnerGlowTexture, fill.CastFill, fill.FillMask, burst.EndMask }) do
			part:SetPoint("CENTER", self, i == 2 and (fromRight and width or -width) or 0, 0)
			part:SetSize(width + by[i], height + by[i])
		end
	end
	function Button:SetupCastingAnim(_, channel)
		local round, what = self.activeButtonShape == "Circle", channel and "channel" or "casting"
		local slot, fill, burst = "gamepad-actionbar-" .. self.activeButtonShape:lower() .. "slot-", self.SpellCastAnimFrame.Fill, self.SpellCastAnimFrame.EndBurst
		fill.InnerGlowTexture:SetAtlas(slot .. what)
		fill.CastFill:SetAtlas("gamepad-hud-actionbar-" .. (channel and "channel" or "cast") .. "-fill")
		fill.FillMask:SetAtlas(round and "CircleMask" or "UI-HUD-ActionBar-IconFrame-Mask")
		burst.GlowRing:SetAtlas("gamepad-hud-actionbar-" .. what .. "-complete-glow")
		burst.EndMask:SetAtlas(slot .. "castend-mask")
		self:UpdateCastingAnimSizeAndPositioning(channel)
		self.isCastingAnimFillingFromRight = channel
	end
	-- Blizzard_Flyout/Flyout.lua:45-190 with the changes in GP/ActionBarButton.lua:690-785. radians: where an open wheel is.
	function Button:UpdateArrowShown() self.Arrow:SetShown(self.popup ~= nil) end
	function Button:UpdateArrowTexture() self.Arrow:SetAtlas("UI-HUD-ActionBar-Flyout" .. (self.isDown and "-Down" or "")) end
	function Button:UpdateArrowPosition()
		self.Arrow:ClearAllPoints()
		if self.popup == "open" then
			local reach, at = self:GetWidth() / 2 + 2, self.flyoutArrowAngleRads
			self.Arrow:SetPoint("CENTER", math.sin(at) * reach, math.cos(at) * reach)
		else
			self.Arrow:SetPoint("TOP", 0, 4)
		end
	end
	function Button:SetArrowRotationRadians(radians)
		self.flyoutArrowAngleRads = radians
		self:UpdateArrowPosition()
		self.Arrow:SetRotation(-radians)
	end
	function Button:ApplyPressedStyle(down)
		self.isDown = down
		self:UpdateArrowTexture()
		if self.clickedUsingMouse and down then return end
		if self.ApplyExtraButtonStylesForState then self:ApplyExtraButtonStylesForState(down and "PUSHED" or "NORMAL") end
	end
	function Button:SetButtonIndexOnActionBar(i) self.buttonIndexOnActionBar = i end
	function Button:SetActionBarParent(bar) self.parentActionBar = bar end
	function Button:GetActionBarParent() return self.parentActionBar end
	function Button:SetGamepadPageUnitSlotID(id) self.pageUnitSlotID = id end
	function Button:GetGamepadPageUnitSlotID() return self.pageUnitSlotID end
	-- The four states a click goes through are the button's own, not fields.
	function Button:SetButtonState(state) assert(state == "NORMAL" or state == "PUSHED" or state == "DISABLED", "bad state"); pushed[self] = state end
	function Button:GetButtonState() return pushed[self] or "NORMAL" end
	function Button:SetNormalAtlas(atlas) self:GetNormalTexture():SetAtlas(atlas) end
	function Button:SetPushedAtlas(atlas) self:GetPushedTexture():SetAtlas(atlas) end
	function Button:SetHighlightAtlas(atlas) self:GetHighlightTexture():SetAtlas(atlas) end

	-- What the button shows of its action (Blizzard_ActionBar/Shared/ActionButton.lua:571-733).
	function Button:HasAction() return (self:GetID() or 0) > 0 and not self.isGamepadPossessBarButton and api.HasAction(self:GetID()) or false end
	function Button:UpdateState()
		local slot = self:GetID()
		self:SetChecked(self:HasAction() and (api.IsCurrentAction(slot) or api.IsAutoRepeatAction(slot)))
	end
	function Button:UpdateFlash()
		local flash = self:HasAction() and api.IsAttackAction(self:GetID()) and api.IsCurrentAction(self:GetID())
		self.Flash:SetShown(flash)
		if flash then self:GetCheckedTexture():SetAlpha(1) end
		local pet = self:HasAction() and client.actions[self:GetID()].pet
		self.AutoCastOverlay:SetShown(pet and true or false)
		self.AutoCastOverlay.Shine:SetShown(pet == "on")
	end
	-- Equipped, new, spell highlight and locked by the level (ActionButton.lua:609-684, 743).
	function Button:UpdateMarks()
		local action = self:HasAction() and client.actions[self:GetID()] or {}
		if action.equipped then self.Border:SetVertexColor(0, 1, 0, 0.5) end
		self.Border:SetShown(action.equipped or false)
		self.NewActionTexture:SetShown(action.fresh or false)
		self.LevelLinkLockIcon:SetShown(action.locked or false)
		self.SpellHighlightTexture:SetShown(action.marked or false)
		local pulse = pulses[self]
		if not action.marked then stop(pulse) elseif not moving(pulse.at) then play(pulse) end
	end
	function Button:UpdateCooldown()
		local slot = self:GetID()
		if self:HasAction() then
			self.cooldown:SetCooldownFromDurationObject(api.GetActionCooldownDuration(slot))
			self.chargeCooldown:SetCooldownFromDurationObject(api.GetActionChargeDuration(slot))
			self.lossOfControlCooldown:SetCooldownFromDurationObject({ of = client.actions[slot].control })
		else
			for _, key in ipairs({ "cooldown", "chargeCooldown", "lossOfControlCooldown" }) do self[key]:Clear() end
		end
	end

	-- Casts, aiming at the ground and interrupts (ActionButton.lua:1200-1290, 1772-1880, 1525).
	function Button:ClearReticle() if self.TargetReticleAnimFrame:IsShown() then self.TargetReticleAnimFrame:Hide() end end
	function Button:ClearInterruptDisplay()
		if self.InterruptDisplay:IsShown() then stop(effects[self].interrupt); self.InterruptDisplay:Hide() end
	end
	function Button:PlaySpellCastAnim(kind)
		self.cooldown:SetSwipeColor(0, 0, 0, 0)
		self:ClearInterruptDisplay()
		self:ClearReticle()
		local cast = self.SpellCastAnimFrame
		stop(effects[self].burst)
		cast.EndBurst:Hide()
		cast.Fill.CastFill:ClearAllPoints()
		cast:SetupAnimAtlases(kind == "channel")
		cast:Show()
		self.actionButtonCastType = kind
	end
	function Button:StopSpellCastAnim(force)
		self:ClearReticle()
		if not self.actionButtonCastType then return end
		self.actionButtonCastType = nil
		if force then
			stop(effects[self].burst)
			self.SpellCastAnimFrame:Hide()
		else
			self.SpellCastAnimFrame.EndBurst:Show()
			play(effects[self].burst)
		end
	end
	function Button:PlaySpellInterruptedAnim()
		self:StopSpellCastAnim(true)
		self:ClearInterruptDisplay()
		self.InterruptDisplay:Show()
		play(effects[self].interrupt)
	end
	function Button:UpdateUsable()
		if not self:HasAction() then return end
		local usable, noMana = api.IsUsableAction(self:GetID())
		if usable then self.icon:SetVertexColor(1, 1, 1) elseif noMana then self.icon:SetVertexColor(0.5, 0.5, 1) else self.icon:SetVertexColor(0.4, 0.4, 0.4) end
	end
	-- GP/ActionBarButton.lua:534-568
	function Button:RefreshRange(checks, inRange)
		if self.isGamepadPossessBarButton and not env.UnitExists("target") then checks = false end
		self.RangeIndicator:SetShown(checks)
		if checks then self.RangeIndicator:SetVertexColor(1, inRange and 1 or 0.1, inRange and 1 or 0.1) end
		if not self.ButtonIcon then return end
		if checks and inRange then self.ButtonIcon:SetPressable() else self.ButtonIcon:SetDisabled() end
	end
	function Button:UpdateCount() self.Count:SetText(self:HasAction() and api.GetActionDisplayCount(self:GetID()) or "") end
	-- The state comes first, then name, picture and number (ActionButton.lua:571-641).
	function Button:Update()
		local slot, has = self:GetID(), self:HasAction()
		self:UpdateCooldown()
		self:UpdateUsable()
		if has then self:UpdateState() else self:SetChecked(false) end
		self:UpdateFlash()
		self:UpdateMarks()
		self.Name:SetText(has and api.GetActionText(slot) or "")
		self.icon:SetShown(has)
		if has then self.icon:SetTexture(api.GetActionTexture(slot)); self:UpdateCount() else self.Count:SetText("") end
	end
	-- Those for a possessed creature have none of the functions above (PetActionBar.lua:368-419).
	local PETLESS, pets = { "UpdateState", "UpdateUsable", "UpdateCount", "Update", "SetArrowRotationRadians" }, {}
	local function updateButtonState(self)
		local pet = pets[self] or {}
		if pet.active then self:GetCheckedTexture():SetAlpha(pet.attack and 0.5 or 1) end
		self:SetChecked(pet.active or false)
		if pet.icon then
			local light = pet.usable == false and 0.4 or 1
			self.icon:SetTexture(pet.icon)
			self.icon:SetVertexColor(light, light, light)
		end
		self.icon:SetShown(pet.icon ~= nil)
	end
	-- ACTION_RANGE_CHECK_UPDATE. The game sends it for the action, so an empty place keeps the sign it has. Not known: whether it is also sent for those.
	local function checkRange(button)
		if not button:HasAction() then return end
		local inRange = api.IsActionInRange(button:GetID())
		if button.ButtonIcon then button:RefreshRange(inRange ~= nil, inRange) end
	end
	-- The first place of the controller's actions comes from the game's own code. 1001 is made up, above every place of the normal bars.
	local FIRST = 1001
	-- GP/ActionBindingUtil.lua: 32 places on a page, of which 5 to 8 are fixed and take none.
	function Button:UpdatePageableGamepadButtonAction(page)
		local id = self.pageUnitSlotID
		self:SetID((id >= 5 and id <= 8) and 0 or FIRST + 28 * (page - 1) + id - 1 - (id > 8 and 4 or 0))
		self:Update()
		checkRange(self)
	end

	local function newButton(parent, key, index, pet)
		local b = frame(parent, key, 45, 45, "CheckButton", pet and "SecureFrameTemplate" or "SecureActionButtonTemplate")
		buttons[#buttons + 1] = b
		for method, fn in pairs(Button) do b[method] = fn end
		if pet then
			for _, method in ipairs(PETLESS) do b[method] = nil end
			b.UpdateButtonState = updateButtonState
		end
		home[b] = { root, group }
		picture(b, "icon", nil, "BACKGROUND").painted = { 1, 1, 1 }
		picture(b, "SlotBackground", "UI-HUD-ActionBar-IconFrame-Background", "BACKGROUND", 0, true)
		picture(b, "SlotArt", "ui-hud-actionbar-iconframe-slot", "BACKGROUND")
		picture(b, "SpecialActionIcon", nil, "BACKGROUND", 0, true):SetTexture("Interface\\Cursor\\Interact")
		picture(b, "Flash", "UI-HUD-ActionBar-IconFrame-Flash", "ARTWORK", 1, true)
		picture(b, "Border", "UI-HUD-ActionBar-IconFrame-Border", "OVERLAY", 0, true)
		picture(b, "NewActionTexture", "UI-HUD-ActionBar-IconFrame-Mouseover", "OVERLAY", 1, true)
		picture(b, "SpellHighlightTexture", "UI-HUD-ActionBar-IconFrame-Mouseover", "OVERLAY", 1, true):SetAlpha(0.4)
		picture(b, "LevelLinkLockIcon", "QuestSharing-Padlock", "OVERLAY", 1, true)
		local arrow = picture(b, "Arrow", "UI-HUD-ActionBar-Flyout", "ARTWORK", 0, true)
		arrow:ClearAllPoints(); arrow:SetSize(18, 7)
		-- Not known: whether new corners take the turn away. Here they do, because older clients turned a picture by its corners.
		local turned, setCorners = 0, arrow.SetTexCoord
		function arrow:SetRotation(radians) turned = radians end
		function arrow:GetRotation() return turned end
		function arrow:SetTexCoord(...) turned = 0; setCorners(self, ...) end
		-- A picture of an atlas is a part of its file.
		local setAtlas = arrow.SetAtlas
		function arrow:SetAtlas(name) setAtlas(self, name); setCorners(self, 0.25, 0.5, 0.25, 0.5) end
		arrow:SetAtlas("UI-HUD-ActionBar-Flyout")
		-- Those for a possessed creature have no part for wheels (GP/ActionBarButton.lua:1053, 1156).
		if not pet then
			b.flyoutArrowAngleRads = 0
			local lock = picture(b, "PermaboundOverlay", "gamepad-actionbar-circleslot-permabound", "OVERLAY", 0, true)
			lock:SetPoint("TOPLEFT", 3, -2); lock:SetPoint("BOTTOMRIGHT", -2, 3)
		end
		mask(b, "IconMask", "UI-HUD-ActionBar-IconFrame-Mask", { b.icon })
		for _, kind in ipairs({ "Circle", "Square" }) do
			mask(b, kind .. "Mask", kind .. "Mask", { b.icon, b.Flash, b.SpecialActionIcon }, 3):Hide()
			picture(b, kind .. "Shadow", "gamepad-actionbar-" .. kind:lower() .. "slot-dropshadow", "BACKGROUND", -1, true)
			picture(b, kind .. "ShadowFocus", "gamepad-actionbar-focus-bg-" .. (kind == "Circle" and "circ" or "square"), "BACKGROUND", -1, true)
			spread(picture(b, kind .. "GlowFocus", "gamepad-actionbar-fx-" .. (kind == "Circle" and "circglw" or "squareglw"), "OVERLAY", 7, true), kind == "Circle" and 4 or 5)
		end
		-- The four pictures of the state are fields and what the button returns, the same ones.
		for _, kind in ipairs({ "Normal", "Pushed", "Highlight", "Checked" }) do
			b["Set" .. kind .. "Texture"](b, "x")
			local t = b[kind]
			name(t, b, kind .. "Texture")
			arts[#arts + 1], always[t] = { at = t, name = names[t], root = root, group = group }, true
			b[kind .. "Texture"] = masked(t)
		end
		-- A name of an atlas works here too. Its place stays, so only the picture changes.
		function b:SetCheckedTexture(file)
			if file and not file:find("[\\/]") then self.Checked:SetAtlas(file) else self.Checked:SetTexture(file) end
		end
		local title = words(b, "Name")
		title:SetSize(36, 10); title:SetPoint("BOTTOM", 0, 2)
		local range = words(b, "RangeIndicator")
		range:SetSize(32, 10); range:SetPoint("CENTER", 10, 10); range:Hide()

		local over = frame(b, "TextOverlayContainer")
		over:SetAllPoints(b); over:SetFrameLevel(500)
		b.HotKey, b.Count = words(over, "HotKey"), words(over, "Count")
		b.HotKey:SetPoint("TOPRIGHT", -5, -5)
		b.Count:SetPoint("BOTTOMRIGHT", -5, 5)
		-- useParentLevel in the game's templates.
		local function level(f) f:SetFrameLevel(f:GetParent():GetFrameLevel()); return f end
		for key, inset in pairs({ cooldown = 3, lossOfControlCooldown = 3, chargeCooldown = 2 }) do
			local c = level(frame(b, key, nil, nil, "Cooldown"))
			c:SetPoint("TOPLEFT", b.icon, "TOPLEFT", inset, -inset); c:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -inset, inset)
			guard(c.numbers)
			c.swipeAlpha = 0.64
			-- The documents ask for a color, but the game itself gives none. What color it has then is not known: here the old one stays.
			function c:SetSwipeTexture(file, red, green, blue, alpha)
				assert(file and (red and green and blue and alpha or byGame()), "SetSwipeTexture needs a color")
				stores[self].swipe = file
				if red then self:SetSwipeColor(red, green, blue, alpha) end
			end
			function c:SetSwipeColor(red, green, blue, alpha)
				assert(red and green and blue)
				stores[self].swipeColor, stores[self].swipeAlpha = { red, green, blue }, alpha or 1
			end
			function c:SetDrawEdge(on) stores[self].edge = on end
		end
		b.lossOfControlCooldown.edge = true
		arts[#arts + 1] = { at = b.cooldown, name = names[b.cooldown], root = root, group = group, swipe = true }
		arts[#arts + 1] = { at = b.lossOfControlCooldown, name = names[b.lossOfControlCooldown], root = root, group = group, edge = true }

		-- Pet, cast, interrupt and aiming at the ground. All hidden until the game needs them.
		local function layer(of, key, higher)
			local f = frame(of, key)
			f:SetAllPoints(of)
			return higher and f or level(f)
		end
		local auto = layer(b, "AutoCastOverlay", true)
		picture(auto, "Corners", nil, "OVERLAY", 1); picture(auto, "Shine", "gamepad-actionbar-petautocast-ants", "OVERLAY")
		mask(auto, "Mask", "UI-HUD-ActionBar-PetAutoCast-Mask", { auto.Shine })
		local display = layer(b, "InterruptDisplay")
		local base, highlight = layer(display, "Base"), layer(display, "Highlight")
		picture(base, "Base")
		local flash = picture(highlight, "HighlightTexture", "gamepad-actionbar-interrupt-overlayglow")
		flash:ClearAllPoints(); flash:SetPoint("CENTER")
		mask(highlight, "Mask", "x", { flash })
		local cast = layer(b, "SpellCastAnimFrame")
		local fill, burst = layer(cast, "Fill"), layer(cast, "EndBurst")
		for _, key in ipairs({ "InnerGlowTexture", "CastFill" }) do picture(fill, key):ClearAllPoints() end
		mask(fill, "FillMask", "x", { fill.CastFill }):ClearAllPoints()
		picture(burst, "GlowRing")
		mask(burst, "EndMask", "x", { burst.GlowRing }):ClearAllPoints()
		local aim = layer(b, "TargetReticleAnimFrame")
		picture(aim, "Base", nil, "OVERLAY", 2)
		spread(picture(aim, "Highlight", "gamepad-actionbar-targeting-overlayglow", "OVERLAY", 3), 7)
		spread(mask(aim, "Mask", "x", { aim.Highlight }), 5)
		for _, f in ipairs({ auto, display, cast, aim }) do f:Hide() end
		layer(b, "CooldownFlash", true):SetAlpha(0)

		burst:Hide()
		cast:SetScript("OnHide", function(self)
			local parent = self:GetParent()
			parent:ClearReticle()
			parent.cooldown:SetSwipeColor(0, 0, 0, 1)
			parent:UpdateCooldown()
		end)
		pulses[b] = { at = b.SpellHighlightTexture, from = 0, to = 1, length = 0.35, loop = true }
		effects[b] = { burst = { length = 0.5, done = function() cast:Hide() end },
			interrupt = { at = base.Base, from = 1, to = 0, delay = 1, length = 0.25, done = function() display:Hide() end } }

		-- OnLoad
		b.buttonIndexOnActionBar, b.activeButtonShape, b.collapsed = index or 1, "Square", false
		b.isGamepadPossessBarButton = pet
		b:SetID(0)
		b:SetShapeToSquare()
		b:UpdateArrowPosition()
		-- The function itself is kept (GP/ActionBarButton.lua:478), so a hook on the button's own name comes too late.
		local setup = b.SetupCastingAnim
		function cast:SetupAnimAtlases(channel) setup(b, self, channel) end
		b:SetupCastingAnim(nil, false)
		return b
	end

	-- -----------------------------------------------------------------------
	-- Clusters (GP/ActionBar.lua, ActionBarStyles.lua, ActionBarTemplates.xml)
	-- -----------------------------------------------------------------------

	-- ActionBarStyles.lua:180-195
	local PLACES = {
		small = { Left = { { -92, 0 }, { -58, 17 }, { -24, 0 }, { -58, -17 } }, Right = { { 25, 0 }, { 55, 18 }, { 85, 0 }, { 55, -18 } } },
		large = { Left = { { -119, 0 }, { -75, 23 }, { -31, 0 }, { -75, -23 } }, Right = { { 32, 0 }, { 70, 23 }, { 108, 0 }, { 70, -23 } } },
	}
	local STYLE = { Left = { method = "SetShapeToSquare", small = 32, large = 40, shadow = "SquareShadow" }, Right = { method = "SetShapeToCircle", small = 30, large = 38, shadow = "CircleShadow" } }

	-- GamepadActionBarStyleUtil.ApplyExtraButtonStyles: a pressed button is 4 smaller and 2 lower, but a large one keeps its size.
	local function applyExtraButtonStyles(button, state, size, style, bar, x, y)
		local width = style[size]
		if state == "PUSHED" then
			y = y - 2
			if size == "small" then width = width - 4 end
		end
		button[style.method](button)
		button:SetSize(width, width)
		button:ClearAllPoints()
		button:SetPoint("CENTER", bar, "CENTER", x, y)
		button[size == "large" and "Expand" or "Collapse"](button)
	end
	local function applyButtons(bar, size)
		for i = 1, 4 do
			for _, side in ipairs(GROUPS) do
				local button, at, style = bar[side]["ActionButton" .. i], PLACES[size][side][i], STYLE[side]
				button.ApplyExtraButtonStylesForState = function(self, state) applyExtraButtonStyles(self, state, size, style, bar, at[1], at[2]) end
				button:ApplyExtraButtonStylesForState(button:GetButtonState())
			end
			if size == "small" then
				for _, side in ipairs(GROUPS) do
					local button, shadow = bar[side]["ActionButton" .. i], STYLE[side].shadow
					button[shadow]:Show()
					button[shadow .. "Focus"]:Hide()
					spread(button[shadow], 4)
				end
			end
		end
	end
	local function applySigns(bar)
		for i = 1, 4 do
			for _, side in ipairs(GROUPS) do
				local sign = bar[side]["ActionButton" .. i].ButtonIcon
				sign:ClearAllPoints()
				sign:SetSize(15, 15)
				if side == "Left" then sign:SetPoint("TOPRIGHT", -1, -1) else sign:SetPoint("TOPRIGHT", 0, -3) end
			end
		end
	end
	local function applyMark(bar, size, up)
		bar.IdentifierIcon:SetSize(size, size)
		bar.IdentifierIcon:ClearAllPoints()
		bar.IdentifierIcon:SetPoint("CENTER", bar, "CENTER", 0, up)
	end
	-- ActionBarFocusFX.lua, Start and Stop, and the animations in ActionBarButton.xml and ActionBarTemplates.xml.
	-- When its time is over a sequence still counts as playing, so growing again does nothing before the cluster has shrunk.
	-- make: InitAnimations, which also makes the glows of a trigger that are not there yet.
	local function sequence(make)
		local s, timer, list = { playing = false }, nil, make()
		function s.stop(looping)
			stop(timer)
			for _, one in ipairs(list) do stop(one.anim); if one.stop then one.stop(looping) end end
			s.playing = looping or false
		end
		timer = { length = 1, done = function() s.stop(true) end }
		function s.start(wanted)
			s.playing, timer.length = true, 0
			for _, one in ipairs(wanted and list or {}) do
				timer.length = math.max(timer.length, one.anim.length)
				if one.show then one.show:Show() end
				play(one.anim)
			end
			if timer.length > 0 then play(timer) else s.stop() end
		end
		function s.again()
			if s.playing then s.stop(false) end
			list = make()
		end
		return s
	end
	-- AnimStyleFactory: the glows of a trigger are made on demand, and whoever is first makes them.
	local function onGround(make, ...)
		local oldRoot, oldGroup = root, group
		root, group = nil, "around"
		local made = make(...)
		root, group = oldRoot, oldGroup
		return made
	end
	local function glowTop(icon)
		local side = icon.mappedButtonKey == env.GAMEPAD_TRIGGER_LEFT and "L" or "R"
		local top = frame(icon, "animatedGlowTop", 62, 62)
		top:SetPoint("CENTER"); top:SetFrameLevel(6)
		picture(top, "GlowTopTexture", nil, "OVERLAY")
		local function refresh(self) self.GlowTopTexture:SetAtlas("gamepad-actionbar-fx-trigger" .. side .. "-top" .. (set == "Shapes" and "-ps" or set == "Reverse" and "-switch" or "")) end
		manager:RegisterActiveInputDeviceIconSetUpdatedCallback(refresh, top)
		refresh(top)
		top:Hide()
		return top
	end
	local function glowBottom(icon)
		local bottom = frame(icon, "animatedGlowBottom", 88, 88)
		bottom:SetPoint("CENTER"); bottom:SetFrameLevel(1)
		picture(bottom, "GlowBottomTexture", "gamepad-actionbar-fx-trigger-behind", "BACKGROUND")
		bottom:Hide()
		return bottom
	end
	local function modifiers(bar) return bar.modifierIcon and (bar.modifierIcon.InputIcons or { bar.modifierIcon }) or {} end
	local function growing(bar)
		return sequence(function()
			local list = {}
			for _, icon in ipairs(modifiers(bar)) do
				local top, bottom = icon.animatedGlowTop or onGround(glowTop, icon), icon.animatedGlowBottom or onGround(glowBottom, icon)
				list[#list + 1] = { anim = { at = top.GlowTopTexture, from = 1, to = 0, length = 0.3, final = true }, show = top, stop = function() top:Hide() end }
				list[#list + 1] = { anim = { at = bottom.GlowBottomTexture, from = 0.7, to = 0.2, length = 0.5, final = true }, show = bottom,
					stop = function(looping) if not looping then bottom:Hide() end end }
			end
			for i = 1, 4 do
				for _, side in ipairs(GROUPS) do
					list[#list + 1] = { anim = { at = bar[side]["ActionButton" .. i][STYLE[side].shadow .. "Focus"], from = 1, to = 0.4, length = 0.33, final = true } }
				end
			end
			return list
		end)
	end
	local function shrinking(bar)
		return sequence(function()
			local list = {}
			for _, icon in ipairs(modifiers(bar)) do
				local bottom = icon.animatedGlowBottom or onGround(glowBottom, icon)
				list[#list + 1] = { anim = { at = bottom.GlowBottomTexture, from = 0.2, to = 0, length = 0.33, final = true }, show = bottom, stop = function() bottom:Hide() end }
			end
			return list
		end)
	end

	local Bar, main = {}, nil
	-- GP/ActionBar.lua:380-410
	function Bar:SetExpandSequence(made) self.expandSequence = made end
	function Bar:SetCollapseSequence(made) self.collapseSequence = made end
	function Bar:ReinitializeSequences()
		if self.collapseSequence then self.collapseSequence.again() end
		if self.expandSequence then self.expandSequence.again() end
	end
	function Bar:ExpandActionButtons()
		self:SetSize(266, 86)
		self.LeftButtonFrame:Hide(); self.RightButtonFrame:Hide()
		applyButtons(self, "large")
		if self.BackgroundWatermark then
			self.BackgroundWatermark:SetSize(250, 115)
			self.BackgroundWatermark:SetPoint("CENTER", self, "CENTER", 0, -10)
		end
		if self.collapseSequence and self.collapseSequence.playing then self.collapseSequence.stop() end
		if not self.expandSequence then self:SetExpandSequence(growing(self)) end
		if not self.expandSequence.playing then self.expandSequence.start(main.showHighlight) end
		applySigns(self)
		for i = 1, 4 do
			for _, side in ipairs(GROUPS) do
				local button, shadow = self[side]["ActionButton" .. i], STYLE[side].shadow
				spread(button.CheckedTexture, 4)
				button[shadow]:Hide()
				button[shadow .. "Focus"]:Show()
				spread(button[shadow .. "Focus"], 13)
			end
		end
		applyMark(self, 35, 48)
		if self.modifierIcon then self.modifierIcon:SetFocused() end
	end
	function Bar:CollapseActionButtons()
		self:SetSize(208, 68)
		self.LeftButtonFrame:Hide(); self.RightButtonFrame:Hide()
		applyButtons(self, "small")
		applyMark(self, 30, 38)
		if self.BackgroundWatermark then
			self.BackgroundWatermark:SetSize(210, 92)
			self.BackgroundWatermark:SetPoint("CENTER", self, "CENTER", 0, -10)
		end
		if self.modifierIcon then self.modifierIcon:SetPressable() end
		if self.expandSequence and self.expandSequence.playing then self.expandSequence.stop() end
		if not self.collapseSequence then self:SetCollapseSequence(shrinking(self)) end
		if not self.collapseSequence.playing then self.collapseSequence.start(main.showHighlight) end
		applySigns(self)
		for _, button in ipairs(self.actionButtons) do
			if button:IsEnabled() then button:SetButtonState("NORMAL") end
		end
	end
	function Bar:ShowButtonIcons() for _, button in ipairs(self.actionButtons) do button.ButtonIcon:Show() end end
	function Bar:HideButtonIcons() for _, button in ipairs(self.actionButtons) do button.ButtonIcon:Hide() end end
	-- Makes a function at each call, as the game does (InputBindingManager.lua:52-64).
	function Bar:IsActionBarUsable()
		local function all() return not main.windowOpen end
		return all()
	end
	function Bar:ShowHighlight()
		if not self:IsActionBarUsable() then return end
		if main.showButtonIcons then self:ShowButtonIcons() else self:HideButtonIcons() end
		self:SetFrameLevel(5)
		self.BackgroundFocus:SetShown(main.showHighlight)
		if main.shouldExpand then
			self:ExpandActionButtons()
			self.actionBarScaledUp = true
		elseif self.actionBarScaledUp then
			self:CollapseActionButtons()
			self.actionBarScaledUp = false
		end
	end
	function Bar:HideHighlight()
		self:HideButtonIcons()
		self:SetFrameLevel(4)
		if self.BackgroundFocus:IsShown() then self.BackgroundFocus:Hide() end
		if self.actionBarScaledUp then
			self:CollapseActionButtons()
			self.actionBarScaledUp = false
		end
		self.LeftButtonFrame:Hide(); self.RightButtonFrame:Hide()
	end
	function Bar:GetActionButtonByIndex(i) return self.actionButtons[i] end
	function Bar:IsBarEmpty()
		for _, button in ipairs(self.actionButtons) do
			local id = button:GetGamepadPageUnitSlotID()
			if id and id >= 5 and id <= 8 or button:HasAction() then return false end
		end
		return true
	end
	-- A cluster that takes the place of another one (GP/GamepadOverrideBarMixin.lua, TargetActionBars/StaticOverrideActionBar.lua). Not for the one of the stances.
	local instead = {}
	function Bar:RefreshActionBarVisibility()
		for _, other in pairs(instead) do if other == self then return self:Show() end end
		self:SetShown(not instead[self] and self.supportsActionButtonPaging and (main.showEmptyBars or not self:IsBarEmpty()))
	end
	function Bar:UpdateDisplayedActionsToPageUnitCurrentPage()
		if not self.supportsActionButtonPaging then return end
		for _, button in ipairs(self.actionButtons) do button:UpdatePageableGamepadButtonAction(self.pagingUnitOwner:GetCurrentPage()) end
	end
	function Bar:UpdateActionButtonsStateAndFlash()
		for _, button in ipairs(self.actionButtons) do
			if button.UpdateButtonState then button:UpdateButtonState() else button:UpdateFlash(); button:UpdateState() end
		end
	end
	function Bar:UpdateButtonsEmptySlotBackgroundTexture() for _, button in ipairs(self.actionButtons) do button:UpdateEmptySlotBackgroundTexture() end end

	-- The clusters lie in LOW (frameStrata in ActionBarTemplates.xml). Here a stratum comes from the parent, so the whole frame gets it.
	main = env.CreateFrame("Frame", "GamepadMainActionBarFrame", env.UIParent)
	guard(main)
	main:SetFrameStrata("LOW")
	main:SetSize(656, 202)
	-- EditModePresetLayouts.lua:1272-1286
	main:SetPoint("BOTTOM", env.UIParent, "BOTTOM", pad.x or 0, pad.y or 110)
	-- In the units of the game's scale, as in the game. client.padAt moves it as Edit Mode does.
	local at = { pad.x or 0, pad.y or 110 }
	function main:GetEffectiveScale() return pad.scale or 1 end
	function main:GetCenter()
		return env.UIParent:GetWidth() / 2 / (pad.scale or 1) + at[1], at[2] + 101
	end
	function client:padAt(x, y) at[1], at[2] = x, y end
	main.useCompactLayout, main.showEmptyBars, main.showButtonIcons = pad.compact or false, pad.empty ~= false, pad.prompts or false
	main.showHighlight, main.shouldExpand = pad.highlight ~= false, true
	local unit = frame(main, "PageUnit", 656, 202)
	unit:SetPoint("CENTER")
	env.GamepadMainActionBarFramePageUnit = unit
	local ANCHORS = { Top = { 0, 58 }, Left = { -195, 0 }, Right = { 195, 0 }, Bottom = { 0, -58 } }
	for side, at in pairs(ANCHORS) do frame(unit, side .. "CenteredAnchor", 50, 50):SetPoint("CENTER", at[1], at[2]) end

	local SIDES = { "LEFT", "TOP", "RIGHT", "BOTTOM" }
	local function newBar(parent, key, called, pet)
		local bar = frame(parent, key, 300, 200)
		names[bar], root, group = called, bar, "bars"
		bar:SetPoint("CENTER")
		for method, fn in pairs(Bar) do bar[method] = fn end
		for _, side in ipairs(GROUPS) do
			local back = picture(bar, side .. "ButtonFrame", pet and "gamepad-actionbar-possessbar-bg" or "gamepad-actionbar-bg", "BACKGROUND", 0, true)
			back:ClearAllPoints(); back:SetSize(153, 156); back:SetPoint("CENTER", side == "Left" and -83 or 83, 0)
		end
		local focus = picture(bar, "BackgroundFocus", "gamepad-actionbar-focus-bg-section", "BACKGROUND", 0, true)
		focus:ClearAllPoints(); focus:SetSize(512, 160); focus:SetPoint("CENTER"); focus:SetAlpha(0.375)
		picture(bar, "IdentifierIcon", pet and "gamepad-actionbar-possess-pet-icon" or nil, "BACKGROUND")
		-- The one for a possessed creature has none (GP/ActionBarTemplates.xml:361, 375-590).
		if not pet then
			local mark = picture(bar, "BackgroundWatermark", "gamepad-actionbar-stance-backing", "BACKGROUND", 0, called ~= "stanceBar")
			mark:ClearAllPoints(); mark:SetPoint("CENTER")
		end
		bar.actionButtons = {}
		for s, side in ipairs(GROUPS) do
			frame(bar, side, 256, 128):SetPoint(side:upper())
			for i = 1, 4 do
				local button = newButton(bar[side], "ActionButton" .. i, (s - 1) * 4 + i, pet)
				button:SetPoint("CENTER")
				bar.actionButtons[(s - 1) * 4 + i] = button
				inputIcon(button, "ButtonIcon", "GAMEPAD_" .. (side == "Left" and "DPAD_" or "FACE_") .. SIDES[i], 20)
				button:SetActionBarParent(bar)
				button:SetAttribute("showgrid", 1)
				button.HotKey:Hide()
				button.HotKey.Show = function() end
			end
		end
		bar.supportsActionButtonPaging, bar.pagingUnitOwner = false, unit
		root, group = nil, nil
		return bar
	end
	-- GP/PageUnit.lua: SetupActionBarReferences
	local bars = {}
	unit.actionBars = bars
	bars.topBar = newBar(unit.TopCenteredAnchor, "Bar", "topBar")
	bars.leftBar = newBar(unit.LeftCenteredAnchor, "Bar", "leftBar")
	bars.rightBar = newBar(unit.RightCenteredAnchor, "Bar", "rightBar")
	bars.bottomBar = newBar(unit.BottomCenteredAnchor, "Bar", "bottomBar")
	bars.possessBar = newBar(unit.TopCenteredAnchor, "PossessBar", "possessBar", true)
	bars.stanceBar = newBar(unit.TopCenteredAnchor, "StanceBar", "stanceBar")
	for key, called in pairs({ FriendlyTargetingActionBar = "friendlyTargetingBar", HostileTargetingActionBar = "hostileTargetingBar", ShortcutsActionBar = "shortcutsBar" }) do
		bars[called] = newBar(unit, key, called)
		bars[called]:SetParent(unit.TopCenteredAnchor)
		bars[called]:SetPoint("CENTER", unit.TopCenteredAnchor, "CENTER", 0, 0)
		for _, button in ipairs(bars[called].actionButtons) do
			root, group = bars[called], "bars"
			-- A frame over a portrait, or on the button for markers what shows while the next press clears it (GP/TargetActionBars/Shared.lua:53-92).
			picture(button, "IconOverlay", nil, "BACKGROUND", 2, true)
		end
	end
	root, group = nil, nil
	-- GP/GamepadOverrideBarMixin.lua:59-65 and StanceBar.lua:3: without a place there is no parent.
	local places = { possessBar = "Top", stanceBar = pad.stance ~= false and "Top" or nil }
	for _, called in ipairs({ "possessBar", "stanceBar" }) do
		bars[called].UpdateOverrideBarPositioning = function(self)
			self:ClearAllPoints()
			self:SetParent(places[called] and unit[places[called] .. "CenteredAnchor"])
			-- Without a parent the screen counts.
			self:SetPoint("CENTER", self:GetParent() or env.UIParent, "CENTER", 0, 0)
		end
		bars[called]:UpdateOverrideBarPositioning()
	end
	-- GP/TargetActionBars: the assist button of both, and the one to shoot (HostileTargetingActionBar.lua:80-88, 157-229).
	local assisting = false
	local function refreshAssistButton(self)
		local there = assisting or env.UnitExists("targettarget")
		local button = self.faceRightButton
		if there then button.SpecialActionIcon:SetTexture("portrait") end
		button.SpecialActionIcon:SetShown(there)
		button:SetEnabled(there)
		button:SetAlpha(there and 1 or 0.3)
	end
	for _, called in ipairs({ "friendlyTargetingBar", "hostileTargetingBar" }) do
		bars[called].faceRightButton, bars[called].RefreshAssistButton = bars[called].Right.ActionButton3, refreshAssistButton
		bars[called]:RefreshAssistButton()
	end
	local hostile, swapped, shooting = bars.hostileTargetingBar, false, false
	local function ignore() end
	function hostile:ResetFaceLeft()
		if self.prevSetChecked then
			self.faceLeftButton.SetChecked, self.faceLeftButton.UpdateFlash, self.faceLeftButton.UpdateState = self.prevSetChecked, self.prevUpdateFlash, self.prevUpdateState
		end
	end
	function hostile:SetUpFaceLeft()
		local button = self.faceLeftButton
		self.prevSetChecked, self.prevUpdateFlash, self.prevUpdateState = button.SetChecked, button.UpdateFlash, button.UpdateState
		button.SetChecked = ignore
		button.UpdateFlash = function() button.Flash:SetShown(shooting) end
		button.UpdateState = function() self.prevSetChecked(button, shooting) end
	end
	function hostile:SetUpActionButtons()
		self:ResetFaceLeft()
		local left, right = self[swapped and "Right" or "Left"], self[swapped and "Left" or "Right"]
		self.dpadLeftButton, self.faceLeftButton = left.ActionButton1, right.ActionButton1
		self.faceRightButton = right.ActionButton3
		self:SetUpFaceLeft()
		self:RefreshAssistButton()
	end
	-- GP/TargetActionBars/Shared.lua:53-92. The picture comes last, after the mark was shown.
	local marker = pad.marker
	-- Whether the next press clears the marker, as a hidden value when the marker is one. The client itself shows with it and calls no Hide.
	local function clearsNext()
		if marker == "last, hidden" then return Fake.hide(true) elseif marker == "hidden" then return Fake.hide(false) end
		return marker == "last"
	end
	local function showsHidden(mark) function mark:SetShown(shown) self.shown = Fake.reveal(shown) and true or false end end
	for _, button in ipairs({ bars.friendlyTargetingBar.Right.ActionButton2, hostile.Right.ActionButton2, hostile.Left.ActionButton2 }) do showsHidden(button.IconOverlay) end
	-- The same for the weapon: SetShown of the client is not Show, so a hook on that never hears of it.
	showsHidden(hostile.Right.ActionButton1.SpecialActionIcon); showsHidden(hostile.Left.ActionButton1.SpecialActionIcon)
	local function updateMarker(button)
		button.SpecialActionIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
		button.IconOverlay:SetShown(clearsNext())
	end
	local function setUpMarker(button)
		updateMarker(button)
		button.SpecialActionIcon:Show()
		button.IconOverlay:SetAtlas("gamepad-actionbar-circleslot-permabound")
	end
	local function setUpPortrait(button, there)
		button.IconOverlay:SetAtlas("gamepad-targeting-overlay")
		button.IconOverlay:Show()
		if there ~= nil then button.SpecialActionIcon:SetTexture("portrait"); button.SpecialActionIcon:SetShown(there) end
	end
	local setUpFaceLeft = hostile.SetUpActionButtons
	function hostile:SetUpActionButtons()
		for _, button in ipairs(self.actionButtons) do button.IconOverlay:Hide() end
		setUpFaceLeft(self)
		self.faceTopButton = self[swapped and "Left" or "Right"].ActionButton2
		setUpMarker(self.faceTopButton)
		setUpPortrait(self.faceRightButton)
	end
	hostile.faceLeftButton = hostile.Right.ActionButton1
	hostile:SetUpActionButtons()
	setUpMarker(bars.friendlyTargetingBar.Right.ActionButton2)
	setUpPortrait(bars.friendlyTargetingBar.Right.ActionButton1, false)
	setUpPortrait(bars.friendlyTargetingBar.Right.ActionButton3)
	setUpPortrait(bars.friendlyTargetingBar.Right.ActionButton4, true)
	setUpPortrait(bars.shortcutsBar.Right.ActionButton4, false)
	-- The function itself is kept by the callback of the setting, so a hook on its name comes too late.
	local setUp = hostile.SetUpActionButtons
	unit.pageableActionBarsIndexOrder = { bars.topBar, bars.leftBar, bars.rightBar, bars.bottomBar }
	for i, bar in ipairs(unit.pageableActionBarsIndexOrder) do
		bar.supportsActionButtonPaging = true
		for j, button in ipairs(bar.actionButtons) do button:SetGamepadPageUnitSlotID((i - 1) * 8 + j) end
	end
	-- The game walks them in no order. Here the old cluster shrinks before the new one grows.
	local ORDER = { bars.topBar, bars.leftBar, bars.rightBar, bars.bottomBar, bars.possessBar, bars.stanceBar, bars.friendlyTargetingBar, bars.hostileTargetingBar, bars.shortcutsBar }

	-- -----------------------------------------------------------------------
	-- Around the clusters (GP/MainActionBarFrame.xml, ActionBarTemplates.xml)
	-- -----------------------------------------------------------------------

	group = "around"
	root = unit
	for side, x in pairs({ Left = -108, Right = 108 }) do
		local low = side:lower()
		local back = picture(unit, side .. "ShoulderBackground", "gamepad-targeting-" .. low .. "-shoulder-bg", "BACKGROUND", -1)
		back:ClearAllPoints()
		-- The size of the picture, measured in the game (spec 4.4).
		back:SetSize(50, 45)
		back:SetPoint(side == "Left" and "BOTTOMRIGHT" or "BOTTOMLEFT", unit.TopCenteredAnchor, "CENTER", x, 42)
		for key, atlas in pairs({ Icon = false, Highlight = "gamepad-targeting-" .. low .. "-shoulder-pressed" }) do
			local part = picture(unit, side .. "Shoulder" .. key, atlas or nil, key == "Icon" and "BACKGROUND" or "OVERLAY", 0, key == "Highlight")
			part:ClearAllPoints()
			part:SetPoint("CENTER", back)
			if key == "Highlight" then part:SetSize(50, 45) end
		end
	end
	for key, bar in pairs({ LeftIcon = bars.leftBar, RightIcon = bars.rightBar, CenteredIcons = bars.bottomBar }) do
		root = nil
		local tag
		if key == "CenteredIcons" then
			tag = twoIcons(unit, key, "GAMEPAD_TRIGGER_LEFT", "GAMEPAD_TRIGGER_RIGHT")
		else
			tag = inputIcon(unit, key, key == "LeftIcon" and "GAMEPAD_TRIGGER_LEFT" or "GAMEPAD_TRIGGER_RIGHT")
		end
		around[tag] = true
		tag:SetPoint("CENTER", bar, "CENTER", 0, -35)
		tag:SetParent(bar)
		bar.modifierIcon = tag
	end
	unit.ModifierIcons = { unit.LeftIcon, unit.RightIcon, unit.CenteredIcons }

	-- The display of the pages, shown by the game while LB or RB is held.
	local tracker = frame(unit, "PageTracker", 98, 40)
	around[tracker] = true
	tracker:SetPoint("BOTTOM", unit.TopCenteredAnchor, "TOP", 0, 20)
	tracker.currentPage, tracker.slots = 1, {}
	for i = 1, 4 do
		local slot = frame(tracker, i < 4 and "standardSlot" .. i or "specialSlot", 30, 30)
		slot:SetPoint("LEFT", tracker, "LEFT", (i - 1) * 30 + 5, 0)
		slot.num, slot.currentState, tracker.slots[i] = i, 3, slot
		-- GP/PageUnit.lua:16-104: 1 for the page in use, 2 for one with actions, 3 for one without. A slot of the first page has no state before it.
		function slot:SetPageSlotState(state)
			if self.currentState == state then return end
			self:TransitionPageSlotState(self.currentState, state)
			self.currentState = state
		end
		function slot:TransitionPageSlotState(old, new)
			if self.text then
				local light = new == 3 and 0.5 or 1
				self.text:SetVertexColor(light, light, new == 1 and 0 or light, 1)
				self.ActiveHighlight:SetShown(new == 1)
			else
				local pictures = { self.SelectedTexture, self.NormalTexture, self.DisabledTexture }
				pictures[old]:Hide(); pictures[new]:Show()
			end
		end
		if i < 4 then
			for key, state in pairs({ NormalTexture = "normal", SelectedTexture = "selected", DisabledTexture = "disabled" }) do
				spread(picture(slot, key, "gamepad-actionbar-numericalpage-" .. i .. "-" .. state, "BACKGROUND", 0, true), 10)
			end
			slot.DisabledTexture:Show()
		else
			picture(slot, "Background", "gamepad-actionbar-slot-bg-empty", "BACKGROUND")
			picture(slot, "ActiveHighlight", "gamepad-actionbar-slot-frame-select", "ARTWORK", 1, true)
			words(slot, "text"):SetText("S")
			slot.text:SetPoint("CENTER")
			-- Only with a possessed creature.
			slot:Hide()
		end
	end
	tracker:SetWidth(100)
	tracker:Hide()
	frame(tracker, "ChangePageButton", nil, nil, "Button")

	for side, x in pairs({ Left = -138, Right = 138 }) do
		root = nil
		local button = newButton(unit, side .. "ClassAction")
		around[button] = true
		-- GP/ClassActionFlyout.lua: always round and of the large size, also while pressed.
		button:SetShapeToCircle()
		button:SetSize(38, 38)
		button:SetPoint("CENTER", unit.BottomCenteredAnchor, "CENTER", x, -50)
		spread(button.CircleShadow, 4); spread(button.CheckedTexture, 4)
		function button:ApplyExtraButtonStylesForState(state) applyExtraButtonStyles(self, state, "large", STYLE.Right, unit.BottomCenteredAnchor, x, -50) end
		button:Hide()
		local prompt = twoIcons(unit, side .. "InputPrompt", "GAMEPAD_SHOULDER_" .. side:upper(), "GAMEPAD_TRIGGER_" .. side:upper())
		around[prompt] = true
		prompt:SetSize(72, 24)
		prompt:SetPoint("CENTER", unit.BottomCenteredAnchor, "CENTER", x, -80)
		prompt:Hide()
	end

	-- The fixed actions of the top cluster (GP/MainActionBarFrame.lua:418-630).
	root, group = bars.topBar, "bars"
	local fixed = bars.topBar.Right
	for i = 1, 4 do
		local button = fixed["ActionButton" .. i]
		local ground = picture(button, "(ground)", nil, "BACKGROUND", 0)
		ground:SetAllPoints(button.SlotArt)
		ground:SetColorTexture(0, 0, 0, 1)
		ground:AddMaskTexture(button.CircleMask)
		arts[#arts].flat = true
		button.SpecialActionIcon:SetDrawLayer("BACKGROUND", 1)
		button.SpecialActionIcon:Show()
	end
	fixed.ActionButton1.CheckedTexture:SetAlpha(0)
	fixed.ActionButton1.icon:SetAlpha(0)
	fixed.ActionButton1.Flash:ClearAllPoints()
	fixed.ActionButton1.Flash:SetPoint("CENTER")
	fixed.ActionButton1.Flash:SetScale(1.5)
	-- The mark on the inspect button has no name in the game either.
	local clearing = picture(fixed.ActionButton2, "(mark)", "gamepad-actionbar-circleslot-permabound", nil, nil, true)
	clearing:SetAllPoints(fixed.ActionButton2.SpecialActionIcon)
	showsHidden(clearing)
	fixed.ActionButton4.SpecialActionIcon:SetAtlas("gamepad-ability-icon-jump")
	spread(fixed.ActionButton3.SpecialActionIcon, 6)
	root, group = nil, nil

	local special, empty, holding = false, {}, nil
	-- The function of its own on the back button (GP/MainActionBarFrame.lua:477-483).
	local check, taxi = fixed.ActionButton3.SetChecked, false
	fixed.ActionButton3.SetChecked = function(self) check(self, not env.UnitExists("target") and taxi) end

	function main:GetActionBars() return self.PageUnit.actionBars end
	-- With the size of the atlas. 28 is made up, because the size is not in the code.
	function main:SetShoulderIcons(left, right)
		for side, atlas in pairs({ Left = left, Right = right }) do
			self.PageUnit[side .. "ShoulderIcon"]:SetAtlas(atlas)
			self.PageUnit[side .. "ShoulderIcon"]:SetSize(28, 28)
		end
	end
	function main:ResetShoulderIcons() self:SetShoulderIcons("gamepad-targeting-friendly", "gamepad-targeting-hostile") end
	-- Which picture the interact button gets hangs on much the stand-in does not know, so it is always the hand.
	function main:UpdateInteractIcons() self.PageUnit.actionBars.topBar.Right.ActionButton1.SpecialActionIcon:SetTexture("Interface\\Cursor\\Interact") end
	function main:UpdateBackIcons()
		local right, target = self.PageUnit.actionBars.topBar.Right, env.UnitExists("target")
		right.ActionButton3.SpecialActionIcon:SetAtlas("128-redbutton-exit")
		right.ActionButton2.SpecialActionIcon:SetAtlas(target and "crosshair_inspect_32" or "crosshair_unableinspect_32")
		-- GP/MainActionBarFrame.lua:583-623: the mark goes first and comes back when it is wanted.
		clearing:Hide()
		if holding then
			clearing:SetShown(clearsNext())
			right.ActionButton2.SpecialActionIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
		end
		right.ActionButton2.SpecialActionIcon:ClearAllPoints()
		spread(right.ActionButton2.SpecialActionIcon, holding and -6 or 3)
		right.ActionButton3:SetChecked()
	end

	-- -----------------------------------------------------------------------
	-- Pages and triggers (GP/PageUnit.lua)
	-- -----------------------------------------------------------------------

	local leftDown, rightDown, modifiers = false, false, {}
	env.GamepadMode = {
		IsLeftModifierDown = function() return leftDown end,
		IsRightModifierDown = function() return rightDown end,
		RegisterCrossBarModifierStateChanged = function(fn, owner) register(modifiers, fn, owner) end,
	}
	function unit:GetCurrentPage() return self.PageTracker.currentPage end
	function unit:GetActiveBar() return self.activeBar end
	function unit:RefreshActionBarVisibilities()
		for _, bar in ipairs(ORDER) do
			if main.useCompactLayout then bar:SetShown(bar == self.activeBar) else bar:RefreshActionBarVisibility() end
		end
	end
	function unit:SetActiveActionBar(active)
		self.activeBar = active
		for _, bar in ipairs(ORDER) do if bar ~= active then bar:HideHighlight() end end
		active:ShowHighlight()
		self:RefreshActionBarVisibilities()
	end
	function unit:ActionBarModKeyDownStateCheck()
		local left, right, all = env.GamepadMode.IsLeftModifierDown(), env.GamepadMode.IsRightModifierDown(), self.actionBars
		local bar = left and right and all.bottomBar or left and all.leftBar or right and all.rightBar or all.topBar
		self:SetActiveActionBar(instead[bar] or bar)
	end
	function unit:OnSelectedActionBarModifierStateChange() self:ActionBarModKeyDownStateCheck() end
	function unit:OnInputDeviceIconSetUpdated() for _, bar in ipairs(ORDER) do bar:UpdateButtonsEmptySlotBackgroundTexture() end end
	function unit:RefreshPageTracker()
		for i, slot in ipairs(self.PageTracker.slots) do
			slot:SetPageSlotState(i == self.PageTracker.currentPage and 1 or empty[i] and 3 or 2)
		end
	end
	-- GP/PageUnit.lua:458-463, 637-677
	function unit:ShowActionBarPageTracker(show)
		local all = self.PageTracker
		all:SetShown(show)
		all.specialSlot:SetShown(special)
		all:SetWidth(special and 130 or 100)
	end
	function unit:SetCurrentPage(page)
		if page == self.PageTracker.currentPage then return end
		-- The fourth is for a possessed creature. Without one the game turns on to the first.
		if page == 4 and not special then return self:SetCurrentPage(1) end
		self.PageTracker.currentPage = page
		for _, bar in ipairs(ORDER) do bar:UpdateDisplayedActionsToPageUnitCurrentPage() end
		self:RefreshActionBarVisibilities()
		self:ActionBarModKeyDownStateCheck()
		for _, bar in ipairs(ORDER) do bar:UpdateActionButtonsStateAndFlash() end
		self:RefreshPageTracker()
	end
	function main:UpdateActionBarFocusedState()
		local usable = not self.windowOpen
		if usable then unit:ActionBarModKeyDownStateCheck() else for _, bar in ipairs(ORDER) do bar:HideHighlight() end end
		for _, tag in ipairs(unit.ModifierIcons) do tag:SetShown(usable) end
		self:UpdateInteractIcons()
	end
	unit:SetScript("OnEvent", entry(function(self, event, slot)
		if event == "PLAYER_ENTERING_WORLD" then
			self:RefreshActionBarVisibilities()
			main:UpdateInteractIcons()
		elseif event == "PLAYER_TARGET_CHANGED" then
			main:UpdateBackIcons()
			bars.friendlyTargetingBar:RefreshAssistButton()
			hostile:RefreshAssistButton()
			updateMarker(bars.friendlyTargetingBar.Right.ActionButton2)
			updateMarker(hostile.faceTopButton)
		elseif event == "SPELL_UPDATE_CHARGES" then
			for _, button in ipairs(buttons) do if button.UpdateCount then button:UpdateCount() end end
		else
			for _, button in ipairs(buttons) do
				if event ~= "ACTIONBAR_SLOT_CHANGED" or slot == nil or slot == 0 or slot == button:GetID() then if button.Update then button:Update() end; checkRange(button) end
			end
			if event == "ACTIONBAR_SLOT_CHANGED" then
				self:RefreshActionBarVisibilities()
				self:ActionBarModKeyDownStateCheck()
			end
		end
	end))
	for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_STATE", "ACTIONBAR_UPDATE_USABLE", "ACTIONBAR_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES" }) do unit:RegisterEvent(event) end

	-- What the game does at login, before the addons.
	manager:RegisterActiveInputDeviceIconSetUpdatedCallback(unit.OnInputDeviceIconSetUpdated, unit)
	env.GamepadMode.RegisterCrossBarModifierStateChanged(unit.OnSelectedActionBarModifierStateChange, unit)
	if main.useCompactLayout then
		for _, side in ipairs({ "Top", "Left", "Right" }) do unit[side .. "CenteredAnchor"]:SetAllPoints(unit.BottomCenteredAnchor) end
	end
	for _, bar in ipairs(ORDER) do
		bar:CollapseActionButtons()
		bar:UpdateDisplayedActionsToPageUnitCurrentPage()
	end
	for _, button in ipairs(buttons) do if button.Update then button:Update() end end

	-- The highlight of a spell (Blizzard_ActionBar/Shared/ActionButtonSpellAlerts.lua). Its frame is made when it is first needed, also in combat.
	local alerts = {}
	local alertManager = guard({ activeAlerts = alerts })
	env.ActionButtonSpellAlertManager = alertManager
	function alertManager:ShowAlert(button)
		if alerts[button] then return end
		alerts[button] = 1
		local alert = button.SpellActivationAlert
		if not alert then
			root, group = unpack(home[button])
			alert = frame(button, "SpellActivationAlert", button:GetWidth() * 1.4, button:GetWidth() * 1.4)
			alert:SetPoint("CENTER")
			for _, key in ipairs({ "ProcStartFlipbook", "ProcLoopFlipbook", "ProcAltGlow" }) do picture(alert, key, "UI-HUD-ActionBar-" .. key, "OVERLAY", 0, key == "ProcAltGlow") end
			root, group = nil, nil
		end
		alert:Show()
	end
	function alertManager:HideAlert(button)
		if not alerts[button] then return end
		alerts[button] = nil
		button.SpellActivationAlert:Hide()
	end
	function alertManager:HasAlert(button) return alerts[button] ~= nil, alerts[button] end

	-- The pointer in windows (Blizzard_GamepadSmartNavigation/SmartNavigation.xml and .lua). GamepadHudMode has one from the same template.
	-- Its colors are only known to the client itself, so these two are made up.
	env.GAMEPAD_SMARTNAV_CURSOR_COLOR = { GetRGBA = function() return 1, 0.8, 0, 1 end }
	env.GAMEPAD_SMARTNAV_TARGETING_CURSOR_COLOR = { GetRGBA = function() return 0, 1, 0, 1 end }
	local aiming = false
	env.SpellIsTargeting = function() return aiming end
	-- Width and height of what the game puts there (atlases of GamepadMenus.BLP).
	local SHAPES = { ["gamepad-largecursor"] = { 42, 70 }, ["gamepad-largecursor-white"] = { 42, 70 }, ["gamepad-repairhammercursor-vendor"] = { 58, 66 } }
	-- Where they lie in it, made up: left and top, each a quarter wide and half as high as the file.
	local CORNERS = { ["gamepad-largecursor"] = { 0.25, 0.25 }, ["gamepad-largecursor-white"] = { 0.5, 0.25 }, ["gamepad-repairhammercursor-vendor"] = { 0.75, 0.5 } }
	local function pointerIn(parent, key)
		local pointer = frame(parent, key, 10, 10)
		pointer:SetPoint("LEFT")
		local icon = frame(pointer, "Icon")
		icon:SetAllPoints()
		local cursor = icon:CreateTexture(nil, "ARTWORK", nil, 2)
		local setAtlas = cursor.SetAtlas
		local placed
		function cursor:SetAtlas(atlas, useSize, _, resetTexCoords)
			-- The color stays, and so do the corners, unless the fourth value asks for new ones (the comment in
			-- SetItemButtonTexture_Base, Blizzard_ItemButton/Mainline/ItemButtonTemplate.lua).
			local color = self.painted
			setAtlas(self, atlas)
			rawset(self, "painted", color or self.painted)
			if useSize then self:SetSize(unpack((assert(SHAPES[atlas], "no such pointer: " .. tostring(atlas))))) end
			if placed and not resetTexCoords then return end
			placed = true
			local x, y = unpack(CORNERS[atlas])
			self:SetTexCoord(x, y, x, y + 0.5, x + 0.25, y, x + 0.25, y + 0.5)
		end
		cursor:SetScale(0.8)
		cursor:SetPoint("LEFT")
		put(icon, "Cursor", cursor)
		cursor:SetAtlas("gamepad-largecursor-white", true)
		cursor:SetVertexColor(env.GAMEPAD_SMARTNAV_CURSOR_COLOR:GetRGBA())
		return pointer
	end
	local navigation = frame(env, "SmartNavigation", 32, 32)
	navigation:SetParent(env.UIParent)
	navigation:SetPoint("CENTER", env.UIParent, "CENTER")
	pointerIn(navigation, "Pointer")
	local hudMode = frame(env, "GamepadHudMode", 150, 120)
	hudMode:SetParent(env.UIParent)
	hudMode:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 50, -50)
	pointerIn(hudMode, "GamepadHudCursor")
	-- SetClampedTextureRotation (TextureUtil.lua:60-108), for the two angles that are used.
	local function turn(texture, degrees)
		if not texture.rotationDegrees then
			texture.origTexCoords, texture.origWidth, texture.origHeight = { texture:GetTexCoord() }, texture.width, texture.height
		end
		if texture.rotationDegrees == degrees then return end
		texture.rotationDegrees = degrees
		local c, width, height = texture.origTexCoords, texture.origWidth, texture.origHeight
		if degrees == 0 then
			texture:SetSize(width, height)
			texture:SetTexCoord(unpack(c))
		else
			texture:SetSize(height, width)
			texture:SetTexCoord(c[5], c[6], c[1], c[2], c[7], c[8], c[3], c[4])
		end
	end
	-- Both start hidden (hidden="true" in SmartNavigation.xml:59 and GamepadHudMode.xml:3).
	navigation:Hide()
	hudMode:Hide()
	function navigation:ShowCursorAsActive(active) self:SetAlpha(active and 1 or 0.35) end
	function navigation:UpdateCursorColor()
		local color = env.SpellIsTargeting() and env.GAMEPAD_SMARTNAV_TARGETING_CURSOR_COLOR or env.GAMEPAD_SMARTNAV_CURSOR_COLOR
		self.Pointer.Icon.Cursor:SetVertexColor(color:GetRGBA())
	end
	function navigation:SetOverrideIconAtlas(atlas) self.Pointer.Icon.Cursor:SetAtlas(atlas, true) end
	function navigation:ClearOverrideIconAtlas() self.Pointer.Icon.Cursor:SetAtlas("gamepad-largecursor", true) end
	function navigation:SetCursorArtHorizontal() turn(self.Pointer.Icon.Cursor, 0) end
	function navigation:SetCursorArtVerical() turn(self.Pointer.Icon.Cursor, 270) end

	-- Blizzard_SharedXML/EventUtil.lua:44
	local loaded, later = not pad.late, {}
	env.EventUtil = env.EventUtil or {}
	function env.EventUtil.ContinueOnVariablesLoaded(fn)
		assert(type(fn) == "function")
		if loaded then fn() else later[#later + 1] = fn end
	end
	unit:RefreshPageTracker()
	unit:ActionBarModKeyDownStateCheck()
	main:ResetShoulderIcons()

	-- The box of hints (Blizzard_Gamepad/UI/PersistentInputLegend). Its groups are only made once the settings are loaded.
	local GROUPS_OF_HINTS = {
		GAMEPLAY = { 320, 4, { "SHOULDER_LEFT", "Friendly targeting" }, { "SHOULDER_RIGHT", "Hostile targeting" }, { "STICK_RIGHT_PRESS", "Ping" }, { "STICK_LEFT_PRESS", "Auto run" } },
		FRIENDLY_TARGETING = { 520, 5, true, { "SHOULDER_LEFT", "|cffffffffFriendly targets|r" }, { "DPAD_TOP", "Party member 1" }, { "DPAD_BOTTOM", "Party member 3" }, { "DPAD_LEFT", "Party member 4" }, { "DPAD_RIGHT", "Party member 2" },
			{ "SHOULDER_RIGHT", "Shortcuts" }, { "FACE_TOP", "Set target marker", 1 }, { "FACE_BOTTOM", "Target self", 1 }, { "FACE_LEFT", "Target pet", 1 }, { "FACE_RIGHT", "Assist target", 1 } },
		MODIFIER = { 620, 4, true, { "SHOULDER_LEFT", "|cffffffffShortcuts|r", also = "SHOULDER_RIGHT" }, { "DPAD_RIGHT", "Next page" }, { "DPAD_LEFT", "Previous page" }, { "DPAD_TOP", "Quest tracker" }, { "DPAD_BOTTOM", "Chat" },
			{ "FACE_TOP", "Buffs", 1 }, { "FACE_BOTTOM", "Target focus", 1 }, { "FACE_LEFT", "Sheathe", 1 }, { "FACE_RIGHT", "Open bags", 1 }, { "STICK_RIGHT_PRESS", "Flip camera", 2 }, { "STICK_LEFT_PRESS", "Center camera", 2 },
			{ "STICK_RIGHT", "Zoom in", 2 }, { "STICK_RIGHT", "Zoom out", 2 } },
		MENU = { 320, 3, { "MENU_LEFT", "Focus" }, { "TRIGGER_LEFT", "Previous window" }, { "TRIGGER_RIGHT", "Next window" } },
	}
	local function newHint(legend, key, def, column, row, header)
		local f = def.also and twoIcons(legend, key, "GAMEPAD_" .. def[1], "GAMEPAD_" .. def.also) or frame(legend, key)
		if not def.also then
			inputIcon(f, "InputIcon1", "GAMEPAD_" .. def[1], 18):SetPoint("TOPLEFT")
			f.InputIcons = { f.InputIcon1 }
		end
		f.InputIcon1:SetSize(18, 18)
		local text = frame(f, "ControlDescText", 10, 16)
		text:SetPoint("LEFT", f.InputIcon2 or f.InputIcon1, "RIGHT", 4, 0)
		words(text, "FontString"):SetPoint("LEFT")
		text.FontString:SetTextColor(1, 0.82, 0)
		function f:SetPromptInputIconKey(i, wanted) self.InputIcons[i]:SetInputKey(wanted) end
		function f:SetPromptText(value)
			self.ControlDescText.FontString:SetText(value)
			self.ControlDescText:SetWidth(self.ControlDescText.FontString:GetStringWidth())
			self:SetSize((self.InputIcon2 and 72 or 18) + 4 + self.ControlDescText:GetWidth(), 18)
		end
		function f:EnablePrompt() for _, icon in ipairs(self.InputIcons) do icon:SetPressable() end; self.ControlDescText:SetAlpha(1) end
		function f:DisablePrompt() for _, icon in ipairs(self.InputIcons) do icon:SetDisabled() end; self.ControlDescText:SetAlpha(0.5) end
		function f:EnableOrDisablePrompt(on) if on then self:EnablePrompt() else self:DisablePrompt() end end
		f:SetPromptText(def[2])
		f:EnablePrompt()
		local width = legend.columns
		f:SetPoint("TOPLEFT", legend, "TOPLEFT", 20 + column * width, -20 - 24 * row - (header and row > 0 and 10 or 0))
		return f
	end
	local legend
	if pad.legend then
		legend = guard(env.CreateFrame("Frame", "GamepadPersistentInputLegend", env.UIParent))
		names[legend], around[legend] = "GamepadPersistentInputLegend", true
		legend:SetSize(10, 10)
		legend:SetPoint("TOPLEFT", env.UIParent, "TOPLEFT", 5, -5)
		function legend:GetEffectiveScale() return pad.scale or 1 end
		function legend:HideAllGroups() for _, list in pairs(self.groups) do for _, f in ipairs(list) do f:Hide() end end end
		function legend:ShowGroup(called) self:HideAllGroups(); for _, f in ipairs(self.groups[called] or {}) do f:Show() end end
		function legend:PostVariableSetUp()
			group, root = "around", nil
			self.groups = {}
			for called, def in pairs(GROUPS_OF_HINTS) do
				local header = def[3] == true
				self.columns = ({ [320] = 300, [520] = 250, [620] = 200 })[def[1]]
				local back = frame(self, called, def[1], 24 * def[2] + 34 + (header and 34 or 0))
				back:SetPoint("TOPLEFT", self, "TOPLEFT", 0, 0)
				back:SetFrameStrata("BACKGROUND")
				local border = frame(back, "Background")
				border:SetAllPoints()
				border:SetFrameLevel(back:GetFrameLevel())
				for _, key in ipairs({ "Bg", "TopLeftCorner", "TopEdge", "BottomRightCorner" }) do picture(border, key, "UI-DialogBox-" .. key, key == "Bg" and "BACKGROUND" or "BORDER") end
				local trim = picture(back, "HeaderTrim", "UI-World-Quest-golden-line", "ARTWORK", 0, not header)
				trim:ClearAllPoints(); trim:SetSize(175, 5); trim:SetPoint("TOPLEFT", 30, -40)
				local list, rows = { back }, {}
				for i = header and 4 or 3, #def do
					local column = def[i][3] or 0
					rows[column] = (rows[column] or (column > 0 and 0 or -1)) + 1
					list[#list + 1] = newHint(self, called .. (#list), def[i], column, rows[column], header)
					-- The marker that the next press sets. It is a picture for the player, not art of the frame.
					if def[i][2] == "Set target marker" then
						local hint = list[#list]
						local marker = hint:CreateTexture()
						marker:SetPoint("LEFT", hint, "RIGHT", 10, 0); marker:SetSize(15, 15)
						marker:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
						hint.MarkerDisplayTexture = marker
					end
				end
				self.groups[called] = list
			end
			self:HideAllGroups()
			group = nil
		end
		local setUpHints = entry(function() legend:PostVariableSetUp(); return nil end)
		if loaded then setUpHints() else table.insert(later, 1, setUpHints) end
	end
	-- The class buttons get their functions at login (GP/Camelot/ClassSpellFlyout.lua, PetSpellFlyout.lua): Mixin writes over the ones they have.
	local petActions = {}
	local function classUpdate(self)
		local pet = petActions[self]
		self.icon:SetTexture("Interface\\Icons\\Ability_Druid_CatForm")
		self.icon:Show()
		if pet then
			-- A pet with one spell and one with several have other functions here, which come with every pet anew.
			self.UpdateUsable = function(button)
				local light = petActions[button].usable == false and 0.4 or 1
				button.icon:SetVertexColor(light, light, light)
			end
			self.AutoCastOverlay:SetShown(pet.pet and true or false)
			self.AutoCastOverlay.Shine:SetShown(pet.pet == "on")
			self:RefreshRange(pet.inRange ~= nil, pet.inRange)
		else
			self.UpdateUsable = function(button) button.icon:SetVertexColor(1, 1, 1) end
		end
		self:UpdateArrowShown()
		self:UpdateUsable()
	end
	local function setUpClass(side, def)
		local button, prompt = unit[side .. "ClassAction"], unit[side .. "InputPrompt"]
		petActions[button] = def and def.pet ~= nil and def or nil
		if button.Update ~= classUpdate and def and not client.padClassReady then button.Update = classUpdate end
		if def then button.popup = def.flyout ~= false and "closed" or nil; button:Update() end
		button:SetShown(def ~= nil); prompt:SetShown(def ~= nil)
	end
	local loginClass = entry(function() setUpClass(pad.class, {}); client.padClassReady = true; return nil end)
	if pad.class then
		-- After the addons, which is the worst for them.
		function client.afterEvent(called) if called == "PLAYER_LOGIN" then loginClass() end end
	end
	-- The addon asks for this one, which the rest of the stand-in does not know.
	local ASSISTED, rotations, registry = "ActionButton.OnAssistedCombatRotationFrameChanged", {}, env.EventRegistry
	local registerCallback = registry.RegisterCallback
	function registry:RegisterCallback(event, fn, owner)
		if event == ASSISTED then rotations[#rotations + 1] = function(...) theirs(fn, owner, ...) end else registerCallback(self, event, fn, owner) end
	end
	main:UpdateBackIcons()
	-- By the time an addon looks, what moved at login is over.
	advance(math.huge)
	-- Protected are the buttons and all they hang on.
	for w, store in pairs(stores) do if store.protected then protect(w) end end
	building = false

	-- -----------------------------------------------------------------------
	-- What the tests do
	-- -----------------------------------------------------------------------

	client.trigger = entry(function(_, which)
		assert(which == nil or which == "left" or which == "right" or which == "both", "no such trigger: " .. tostring(which))
		leftDown, rightDown = which == "left" or which == "both", which == "right" or which == "both"
		tell(modifiers)
		return nil
	end)
	-- GP/MainActionBarFrame.lua:690-729, for any button and not only those of the active cluster. The class buttons keep their state (GP/ClassActionFlyout.lua).
	local held = {}
	local function release(button)
		held[button] = nil
		if not around[button] and button:IsEnabled() then button:SetButtonState("NORMAL") end
		button:ApplyPressedStyle(false)
	end
	client.padPress = entry(function(_, button, down)
		if not down then
			if held[button] then release(button) end
		elseif button:IsEnabled() then
			if held[button] then release(button) end
			held[button] = true
			if not around[button] then button:SetButtonState("PUSHED") end
			button:ApplyPressedStyle(true)
		end
		return nil
	end)
	client.padCast = entry(function(_, button, what)
		assert(what == nil or what == "cast" or what == "channel" or what == "interrupt", "no such cast: " .. tostring(what))
		if what == "interrupt" then button:PlaySpellInterruptedAnim() elseif what then button:PlaySpellCastAnim(what) else button:StopSpellCastAnim() end
		return nil
	end)
	client.padAim = entry(function(_, button, on)
		button:ClearInterruptDisplay()
		if on then button.TargetReticleAnimFrame:Show() else button:ClearReticle() end
		return nil
	end)
	client.padShoot = entry(function(_, on)
		shooting = on
		hostile.faceLeftButton:UpdateFlash()
		hostile.faceLeftButton:UpdateState()
		return nil
	end)
	client.padAssist = entry(function(_, there)
		assisting = there
		bars.friendlyTargetingBar:RefreshAssistButton()
		hostile:RefreshAssistButton()
		return nil
	end)
	client.padSwap = entry(function()
		swapped = not swapped
		setUp(hostile)
		return nil
	end)
	client.padStance = entry(function(_, where)
		places.stanceBar = where
		bars.stanceBar:UpdateOverrideBarPositioning()
		return nil
	end)
	client.padAlert = entry(function(_, button, on)
		alertManager[on and "ShowAlert" or "HideAlert"](alertManager, button)
		return nil
	end)
	client.padPet = entry(function(_, button, pet)
		pets[button] = pet
		button:UpdateButtonState()
		return nil
	end)
	-- A button with an open wheel is large, whatever its cluster is (GP/ActionBarStyles.lua:132-137).
	client.padWheel = entry(function(_, button, open)
		local width = open and 40 or 32
		button:SetSize(width, width)
		button[open and "Expand" or "Collapse"](button)
		return nil
	end)
	-- GP/MainActionBarFrame.lua:619-660 and GP/TargetActionBars: LB and RB held, one or both.
	client.padTarget = entry(function(_, kind)
		assert(kind == nil or kind == "friendly" or kind == "hostile" or kind == "both", "nobody to aim at: " .. tostring(kind))
		holding = kind
		unit.LeftShoulderHighlight:SetShown(kind == "friendly" or kind == "both")
		unit.RightShoulderHighlight:SetShown(kind == "hostile" or kind == "both")
		instead[bars.topBar] = ({ friendly = bars.friendlyTargetingBar, hostile = bars.hostileTargetingBar, both = bars.shortcutsBar })[kind or ""]
		unit:ActionBarModKeyDownStateCheck()
		if kind == "friendly" then main:SetShoulderIcons("gamepad-targeting-friendly", "gamepad-targeting-shortcuts")
		elseif kind == "hostile" then main:SetShoulderIcons("gamepad-targeting-shortcuts", "gamepad-targeting-hostile")
		else main:ResetShoulderIcons() end
		unit:ShowActionBarPageTracker(kind == "both")
		main:UpdateBackIcons()
		return nil
	end)
	-- GP/GamepadOverrideBarMixin.lua:82-114: the cluster shows first, and the sign of its trigger moves over at the end. A cluster without a place never does this.
	client.padOverride = entry(function(_, on)
		local left, other = bars.leftBar, bars.possessBar
		instead[left] = on and other or nil
		unit:ActionBarModKeyDownStateCheck()
		local icon, to = left.modifierIcon, on and other or left
		icon:ClearAllPoints()
		icon:SetPoint("CENTER", to, "CENTER", 0, -35)
		-- Out of a hidden cluster into one that shows. The stand-in does not tell its parts by itself.
		icon:Hide(); icon:SetParent(to); icon:Show()
		to.modifierIcon = icon
		to:ReinitializeSequences()
		return nil
	end)
	client.padUnit = entry(function(_, kind, there)
		if kind == "party" then
			for _, button in ipairs({ unpack(bars.friendlyTargetingBar.actionButtons, 1, 4) }) do
				button.SpecialActionIcon:Hide(); button.IconOverlay:Hide()
				if there then button.IconOverlay:Show(); button.SpecialActionIcon:SetTexture("portrait"); button.SpecialActionIcon:Show() end
			end
		elseif kind == "ranged" then
			hostile.faceLeftButton.SpecialActionIcon:SetTexture("Interface\\Icons\\INV_Weapon_Bow_01")
			hostile.faceLeftButton.SpecialActionIcon:SetShown(there)
		else
			local icon = (kind == "pet" and bars.friendlyTargetingBar.Right.ActionButton1 or assert(kind == "focus" and bars.shortcutsBar.Right.ActionButton4)).SpecialActionIcon
			if there then icon:SetTexture("portrait"); icon:Show() else icon:Hide() end
		end
		return nil
	end)
	client.padClass = entry(function(_, side, def) setUpClass(side, def); return nil end)
	-- PET_BAR_UPDATE_USABLE: this function alone.
	client.padClassUsable = entry(function(_, side, usable)
		local button = unit[side .. "ClassAction"]
		petActions[button].usable = usable
		button:UpdateUsable()
		return nil
	end)
	-- radians: the direction of an open wheel.
	client.padFlyout = entry(function(_, button, on, radians)
		button.popup = on and (radians and "open" or "closed") or nil
		button:UpdateArrowShown()
		button:SetArrowRotationRadians(radians or 0)
		return nil
	end)
	-- Blizzard_ActionBar/Shared/ActionButton.lua:934-948, 1974-1994. The frame is made when it is first needed.
	client.padAssisted = entry(function(_, button, on)
		local helper = button.AssistedCombatRotationFrame
		if not helper then
			root, group = unpack(home[button])
			helper = frame(button, "AssistedCombatRotationFrame", button:GetWidth() * 1.4, button:GetWidth() * 1.4)
			helper:SetPoint("CENTER", -2, 1)
			picture(helper, "InactiveTexture", "UI-HUD-RotationHelper-Inactive", "OVERLAY")
			local active = frame(helper, "ActiveFrame")
			active:SetAllPoints()
			picture(active, "Border", "UI-HUD-RotationHelper-Active", "OVERLAY"); picture(active, "Glow", "UI-HUD-RotationHelper-Glow", "OVERLAY")
			root, group = nil, nil
			helper:Hide()
		end
		if on ~= helper:IsShown() then
			helper:SetShown(on)
			for _, fn in ipairs(rotations) do fn(button, on) end
		end
		return nil
	end)
	client.padHold = entry(function(_, icon, on) icon:SetIsHoldAction(on); return nil end)
	-- RAID_TARGET_UPDATE: "last" for a target whose marker goes with the next press, or nil. "last, hidden" and "hidden" are the same as hidden values.
	client.padMarker = entry(function(_, now)
		marker = now
		updateMarker(bars.friendlyTargetingBar.Right.ActionButton2)
		updateMarker(hostile.faceTopButton)
		main:UpdateBackIcons()
		return nil
	end)
	client.padSpecial = entry(function(_, on)
		special = on
		unit:ShowActionBarPageTracker(unit.PageTracker:IsShown())
		return nil
	end)
	client.padEmpty = entry(function(_, page, on)
		empty[page] = on
		unit:RefreshPageTracker()
		return nil
	end)
	client.padLegend = entry(function(_, called)
		assert(called == nil or legend.groups[called], "no such hints: " .. tostring(called))
		legend:ShowGroup(called or "")
		return nil
	end)
	-- What the game does with a hint: another key, another text, or that it cannot be used now.
	client.padHint = entry(function(_, hint, what, ...) hint[what](hint, ...); return nil end)
	-- up: for a button that wants the pointer below it (SmartNavigation.lua:772-785).
	client.padPoint = entry(function(_, up)
		navigation:Show()
		navigation:SetCursorArtHorizontal()
		if up then navigation:SetCursorArtVerical() end
		return nil
	end)
	client.padPointer = entry(function(_, atlas)
		if atlas then navigation:SetOverrideIconAtlas(atlas) else navigation:ClearOverrideIconAtlas() end
		return nil
	end)
	client.padPointerActive = entry(function(_, active)
		navigation:ShowCursorAsActive(active)
		return nil
	end)
	client.padSpellAim = entry(function(_, on)
		aiming = on
		navigation:UpdateCursorColor()
		return nil
	end)
	client.padRange = entry(function(_, button, checks, inRange)
		button:RefreshRange(checks, inRange)
		return nil
	end)
	client.padTaxi = entry(function(_, on)
		taxi = on
		main:UpdateBackIcons()
		return nil
	end)
	client.padSetting = entry(function(_, name, on)
		main[assert(({ prompts = "showButtonIcons", highlight = "showHighlight", expand = "shouldExpand" })[name], "no such setting")] = on
		unit:ActionBarModKeyDownStateCheck()
		return nil
	end)
	client.padLoaded = entry(function()
		loaded = true
		for _, fn in ipairs(later) do theirs(fn) end
		return nil
	end)
	client.padWindow = entry(function(_, open)
		main.windowOpen = open and true or false
		main:UpdateActionBarFocusedState()
		return nil
	end)
	client.padDevice = entry(function(_, wanted)
		assert(SIGNS[wanted], "no such controller: " .. tostring(wanted))
		if wanted ~= set then
			set = wanted
			tell(listeners)
		end
		return nil
	end)
	client.padPage = entry(function(_, page)
		assert(page == 1 or page == 2 or page == 3 or page == 4, "no such page: " .. tostring(page))
		unit:SetCurrentPage(page)
		return nil
	end)
	-- A part that the game has not made, or that is called otherwise.
	function client:padLose(frame, key)
		assert(stores[frame][key] ~= nil, "nothing to lose: " .. key)
		stores[frame][key] = nil
	end
	function client:padBar(called) return assert(bars[called], "no such cluster: " .. tostring(called)) end
	-- Puts an action into the place the button shows now, or takes it away.
	function client:padAction(button, action)
		local slot = button:GetID()
		assert(slot > 0, "this button has a fixed action")
		self.actions[slot] = action
		self:event("ACTIONBAR_SLOT_CHANGED", slot)
	end

	-- These stay the game's (spec 4.1 and 4.2): icons of actions, the signs of fixed ones, and the mark of possession.
	local KEPT = { icon = true, SpecialActionIcon = true, IdentifierIcon = true }
	local function games(picture)
		return type(picture) == "string" and picture ~= "" and picture ~= "Color" and not picture:find("TonalUI", 1, true) and not picture:find("WHITE8X8", 1, true)
	end
	-- What an art of its own kind has in place of a picture: the round sweep, the edge of a lost control, the black ground of the fixed buttons.
	local function left(art)
		local w = art.at
		if art.swipe then return games(w.swipe) end
		if art.edge then return w.edge and w.running ~= nil end
		if art.flat and w:GetTexture() == "Color" then
			local red, green, blue = w:GetVertexColor()
			return red == 0 and green == 0 and blue == 0 and not w.painted.clear
		end
		return games(w:GetTexture())
	end
	-- Hidden pictures do not count, with two exceptions: those for the state of a button, because the client shows them by itself, and whole clusters.
	local function shows(art)
		local w = art.at
		if not left(art) then return false end
		while true do
			if w == art.root or around[w] then return w:GetAlpha() > 0 end
			if not always[w] and not w:IsShown() or w:GetAlpha() == 0 and not moving(w) then return false end
			w = w:GetParent()
		end
	end
	-- The names of all pictures that still show the game's art: those of the clusters, or with "around" those beside them.
	function client:padArt(where)
		assert(where == nil or where == "around", "bad place: " .. tostring(where))
		local list = {}
		for _, art in ipairs(arts) do
			if (art.group == "around") == (where == "around") and not KEPT[art.name:match("[^.]+$")] and shows(art) then list[#list + 1] = art.name end
		end
		table.sort(list)
		return list
	end
end
