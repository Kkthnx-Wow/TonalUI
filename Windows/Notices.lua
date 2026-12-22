--[[-----------------------------------------------------------------------------
	What the game writes over the world for a moment: errors, names of places, raid warnings,
	who you follow and screenshots. And the bars for breath, fatigue and swings, and the card
	with what you are in the queue for. And the bubbles that explain something new in a window.
	And the sign in the middle when you are stunned, silenced or cannot act for another reason.
	Text on the world keeps a dark edge and a shadow, because the ground can have any color.
	A raid warning may be a text that addons must not read, so only its font is touched.
	The figure for broken armor stays the game's: its colors are the warning.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, pairs, select, unpack, abs, hooksecurefunc, CreateFrame = ipairs, pairs, select, unpack, math.abs, hooksecurefunc, CreateFrame
local issecretvalue = issecretvalue

local WHITE = "Interface\\Buttons\\WHITE8X8"
local WORDS, BAR = 11, 4

-- ---------------------------------------------------------------------------
-- Text over the world
-- ---------------------------------------------------------------------------

-- Our font in the size the game chose, for a text or a frame that writes texts.
local function overWorld(text, medium, size)
	Media.Font(text, medium and Media.Medium or Media.Regular, size or Look.SizeOf(text), "OUTLINE")
	text:SetShadowColor(0, 0, 0, 0.8)
	text:SetShadowOffset(1, -1)
end

local function paintWords(text)
	text:SetTextColor(Theme.Color("onNight"))
end

-- The game's color for a place that is neither friendly nor hostile. All others say something.
local PLAIN_R, PLAIN_G, PLAIN_B = 1, 0.9294, 0.7607

local function calmPlaces()
	local place = _G.ZoneTextString
	local r, g, b = place:GetTextColor()
	if abs(r - PLAIN_R) < 0.01 and abs(g - PLAIN_G) < 0.01 and abs(b - PLAIN_B) < 0.01 then
		paintWords(place)
		paintWords(_G.SubZoneTextString)
	end
end

local function dressPlaces()
	for _, name in ipairs({ "ZoneTextString", "SubZoneTextString", "PVPInfoTextString", "PVPArenaTextString" }) do
		overWorld(_G[name], true)
	end
	hooksecurefunc("SetZoneText", calmPlaces)
	calmPlaces()
	overWorld(_G.AutoFollowStatusText, true)
	Theme.Bind(_G.AutoFollowStatusText, paintWords)
end

-- The game grows a warning from this size and lets it shrink back to it.
local WARNING = 20
local warnings = {}

local function dressWarnings(...)
	for i = 1, select("#", ...) do
		local text = select(i, ...)
		if not warnings[text] and text:IsObjectType("FontString") then
			warnings[text] = true
			overWorld(text, true, WARNING)
		end
	end
end

local function dressTexts()
	overWorld(_G.UIErrorsFrame, true)
	local raid = _G.RaidWarningFrame
	hooksecurefunc(raid, "AddMessage", function()
		dressWarnings(raid:GetRegions())
	end)
	dressWarnings(raid:GetRegions())
end

-- Snackbar.kt in Compose Material3 1.3.2: corners of 4, level 3, 16 beside the words.
local function dressStatus()
	local status = _G.ActionStatus
	local spot = CreateFrame("Frame", nil, status)
	spot:SetPoint("TOPLEFT", status.Text, "TOPLEFT", -16, 14)
	spot:SetPoint("BOTTOMRIGHT", status.Text, "BOTTOMRIGHT", 16, -14)
	Look.Card(spot, 4, status)
	Look.Words(status.Text, "onNight", false, 14)
end

-- ---------------------------------------------------------------------------
-- Breath, fatigue and feigning death
-- ---------------------------------------------------------------------------

local bars = {}

local function paintBar(bar)
	bar:SetLook(Theme.Color("nightPrimary"))
end

local function setTime(theirs, value)
	bars[theirs]:SetEmpty(value <= 0)
	bars[theirs]:SetValue(value)
end

local function setTimes(theirs, least, most)
	bars[theirs]:SetMinMaxValues(least, most)
end

-- A timer is 206 by 32, and the game lays them edge to edge. ROOM: above and below a card.
local ROOM, SIDE = 2, 10

local function dressTimer(timer)
	local theirs, words = timer.StatusBar, timer.Text
	Look.Hide(timer)
	theirs:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, timer)
	spot:SetPoint("TOPLEFT", 0, -ROOM)
	spot:SetPoint("BOTTOMRIGHT", 0, ROOM)
	local card = HUD.Layer(timer)
	card:SetAllPoints(spot)
	card:SetFrameLevel(timer:GetFrameLevel())
	HUD.Backdrop(card, 8, 2, "night")

	words:ClearAllPoints()
	words:SetPoint("TOPLEFT", SIDE, -ROOM - 4)
	words:SetPoint("TOPRIGHT", -SIDE, -ROOM - 4)
	words:SetJustifyH("LEFT")
	words:SetWordWrap(false)
	Look.Words(words, "onNight", true, WORDS)

	local place = CreateFrame("Frame", nil, spot)
	place:SetPoint("BOTTOMLEFT", SIDE, 5)
	place:SetPoint("BOTTOMRIGHT", -SIDE, 5)
	place:SetHeight(BAR)
	local layer = HUD.Layer(place)
	layer:SetAllPoints(place)
	local bar = T.Bar.New(layer, BAR)
	bar:SetPoint("LEFT", layer, "LEFT")
	bar:SetPoint("RIGHT", layer, "RIGHT")
	Theme.Bind(bar, paintBar)
	bars[theirs] = bar
	theirs:HookScript("OnMinMaxChanged", setTimes)
	theirs:HookScript("OnValueChanged", setTime)
	setTimes(theirs, theirs:GetMinMaxValues())
	setTime(theirs, theirs:GetValue())
end

local function dressTimers()
	for _, timer in ipairs(_G.MirrorTimerContainer.mirrorTimers) do
		dressTimer(timer)
	end
end

-- ---------------------------------------------------------------------------
-- Swings
-- ---------------------------------------------------------------------------

local function paintFill(fill)
	fill:SetVertexColor(Theme.Color("nightFill"))
end

-- When the target is too far away, the game turns the words red and fades the bar with them. The
-- bar is empty then, so without the fading the words stay readable and nothing is lost.
local function keepReadable(swing)
	swing.StatusBar:SetAlpha(1)
end

-- Edit Mode sets the size. The game sets the opacity of its pictures again, so they are emptied.
local function dressSwing(swing)
	local bar = swing.StatusBar
	swing.Background:SetTexture(nil)
	swing.Border:SetTexture(nil)
	bar.Pip:SetTexture(nil)
	bar.TypeLabelShadow:SetTexture(nil)
	Look.Shape(swing, "night", 4)
	bar:ClearAllPoints()
	bar:SetAllPoints(swing)
	bar:SetStatusBarTexture(WHITE)
	local fill = bar:GetStatusBarTexture()
	local mask = Media.Clip(fill, bar)
	if mask then
		Media.Round(mask, 4)
	end
	Theme.Bind(fill, paintFill)
	Look.Face(bar.TypeLabel, true, WORDS)
	Look.Face(bar.TimeLabel, true, WORDS)
	bar.TypeLabel:SetPoint("LEFT", 8, 0)
	bar.TimeLabel:SetPoint("RIGHT", -8, 0)
	hooksecurefunc(swing, "ApplyRangePresentation", keepReadable)
	keepReadable(swing)
end

local function dressSwings()
	for _, name in ipairs({ "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }) do
		dressSwing(_G[name])
	end
end

-- ---------------------------------------------------------------------------
-- The queue
-- ---------------------------------------------------------------------------

-- Who is still missing is paler, as what cannot be used is in Material.
local MISSING = 0.38
local entries = {}

local function paintLine(line)
	local r, g, b = Theme.Color("nightLine")
	line:SetColorTexture(r, g, b)
end

local function showRole(found, role)
	local icon = found.RoleIcon
	local atlas = icon:GetAtlas()
	-- Ours has no such name, so it stays until the game sets its own again.
	if atlas then
		Media.Role(icon, role, icon:GetWidth() * T.Bars.Scaled(found))
		icon:SetAlpha(atlas:lower():find("disabled", 1, true) and MISSING or 1)
	end
end

local function dressEntry(entry)
	Look.Words(entry.Title, "onNight", true)
	for _, key in ipairs({ "Status", "SubTitle", "TimeInQueue", "AverageWait", "ExtraText" }) do
		Look.Words(entry[key], "onNightVariant")
	end
	for _, key in ipairs({ "TanksFound", "HealersFound", "DamagersFound" }) do
		Look.Words(entry[key].Count, "onNight")
	end
	Theme.Bind(entry.EntrySeparator, paintLine)
end

local function refreshEntries(...)
	for i = 1, select("#", ...) do
		local entry = select(i, ...)
		if entry.EntrySeparator then
			if not entries[entry] then
				entries[entry] = true
				dressEntry(entry)
			end
			T.Roles.Swap(entry.RoleIcon1)
			T.Roles.Swap(entry.RoleIcon2)
			T.Roles.Swap(entry.RoleIcon3)
			showRole(entry.TanksFound, "TANK")
			showRole(entry.HealersFound, "HEALER")
			showRole(entry.DamagersFound, "DAMAGER")
		end
	end
end

local function dressQueue()
	local queue = _G.QueueStatusFrame
	queue.NineSlice:SetAlpha(0)
	Look.Card(queue, 12)
	hooksecurefunc(queue, "Update", function()
		refreshEntries(queue:GetChildren())
	end)
	refreshEntries(queue:GetChildren())
end

-- ---------------------------------------------------------------------------
-- Bubbles that explain a part of a window
-- ---------------------------------------------------------------------------

local TIP_RADIUS, TAIL_WIDE, TAIL_HIGH = 12, 16, 8

-- Where our tail points -> whether it lies on its side, where the game's arrow is from the edge, and
-- which corner of the picture is where: upper left, lower left, upper right, lower right.
local TAILS = {
	Down = { false, 0, 1, 0, 0, 0, 1, 1, 0, 1, 1 },
	Up = { false, 0, -1, 0, 1, 0, 0, 1, 1, 1, 0 },
	Left = { true, 1, 0, 0, 1, 1, 1, 0, 0, 1, 0 },
	Right = { true, -1, 0, 0, 0, 1, 0, 0, 1, 1, 1 },
}

-- Bubble -> its tail. The game uses bubbles again.
local tails = {}

local function turnTail(tip)
	for way, rotation in pairs(_G.HelpTip.ArrowRotation) do
		if rotation == tip.Arrow.rotation then
			local tail, how = tails[tip], TAILS[way]
			tail:SetSize(how[1] and TAIL_HIGH or TAIL_WIDE, how[1] and TAIL_WIDE or TAIL_HIGH)
			tail:SetPoint("CENTER", how[2], how[3])
			tail:SetTexCoord(unpack(how, 4))
		end
	end
end

local function calmTip(tip)
	Look.Calm(tip.Text)
end

local function dressTip(tip)
	Look.Hide(tip)
	-- Its shades bring their own strength.
	tip.BG:SetTexture(nil)
	Look.Hide(tip.Arrow)
	Look.Card(tip, TIP_RADIUS)
	-- On the arrow's frame, so it goes when the game wants no arrow.
	local tail = T.Controls.Line(tip.Arrow, "night")
	tail:SetTexture(Media.Tail)
	HUD.Veil(tail)
	tails[tip] = tail
	turnTail(tip)
	hooksecurefunc(tip, "RotateArrow", turnTail)

	Look.IconButton(tip.CloseButton, "close", 14)
	Look.Button(tip.OkayButton, "nightRaised", "nightPrimary", WORDS)
	-- The bubble is as high as its words, which are now in our font.
	local before = tip.Text:GetHeight()
	Look.Face(tip.Text)
	tip:SetHeight(tip:GetHeight() + tip.Text:GetHeight() - before)
	calmTip(tip)
	hooksecurefunc(tip, "ApplyText", calmTip)
end

local function dressTips()
	for tip in _G.HelpTip.framePool:EnumerateActive() do
		if not tails[tip] then
			dressTip(tip)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Stunned, silenced, feared
-- ---------------------------------------------------------------------------

-- The icon is 48 wide, and icon and words lie even around the middle of the frame.
local HALF, AIR = 24, 12
local held

-- Our card is as wide as the icon and the longer of the two lines.
local function fitHeld(frame)
	local x = select(4, frame.Icon:GetPoint())
	if x and not issecretvalue(x) then
		held:SetWidth(2 * (HALF - x + AIR))
	end
end

local function dressHeld()
	local frame = _G.LossOfControlFrame
	Look.Hide(frame, frame.Icon)
	Look.Picture(frame.Icon, frame)
	frame.Cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.65)
	frame.Cooldown:SetDrawEdge(false)
	held = CreateFrame("Frame", nil, frame)
	held:SetPoint("CENTER")
	held:SetSize(frame:GetWidth(), 48 + 2 * AIR)
	Look.Card(held, 12, frame)
	Look.Words(frame.AbilityName, "nightDanger", true, Look.SizeOf(frame.AbilityName))
	for _, words in ipairs({ frame.TimeLeft.NumberText, frame.TimeLeft.SecondsText }) do
		Look.Words(words, "onNight", false, Look.SizeOf(words))
	end
	hooksecurefunc(frame, "SetUpDisplay", fitHeld)
end

HUD.Part(function()
	if T.Settings.Get("notices.on") then
		T.SafeCall(dressTips)
		hooksecurefunc(_G.HelpTip, "Show", dressTips)
		T.SafeCall(dressPlaces)
		T.SafeCall(dressTexts)
		T.SafeCall(dressStatus)
		T.SafeCall(dressTimers)
		T.SafeCall(dressSwings)
		T.SafeCall(dressQueue)
		T.SafeCall(dressHeld)
	end
end)
