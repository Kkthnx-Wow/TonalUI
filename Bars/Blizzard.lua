--[[-----------------------------------------------------------------------------
	The game's own bars. The ones TonalUI replaces go onto a hidden frame. The others keep
	working and get a place beside ours. The game stacks them on its main bar, also in combat
	when we may not move them, so that bar stands hidden where the stack belongs. One that
	the player moved in Edit Mode stays where it is.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, HUD, dp = T.Bars, T.HUD, T.dp
local ceil, max, min, ipairs, pairs, hooksecurefunc = math.ceil, math.max, math.min, ipairs, pairs, hooksecurefunc
local After = C_Timer.After

local HIDE = {
	"MainActionBar",
	"MultiBarBottomLeft",
	"MultiBarBottomRight",
	"MultiBarLeft",
	"MultiBarRight",
	"MultiBar5",
	"MultiBar6",
	"MultiBar7",
	"OverrideActionBar",
}

-- The game's experience bars. They go too when ours is on, but with the frame they lie in: in
-- Edit Mode they call functions of their parent.
local TRACKING = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }

-- The events that make the game turn the pages of its main bar. On a page change it also
-- switches off the range check of slots that our bars still show.
local PAGING = {
	"ACTIONBAR_PAGE_CHANGED",
	"UPDATE_BONUS_ACTIONBAR",
	"UPDATE_VEHICLE_ACTIONBAR",
	"UPDATE_OVERRIDE_ACTIONBAR",
}

-- What feeds the game's numbered buttons.
local FEEDERS = { "ActionBarButtonEventsFrame", "ActionBarActionEventsFrame", "ActionBarButtonRangeCheckFrame", "ActionBarButtonUsableWatcherFrame" }

local EDGE, GAP = 6, 8

local scaled = Bars.Scaled

-- The height in pixels of one of the game's experience bars, or 0.
local function high(name)
	local frame = _G[name]
	if frame and frame:IsShown() and frame:IsInDefaultPosition() then
		return frame:GetHeight() * scaled(frame)
	end
	return 0
end

-- How far up in pixels the experience bars reach, ours or the game's.
function Bars.Floor()
	if T.Shell.IsOn("experience") then
		return T.Shell.Experience.Floor()
	end
	return ceil(high("MainStatusTrackingBarContainer") + high("SecondaryStatusTrackingBarContainer"))
end

-- How high the menu starts in the corner: above the experience bars if they reach that far.
local function corner()
	if T.Shell.IsOn("experience") then
		return dp(EDGE)
	end
	local bar, menu = _G.MainStatusTrackingBarContainer, _G.MicroMenuContainer
	local free = (HUD.Root:GetWidth() - bar:GetWidth() * scaled(bar)) / 2
	if menu:GetWidth() * scaled(menu) + dp(EDGE) > free then
		return dp(EDGE) + Bars.Floor()
	end
	return dp(EDGE)
end

-- The height of the menu in the corner, with the gap above it. 0 once quick settings has it.
local function menuHeight()
	local menu = _G.MicroMenuContainer
	return not T.Shell.IsOn("status") and menu:IsInDefaultPosition() and menu:GetHeight() * scaled(menu) + dp(GAP) or 0
end

-- How far up in pixels the menu and the bags reach in their corner.
function Bars.Corner()
	local bags = _G.BagsBar
	return corner() + menuHeight() + (bags:IsInDefaultPosition() and Bars.BagsStay() and bags:GetHeight() * scaled(bags) or 0)
end

local function aboveRight()
	local left, bottom, width, height = HUD.Rect((Bars.Highest() or Bars.List[1]).mover)
	return "BOTTOMRIGHT", "BOTTOMLEFT", left + width, bottom + height + dp(GAP)
end

-- Frame -> a function that gives its point, the point of the screen, and the distance in pixels.
local PLACES = {
	MicroMenuContainer = function()
		return "BOTTOMRIGHT", "BOTTOMRIGHT", -dp(EDGE), corner()
	end,
	-- Above the menu. Side by side they could reach our bars.
	BagsBar = function()
		return "BOTTOMRIGHT", "BOTTOMRIGHT", -dp(EDGE), corner() + menuHeight()
	end,
	MainStatusTrackingBarContainer = function()
		return "BOTTOM", "BOTTOM", 0, 0
	end,
	SecondaryStatusTrackingBarContainer = function()
		return "BOTTOM", "BOTTOM", 0, high("MainStatusTrackingBarContainer")
	end,
	MainMenuBarVehicleLeaveButton = aboveRight,
}

-- What stands beside bar 1, in the order the game stacks it. The leave button has a place of
-- its own, but the game leaves room for it.
local STACK = { "StanceBar", "PetActionBar", "PossessActionBar", "MainMenuBarVehicleLeaveButton", "MultiCastActionBarFrame" }

local ours = {}

-- How far up the game starts its stack, in its own units: after the experience bars, and its
-- second bar, which counts as shown for as long as Edit Mode ties it to combat.
local function stackStart()
	local up, second, first = 0, _G.SecondaryStatusTrackingBarContainer, _G.MainStatusTrackingBarContainer
	if second:IsShown() and second:IsInDefaultPosition() then
		up = up + second:GetHeight() + PRIMARY_AND_SECONDARY_STATUS_TRACKING_BAR_SPACER_Y
	end
	if first:IsShown() and first:IsInDefaultPosition() then
		up = up + first:GetHeight() + BOTTOM_ACTION_BARS_SPACER_Y
	end
	local bar = _G.MultiBarBottomLeft
	if bar:IsShown() and bar:IsInDefaultPosition() then
		up = up + bar:GetHeight() + BOTTOM_ACTION_BARS_SPACER_Y
	end
	return up
end

-- Where the chat is, those bars would lie on it. That happens on screens that are not wide.
local function hitsChat(x, bottom, width)
	local chat = _G.TonalUIChat
	if not (chat and chat.mover) then
		return false
	end
	local left, low, wide, high = HUD.Rect(chat.mover)
	return x < left + wide and x + width > left and bottom < low + high
end

-- The same sums as EditModeManagerFrame:UpdateBottomActionBarPositions, so that nothing jumps
-- when the game does them again in combat.
local function placeStack()
	local base, indent, up = _G.MainActionBar, BOTTOM_ACTION_BAR_DEFAULT_OFFSET_X, stackStart()
	local shown, width, height = {}, 0, 0
	for _, name in ipairs(STACK) do
		local frame = _G[name]
		if frame and frame:IsShown() and frame:IsInDefaultPosition() then
			shown[#shown + 1] = frame
			height = height + frame:GetHeight() + BOTTOM_ACTION_BARS_SPACER_Y
			if not ours[frame] then
				width = max(width, frame:GetWidth())
			end
		end
	end
	if width == 0 then
		-- Room for a pet that is called in combat.
		width = _G.PetActionBar:GetWidth()
	end

	local scale, own = scaled(_G.PetActionBar), scaled(base)
	local left, bottom, long = HUD.Rect(Bars.List[1].mover)
	local wide, tall = HUD.Root:GetSize()
	local x = left - dp(GAP) - width * scale
	if x < 0 or hitsChat(x, bottom, width * scale) then
		-- No room on the left.
		x = max(0, min(wide - width * scale, left + long + dp(GAP)))
	end
	bottom = max(0, min(tall - height * scale, bottom))
	base:ClearAllPointsBase()
	base:SetPointBase("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (x - indent * scale) / own, (bottom - up * scale) / own)
	for _, frame in ipairs(shown) do
		if not ours[frame] then
			frame:ClearAllPointsBase()
			frame:SetPointBase("BOTTOMLEFT", base, "BOTTOMLEFT", indent, up)
		end
		up = up + frame:GetHeight() + BOTTOM_ACTION_BARS_SPACER_Y
	end
end

local function place(frame)
	if frame:IsInDefaultPosition() then
		local point, to, x, y = ours[frame]()
		local scale = scaled(frame)
		-- The game's own SetPoint also does the bookkeeping of Edit Mode, so not that one.
		frame:ClearAllPointsBase()
		frame:SetPointBase(point, UIParent, to, x / scale, y / scale)
	end
end

-- Loot rolls, swing timers and the like. The game puts them above its own bars, which is
-- behind ours.
local placing, rearrange
local function raise(frame)
	if placing then
		return
	elseif not HUD.MayMove(frame) then
		return rearrange()
	end
	placing = true
	frame:ClearAllPoints()
	frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, (Bars.Reach() + dp(GAP)) / scaled(frame))
	placing = false
end

local floor, top, wide, deep

local function placeAll()
	local across, down = T.Shell.MapReach()
	if floor ~= Bars.Floor() or top ~= Bars.Top() or wide ~= across or deep ~= down then
		floor, top, wide, deep = Bars.Floor(), Bars.Top(), across, down
		-- Our bars, the castbar above them, and the upright ones beside the map.
		for _, mover in ipairs(HUD.Movers) do
			if mover.upwards or mover.lift then
				mover.update()
			end
		end
	end
	-- While they count as shown, the game gives them room and puts the main bar back.
	for _, name in ipairs(HIDE) do
		local frame = _G[name]
		if frame and frame.HideBase then
			frame:HideBase()
		end
	end
	placeStack()
	for frame in pairs(ours) do
		place(frame)
	end
	raise(_G.BottomManagedFrameContainer)
	T.Shell.PlaceEdges()
	Bars.PlaceLoose()
	Bars.FitExtra()
end

function rearrange()
	HUD.WhenSafe(placeAll)
end
Bars.Rearrange = rearrange

-- Once the game is done with all it has to move.
local pending
local function later()
	if not pending then
		pending = true
		After(0, function()
			pending = false
			rearrange()
		end)
	end
end

-- The same while something is dragged, but not on every frame.
local waiting
local function soon()
	if not waiting then
		waiting = true
		After(0.1, function()
			waiting = false
			rearrange()
		end)
	end
end

-- After a loading screen on a vehicle with bars of its own the game thinks those bars show.
-- Only these events tell it when they end.
local function watchVehicle()
	After(0, function()
		if ActionBarController_GetCurrentActionBarState() == LE_ACTIONBAR_STATE_OVERRIDE then
			_G.ActionBarController:RegisterEvent("UPDATE_VEHICLE_ACTIONBAR")
			_G.ActionBarController:RegisterEvent("UPDATE_OVERRIDE_ACTIONBAR")
		end
	end)
end

-- In Edit Mode the player does the moving.
local function onMoved(frame)
	if EditModeManagerFrame:IsEditModeActive() then
		return
	end
	if ours[frame] and HUD.MayMove(frame) then
		place(frame)
	end
	later()
end

-- Before our buttons are made: the game's buttons switch off the range check of their slots
-- when they disappear, and ours switch it on.
function Bars.HideGame()
	local hidden = CreateFrame("Frame", nil, UIParent)
	hidden:Hide()

	if T.Shell.IsOn("experience") then
		for _, name in ipairs(TRACKING) do
			PLACES[name] = nil
			if _G[name] then
				_G[name]:UnregisterAllEvents()
			end
		end
		_G.StatusTrackingBarManager:UnregisterAllEvents()
		_G.StatusTrackingBarManager:SetParent(hidden)
	end
	if T.Shell.IsOn("status") then
		PLACES.MicroMenuContainer = nil
	end

	local leave = _G.MainMenuBarVehicleLeaveButton
	if leave then
		leave:SetParent(UIParent)
	end
	for _, name in ipairs(HIDE) do
		local frame = _G[name]
		if frame then
			frame:SetParent(hidden)
			-- They would show again when combat starts or a spell is dragged, and push the stack.
			if name ~= "OverrideActionBar" then
				frame:UnregisterAllEvents()
			end
		end
	end

	for _, event in ipairs(PAGING) do
		_G.ActionBarController:UnregisterEvent(event)
	end
	-- A shaman's totem buttons live on the same feed.
	local _, class = UnitClass("player")
	if class ~= "SHAMAN" then
		for _, name in ipairs(FEEDERS) do
			_G[name]:UnregisterAllEvents()
		end
	end
end

function Bars.PlaceGame()
	_G.MainActionBar:SetClampedToScreen(false)
	for name, where in pairs(PLACES) do
		local frame = _G[name]
		if frame and frame.SetPointBase then
			ours[frame] = where
			hooksecurefunc(frame, "SetPoint", onMoved)
		end
	end
	hooksecurefunc(_G.MainActionBar, "SetPoint", onMoved)
	for _, name in ipairs(STACK) do
		if _G[name] and not ours[_G[name]] then
			hooksecurefunc(_G[name], "SetPoint", onMoved)
		end
	end
	if not T.Shell.IsOn("experience") then
		for _, name in ipairs(TRACKING) do
			_G[name]:HookScript("OnShow", later)
			_G[name]:HookScript("OnHide", later)
		end
	end
	hooksecurefunc(_G.BottomManagedFrameContainer, "SetPoint", raise)
	Bars.LoosenGame()
	-- Edit Mode shows every bar, and leaves them where the game wants them.
	EventRegistry:RegisterCallback("EditMode.Enter", later, ours)
	EventRegistry:RegisterCallback("EditMode.Exit", later, ours)

	placeAll()
	-- The card of the chat is made after this, and the bars of pet and stance keep clear of it.
	later()
	T.Listen("SizeChanged", rearrange)
	T.Listen("HudChanged", rearrange)
	T.Listen("PlacesChanged", soon)
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	-- A new stance makes its bar longer.
	watcher:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
	watcher:SetScript("OnEvent", function(_, event)
		if event == "UPDATE_SHAPESHIFT_FORMS" then
			later()
		else
			watchVehicle()
		end
	end)
end
