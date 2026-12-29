--[[-----------------------------------------------------------------------------
	Our own windows with a controller. The game moves its pointer over the buttons of whatever
	window it is given, presses them with A and closes with B. Here our windows are given to it
	and taken back, and it learns what our controls do with the d-pad.

	During a fight the game takes no window from an addon and gives none back. So all of them are
	taken back just before one begins. They stay open for the mouse, and opening one again after
	the fight brings the controller back to it.
-----------------------------------------------------------------------------]]

local _, T = ...

local Steer = {}
T.Steer = Steer

local ipairs, pairs, remove, issecretvalue = ipairs, pairs, table.remove, issecretvalue
local CreateFrame = CreateFrame

-- Baseline Material has no ring for the focus in Compose. This one is ours, in the color and width of
-- the ring in Material's web components (color secondary, 3), beside the game's pointer. UNCONFIRMED:
-- not read in the pinned source.
local RING = 3
-- How far out the ring lies around what is filled with a color, so that a gap of 2 stays between them.
-- Rows keep it inside: their list would cut it off. UNCONFIRMED as well.
local OUT = RING + 2

-- The windows the game has now, in the order in which it got them.
local held = {}
-- All windows of ours that a controller can use.
local windows = {}
-- All menus and questions of ours.
local popups = {}
-- From just before a fight with a controller to its end.
local fighting = false
-- What the game must still be told about our controls. It listens only outside of a fight.
local marks = {}

function Steer.On()
	return InputUtil ~= nil and InputUtil.IsGamepadUIEnabled() and true or false
end

-- Outside of a fight, and the game takes calls to its navigation (SecureHelper.lua:26).
local function mayAsk()
	return not InCombatLockdown() and not C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat)
end

Steer.MayAsk = mayAsk

local function find(frame)
	for i, one in ipairs(held) do
		if one == frame then
			return i
		end
	end
end

-- ---------------------------------------------------------------------------
-- What the game learns about our controls
-- ---------------------------------------------------------------------------

local function tell()
	local list = marks
	marks = {}
	for _, fn in ipairs(list) do
		T.SafeCall(fn)
	end
end

local waiting = false

-- Rows that came or went. The game keeps a list of the buttons in its window.
local function look()
	waiting = false
	if #held == 0 or not mayAsk() then
		return
	end
	tell()
	local active = SmartNavigation:GetActiveFrame()
	if not active or not find(active) then
		return
	end
	SmartNavigation:RefreshButtonGroups(active)
	local current = SmartNavigation:GetCurrentButton()
	if not current or not current:IsVisible() then
		SmartNavigation:ShowCursor()
		SmartNavigation:SelectFirstButton()
	end
end

-- Call this after a window of ours shows other controls. Many calls in one frame count as one.
function Steer.Changed()
	if #held > 0 and not waiting then
		waiting = true
		C_Timer.After(0, look)
	end
end

local function mark(fn)
	marks[#marks + 1] = fn
	Steer.Changed()
end

-- The pointer passes over this and all that lies in it.
function Steer.Skip(frame)
	mark(function()
		SmartNavigation_MarkFrameIgnored(frame)
	end)
end

-- The pointer passes over this, but not over what lies in it.
function Steer.Through(frame)
	mark(function()
		SmartNavigation_MarkFrameIgnoredContainerFrame(frame)
	end)
end

-- Scrolling with the right stick leaves the pointer where it is: nothing in here can be chosen.
function Steer.Keep(scroll)
	mark(function()
		SmartNavigation_MarkScrollFrameMaintainPreviousButtonOnScroll(scroll)
	end)
end

-- Left and right change a value here: move(-1) or move(1). A does nothing.
function Steer.Slide(frame, move)
	frame.OnSmartNavClick = T.Nothing
	mark(function()
		for direction, way in pairs({ [-1] = SMART_NAV_INPUT_DIRECTION.LEFT, [1] = SMART_NAV_INPUT_DIRECTION.RIGHT }) do
			SmartNavigation_AddJumpNavigationOverride(frame, way, function()
				T.SafeCall(move, direction)
				-- Stays on this control.
				return true
			end)
		end
	end)
end

local function write(box)
	box:SetFocus()
end

-- A begins to write here, B ends it. around: what the ring goes around, and its corners in dp.
function Steer.Box(box, around, radius)
	box.OnSmartNavClick, box.ringAround, box.ringRadius = write, around, radius
end

-- ---------------------------------------------------------------------------
-- The ring around what is chosen
-- ---------------------------------------------------------------------------

local ring

local function showRing(_, button)
	if not ring then
		ring = CreateFrame("Frame")
		ring.line = T.Controls.Outline(ring, "secondary", 4, RING)
	end
	local around = button.ringAround or button
	ring:SetParent(around)
	ring:ClearAllPoints()
	local out = button.ringOut and OUT or 0
	ring:SetPoint("TOPLEFT", -T.dp(out), T.dp(out))
	ring:SetPoint("BOTTOMRIGHT", T.dp(out), -T.dp(out))
	ring:SetFrameLevel(around:GetFrameLevel() + 10)
	ring.line.radius = (button.ringRadius or button.state and button.state.radius or 4) + out
	T.Media.NearRing(ring.line, T.dp(ring.line.radius), T.dp(RING))
	ring:Show()
end

local function hideRing()
	if ring then
		ring:Hide()
	end
end

-- ---------------------------------------------------------------------------
-- Giving a window to the game and taking it back
-- ---------------------------------------------------------------------------

-- Runs instead of a script of the window, see onFocus.
local function onHide(frame)
	for _, fn in ipairs(frame.onHides) do
		T.SafeCall(fn, frame)
	end
	Steer.Leave(frame)
end

-- The game has just hung a function on OnHide that it refuses to run for an addon during a fight
-- (SmartNavigation.lua:812-821), and it does so once for each window. Setting the script again takes it
-- off. What it does is done in Leave.
local function onFocus(frame)
	frame:SetScript("OnHide", onHide)
	-- LT and RT go from a menu or question to the window below. Then it closes, or A would press what it covers.
	for i = #held, 1, -1 do
		local popup = held[i]
		if popup and popup.isPopup and popup.window == frame then
			popup:Hide()
		end
	end
end

local function isIn(box, frame)
	while box and box ~= frame do
		box = box:GetParent()
	end
	return box ~= nil
end

local function onClose(frame)
	local box = GetCurrentKeyBoardFocus()
	if box and not issecretvalue(box) and isIn(box, frame) then
		box:ClearFocus()
	-- stepBack: a window that goes back a step first returns true.
	elseif not (frame.stepBack and frame.stepBack()) then
		frame:Hide()
	end
	return true
end

function Steer.Enter(frame)
	local controls = GamepadMode and GamepadMode.FrameControlsManager
	if find(frame) or not controls or not Steer.On() or not frame:IsVisible() or not mayAsk() then
		return
	end
	tell()
	held[#held + 1] = frame
	if frame.isPopup then
		-- The game goes back to the window below when this one closes.
		controls:HandlePopupShown(frame)
	else
		controls:FrameShown(frame)
	end
	if frame.steerScroll then
		SmartNavigation:SetScrollFrameForFrame(frame, frame.steerScroll)
	end
	-- One that opened on it during a fight is still on top.
	for _, popup in ipairs(popups) do
		if popup.window == frame then
			Steer.Enter(popup)
		end
	end
end

local function giveBack(frame, at)
	remove(held, at)
	-- In this order, or the game would go to any window in place of the one below.
	GamepadMode.FrameControlsManager:FrameHidden(frame)
	SmartNavigation:RemovePanelInfo(frame)
end

function Steer.Leave(frame)
	local at = find(frame)
	if at then
		giveBack(frame, at)
	end
end

local function enterSoon(frame)
	-- Its rows are only laid out after it shows.
	C_Timer.After(0, function()
		Steer.Enter(frame)
	end)
end

-- Makes a window of ours work with a controller. Its OnHide is ours from here on: what has to run then
-- goes into Steer.OnHide. options: popup (it lies on another window of ours), scroll (what the right
-- stick moves).
function Steer.Add(frame, options)
	frame.onHides = {}
	frame.isPopup, frame.steerScroll = options and options.popup, options and options.scroll
	windows[#windows + 1] = frame
	if frame.isPopup then
		popups[#popups + 1] = frame
	end
	frame.SmartNavigationCloseHandler, frame.SmartNavigationOnSelect = onClose, showRing
	frame.FocusGamepad, frame.UnfocusGamepad = onFocus, hideRing
	frame:SetScript("OnHide", onHide)
	frame:HookScript("OnShow", enterSoon)
end

-- The game forgets every window when the player changes between mouse and controller
-- (FrameControlsManager.lua:152 and 300), and tells none of them.
T.Listen("InterfaceSwitched", function()
	held = {}
	hideRing()
	-- A frame later the game has its part done. Menus and questions follow the window they lie on.
	C_Timer.After(0, function()
		for _, frame in ipairs(windows) do
			if not frame.isPopup then
				Steer.Enter(frame)
			end
		end
	end)
end)

function Steer.OnHide(frame, fn)
	frame.onHides[#frame.onHides + 1] = fn
end

-- ---------------------------------------------------------------------------
-- Making frames
-- ---------------------------------------------------------------------------

-- Like the game's CreateFrame. With a controller the game looks through the whole window whenever a frame
-- is made in one that it has. That is slow while a page of ours is built, and in a fight it refuses. A
-- frame that gets its parent afterwards is the same (level, strata, scale and opacity compared in the game
-- 2026-12-25), and nothing looks.
function T.CreateFrame(kind, name, parent, template)
	if not parent or template or #held == 0 and not fighting then
		return CreateFrame(kind, name, parent, template)
	end
	local frame = CreateFrame(kind, name)
	frame:SetParent(parent)
	Steer.Changed()
	return frame
end

-- ---------------------------------------------------------------------------
-- Fights
-- ---------------------------------------------------------------------------

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
watcher:SetScript("OnEvent", function(_, _, kind, state)
	if kind == Enum.AddOnRestrictionType.Combat then
		fighting = state ~= Enum.AddOnRestrictionState.Inactive and Steer.On()
	end
	-- The last moment at which the game still listens (RestrictedActionsConstantsDocumentation.lua:14).
	if kind == Enum.AddOnRestrictionType.Combat and state == Enum.AddOnRestrictionState.Activating then
		for i = #held, 1, -1 do
			local frame = held[i]
			if frame and frame.isPopup then
				-- Otherwise it would lie over a window that gets the controller again later.
				frame:Hide()
			elseif frame then
				giveBack(frame, i)
			end
		end
		hideRing()
	end
end)
