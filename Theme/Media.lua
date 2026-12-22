--[[-----------------------------------------------------------------------------
	Shapes, text styles and icons.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, error, tostring = ipairs, error, tostring
local ceil, max = math.ceil, math.max

local FOLDER = "Interface\\AddOns\\TonalUI\\Media\\"
local CLAMP = "CLAMPTOBLACKADDITIVE"

local Media = {
	Circle = FOLDER .. "Shapes\\Circle.tga",
	MapShape = FOLDER .. "Shapes\\MapShape.tga",
	Tail = FOLDER .. "Shapes\\Tail.tga",
	-- A filled box with a tick cut out, and a round track for progress.
	Ticked = FOLDER .. "Shapes\\Ticked.tga",
	Track = FOLDER .. "Shapes\\Track.tga",
	-- The signs in the game's menus, which takes the color out of its own pictures there.
	MenuTicked = FOLDER .. "Shapes\\Menu-Ticked.tga",
	MenuBox = FOLDER .. "Shapes\\Menu-Box.tga",
	MenuDot = FOLDER .. "Shapes\\Menu-Dot.tga",
	MenuRing = FOLDER .. "Shapes\\Menu-Ring.tga",
	MenuLine = FOLDER .. "Shapes\\Menu-Line.tga",
	MenuArrow = FOLDER .. "Shapes\\Menu-Arrow.tga",
}
T.Media = Media

-- ---------------------------------------------------------------------------
-- Rounded shapes
-- ---------------------------------------------------------------------------

-- The smallest drawn size that is large enough, so corners are only ever scaled down.
local function pick(list, wanted)
	for _, value in ipairs(list) do
		if value >= wanted then
			return value
		end
	end
	return list[#list]
end

local function slice(texture, file, margin, scale)
	texture:SetTexture(FOLDER .. file, CLAMP, CLAMP)
	texture:SetTextureSliceMargins(margin, margin, margin, margin)
	texture:SetScale(scale)
end

-- The game shrinks the corners of a picture that is larger than the place it is drawn in. So
-- a file holds nothing but its corners, and what is stretched is the two pixels in its middle.
local function round(texture, file, drawn, radius)
	slice(texture, file, drawn - 1, radius / drawn)
end

-- A circle for the size it is drawn at, in pixels. One picture for all sizes turned jagged when
-- drawn at less than half its own (switches, colors and portraits, 2026-12-21).
local CIRCLES = { 32, 64, 128 }

function Media.Disc(texture, across)
	texture:SetTexture(across > 128 and Media.Circle or FOLDER .. "Shapes\\Circle" .. pick(CIRCLES, across) .. ".tga", CLAMP, CLAMP)
end

-- Radius in pixels. Works on textures and masks. Position the texture with
-- SetAllPoints: offsets would be scaled along with the corners.
function Media.Round(texture, radius)
	local drawn = pick(T.ShapeData.radii, radius)
	round(texture, "Shapes\\Round" .. drawn .. ".tga", drawn, radius)
end

-- The game stretches the two pixels in the middle and blends in the ones beside them. A line that
-- comes close to them tinted the whole inside of a text field (seen 2026-12-21).
local CLEAR = 3

function Media.Ring(texture, radius, width)
	local best, bestLine, share
	for _, drawn in ipairs(T.ShapeData.radii) do
		if drawn >= radius or drawn == T.ShapeData.radii[#T.ShapeData.radii] then
			local wanted = width * drawn / radius - 0.5
			for _, line in ipairs(T.ShapeData.rings) do
				if line <= drawn - CLEAR and (not share or share < wanted / drawn and line / drawn > share) then
					best, bestLine, share = drawn, line, line / drawn
				end
			end
		end
	end
	round(texture, "Shapes\\Ring" .. best .. "-" .. bestLine .. ".tga", best, radius)
end

-- Keeps a texture inside the rounded shape of a frame. Returns the mask, whose corners are
-- set with Media.Round, or nil when clipping is off.
Media.CanClip = true

function Media.Clip(texture, frame)
	if not Media.CanClip then
		return nil
	end
	local mask = frame:CreateMaskTexture()
	mask:SetAllPoints(frame)
	texture:AddMaskTexture(mask)
	return mask
end

-- The rounded square for icons, stretched as a whole. A mask made of stretched corners, as
-- Media.Round sets it, left only scraps of some icons in the game.
Media.IconShape = FOLDER .. "Shapes\\IconShape.tga"

function Media.ClipIcon(texture, frame)
	local mask = Media.Clip(texture, frame)
	if mask then
		mask:SetTexture(Media.IconShape, CLAMP, CLAMP)
	end
	return mask
end

-- The icon of a class, made by Tools/make-classes.py. Size in pixels. style "bold": the
-- simple set, "white": the white set, tinted in the class color, which is the game's (gameplay
-- data, not a role).
local CLASS_SIZES = { 32, 64, 128 }

function Media.Class(texture, class, size, style)
	local white = style == "white" and RAID_CLASS_COLORS[class]
	texture:SetTexture(FOLDER .. "Classes\\" .. class .. (white and "-WHITE-" or style == "bold" and "-BOLD-" or "-") .. pick(CLASS_SIZES, size) .. ".tga")
	if white then
		texture:SetVertexColor(white.r, white.g, white.b)
	else
		texture:SetVertexColor(1, 1, 1)
	end
end

-- TANK, HEALER, DAMAGER or NEWCOMER, for the size it is drawn at, in pixels.
function Media.Role(texture, role, size)
	texture:SetTexture(FOLDER .. "Roles\\" .. role .. "-" .. pick(CLASS_SIZES, size) .. ".tga")
	texture:SetTexCoord(0, 1, 0, 1)
end

-- A soft shadow for a frame whose edge lies 24 dp inside the texture on every side.
-- With a size of 0.5 everything about it is half as large. The corners end 52 in: 24 around the
-- shape and 28 for its corner. So a shadow as round as its frame also fits one with round ends.
Media.ShadowReach = 24

function Media.Shadow(texture, size)
	slice(texture, "Shapes\\Shadow.tga", 52, T.dp(52 * (size or 1)) / 52)
end

-- ---------------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------------

-- Material's type scale (TypeScaleTokens.kt): size in dp, and whether it is Medium.
local STYLES = {
	displayLarge = { 57 },
	displayMedium = { 45 },
	displaySmall = { 36 },
	headlineLarge = { 32 },
	headlineMedium = { 28 },
	headlineSmall = { 24 },
	titleLarge = { 22 },
	titleMedium = { 16, true },
	titleSmall = { 14, true },
	bodyLarge = { 16 },
	bodyMedium = { 14 },
	bodySmall = { 12 },
	labelLarge = { 14, true },
	labelMedium = { 12, true },
	labelSmall = { 11, true },
}
Media.Styles = STYLES

-- Roboto has no Korean or Chinese, so those clients keep the game's font.
local locale = GetLocale()
local useGameFont = locale == "koKR" or locale == "zhCN" or locale == "zhTW"
local REGULAR = useGameFont and STANDARD_TEXT_FONT or FOLDER .. "Fonts\\Roboto-Regular.ttf"
local MEDIUM = useGameFont and STANDARD_TEXT_FONT or FOLDER .. "Fonts\\Roboto-Medium.ttf"
Media.Regular, Media.Medium = REGULAR, MEDIUM

-- SetFont lifts every size below 14 to 14, SetFontHeight takes them all (measured 2026-12-22,
-- 1.60.1). Fields have no SetFontHeight, but they take the size of a font object.
local LOWEST = 14
local small, count = {}, 0

function Media.Font(text, file, size, flags)
	flags = flags or ""
	if text.SetFontHeight then
		text:SetFont(file, size, flags)
		if size < LOWEST then
			text:SetFontHeight(size)
		end
	elseif size < LOWEST then
		local id = file .. size .. flags
		local font = small[id]
		if not font then
			count = count + 1
			font = CreateFont("TonalUISmall" .. count)
			font:SetFont(file, size, flags)
			font:SetFontHeight(size)
			small[id] = font
		end
		-- A font object brings its color along.
		local r, g, b, a = text:GetTextColor()
		text:SetFontObject(font)
		text:SetTextColor(r, g, b, a)
	else
		text:SetFont(file, size, flags)
	end
end

-- flags: the game's font flags, such as "OUTLINE" for text on a picture.
-- scale: how many pixels one unit of the text is, when it hangs on one of the game's frames.
function Media.Text(fontString, style, flags, scale)
	local def = STYLES[style] or error("TonalUI: unknown text style: " .. tostring(style), 2)
	Media.Font(fontString, def[2] and MEDIUM or REGULAR, T.dp(def[1]) / (scale or 1), flags or "")
end

-- Size in dp.
function Media.Icon(fontString, name, size, filled)
	local glyph = T.IconData[name] or error("TonalUI: unknown icon: " .. tostring(name), 2)
	Media.Font(fontString, FOLDER .. (filled and "Fonts\\Icons-Filled.ttf" or "Fonts\\Icons-Outlined.ttf"), T.dp(size), "")
	fontString:SetText(glyph)
	-- The game centers a text by the visible end of its last sign, so every icon stood too far
	-- right by half of the empty edge of its box (measured 2026-12-21: 1 to 4 pixels). With the
	-- box as its width and the text at its left end, the box is what stands in the middle.
	-- At some sizes a sign is a hair wider than its box. The game then cuts it to an ellipsis,
	-- which these fonts do not have, and an empty box shows (the connection sign at 140%).
	fontString:SetWidth(max(T.dp(size), ceil(fontString:GetUnboundedStringWidth())))
	fontString:SetJustifyH("LEFT")
end

-- After a cold start of the game a font file is still being read when the parts are built, and
-- a text in it is 0 wide until it is there. What was measured by then stood on top of its
-- neighbours until the next reload (status bar, 2026-12-21). So wait for our fonts and measure
-- everything once more.
local WAIT, TRIES = 0.1, 100

T.Listen("Ready", function()
	local probes = {}
	for i, file in ipairs({ REGULAR, MEDIUM }) do
		local probe = T.Size.Root:CreateFontString(nil, "BACKGROUND")
		probe:SetPoint("TOPLEFT")
		probe:SetAlpha(0)
		probe:SetFont(file, 12, "")
		probe:SetText("0")
		probes[i] = probe
	end
	local function loaded()
		for _, probe in ipairs(probes) do
			if probe:GetStringWidth() <= 0 then
				return false
			end
		end
		return true
	end
	local tries = 0
	local function look()
		tries = tries + 1
		if loaded() then
			T.Size.Again()
		elseif tries < TRIES then
			C_Timer.After(WAIT, look)
		end
	end
	if not loaded() then
		C_Timer.After(WAIT, look)
	end
end)
