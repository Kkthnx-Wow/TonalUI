--[[-----------------------------------------------------------------------------
	Nameplates: a small card over whoever can be attacked, with health, castbar and the
	player's own debuffs, and only a name over friends. The game moves the plates and oUF
	fills them. Plates are made whenever one is needed, also in the middle of a fight, so
	nothing here may wait for combat to end.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Theme, Media, dp = T.HUD, T.Values, T.Controls, T.Theme, T.Media, T.dp
local pairs, ipairs, issecretvalue, After = pairs, ipairs, issecretvalue, C_Timer.After
local UnitExists, UnitCanAttack, UnitIsPlayer, UnitReaction = UnitExists, UnitCanAttack, UnitIsPlayer, UnitReaction
local UnitInParty, UnitInRaid = UnitInParty, UnitInRaid
local UnitThreatSituation, UnitAffectingCombat, UnitGroupRolesAssigned, IsInGroup = UnitThreatSituation, UnitAffectingCombat, UnitGroupRolesAssigned, IsInGroup
local plateOf = C_NamePlate.GetNamePlateForUnit
local Get = T.Settings.Get

-- In dp. SIDE: the pictures beside the card.
local HIGH, RADIUS, PAD, THICK, SIDE, GAP = 32, 10, 10, 6, 20, 4
-- How strong the others are drawn while there is a target, and how often to look whether the
-- pointer is still there, in seconds.
local DIMMED, LOOK = 0.65, 0.1

-- Addons that only make nameplates. With one of them TonalUI leaves the plates alone.
local OTHERS = { "Plater", "Platynator", "Kui_Nameplates", "NeatPlates", "TidyPlates_ThreatPlates" }

local DEBUFFS = {
	size = 22,
	radius = 4,
	count = 5,
	groups = { { key = "debuffs", filter = "HARMFUL|PLAYER", harmful = true } },
	point = "BOTTOMLEFT",
	to = "TOPLEFT",
	x = 0,
	y = 4,
}

-- Every plate ever made, and those that show a unit now. The game uses them again.
local plates, live = {}, {}

-- A value the game hides counts as no.
local function yes(value)
	return not issecretvalue(value) and value and true or false
end

-- ---------------------------------------------------------------------------
-- What it shows
-- ---------------------------------------------------------------------------

-- Friends, and creatures that cannot be attacked, such as a vendor of a neutral town.
local function isFriend(unit)
	local reaction = UnitReaction(unit, "player")
	if not issecretvalue(reaction) and reaction and reaction >= 5 then
		return true
	end
	local attackable = UnitCanAttack("player", unit)
	return not yes(UnitIsPlayer(unit)) and not issecretvalue(attackable) and not attackable
end

-- Whether the plate needs the player's eye. For a tank that is a creature that hits someone
-- else, for the rest of a group one that hits them. Alone there is nothing to tell.
local function isAlarm(unit)
	if not Get("plate.threat") or not IsInGroup() or yes(UnitIsPlayer(unit)) or isFriend(unit) then
		return false
	end
	local threat = UnitThreatSituation("player", unit)
	if issecretvalue(threat) then
		return false
	end
	local held = threat ~= nil and threat >= 2
	local role = UnitGroupRolesAssigned("player")
	if not issecretvalue(role) and role == "TANK" then
		if held or not yes(UnitAffectingCombat(unit)) then
			return false
		end
		-- Without any threat it may be a stranger's fight, unless it goes for one of the group.
		local victim = unit .. "target"
		return threat ~= nil or yes(UnitInParty(victim)) or yes(UnitInRaid(victim))
	end
	return held
end

local function isTarget(self)
	local plate = plateOf("target")
	return plate ~= nil and plate == self:GetParent()
end

local function updateEdge(self)
	local card = self.card
	local target, alarm = isTarget(self), isAlarm(self.unit)
	if target or alarm then
		Controls.Paint(card.edge, alarm and "danger" or "primary")
	end
	card.edge:SetShown(target or alarm)
	card:SetAlpha(Get("plate.dim") and not card.plain and not target and UnitExists("target") and DIMMED or 1)
end

local function updateName(self)
	local card = self.card
	if card.plain then
		Values.Name(card.alone, self.unit)
		card.alone:SetTextColor(Values.Color(self.unit, true))
		local player = Get("plate.guild") and yes(UnitIsPlayer(self.unit))
		card.guild:SetShown(player and Values.Guild(card.guild, self.unit) or false)
	else
		Values.Name(card.nameText, self.unit)
	end
end

local function updateLevel(self)
	Values.Level(self.card.levelText, self.unit)
end

local function updateClass(self)
	local card = self.card
	local class = Get("plate.class") and Values.Class(self.unit)
	card.class:SetShown(class and true or false)
	if class then
		Media.Class(card.class, class, T.dpEven(SIDE), Get("class.style"))
	end
end

local function updateRank(self)
	local card = self.card
	local icon = Values.Rank(self.unit)
	if icon then
		Controls.SetIcon(card.rank, icon, true)
	end
	card.rank:SetShown(icon ~= nil)
	-- The name makes room for the sign.
	card.nameText:SetPoint("LEFT", icon and card.rank or card.levelText, "RIGHT", dp(GAP), 0)
end

local function colorHealth(self, _, unit)
	if unit == self.unit then
		self.Health:SetLook(Values.Color(unit))
	end
end

local function updateHealth(health, unit, current)
	local state = Values.State(unit)
	health:SetEmpty(state ~= nil)
	if state then
		health:SetValue(0, health.smoothing)
		health.text:SetText(state)
	else
		Values.Health(health.text, unit, current, Get("plate.health"))
	end
end

-- Icons cost the most time to make, so there is one row of them a frame when many enemies
-- show up at once. Friends carry what the player cannot help with and get none.
local queue = {}
local function makeNext()
	local self = table.remove(queue, 1)
	local card = self.card
	if live[self] and not card.plain and Get("plate.auras") then
		HUD.Auras(card, self.unit, DEBUFFS)
	else
		card.asked = false
	end
	if queue[1] then
		After(0, makeNext)
	end
end

local function showAuras(card)
	if card.auras and card.auras:IsShown() then
		HUD.UpdateAuras(card)
	end
end

local function isPlain(self)
	return Get("plate.names") and isFriend(self.unit)
end

-- The game's sign for what a key would act on, above all that is ours.
local function raiseSign(self)
	if self.sign then
		local card = self.card
		local up = not card.plain and Get("plate.auras") and DEBUFFS.y + DEBUFFS.size + GAP or card.marker:IsShown() and SIDE + 2 * GAP or GAP
		self.sign:SetPoint("BOTTOM", card.plain and card.alone or card, "TOP", 0, dp(up) / T.Bars.Scaled(self.sign))
	end
end

-- With a card, or only a name. Who was a friend can turn, and the plate stays.
local function setForm(self)
	local card = self.card
	local plain = isPlain(self)
	if card.plain ~= plain then
		card.plain = plain
		card.body:SetShown(not plain)
		card.alone:SetShown(plain)
		if not plain then
			card.guild:Hide()
		end
		card.class:ClearAllPoints()
		card.marker:ClearAllPoints()
		if plain then
			card.class:SetPoint("RIGHT", card.alone, "LEFT", -dp(GAP), 0)
			card.marker:SetPoint("BOTTOM", card.alone, "TOP", 0, dp(GAP))
		else
			card.class:SetPoint("RIGHT", card, "LEFT", -dp(GAP), 0)
			card.marker:SetPoint("LEFT", card, "RIGHT", dp(GAP), 0)
		end
	end
	local icons = not plain and Get("plate.auras")
	if icons and not card.asked then
		card.asked = true
		queue[#queue + 1] = self
		if not queue[2] then
			After(0, makeNext)
		end
	end
	if card.auras then
		card.auras:SetShown(icons)
	end
	raiseSign(self)
end

local function updateAll(self)
	setForm(self)
	updateName(self)
	updateLevel(self)
	updateClass(self)
	updateRank(self)
	updateEdge(self)
end

-- A full update means a new unit, so nothing may glide there from the last one.
local function beforeAll(self, event)
	self.card.unit = self.unit
	self.Health:SetGlide(false)
	-- A new target is the same unit, and may still show that its cast was interrupted.
	if event ~= "PLAYER_TARGET_CHANGED" then
		self.Castbar:Hide()
	end
end

local function afterAll(self)
	updateAll(self)
	showAuras(self.card)
	self.Health:SetGlide(true)
end

-- Comes for every enemy that joins a fight, and mostly changes nothing here.
local function onSide(self)
	local card = self.card
	if isPlain(self) == card.plain then
		colorHealth(self, nil, self.unit)
		updateEdge(self)
		if card.plain then
			updateName(self)
		end
		return
	end
	updateAll(self)
	showAuras(card)
	self.Health:ForceUpdate()
end

-- ---------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------

local function fit(card)
	local pad = dp(PAD)
	card:SetSize(dp(Get("plate.width")), T.dpEven(HIGH))
	card.levelText:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -dp(5))
	card.rank:SetPoint("LEFT", card.levelText, "RIGHT", dp(2), 0)
	card.health.text:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -dp(5))
	card.nameText:SetPoint("RIGHT", card.health.text, "LEFT", -dp(GAP), 0)
	card.health:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -dp(21))
	card.health:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -dp(21))
	card.class:SetSize(T.dpEven(SIDE), T.dpEven(SIDE))
	card.marker:SetSize(T.dpEven(SIDE), T.dpEven(SIDE))
	Media.Text(card.alone, "labelMedium", "OUTLINE")
	Media.Text(card.guild, "labelSmall", "OUTLINE")
	-- The places beside the card are set with its form.
	card.plain = nil
end

local function build(self)
	local card = HUD.Layer(self)
	card:SetPoint("CENTER", self, "CENTER", 0, 0)
	self.card = card
	plates[#plates + 1] = self

	local body = CreateFrame("Frame", nil, card)
	body:SetAllPoints(card)
	card.body = body
	HUD.Backdrop(body, RADIUS, 0.5)
	card.glow = Controls.Shape(body, "onSurface", RADIUS, "BORDER")
	card.glow:SetAlpha(0)
	card.edge = Controls.Outline(body, "primary", RADIUS, 2, 2)
	card.edge:Hide()
	card.levelText = Controls.Label(body, "labelSmall", "onSurfaceVariant")
	card.rank = Controls.Glyph(body, "star", 12, "tertiary", true)
	card.nameText = Controls.Label(body, "labelMedium", "onSurface")
	card.nameText:SetWordWrap(false)

	local health = T.Bar.New(body, THICK)
	health.colorTapping, health.colorReaction = true, true
	health.UpdateColor, health.PostUpdate = colorHealth, updateHealth
	health.text = Controls.Label(body, "labelSmall", "onSurfaceVariant")
	health.text:SetJustifyH("RIGHT")
	card.health, self.Health = health, health
	HUD.PlateCast(self, body)

	card.alone = card:CreateFontString(nil, "OVERLAY")
	card.alone:SetPoint("CENTER")
	-- Under the name, in the color the tooltip gives a guild.
	card.guild = card:CreateFontString(nil, "OVERLAY")
	card.guild:SetPoint("TOP", card.alone, "BOTTOM", 0, 0)
	card.guild:SetWordWrap(false)
	card.guild:Hide()
	T.Theme.Bind(card.guild, function(label) label:SetTextColor(T.Theme.Color("nightPrimary")) end)
	card.class = card:CreateTexture(nil, "ARTWORK")
	card.marker = card:CreateTexture(nil, "OVERLAY")
	card.marker:Hide()
	self.RaidTargetIndicator = card.marker

	card.fit = fit
	fit(card)
	self.PreUpdate, self.PostUpdate = beforeAll, afterAll
	self:RegisterEvent("UNIT_NAME_UPDATE", updateName)
	self:RegisterEvent("UNIT_LEVEL", updateLevel)
	self:RegisterEvent("UNIT_CLASSIFICATION_CHANGED", updateRank)
	self:RegisterEvent("UNIT_TARGET", updateEdge)
	self:RegisterEvent("UNIT_FACTION", onSide)
	self:RegisterEvent("UNIT_FLAGS", onSide)
	self:RegisterEvent("UNIT_THREAT_LIST_UPDATE", updateEdge)
end

-- ---------------------------------------------------------------------------
-- The pointer
-- ---------------------------------------------------------------------------

-- The game tells when the pointer finds a unit, but not always when it leaves one.
local lit, looking
local function look()
	looking = false
	local plate = UnitExists("mouseover") and plateOf("mouseover")
	local card = plate and plate.unitFrame and live[plate.unitFrame] and plate.unitFrame.card or nil
	if card ~= lit then
		if lit then
			lit.glow:SetAlpha(0)
		end
		lit = card
		if lit then
			lit.glow:SetAlpha(0.08)
		end
	end
	if lit then
		looking = true
		After(LOOK, look)
	end
end

-- ---------------------------------------------------------------------------
-- The game's side
-- ---------------------------------------------------------------------------

local driver

-- Nothing beyond the game's own plate can be clicked, so that has to be as large as the card.
-- A little more, because the game can draw plates of minor enemies smaller.
local function sizePlates()
	local scale = HUD.Root:GetEffectiveScale() / UIParent:GetEffectiveScale() * 1.25
	driver:SetSize(dp(Get("plate.width")) * scale, T.dpEven(HIGH) * scale)
end

-- The card is what can be clicked and what keeps plates apart.
local function claim(plate, self)
	if plate:CanChangeHitTestPoints() then
		plate:ClearAllHitTestPoints()
		plate:SetAllHitTestPoints(self.card)
	end
end

-- The game lays its own plate out again after some changes, and takes the clicks back.
local hooked = {}
local function hook(theirs)
	if hooked[theirs] or not theirs.UpdateHitTestArea then
		return
	end
	hooked[theirs] = true
	hooksecurefunc(theirs, "UpdateHitTestArea", function()
		local plate = theirs:GetNamePlateFrame()
		local self = plate and plate.unitFrame
		if self and live[self] and not theirs.widgetsOnlyMode then
			claim(plate, self)
		end
	end)
end

-- The game's sign for what a key would act on hangs on its own plate, behind our card. It moves
-- on with that plate, so it goes back when ours is done with it.
local function placeSign(self, theirs)
	local sign = theirs and theirs.SoftTargetFrame
	if sign and not sign:IsForbidden() then
		self.sign, self.theirs = sign, theirs
		sign:SetFrameLevel(self:GetFrameLevel() + 10)
		sign:ClearAllPoints()
		raiseSign(self)
	end
end

local function onAdded(self, _, unit)
	local plate = self:GetParent()
	live[self] = unit
	claim(plate, self)
	hook(plate.UnitFrame)
	placeSign(self, plate.UnitFrame)
	T.SafeCall(plate.SetStackingBoundsFrame, plate, self.card)
end

local function onRemoved(self)
	live[self] = nil
	if self.sign then
		self.sign:ClearAllPoints()
		self.sign:SetPoint("BOTTOM", self.theirs, "TOP", 0, -8)
		self.sign, self.theirs = nil, nil
	end
end

local function eachLive(fn)
	for self in pairs(live) do
		fn(self)
	end
end

local function onEvent(_, event)
	if event == "UPDATE_MOUSEOVER_UNIT" then
		if not looking then
			look()
		end
	else
		eachLive(updateEdge)
	end
end

-- The game changes plates that are there in place, but oUF only looks at new ones.
local function addAll(again)
	local handle = driver:GetScript("OnEvent")
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local unit = plate:GetUnit()
		if unit then
			if again then
				handle(driver, "NAME_PLATE_UNIT_REMOVED", unit)
			end
			handle(driver, "NAME_PLATE_UNIT_ADDED", unit)
		end
	end
end

local function addAgain()
	addAll(true)
end

local function onOption(_, _, name)
	if name == "nameplateShowFriendlyNpcs" then
		After(0, function()
			HUD.WhenSafe(addAgain)
		end)
	end
end

local function refit()
	HUD.WhenSafe(sizePlates)
	for _, self in ipairs(plates) do
		fit(self.card)
		HUD.ArrangePlateCast(self)
	end
	eachLive(function(self)
		self:UpdateAllElements("HudChanged")
	end)
end

local function other()
	for _, name in ipairs(OTHERS) do
		if C_AddOns.IsAddOnLoaded(name) then
			return true
		end
	end
end

HUD.Part(function()
	if not Get("plate.on") or other() then
		return
	end
	T.oUF:RegisterStyle("TonalUIPlate", build)
	T.oUF:SetActiveStyle("TonalUIPlate")
	driver = T.oUF:SpawnNamePlates("TonalUIPlate")
	driver:SetAddedCallback(onAdded)
	driver:SetRemovedCallback(onRemoved)
	-- Those that were there before the HUD, which waits for combat to end.
	addAll()
	sizePlates()
	hooksecurefunc(NamePlateDriverFrame, "UpdateNamePlateSize", function()
		HUD.WhenSafe(sizePlates)
	end)
	local options = CreateFrame("Frame")
	options:RegisterEvent("CVAR_UPDATE")
	options:SetScript("OnEvent", onOption)
	local watcher = CreateFrame("Frame")
	for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED" }) do
		watcher:RegisterEvent(event)
	end
	watcher:SetScript("OnEvent", onEvent)
	T.Listen("HudChanged", refit)
	T.Listen("SizeChanged", refit)
	T.Listen("ThemeChanged", function()
		eachLive(function(self)
			colorHealth(self, nil, self.unit)
			updateName(self)
		end)
	end)
end)
