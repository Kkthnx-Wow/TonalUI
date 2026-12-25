-- The part of the stand-in client that knows the controller hints of windows. Only with options.gamepad.
-- client:hintBar(parent, prompts, { at = frame }) makes a bar as a window does. prompts = { { "PAD1" or { key, key }, "Words", off = true, gone = true }, ... }.
-- It has bar.legend, bar.prompts to change, bar:Refresh(), bar:Show(), bar:Hide() and bar:SetParent(frame). A prompt that is gone is not made until it comes.
-- client:hintChat() is the bar below the line one types in. client:hintScroll(thumb) puts the sign of the stick on a scroll bar.
-- client:hintArt(frame) lists what still shows the game's art below a frame. client.madeInCombat counts frames an addon made in a fight.
-- The skip buttons of films exist once the settings of the game are loaded (pad.late), and with pad.skips = "late" only after client:hintSkips().
-- A prompt with hold = 0.5 asks for a press of that many seconds. bar:Hold(i, true) presses its button, bar:Hold(i, false) lets go. bar.done is the last action that was held long enough. client:swept(cooldown) is how full a
-- cooldown is, from 0 to 1, or nil. With pad.scales every frame reports the scale it has at 1080p, and ours that of the resolution.
-- GS is Blizzard_GamepadSharedUtility. The functions have the game's names and call each other by name as the game does.
return function(_, client, env, options)
	local B, getinfo = client.build, debug.getinfo
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local pad = options.pad or {}
	local function addon(level) return not getinfo(level + 1, "S").source:find("tests[/\\]") end

	client.madeInCombat = 0
	local create = env.CreateFrame
	-- The game's interface is as large as the screen at 1080p. A frame that ignores its parent has the scale it was given, and no other.
	local BASE, alone = pad.scales and 768 / 1080 or 1, setmetatable({}, { __mode = "k" })
	local function scaleOf(w)
		local by = 1
		while w do
			by = by * (w.scale or 1)
			if alone[w] then return by end
			w = w:GetParent()
		end
		return by * BASE
	end
	env.CreateFrame = function(...)
		if client.combat and addon(2) then client.madeInCombat = client.madeInCombat + 1 end
		local made = create(...)
		if pad.scales then
			function made:SetIgnoreParentScale(on) alone[self] = on or nil end
			made.GetEffectiveScale = scaleOf
		end
		return made
	end
	local special = client.special.Cooldown
	client.special.Cooldown = function(c)
		special(c)
		local clear = c.Clear
		function c:SetCooldownDuration(seconds) assert(type(seconds) == "number" and seconds > 0); self.began, self.lasts = client.time, seconds end
		function c:Clear() clear(self); self.began, self.lasts = nil, nil end
	end
	function client:swept(c)
		local share = c.lasts and (self.time - c.began) / c.lasts
		return share and share < 1 and share or nil
	end

	-- What the game measures: an addon may neither place nor size, show or fill it.
	local LOCKED = { "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "SetParent", "SetShown", "Show", "Hide", "SetText", "SetFont", "SetFontHeight", "SetFontObject", "SetFrameLevel", "SetFrameStrata" }
	local function lock(w)
		for _, name in ipairs(LOCKED) do
			local real = w[name]
			if real then w[name] = function(...)
				if addon(2) then error("an addon changed what the game measures: " .. name, 2) end
				return real(...)
			end end
		end
		if w.isFrame then
			-- The product of all scales up to the interface, as in the game.
			w.GetEffectiveScale = scaleOf
		end
		return w
	end

	-- -----------------------------------------------------------------------
	-- Signs (Blizzard_SharedXML/Shared/InputIcons/InputIconTexture.xml and .lua:596-795)
	-- -----------------------------------------------------------------------

	local STATES = { "NormalTexture", "HoverTexture", "PressedTexture", "ActiveTexture", "DisabledTexture" }
	-- Shown while the button is held, or while it is not.
	local HOLDING = { LoadBar = true, LoadBarBG = true, LoadBarGlow = true, SpinnerTip = true, HoldIndicatorBG = false, HoldIndicator = false }
	local manager = env.InputDeviceIconSetManager
	-- free: nothing of the game hangs on it, so an addon may place it.
	local function inputIcon(parent, width, height, free)
		local f = child(parent, "Frame", nil, width or 24, height or 24)
		if not free then lock(f) end
		for _, key in ipairs(STATES) do f[key] = pic(f, key); f[key]:Hide() end
		for key in pairs(HOLDING) do f[key] = pic(f, key); f[key]:Hide() end
		f.mappedButtonKey, f.textureState, f.isHoldAction = "PAD1", "NormalTexture", false
		f.NormalTexture:Show()
		function f:RefreshIconTextures()
			for _, key in ipairs(STATES) do self[key]:SetAtlas("gamepad-" .. manager:GetActiveInputDeviceIconSet() .. self.mappedButtonKey .. key) end
			self:SetHoldState(false)
			self.HoldIndicatorBG:SetShown(self.isHoldAction); self.HoldIndicator:SetShown(self.isHoldAction)
		end
		function f:SetInputKey(key) assert(type(key) == "string"); self.mappedButtonKey = key; self:RefreshIconTextures() end
		function f:SetTextureState(state) self[self.textureState]:Hide(); self[state]:Show(); self.textureState = state end
		function f:SetPressable() self:SetTextureState("NormalTexture") end
		function f:SetDisabled() self:SetTextureState("DisabledTexture") end
		function f:SetIsHoldAction(on) self.isHoldAction = on; self:RefreshIconTextures() end
		function f:SetHoldState(on)
			for key, held in pairs(HOLDING) do self[key]:SetShown(held == on) end
		end
		-- The animation of the game: it writes the opacity of the glow itself, whatever an addon set, and leaves it at the last value.
		local anim = {}
		f.HoldAnim = anim
		function anim:Play()
			if self.runs then return end
			local began = client.time
			self.runs = env.C_Timer.NewTicker(0, function()
				local share = math.min(1, (client.time - began) / self.lasts)
				f.LoadBarGlow.alpha = share
				if share == 1 then self:Stop() end
			end)
		end
		function anim:Stop() if self.runs then self.runs:Cancel(); self.runs = nil; f:SetHoldState(false) end end
		function f:BeginHold(seconds) assert(self.isHoldAction); self:SetHoldState(true); anim.lasts = seconds; anim:Play() end
		function f:EndHold() assert(self.isHoldAction); anim:Stop() end
		manager:RegisterActiveInputDeviceIconSetUpdatedCallback(function(self) self:RefreshIconTextures() end, f)
		f:RefreshIconTextures()
		return f
	end

	-- -----------------------------------------------------------------------
	-- Signs on buttons with words (GS/FrameReformUtility.lua:25-152)
	-- With pad.bare the game's scripts replace what an addon hooked before.
	-- -----------------------------------------------------------------------

	env.GamepadMode = env.GamepadMode or {}
	local Mode = env.GamepadMode
	function Mode.AddGamepadIconToButton(button, key, opts)
		assert(type(key) == "string"); opts = opts or {}
		local before = #client.widgets
		local size = math.floor(button:GetHeight() * 0.8)
		local icon = inputIcon(button, size, size)
		icon:SetInputKey(key); icon:SetIsHoldAction(opts.isHoldAction)
		icon.gamepadShown = true
		Mode.UpdateGamepadIconAnchor(icon, opts)
		for _, script in ipairs({ "OnEnable", "OnDisable" }) do
			-- The game keeps what it reads here in a function of its own and goes on, so a handler of an addon would taint all that follows.
			local first = button:GetScript(script)
			local by = first and debug.getinfo(first, "S").source:match("([%w_]+)%.lua$") or ""
			if first and not (by:find("^fake") or by:find("^test_") or by:find("^render")) then client.errors[#client.errors + 1] = "the game read a handler of an addon: " .. script .. " from " .. by end
			if pad.bare then first = nil end
			button:SetScript(script, function(self) if first then first(self) end; Mode.UpdateGamepadIconAnchor(icon, opts) end)
		end
		client:remember(before)
		return icon
	end
	function Mode.UpdateGamepadIconAnchor(icon)
		local button = icon:GetParent()
		local on = button:IsEnabled() and icon.gamepadShown
		icon:SetShown(on)
		local text = button:GetFontString()
		text:ClearAllPoints(); text:SetPoint("CENTER", button, "CENTER", on and (icon:GetWidth() + 3) / 2 or 0, 0)
		icon:ClearAllPoints(); icon:SetPoint("RIGHT", text, "LEFT", -3, 0)
	end
	function Mode.SetGamepadIconShown(icon, on) icon.gamepadShown = on; Mode.UpdateGamepadIconAnchor(icon) end

	-- The signs beside search fields and filters. The windows that load later call this while they are made.
	function client.fieldSign(parent, name, key, size, at_)
		local icon = inputIcon(parent, size, size, true)
		icon:SetInputKey(key); icon:SetPoint("RIGHT", at_ or parent, "LEFT", -7, 0); icon:Hide()
		parent[name] = icon
		return icon
	end
	do
		local before = #client.widgets
		client.fieldSign(env.ContainerFrameCombinedBags, "SearchBoxIcon", "PADBACK", 18, env.BagItemSearchBox)
		client:remember(before)
	end

	-- -----------------------------------------------------------------------
	-- One prompt (GS/InputPrompts/InputPrompts.xml and .lua)
	-- -----------------------------------------------------------------------

	local function newPrompt(parent, two)
		local p = lock(child(parent, "Frame", nil, 24, 24))
		p.InputIcon1 = at(inputIcon(p), "TOPLEFT")
		p.InputIcons = { p.InputIcon1 }
		if two then
			p.IconDivider1 = at(inputIcon(p, 16, 16), "LEFT", p.InputIcon1, "RIGHT", 4, 0)
			p.IconDividers = { p.IconDivider1 }
			p.InputIcon2 = at(inputIcon(p), "LEFT", p.IconDivider1, "RIGHT", 4, 0)
			p.InputIcons[2] = p.InputIcon2
		end
		p.ControlDescText = at(lock(child(p, "Frame", nil, 45.2, 11.9)), "LEFT", p.InputIcon2 or p.InputIcon1, "RIGHT", 4, 0)
		p.ControlDescText.FontString = at(lock(words(p.ControlDescText, "Default", B.GOLD, 12)), "CENTER")
		function p:SetPromptInputIconKey(i, key) if self.InputIcons[i] then self.InputIcons[i]:SetInputKey(key) end end
		function p:SetDividerType(key)
			for i, divider in ipairs(self.IconDividers or {}) do
				divider:SetInputKey(key)
				divider:SetPoint("LEFT", self.InputIcons[i], "RIGHT", 2, -2); self.InputIcons[i + 1]:SetPoint("LEFT", divider, "RIGHT", 2, 2)
				divider:SetWidth(16); divider:SetHeight(24)
			end
			self:RefreshInputPromptSize()
		end
		function p:SetPromptText(text)
			self.ControlDescText.FontString:SetText(text)
			self.ControlDescText:SetWidth(self.ControlDescText.FontString:GetWidth())
			self:RefreshInputPromptSize()
		end
		function p:RefreshInputPromptSize() self:SetWidth(24 + (self.InputIcon2 and 44 or 0) + 4 + self.ControlDescText:GetWidth()) end
		function p:SetIsHoldAction(on) for _, icon in ipairs(self.InputIcons) do icon:SetIsHoldAction(on) end end
		function p:BeginHold(seconds) for _, icon in ipairs(self.InputIcons) do icon:BeginHold(seconds) end end
		function p:EndHold() for _, icon in ipairs(self.InputIcons) do icon:EndHold() end end
		local function usable(self, how, alpha)
			for _, icon in ipairs(self.InputIcons) do icon[how](icon) end
			for _, divider in ipairs(self.IconDividers or {}) do divider[how](divider) end
			self.ControlDescText:SetAlpha(alpha)
		end
		function p:EnablePrompt() usable(self, "SetPressable", 1) end
		function p:DisablePrompt() usable(self, "SetDisabled", 0.5) end
		return p
	end

	-- -----------------------------------------------------------------------
	-- The bar (GS/InputPrompts/InputLegendPromptGroup.lua)
	-- -----------------------------------------------------------------------

	local Legend = {}
	function Legend:RefreshWithPromptedBindings(list)
		for _, frame in pairs(self.promptFrames) do frame:Hide() end
		for _, one in ipairs(list) do
			local prompt = self:GetOrCreatePromptFrameUsingTemplateAndInputs(one.keys)
			prompt:SetPromptText(one[2])
			prompt:SetIsHoldAction(one.hold ~= nil)
			if one.off then prompt:DisablePrompt() else prompt:EnablePrompt() end
			prompt:Show()
		end
		self:ApplyDefaultPromptPositioning()
	end
	function Legend:GetOrCreatePromptFrameUsingTemplateAndInputs(keys)
		local key = table.concat(keys)
		if self.promptFrames[key] then return self.promptFrames[key] end
		local before = #client.widgets
		local prompt = newPrompt(self.promptContainerFrame, keys[2] ~= nil)
		self.promptFrames[key] = prompt
		table.insert(self.promptFramesAddOrder, key)
		prompt:SetPoint("TOPLEFT", 0, 0)
		for i, one in ipairs(keys) do prompt:SetPromptInputIconKey(i, one) end
		prompt:SetDividerType("SLASH")
		client:remember(before)
		return prompt
	end
	function Legend:ApplyDefaultPromptPositioning()
		local x = 10
		for _, key in ipairs(self.promptFramesAddOrder) do
			local prompt = self.promptFrames[key]
			if prompt:IsShown() then prompt:SetPoint("TOPLEFT", self.promptContainerFrame, x, -10); x = x + prompt:GetWidth() + 15 end
		end
		-- Without a prompt the game asks for a width of -5, which draws nothing.
		local wide = math.max(0, x - 15 + 10)
		self.promptContainerFrame:SetSize(wide, 44); self:SetSize(wide, 44)
	end
	env.InputPromptLegends = {}
	function env.InputPromptLegends.CreateInputLegend(parent, key)
		local before = #client.widgets
		local legend = lock(child(parent, "Frame"))
		for name, fn in pairs(Legend) do legend[name] = fn end
		parent[key] = legend
		legend.promptMap, legend.promptFrames, legend.promptFramesAddOrder, legend.actions = {}, {}, {}, {}
		local back = at(lock(child(legend)), "TOPLEFT", legend, "TOPLEFT")
		legend.promptContainerFrame = back
		back.backgroundSlot, back.backgroundBorder = pic(back, "gamepad-footer-slot-bg"), pic(back, "gamepad-footer-slot-frameneutral")
		back:SetFrameLevel(4)
		client:remember(before)
		return legend
	end

	-- -----------------------------------------------------------------------
	-- What a window has (GS/PromptedBindings/PromptedBindingFooter.lua)
	-- -----------------------------------------------------------------------

	local count = 0
	function client:hintBar(parent, prompts, more)
		count = count + 1
		local bar = { prompts = prompts, isShown = false, name = "Test" .. count .. "inputLegend" }
		for _, one in ipairs(prompts) do one.keys = type(one[1]) == "table" and one[1] or { one[1] } end
		function bar:ApplyInputLegendAttachment()
			if not self.legend then return end
			self.legend:ClearAllPoints(); self.legend:SetParent(parent)
			self.legend:SetPoint("TOPLEFT", more and more.at or parent, "BOTTOMLEFT", 0, 0)
		end
		function bar:SetParent(frame) parent = frame; self:ApplyInputLegendAttachment() end
		function bar:Refresh()
			if not self.legend then
				self.legend = env.InputPromptLegends.CreateInputLegend(parent, self.name)
				self:ApplyInputLegendAttachment()
				for _, one in ipairs(self.prompts) do if not one.gone then self.legend:GetOrCreatePromptFrameUsingTemplateAndInputs(one.keys) end end
			end
			local list = {}
			for _, one in ipairs(self.prompts) do
				one.keys = one.keys or type(one[1]) == "table" and one[1] or { one[1] }
				if not one.gone then list[#list + 1] = one end
			end
			self.legend:RefreshWithPromptedBindings(list)
			-- RefreshBindingGroup binds the keys anew, which gives up a press without a word to the prompt (GS/PromptedBindings/PromptedBinding.lua:659-667).
			if self.timer then self.timer:Cancel(); self.timer = nil end
			if self.isShown then self.legend:Show() else self.legend:Hide() end
		end
		function bar:Show() if not self.isShown then self.isShown = true; self:Refresh() end end
		function bar:Hide() if self.isShown then self.isShown = false; self.legend:Hide() end end
		function bar:Prompt(i) return self.legend.promptFrames[self.legend.promptFramesAddOrder[i]] end
		-- HandleHoldBinding (GS/PromptedBindings/PromptedBinding.lua:197-240): after the time is over the game no longer tells the prompt that the button came up.
		function bar:Hold(i, down)
			local one, prompt = self.prompts[i], self:Prompt(i)
			if down then
				prompt:BeginHold(one.hold)
				self.timer = env.C_Timer.NewTimer(one.hold, function() self.timer, self.done = nil, one[2] end)
			elseif self.timer then
				self.timer:Cancel(); self.timer = nil
				prompt:EndHold()
			end
		end
		-- Finalize
		bar:Refresh()
		return bar
	end

	-- Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.lua:206-233, in the order in which the bar shows them.
	function client:hintChat()
		local frame = env.ChatFrame1
		return self:hintBar(frame, { { "PAD1", "Send" }, { "PAD3", "Chat Channels" }, { "PAD4", "Tab Settings" }, { "PAD2", "Back" } }, { at = frame.editBox })
	end

	-- -----------------------------------------------------------------------
	-- The stick on scroll bars (GS/InputPrompts/ScrollBarHint.xml)
	-- -----------------------------------------------------------------------

	local before = #client.widgets
	local hint = lock(child(env.UIParent, "Frame", "GamepadScrollBarHint", 32, 32))
	hint.Texture = hint:CreateTexture(nil, "ARTWORK", nil, 1)
	hint.Texture:SetAtlas("gamepad-xbox1-stick-updown-flat-normal")
	at(hint.Texture, "TOPLEFT", -8, 8); at(hint.Texture, "BOTTOMRIGHT", 8, -8)
	hint:Hide()
	function hint:SetOwner(owner, anchor, x, y) self:ClearAllPoints(); self:SetParent(owner); self:SetPoint("CENTER", owner, anchor, x or 0, y or 0) end
	client:remember(before)
	function client:hintScroll(thumb) hint:SetOwner(thumb, "CENTER"); hint:Show(); return hint end

	-- -----------------------------------------------------------------------
	-- The skip buttons (Blizzard_Gamepad/UI/CinematicMovie.lua, UI/ConsoleHUD/ConsoleTemplates.xml and .lua)
	-- -----------------------------------------------------------------------

	function env.GamepadMode.CreateHoldButtonWithTextFromTemplate(name, parent, done, text)
		local first = #client.widgets
		local b = lock(child(parent, "Button", name, 174, 32))
		b.Icons = {}
		for i = 1, 3 do
			local icon = b:CreateTexture(); icon:SetSize(32, 32); icon:Hide()
			b["icon" .. i], b.Icons[i] = icon, icon
		end
		b.icon1:SetPoint("LEFT"); b.icon1:SetAtlas("gamepad-xbox1-menu-normal"); b.icon1:Show()
		b.text = at(lock(words(b, text, B.WHITE, 16)), "LEFT", b.icon1, "RIGHT", 5, 0)
		function b:RefreshWidth() self:SetWidth(math.max(0, self.text:GetStringWidth() - 20)) end
		function b:SetButtonScale(by) for _, icon in ipairs(self.Icons) do icon:SetScale(by) end end
		function b:TimerFinished() done() end
		b.heldFor, b.held = 0, false
		b:SetScale(0.9)
		b:SetScript("OnShow", function(self) self:SetButtonScale(1) end)
		b:SetScript("OnClick", function(self, _, down) self.held = down or false; self:SetButtonScale(down and 0.9 or 1) end)
		b:SetScript("OnUpdate", function(self, elapsed)
			self.heldFor = self.held and self.heldFor + elapsed or 0
			self.text:SetText(self.held and text .. " " .. math.floor((1.5 - self.heldFor) * 3) or text); self:RefreshWidth()
		end)
		b:RefreshWidth()
		client:remember(first)
		return b
	end
	local function setUp(name, parent) at(env.GamepadMode.CreateHoldButtonWithTextFromTemplate(name, parent, function() end, "Skip"), "TOPRIGHT", -100, -5) end
	function client:hintSkips()
		setUp("GamepadMovieSkipButton", env.MovieFrame); setUp("GamepadCinematicSkipButton", env.CinematicFrame)
	end
	env.EventUtil.ContinueOnVariablesLoaded(function() if pad.skips ~= "late" then client:hintSkips() end end)

	-- -----------------------------------------------------------------------

	-- Names of the game's pictures and words below a frame that a player would see.
	function client:hintArt(frame)
		local found = {}
		local function look(w, alpha)
			if not w.shown then return end
			alpha = alpha * w.alpha
			if alpha <= 0.002 then return end
			local ours = tostring(w.texture or w.font or ""):find("TonalUI", 1, true)
			if not w.isFrame and w.kind ~= "MaskTexture" and not ours and (w.texture or w.text and w.text ~= "") then found[#found + 1] = tostring(w.texture or w.text) end
			for _, one in ipairs(w.children) do look(one, alpha) end
		end
		look(frame, 1)
		return found
	end
end
