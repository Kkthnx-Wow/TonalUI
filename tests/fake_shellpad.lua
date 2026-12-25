-- What the game keeps around the playing field with a controller. Only with options.gamepad.
-- Its buffs and debuffs (Blizzard_BuffFrame/BuffFrame.lua, .xml and BuffFrameTemplates.xml), its menu and bag bar (Blizzard_ActionBar/Shared/MainActionBar.lua:31-40)
-- and the button above its quest tracker (Blizzard_ObjectiveTracker.lua:335-337).
-- client.carried = { helpful = { {...} }, harmful = { {...} } } with icon, count, left (seconds), kind ("Magic", or Fake.hide("Magic")), enchant = true; then client:auras().
-- client:auraScale(scale) is the size of icons in Edit Mode, client:auraExample(on) its examples. client:auraFocus() is "Buffs" in the controller menu.
-- client:aurasClean() tells what an addon wrote into these frames. Only the game may show, move, size or fill them, so that fails at once.
return function(Fake, client, env)
	client.carried = { helpful = {}, harmful = {} }
	local COLORS = { None = { 0.8, 0, 0 }, Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }
	-- FrameXMLUtil/AuraUtil.lua:609 and Mainline/AuraUtil.lua:20. The game may look up a hidden name, an addon may not.
	local function known(kind)
		kind = Fake.reveal(kind)
		return COLORS[kind] and kind or "None"
	end
	function env.AuraUtil.GetAuraBorderColor(kind)
		assert(not Fake.isHidden(kind), "a hidden value as a key")
		local c = COLORS[known(kind)]
		return { GetRGB = function() return c[1], c[2], c[3] end }
	end
	function env.AuraUtil.SetAuraBorderAtlas(border, kind, signs) border:SetAtlas("ui-debuff-border-" .. known(kind):lower() .. (signs and "-icon" or "-noicon")) end

	-- Places, sizes and whether they show are the game's.
	local ours = { "SetPoint", "SetPointBase", "ClearAllPoints", "ClearAllPointsBase", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "Show", "Hide", "SetShown", "SetParent", "SetFrameLevel", "SetTexture", "SetAtlas", "SetText" }
	local watched = {}
	local function guard(w, free)
		for _, name in ipairs(ours) do
			local fn = w[name]
			if fn and not (free and free[name]) then
				w[name] = function(...)
					assert(debug.getinfo(2, "S").source:find("tests[/\\]") or debug.getinfo(2, "S").what == "C", "an addon calls " .. name .. " on the game's buffs")
					return fn(...)
				end
			end
		end
		watched[#watched + 1] = w
		return w
	end
	-- Nothing new may be made on these in a fight.
	local function fixed(frame)
		for _, name in ipairs({ "CreateTexture", "CreateMaskTexture", "CreateFontString" }) do
			local fn = frame[name]
			frame[name] = function(...) assert(not client.combat, "made in combat: " .. name); return fn(...) end
		end
		return guard(frame)
	end
	local create = env.CreateFrame
	local onAuras = {}
	env.CreateFrame = function(kind, name, parent, template)
		assert(not (client.combat and onAuras[parent]), "a frame made in combat on the game's buffs")
		return create(kind, name, parent, template)
	end

	local function region(owner, kind, layer, wide, high)
		local r = kind == "FontString" and owner:CreateFontString(nil, layer, "x") or owner:CreateTexture(nil, layer)
		if wide then r:SetSize(wide, high) end
		return r
	end

	local function newButton(parent)
		local b = env.CreateFrame("Button", nil, parent)
		b:SetSize(30, 40)
		b.Icon, b.Duration = region(b, "Texture", "BACKGROUND", 30, 30), region(b, "FontString", "BACKGROUND")
		b.Icon:SetPoint("TOP")
		b.Duration:SetPoint("TOP", b.Icon, "BOTTOM")
		b.Duration:Hide()
		b.DebuffBorder, b.TempEnchantBorder = region(b, "Texture", "OVERLAY", 40, 40), region(b, "Texture", "OVERLAY", 32, 32)
		b.DebuffBorder:SetPoint("CENTER", b.Icon, "CENTER")
		b.TempEnchantBorder:SetPoint("CENTER", b.Icon, "CENTER")
		b.TempEnchantBorder:SetTexture("Interface\\Buttons\\UI-TempEnchant-Border")
		b.Symbol, b.Count = region(b, "FontString", "OVERLAY"), region(b, "FontString", "OVERLAY")
		b.Symbol:SetPoint("TOPLEFT", 2, -2)
		b.Count:SetPoint("BOTTOMRIGHT", b.Icon, "BOTTOMRIGHT", -2, 2)
		function b:UpdateAuraType(kind)
			self.auraType = kind
			self.Symbol:Hide()
			if kind == "Debuff" or kind == "DeadlyDebuff" then env.AuraUtil.SetAuraBorderAtlas(self.DebuffBorder) end
			if kind then
				self.DebuffBorder:SetShown(kind == "Debuff" or kind == "DeadlyDebuff")
				self.TempEnchantBorder:SetShown(kind == "TempEnchant")
			end
		end
		function b:Update(info)
			if self.isExample then return end
			self:UpdateAuraType(info.auraType)
			self.buttonInfo = info
			if self.auraType == "Debuff" or self.auraType == "DeadlyDebuff" then env.AuraUtil.SetAuraBorderAtlas(self.DebuffBorder, info.debuffType, self:GetParent().showDispelType) end
			self.Duration:SetShown(info.left ~= nil)
			if info.left then self.Duration:SetText(info.left >= 60 and math.floor(info.left / 60) .. " m" or info.left .. " s") end
			self.Icon:SetTexture(info.texture)
			self.Count:SetText(info.count)
			self.Count:SetShown(info.count > 1)
		end
		b:SetScript("OnClick", function(self, mouse) if mouse == "RightButton" and self.auraType ~= "Debuff" then client.cancelled = self.buttonInfo end end)
		b:UpdateAuraType(nil)
		b:Hide()
		for _, key in ipairs({ "Icon", "DebuffBorder", "TempEnchantBorder", "Duration", "Symbol", "Count" }) do guard(b[key]) end
		onAuras[b] = true
		return fixed(b)
	end

	local function outfit(frame, most, auraType)
		local box = env.CreateFrame("Frame", nil, frame)
		box:SetSize(1, 1)
		-- The buffs hang on the button that folds them, also while it is hidden, as always with a controller (BuffFrame.lua:603-664, 709, 878).
		if frame == env.BuffFrame then
			local fold = env.CreateFrame("CheckButton", nil, frame)
			fold:SetSize(15, 30)
			fold:Hide()
			-- The stand-in does not count the scale of a frame for its place, so its size grows. It still reports its own.
			function fold:GetWidth() return 15 end
			frame.CollapseAndExpandButton = fold
			watched[#watched + 1], onAuras[fold] = fold, true
		end
		function frame:UpdateAuraContainerAnchor()
			local fold, right, side = self.CollapseAndExpandButton, box.addIconsToRight, box.addIconsToRight and "LEFT" or "RIGHT"
			box:ClearAllPoints()
			if fold then
				fold:ClearAllPoints()
				fold:SetPoint("TOP" .. side, self, "TOP" .. side)
				if box.isHorizontal then box:SetPoint("TOP" .. side, fold, right and "TOPRIGHT" or "TOPLEFT") else box:SetPoint("TOP" .. side, fold, "BOTTOM" .. side) end
				fold:SetScale(box.iconScale or 1)
				fold:SetSize(15 * fold:GetScale(), 30 * fold:GetScale())
			else
				box:SetPoint("TOP" .. side)
			end
		end
		-- EditModeSystemTemplates.lua:385-407, 2028: the anchor first, then the settings.
		function frame:UpdateSystem(set)
			for key, value in pairs(set or {}) do box[key] = value end
			self:UpdateGridLayout()
		end
		box.isHorizontal, box.addIconsToRight = true, false
		box.iconScale, box.iconStride, box.iconPadding = 1, frame == env.BuffFrame and 11 or 8, 5
		frame.AuraContainer, frame.auraFrames, frame.auraInfo = box, {}, {}
		for i = 1, most do frame.auraFrames[i] = newButton(box) end
		function box:UpdateGridLayout(auras)
			for i, b in ipairs(auras) do
				b:SetScale(self.iconScale)
				b:SetSize(30, 40)
				b.Icon:ClearAllPoints()
				b.Icon:SetPoint("TOP", b, "TOP")
				b.Duration:ClearAllPoints()
				b.Duration:SetPoint("TOP", b.Icon, "BOTTOM")
				b:ClearAllPoints()
				b:SetPoint("TOPRIGHT", self, "TOPRIGHT", -((i - 1) % self.iconStride) * 35, -math.floor((i - 1) / self.iconStride) * 45)
			end
		end
		function frame:UpdateGridLayout() self.AuraContainer:UpdateGridLayout(self.auraFrames); self:UpdateAuraContainerAnchor() end
		function frame:UpdateAuraButtons()
			for i, b in ipairs(self.auraFrames) do
				if not b.isAuraAnchor then
					local info = self.auraInfo[i]
					b.isExample, b.hasValidInfo = false, info ~= nil
					b:SetShown(info ~= nil)
					if info then b:Update(info) end
				end
			end
			if self == env.DebuffFrame then self:UpdateGridLayout() end
		end
		function frame:HasActiveAura() return #self.auraInfo >= 1 end
		-- BuffFrame.lua:473
		function frame:SetGamepadFocus()
			if self:IsShown() and self:HasActiveAura() then client.auraFocused = self; client:panel(self); return true end
		end
		frame:UpdateGridLayout()
		watched[#watched + 1], watched[#watched + 2] = frame, box
		onAuras[frame], onAuras[box] = true, true
	end
	outfit(env.BuffFrame, 32, "Buff")
	-- The icon for buffs that are put together (BuffFrame.lua:1573), and what it shows under the pointer.
	local together = newButton(env.BuffFrame)
	together.Icon:SetTexture("Interface\\Buttons\\BuffConsolidation")
	together.Icon:SetTexCoord(0.109375, 0.390625, 0.21875, 0.78125)
	together:UpdateAuraType("Buff")
	env.BuffFrame.ConsolidatedBuffs = together
	together.Tooltip = env.CreateFrame("Frame", nil, together)
	together.Tooltip:Hide()
	together.Tooltip.Auras = env.CreateFrame("Frame", nil, together.Tooltip)
	outfit(together.Tooltip.Auras, 32, "Buff")
	outfit(env.DebuffFrame, 16, "Debuff")
	for i = 1, 6 do
		-- The game draws the debuffs it hides on these itself.
		local anchor = env.CreateFrame("Frame", nil, env.DebuffFrame)
		anchor:SetSize(30, 40)
		anchor.isAuraAnchor = true
		anchor.Icon, anchor.Duration = env.CreateFrame("Frame", nil, anchor), env.CreateFrame("Frame", nil, anchor)
		anchor.Icon:SetSize(30, 30)
		onAuras[anchor], onAuras[anchor.Icon] = true, true
		table.insert(env.DebuffFrame.auraFrames, fixed(anchor))
	end
	local deadly = env.CreateFrame("Frame", "DeadlyDebuffFrame", env.UIParent)
	deadly:Hide()
	deadly.Debuff = newButton(deadly)

	-- What the game writes itself.
	local before = {}
	local GAME = { buttonInfo = true, auraType = true, isExample = true, hasValidInfo = true, auraInfo = true, shown = true, points = true, version = true, l = true, b = true, r = true, t = true, measuring = true,
		texture = true, atlas = true, painted = true, text = true, font = true, fontSize = true, flags = true, mask = true, alpha = true, scale = true, width = true, height = true, level = true, strata = true, parent = true, noWrap = true, justify = true }
	for _, w in ipairs(watched) do
		before[w] = {}
		for key in pairs(w) do before[w][key] = true end
	end
	function client:aurasClean()
		for _, w in ipairs(watched) do
			for key in pairs(w) do assert(before[w][key] or GAME[key], "written into the game's buffs: " .. tostring(key)) end
		end
	end

	local function infos(list, kind)
		local made = {}
		for i, a in ipairs(list) do
			made[i] = { auraType = a.enchant and "TempEnchant" or kind, debuffType = a.kind, texture = a.icon, count = a.count or 1, left = a.left, index = i, auraInstanceID = i }
		end
		return made
	end
	function client:auras()
		env.BuffFrame.auraInfo, env.DebuffFrame.auraInfo = infos(self.carried.helpful, "Buff"), infos(self.carried.harmful, "Debuff")
		env.BuffFrame:UpdateAuraButtons()
		env.DebuffFrame:UpdateAuraButtons()
	end
	function client:auraScale(scale)
		for _, frame in ipairs({ env.BuffFrame, env.DebuffFrame }) do
			frame:UpdateSystem({ iconScale = scale })
		end
	end
	-- TryEditModeUpdateAuraButtons, 393-466
	function client:auraExample(on)
		if not on then return self:auras() end
		local b = env.DebuffFrame.auraFrames[1]
		b.isExample = true
		b:UpdateAuraType("Debuff")
		b.Icon:SetTexture("Icon1")
		b:Show()
		env.AuraUtil.SetAuraBorderAtlas(b.DebuffBorder, "Magic")
		return b
	end
	function client:auraFocus() client.auraFocused = nil; if not env.BuffFrame:SetGamepadFocus() then env.DebuffFrame:SetGamepadFocus() end; return client.auraFocused end

	-- Its pet bar never shows either (PetActionBar.lua:193).
	if env.PetActionBar then env.PetActionBar:Hide() end
	-- UIParentPanelManager.lua:807-814: loot rolls, swing timers and the like stand above the small menu. While that is not
	-- visible, they stand at MAIN_ACTION_BAR_OFFSET_Y.
	function client:managed()
		local frame = env.BottomManagedFrameContainer
		frame:ClearAllPoints()
		frame:SetPoint("BOTTOM", env.UIParent, "BOTTOM", 0, env.MicroMenuContainer:IsVisible() and 62 or -4)
	end
	-- Entering the world, the game puts its menu and its bags away.
	local entering = env.CreateFrame("Frame")
	entering:RegisterEvent("PLAYER_ENTERING_WORLD")
	entering:SetScript("OnEvent", function()
		-- The game may do that in a fight.
		client:asGame(function()
			for _, name in ipairs({ "MicroMenu", "BagsBar", "StanceBar", "PetActionBar" }) do if env[name] then env[name]:Hide() end end
		end)
	end)
	local tracker = env.ObjectiveTrackerFrame
	if tracker then
		tracker.Header.MinimizeButton:Hide()
		for _, name in ipairs({ "SetPoint", "SetSize", "SetParent", "Hide", "SetScale" }) do
			local fn = tracker[name]
			tracker[name] = function(...)
				assert(debug.getinfo(2, "S").source:find("tests[/\\]"), "an addon calls " .. name .. " on the quest tracker")
				return fn(...)
			end
		end
	end
	-- Blizzard_GamepadActionBars/TargetActionBars/ShortcutsActionBar.lua:69
	function client:trackerFocus() self:panel(tracker) end
	-- What an addon makes on a quest in a fight.
	function client:madeOn(frame)
		local count = 0
		local function look(w) for _, one in ipairs(w.children) do count = count + 1; look(one) end end
		look(frame)
		return count
	end
end
