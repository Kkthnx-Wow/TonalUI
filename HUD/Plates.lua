--[[-----------------------------------------------------------------------------
	Nameplates: a small card over whoever can be attacked, with health, castbar and the
	player's own debuffs, and only a name over friends. The game moves the plates and oUF
	fills them. Plates are made whenever one is needed, also in the middle of a fight, so
	nothing here may wait for combat to end.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Controls, Theme, Media, dp = T.HUD, T.Values, T.Controls, T.Theme, T.Media, T.dp
local pairs, ipairs, select, issecretvalue, After = pairs, ipairs, select, issecretvalue, C_Timer.After
local UnitExists, UnitCanAttack, UnitIsPlayer, UnitReaction = UnitExists, UnitCanAttack, UnitIsPlayer, UnitReaction
local UnitInParty, UnitInRaid = UnitInParty, UnitInRaid
local UnitThreatSituation, UnitAffectingCombat, IsInGroup = UnitThreatSituation, UnitAffectingCombat, IsInGroup
local UnitIsRelatedToActiveQuest = C_QuestLog.UnitIsRelatedToActiveQuest
local plateOf = C_NamePlate.GetNamePlateForUnit
local Get = T.Settings.Get

-- In dp. SIDE: the pictures beside the card.
local HIGH, RADIUS, PAD, THICK, SIDE, GAP = 34, 8, 10, 8, 20, 4
-- The line under the name of a friend who is the target, and how high such a name is to click.
local MARK, LINE, NAME = 24, 3, 20
-- How strong the others are drawn while there is a target, and how often to look whether the
-- pointer is still there, in seconds.
local DIMMED, LOOK = 0.8, 0.1
-- How long to wait for the quest log to calm down, in seconds.
local QUESTS = 0.3

-- Addons that only make nameplates. With one of them TonalUI leaves the plates alone.
local OTHERS = { "Plater", "Platynator", "Kui_Nameplates", "NeatPlates", "TidyPlates_ThreatPlates" }

local DEBUFFS = {
	-- Wide enough for a time such as "28 m".
	size = 26,
	radius = 4,
	lift = 4,
	refresh = function(kind)
		kind.across = Get("plate.width")
	end,
	across = 170,
	groups = { { key = "debuffs", filter = "HARMFUL|PLAYER|INCLUDE_NAME_PLATE_ONLY", harmful = true, option = "plate.auras",
		-- What has a place of its own does not come twice.
		without = { "plate.control", "|!CROWD_CONTROL" } } },
	-- The last place of the row is for a buff that someone in the group can take off the enemy.
	spare = function()
		return Get("plate.purge") and 1 or 0
	end,
	slots = {
		{ key = "purge", filter = "HELPFUL|RAID_PLAYER_DISPELLABLE", option = "plate.purge", asRow = true, ringRole = "onNight", radius = 4, lift = 4, timed = true, point = "BOTTOMRIGHT", to = "TOPRIGHT", x = 0, y = 4 },
		-- From anyone, over the class icon or the quest sign, and wide enough for its time.
		{ key = "control", filter = "HARMFUL|CROWD_CONTROL", harmful = true, option = "plate.control", size = 28, radius = 4, timed = true, point = "RIGHT", to = "LEFT", x = -4, y = 0 },
	},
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

-- How the threat stands: 0 when all is as it should be, 1 to 3 in the steps of the game as it goes
-- wrong, or nil when there is nothing to tell, as alone. For a tank it is wrong when a creature
-- hits someone else, for the rest of a group when it hits them. The second value says whether the
-- plate needs the player's eye.
local function threatOf(unit)
	if not IsInGroup() or yes(UnitIsPlayer(unit)) or isFriend(unit) then
		return nil
	end
	local threat = UnitThreatSituation("player", unit)
	if issecretvalue(threat) then
		return nil
	end
	if not Values.IsTank() then
		return threat, threat ~= nil and threat >= 2
	elseif threat ~= nil and threat >= 2 then
		return threat == 3 and 0 or 2, false
	elseif not yes(UnitAffectingCombat(unit)) then
		return nil
	end
	-- Without any threat it may be a stranger's fight, unless it goes for one of the group.
	local victim = unit .. "target"
	if threat ~= nil or yes(UnitInParty(victim)) or yes(UnitInRaid(victim)) then
		return 3, true
	end
end

local function isUnit(self, unit)
	local plate = plateOf(unit)
	return plate ~= nil and plate == self:GetParent()
end

-- asked: whether alarm is known already, because looking at the threat costs the most here.
local function updateEdge(self, _, _, asked, alarm)
	local card = self.card
	if asked ~= true then
		alarm = select(2, threatOf(self.unit))
	end
	alarm = Get("plate.threat") and alarm or false
	local target, focus = isUnit(self, "target"), isUnit(self, "focus")
	local shown = target or focus or alarm
	if shown then
		-- Thicker, so that it is not only the color that tells it from the target.
		local line = alarm and 3 or 2
		if card.edge.line ~= line then
			card.edge.line = line
			Media.Ring(card.edge, dp(RADIUS), dp(line))
		end
		Controls.Paint(card.edge, alarm and "danger" or target and "primary" or "tertiary")
		Controls.Paint(card.markShape, target and "nightPrimary" or "onNightVariant")
	end
	card.edge:SetShown(shown)
	card.mark:SetShown(card.plain and (target or focus))
	card:SetAlpha(Get("plate.dim") and not card.plain and not target and not alarm and UnitExists("target") and DIMMED or 1)
end

local function updateName(self)
	local card = self.card
	if card.plain then
		Values.Name(card.alone, self.unit)
		card.alone:SetTextColor(Values.Color(self.unit, true))
		local player = Get("plate.guild") and yes(UnitIsPlayer(self.unit))
		card.guild:SetShown(player and Values.Guild(card.guild, self.unit) or false)
		card.mark:SetPoint("TOP", card.guild:IsShown() and card.guild or card.alone, "BOTTOM", 0, -dp(2))
	else
		Values.Name(card.nameText, self.unit)
	end
end

local function updateLevel(self)
	local label = self.card.levelText
	Values.Level(label, self.unit)
	label:SetTextColor(Values.LevelColor(self.unit))
end

local function updateQuest(self)
	local card = self.card
	card.quest:SetShown(not card.plain and Get("plate.quest") and yes(UnitIsRelatedToActiveQuest(self.unit)))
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

local function paintHealth(self, threat)
	if threat and Get("plate.threatBar") then
		self.Health:SetLook(Values.ThreatColor(threat))
	else
		self.Health:SetLook(Values.Color(self.unit))
	end
end

local function colorHealth(self, event, unit)
	if unit == self.unit and not HUD.ONLY_HEALTH[event] then
		paintHealth(self, (threatOf(unit)))
	end
end

-- The class of a player can arrive as late as the name.
local function onName(self)
	updateName(self)
	colorHealth(self, nil, self.unit)
end

local function onThreat(self)
	local threat, alarm = threatOf(self.unit)
	updateEdge(self, nil, nil, true, alarm)
	paintHealth(self, threat)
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
local function wantsIcons()
	return Get("plate.auras") or Get("plate.purge") or Get("plate.control")
end

-- Whether anything stands in the row above the card.
local function hasRow()
	return Get("plate.auras") or Get("plate.purge")
end

local function makeNext()
	local self = table.remove(queue, 1)
	local card = self.card
	if live[self] and not card.plain and wantsIcons() then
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

-- What can be clicked, and what keeps plates apart: the card with the row of icons over it, or
-- only the line of a name. The castbar comes and goes and would make the plates jump.
local function claim(self)
	local plate, card = self:GetParent(), self.card
	if plate:CanChangeHitTestPoints() then
		plate:ClearAllHitTestPoints()
		plate:SetAllHitTestPoints(card.plain and card.line or card)
	end
	T.SafeCall(plate.SetStackingBoundsFrame, plate, card.plain and card.line or card.bounds)
end

local showAllIcons

-- The game's sign for what a key would act on, above all that is ours.
local function raiseSign(self)
	if self.sign then
		local card = self.card
		local up = not card.plain and hasRow() and dp(DEBUFFS.y) + HUD.AuraSize(DEBUFFS) + dp(GAP) or dp(card.plain and card.marker:IsShown() and SIDE + 2 * GAP or GAP)
		self.sign:SetPoint("BOTTOM", card.plain and card.alone or card, "TOP", 0, up / T.Bars.Scaled(self.sign))
	end
end

-- The game's documents do not say whether its icons lock the frame around them in a fight. If
-- they do, the row goes see-through at once and is put away after.
local function showIcons(self)
	local card = self.card
	if card.auras then
		local wanted = not card.plain and wantsIcons()
		card.auras:SetAlpha(wanted and 1 or 0)
		if card.auras:IsShown() == wanted then
			return
		elseif HUD.MayMove(card.auras) then
			card.auras:SetShown(wanted)
		else
			HUD.WhenSafe(showAllIcons)
		end
	end
end

function showAllIcons()
	for self in pairs(live) do
		showIcons(self)
		-- While it was hidden, the plate may have gone to another unit.
		showAuras(self.card)
	end
end

-- Moves the combo points to the plate of the target, for classes that have them.
local lookAtCombo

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
			card.mark:Hide()
		end
		claim(self)
		card.class:ClearAllPoints()
		card.marker:ClearAllPoints()
		if plain then
			card.class:SetPoint("RIGHT", card.alone, "LEFT", -dp(GAP), 0)
			card.marker:SetPoint("BOTTOM", card.alone, "TOP", 0, dp(GAP))
		else
			card.class:SetPoint("RIGHT", card, "LEFT", -dp(GAP), 0)
			card.marker:SetPoint("LEFT", card, "RIGHT", dp(GAP), 0)
		end
		if lookAtCombo and isUnit(self, "target") then
			lookAtCombo()
		end
	end
	local icons = not plain and wantsIcons()
	if icons and not card.asked then
		card.asked = true
		queue[#queue + 1] = self
		if not queue[2] then
			After(0, makeNext)
		end
	end
	showIcons(self)
	raiseSign(self)
end

local function updateAll(self)
	setForm(self)
	updateName(self)
	updateLevel(self)
	updateClass(self)
	updateRank(self)
	updateQuest(self)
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
		onThreat(self)
		if card.plain then
			updateName(self)
		elseif lookAtCombo and isUnit(self, "target") then
			lookAtCombo()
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
	card:SetSize(T.dpEven(Get("plate.width")), T.dpEven(HIGH))
	card.levelText:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -dp(5))
	card.rank:SetPoint("LEFT", card.levelText, "RIGHT", dp(2), 0)
	card.health.text:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -dp(5))
	card.nameText:SetPoint("RIGHT", card.health.text, "LEFT", -dp(GAP), 0)
	card.health:SetPoint("TOPLEFT", card, "TOPLEFT", pad, -dp(21))
	card.health:SetPoint("TOPRIGHT", card, "TOPRIGHT", -pad, -dp(21))
	card.line:SetSize(card:GetWidth(), T.dpEven(NAME))
	card.bounds:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, hasRow() and dp(DEBUFFS.y) + HUD.AuraSize(DEBUFFS) or 0)
	card.mark:SetSize(dp(MARK), dp(LINE))
	card.quest:SetSize(T.dpEven(SIDE), T.dpEven(SIDE))
	card.quest:SetPoint("RIGHT", card, "LEFT", -dp(GAP), 0)
	card.class:SetSize(T.dpEven(SIDE), T.dpEven(SIDE))
	card.marker:SetSize(T.dpEven(SIDE), T.dpEven(SIDE))
	Media.Text(card.alone, "titleSmall", "OUTLINE")
	Media.Text(card.guild, "bodySmall", "OUTLINE")
	-- The places beside the card are set with its form.
	card.plain = nil
end

local function build(self)
	local card = HUD.Layer(self)
	card:SetPoint("CENTER", self, "CENTER", 0, 0)
	self.card, card.owner = card, self
	plates[#plates + 1] = self

	local body = CreateFrame("Frame", nil, card)
	body:SetAllPoints(card)
	card.body = body
	HUD.Backdrop(body, RADIUS)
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
	-- Under the name, smaller, lighter and gray: a color of its own was easily taken for that of
	-- a class, and guild and name for one text (2026-12-21).
	card.guild = card:CreateFontString(nil, "OVERLAY")
	card.guild:SetPoint("TOP", card.alone, "BOTTOM", 0, -2)
	card.guild:SetWordWrap(false)
	card.guild:Hide()
	T.Theme.Bind(card.guild, function(label) label:SetTextColor(T.Theme.Color("onNightVariant")) end)
	card.mark = CreateFrame("Frame", nil, card)
	card.mark:Hide()
	card.markShape = Controls.Shape(card.mark, "nightPrimary", LINE / 2)
	card.line, card.bounds = CreateFrame("Frame", nil, card), CreateFrame("Frame", nil, card)
	card.line:SetPoint("CENTER")
	card.bounds:SetPoint("BOTTOMLEFT")
	-- The game measures what a frame draws. Without this it takes its own plate (seen in the
	-- game, 2026-12-21).
	for _, area in ipairs({ card.line, card.bounds }) do
		local drawn = area:CreateTexture(nil, "BACKGROUND")
		drawn:SetColorTexture(0, 0, 0, 0)
		drawn:SetAllPoints(area)
	end
	-- In the place of the class icon, which only players have.
	card.quest = CreateFrame("Frame", nil, card)
	Controls.Shape(card.quest, "tertiary", SIDE / 2)
	Controls.Glyph(card.quest, "assignment", 14, "onTertiary", true):SetPoint("CENTER")
	card.quest:Hide()
	card.class = card:CreateTexture(nil, "ARTWORK")
	card.marker = card:CreateTexture(nil, "OVERLAY")
	card.marker:Hide()
	self.RaidTargetIndicator = card.marker
	-- Set or taken away later, it moves the sign above it.
	self.RaidTargetIndicator.PostUpdate = function()
		raiseSign(self)
	end

	card.fit = fit
	fit(card)
	self.PreUpdate, self.PostUpdate = beforeAll, afterAll
	self:RegisterEvent("UNIT_NAME_UPDATE", onName)
	self:RegisterEvent("UNIT_LEVEL", updateLevel)
	self:RegisterEvent("UNIT_CLASSIFICATION_CHANGED", updateRank)
	self:RegisterEvent("UNIT_TARGET", onThreat)
	self:RegisterEvent("UNIT_FACTION", onSide)
	self:RegisterEvent("UNIT_FLAGS", onSide)
	self:RegisterEvent("UNIT_THREAT_LIST_UPDATE", onThreat)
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
	driver:SetSize(T.dpEven(Get("plate.width")) * scale, T.dpEven(HIGH) * scale)
end

-- The game lays its own plate out again after some changes, and takes the clicks back.
local hooked = {}
local function hook(theirs)
	if not theirs or hooked[theirs] or not theirs.UpdateHitTestArea then
		return
	end
	hooked[theirs] = true
	hooksecurefunc(theirs, "UpdateHitTestArea", function()
		local plate = theirs:GetNamePlateFrame()
		local self = plate and plate.unitFrame
		if self and live[self] and not theirs.widgetsOnlyMode then
			claim(self)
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
	claim(self)
	hook(plate.UnitFrame)
	placeSign(self, plate.UnitFrame)
	if lookAtCombo then
		lookAtCombo()
	end
end

local function onRemoved(self)
	live[self] = nil
	if self.sign then
		self.sign:ClearAllPoints()
		self.sign:SetPoint("BOTTOM", self.theirs, "TOP", 0, -8)
		self.sign, self.theirs = nil, nil
	end
	if lookAtCombo then
		lookAtCombo()
	end
end

-- The card of the target, or nil without one.
local function targetCard()
	local plate = plateOf("target")
	local self = plate and plate.unitFrame
	return self and live[self] and not isFriend(self.unit) and self.card or nil
end

local function eachLive(fn)
	for self in pairs(live) do
		fn(self)
	end
end

-- The quest log tells of every step several times over.
local asked
local function lookAtQuests()
	asked = false
	eachLive(updateQuest)
end

local function onEvent(_, event, unit)
	if event == "QUEST_LOG_UPDATE" then
		if not asked then
			asked = true
			After(QUESTS, lookAtQuests)
		end
	elseif event == "UNIT_FACTION" then
		-- The player switched the fight with other players on or off.
		if unit == "player" then
			eachLive(onSide)
		end
	elseif event == "PLAYER_LEVEL_UP" then
		-- The new level is not in place yet.
		After(0, function()
			eachLive(updateLevel)
		end)
	elseif event == "UPDATE_MOUSEOVER_UNIT" then
		if not looking then
			look()
		end
	elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ROLES_ASSIGNED" or event == "UPDATE_SHAPESHIFT_FORM" then
		eachLive(onThreat)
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
		if not HUD.MayMove(self.card) then
			return HUD.WhenSafe(refit)
		end
	end
	for _, self in ipairs(plates) do
		fit(self.card)
		HUD.ArrangePlateCast(self)
	end
	eachLive(function(self)
		self:UpdateAllElements("HudChanged")
	end)
	if lookAtCombo then
		lookAtCombo(true)
	end
end

HUD.Part(function()
	if not Get("plate.on") or HUD.Running(OTHERS) then
		return
	end
	T.oUF:RegisterStyle("TonalUIPlate", build)
	T.oUF:SetActiveStyle("TonalUIPlate")
	driver = T.oUF:SpawnNamePlates("TonalUIPlate")
	driver:SetAddedCallback(onAdded)
	driver:SetRemovedCallback(onRemoved)
	lookAtCombo = HUD.PlateCombo(targetCard, function(card, room)
		HUD.LowerPlateCast(card.owner, room)
	end)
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
	for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UPDATE_MOUSEOVER_UNIT", "QUEST_LOG_UPDATE", "UNIT_FACTION", "PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "UPDATE_SHAPESHIFT_FORM" }) do
		watcher:RegisterEvent(event)
	end
	watcher:SetScript("OnEvent", onEvent)
	-- An aura makes a tank too (PlayerUtil.IsPlayerEffectivelyTank), and that has no event of its own.
	local tank, auras = Values.IsTank(), CreateFrame("Frame")
	auras:RegisterUnitEvent("UNIT_AURA", "player")
	auras:SetScript("OnEvent", function()
		local now = Values.IsTank()
		if now ~= tank then
			tank = now
			eachLive(onThreat)
		end
	end)
	T.Listen("HudChanged", refit)
	T.Listen("SizeChanged", refit)
	T.Listen("ThemeChanged", function()
		eachLive(function(self)
			colorHealth(self, nil, self.unit)
			updateName(self)
			updateLevel(self)
		end)
	end)
end)
