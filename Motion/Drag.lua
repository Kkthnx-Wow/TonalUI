--[[-----------------------------------------------------------------------------
	Follows the cursor while the left mouse button is held.
-----------------------------------------------------------------------------]]

local _, T = ...

local GetCursorPosition, IsMouseButtonDown = GetCursorPosition, IsMouseButtonDown

local onMove, onEnd, owner
local driver = CreateFrame("Frame")
driver:Hide()

local function finish()
	driver:Hide()
	local done = onEnd
	onMove, onEnd, owner = nil, nil, nil
	if done then
		T.SafeCall(done)
	end
end

local function move()
	local scale = T.Size.Root:GetEffectiveScale()
	local x, y = GetCursorPosition()
	if not T.SafeCall(onMove, x / scale, y / scale) then
		finish()
	end
end

driver:SetScript("OnUpdate", function()
	if IsMouseButtonDown("LeftButton") and (not owner or owner:IsVisible()) then
		move()
	else
		finish()
	end
end)

-- Ends a drag as if the button had been let go.
function T.StopDrag()
	if onMove then
		finish()
	end
end

-- onMove(x, y) in pixels of the screen, now and on every frame. onEnd() once. The drag also ends
-- when owner_, the control it began on, is hidden.
function T.Drag(move_, end_, owner_)
	if onMove then
		finish()
	end
	onMove, onEnd, owner = move_, end_, owner_
	driver:Show()
	move()
end
