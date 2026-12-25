--[[-----------------------------------------------------------------------------
	Move mode: every part of the HUD as a box that can be dragged, also those with
	nothing to show. Ends by itself when combat starts.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local L, HUD, Settings, Controls, Size, dp = T.L, T.HUD, T.Settings, T.Controls, T.Size, T.dp
local ipairs, pairs, abs, ceil, floor, max, min = ipairs, pairs, math.abs, math.ceil, math.floor, math.max, math.min
local InCombatLockdown, IsShiftKeyDown = InCombatLockdown, IsShiftKeyDown

-- All in dp: the grid, how far apart its lines are drawn, how close an edge has to be to catch,
-- and the gap that parts keep from each other.
local GRID, LINES, CATCH, GAP = 8, 64, 6, 8
local PANEL, PANEL_HIGH = 264, 92

local overlay, toolbar, panel, guides
local boxes = {}
local chosen, reopen

-- ---------------------------------------------------------------------------
-- Boxes
-- ---------------------------------------------------------------------------

local function arrangeBox(box)
	local left, bottom, width, height = HUD.Rect(box.mover)
	box:SetSize(width, height)
	box:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", left, bottom)
	box:SetShown(HUD.IsUsed(box.mover))
	local label = box.label
	local free = width - 2 * dp(16)
	label:SetWidth(0)
	label:SetText(box.mover.words)
	local wanted = ceil(label:GetStringWidth()) + 1
	-- On an upright bar only its number fits.
	if wanted > free and box.mover.short then
		label:SetText(box.mover.short)
		wanted = ceil(label:GetStringWidth()) + 1
	end
	local room = min(wanted, free)
	label:SetWidth(room)
	box.tag:SetSize(room + 2 * dp(12), 2 * dp(12))
end

local function arrangePanel()
	local left, bottom, width, height = HUD.Rect(chosen.mover)
	local wide, high = overlay:GetSize()
	local _, factor = Size.Screen()
	panel.title:SetText(chosen.mover.words)
	panel.where:SetText(("x %d  y %d"):format(floor((left + (width - wide) / 2) / factor + 0.5), floor((bottom + (height - high) / 2) / factor + 0.5)))
	-- Wider when the word for Reset is long.
	local ownWidth = max(dp(PANEL), dp(8 + 4 * 44 + 8) + ceil(panel.reset:GetWidth()))
	local ownHeight = dp(PANEL_HIGH)
	local x = max(dp(8), min(wide - ownWidth - dp(8), left + floor((width - ownWidth) / 2)))
	local y = bottom - dp(GAP) - ownHeight
	if y < dp(8) then
		y = bottom + height + dp(GAP)
	end
	panel:SetSize(ownWidth, ownHeight)
	panel:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", x, y)
	panel.where:SetPoint("TOPRIGHT", -dp(16), -dp(14))
	panel.title:SetPoint("TOPLEFT", dp(16), -dp(12))
	panel.title:SetPoint("RIGHT", panel.where, "LEFT", -dp(8), 0)
	for i, button in ipairs(panel.arrows) do
		button:SetPoint("BOTTOMLEFT", dp(8) + (i - 1) * dp(44), dp(8))
	end
	panel.reset:SetPoint("BOTTOMRIGHT", -dp(8), dp(8))
end

local function paintBox(box)
	local on = box == chosen
	box.line:SetShown(not on)
	box.thick:SetShown(on)
	Controls.Paint(box.fill, on and "primary" or "surfaceContainer", on and 0.25 or 0.5)
	Controls.Paint(box.back, on and "primary" or "surfaceContainerHigh")
	Controls.Paint(box.label, on and "onPrimary" or "onSurface")
end

local function choose(box)
	local last = chosen
	chosen = box
	if last then
		paintBox(last)
	end
	paintBox(box)
	panel:Show()
	arrangePanel()
end

-- After a part got another place.
local function follow(box)
	arrangeBox(box)
	if box == chosen then
		arrangePanel()
	end
end

local function followAll()
	if chosen and not HUD.IsUsed(chosen.mover) then
		local last = chosen
		chosen = nil
		paintBox(last)
		panel:Hide()
	end
	for _, box in pairs(boxes) do
		follow(box)
	end
end

-- ---------------------------------------------------------------------------
-- Snapping and dragging
-- ---------------------------------------------------------------------------

-- low: where the part would start on one axis. Returns where it starts after snapping, and
-- where to draw the line it caught on. axis is 1 for left to right and 2 for bottom to top.
local function snap(mover, low, size, total, axis)
	local middle = total / 2
	local best, line, reach = nil, nil, dp(CATCH) + 0.5
	local function try(target, at)
		local away = abs(target - low)
		if away < reach then
			best, line, reach = target, at, away
		end
	end
	try(middle - size / 2, middle)
	local gap = dp(GAP)
	for _, other in ipairs(HUD.Movers) do
		if other ~= mover and HUD.IsUsed(other) then
			local left, bottom, width, height = HUD.Rect(other)
			local start, length = left, width
			if axis == 2 then
				start, length = bottom, height
			end
			local stop = start + length
			try(start, start)
			try(stop - size, stop)
			try(stop + gap, stop)
			try(start - gap - size, start)
		end
	end
	if best then
		return best, line
	end
	local grid = dp(GRID)
	return middle + floor((low - middle) / grid + 0.5) * grid
end

local function showGuides(x, y)
	guides.x:SetShown(x ~= nil)
	guides.y:SetShown(y ~= nil)
	if x then
		guides.x:SetPoint("BOTTOMLEFT", x, 0)
	end
	if y then
		guides.y:SetPoint("BOTTOMLEFT", 0, y)
	end
end

local function drag(box)
	local mover = box.mover
	local startLeft, startBottom, width, height = HUD.Rect(mover)
	local startX, startY, moving
	T.Drag(function(x, y)
		if not startX then
			startX, startY = x, y
		end
		local moveX, moveY = x - startX, y - startY
		-- A click that shakes a little is still a click.
		moving = moving or abs(moveX) + abs(moveY) > dp(4)
		if not moving then
			return
		end
		local left, bottom = startLeft + moveX, startBottom + moveY
		local lineX, lineY
		if Settings.Get("move.snap") and not IsShiftKeyDown() then
			local wide, high = overlay:GetSize()
			left, lineX = snap(mover, left, width, wide, 1)
			bottom, lineY = snap(mover, bottom, height, high, 2)
		end
		showGuides(lineX, lineY)
		HUD.MoveTo(mover, left, bottom)
		follow(box)
	end, function()
		showGuides()
		-- Some parts stand beside the one that moved.
		followAll()
	end)
end

local function newBox(mover)
	local box = CreateFrame("Button", nil, overlay)
	box.mover, box.ringRadius = mover, mover.radius
	box.fill = Controls.Shape(box, "surfaceContainer", mover.radius)
	box.line = Controls.Outline(box, "outline", mover.radius, 1)
	box.thick = Controls.Outline(box, "primary", mover.radius, 2)
	box.tag = CreateFrame("Frame", nil, box)
	box.tag:SetPoint("CENTER")
	box.back = Controls.Shape(box.tag, "surfaceContainerHigh", 12)
	box.label = Controls.Label(box.tag, "labelMedium", "onSurface", mover.words)
	box.label:SetPoint("CENTER")
	box.label:SetWordWrap(false)
	box:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" then
			choose(self)
			drag(self)
		end
	end)
	-- With a controller A chooses a part, and the arrows on its panel move it.
	box.OnSmartNavClick = choose
	paintBox(box)
	return box
end

-- ---------------------------------------------------------------------------
-- Toolbar, panel and grid
-- ---------------------------------------------------------------------------

local function finish()
	overlay:Hide()
end

-- The first click asks, the second one does it.
local function askReset(button, asking)
	button.asking = asking
	button:SetLabel(asking and L["Reset everything?"] or L["Reset all"])
	Controls.Paint(button.label, asking and "error" or "primary")
end

local function resetAll(button)
	if button.asking then
		HUD.ResetPlaces()
		followAll()
	end
	askReset(button, not button.asking)
end

local function arrangeToolbar()
	local switched = T.Pad.Switched()
	toolbar.words:SetShown(T.Pad.On() and not switched)
	toolbar.reload:SetShown(switched)
	toolbar.line:SetShown(T.Pad.On() or switched)
	toolbar.line:SetSize(dp(1), dp(32))
	-- A button with a round end stands closer to the end of the bar, as Done does.
	local x, high = switched and dp(12) or dp(24), 2 * dp(32)
	for _, part in ipairs(toolbar.parts) do
		part:ClearAllPoints()
		part:SetPoint("LEFT", x, 0)
		local width = part:GetWidth()
		if part == toolbar.reset then
			-- Room for both of its texts, so nothing moves under the cursor.
			local asking = part.asking
			askReset(part, not asking)
			width = max(width, part:GetWidth())
			askReset(part, asking)
		end
		if part:IsShown() then
			x = x + ceil(width) + dp(part.after)
		end
	end
	-- In the middle of the screen an odd width would put the line between two pixels.
	toolbar:SetSize(toolbar.line:IsShown() and x + x % 2 or x, high)
	toolbar:SetPoint("TOP", 0, -dp(40))
end

local function addSwitch(words, key)
	local label = Controls.Label(toolbar, "labelLarge", "onSurface", words)
	label.after = 12
	local switch = Controls.Switch(toolbar, function(on)
		Settings.Set(key, on)
	end)
	switch.key, switch.after = key, 24
	toolbar.parts[#toolbar.parts + 1] = label
	toolbar.parts[#toolbar.parts + 1] = switch
	return switch
end

local function buildToolbar()
	toolbar = CreateFrame("Frame", nil, overlay)
	toolbar:SetFrameLevel(overlay:GetFrameLevel() + 50)
	toolbar:EnableMouse(true)
	-- Half of its height.
	Controls.Shape(toolbar, "surfaceContainer", 32)
	Controls.Elevate(toolbar, 3, 28)
	-- Mouse and controller have places of their own, so it says when those for the controller change.
	-- After a switch it offers the reload in place of that: the other places only come with it.
	toolbar.words = Controls.Label(toolbar, "titleSmall", "onSurface", L["Places for the controller"])
	toolbar.reload = Controls.Button(toolbar, "tonal", T.Pad.ReloadWords(), function()
		ReloadUI()
	end)
	toolbar.line = Controls.Line(toolbar, "outlineVariant")
	toolbar.words.after, toolbar.reload.after, toolbar.line.after = 24, 24, 24
	toolbar.parts = { toolbar.words, toolbar.reload, toolbar.line }
	toolbar.switches = { addSwitch(L["Grid"], "move.grid"), addSwitch(L["Snap"], "move.snap") }
	toolbar.reset = Controls.Button(toolbar, "text", L["Reset all"], resetAll)
	toolbar.reset.after = 8
	toolbar.reset:HookScript("OnLeave", function(self)
		if self.asking then
			askReset(self, false)
		end
	end)
	toolbar.done = Controls.Button(toolbar, "filled", L["Done"], finish)
	toolbar.done.after = 12
	toolbar.parts[#toolbar.parts + 1] = toolbar.reset
	toolbar.parts[#toolbar.parts + 1] = toolbar.done
end

local function nudge(x, y)
	return function()
		HUD.Nudge(chosen.mover, x, y)
		followAll()
	end
end

local function buildPanel()
	panel = CreateFrame("Frame", nil, overlay)
	panel:Hide()
	panel:SetFrameLevel(overlay:GetFrameLevel() + 40)
	panel:EnableMouse(true)
	Controls.Shape(panel, "surfaceContainer", 16)
	Controls.Elevate(panel, 3)
	panel.title = Controls.Label(panel, "titleSmall", "onSurface")
	panel.title:SetWordWrap(false)
	panel.where = Controls.Label(panel, "labelMedium", "onSurfaceVariant")
	panel.arrows = {
		Controls.IconButton(panel, "arrow_back", nudge(-1, 0)),
		Controls.IconButton(panel, "arrow_forward", nudge(1, 0)),
		Controls.IconButton(panel, "arrow_upward", nudge(0, 1)),
		Controls.IconButton(panel, "arrow_downward", nudge(0, -1)),
	}
	panel.reset = Controls.Button(panel, "text", L["Reset"], function()
		HUD.ResetPlace(chosen.mover)
		followAll()
	end)
end

-- Lines from the middle outwards, so the middle always has one.
local function arrangeGrid()
	local grid = overlay.grid
	grid:SetShown(Settings.Get("move.grid"))
	if not grid:IsShown() then
		return
	end
	local wide, high = overlay:GetSize()
	local step, used = dp(LINES), 0
	local function line(width, height, x, y)
		used = used + 1
		local texture = grid.lines[used] or Controls.Line(grid, "onScrim")
		grid.lines[used] = texture
		texture:SetAlpha(0.12)
		texture:SetSize(width, height)
		texture:SetPoint("BOTTOMLEFT", x, y)
		texture:Show()
	end
	for x = wide / 2 % step, wide, step do
		line(1, high, floor(x), 0)
	end
	for y = high / 2 % step, high, step do
		line(wide, 1, 0, floor(y))
	end
	for i = used + 1, #grid.lines do
		grid.lines[i]:Hide()
	end
end

local function arrangeAll()
	if not overlay:IsShown() then
		return
	end
	for _, switch in ipairs(toolbar.switches) do
		switch:Set(Settings.Get(switch.key))
	end
	arrangeGrid()
	arrangeToolbar()
	local wide, high = overlay:GetSize()
	guides.x:SetSize(dp(1), high)
	guides.y:SetSize(wide, dp(1))
	followAll()
end

local function onShow(self)
	-- It was opened while the interface was hidden, and a new fight began before it came back.
	if InCombatLockdown() then
		reopen = false
		self:Hide()
		return
	end
	self:RegisterEvent("PLAYER_REGEN_DISABLED")
	askReset(toolbar.reset, false)
	arrangeAll()
end

local function onHide(self)
	self:UnregisterEvent("PLAYER_REGEN_DISABLED")
	T.StopDrag()
	-- Alt+Z also ends move mode, so it does not come back later in a fight.
	self:Hide()
	if reopen then
		reopen = false
		-- Escape is still closing windows right now, and would close this one too.
		C_Timer.NewTimer(0, function()
			T.Window.Open("hud")
		end)
	end
end

local function build()
	overlay = CreateFrame("Frame", "TonalUIMoveMode", Size.Root)
	overlay:Hide()
	overlay:SetAllPoints(Size.Root)
	overlay:SetFrameStrata("DIALOG")
	local dim = Controls.Line(overlay, "scrim")
	dim:SetAllPoints(overlay)
	dim:SetAlpha(0.32)
	overlay.grid = CreateFrame("Frame", nil, overlay)
	overlay.grid:SetAllPoints(overlay)
	overlay.grid.lines = {}
	guides = CreateFrame("Frame", nil, overlay)
	guides:SetAllPoints(overlay)
	guides:SetFrameLevel(overlay:GetFrameLevel() + 30)
	guides.x, guides.y = Controls.Line(guides, "onScrim"), Controls.Line(guides, "onScrim")
	showGuides()
	buildToolbar()
	buildPanel()
	UISpecialFrames[#UISpecialFrames + 1] = "TonalUIMoveMode"
	overlay:SetScript("OnShow", onShow)
	T.Steer.Add(overlay)
	T.Steer.OnHide(overlay, onHide)
	overlay:SetScript("OnEvent", function(self)
		reopen = false
		self:Hide()
	end)
	-- After the HUD itself has its new size, because the boxes follow it.
	HUD.Bind(overlay, arrangeAll)
	T.Listen("SettingChanged", function(key)
		if key == "move.grid" and overlay:IsShown() then
			arrangeGrid()
		end
	end)
	T.Listen("ProfileChanged", arrangeAll)
	T.Listen("InterfaceSwitched", arrangeAll)
end

local function open()
	if not overlay then
		build()
	end
	if T.Bars.StopBinding then
		T.Bars.StopBinding()
	end
	for _, mover in ipairs(HUD.Movers) do
		boxes[mover.id] = boxes[mover.id] or newBox(mover)
	end
	if T.Window.IsOpen() then
		T.Window.Toggle()
		reopen = true
	end
	overlay:Show()
end

-- Closes move mode for another mode, without the window that opened it.
function HUD.StopMoving()
	if overlay then
		reopen = false
		overlay:Hide()
	end
end

-- Returns a line for the player when move mode cannot open now.
function HUD.MoveMode()
	if not HUD.IsOn() then
		return L["TonalUI's frames are off because another addon shows its own."]
	end
	HUD.WhenSafe(open)
	if InCombatLockdown() then
		return L["Move mode opens when combat ends."]
	end
end
