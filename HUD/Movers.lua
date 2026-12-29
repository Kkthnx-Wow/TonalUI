--[[-----------------------------------------------------------------------------
	Where the parts of the HUD are. Each part has a default place, and a profile
	keeps the places that were changed, in dp from the nearest of nine points of the
	screen. So they survive another resolution, UI size or screen shape. Those for a
	controller are kept apart from those for the mouse.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Settings, Size, dp, dpEven = T.HUD, T.Settings, T.Size, T.dp, T.dpEven
local ipairs = ipairs
local floor, max, min = math.floor, math.max, math.min

local movers = {}
HUD.Movers = movers

-- Only HUD/Pad.lua has a part before this one, and nothing in that has a place. So no part with a place
-- is built before it is known which places count.
HUD.Part(function()
	Settings.PlaceSet(T.Pad.On() and "pad." or "")
end)

-- Unlike T.dp this may give 0, because a saved place can be a fraction of a dp.
local function pixels(n)
	local _, factor = Size.Screen()
	return floor(n * factor + 0.5)
end

local function position(mover)
	local point, x, y = Settings.Position(mover.id)
	if point then
		return point, x, y
	end
	return mover.point or "CENTER", mover.inwards and mover.inwards() or mover.x, mover.upwards and mover.upwards() or mover.lift and mover.lift() or mover.y
end

-- In pixels. A part made of several frames measures itself, so that rounding adds up.
local function extent(mover)
	if mover.measure then
		return mover.measure()
	end
	return dpEven(mover.width), dpEven(mover.height)
end

local function place(frame)
	local mover = frame.mover
	local point, x, y = position(mover)
	frame:SetSize(extent(mover))
	frame:ClearAllPoints()
	frame:SetPoint(point, HUD.Root, point, pixels(x), pixels(y))
	if mover.inside then
		mover.inside(frame)
	end
end

-- Makes a frame a part that the player can move. mover: id, words, x and y from the middle of
-- the screen or from point, width and height or measure(), radius, short for a box too narrow for words, and inside(frame) to lay out
-- what is in it. All in dp, only measure gives pixels.
function HUD.Movable(frame, mover)
	frame.mover, mover.frame = mover, frame
	mover.update = function()
		place(frame)
	end
	frame:SetClampedToScreen(true)
	movers[#movers + 1] = mover
	HUD.Bind(frame, place)
end

-- A part can be switched off and come back without a reload. off() tells.
function HUD.IsUsed(mover)
	return not (mover.off and mover.off())
end

local function clamp(low, size, total)
	return max(0, min(total - size, low))
end

-- Left, bottom, width and height in pixels.
function HUD.Rect(mover)
	local point, x, y = position(mover)
	local wide, high = HUD.Root:GetSize()
	local width, height = extent(mover)
	local left, bottom = (wide - width) / 2, (high - height) / 2
	if point:find("LEFT") then
		left = 0
	elseif point:find("RIGHT") then
		left = wide - width
	end
	if point:find("BOTTOM") then
		bottom = 0
	elseif point:find("TOP") then
		bottom = high - height
	end
	return clamp(left + pixels(x), width, wide), clamp(bottom + pixels(y), height, high), width, height
end

-- The third of the screen a part is in, and its distance from there in dp.
local function nearest(low, size, total, first, last)
	local _, factor = Size.Screen()
	local middle, name, away = low + size / 2, "", nil
	if middle < total / 3 then
		name, away = first, low
	elseif middle > total * 2 / 3 then
		name, away = last, low + size - total
	else
		away = middle - total / 2
	end
	return name, away / factor
end

-- Puts a part at a place in pixels and keeps it there. What would leave the screen stays at
-- its edge.
function HUD.MoveTo(mover, left, bottom)
	local wide, high = HUD.Root:GetSize()
	local _, _, width, height = HUD.Rect(mover)
	local side, x = nearest(clamp(left, width, wide), width, wide, "LEFT", "RIGHT")
	local row, y = nearest(clamp(bottom, height, high), height, high, "BOTTOM", "TOP")
	local point = row .. side
	-- While a part is dragged this runs in every frame, also when the pointer rests, and much hangs on the message.
	if Settings.SetPosition(mover.id, point ~= "" and point or "CENTER", x, y) then
		HUD.WhenSafe(mover.update)
		T.Fire("PlacesChanged")
	end
end

-- Moves a part by x and y dp, and by a pixel at least.
function HUD.Nudge(mover, x, y)
	local left, bottom = HUD.Rect(mover)
	HUD.MoveTo(mover, left + dp(x), bottom + dp(y))
end

function HUD.ResetPlace(mover)
	Settings.SetPosition(mover.id, nil)
	HUD.WhenSafe(mover.update)
	T.Fire("PlacesChanged")
end

local function placeAll()
	for _, mover in ipairs(movers) do
		place(mover.frame)
	end
end

-- Only the places that count now: those for the other way to play stay.
function HUD.ResetPlaces()
	for _, mover in ipairs(movers) do
		Settings.SetPosition(mover.id, nil)
	end
	HUD.WhenSafe(placeAll)
	T.Fire("PlacesChanged")
end
