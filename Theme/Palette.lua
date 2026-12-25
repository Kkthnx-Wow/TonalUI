--[[-----------------------------------------------------------------------------
	The palette: every color in TonalUI, made from one seed color.
	Tones and chromas are Material's 2021 color spec (color_spec_2021.ts).
-----------------------------------------------------------------------------]]

local _, T = ...

local pairs, error, tostring = pairs, error, tostring
local Color = T.Color

-- role = { palette, tone in light, tone in dark }
local ROLES = {
	primary = { "primary", 40, 80 },
	onPrimary = { "primary", 100, 20 },
	primaryContainer = { "primary", 90, 30 },
	onPrimaryContainer = { "primary", 30, 90 },
	secondary = { "secondary", 40, 80 },
	onSecondary = { "secondary", 100, 20 },
	secondaryContainer = { "secondary", 90, 30 },
	onSecondaryContainer = { "secondary", 30, 90 },
	tertiary = { "tertiary", 40, 80 },
	onTertiary = { "tertiary", 100, 20 },
	tertiaryContainer = { "tertiary", 90, 30 },
	onTertiaryContainer = { "tertiary", 30, 90 },
	error = { "error", 40, 80 },
	onError = { "error", 100, 20 },
	-- Not from Material: at tone 80 red looks like the color of paladins.
	danger = { "error", 40, 62 },
	-- Lines drawn over the darkened game, light in both themes.
	onScrim = { "neutral", 90, 90 },
	-- On pictures such as spell icons, the same in both themes.
	pictureRing = { "primary", 80, 80 },
	pictureGlow = { "tertiary", 80, 80 },
	pictureFlash = { "error", 62, 62 },
	-- An empty slot on a card.
	pictureSlot = { "neutral", 82, 24 },
	-- The tooltip and the chat: the game's own texts in them are made for dark ground.
	night = { "neutral", 12, 12 },
	onNight = { "neutral", 90, 90 },
	onNightVariant = { "variant", 80, 80 },
	-- A panel or a button on dark ground.
	nightRaised = { "neutral", 20, 20 },
	nightFaint = { "neutral", 50, 50 },
	-- The edge of what lies empty on the world: the value of outline in the dark theme.
	nightEdge = { "variant", 60, 60 },
	nightLine = { "variant", 30, 30 },
	nightPrimary = { "primary", 80, 80 },
	nightContainer = { "primary", 30, 30 },
	-- What fills a bar with words on it. They stay readable over it and beside it.
	nightFill = { "primary", 40, 40 },
	nightDanger = { "error", 62, 62 },
	-- error and onError of the dark theme, for a badge on dark ground.
	nightError = { "error", 80, 80 },
	onNightError = { "error", 20, 20 },
	-- The letters and shapes on the buttons of a controller. Red and blue are as dark as they can be on an
	-- empty slot under the pointer (4.5:1): the lighter they are, the more they look pink and pale.
	nightGreen = { "green", 80, 80 },
	nightRed = { "error", 70, 70 },
	nightBlue = { "blue", 70, 70 },
	nightYellow = { "yellow", 84, 84 },
	nightTeal = { "teal", 80, 80 },
	nightPink = { "pink", 80, 80 },
	-- With red, yellow and green the five combo points, from the first to the last.
	nightOrange = { "orange", 74, 74 },
	nightLime = { "lime", 82, 82 },
	errorContainer = { "error", 90, 30 },
	onErrorContainer = { "error", 30, 90 },
	surface = { "neutral", 98, 6 },
	surfaceDim = { "neutral", 87, 6 },
	surfaceBright = { "neutral", 98, 24 },
	surfaceContainerLowest = { "neutral", 100, 4 },
	surfaceContainerLow = { "neutral", 96, 10 },
	surfaceContainer = { "neutral", 94, 12 },
	surfaceContainerHigh = { "neutral", 92, 17 },
	surfaceContainerHighest = { "neutral", 90, 22 },
	onSurface = { "neutral", 10, 90 },
	onSurfaceVariant = { "variant", 30, 80 },
	outline = { "variant", 50, 60 },
	outlineVariant = { "variant", 80, 30 },
	inverseSurface = { "neutral", 20, 90 },
	inverseOnSurface = { "neutral", 95, 20 },
	inversePrimary = { "primary", 80, 40 },
	scrim = { "neutral", 0, 0 },
	shadow = { "neutral", 0, 0 },
}

-- Below this chroma a seed has no hue worth building on, such as the white of priests.
local COLORLESS = 8

-- Hue and chroma of the signs on controller buttons; the red is that of errors. They say which button is
-- meant, so they are data like the other colors of the game and follow no seed. UNCONFIRMED: picked by eye,
-- because the game's own pictures of these buttons are grey.
local SIGNS = { green = { 145, 70 }, blue = { 255, 60 }, yellow = { 91, 64 }, teal = { 190, 48 }, pink = { 330, 60 },
	-- Between red and yellow, and between yellow and green, for combo points. UNCONFIRMED like the others.
	orange = { 57, 76 }, lime = { 118, 67 } }

local Theme = {}
T.Theme = Theme

function Theme.Build(r, g, b, dark)
	local hue, chroma = Color.ToHCT(r, g, b)
	local plain = chroma < COLORLESS
	local hues = { tertiary = plain and hue or (hue + 60) % 360, error = 25 }
	local chromas = { primary = plain and 12 or 36, secondary = plain and 8 or 16, tertiary = plain and 16 or 24, neutral = plain and 2 or 6, variant = plain and 2 or 8, error = 84 }
	for name, sign in pairs(SIGNS) do
		hues[name], chromas[name] = sign[1], sign[2]
	end
	local colors = {}
	for role, def in pairs(ROLES) do
		local palette = def[1]
		colors[role] = { Color.FromHCT(hues[palette] or hue, chromas[palette], def[dark and 3 or 2]) }
	end
	return colors
end

-- The class color of the player as "#RRGGBB".
function Theme.ClassColor()
	local _, class = UnitClass("player")
	local color = RAID_CLASS_COLORS[class]
	return color and Color.ToHex(color.r, color.g, color.b)
end

-- Makes everything from this color. The color first, so the theme does not pass through the old one.
function Theme.UseColor(hex)
	T.Settings.Set("theme.color", hex)
	T.Settings.Set("theme.seed", "custom")
end

local current, seed

-- Theme.Bind(object, fn): fn(object) runs now (or at login, if that is still to come) and
-- after every change of theme. See T.NewBinder.
local bind, repaint = T.NewBinder()
Theme.Bind = bind

-- Only the main color a seed would give, for swatches.
function Theme.Primary(r, g, b, dark)
	local hue, chroma = Color.ToHCT(r, g, b)
	return Color.FromHCT(hue, chroma < COLORLESS and 12 or 36, dark and 80 or 40)
end

function seed()
	if T.Settings.Get("theme.seed") == "custom" then
		return Color.FromHex(T.Settings.Get("theme.color"))
	end
	local _, class = UnitClass("player")
	local color = RAID_CLASS_COLORS[class]
	if color then
		return color.r, color.g, color.b
	end
	return Color.FromHex(T.Options.Get("theme.color").default)
end

function Theme.Apply()
	local r, g, b = seed()
	current = Theme.Build(r, g, b, T.Settings.Get("theme.dark"))
	repaint()
	T.Fire("ThemeChanged")
end

function Theme.Color(role)
	local color = current[role] or error("TonalUI: unknown color role: " .. tostring(role), 2)
	return color[1], color[2], color[3]
end

T.Listen("Ready", Theme.Apply)
T.Listen("ProfileChanged", Theme.Apply)
T.Listen("SettingChanged", function(key)
	if key == "theme.seed" or key == "theme.color" or key == "theme.dark" then
		Theme.Apply()
	end
end)
