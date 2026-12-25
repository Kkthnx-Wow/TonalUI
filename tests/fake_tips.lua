-- The game's tooltips: client:showUnit("target"), client:showItem({ id = 1, quality = 3 }), client:showTip(frame, text).
return function(Fake, client, env)
	local function nothing() end
	local pre, post = {}, {}
	local ALL = {}
	env.Enum.TooltipDataType = { Item = 0, Spell = 1, Unit = 2 }
	env.Enum.ItemQuality = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4 }
	env.ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, { r = 1, g = 1, b = 1 }, { r = 0.1, g = 1, b = 0 }, { r = 0, g = 0.44, b = 0.87 }, { r = 0.64, g = 0.2, b = 0.93 } }
	env.TooltipDataProcessor = { AllTypes = ALL,
		AddTooltipPreCall = function(kind, fn) assert(kind); pre[#pre + 1] = { kind, fn } end,
		AddTooltipPostCall = function(kind, fn) assert(kind); post[#post + 1] = { kind, fn } end }
	local qualities = {}
	env.C_Item = env.C_Item or {}
	env.C_Item.GetItemQualityByID = function(id) assert(not Fake.isHidden(id)); return qualities[id] end
	env.UnitTokenFromGUID = function(guid)
		for token in pairs(client.units) do
			if Fake.reveal(env.UnitGUID(token)) == Fake.reveal(guid) then return client.units[token].hidden and Fake.hide(token) or token end
		end
	end
	env.GetGuildInfo = function(token) local u = client.units[token]; if u and u.hideRank then return u.guild, Fake.hide(u.rank), Fake.hide(1) end return u and u.guild, u and u.rank, u and 1 end
	env.CHAT_FLAG_AFK, env.CHAT_FLAG_DND = "<AFK>", "<DND>"

	for _, name in ipairs({ "GameTooltipHeaderText", "GameTooltipText", "GameTooltipTextSmall" }) do
		local font = env.UIParent:CreateFontString()
		font:Hide()
		env[name] = font
	end

	local function check(text)
		text = Fake.reveal(text)
		assert(type(text) == "string" or type(text) == "number", "a tooltip line of " .. type(text))
		return tostring(text)
	end
	local function tooltip(name, parent)
		local tip = env[name] or env.CreateFrame("Frame", name, parent or env.UIParent)
		tip:Hide()
		tip:SetFrameStrata("TOOLTIP")
		tip.NineSlice = env.CreateFrame("Frame", nil, tip)
		tip.NineSlice:SetAllPoints(tip)
		tip.lines, tip.strings, tip.colors = {}, {}, {}
		function tip:IsForbidden() return false end
		function tip:SetOwner(owner, anchor, x, y)
			assert(owner, "no owner")
			self.owner, self.anchor, self.lines, self.data = owner, anchor, {}, nil
			self:ClearAllPoints()
			if self.StatusBar then self.StatusBar:Hide() end
			self:Hide()
		end
		function tip:IsOwned(owner) return self.owner == owner and self:IsShown() end
		function tip:GetOwner() return self.owner end
		function tip:GetPrimaryTooltipData() return self.data end
		function tip:GetLeftLine(i)
			if not self.lines[i] then return end
			local line = self.strings[i]
			if not line then
				line = self:CreateFontString()
				local from = env[i == 1 and "GameTooltipHeaderText" or "GameTooltipText"]
				line:SetFont(from:GetFont())
				self.strings[i] = line
			end
			return line
		end
		function tip:AddLine(text, r, g, b)
			self.lines[#self.lines + 1] = check(text)
			local i = #self.lines
			if env.GameTooltipText:GetFont() then
				local line = self:GetLeftLine(i)
				line:SetText(text)
				line:SetTextColor(r or 1, g or 0.82, b or 0)
				line:ClearAllPoints()
				line:SetPoint("TOPLEFT", self, "TOPLEFT", 10, -10 - (i - 1) * 16)
			end
		end
		-- values: the colors of what stands at the right.
		function tip:AddDoubleLine(a, b, r, g, b2, ...)
			self:AddLine(check(a) .. " | " .. check(b), r, g, b2)
			self.values = self.values or {}
			self.values[#self.lines] = { ... }
		end
		-- It says something only for a kind of link the game knows.
		function tip:SetHyperlink(link)
			assert(link:find("^%a+:") and not link:find("^player") and not link:find("^channel") and not link:find("^addon"), "no tooltip for " .. link)
			self.lines = {}
			self:AddLine("Tooltip of " .. link)
		end
		local show = tip.Show
		function tip:Show()
			for i, line in pairs(self.strings) do line:SetShown(i <= #self.lines) end
			self:SetSize(200, 20 + #self.lines * 16)
			show(self)
		end
		return tip
	end
	local tip = tooltip("GameTooltip")
	for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip" }) do tooltip(name) end
	-- That of the page where a controller changes its bars (Blizzard_GamepadActionBars/ActionBarEditFrame.xml:145).
	-- The page itself is in fake_padwheel.lua, with all its parts, so its place here has no name.
	local edit = env.CreateFrame("Frame", nil, env.UIParent)
	edit:Hide()
	tooltip("GamepadActionBarEditFrameActionTooltip", edit)
	local header = env.CreateFrame("Frame", nil, env.ShoppingTooltip1)
	header:SetSize(60, 20)
	header:SetPoint("BOTTOMLEFT", env.ShoppingTooltip1, "TOPLEFT", 0, 0)
	header.back = header:CreateTexture()
	function header:GetRegions() return self.back end
	env.ShoppingTooltip1.CompareHeader = header
	local bar = env.CreateFrame("StatusBar", nil, tip)
	bar:SetStatusBarTexture("bar")
	bar:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 0, 0)
	bar:SetPoint("TOPRIGHT", tip, "BOTTOMRIGHT", 0, 0)
	bar:SetHeight(8)
	bar:Hide()
	local set = bar.SetValue
	function bar:SetValue(value)
		set(self, value)
		if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
	end
	tip.StatusBar = bar

	env.GameTooltip_SetDefaultAnchor = function(frame, owner)
		frame:SetOwner(owner, "ANCHOR_NONE")
		frame:SetPoint("BOTTOMRIGHT", env.UIParent, "BOTTOMRIGHT", -13, 64)
	end

	local function process(frame, data, kind, fill)
		frame.data, frame.lines = data, {}
		for _, call in ipairs(pre) do
			if (call[1] == ALL or call[1] == kind) and call[2](frame, data) then return end
		end
		fill()
		for _, call in ipairs(post) do
			if call[1] == ALL or call[1] == kind then call[2](frame, data) end
		end
		frame:Show()
	end
	function client:showUnit(token)
		local u = self.units[token]
		env.GameTooltip_SetDefaultAnchor(tip, env.UIParent)
		process(tip, { guid = env.UnitGUID(token) }, 2, function()
			tip:AddLine(u.name)
			if u.guild then tip:AddLine("<" .. u.guild .. ">") end
			tip:AddLine("Level " .. u.level)
			bar:SetMinMaxValues(0, 1)
			bar:Show()
			bar:SetValue(Fake.hide((u.health or 1) / (u.most or 1)))
		end)
	end
	-- options: id, quality, name, frame, hidden
	function client:showItem(options)
		local frame = options.frame or tip
		if options.owner ~= false then
			if frame == tip then env.GameTooltip_SetDefaultAnchor(frame, env.UIParent) else frame:SetOwner(env.UIParent, "ANCHOR_NONE") end
		end
		qualities[options.id] = options.quality
		process(frame, { id = options.hidden and Fake.hide(options.id) or options.id }, 0, function() frame:AddLine(options.name or "Item") end)
	end
	function client:showSpell(id)
		env.GameTooltip_SetDefaultAnchor(tip, env.UIParent)
		process(tip, { id = id }, 1, function() tip:AddLine("Spell") end)
	end
	function client:tip() return table.concat(tip:IsShown() and tip.lines or {}, "\n") end
end
