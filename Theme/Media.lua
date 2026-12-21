--[[-----------------------------------------------------------------------------
	Shapes, text styles and icons.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, error, tostring = ipairs, error, tostring

local FOLDER = "Interface\\AddOns\\TonalUI\\Media\\"
local CLAMP = "CLAMPTOBLACKADDITIVE"

local Media = {
	Circle = FOLDER .. "Shapes\\Circle.tga",
	MapShape = FOLDER .. "Shapes\\MapShape.tga",
	Tail = FOLDER .. "Shapes\\Tail.tga",
	-- A filled box with a tick cut out, and a round track for progress.
	Ticked = FOLDER .. "Shapes\\Ticked.tga",
	Track = FOLDER .. "Shapes\\Track.tga",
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

-- Radius in pixels. Works on textures and masks. Position the texture with
-- SetAllPoints: offsets would be scaled along with the corners.
function Media.Round(texture, radius)
	local drawn = pick(T.ShapeData.radii, radius)
	round(texture, "Shapes\\Round" .. drawn .. ".tga", drawn, radius)
end

function Media.Ring(texture, radius, width)
	local drawn = pick(T.ShapeData.radii, radius)
	local wanted, line = width * drawn / radius - 0.5, nil
	for _, value in ipairs(T.ShapeData.rings) do
		-- A line as thick as its corner would be a filled shape.
		if value < drawn and not (line and line >= wanted) then
			line = value
		end
	end
	round(texture, "Shapes\\Ring" .. drawn .. "-" .. line .. ".tga", drawn, radius)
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

-- The icon of a class, made by Tools/make-classes.py. Size in pixels. style "white": the white
-- set, tinted in the class color, which is the game's (gameplay data, not a role).
local CLASS_SIZES = { 32, 64, 128 }

function Media.Class(texture, class, size, style)
	local white = style == "white" and RAID_CLASS_COLORS[class]
	texture:SetTexture(FOLDER .. "Classes\\" .. class .. (white and "-WHITE-" or "-") .. pick(CLASS_SIZES, size) .. ".tga")
	if white then
		texture:SetVertexColor(white.r, white.g, white.b)
	else
		texture:SetVertexColor(1, 1, 1)
	end
end

-- A soft shadow for a frame whose edge lies 24 dp inside the texture on every side.
-- With a size of 0.5 everything about it is half as large.
Media.ShadowReach = 24

function Media.Shadow(texture, size)
	slice(texture, "Shapes\\Shadow.tga", 60, T.dp(60 * (size or 1)) / 60)
end

-- ---------------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------------

-- Material's type scale (_md-sys-typescale.scss): size in dp, and whether it is Medium.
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

-- flags: the game's font flags, such as "OUTLINE" for text on a picture.
-- scale: how many pixels one unit of the text is, when it hangs on one of the game's frames.
function Media.Text(fontString, style, flags, scale)
	local def = STYLES[style] or error("TonalUI: unknown text style: " .. tostring(style), 2)
	fontString:SetFont(def[2] and MEDIUM or REGULAR, T.dp(def[1]) / (scale or 1), flags or "")
end

-- Size in dp.
function Media.Icon(fontString, name, size, filled)
	local glyph = T.IconData[name] or error("TonalUI: unknown icon: " .. tostring(name), 2)
	fontString:SetFont(FOLDER .. (filled and "Fonts\\Icons-Filled.ttf" or "Fonts\\Icons-Outlined.ttf"), T.dp(size), "")
	fontString:SetText(glyph)
end
