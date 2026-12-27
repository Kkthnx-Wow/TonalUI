--[[-----------------------------------------------------------------------------
	Hue, chroma and tone (HCT), the color space behind the palette.

	Based on material-color-utilities, Copyright 2021 Google LLC, Apache License
	2.0 (Media/Licenses/Apache-2.0.txt). Rewritten in Lua. The search for the
	strongest color the screen can show uses bisection on chroma instead of the
	original's walk along the RGB cube.

	Red, green and blue are 0 to 1, as the game uses them.
-----------------------------------------------------------------------------]]

local _, T = ...

local abs, atan2, cos, exp, floor = math.abs, math.atan2, math.cos, math.exp, math.floor
local max, min, pi, sin, sqrt = math.max, math.min, math.pi, math.sin, math.sqrt
local tonumber, format = tonumber, string.format

local Color = {}
T.Color = Color

-- ---------------------------------------------------------------------------
-- Screen values, light and tone
-- ---------------------------------------------------------------------------

local function toLinear(c)
	if c <= 0.040449936 then
		return c / 12.92 * 100
	end
	return ((c + 0.055) / 1.055) ^ 2.4 * 100
end

local function toScreen(c)
	c = min(1, max(0, c / 100))
	if c <= 0.0031308 then
		return c * 12.92
	end
	return 1.055 * c ^ (1 / 2.4) - 0.055
end

local function toneOfY(y)
	y = y / 100
	if y > 216 / 24389 then
		return 116 * y ^ (1 / 3) - 16
	end
	return y * 24389 / 27
end

local function yOfTone(tone)
	if tone > 8 then
		return ((tone + 16) / 116) ^ 3 * 100
	end
	return tone * 27 / 24389 * 100
end

-- ---------------------------------------------------------------------------
-- CAM16 viewing conditions: an average screen in an average room
-- ---------------------------------------------------------------------------

local WHITE_Y = 100
local C, NC = 0.69, 1
local LA = 200 / pi * yOfTone(50) / 100
local K = 1 / (5 * LA + 1)
local FL = K ^ 4 * LA + 0.1 * (1 - K ^ 4) ^ 2 * (5 * LA) ^ (1 / 3)
local N = yOfTone(50) / WHITE_Y
local Z = 1.48 + sqrt(N)
local NBB = 0.725 / N ^ 0.2
local CHROMA_BASE = (1.64 - 0.29 ^ N) ^ 0.73

local function cone(x, y, z)
	return 0.401288 * x + 0.650173 * y - 0.051461 * z, -0.250268 * x + 1.204414 * y + 0.045854 * z, -0.002079 * x + 0.048952 * y + 0.953127 * z
end

local whiteR, whiteG, whiteB = cone(95.047, 100, 108.883)
local ADAPT = min(1, max(0, 1 - 1 / 3.6 * exp((-LA - 42) / 92)))
local DR = ADAPT * 100 / whiteR + 1 - ADAPT
local DG = ADAPT * 100 / whiteG + 1 - ADAPT
local DB = ADAPT * 100 / whiteB + 1 - ADAPT

local function adapt(v)
	local f = (FL * abs(v) / 100) ^ 0.42
	return (v < 0 and -400 or 400) * f / (f + 27.13)
end

local function unadapt(v)
	local a = abs(v)
	local base = max(0, 27.13 * a / (400 - a))
	return (v < 0 and -100 or 100) / FL * base ^ (1 / 0.42)
end

local AW = (2 * adapt(whiteR * DR) + adapt(whiteG * DG) + 0.05 * adapt(whiteB * DB)) * NBB

-- Cone response back to linear RGB: the inverse of both matrices above, worked out once.
local function invert(a, b, c, d, e, f, g, h, i)
	local det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
	return (e * i - f * h) / det, (c * h - b * i) / det, (b * f - c * e) / det, (f * g - d * i) / det, (a * i - c * g) / det, (c * d - a * f) / det, (d * h - e * g) / det, (b * g - a * h) / det, (a * e - b * d) / det
end

local function coneOfLinear(r, g, b)
	return cone(0.41233895 * r + 0.35762064 * g + 0.18051042 * b, 0.2126 * r + 0.7152 * g + 0.0722 * b, 0.01932141 * r + 0.11916382 * g + 0.95034478 * b)
end

local a1, d1, g1 = coneOfLinear(1, 0, 0)
local b1, e1, h1 = coneOfLinear(0, 1, 0)
local c1, f1, i1 = coneOfLinear(0, 0, 1)
local RR, RG, RB, GR, GG, GB, BR, BG, BB = invert(a1, b1, c1, d1, e1, f1, g1, h1, i1)

local function eccentricity(radians)
	return 0.25 * (cos(radians + 2) + 3.8) * 50000 / 13 * NC * NBB
end

-- ---------------------------------------------------------------------------
-- Conversions
-- ---------------------------------------------------------------------------

function Color.ToHCT(red, green, blue)
	red, green, blue = toLinear(red), toLinear(green), toLinear(blue)
	local r, g, b = coneOfLinear(red, green, blue)
	r, g, b = adapt(r * DR), adapt(g * DG), adapt(b * DB)
	local x = (11 * r - 12 * g + b) / 11
	local y = (r + g - 2 * b) / 9
	local hue = atan2(y, x)
	local lightness = ((40 * r + 20 * g + b) / 20 * NBB / AW) ^ (C * Z)
	local t = eccentricity(hue) * sqrt(x * x + y * y) / ((20 * r + 20 * g + 21 * b) / 20 + 0.305)
	return (hue * 180 / pi) % 360, t ^ 0.9 * CHROMA_BASE * sqrt(lightness), toneOfY(0.2126 * red + 0.7152 * green + 0.0722 * blue)
end

-- Linear RGB for a hue and chroma at brightness y, or nil when the screen cannot show it.
local function solve(co, si, ecc, chroma, y)
	local j = sqrt(y) * 11
	local r, g, b
	for _ = 1, 8 do
		local lightness = j / 100
		local t = (chroma / sqrt(lightness) / CHROMA_BASE) ^ (1 / 0.9)
		local p2 = AW * lightness ^ (1 / C / Z) / NBB
		local gamma = 23 * (p2 + 0.305) * t / (23 * ecc + 11 * t * co + 108 * t * si)
		local x, z = gamma * co, gamma * si
		local cr = unadapt((460 * p2 + 451 * x + 288 * z) / 1403) / DR
		local cg = unadapt((460 * p2 - 891 * x - 261 * z) / 1403) / DG
		local cb = unadapt((460 * p2 - 220 * x - 6300 * z) / 1403) / DB
		r = RR * cr + RG * cg + RB * cb
		g = GR * cr + GG * cg + GB * cb
		b = BR * cr + BG * cg + BB * cb
		local got = 0.2126 * r + 0.7152 * g + 0.0722 * b
		if got <= 0 then
			return nil
		end
		if abs(got - y) < 0.002 then
			break
		end
		j = j - (got - y) * j / (2 * got)
	end
	if r < -0.01 or g < -0.01 or b < -0.01 or r > 100.01 or g > 100.01 or b > 100.01 then
		return nil
	end
	return r, g, b
end

-- Where the screen cannot show the chroma, the strongest it can show is used.
function Color.FromHCT(hue, chroma, tone)
	local y = yOfTone(tone)
	if chroma < 0.0001 or tone < 0.0001 or tone > 99.9999 then
		local grey = toScreen(y)
		return grey, grey, grey
	end
	local radians = hue * pi / 180
	local co, si, ecc = cos(radians), sin(radians), eccentricity(radians)
	local r, g, b = solve(co, si, ecc, chroma, y)
	if not r then
		r, g, b = y, y, y
		local low, high = 0, chroma
		for _ = 1, 14 do
			local middle = (low + high) / 2
			local tryR, tryG, tryB = solve(co, si, ecc, middle, y)
			if tryR then
				low, r, g, b = middle, tryR, tryG, tryB
			else
				high = middle
			end
		end
	end
	return toScreen(r), toScreen(g), toScreen(b)
end

function Color.FromHex(hex)
	return tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255
end

function Color.ToHex(r, g, b)
	return format("#%02X%02X%02X", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

-- ---------------------------------------------------------------------------
-- Contrast between tones (contrast.ts and foregroundTone in dynamic_color.ts)
-- ---------------------------------------------------------------------------

-- How far a ratio may miss, and what is added to a tone because colors are rounded for the screen.
local MISS, SAFE = 0.04, 0.4

local function ratioOfYs(one, two)
	return (max(one, two) + 5) / (min(one, two) + 5)
end

function Color.ToneRatio(one, two)
	return ratioOfYs(yOfTone(one), yOfTone(two))
end

-- The nearest lighter or darker tone with this contrast to the ground. White or black when there is none.
local function lighter(ground, ratio)
	local y = yOfTone(ground)
	local tone = toneOfY(ratio * (y + 5) - 5) + SAFE
	return tone > 100 and 100 or tone
end

local function darker(ground, ratio)
	local y = yOfTone(ground)
	local want = (y + 5) / ratio - 5
	if want < 0 and ratio - ratioOfYs(y, want) > MISS then
		return 0
	end
	return max(0, toneOfY(want) - SAFE)
end

-- The tone of something on a ground that has to reach this contrast, or comes as near to it as can be.
function Color.ToneOn(ground, ratio)
	local light, dark = lighter(ground, ratio), darker(ground, ratio)
	local lightRatio, darkRatio = Color.ToneRatio(light, ground), Color.ToneRatio(dark, ground)
	if floor(ground + 0.5) < 60 then
		local same = abs(lightRatio - darkRatio) < 0.1 and lightRatio < ratio and darkRatio < ratio
		return (lightRatio >= ratio or lightRatio >= darkRatio or same) and light or dark
	end
	return (darkRatio >= ratio or darkRatio >= lightRatio) and dark or light
end

-- WCAG contrast, 1 to 21.
function Color.Contrast(r1, g1, b1, r2, g2, b2)
	local one = (0.2126 * toLinear(r1) + 0.7152 * toLinear(g1) + 0.0722 * toLinear(b1)) / 100
	local two = (0.2126 * toLinear(r2) + 0.7152 * toLinear(g2) + 0.0722 * toLinear(b2)) / 100
	return (max(one, two) + 0.05) / (min(one, two) + 0.05)
end
