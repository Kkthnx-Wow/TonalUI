--[[-----------------------------------------------------------------------------
	Experience, reputation and honor on one card under bar 1. It shows the same things in the
	same order of importance as the game's own bars, which are put away.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Theme, Media, Size, Values, dp = T.L, T.HUD, T.Shell, T.Theme, T.Media, T.Size, T.Values, T.dp
local ipairs, max, min, floor, insert = ipairs, math.max, math.min, math.floor, table.insert
local UnitXP, UnitXPMax, UnitLevel, GetXPExhaustion = UnitXP, UnitXPMax, UnitLevel, GetXPExhaustion
local issecretvalue = issecretvalue

-- In dp: the bars, the room around and between them, how far the card stays above the edge,
-- and its width once it was moved away from bar 1.
local THICK, PAD, LOW, WIDE = 8, 4, 4, 484
local MOST = 2

local Experience = {}
Shell.Experience = Experience

local card
-- What there is to show, and how many rows the card has room for. The second only changes out
-- of combat, because the action bars stand on the card.
local rows, shown = {}, 0

-- ---------------------------------------------------------------------------
-- What there is to show
-- ---------------------------------------------------------------------------

local function experience()
	if GameRulesUtil.CanShowExperienceBar() then
		return {
			name = L["Experience"],
			standing = L["Level %s"]:format(UnitLevel("player")),
			value = UnitXP("player"),
			most = UnitXPMax("player"),
			rested = GetXPExhaustion() or 0,
			role = "primary",
		}
	end
end

-- By standing, from hated to exalted.
local STANDING = { "#E03C31", "#E03C31", "#FF8040", "#E0C020" }
local GOOD, RENOWN = "#33B24A", "#3A9DF0"

local function reputation()
	local data = C_Reputation.GetWatchedFactionData()
	if not data or not data.name or data.name == "" or data.factionID == 0 then
		return
	end
	local id, low, high, now = data.factionID, data.currentReactionThreshold, data.nextReactionThreshold, data.currentStanding
	local row = { name = data.name, color = STANDING[data.reaction] or GOOD, faction = true }
	local friend = C_GossipInfo.GetFriendshipReputation(id)
	if C_Reputation.IsFactionParagonForCurrentPlayer(id) then
		local value, every = C_Reputation.GetFactionParagonInfo(id)
		low, high, now = 0, every, value % every
	elseif C_Reputation.IsMajorFaction(id) then
		local major = C_MajorFactions.GetMajorFactionData(id)
		if major then
			low, high, now = 0, major.renownLevelThreshold, major.renownReputationEarned
			row.standing, row.color = L["Renown %s"]:format(major.renownLevel), RENOWN
		end
	elseif friend and friend.friendshipFactionID and friend.friendshipFactionID > 0 then
		low, high, now = friend.reactionThreshold, friend.nextThreshold or friend.standing, friend.standing
		row.standing = friend.reaction
	end
	if not row.standing then
		local sex = UnitSex("player")
		row.standing = GetText("FACTION_STANDING_LABEL" .. data.reaction, not issecretvalue(sex) and sex or nil)
	end
	row.value, row.most = now - low, high - low
	return row
end

local function honor()
	if IsWatchingHonorAsXP() or C_PvP.IsActiveBattlefield() or IsInActiveWorldPVP() then
		-- The game may hide the level.
		local level = UnitHonorLevel("player")
		return {
			name = L["Honor"],
			standing = issecretvalue(level) and L["Honor"] or L["Level %s"]:format(level),
			value = UnitHonor("player"),
			most = UnitHonorMax("player"),
			role = "tertiary",
		}
	end
end

-- From the least important to the most. The last ones win, the first stands on top.
local READERS = { experience, reputation, honor }

local function read()
	local found = {}
	for i = #READERS, 1, -1 do
		local row = #found < MOST and READERS[i]()
		if row then
			-- Nothing left to reach, as at the highest standing.
			if row.most <= 0 then
				row.value, row.most, row.done = 1, 1, true
			end
			insert(found, 1, row)
		end
	end
	rows = found
end

-- ---------------------------------------------------------------------------
-- The card
-- ---------------------------------------------------------------------------

local function height(count)
	return 2 * dp(PAD) + count * 2 * dp(THICK / 2) + (count - 1) * dp(PAD)
end

local function measure()
	local width = T.Settings.Position("experience") and T.dpEven(WIDE) or T.Bars.Width()
	return width, height(max(1, shown))
end

local function percent(row)
	return floor(row.value / row.most * 100) .. "%"
end

local function fill(line, row, glide)
	local bar, rest = line.bar, line.bar.HealingAll
	bar:SetGlide(glide and line.name == row.name)
	line.name = row.name
	bar:SetEmpty(row.value <= 0)
	bar:SetMinMaxValues(0, row.most)
	bar:SetValue(row.value, bar.smoothing)
	rest:SetMinMaxValues(0, row.most)
	rest:SetValue(min(row.rested or 0, row.most - row.value), bar.smoothing)
	if row.role then
		bar:SetLook(Theme.Color(row.role))
	else
		bar:SetLook(Values.Tone(row.color))
	end
	line.text:SetShown(T.Settings.Get("xp.text"))
	line.text:SetText(row.faction and (row.done and row.name or row.name .. "  " .. percent(row)) or row.standing .. "  " .. percent(row))
end

local function draw(glide)
	for i, line in ipairs(card.lines) do
		local row = i <= shown and rows[i]
		line:SetShown(row and true or false)
		if row then
			fill(line, row, glide)
		end
	end
end

local function inside(self)
	local width = measure()
	local thick = 2 * dp(THICK / 2)
	for i, line in ipairs(self.lines) do
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", self, "TOPLEFT", dp(PAD), -dp(PAD) - (i - 1) * (thick + dp(PAD)))
		line:SetSize(width - 2 * dp(PAD), thick)
		line.bar.HealingAll:SetWidth(width - 2 * dp(PAD))
	end
end

-- Gives the card room for as many rows as there are, and moves the action bars with it.
local function resize()
	if shown ~= #rows then
		shown = #rows
		card:SetShown(shown > 0)
		card.mover.update()
		T.Bars.Rearrange()
	end
	draw()
end

local function update()
	read()
	draw(true)
	if shown ~= #rows then
		HUD.WhenSafe(resize)
	end
end

-- ---------------------------------------------------------------------------
-- The pointer
-- ---------------------------------------------------------------------------

local function number(value)
	return BreakUpLargeNumbers(value)
end

local function tell(tip)
	for i, row in ipairs(rows) do
		if i > 1 then
			tip:AddLine(" ")
		end
		tip:AddDoubleLine(row.name, row.standing, 1, 1, 1, 1, 1, 1)
		if not row.done then
			tip:AddDoubleLine(L["Now"], ("%s / %s (%s)"):format(number(row.value), number(row.most), percent(row)))
			tip:AddDoubleLine(L["Still needed"], number(row.most - row.value))
		end
		if row.rested and row.rested > 0 then
			tip:AddDoubleLine(L["Rested"], ("%s (%d%%)"):format(number(row.rested), floor(row.rested / row.most * 100)))
		end
	end
	tip:AddLine(L["Click for your reputation"], 0.6, 0.6, 0.6)
end

local function onEnter(self)
	Shell.ShowTip(self, tell)
end

-- The game does not let an addon open its windows in a fight.
local function onClick()
	if not InCombatLockdown() then
		ToggleCharacter("ReputationFrame")
	end
end

-- ---------------------------------------------------------------------------

local function styleText(self)
	Media.Text(self, "labelSmall", "OUTLINE")
end

local function paintText(self)
	self:SetTextColor(Theme.Color("onScrim"))
end

local function newLine()
	local line = CreateFrame("Frame", nil, card)
	line.bar = T.Bar.New(line, THICK)
	line.bar:AddHeal()
	line.bar:SetAllPoints(line)
	local above = CreateFrame("Frame", nil, line)
	above:SetAllPoints(line)
	above:SetFrameLevel(line.bar:GetFrameLevel() + 5)
	line.text = above:CreateFontString(nil, "OVERLAY")
	line.text:SetPoint("CENTER")
	Size.Bind(line.text, styleText)
	Theme.Bind(line.text, paintText)
	line:Hide()
	return line
end

-- How far up the card reaches in pixels. 0 when nothing stands on it.
function Experience.Floor()
	if shown == 0 or T.Settings.Position("experience") then
		return 0
	end
	return dp(LOW) + height(shown)
end

local EVENTS = {
	"PLAYER_ENTERING_WORLD",
	"PLAYER_XP_UPDATE",
	-- PLAYER_LEVEL_UP comes before the new level counts.
	"PLAYER_LEVEL_CHANGED",
	"PLAYER_MAX_LEVEL_UPDATE",
	"PLAYER_UPDATE_RESTING",
	"UPDATE_EXHAUSTION",
	"UPDATE_FACTION",
	"MAJOR_FACTION_RENOWN_LEVEL_CHANGED",
	"HONOR_XP_UPDATE",
	"CVAR_UPDATE",
	"ENABLE_XP_GAIN",
	"DISABLE_XP_GAIN",
	"ZONE_CHANGED",
	"ZONE_CHANGED_NEW_AREA",
}

HUD.Part(function()
	if not Shell.IsOn("experience") then
		return
	end
	card = CreateFrame("Button", "TonalUIExperience", HUD.Root)
	HUD.Backdrop(card, 8, 0.2)
	card.lines = { newLine(), newLine() }
	read()
	shown = #rows
	card:SetShown(shown > 0)
	HUD.Movable(card, {
		id = "experience",
		words = L["Experience"],
		point = "BOTTOM",
		x = 0,
		y = LOW,
		upwards = function()
			return LOW
		end,
		measure = measure,
		off = function()
			return shown == 0
		end,
		radius = 8,
		inside = inside,
	})
	draw()
	card:SetScript("OnEnter", onEnter)
	card:SetScript("OnLeave", Shell.HideTip)
	card:SetScript("OnClick", onClick)
	for _, event in ipairs(EVENTS) do
		card:RegisterEvent(event)
	end
	card:SetScript("OnEvent", function(_, event, name)
		if event ~= "CVAR_UPDATE" or name == "showHonorAsExperience" then
			update()
		end
	end)
	T.Listen("HudChanged", draw)
	T.Listen("ThemeChanged", draw)
end)
