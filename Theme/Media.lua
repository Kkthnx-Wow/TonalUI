--[[-----------------------------------------------------------------------------
	Shapes, text styles and icons.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, error, tostring = ipairs, error, tostring
local abs, ceil, max = math.abs, math.ceil, math.max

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

-- The same shape again, from what Media.Ring and Media.RoundRing return. Joins no names, for parts
-- that are drawn again and again in a fight.
function Media.Slice(texture, path, margin, scale)
	texture:SetTexture(path, CLAMP, CLAMP)
	texture:SetTextureSliceMargins(margin, margin, margin, margin)
	texture:SetScale(scale)
end

-- The game shrinks the corners of a picture that is larger than the place it is drawn in. So
-- a file holds nothing but its corners, and what is stretched is the two pixels in its middle.
local function round(texture, path, drawn, radius)
	local margin, scale = drawn - 1, radius / drawn
	Media.Slice(texture, path, margin, scale)
	return path, margin, scale
end

-- A circle for the size it is drawn at, in pixels. One picture for all sizes turned jagged when
-- drawn at less than half its own (switches, colors and portraits, 2026-12-21).
local CIRCLES, DISCS = { 32, 64, 128 }, {}
for _, size in ipairs(CIRCLES) do
	DISCS[size] = FOLDER .. "Shapes\\Circle" .. size .. ".tga"
end

-- The file alone, for a cooldown, which takes no texture.
function Media.DiscFile(across)
	return across > 128 and Media.Circle or DISCS[pick(CIRCLES, across)]
end

function Media.Disc(texture, across)
	texture:SetTexture(Media.DiscFile(across), CLAMP, CLAMP)
end

-- The pointer of the controller with its dark edge, made by Tools/make-pointer.py: white where a color
-- shall tint it. high: in pixels, 5 to every 3 across.
local HEIGHTS, WHOLE = { 64, 128, 256 }, {}
for _, size in ipairs(HEIGHTS) do
	WHOLE[size] = FOLDER .. "Shapes\\Pointer-Whole-" .. size .. ".tga"
end

function Media.Chevron(texture, high)
	texture:SetTexture(WHOLE[pick(HEIGHTS, high)])
end

-- The arrow on a button that opens a wheel, from the same tool: a triangle that points up, with its dark
-- edge. across: in pixels, for the 18 by 7 of the game's arrow.
local ARROWS, WIDTHS = {}, { 32, 64, 128 }
for _, size in ipairs(WIDTHS) do
	ARROWS[size] = FOLDER .. "Shapes\\Flyout-" .. size .. ".tga"
end

function Media.Arrow(texture, across)
	texture:SetTexture(ARROWS[pick(WIDTHS, across)])
end

-- The dot of a new item, from the same tool: 8 wide with a dark edge of 1, so 10 as a whole. across: in
-- pixels, with the edge.
local DOTS, SPANS = {}, { 16, 32 }
for _, size in ipairs(SPANS) do
	DOTS[size] = FOLDER .. "Shapes\\Dot-" .. size .. ".tga"
end

function Media.Dot(texture, across)
	texture:SetTexture(DOTS[pick(SPANS, across)])
end

-- Radius in pixels. Works on textures and masks. Position the texture with
-- SetAllPoints: offsets would be scaled along with the corners.
function Media.Round(texture, radius)
	local drawn = pick(T.ShapeData.radii, radius)
	round(texture, FOLDER .. "Shapes\\Round" .. drawn .. ".tga", drawn, radius)
end

-- The game stretches the two pixels in the middle and blends in the ones beside them. A line that
-- comes close to them tinted the whole inside of a text field (seen 2026-12-21).
local CLEAR = 3

-- The path of every ring, by drawn size and line. Joined once, because the controller buttons change
-- their size at every pull of a trigger.
local RINGS = {}
-- All lines there are, with those only Media.NearRing takes.
local LINES = {}
for _, lines in ipairs({ T.ShapeData.rings, T.ShapeData.near }) do
	for _, line in ipairs(lines) do
		LINES[#LINES + 1] = line
	end
end
for _, drawn in ipairs(T.ShapeData.radii) do
	RINGS[drawn] = {}
	for _, line in ipairs(LINES) do
		RINGS[drawn][line] = FOLDER .. "Shapes\\Ring" .. drawn .. "-" .. line .. ".tga"
	end
end

-- Returns what Media.Slice needs.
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
	return round(texture, RINGS[best][bestLine], best, radius)
end

-- The ring of all files whose line comes closest to width. For lines that shall look alike around corners of
-- several sizes: Media.Ring would rather take one too wide, 3 pixels for 2 at a radius of 28.
function Media.NearRing(texture, radius, width)
	local radii, best, bestLine, off = T.ShapeData.radii, nil, nil, nil
	for _, drawn in ipairs(radii) do
		if drawn >= radius or drawn == radii[#radii] then
			for _, line in ipairs(LINES) do
				local now = abs(line * radius / drawn - width)
				if line <= drawn - CLEAR and (not off or now < off) then
					best, bestLine, off = drawn, line, now
				end
			end
		end
	end
	return round(texture, RINGS[best][bestLine], best, radius)
end

-- A whole circle, for a texture exactly two radii wide. Nothing of it is stretched, so it takes the
-- line that comes closest, in the smallest file that is large enough.
function Media.RoundRing(texture, radius, width)
	local drawn, best = pick(T.ShapeData.radii, radius), nil
	local wanted = width * drawn / radius
	for _, line in ipairs(T.ShapeData.rings) do
		if line <= drawn - CLEAR and (not best or abs(line - wanted) < abs(best - wanted)) then
			best = line
		end
	end
	return round(texture, RINGS[drawn][best], drawn, radius)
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

-- Lets a picture run out softly towards the edges of a frame, and cuts off what is outside of it.
function Media.Fade(texture, frame)
	local mask = Media.Clip(texture, frame)
	if mask then
		mask:SetTexture(FOLDER .. "Shapes\\Fade.tga", CLAMP, CLAMP)
	end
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

-- The same with a disc, in the file for the size the frame has now. A frame that grows needs
-- Media.Disc again on the mask.
function Media.ClipDisc(texture, frame)
	local mask = Media.Clip(texture, frame)
	if mask then
		Media.Disc(mask, frame:GetWidth() * frame:GetEffectiveScale() / T.Size.Root:GetEffectiveScale())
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

-- Our emblem of "Alliance" or "Horde", made by Tools/make-factions.py. size in pixels.
local FACTION_SIZES = { 16, 32, 64 }

function Media.Faction(texture, faction, size)
	texture:SetTexture(FOLDER .. "Factions\\" .. faction .. "-" .. pick(FACTION_SIZES, size) .. ".tga")
end

-- TANK, HEALER, DAMAGER or NEWCOMER, for the size it is drawn at, in pixels. The smallest is for unit cards.
local ROLE_SIZES = { 16, 32, 64, 128 }

function Media.Role(texture, role, size)
	texture:SetTexture(FOLDER .. "Roles\\" .. role .. "-" .. pick(ROLE_SIZES, size) .. ".tga")
	texture:SetTexCoord(0, 1, 0, 1)
end

-- Our quest icons, white: offer, active, ready, failed, focus, done, elite, dungeon, raid and pvp. Made by
-- Tools/make-quests.py. size in pixels.
local QUEST_SIZES = { 16, 32, 64 }

function Media.Quest(texture, name, size)
	texture:SetTexture(FOLDER .. "Quests\\" .. name .. "-" .. pick(QUEST_SIZES, size) .. ".tga")
end

-- The same icon inside a text, in units of that text.
function Media.RoleMark(role, size)
	return ("|T%sRoles\\%s-%d.tga:%d:%d|t"):format(FOLDER, role, CLASS_SIZES[1], size, size)
end

-- A soft shadow for a frame whose edge lies 24 dp inside the texture on every side.
-- With a size of 0.5 everything about it is half as large. The corners end 52 in: 24 around the
-- shape and 28 for its corner. So a shadow as round as its frame also fits one with round ends.
Media.ShadowReach = 24

function Media.Shadow(texture, size)
	Media.Slice(texture, FOLDER .. "Shapes\\Shadow.tga", 52, T.dp(52 * (size or 1)) / 52)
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

local FILLED, OUTLINED = FOLDER .. "Fonts\\Icons-Filled.ttf", FOLDER .. "Fonts\\Icons-Outlined.ttf"

-- Size in dp. scale: as for Media.Text.
function Media.Icon(fontString, name, size, filled, scale)
	scale = scale or 1
	local glyph = T.IconData[name] or error("TonalUI: unknown icon: " .. tostring(name), 2)
	Media.Font(fontString, filled and FILLED or OUTLINED, T.dp(size) / scale, "")
	fontString:SetText(glyph)
	-- The game centers a text by the visible end of its last sign, so every icon stood too far
	-- right by half of the empty edge of its box (measured 2026-12-21: 1 to 4 pixels). With the
	-- box as its width and the text at its left end, the box is what stands in the middle.
	-- At some sizes a sign is a hair wider than its box. The game then cuts it to an ellipsis,
	-- which these fonts do not have, and an empty box shows (the connection sign at 140%).
	fontString:SetWidth(max(T.dp(size), ceil(fontString:GetUnboundedStringWidth() * scale)) / scale)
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
