--[[-----------------------------------------------------------------------------
	The pointer of the controller in windows and menus: a chevron of ours in place of the game's.
	There is no picture of ours beside the game's. The game's own texture shows our file, so its place,
	scale, movement and opacity stay the game's, and there can never be two pointers. Two pictures of ours
	in the same frame were drawn about 50 times too large in the game (2026-12-24).

	The hooks sit on functions of SmartNavigation that are not wrapped by its SecureHelper
	(SmartNavigation.lua:426 and 1986-2000), and nothing is written into its frames.
-----------------------------------------------------------------------------]]

local _, T = ...

local Bars, HUD, Media, Pad, Theme = T.Bars, T.HUD, T.Media, T.Pad, T.Theme
local lower = string.lower

-- The size of the game's picture (SmartNavigation.xml:31). Our file has the same proportions, with the tip
-- in the same place.
local WIDE, HIGH = 42, 70
-- Any other picture stands for something else, such as the hammer for repairs (MerchantFrame.lua:1152).
local CHEVRONS = { ["gamepad-largecursor"] = true, ["gamepad-largecursor-white"] = true }

-- nil for a chevron, or when there is no atlas.
local function another(atlas)
	return atlas and atlas ~= "" and not CHEVRONS[lower(atlas)] and atlas or nil
end

-- All of it every time: the game turns its texture with the size and the corners it had at the first turn
-- (TextureUtil.lua:60), and those may be ours, its chevron's or the hammer's.
local function dress(look)
	local cursor = look.cursor
	if look.other then
		-- The fourth value brings its own corners back: the texture keeps ours otherwise.
		cursor:SetAtlas(look.other, true, nil, true)
		cursor:SetVertexColor(look.r, look.g, look.b)
		return
	end
	Media.Chevron(cursor, HIGH * cursor:GetScale() * Bars.Scaled(look.icon))
	if cursor.rotationDegrees == 270 then
		-- The same corners as in SetClampedTextureRotation (TextureUtil.lua:101): it points up.
		cursor:SetSize(HIGH, WIDE)
		cursor:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	else
		cursor:SetSize(WIDE, HIGH)
		cursor:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)
	end
	cursor:SetVertexColor(Theme.Color(look.role))
end

-- The color of the game, for its other pictures.
local function remember(look)
	look.r, look.g, look.b = look.cursor:GetVertexColor()
end

local function take(pointer, role)
	local cursor = pointer.Icon.Cursor
	local look = { cursor = cursor, icon = pointer.Icon, other = another(cursor:GetAtlas()), role = role }
	remember(look)
	dress(look)
	Theme.Bind(look, dress)
	T.Size.Bind(look, dress)
	return look
end

-- Another color while a spell waits for its target, as the game has it.
local function role()
	return SpellIsTargeting() and "nightTeal" or "nightYellow"
end

-- Both must stay, also the one nobody reads: the binders let go of what nobody holds.
local windows, parts

HUD.Part(function()
	if not Pad.On() or not T.Settings.Get("pad.on") or not SmartNavigation then
		return
	end
	windows = take(SmartNavigation.Pointer, role())
	hooksecurefunc(SmartNavigation, "SetOverrideIconAtlas", function(_, atlas)
		windows.other = another(atlas)
		dress(windows)
	end)
	hooksecurefunc(SmartNavigation, "ClearOverrideIconAtlas", function()
		windows.other = nil
		dress(windows)
	end)
	hooksecurefunc(SmartNavigation, "UpdateCursorColor", function()
		remember(windows)
		windows.role = role()
		dress(windows)
	end)
	local function onTurn()
		dress(windows)
	end
	hooksecurefunc(SmartNavigation, "SetCursorArtHorizontal", onTurn)
	hooksecurefunc(SmartNavigation, "SetCursorArtVerical", onTurn)
	-- The same pointer once more, for choosing a part of the interface. The game never changes that one.
	if GamepadHudMode then
		parts = take(GamepadHudMode.GamepadHudCursor, "nightYellow")
	end
end)
