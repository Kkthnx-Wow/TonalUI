-- What the game's chat does with a controller (Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua and .xml). Only with options.gamepad.
-- client:focusChat() is the way in from the controller menu, client:leaveChat() the way out, client:shoulder("left" or "right") LB and RB.
-- client:navButtons(frame) lists what the d-pad would find below a frame and an addon made. frame.footer is the bar with hints.
return function(_, client, env)
	local dock = env.GENERAL_CHAT_DOCK
	local more, strip = dock.overflowButton, dock.scrollFrame

	-- The two signs in the row, 19x19 and hidden at first (FloatingChatFrame.xml:205-224). Their functions are those of
	-- InputIconTexture.lua:719-753, where a state is a number: 1 pressable, 2 focused, 3 disabled.
	local STATES = { "NormalTexture", "ActiveTexture", "DisabledTexture" }
	local PARTS = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture", "LoadBar", "HoldIndicatorBG", "LoadBarBG", "LoadBarGlow", "HoldIndicator", "SpinnerTip" }
	local function tabHint(key, button, corner)
		local f = env.CreateFrame("Frame", nil, dock)
		dock[key] = f
		f:SetSize(19, 19)
		f:SetPoint(corner)
		f.mappedButtonKey = env[button]
		for i, part in ipairs(PARTS) do
			f[part] = f:CreateTexture()
			f[part]:SetAllPoints(f)
			f[part]:SetAtlas("gamepad-" .. part)
			f[part]:SetShown(i == 1)
		end
		function f:SetUsableState(state)
			if self.usableState == state then return end
			self.usableState = state
			for i, part in ipairs(STATES) do self[part]:SetShown(i == state) end
		end
		function f:SetPressable() self:SetUsableState(1) end
		function f:SetDisabled() self:SetUsableState(3) end
		f:Hide()
		return f
	end
	local left, right = tabHint("LeftTabHint", "GAMEPAD_SHOULDER_LEFT", "BOTTOMLEFT"), tabHint("RightTabHint", "GAMEPAD_SHOULDER_RIGHT", "BOTTOMRIGHT")

	-- FCFDock_UpdateTabs, 2318-2432, what is different with a controller.
	local update = env.FCFDock_UpdateTabs
	env.FCFDock_UpdateTabs = function(which)
		update(which)
		local fixed, moving, count = nil, nil, 0
		for _, frame in ipairs(env.FCFDock_GetChatFrames(dock)) do
			local tab = env[frame:GetName() .. "Tab"]
			if frame.isStaticDocked then
				if not fixed then tab:ClearAllPoints(); tab:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 1, 0) end
				fixed = tab
			else
				moving, count = tab, count + 1
			end
		end
		right:ClearAllPoints()
		if count * 60 > strip:GetWidth() - right:GetWidth() - 3 then
			more:Show()
			right:SetPoint("BOTTOMRIGHT")
			more:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT", -3, 0)
		else
			more:Hide()
			right:SetPoint("BOTTOMLEFT", moving or fixed, "BOTTOMRIGHT", 1, 0)
		end
	end
	env.FCFDock_UpdateTabs(dock)

	-- PromptedBinding.lua:512: shown with the bar, and with a condition the sign is pressable or not. The dock takes these
	-- two functions when it is set up, so a hook on their names never runs (FloatingChatFrame.lua:2099, 2106).
	local prompts = { { left, left.SetPressable, left.SetDisabled }, { right, right.SetPressable, right.SetDisabled } }
	function dock:ActivateFooterBindings()
		local frames, selected = env.FCFDock_GetChatFrames(dock), env.FCFDock_GetSelectedWindow(dock)
		prompts[1][frames[1] ~= selected and 2 or 3](left)
		prompts[2][frames[#frames] ~= selected and 2 or 3](right)
		left:Show(); right:Show()
	end
	function dock:DeactivateFooterBindings() left:Hide(); right:Hide() end

	-- GamepadMode.FrameControlsManager: one frame at a time.
	local active
	local manager = {}
	function manager:FrameShown(frame)
		if active == frame then return end
		local old = active
		active = frame
		if old then old:UnfocusGamepad() end
		client:panel(frame)
		frame:FocusGamepad()
	end
	function manager:FrameHidden(frame)
		if active == frame then active = nil; frame:UnfocusGamepad() end
	end

	local function outfit(frame)
		if frame.FocusGamepad then return end
		frame.ScrollBar.Track = env.CreateFrame("Frame", nil, frame.ScrollBar)
		frame.ScrollBar.Track.Thumb = env.CreateFrame("Button", nil, frame.ScrollBar.Track)
		function frame:HasGamepadFocus() return self.editBox:HasFocus() end
		function frame:SetGamepadFocus() manager:FrameShown(self) end
		function frame:ClearGamepadFocus() manager:FrameHidden(self) end
		function frame:FocusGamepad()
			env.GamepadScrollBarHint:SetOwner(self.ScrollBar.Track.Thumb, "CENTER")
			env.GamepadScrollBarHint:Show()
			env.FCF_FadeInChatFrame(self)
			if self.isDocked then dock:ActivateFooterBindings() end
			self.footer:Show()
			self.editBox:Show()
			self.editBox:SetFocus()
		end
		function frame:UnfocusGamepad()
			self.footer:Hide()
			self.editBox:ClearFocus()
			if self.isDocked then dock:DeactivateFooterBindings() end
		end
		-- Shared/ChatFrameEditBox.lua:406-425
		frame.editBox:SetScript("OnEditFocusGained", function() frame:SetGamepadFocus() end)
		frame.editBox:SetScript("OnEditFocusLost", function() frame:ClearGamepadFocus() end)
		-- CreateFooter, 211-230: it hangs on the lower edge of the typing field.
		frame.footer = client:hintBar(frame, { { "PAD1", "Send" }, { "PAD3", "Chat Channels" }, { "PAD4", "Tab Settings" }, { "PAD2", "Back" } }, { at = frame.editBox })
	end
	-- Not before the client knows the controller, so with pad.late after the addon has loaded.
	local ready = false
	env.EventUtil.ContinueOnVariablesLoaded(function()
		ready = true
		for _, name in ipairs(env.CHAT_FRAMES) do outfit(env[name]) end
	end)
	-- The game has its ten windows from the start. Here they are made when they open, before the addon hears of it.
	local add = env.FCFDock_AddChatFrame
	env.FCFDock_AddChatFrame = function(which, frame, ...)
		if ready then outfit(frame) end
		return add(which, frame, ...)
	end

	-- UI/Radials/GamepadRadial.lua:606: only when the open window is shown.
	function client:focusChat()
		local frame = env.FCFDock_GetSelectedWindow(dock)
		if frame:IsShown() then frame:SetGamepadFocus() end
	end
	function client:leaveChat() env.FCFDock_GetSelectedWindow(dock):ClearGamepadFocus() end
	-- SelectNextWindow, 2125-2155, and FCFDock_SelectWindow, 2297-2312
	function client:shoulder(side)
		local frames, by, now = env.FCFDock_GetChatFrames(dock), side == "left" and -1 or 1, env.FCFDock_GetSelectedWindow(dock)
		for i, frame in ipairs(frames) do
			if frame == now then
				local to, had = frames[i + by], now:HasGamepadFocus()
				if to then
					self:selectChat(to)
					if had then to:SetGamepadFocus() end
				end
				return
			end
		end
	end

	-- Blizzard_GamepadSmartNavigation/Utility.lua: every button and typing field below a frame, unless it or a frame above it
	-- is marked. The mark is an attribute of a protected helper, so not in combat.
	local ignored, made = {}, {}
	env.SmartNavigation_MarkFrameIgnored = function(frame, alone)
		assert(not client.combat and not client.restricted, "blocked in combat: SmartNavigation_MarkFrameIgnored")
		assert(frame and not alone)
		ignored[frame] = true
	end
	-- SmartNavigation.lua:255-265, 809-898, 1799-1804: a frame made below one that had the focus since it was last shown makes the
	-- game look for buttons again, in the run of whoever made it. From an addon that is refused while the restriction of a fight lasts,
	-- which can be a moment longer than the fight: client.restricted.
	local panels = {}
	function client:panel(frame)
		if panels[frame] == nil then frame:HookScript("OnHide", function() panels[frame] = false end) end
		panels[frame] = true
	end
	env.C_RestrictedActions = env.C_RestrictedActions or {}
	env.C_RestrictedActions.IsAddOnRestrictionActive = function(kind)
		assert(kind == env.Enum.AddOnRestrictionType.Combat and kind)
		return (client.combat or client.restricted) and true or false
	end
	env.Enum.AddOnRestrictionType = env.Enum.AddOnRestrictionType or {}
	env.Enum.AddOnRestrictionType.Combat = 0
	local create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, ...)
		local f = create(kind, name, parent, ...)
		if not debug.getinfo(2, "S").source:find("tests[/\\]") then
			made[f] = true
			local up = (client.combat or client.restricted) and parent
			while up do
				assert(not panels[up], "blocked in combat: a frame made below one that had the focus")
				up = up.parent
			end
		end
		return f
	end
	-- FCF_Close: out of the row first, and hidden after.
	function client:closeChat(frame)
		env.FCFDock_RemoveChatFrame(dock, frame)
		frame:Hide()
	end
	function client:navButtons(frame)
		local found = {}
		local function look(w)
			if ignored[w] then return end
			if w.kind == "Button" and made[w] then found[#found + 1] = w end
			for _, one in ipairs(w.children) do if one.isFrame then look(one) end end
		end
		look(frame)
		return found
	end
end
