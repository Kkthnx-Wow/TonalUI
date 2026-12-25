--[[-----------------------------------------------------------------------------
	Throwaway page for the unit frames. /tonal frames opens and closes it, out of combat.
	One visit to a dungeon answers what Blizzard's code cannot tell:

	1. Do debuffs of vanilla bosses carry isBossAura, or a mark for a role? (for group.boss)
	2. Is UnitIsDead true for a member that feigns death?
	3. Does the game hide Weakened Soul?
	4. Does the hidden id of who interrupted a cast give a name?
	5. Which of the watched buffs does the game mark with RAID_IN_COMBAT?
	6. What does a spell cost while Clearcasting makes it free, when it is sent and when it is done?

	The page counts what it sees and keeps it in TonalUIDB.framesProbe, without names of players. What is
	hidden is only counted as hidden. For that there are the rows of icons at the top: the game fills
	them by its own marks, also when it hides them from addons, and the player compares them.
	Nothing listens while dev.frames is off.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD = T.HUD
local format, tostring, ipairs, pairs, pcall, sort, concat = string.format, tostring, ipairs, pairs, pcall, table.sort, table.concat
local issecretvalue, InCombatLockdown = issecretvalue, InCombatLockdown

T.Options.Register({ key = "dev.frames", type = "toggle", default = false, name = "Probe frames", desc = "" })

local WIDTH, ROW, PAD, LOG, ICON = 480, 26, 8, 190, 22
-- How many different answers a question keeps.
local MOST, FULL = 60, "the list is full, and more was seen"
local WEAKENED = 6788
local QUESTIONS = { "Debuffs of bosses", "Feigned death", "What the game hides", "Who interrupted", "Marks on watched buffs", "What your spells cost" }
local WATCHED = {}
for _, list in pairs(HUD.Watched) do
	for id in pairs(list) do
		WATCHED[id] = true
	end
end
-- The rows in pairs: all of a kind, then only what the game marks.
local ROWS = {
	{ "All debuffs", "HARMFUL" },
	{ "isBossAura", "HARMFUL", { isBossAura = true } },
	{ "isBossOrRoleAura", "HARMFUL", { isBossOrRoleAura = true } },
	{ "Watched buffs", "HELPFUL", { includeSpellIDs = WATCHED } },
	{ "with RAID_IN_COMBAT", "HELPFUL|RAID_IN_COMBAT", { includeSpellIDs = WATCHED } },
}
local UNITS = { "player", "party1", "party2", "party3", "party4", "target" }
local OURS = { "player", "party1", "party2", "party3", "party4" }
local CASTERS = { "player", "target", "focus", "boss1", "boss2", "boss3", "boss4", "boss5" }

local on, window, box, notes, live, waiting, sent, sentCost
local containers, dirty, listeners = {}, {}, {}
local shown = 1

-- ---------------------------------------------------------------------------
-- What was seen
-- ---------------------------------------------------------------------------

local function say(value)
	if issecretvalue(value) then
		return "hidden"
	end
	return tostring(value)
end

local function place()
	local _, kind = GetInstanceInfo()
	return format("%s, %s", say(kind), InCombatLockdown() and "in a fight" or "no fight")
end

local function show()
	waiting = false
	if not window then
		return
	end
	local text = {}
	for question, title in ipairs(QUESTIONS) do
		text[#text + 1] = format("%d. %s", question, title)
		local lines = {}
		for line, count in pairs(notes[question]) do
			lines[#lines + 1] = format("   %s  (%d)", line, count)
		end
		sort(lines)
		text[#text + 1] = lines[1] and concat(lines, "\n") or "   nothing yet"
	end
	box:SetText(concat(text, "\n"))
end

local function showSoon()
	if not waiting then
		waiting = true
		C_Timer.After(0.5, show)
	end
end

-- once: for what is looked at again and again, where a number says nothing.
local function note(question, line, once)
	local list = notes[question]
	if not list[line] then
		local count = 0
		for _ in pairs(list) do
			count = count + 1
		end
		if count >= MOST then
			line = FULL
		end
		if list[FULL] then
			return
		end
	elseif once then
		return
	end
	list[line] = (list[line] or 0) + 1
	showSoon()
end

-- ---------------------------------------------------------------------------
-- The questions
-- ---------------------------------------------------------------------------

-- Whether an aura has the mark of a filter. The question itself can be refused.
local function marked(unit, id, filter)
	local ok, out = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, unit, id, filter)
	if not ok then
		return "refused"
	elseif issecretvalue(out) then
		return "hidden"
	end
	return out and "no" or "yes"
end

local function lookAt(unit, filter)
	local ok, auras = pcall(C_UnitAuras.GetUnitAuras, unit, filter)
	local question = filter == "HARMFUL" and 1 or 5
	if not ok or issecretvalue(auras) or type(auras) ~= "table" then
		note(question, format("the game does not tell the auras (%s)", place()), true)
		return
	end
	for _, aura in ipairs(auras) do
		local id = aura.spellId
		if issecretvalue(id) or issecretvalue(aura.name) then
			note(question, format("an aura with a hidden spell: isBossAura %s (%s)", say(aura.isBossAura), place()), true)
		elseif question == 1 then
			-- What a player did to another is not the question.
			local mine = aura.isFromPlayerOrPlayerPet
			if issecretvalue(mine) or not mine then
				note(1, format("%s %s: isBossAura %s, tank %s, healer %s, damage %s", say(aura.name), say(id), say(aura.isBossAura),
					say(aura.isTankRoleAura), say(aura.isHealerRoleAura), say(aura.isDPSRoleAura)), true)
			end
		elseif WATCHED[id] then
			local instance = aura.auraInstanceID
			note(5, format("%s %s: RAID_IN_COMBAT %s, RAID %s, BIG_DEFENSIVE %s", say(aura.name), say(id),
				marked(unit, instance, "HELPFUL|RAID_IN_COMBAT"), marked(unit, instance, "HELPFUL|RAID"), marked(unit, instance, "HELPFUL|BIG_DEFENSIVE")), true)
		end
	end
end

-- UNIT_AURA comes many times a second, so the units only wait here.
local function lookAtAuras()
	if on then
		for unit in pairs(dirty) do
			dirty[unit] = nil
			T.SafeCall(lookAt, unit, "HARMFUL")
			T.SafeCall(lookAt, unit, "HELPFUL")
		end
	end
	wipe(dirty)
end

local function lookAtDeath(unit)
	local dead, ghost, feigns = UnitIsDead(unit), UnitIsGhost(unit), UnitIsFeignDeath(unit)
	-- Alive and well is no answer. What is hidden is one.
	if issecretvalue(dead) or issecretvalue(feigns) or dead or feigns then
		local _, class = UnitClass(unit)
		note(2, format("%s: UnitIsDead %s, UnitIsFeignDeath %s, UnitIsGhost %s (%s)", say(class), say(dead), say(feigns), say(ghost), place()), true)
	end
end

local function lookAtSecrecy()
	local names = {}
	for name, value in pairs(Enum.SecrecyLevel) do
		names[value] = name
	end
	local function ask(id)
		local _, level = pcall(C_Secrets.GetSpellAuraSecrecy, id)
		local _, now = pcall(C_Secrets.ShouldSpellAuraBeSecret, id)
		return format("%s, hidden now: %s (%s)", not issecretvalue(level) and names[level] or say(level), say(now), place())
	end
	note(3, format("Weakened Soul %d: %s", WEAKENED, ask(WEAKENED)), true)
	-- One line for all that get the same answer.
	local ids, same = {}, {}
	for id in pairs(WATCHED) do
		ids[#ids + 1] = id
	end
	sort(ids)
	for _, id in ipairs(ids) do
		local answer = ask(id)
		same[answer] = (same[answer] and same[answer] .. ", " or "") .. id
	end
	for answer, list in pairs(same) do
		note(3, format("Watched buffs %s: %s", list, answer), true)
	end
end

-- by: the id of who did it. For a channel that ended by itself there is none.
local function lookAtInterrupt(event, unit, by)
	local known = not issecretvalue(by)
	if known and by == nil then
		if event == "INTERRUPTED" then
			note(4, format("%s, %s: no id (%s)", unit, event, place()))
		end
		return
	end
	local ok, name = pcall(UnitNameFromGUID, by)
	local own = UnitGUID("player")
	local words = "refused"
	if ok and issecretvalue(name) then
		words = "hidden, read it above"
	elseif ok then
		words = name == nil and "nil" or name == "" and "empty" or name == UNKNOWNOBJECT and "unknown" or "readable"
	end
	note(4, format("%s, %s: id %s%s, name %s (%s)", unit, event, known and "readable" or "hidden", known and not issecretvalue(own) and by == own and " and your own" or "", words, place()))
	-- A label may show a hidden name, and only the player can read it there.
	if ok and (issecretvalue(name) or name) then
		live:SetFormattedText("Last interrupt by: [%s]", name)
	else
		live:SetText("Last interrupt: no name")
	end
end

-- What a spell of yours costs now, in words.
local function manaOf(spell)
	local ok, costs = pcall(C_Spell.GetSpellPowerCost, spell)
	if not ok then
		return "refused"
	elseif issecretvalue(costs) then
		return "hidden"
	end
	for _, cost in ipairs(costs or {}) do
		if issecretvalue(cost.type) or cost.type == Enum.PowerType.Mana then
			return say(cost.cost)
		end
	end
	return "none"
end

-- The unit of an event may be hidden, so every unit has a listener of its own and is known from that.
local auras, deaths, casts, own, global = {}, {}, {}, {}, {}

function auras.UNIT_AURA(unit)
	if not next(dirty) then
		C_Timer.After(0.5, lookAtAuras)
	end
	dirty[unit] = true
end

deaths.UNIT_FLAGS = lookAtDeath
deaths.UNIT_HEALTH = lookAtDeath

function casts.UNIT_SPELLCAST_INTERRUPTED(unit, _, _, _, by)
	lookAtInterrupt("INTERRUPTED", unit, by)
end

function casts.UNIT_SPELLCAST_CHANNEL_STOP(unit, _, _, _, by)
	lookAtInterrupt("CHANNEL_STOP", unit, by)
end

function own.UNIT_SPELLCAST_SENT(_, _, _, cast, spell)
	sent, sentCost = cast, manaOf(spell)
end

function own.UNIT_SPELLCAST_SUCCEEDED(_, _, cast, spell)
	if not issecretvalue(cast) and not issecretvalue(sent) and cast == sent then
		note(6, format("spell %s: mana %s when sent, %s when done", say(spell), sentCost, manaOf(spell)), true)
	end
end

function global.PLAYER_REGEN_DISABLED()
	-- The last moment it can be let go of.
	window:StopMovingOrSizing()
	lookAtSecrecy()
end

global.PLAYER_ENTERING_WORLD = lookAtSecrecy
global.ENCOUNTER_START = lookAtSecrecy

-- unit: the only one it hears of, or nil for events about nobody. The handlers get it first, then what came.
local function listen(handlers, unit)
	local listener = CreateFrame("Frame")
	listener.probes = true
	listener:SetScript("OnEvent", function(_, event, ...)
		T.SafeCall(handlers[event], unit, ...)
	end)
	listeners[#listeners + 1] = { frame = listener, handlers = handlers, unit = unit }
end

local function listenToAll()
	if not listeners[1] then
		for _, unit in ipairs(OURS) do
			listen(auras, unit)
			listen(deaths, unit)
		end
		for _, unit in ipairs(CASTERS) do
			listen(casts, unit)
		end
		listen(own, "player")
		listen(global)
	end
	for _, listener in ipairs(listeners) do
		for event in pairs(listener.handlers) do
			if listener.unit then
				listener.frame:RegisterUnitEvent(event, listener.unit)
			else
				listener.frame:RegisterEvent(event)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------

local function button(words, width, x, fn)
	local b = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
	b:SetSize(width, 20)
	b:SetPoint("TOPLEFT", x, -PAD)
	b:SetText(words)
	b:SetScript("OnClick", fn)
	return b
end

local function label(x, y)
	local text = window:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	text:SetPoint("TOPLEFT", x, y)
	return text
end

-- The icons are the game's and locked in a fight, and the window with them.
local function buildRow(i, row)
	local y = -PAD - 48 - (i - 1) * ROW
	label(PAD, y - 6):SetText(row[1])
	local container = CreateFrame("AuraContainer", nil, window, "CustomAuraContainerTemplate")
	container:SetFlowLayoutAnchorPoint("TOPLEFT")
	container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
	container:SetPoint("TOPLEFT", window, "TOPLEFT", 160, y)
	container:AddAuraGroup("row", row[2], {
		maxFrameCount = 10,
		candidateFilters = row[3],
		layout = { elementWidth = ICON, elementHeight = ICON, elementSpacing = 4, lineSpacing = 4 },
		initializeFrame = function(b)
			b:SetSize(ICON, ICON)
			local icon = b:CreateTexture(nil, "ARTWORK")
			icon:SetAllPoints(b)
			b:SetIcon(icon)
		end,
	})
	container:SetUnit(UNITS[shown])
	container:SetEnabled(true)
	containers[i] = container
end

local function build()
	window = CreateFrame("Frame", "TonalUIFramesProbe", UIParent)
	window:SetSize(WIDTH, PAD * 3 + 48 + #ROWS * ROW + LOG)
	window:SetPoint("TOPLEFT", 20, -60)
	window:SetFrameStrata("MEDIUM")
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function()
		if not InCombatLockdown() then
			window:StartMoving()
		end
	end)
	window:SetScript("OnDragStop", function()
		if not InCombatLockdown() then
			window:StopMovingOrSizing()
		end
	end)
	local back = window:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0.05, 0.05, 0.06, 0.92)

	local whose
	whose = button("Icons: player", 130, PAD, function()
		if InCombatLockdown() then
			return
		end
		shown = shown % #UNITS + 1
		whose:SetText("Icons: " .. UNITS[shown])
		for _, container in pairs(containers) do
			container:SetUnit(UNITS[shown])
		end
	end)
	button("Select text", 90, PAD + 134, function()
		show()
		box:SetFocus()
		box:HighlightText()
	end)
	button("Start over", 90, PAD + 228, function()
		for question in ipairs(QUESTIONS) do
			wipe(notes[question])
		end
		lookAtSecrecy()
		show()
	end)
	button("x", 24, WIDTH - PAD - 24, function() T.ToggleFramesProbe() end)
	live = label(PAD, -PAD - 28)
	live:SetText("Last interrupt: none yet")
	for i, row in ipairs(ROWS) do
		T.SafeCall(buildRow, i, row)
	end

	local scroll = CreateFrame("ScrollFrame", "TonalUIFramesProbeLog", window, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("BOTTOMLEFT", PAD, PAD)
	scroll:SetPoint("BOTTOMRIGHT", -PAD - 22, PAD)
	scroll:SetHeight(LOG)
	box = CreateFrame("EditBox", nil, scroll)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetFontObject(ChatFontSmall)
	box:SetWidth(WIDTH - PAD * 2 - 22)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	scroll:SetScrollChild(box)
end

local function turnOn()
	on = true
	notes = T.Settings.Place("framesProbe")
	for question in ipairs(QUESTIONS) do
		notes[question] = notes[question] or {}
	end
	if not window then
		build()
	end
	listenToAll()
	window:Show()
	T.SafeCall(lookAtSecrecy)
	for _, unit in ipairs(OURS) do
		if UnitExists(unit) then
			auras.UNIT_AURA(unit)
		end
	end
	show()
end

local function turnOff()
	on = false
	for _, listener in ipairs(listeners) do
		listener.frame:UnregisterAllEvents()
	end
	window:Hide()
end

function T.ToggleFramesProbe()
	if InCombatLockdown() then
		print("TonalUI: this page opens and closes out of combat.")
		return
	end
	T.Settings.Set("dev.frames", not on)
	if on then turnOff() else turnOn() end
end

-- Left on, it is there again after a reload.
T.Listen("Ready", function()
	if T.Settings.Get("dev.frames") then
		HUD.WhenSafe(turnOn)
	end
end)
