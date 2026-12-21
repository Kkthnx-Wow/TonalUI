-- The part of the stand-in client that knows units, casts and other addons.
-- client.units[token] = { name, surname, class, level, health, most, power, mostPower, kind, reaction,
-- player, offline, dead, ghost, tapped, hidden }. hidden = in a dungeon: names and classes cannot be read.
local COLORS = { MAGE = "3FC7EB", PALADIN = "F48CBA", WARRIOR = "C69B6D" }

return function(Fake, client, env, options)
	local hide = Fake.hide
	local function nothing() end

	client.units.player = { name = options.name or "Tester", surname = options.surname or "Realm", class = options.class or "MAGE", level = 60,
		health = 2800, most = 3400, power = 2500, mostPower = 4000, kind = "MANA", reaction = 5, player = true }
	local function unit(token) return client.units[token] end
	local function maybe(u, value)
		if u.hidden and value ~= nil then return hide(value) end
		return value
	end

	env.issecretvalue = Fake.isHidden
	env.issecrettable = function() return false end
	env.canaccessvalue = function(value) return not Fake.isHidden(value) end
	env.C_Secrets = {
		ShouldUnitIdentityBeSecret = function(t) return unit(t) and unit(t).hidden or false end,
		ShouldAurasBeSecret = function() return client.secretAuras or false end,
		CanCompareUnitTokens = function() return true end,
	}
	env.GetBuildInfo = function() return "1.60.1", "71037", "", 16001 end
	env.debugstack = function() return "" end
	env.InCombatLockdown = function() return client.combat end
	env.IsLoggedIn = function() return true end
	env.GetTime = function() return client.time end
	env.GetNetStats = function() return 0, 0, 40, client.latency or 50 end
	env.print = function(text) client.printed[#client.printed + 1] = text end
	env.UnitPhaseReason, env.UnitIsQuestBoss, env.UnitInPartyIsAI = nothing, nothing, function() return false end

	env.Mixin = function(object, ...)
		for _, mixin in ipairs({ ... }) do for k, v in pairs(mixin) do object[k] = v end end
		return object
	end
	env.ColorMixin = {
		SetRGBA = function(self, r, g, b, a) self.r, self.g, self.b, self.a = r, g, b, a end,
		GetRGB = function(self) return self.r, self.g, self.b end,
	}
	local function split(sep, text, most)
		local at = most ~= 1 and text:find(sep, 1, true)
		if not at then return text end
		return text:sub(1, at - 1), split(sep, text:sub(at + #sep), most and most - 1)
	end
	env.string = setmetatable({ split = split, join = function(sep, ...) return table.concat({ ... }, sep) end }, { __index = string })
	env.table = setmetatable({ wipe = env.wipe }, { __index = table })
	env.FACTION_BAR_COLORS, env.PowerBarColor = {}, { MANA = { r = 0, g = 0, b = 1 } }
	env.AuraUtil = { GetDebuffDisplayInfoTable = function() return {} end }
	env.GetThreatStatusColor = function() return 1, 1, 1 end
	env.Enum = setmetatable({
		PowerType = {},
		ItemClass = { Consumable = 0, Container = 1, Weapon = 2, Gem = 3, Armor = 4, Reagent = 5, Projectile = 6, Tradegoods = 7, ItemEnhancement = 8, Recipe = 9, Quiver = 11, Questitem = 12, Key = 13, Miscellaneous = 15 },
		LuaCurveType = { Linear = 0, Step = 1 },
		StatusBarInterpolation = { Immediate = 0, ExponentialEaseOut = 1 },
		StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
		SecondsFormatterAbbreviation = {},
		SecondsFormatterInterval = {},
		CustomAuraButtonDispelTypeTextureStyle = { PreserveAsset = 3 },
	}, { __index = function(_, key) error("unknown Enum." .. key) end })
	env.C_StringUtil = { CreateSecondsFormatter = function()
		return setmetatable({}, { __index = function() return nothing end })
	end }

	local function newCurve()
		local curve = { points = {}, kind = 0 }
		function curve:SetType(kind) assert(kind); self.kind = kind end
		function curve:ClearPoints() self.points = {} end
		function curve:AddPoint(x, y)
			self.points[#self.points + 1] = { x, y }
			table.sort(self.points, function(a, b) return a[1] < b[1] end)
		end
		function curve:at(x)
			local last = self.points[1]
			for _, p in ipairs(self.points) do
				if p[1] > x then
					if self.kind == 1 then return last[2] end
					return last[2] + (p[2] - last[2]) * (x - last[1]) / (p[1] - last[1])
				end
				last = p
			end
			return last[2]
		end
		return curve
	end
	env.C_CurveUtil = { CreateCurve = newCurve, CreateColorCurve = newCurve, EvaluateColorValueFromBoolean = function(value, yes, no)
		assert(type(Fake.reveal(value)) == "boolean")
		return hide(Fake.reveal(Fake.reveal(value) and yes or no))
	end }
	local hundred = newCurve()
	hundred:AddPoint(0, 0)
	hundred:AddPoint(1, 100)
	env.CurveConstants = { ScaleTo100 = hundred }

	-- Units
	env.UnitExists = function(t) return unit(t) ~= nil end
	env.UnitIsVisible = env.UnitExists
	env.UnitIsUnit = function(a, b) return a == b end
	env.UnitGUID = function(t)
		local u = unit(t)
		return u and maybe(u, "guid-" .. u.name)
	end
	env.UnitName = function(t)
		local u = unit(t)
		if u then return maybe(u, u.name), maybe(u, u.surname) end
	end
	env.UnitClass = function(t)
		local u = unit(t)
		return maybe(u, u.class), maybe(u, u.class), 1
	end
	env.UnitClassBase = function(t) return unit(t).class end
	env.UnitLevel = function(t) return unit(t).level end
	env.UnitIsPlayer = function(t) return unit(t).player or false end
	env.UnitPlayerControlled = env.UnitIsPlayer
	env.UnitReaction = function(t) return unit(t).reaction end
	env.UnitIsConnected = function(t) return not unit(t).offline end
	env.UnitIsDead = function(t) return unit(t).dead or false end
	env.UnitIsGhost = function(t) return unit(t).ghost or false end
	env.UnitIsTapDenied = function(t) return unit(t).tapped or false end
	env.UnitSelectionType, env.GetUnitPowerBarInfo = nothing, nothing
	env.UnitThreatSituation = function(t) return unit(t).threat end
	env.UnitAffectingCombat = function(t) return unit(t).fighting or false end
	env.IsResting = function() return client.resting or false end
	env.UnitIsPVP = function(t) return maybe(unit(t), unit(t).pvp or false) end
	env.UnitIsGroupLeader = function(t) return maybe(unit(t), unit(t).leader or false) end
	env.UnitClassification = function(t) return unit(t).rank or "normal" end
	env.GetRaidTargetIndex = function(t) return unit(t) and unit(t).marker end
	env.SetRaidTargetIconTexture = function(texture, index) texture.index = index; texture.painted = { 0.95, 0.8, 0.2 } end
	env.GetComboPoints = function(a, b) assert(a == "player" and b == "target"); return hide(unit(b) and client.combo or 0) end
	env.HasPetUI = function() return unit("pet") ~= nil, client.mood ~= nil end
	env.C_PetInfo = { GetPetHappiness = function() if client.mood then return client.mood, 100, 0 end end }
	env.UnitHealthPercent = function(t, predicted, curve)
		assert(predicted ~= nil)
		local u = unit(t)
		local share = u.health / u.most
		return hide(curve and curve:at(share) or share)
	end
	-- Shown only when the unit has no such power.
	env.UnitPower = function(t)
		local u = unit(t)
		return u.mostPower == 0 and 0 or hide(u.power)
	end
	env.UnitPowerMax = function(t)
		local u = unit(t)
		return u.player and u.mostPower or hide(u.mostPower)
	end
	env.UnitPowerType = function(t) return 0, unit(t).kind end
	env.CreateUnitHealPredictionCalculator = function()
		return {
			ResetPredictedValues = nothing,
			GetMaximumHealth = function(self) return hide(self.unit.most) end,
			GetCurrentHealth = function(self) return hide(self.unit.health) end,
			GetIncomingHeals = function(self) return hide(self.unit.coming or 0), hide(0), hide(0), hide(false) end,
			GetDamageAbsorbs = function(self) return hide(0), hide(self.unit.shielded or false) end,
		}
	end
	env.UnitGetDetailedHealPrediction = function(t, _, values) values.unit = unit(t) end
	env.AbbreviateNumbers = function(value)
		local n = Fake.reveal(value)
		local text = n >= 1000 and ("%.1fK"):format(math.floor(n / 100) / 10) or tostring(n)
		return Fake.isHidden(value) and hide(text) or text
	end
	env.C_ClassColor = { GetClassColor = function(class)
		local hex = COLORS[Fake.reveal(class)]
		return { GetRGB = function()
			return hide(tonumber(hex:sub(1, 2), 16) / 255), hide(tonumber(hex:sub(3, 4), 16) / 255), hide(tonumber(hex:sub(5, 6), 16) / 255)
		end }
	end }
	-- The game's group headers. u.group is the raid group, u.far out of range, u.unchecked when the game cannot tell.
	env.UnitInRange = function(t) return hide(not unit(t).far), hide(not unit(t).unchecked) end
	env.GetReadyCheckStatus = function(t) return unit(t) and unit(t).ready end
	env.UnitHasIncomingResurrection = function(t) return unit(t).rising or false end
	local headers, drivers = {}, {}
	local function drive()
		for h, conditions in pairs(drivers) do
			for units, what in (conditions .. ";"):gmatch("%s*(%[?[^%];]*%]?)%s*(%a+);") do
				local t = units:match("@(%w+),exists")
				if units == "" or t and unit(t) then
					h.protected = false
					h:SetShown(what == "show")
					h.protected = true
					break
				end
			end
		end
	end
	env.RegisterAttributeDriver = function(h, attribute, conditions)
		assert(attribute == "state-visibility" and not client.combat)
		drivers[h] = conditions
		drive()
	end
	local function arrange(h)
		if not h:IsVisible() then return end
		local tokens, group = {}, h:GetAttribute("groupFilter")
		-- As in the game, a raid is a party too for a header that does not show raids.
		local kind = client.group == "raid" and h:GetAttribute("showRaid") and "raid" or client.group and h:GetAttribute("showParty") and "party"
		if kind then
			if kind == "party" and h:GetAttribute("showPlayer") then tokens[1] = "player" end
			for i = 1, 40 do
				local t = kind .. i
				local u = unit(t)
				if u and (not group or tostring(u.group or 1) == group) then tokens[#tokens + 1] = t end
			end
		end
		local was, first = client.secure, h:GetAttribute("startingIndex") or 1
		client.secure = true
		local per, columns = h:GetAttribute("unitsPerColumn"), h:GetAttribute("maxColumns") or 1
		local last = math.min(first - 1 + per * columns, #tokens)
		for i = 1, math.max(1, last - first + 1) do
			if not h:GetAttribute("child" .. i) then
				local name = h:GetName() .. "UnitButton" .. i
				local b = env.CreateFrame("Button", name, h, h:GetAttribute("template"))
				b:SetAttribute("oUF-guessUnit", h:GetAttribute("showRaid") and "raid" or "party")
				env.RegisterUnitWatch(b)
				h.styleFunction(h, name)
				h.attributes["child" .. i] = b
			end
		end
		local above = h
		for i = 1, 40 do
			local b = h:GetAttribute("child" .. i)
			if b then
				b.protected = false
				b:ClearAllPoints()
				if first - 1 + i <= last then
					if above == h then
						b:SetPoint("TOPLEFT", h, "TOPLEFT", 0, 0)
					elseif (i - 1) % per == 0 then
						b:SetPoint("TOPLEFT", h:GetAttribute("child" .. i - per), "TOPRIGHT", h:GetAttribute("columnSpacing"), 0)
					elseif h:GetAttribute("point") == "LEFT" then
						b:SetPoint("LEFT", above, "RIGHT", h:GetAttribute("xOffset"), 0)
					else
						b:SetPoint("TOP", above, "BOTTOM", 0, h:GetAttribute("yOffset") or 0)
					end
					above = b
				end
				b.protected = true
				b:SetAttribute("unit", first - 1 + i <= last and tokens[first - 1 + i] or nil)
			end
		end
		h.protected = false
		h:SetWidth(h:GetAttribute("child1"):GetWidth())
		h.protected = true
		client.secure = was
		client:watch()
	end
	function client:header(h)
		h.protected = false
		h:Hide()
		h.protected = true
		headers[#headers + 1] = h
		h:SetScript("OnShow", arrange)
		h:SetScript("OnAttributeChanged", function(self, key) if key ~= "_ignore" and not self:GetAttribute("_ignore") then arrange(self) end end)
	end
	-- kind is party, raid or nil. The members get party1 or raid1 and so on.
	function client:join(kind, members)
		for i = 1, 40 do self.units["party" .. i], self.units["raid" .. i] = nil, nil end
		self.group = kind
		for i, u in ipairs(members or {}) do
			self.units[kind .. i] = u
			if kind == "raid" and i <= 5 and i > 1 then self.units["party" .. i - 1] = u end
		end
		drive()
		for _, h in ipairs(headers) do arrange(h) end
		self:event("GROUP_ROSTER_UPDATE")
	end
	env.SetPortraitTexture = function(texture) texture:SetTexture("Face"); texture.painted = { 0.62, 0.5, 0.42 } end
	env.SecureButton_GetUnit = function(frame) return frame:GetAttribute("unit") end
	env.SecureButton_GetModifiedUnit = env.SecureButton_GetUnit
	client.watched = {}
	env.RegisterUnitWatch = function(frame) client.watched[frame] = true; client:watch() end
	env.UnregisterUnitWatch = function(frame) client.watched[frame] = nil end
	env.UnitWatchRegistered = function(frame) return client.watched[frame] or false end
	env.UnitFrame_OnEnter = function(frame) client.tooltip = frame.unit end
	env.UnitFrame_OnLeave = function() client.tooltip = nil end

	-- The game shows and hides watched frames itself, in combat too.
	function client:watch()
		for frame in pairs(self.watched) do
			frame.protected = false
			frame:SetShown(unit(frame:GetAttribute("unit")) ~= nil)
			frame.protected = true
		end
	end
	function client:target(u)
		self.units.target = u
		self:watch()
		self:event("PLAYER_TARGET_CHANGED")
	end
	for _, name in ipairs({ "PlayerFrame", "TargetFrame", "PartyFrame", "CompactRaidFrameContainer", "PlayerCastingBarFrame", "PetCastingBarFrame" }) do
		env.CreateFrame("Frame", name)
	end

	-- Casts. What others cast is hidden, apart from the id.
	local casts = {}
	local function shown(t, value) return t == "player" and value or value ~= nil and hide(value) or nil end
	env.UnitCastingInfo = function(t)
		local c = casts[t]
		if c and not c.channel then
			return shown(t, c.name), shown(t, c.name), shown(t, 136243), shown(t, c.start * 1000), shown(t, c.stop * 1000), false, shown(t, "guid"), shown(t, c.locked or false), shown(t, 1), c.id
		end
	end
	env.UnitChannelInfo = function(t)
		local c = casts[t]
		if c and c.channel then
			return shown(t, c.name), shown(t, c.name), shown(t, 136243), shown(t, c.start * 1000), shown(t, c.stop * 1000), false, shown(t, c.locked or false), shown(t, 1), false, 0, c.id
		end
	end
	env.UnitCastingDuration = function(t) return casts[t] end
	env.UnitChannelDuration = env.UnitCastingDuration
	local bindings = {}
	env.C_DurationUtil = { CreateDurationTextBinding = function()
		local binding = { SetFormatter = nothing }
		function binding:SetFontString(label) self.label = label end
		function binding:SetDuration(duration) self.duration = duration end
		function binding:SetEnabled(on) self.on = on end
		bindings[#bindings + 1] = binding
		return binding
	end }
	local id = 0
	function client:cast(name, seconds, channel, t, locked)
		t = t or "player"
		id = id + 1
		casts[t] = { name = name, start = self.time, stop = self.time + seconds, channel = channel, id = id, locked = locked }
		self:event(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", t, "x", 1, id)
	end
	-- how: STOP, CHANNEL_STOP, FAILED or INTERRUPTED
	function client:endCast(how, t)
		t = t or "player"
		local ended = casts[t]
		casts[t] = nil
		if how == "INTERRUPTED" then
			self:event("UNIT_SPELLCAST_INTERRUPTED", t, "x", 1, "guid", ended.id)
		elseif how == "CHANNEL_STOP" then
			self:event("UNIT_SPELLCAST_CHANNEL_STOP", t, "x", 1, nil, ended.id)
		else
			self:event("UNIT_SPELLCAST_" .. how, t, "x", 1, ended.id)
		end
	end

	-- The game's aura container. units[token].auras = { { harmful, icon = { r, g, b }, count, time, school = { r, g, b } } }
	env.AuraContainerItemEnchantmentSlot = { MainHand = 0, OffHand = 1, Ranged = 2 }
	-- Places for hidden debuffs: client.private[anchor] = arguments
	client.private = {}
	local anchors = 0
	env.C_UnitAuras = {
		AddPrivateAuraAnchor = function(args)
			assert(not client.combat, "a private anchor in combat")
			assert(args.unitToken == "player" and args.auraIndex and args.parent.isFrame and args.iconInfo.iconWidth > 0 and args.durationAnchor.relativeTo)
			anchors = anchors + 1
			client.private[anchors] = args
			return anchors
		end,
		RemovePrivateAuraAnchor = function(id) assert(client.private[id]); client.private[id] = nil end,
	}
	env.AnchorUtil = { FlowDirection = { Left = -1, Right = 1, Up = 1, Down = -1 } }
	client.special = {
		AuraButton = function(b)
			function b:SetIcon(texture) assert(texture.kind == "Texture"); self.icon = texture end
			function b:SetApplicationCount(label, o) assert(label.font and o); self.countLabel = label end
			function b:SetDurationCooldown(c) assert(c.kind == "Cooldown" and c.swipe); self.sweep = c end
			function b:SetDurationText(label, o) assert(label.font and o); self.timeLabel = label end
			function b:AddDispelTypeTexture(texture, o) assert(texture.texture and o.style and o.showWhenHarmful); self.school = texture end
			function b:SetCancelAuraButtons(token) assert(not client.combat, "blocked in combat"); assert(token == "RightButtonUp"); self.cancel = token end
			function b:SetMouseClickEnabled(on) assert(not client.combat, "blocked in combat"); self.clicks = on end
		end,
		AuraContainer = function(c)
			c.groups = {}
			c.point, c.side = "TOPLEFT", 1
			function c:SetFlowLayoutAnchorPoint(p) assert(p == "TOPLEFT" or p == "TOPRIGHT"); self.point = p end
			function c:SetFlowLayoutGrowthDirection(h, v) assert(v == -1 and h == (self.point == "TOPLEFT" and 1 or -1)); self.side = h end
			-- client.enchants = { [slot] = { icon, time } }
			function c:AddItemEnchantment(slot, o)
				assert(slot and o.hidePermanent)
				local b = env.CreateFrame("AuraButton", nil, self)
				b:Hide()
				o.initializeFrame(b)
				b.protected, b.locked = true, true
				self.enchants = self.enchants or { filter = "ENCHANT", o = { maxFrameCount = 3 }, buttons = {} }
				self.enchants.buttons[#self.enchants.buttons + 1] = b
			end
			function c:SetItemEnchantmentLayout(l) self.enchants.layout = l; self:draw() end
			function c:SetFlowLayoutMaximumLineSize(n) self.line = n; self:draw() end
			function c:AddAuraGroup(key, filter, o)
				local group = { key = key, filter = filter, o = o, layout = o.layout, buttons = {} }
				self.groups[#self.groups + 1] = group
				for i = 1, 10 do
					local b = env.CreateFrame("AuraButton", nil, self)
					b:Hide()
					o.initializeFrame(b)
					b.protected, b.locked = true, true
					group.buttons[i] = b
				end
			end
			function c:SetAuraGroupLayout(key, l)
				for _, group in ipairs(self.groups) do if group.key == key then group.layout = l end end
				self:draw()
			end
			function c:AddAuraSlot(key, filter, o)
				assert(key and filter == "HARMFUL|RAID")
				local b = env.CreateFrame("AuraButton", nil, self)
				b:Hide()
				o.initializeFrame(b)
				b.protected, b.locked, self.slot = true, true, b
			end
			function c:SetUnit(t) self.unit = t end
			function c:SetEnabled(on) self.on = on; self:draw() end
			function c:UpdateAllAuras() self:draw() end
			function c:draw()
				local u = self.on and unit(self.unit)
				local x, y = 0, 0
				if self.slot then
					self.slot.protected = false
					self.slot:Hide()
					for _, aura in ipairs(u and u.auras or {}) do
						if aura.harmful and aura.removable then
							self.slot.icon.painted, self.slot.icon.texture, self.slot.school.painted = aura.icon, "Aura", aura.school or { 0.8, 0, 0 }
							self.slot:Show()
						end
					end
					self.slot.protected = true
				end
				local groups = { self.enchants }
				for _, group in ipairs(self.groups) do groups[#groups + 1] = group end
				for _, group in ipairs(groups) do
					local n, l = 0, group.layout
					local list = u and u.auras or {}
					if group == self.enchants then list = self.on and client.enchants or {} end
					for _, b in ipairs(group.buttons) do b.protected = false; b:Hide() end
					for _, aura in ipairs(list) do
						if (group == self.enchants or (aura.harmful or false) == (group.filter:find("HARMFUL") ~= nil)) and n < group.o.maxFrameCount then
							n = n + 1
							local b = group.buttons[n]
							if x + l.elementWidth > self.line then x, y = 0, y - l.elementHeight - l.lineSpacing end
							b:ClearAllPoints()
							b:SetPoint(self.point, self, self.point, x * self.side, y)
							b.icon.painted, b.icon.texture = aura.icon, "Aura"
							b.countLabel:SetText(aura.count or "")
							b.timeLabel:SetText(aura.time or "")
							b.countLabel.painted, b.timeLabel.painted = { 1, 1, 1 }, { 1, 1, 1 }
							if b.school then b.school.painted = aura.school or { 0.8, 0, 0 } end
							b:Show()
							x = x + l.elementWidth + l.elementSpacing
						end
					end
					for _, b in ipairs(group.buttons) do b.protected = true end
				end
				local last = groups[#groups]
				if last and not self.slot then self:SetSize(math.max(x, 1), last.layout.elementHeight - y) end
			end
		end,
	}
	function client:tickCasts()
		for _, w in ipairs(self.widgets) do
			if w.timer then w:tick() end
		end
		for _, binding in ipairs(bindings) do
			if binding.on and binding.duration then
				binding.label:SetText(("%.1f"):format(math.max(0, binding.duration.stop - self.time)))
			end
		end
	end

	-- Other addons
	client.addons, client.disabled, client.reloads = options.addons or {}, {}, 0
	env.C_AddOns.IsAddOnLoaded = function(name) return client.addons[name] or false, client.addons[name] or false end
	env.C_AddOns.DisableAddOn = function(name, character) client.disabled[name] = character end
	env.ReloadUI = function() client.reloads = client.reloads + 1 end

	-- oUF gives its buttons the methods of another button. Here methods live in the widget
	-- itself, so they step aside for the ones that are passed in.
	env.setmetatable = function(object, mt)
		local from = type(mt) == "table" and type(mt.__index) == "table" and mt.__index
		if type(object) == "table" and from and rawget(object, "isFrame") and rawget(from, "isFrame") then
			for key, value in pairs(object) do
				if type(value) == "function" and type(rawget(from, key)) == "function" then object[key] = nil end
			end
		end
		return setmetatable(object, mt)
	end
end
