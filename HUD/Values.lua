--[[-----------------------------------------------------------------------------
	Texts and colors for units. Forever hides many values from addons: a hidden
	value may go to a widget, but it must not be compared, calculated with or used
	as a key. Every value that can be hidden passes through here.
-----------------------------------------------------------------------------]]

local _, T = ...

local issecretvalue = issecretvalue
local UnitName, UnitLevel, UnitClass, UnitReaction, UnitCanAttack = UnitName, UnitLevel, UnitClass, UnitReaction, UnitCanAttack
local UnitIsConnected, UnitIsDead, UnitIsGhost, UnitIsPlayer = UnitIsConnected, UnitIsDead, UnitIsGhost, UnitIsPlayer
local UnitIsTapDenied, UnitPlayerControlled, UnitPowerType = UnitIsTapDenied, UnitPlayerControlled, UnitPowerType
local UnitHealthPercent, AbbreviateNumbers = UnitHealthPercent, AbbreviateNumbers
local UnitAffectingCombat, UnitClassification, UnitIsGroupLeader = UnitAffectingCombat, UnitClassification, UnitIsGroupLeader
local UnitIsPVP, UnitThreatSituation, IsResting, GetComboPoints = UnitIsPVP, UnitThreatSituation, IsResting, GetComboPoints
local select = select
local Theme, Color = T.Theme, T.Color

local Values = {}
T.Values = Values

Values.Hidden = issecretvalue

-- True only for a value that can be read and is not false or nil.
local function known(value)
	return not issecretvalue(value) and value and true or false
end

-- ---------------------------------------------------------------------------
-- Texts
-- ---------------------------------------------------------------------------

function Values.Name(label, unit)
	local name, surname = UnitName(unit)
	if not issecretvalue(name) and not issecretvalue(surname) and surname and surname ~= "" then
		name = name .. " " .. surname
	end
	label:SetText(name)
end

-- The guild of a player in the game's form, <Name>. Returns whether there may be one; a
-- hidden value is drawn as it is, without the brackets.
function Values.Guild(label, unit)
	local guild = GetGuildInfo(unit)
	if issecretvalue(guild) then
		label:SetText(guild)
		return true
	end
	label:SetText(guild and guild ~= "" and "<" .. guild .. ">" or "")
	return guild ~= nil and guild ~= ""
end

-- For cards with little room.
function Values.FirstName(label, unit)
	label:SetText((UnitName(unit)))
end

function Values.Level(label, unit)
	local level = UnitLevel(unit)
	-- The game says -1 for a creature that is far too strong.
	if not issecretvalue(level) and level < 0 then
		level = "??"
	end
	label:SetText(level)
end

-- The word for a unit that has no health to show, or nil.
function Values.State(unit)
	if not UnitIsConnected(unit) then
		return T.L["Offline"]
	elseif UnitIsGhost(unit) then
		return T.L["Ghost"]
	elseif UnitIsDead(unit) then
		return T.L["Dead"]
	end
end

-- how: number, percent, both or none.
function Values.Health(label, unit, current, how)
	if how == "none" then
		label:SetText("")
	elseif how == "number" then
		label:SetText(AbbreviateNumbers(current))
	else
		local percent = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
		if how == "both" then
			label:SetFormattedText("%s  %d%%", AbbreviateNumbers(current), percent)
		else
			label:SetFormattedText("%d%%", percent)
		end
	end
end

function Values.Power(label, current)
	label:SetText(AbbreviateNumbers(current))
end

-- ---------------------------------------------------------------------------
-- Colors
-- ---------------------------------------------------------------------------

local NEUTRAL, FRIENDLY = "#E0C020", "#33B24A"
local POWER = { MANA = "#3A6DF0", RAGE = "#E03C31", ENERGY = "#F2D53C", FOCUS = "#FF8040" }

-- The game only has a gray for threat that is as it should be, which says "out of reach" on our
-- bars. Blue is told from yellow and red by everyone.
local SAFE = "#3A6DF0"

-- A color moved to the tone that fits the theme. Kept, because the math is not free.
local toned = { [true] = {}, [false] = {} }

local function tone(hex, night)
	local dark = night or T.Settings.Get("theme.dark")
	local color = toned[dark][hex]
	if not color then
		local r, g, b = Color.FromHex(hex)
		color = { Theme.Primary(r, g, b, dark) }
		toned[dark][hex] = color
	end
	return color[1], color[2], color[3]
end

Values.Tone = tone

-- How hard a unit is for the player, in the game's own colors. A plain gray for one that cannot
-- be fought or whose level is hidden.
function Values.LevelColor(unit)
	local level, foe = UnitLevel(unit), UnitCanAttack("player", unit)
	if not known(foe) or issecretvalue(level) then
		return Theme.Color("onSurfaceVariant")
	end
	-- The game says -1 for a creature that is far too strong.
	local color = level < 0 and QuestDifficultyColors.impossible or GetCreatureDifficultyColor(level)
	if color == QuestDifficultyColors.trivial then
		return Theme.Color("onSurfaceVariant")
	end
	return tone(Color.ToHex(color.r, color.g, color.b))
end

-- The class of a player, such as "MAGE", or nil when there is none or it is hidden.
function Values.Class(unit)
	if known(UnitIsPlayer(unit)) then
		local _, class = UnitClass(unit)
		return known(class) and RAID_CLASS_COLORS[class] and class or nil
	end
end

-- night: for dark ground in both themes.
function Values.Color(unit, night)
	if not UnitIsConnected(unit) or (not UnitPlayerControlled(unit) and UnitIsTapDenied(unit)) then
		return Theme.Color(night and "onNightVariant" or "outline")
	end
	if known(UnitIsPlayer(unit)) then
		local _, class = UnitClass(unit)
		if issecretvalue(class) then
			-- The game knows the color, but its tone cannot be changed.
			return C_ClassColor.GetClassColor(class):GetRGB()
		end
		local color = RAID_CLASS_COLORS[class]
		if color then
			return tone(Color.ToHex(color.r, color.g, color.b), night)
		end
	end
	local reaction = UnitReaction(unit, "player")
	if issecretvalue(reaction) or not reaction or reaction == 4 then
		return tone(NEUTRAL, night)
	elseif reaction < 4 then
		return Theme.Color(night and "nightDanger" or "danger")
	end
	return tone(FRIENDLY, night)
end

function Values.PowerColor(unit)
	local _, token = UnitPowerType(unit)
	return tone(not issecretvalue(token) and POWER[token] or POWER.MANA)
end

function Values.ManaColor()
	return tone(POWER.MANA)
end

-- The hues of the game for threat, yellow and orange. In one tone, as other colors are, they look
-- the same to many people, so these differ in how light they are too.
local THREAT = { [true] = { "#FFE14D", "#F08000" }, [false] = { "#857000", "#B45300" } }

-- 0: all is as it should be. 1 to 3: the steps of the game.
function Values.ThreatColor(threat)
	if threat == 0 then
		return tone(SAFE)
	elseif threat == 3 then
		return Theme.Color("danger")
	end
	return Color.FromHex(THREAT[T.Settings.Get("theme.dark") and true or false][threat])
end

-- ---------------------------------------------------------------------------
-- Signs: each gives an icon and a color role, or nothing
-- ---------------------------------------------------------------------------

function Values.Status(unit)
	if unit == "player" and UnitAffectingCombat(unit) then
		return "swords", "danger"
	elseif unit == "player" and IsResting() then
		return "bedtime", "primary"
	elseif known(UnitIsPlayer(unit)) and known(UnitIsPVP(unit)) then
		return "flag", "tertiary"
	end
end

local RANKS = { worldboss = "skull", elite = "star", rareelite = "diamond", rare = "diamond" }

function Values.Rank(unit)
	if known(UnitIsGroupLeader(unit)) then
		return "crown", "tertiary"
	end
	local rank = UnitClassification(unit)
	local icon = not issecretvalue(rank) and RANKS[rank]
	if icon then
		return icon, "tertiary"
	end
end

-- What the unit said in a ready check: "ready", "notready", "waiting" or nil.
function Values.Ready(unit)
	local answer = GetReadyCheckStatus(unit)
	return known(answer) and answer or nil
end

function Values.Rising(unit)
	if known(UnitHasIncomingResurrection(unit)) then
		return "cardiology", "primary"
	end
end

-- How strong a card in a group is drawn. The game never tells an addon whether someone is in
-- range, so this number is hidden. faded counts when the game checked and found them too far.
function Values.RangeAlpha(unit, faded)
	local near, checked = UnitInRange(unit)
	local choose = C_CurveUtil.EvaluateColorValueFromBoolean
	return choose(checked, choose(near, 1, faded), 1)
end

-- Whether the unit is the player's target. The game may hide the answer, so it only goes to a
-- widget. Some pairs of units may not be compared at all.
function Values.IsTarget(unit)
	if not UnitExists("target") or not C_Secrets.CanCompareUnitTokens(unit, "target") then
		return false
	end
	return UnitIsUnit(unit, "target")
end

-- Whether a creature is attacking the unit. 2 and 3 mean it is the one being attacked.
function Values.Threatened(unit)
	local threat = UnitThreatSituation(unit)
	return known(threat) and threat >= 2
end

local MOODS = {
	{ "sentiment_dissatisfied", "danger" },
	{ "sentiment_neutral", "onSurfaceVariant" },
	{ "sentiment_satisfied", "primary" },
}

-- Only a hunter's pet has a mood.
function Values.Mood()
	local _, hunter = HasPetUI()
	local mood = hunter and MOODS[C_PetInfo.GetPetHappiness()]
	if mood then
		return mood[1], mood[2]
	end
end

-- ---------------------------------------------------------------------------
-- Combo points
-- ---------------------------------------------------------------------------

function Values.HasCombo()
	local class = select(2, UnitClass("player"))
	return class == "ROGUE" or class == "DRUID"
end

-- The number, which may be hidden, or nil while the player has no energy, as a druid outside
-- cat form.
function Values.Combo()
	local _, token = UnitPowerType("player")
	if token == "ENERGY" then
		return GetComboPoints("player", "target")
	end
end
