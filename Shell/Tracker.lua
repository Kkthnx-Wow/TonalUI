--[[-----------------------------------------------------------------------------
	The look of the game's quest tracker. The game fills it and lays it out, and its buttons
	for quest items only work while none of our code has a hand in that. So nothing is written
	into its frames, its functions are never called, and only pictures, fonts and colors change.
	Scenarios and the game's own widgets keep their look.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Shell, Bars, Controls, Media, Theme, dp = T.HUD, T.Shell, T.Bars, T.Controls, T.Media, T.Theme, T.dp
local ipairs, pairs, min, max, floor, hooksecurefunc, After = ipairs, pairs, math.min, math.max, math.floor, hooksecurefunc, C_Timer.After

-- In dp. How far the card reaches past the tracker at the right, and above it.
local Tracker = { PAD = 8, TOP = 6 }
Shell.Tracker = Tracker
-- PILL: half the height of a heading.
local RADIUS, BADGE, GLYPH, PILL = 16, 22, 18, 13
-- In the units of the tracker: the room for the round buttons at the left, and how far the
-- game's own background reaches past the tracker at the right.
-- NUDGE brings the arrow of the whole list in line with those of the sections.
-- A heading starts BEFORE the game's, where the round buttons do. INWARDS moves the arrow from the
-- game's place into the round end.
local LEFT, THEIRS, NUDGE, BEFORE, INWARDS = 20, 5, 3, 12, 6
-- The rows are the game's and do not grow with our sizes. A heading or a round button that is higher
-- than this, in units of the tracker, lies on its neighbor.
local PILL_MOST, BADGE_MOST = 29, 25

local MODULES = {
	"CampaignQuestObjectiveTracker",
	"QuestObjectiveTracker",
	"AdventureObjectiveTracker",
	"AchievementObjectiveTracker",
	"MonthlyActivitiesObjectiveTracker",
	"InitiativeTasksObjectiveTracker",
	"ProfessionsRecipeTracker",
	"BonusObjectiveTracker",
	"WorldQuestObjectiveTracker",
}

-- The sizes a player can choose from, each a font of the game.
local SMALLEST, LARGEST = 12, 22

local function clear(texture)
	if texture then
		texture:SetTexture(nil)
	end
end

-- ---------------------------------------------------------------------------
-- Headings
-- ---------------------------------------------------------------------------

-- Our arrow on the game's button. folded() tells its state.
local folds = {}
-- Our frames on the headings. The game gives a section its scale only when you enter the world.
local faces = {}

local function dressFold(button, folded, nudge)
	button:GetNormalTexture():SetAlpha(0)
	button:GetPushedTexture():SetAlpha(0)
	clear(button:GetHighlightTexture())
	local face = HUD.Layer(button)
	face:SetAllPoints(button)
	face.glyph = Controls.Glyph(face, "keyboard_arrow_up", GLYPH, "onNightVariant")
	-- The whole round end takes the click.
	button:SetHitRectInsets(-INWARDS - 4, -2, -5, -5)
	face.fit = function(self)
		self.glyph:SetPoint("CENTER", (nudge - INWARDS) * Bars.Scaled(button), 0)
	end
	faces[#faces + 1] = face
	face:fit()
	button:HookScript("OnEnter", function()
		Controls.Paint(face.glyph, "onNight")
	end)
	button:HookScript("OnLeave", function()
		Controls.Paint(face.glyph, "onNightVariant")
	end)
	folds[#folds + 1] = function()
		Controls.SetIcon(face.glyph, folded() and "keyboard_arrow_down" or "keyboard_arrow_up")
	end
end

local function paintHeading(text)
	text:SetTextColor(Theme.Color("nightPrimary"))
end

local function paintFirst(text)
	text:SetTextColor(Theme.Color("onNight"))
end

-- Half the height of a shape with round ends: n in dp, but the whole no higher than most.
local function fitEnds(shape, n, most, frame)
	-- A bit more, or 15 as a sum of fractions becomes 14.
	local half = min(dp(n), floor(most * Bars.Scaled(frame) / 2 + 0.01))
	local _, factor = T.Size.Screen()
	shape.radius = half / factor
	Media.Round(shape, half)
	return half
end

-- Each heading is a pill, in color for the whole list.
local function dressHeader(header, folded, whole)
	clear(header.Background)
	clear(header.Shine)
	clear(header.Glow)
	Theme.Bind(header.Text, whole and paintFirst or paintHeading)
	dressFold(header.MinimizeButton, folded, whole and NUDGE or 0)
	local pill = HUD.Layer(header)
	local shape = Controls.Shape(pill, whole and "nightContainer" or "nightRaised", PILL)
	pill.fit = function(self)
		self:SetFrameLevel(max(0, header:GetFrameLevel() - 1))
		self:SetPoint("LEFT", -BEFORE * Bars.Scaled(header), 0)
		self:SetPoint("RIGHT")
		self:SetHeight(2 * fitEnds(shape, PILL, PILL_MOST, header))
	end
	faces[#faces + 1] = pill
	pill:fit()
end

-- ---------------------------------------------------------------------------
-- Quests
-- ---------------------------------------------------------------------------

-- The round button beside a quest.
local badges = {}

local function drawBadge(button)
	local badge = badges[button]
	-- The game shows these again with every change.
	button.NormalTexture:SetAlpha(0)
	button.PushedTexture:SetAlpha(0)
	button.HighlightTexture:SetAlpha(0)
	button.Glow:SetAlpha(0)
	Controls.Paint(badge.shape, button:IsSelected() and "nightPrimary" or "nightContainer")
end

local function dressBadge(button)
	local badge = HUD.Layer(button)
	badge:SetFrameLevel(button:GetFrameLevel())
	badge:SetPoint("CENTER")
	badge.shape = Controls.Shape(badge, "nightContainer", BADGE / 2)
	badge.fit = function(self)
		local across = 2 * fitEnds(self.shape, BADGE / 2, BADGE_MOST, button)
		self:SetSize(across, across)
	end
	badge:fit()
	badges[button] = badge
	drawBadge(button)
	hooksecurefunc(button, "UpdateButtonStyle", drawBadge)
	hooksecurefunc(button, "UpdateButtonAlpha", drawBadge)
end

local items = {}
local function dressItem(button)
	items[button] = true
	button.NormalTexture:SetAlpha(0)
	-- Pictures of items have a frame of their own at the edge.
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.icon, button)
	Bars.Hover(button)
end

-- Only the game's plain colors give way. Those for the difficulty of a quest stay.
local function paintBlock(block)
	local title = block.HeaderText
	if title then
		if title.colorStyle == OBJECTIVE_TRACKER_COLOR.Header then
			title:SetTextColor(Theme.Color("onNight"))
		elseif title.colorStyle == OBJECTIVE_TRACKER_COLOR.HeaderHighlight then
			title:SetTextColor(Theme.Color("nightPrimary"))
		end
	end
end

-- With a controller nothing new may be made on these in a fight, see Bars/PadParts.lua. Block or bar ->
-- what dresses it when that ends.
local late = {}

local function catchUp()
	local list = late
	late = {}
	for part, fn in pairs(list) do
		T.SafeCall(fn, part)
	end
end

local function isLate(part, fn)
	if T.Pad.MayMake() then
		return false
	end
	late[part] = fn
	T.Pad.WhenMayMake(catchUp)
	return true
end

local function dressButtons(block)
	local badge, item = block.poiButton, block.ItemButton
	badge, item = badge and not badges[badge] and badge, item and not items[item] and item
	if not (badge or item) or isLate(block, dressButtons) then
		return
	end
	if badge then
		dressBadge(badge)
	end
	if item then
		dressItem(item)
	end
end

local blocks = {}
local function onBlock(_, block)
	if not blocks[block] then
		blocks[block] = true
		if block.UpdateHighlight then
			hooksecurefunc(block, "UpdateHighlight", paintBlock)
		end
	end
	paintBlock(block)
	dressButtons(block)
end

-- ---------------------------------------------------------------------------
-- Progress
-- ---------------------------------------------------------------------------

local ART = { "BorderLeft", "BorderRight", "BorderMid", "BarFrame", "BarFrame2", "BarFrame3", "IconBG", "BarBG", "BarGlow", "Sheen" }

local bars = {}
local function dressBar(holder)
	local bar = holder.Bar
	if not bar or bars[bar] or isLate(holder, dressBar) then
		return
	end
	bars[bar] = true
	for _, key in ipairs(ART) do
		clear(bar[key])
	end
	-- The dark ground has no name. The fill still measures, unseen, and ours hangs on its edge.
	local fill = bar:GetStatusBarTexture()
	for _, region in ipairs({ bar:GetRegions() }) do
		if region ~= fill and region ~= bar.Icon and region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
			region:SetTexture(nil)
		end
	end
	fill:SetAlpha(0)
	local ground = HUD.Layer(bar)
	ground:SetAllPoints(bar)
	ground:SetFrameLevel(max(0, bar:GetFrameLevel() - 1))
	Controls.Shape(ground, "nightContainer", 4)
	local done = Controls.Shape(ground, "nightPrimary", 4, "BORDER")
	done:SetAlpha(0.6)
	done:ClearAllPoints()
	done:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	done:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
end

local function onProgress(module, key)
	dressBar(module.usedProgressBars[key])
end

local function onTimer(module, key)
	dressBar(module.usedTimerBars[key])
end

-- ---------------------------------------------------------------------------
-- The card
-- ---------------------------------------------------------------------------

local card

-- The card reaches down to the last quest, or only around the heading when all are folded.
local function place()
	local tracker = _G.ObjectiveTrackerFrame
	local scale = Bars.Scaled(tracker)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", tracker.Header, "TOPLEFT", -LEFT * scale, dp(Tracker.TOP))
	if tracker:IsCollapsed() then
		card:SetPoint("BOTTOMRIGHT", tracker.Header, "BOTTOMRIGHT", dp(Tracker.PAD), -dp(Tracker.TOP))
	else
		card:SetPoint("BOTTOMRIGHT", tracker.NineSlice, "BOTTOMRIGHT", dp(Tracker.PAD) - THEIRS * scale, 0)
	end
end

-- Without sections of the game nothing lies on it, see Shell/Quests.lua.
function Tracker.ShowCard(on)
	if card then
		card:SetShown(on)
	end
end

local waiting = false
local function later()
	if not waiting then
		waiting = true
		After(0, function()
			waiting = false
			for _, fold in ipairs(folds) do
				fold()
			end
			for _, face in ipairs(faces) do
				face:fit()
			end
			if card then
				place()
			end
		end)
	end
end

local function addCard(tracker)
	card = HUD.Layer(tracker)
	card:SetFrameLevel(max(0, tracker:GetFrameLevel() - 1))
	HUD.Backdrop(card, RADIUS, 2, "night")
	-- What the game lets the player set as a background.
	HUD.Strip(tracker.NineSlice)
	card.fit = place
	place()
end

-- ---------------------------------------------------------------------------

local function setFonts()
	for size = SMALLEST, LARGEST do
		local font = _G["ObjectiveTrackerFont" .. size]
		if font then
			local _, high, flags = font:GetFont()
			Media.Font(font, Media.Regular, high or size, flags or "")
		end
	end
end

-- The box with the time left for quests, above everything else. The game keeps its lines in a pool and changes its
-- height with their number.
local TIMER, TIMER_WORDS = 12, 12
local times = {}

local function dressTimes(timer)
	for _, row in ipairs(timer.activeElements) do
		if not times[row] then
			times[row] = true
			T.Look.Words(row.Name, "onNight", true)
		end
	end
end

local function dressTimer(timer)
	HUD.Strip(timer.Border)
	HUD.Strip(timer.Header)
	local ground = HUD.Layer(timer.Border)
	ground:SetAllPoints(timer)
	ground:SetFrameLevel(max(0, timer:GetFrameLevel() - 1))
	HUD.Backdrop(ground, TIMER, 2, "night")
	local title = timer.Header.Text
	title:ClearAllPoints()
	title:SetPoint("TOP", timer, "TOP", 0, -10)
	T.Look.Words(title, "nightPrimary", true, TIMER_WORDS)
	timer:HookScript("OnShow", dressTimes)
	timer:HookScript("OnSizeChanged", dressTimes)
	dressTimes(timer)
end

local function start()
	local tracker = _G.ObjectiveTrackerFrame
	if _G.QuestTimerFrame then
		T.SafeCall(dressTimer, _G.QuestTimerFrame)
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_QuestTimer", function()
			T.SafeCall(dressTimer, _G.QuestTimerFrame)
		end)
	end
	setFonts()
	if T.Settings.Get("tracker.card") then
		addCard(tracker)
	end
	dressHeader(tracker.Header, function()
		return tracker:IsCollapsed()
	end, true)
	tracker.Header.MinimizeButton:HookScript("OnClick", later)
	tracker:HookScript("OnShow", later)
	for _, name in ipairs(MODULES) do
		local module = _G[name]
		if module then
			dressHeader(module.Header, function()
				return module:IsCollapsed()
			end)
			module.Header.MinimizeButton:HookScript("OnClick", later)
			module:HookScript("OnShow", later)
			module:HookScript("OnHide", later)
			-- The game also opens a section itself, for a new quest.
			hooksecurefunc(module, "SetCollapsed", later)
			hooksecurefunc(module, "SetContainer", later)
			hooksecurefunc(module, "LayoutBlock", onBlock)
			hooksecurefunc(module, "GetProgressBar", onProgress)
			hooksecurefunc(module, "GetTimerBar", onTimer)
		end
	end
	later()
end

HUD.Part(function()
	if not T.Settings.Get("tracker.on") then
		return
	end
	if _G.ObjectiveTrackerFrame then
		start()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_ObjectiveTracker", start)
	end
end)
