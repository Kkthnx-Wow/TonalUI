-- The game's nameplates. client:plate("nameplate1", unit, x, y) shows one, client:unplate("nameplate1") takes it away.
-- unit.held is the player's threat on it, unit.friend makes it one that cannot be attacked.
return function(Fake, client, env)
	local pool, shown, count = {}, {}, 0
	local function nothing() end
	client.plates = shown
	env.Enum.NamePlateType = { Friendly = 0, Enemy = 1 }
	env.C_NamePlateManager = { SetNamePlateHitTestInsets = nothing }
	env.UnitNameplateShowsWidgetsOnly, env.UnitIsGameObject = function(t) return client.units[t].widgets or false end, function() return false end
	env.UnitCanAttack = function(_, t) return not client.units[t].friend end
	env.UnitGroupRolesAssigned = function() return client.role or "NONE" end
	env.IsInGroup = env.IsInGroup or function() return client.group ~= nil end
	local threat = env.UnitThreatSituation
	env.UnitThreatSituation = function(t, on)
		if not on then return threat(t) end
		if client.hideThreat then return Fake.hide(2) end
		return client.units[on].held
	end
	local function tokenOf(t)
		if shown[t] then return t end
		for token in pairs(shown) do if client.units[token] == client.units[t] and client.units[t] then return token end end
	end
	env.C_NamePlate = {
		GetNamePlateForUnit = function(t) return shown[tokenOf(t) or ""] end,
		GetNamePlates = function() local list = {}; for _, p in pairs(shown) do list[#list + 1] = p end return list end,
		SetNamePlateSize = function(w, h) assert(not client.combat, "blocked in combat"); client.plateSize = { w, h } end,
	}
	env.NamePlateDriverFrame = env.NamePlateDriverFrame or env.CreateFrame("Frame", "NamePlateDriverFrame")
	function env.NamePlateDriverFrame:UpdateNamePlateSize() client.plateSize = { 1, 1 } end
	env.UnitInParty = function(t) return client.units[t] ~= nil and client.units[t].ours or false end
	env.UnitInRaid = function() return nil end
	local function newPlate()
		count = count + 1
		local p = env.CreateFrame("Frame", "NamePlate" .. count, env.UIParent)
		p:SetSize(200, 30)
		p.locked = false
		function p:GetUnit() return self.unitToken end
		function p:CanChangeHitTestPoints() return not self.lockedHits end
		function p:ClearAllHitTestPoints() assert(not self.lockedHits); self.hits = nil end
		function p:SetAllHitTestPoints(region) assert(not self.lockedHits and region.isFrame); self.hits = region end
		function p:SetStackingBoundsFrame(frame) assert(frame.isFrame); self.bounds = frame end
		return p
	end
	local function theirs(p)
		local f = env.CreateFrame("Frame", nil, p)
		f.WidgetContainer, f.SoftTargetFrame = env.CreateFrame("Frame", nil, f), env.CreateFrame("Frame", nil, f)
		f.SetRolesets = function(self) self.blocked = true; self:Hide() end
		function f:GetNamePlateFrame() return p end
		function f:UpdateHitTestArea() p:SetAllHitTestPoints(self) end
		return f
	end
	function client:plate(token, u, x, y)
		local p = table.remove(pool) or newPlate()
		self.units[token] = u
		p:ClearAllPoints()
		p:SetPoint("CENTER", env.UIParent, "CENTER", x or 0, y or 0)
		p.unitToken, p.UnitFrame = token, theirs(p)
		shown[token] = p
		p:Show()
		self:event("NAME_PLATE_UNIT_ADDED", token)
		return p.unitFrame and p.unitFrame.card, p
	end
	function client:unplate(token)
		local p = shown[token]
		self:event("NAME_PLATE_UNIT_REMOVED", token)
		shown[token], self.units[token] = nil, nil
		p.unitToken = nil
		p:Hide()
		pool[#pool + 1] = p
	end
end
