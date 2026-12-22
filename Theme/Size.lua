--[[-----------------------------------------------------------------------------
	Sizes. Everything hangs on T.Size.Root, where 1 unit is 1 pixel of the screen
	whatever the game's UI scale is. T.dp turns Material's sizes into pixels.
-----------------------------------------------------------------------------]]

local _, T = ...

local floor, max = math.floor, math.max
local GetPhysicalScreenSize = GetPhysicalScreenSize

local Size = {}
T.Size = Size

local root = CreateFrame("Frame", nil, UIParent)
root:SetAllPoints(UIParent)
root:SetIgnoreParentScale(true)
Size.Root = root

-- scale: that of the game's own frames. Ours do not follow it, but some of the game's do that
-- we size, such as nameplates and the buttons of bags.
local factor, screenHeight, screenWidth, scale = 1, 1080, nil, nil

-- A size in dp as whole pixels. Something that should be seen never becomes 0.
function T.dp(n)
	if n == 0 then
		return 0
	elseif n < 0 then
		return -T.dp(-n)
	end
	return max(1, floor(n * factor + 0.5))
end

-- An even number of pixels, so that half of it is exactly T.dp(n / 2). For rounded ends.
function T.dpEven(n)
	return 2 * T.dp(n / 2)
end

-- Size.Bind(object, fn): fn(object) runs now and after every change of size. See T.NewBinder.
local bind, resize = T.NewBinder()
Size.Bind = bind

function Size.Screen()
	return screenHeight, factor
end

local function update()
	local width, height = GetPhysicalScreenSize()
	if not height or height <= 0 then
		return
	end
	local now, theirs = height / 1080 * T.Settings.Get("size.scale"), UIParent:GetEffectiveScale()
	if now ~= factor or height ~= screenHeight or width ~= screenWidth or theirs ~= scale then
		factor, screenHeight, screenWidth, scale = now, height, width, theirs
		root:SetScale(768 / height)
		resize()
		T.Fire("SizeChanged")
		return true
	end
end

-- Everything measures its texts again, although no size changed.
function Size.Again()
	resize()
	T.Fire("SizeChanged")
end

T.Listen("Ready", function()
	root:SetScale(768 / screenHeight)
	if not update() then
		resize()
	end
	root:RegisterEvent("UI_SCALE_CHANGED")
	root:RegisterEvent("DISPLAY_SIZE_CHANGED")
	root:SetScript("OnEvent", update)
end)
T.Listen("ProfileChanged", update)
T.Listen("SettingChanged", function(key)
	if key == "size.scale" then
		update()
	end
end)
