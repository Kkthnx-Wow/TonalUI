--[[-----------------------------------------------------------------------------
	What the game keeps at the upper and the right edge, next to our status bar, minimap and
	upright action bars: buffs, the quest tracker, scores of a battleground. What the player
	moved in Edit Mode stays where it is.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Shell, Bars, dp = T.HUD, T.Shell, T.Bars, T.dp
local min, ipairs, pairs, hooksecurefunc = math.min, ipairs, pairs, hooksecurefunc

-- ---------------------------------------------------------------------------
-- The upper edge
-- ---------------------------------------------------------------------------

-- Frame -> where the game last wanted it: point, frame, point of that frame, x, y.
local wanted = {}

-- What the game leaves above its buffs (EditModePresetLayouts.lua:448).
local THEIRS = 10

-- With a controller the game keeps the room of a button at the right end of its buffs that it never
-- shows then (BuffFrame.lua:626-633, 709). In its units.
local function unused(frame)
	local button, box = frame.CollapseAndExpandButton, frame.AuraContainer
	if not button or box.isHorizontal == false or box.addIconsToRight then
		return 0
	end
	return button:GetWidth() * button:GetScale()
end

local placing
local function lower(frame)
	local at = wanted[frame]
	if frame.IsInDefaultPosition and not frame:IsInDefaultPosition() then
		return
	end
	local scale = Bars.Scaled(frame)
	local x, y = at[4], at[5] - Shell.Top() / scale
	if at[1] == "TOPRIGHT" then
		local across = Shell.MapReach()
		local beside = -(across + dp(Shell.MARGIN)) / scale
		if T.Pad.On() and frame.AuraContainer then
			-- Icons right beside the map, and level with its upper edge.
			y = y + THEIRS - dp(Shell.MARGIN) / scale
			if across > 0 then
				x = beside + unused(frame)
			end
		else
			x = min(x, beside)
		end
	end
	placing = true
	-- Frames of Edit Mode have other functions under these names, which do its bookkeeping.
	local clear, set = frame.ClearAllPointsBase or frame.ClearAllPoints, frame.SetPointBase or frame.SetPoint
	clear(frame)
	set(frame, at[1], at[2], at[3], x, y)
	placing = false
end

local function onMoved(frame, point, to, toPoint, x, y)
	if placing or not y or to ~= UIParent and to ~= "UIParent" then
		return
	end
	wanted[frame] = { point, to, toPoint, x, y }
	if EditModeManagerFrame:IsEditModeActive() then
		return
	elseif HUD.MayMove(frame) then
		lower(frame)
	else
		HUD.WhenSafe(Shell.PlaceEdges)
	end
end

local function follow(name)
	local frame = _G[name]
	if frame then
		local point, to, toPoint, x, y = frame:GetPoint(1)
		-- Without a frame the game means the parent.
		wanted[frame] = { point, to or UIParent, toPoint, x, y }
		hooksecurefunc(frame, "SetPoint", onMoved)
	end
end

-- Notes from support, game masters and surveys. The game puts them in a row at the top right
-- (StatusTrayManager.lua:3), on our status bar and buffs. Here the row begins at the upper left corner.
local NOTES = { "GMChatStatusFrame", "TicketStatusFrame", "BehavioralMessagingTray", "WowSurveyStatusFrame" }

local function placeNotes()
	local before
	for _, name in ipairs(NOTES) do
		local note = _G[name]
		if note and note:IsShown() then
			note:ClearAllPoints()
			if before then
				note:SetPoint("TOPLEFT", before, "TOPRIGHT")
			else
				local scale = Bars.Scaled(note)
				note:SetPoint("TOPLEFT", UIParent, "TOPLEFT", dp(Shell.MARGIN) / scale, -(Shell.Top() + dp(Shell.MARGIN)) / scale)
			end
			before = note
		end
	end
end

-- ---------------------------------------------------------------------------
-- The right edge
-- ---------------------------------------------------------------------------

local shifting
local function shift(frame)
	if shifting then
		return
	elseif not HUD.MayMove(frame) then
		return HUD.WhenSafe(Shell.PlaceEdges)
	end
	local scale = Bars.Scaled(frame)
	local y = RIGHT_CONTAINER_OFFSET_Y - Shell.Top() / scale
	if Shell.IsOn("map") then
		local _, down = Shell.MapReach()
		y = -((down > 0 and down or Shell.Top()) + dp(Shell.MARGIN)) / scale
	end
	if Shell.IsOn("tracker") then
		y = y - dp(Shell.Tracker.TOP) / scale
	end
	shifting = true
	frame:ClearAllPoints()
	-- The game leaves 5, as here when there is no bar. The card of the quest tracker is wider
	-- than what is on it.
	local edge = Shell.IsOn("tracker") and (dp(Shell.MARGIN) + dp(Shell.Tracker.PAD)) / scale or 5
	frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -edge - Bars.Side() / scale, y)
	shifting = false
end

-- ---------------------------------------------------------------------------

local ready = false

-- Not in combat.
function Shell.PlaceEdges()
	if not ready then
		return
	end
	shift(_G.RightManagedFrameContainer)
	if not EditModeManagerFrame:IsEditModeActive() then
		for frame in pairs(wanted) do
			lower(frame)
		end
	end
end

local function place()
	HUD.WhenSafe(Shell.PlaceEdges)
end

HUD.Part(function()
	local top = Shell.IsOn("status") or Shell.IsOn("map")
	if not top and not Bars.List[1] then
		return
	end
	if top then
		hooksecurefunc(StatusTrayManager, "UpdateLayout", placeNotes)
		placeNotes()
		T.Listen("SizeChanged", placeNotes)
		T.Listen("HudChanged", placeNotes)
		if not Shell.IsOn("buffs") then
			follow("BuffFrame")
			follow("DebuffFrame")
			if T.Pad.On() then
				-- Another layout sets the place first and the size and direction of the icons after it.
				hooksecurefunc(_G.BuffFrame, "UpdateSystem", function()
					HUD.WhenSafe(Shell.PlaceEdges)
				end)
			end
		end
		follow("ExternalDefensivesFrame")
		follow("UIWidgetTopCenterContainerFrame")
		if not Shell.IsOn("map") then
			follow("MinimapCluster")
		end
	end
	hooksecurefunc(_G.RightManagedFrameContainer, "SetPoint", shift)
	ready = true
	Shell.PlaceEdges()
	T.Listen("SizeChanged", place)
	T.Listen("HudChanged", place)
	T.Listen("PlacesChanged", place)
	EventRegistry:RegisterCallback("EditMode.Exit", place, wanted)
end)
