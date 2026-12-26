-- The part of the stand-in client that moves the controller through windows: Blizzard_GamepadSharedUtility/FrameControlsManager.lua (FM) and
-- Blizzard_GamepadSmartNavigation (SN: SmartNavigation.lua, UT: Utility.lua). Load it before the addon: require("fake_steer")(client, env).
-- client:pad("up", "down", "left", "right", "a" or "b"), client:padStick(offset), client:padAt() the chosen button, client:padIn() the window that has the controller.
-- client:restrict(true) and (false): a fight as the game announces it. client.refused counts what the game would have refused.
return function(client, env)
	client.refused = 0
	local shown, popups, returns, focused, ui = {}, {}, {}, nil, false
	local panels, hooked, active, current = {}, {}, nil, nil
	local ignored, through, override, keeps = {}, {}, {}, {}
	client.restricted = false
	local function wrap(fn)
		return function(...)
			if client.restricted then client.refused = client.refused + 1 return end
			return fn(...)
		end
	end
	local function call(frame, name, ...) if frame[name] then return true, frame[name](...) end return false end
	local function at(list, value) for i, one in ipairs(list) do if one == value then return i end end end

	env.C_RestrictedActions = env.C_RestrictedActions or {}
	env.C_RestrictedActions.IsAddOnRestrictionActive = function(kind) assert(kind == 0); return client.restricted end
	env.Enum.AddOnRestrictionType = env.Enum.AddOnRestrictionType or {}
	env.Enum.AddOnRestrictionType.Combat = 0
	env.Enum.AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 }
	env.GetCurrentKeyBoardFocus = function() for _, w in ipairs(client.widgets) do if w.kind == "EditBox" and w:HasFocus() then return w end end end
	env.SMART_NAV_INPUT_DIRECTION = { UP = { x = 0, y = 1, dirKey = "up" }, DOWN = { x = 0, y = -1, dirKey = "down" }, LEFT = { x = -1, y = 0, dirKey = "left" }, RIGHT = { x = 1, y = 0, dirKey = "right" } }
	env.SmartNavigation_MarkFrameIgnored = wrap(function(frame) ignored[frame] = true end)
	env.SmartNavigation_MarkFrameIgnoredContainerFrame = wrap(function(frame) through[frame] = true end)
	env.SmartNavigation_MarkScrollFrameMaintainPreviousButtonOnScroll = wrap(function(scroll) keeps[scroll] = true end)
	env.SmartNavigation_AddJumpNavigationOverride = wrap(function(b, way, to) override[b] = override[b] or {}; override[b][way.dirKey] = to end)

	local function isIgnored(w) while w do if ignored[w] then return true end w = w:GetParent() end return false end
	-- UT:263-335
	local function find(frame)
		local found = {}
		local function look(w, scroll)
			local button = w.kind == "Button" or w.kind == "EditBox" or w.kind == "CheckButton" or w.scripts.OnMouseDown or w.scripts.OnMouseUp
			if button and not through[w] and w ~= frame then found[#found + 1] = { w, scroll } end
			if w.kind == "ScrollFrame" then scroll = w end
			for _, child in ipairs(w.children) do if child.isFrame then look(child, scroll) end end
		end
		look(frame)
		client.looks = (client.looks or 0) + 1
		return found
	end
	-- SN:1207
	local function valid(b, scroll)
		if isIgnored(b) or not b:IsVisible() then return false end
		local x, y = b:GetCenter()
		if scroll then
			local l, bottom, r, t = scroll:rect()
			if not (x > l and x < r and y < t and y > bottom) then return false end
		end
		return true, x, y
	end
	local Nav = env.SmartNavigation or {}
	env.SmartNavigation = Nav
	local function leave(b) if b.scripts.OnLeave then b.scripts.OnLeave(b) end call(b, "OnSmartNavDeselect", b) end
	local function select(b)
		if current == b then return end
		if current then leave(current) end
		current = b
		if b then
			if b.scripts.OnEnter then b.scripts.OnEnter(b) end
			call(active.frame, "SmartNavigationOnSelect", active.frame, b)
			call(b, "OnSmartNavSelect", b)
		end
	end
	local function topLeft()
		local best, low, high = nil, math.huge, 0
		for _, one in ipairs(active.buttons) do
			if valid(one[1], one[2]) then
				local l, b = one[1]:rect()
				if low >= l and high < b then best, low, high = one[1], l, b end
			end
		end
		return best
	end
	local function first()
		if not active then return end
		select(active.last and valid(active.last) and active.last or topLeft())
	end
	local function setActive(info)
		if active == info then return end
		if active then active.last = current end
		select(nil)
		active = info
		if info then first() end
	end
	local remove = wrap(function(_, frame)
		for i, info in ipairs(panels) do if info.frame == frame then table.remove(panels, i) break end end
		if active and active.frame == frame then setActive(nil) end
	end)
	Nav.RemovePanelInfo = remove
	local function open(frame)
		local info
		for _, one in ipairs(panels) do if one.frame == frame then info = one end end
		if not info then
			info = { frame = frame }
			panels[#panels + 1] = info
			if not hooked[frame] then
				hooked[frame] = true
				-- SN:812-821. SetScript takes it off again, as in the game.
				frame:HookScript("OnHide", function() remove(Nav, frame) end)
			end
		end
		info.buttons = find(frame)
		setActive(info)
	end
	Nav.RefreshButtonGroups = wrap(function(_, frame) if active and (not frame or active.frame == frame) then active.buttons = find(active.frame) end end)
	Nav.SelectFirstButton = wrap(function() first() end)
	Nav.ShowCursor = wrap(function() end)
	Nav.SetScrollFrameForFrame = wrap(function(_, frame, scroll) for _, info in ipairs(panels) do if info.frame == frame then info.scroll = scroll end end end)
	function Nav:GetActiveFrame() return active and active.frame end
	function Nav:GetCurrentButton() return current end

	-- FM:42-110
	local function unfocus()
		if focused then local old = focused; call(old, "UnfocusGamepad", old); if focused == old then focused = nil end end
	end
	local function focus(i)
		local frame = shown[i]
		if not frame or not frame:IsShown() then return false end
		if focused == frame then return true end
		unfocus()
		ui, focused = true, frame
		open(frame)
		call(frame, "FocusGamepad", frame)
		return true
	end
	-- FM:390-470
	local function add(frame, popup)
		assert(type(frame) == "table")
		for _, name in ipairs({ "skipGamepadAutoFocus", "useCustomNavigation", "skipFrameDeactivation", "returnToPlayerControl", "FrameControlManagerGroup" }) do
			assert(frame[name] == nil, "the game would read a value of an addon: " .. name)
		end
		if at(shown, frame) then return false end
		shown[#shown + 1] = frame
		popups[frame] = popup
		focus(#shown)
		return true
	end
	-- FM:480-560
	local function drop(frame)
		local i = at(shown, frame)
		if not i then return false end
		local back = returns[frame]
		returns[frame], popups[frame] = nil, nil
		table.remove(shown, i)
		if focused == frame then
			if not (back and at(shown, back) and focus(at(shown, back))) and not focus(1) then unfocus() end
		end
		if #shown == 0 then ui = false; setActive(nil) end
		return true
	end
	env.GamepadMode = env.GamepadMode or {}
	env.GamepadMode.FrameControlsManager = {
		FrameShown = wrap(function(_, frame) return add(frame) end), FrameHidden = wrap(function(_, frame) return drop(frame) end),
		HandlePopupShown = wrap(function(_, frame) local back = focused; if add(frame, true) then returns[frame] = back end end),
	}

	-- SN:255-265, 1799-1804
	local create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, ...)
		local frame, up = create(kind, name, parent, ...), parent
		while up do
			for _, info in ipairs(panels) do
				if info.frame == up then
					if client.restricted then client.refused = client.refused + 1 else info.buttons = find(up) end
					return frame
				end
			end
			up = up.parent
		end
		return frame
	end

	local WAYS = { up = { 0, 1 }, down = { 0, -1 }, left = { -1, 0 }, right = { 1, 0 } }
	function client:pad(key)
		if not active then return false end
		self.cursorX, self.cursorY = -100, -100
		if key == "a" then
			if current and current:IsEnabled() and not call(current, "OnSmartNavClick", current) then
				local b = current
				if b.scripts.OnMouseDown then b.scripts.OnMouseDown(b, "LeftButton") end
				if b.scripts.OnMouseUp then b.scripts.OnMouseUp(b, "LeftButton") end
				if b.scripts.OnClick then b.scripts.OnClick(b, "LeftButton") end
			end
		elseif key == "b" then
			assert(call(active.frame, "SmartNavigationCloseHandler", active.frame), "B does nothing here")
		else
			local way = assert(WAYS[key])
			local to = current and override[current] and override[current][key]
			if type(to) == "function" then to = to() end
			if to == true then return true end
			if not current then first() return true end
			local x, y = current:GetCenter()
			local best, least, scroll
			for _, one in ipairs(active.buttons) do
				local ok, bx, by = valid(one[1], one[2])
				local dx, dy = (bx or 0) - x, (by or 0) - y
				local far = math.sqrt(dx * dx + dy * dy)
				-- Within 45 degrees; the game's own limit is DEFAULT_DIRECTION_BUFFER.
				if ok and one[1] ~= current and far > 0 and (dx * way[1] + dy * way[2]) / far >= math.cos(math.pi / 4) - 1e-6 and (not least or far < least) then best, least, scroll = one[1], far, one[2] end
			end
			if best and scroll then
				local _, middle = scroll:GetCenter()
				local _, own = best:GetCenter()
				self:padStick(math.max(0, math.min(math.max(0, scroll.scrollChild:GetHeight() - scroll:GetHeight()), (scroll.scroll or 0) + middle - own)), scroll)
			end
			if best then select(best) end
			return best ~= nil
		end
		return true
	end
	function client:padStick(offset, scroll)
		scroll = scroll or active.scroll
		scroll:SetVerticalScroll(offset)
		if scroll.scripts.OnVerticalScroll then scroll.scripts.OnVerticalScroll(scroll, offset) end
	end
	-- One press of left or right on a slider, wherever it is.
	function client.steer(b, way) assert(override[b], 'no slider')[way < 0 and 'left' or 'right']() end
	-- The right stick. The game picks what is nearest to the middle, also hidden ones, as long as they have a place (SN:28-57).
	function client:padRight(offset)
		local scroll = active.scroll
		self:padStick(offset)
		if keeps[scroll] then return end
		local x, y = scroll:GetCenter()
		local best, least
		for _, one in ipairs(active.buttons) do
			local placed = one[1]
			while placed and placed ~= scroll do if next(placed.points) == nil and placed ~= scroll.scrollChild then break end placed = placed:GetParent() end
			if one[2] == scroll and placed == scroll and not isIgnored(one[1]) then
				local l, b, r, t = one[1]:rect()
				local dx, dy = x - math.max(l, math.min(x, r)), y - math.max(b, math.min(y, t))
				if not least or dx * dx + dy * dy < least then best, least = one[1], dx * dx + dy * dy end
			end
		end
		select(best)
	end
	-- The player takes the mouse, or the controller again. The game forgets its windows without a word (FM:152, 300).
	function client:steerSwitch(on)
		env.InputUtil.IsGamepadUIEnabled = function() return on end
		shown, popups, returns, focused, ui = {}, {}, {}, nil, false
		panels, active, current = {}, nil, nil
		self:event("INPUT_DEVICE_INTERFACE_TRANSITION", on and 1 or 0, on and 0 or 1)
		self:settle()
	end
	-- LT and RT: the window before or after this one (FM:309-331).
	function client:padPage(by) return focus(at(shown, focused) + by) end
	function client:padAt() return current end
	function client:padIn() return ui and focused or nil end
	function client:restrict(on)
		if on then
			self:event("ADDON_RESTRICTION_STATE_CHANGED", 0, 1)
			self.combat, self.restricted = true, true
			self:event("PLAYER_REGEN_DISABLED")
		else
			self.combat = false
			self:event("PLAYER_REGEN_ENABLED")
			self.restricted = false
			self:event("ADDON_RESTRICTION_STATE_CHANGED", 0, 0)
		end
	end
end
