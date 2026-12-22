--[[-----------------------------------------------------------------------------
	A small surprise behind the version on the About page, after the one phones have there: three
	quick taps open a sky, and our logo held for a while takes you through the stars. What waits
	at the end is ours: the classes float by, and each one pops when it is clicked.
	A click beside them or Escape leaves. Nothing here is saved or written to the chat.
-----------------------------------------------------------------------------]]

local _, T = ...

local Controls, Media, Theme, Tween, Size, dp = T.Controls, T.Media, T.Theme, T.Tween, T.Size, T.dp
local ipairs, max, min, abs, floor, random = ipairs, math.max, math.min, math.abs, math.floor, math.random
local sin, cos, PI = math.sin, math.cos, math.pi

-- Clicks, and the seconds they may take together. A phone gives half a second, but a mouse is
-- slower than a thumb.
local TAPS, WITHIN = 3, 1
-- Seconds in which a click beside does not close it: many click on after the third time, or twice
-- on the last bubble.
local CALM = 0.6
-- STARS, WARP and SHAKE (in dp) are those of the phone: so many stars, up to so many times as
-- fast, and the logo trembles that far.
local STARS, WARP, SHAKE = 34, 10, 5
-- How deep into the sky a star moves in a second, and how many seconds of its way it draws.
local SPEED, TRAIL = 0.08, 0.05
-- In dp. FADE: stars are gone before the edge of the window, whose corners are round.
local LOGO, FADE, EDGE = 128, 48, 8
local BUBBLE, ICON = 64, 40
-- Turns of the bubbles around the middle in a second, and how far out they are, as a share of
-- the window.
local TURN, WIDE, HIGH = 0.02, 0.36, 0.34
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

local Egg = {}
T.Egg = Egg

local sky, logo, words, bubbles, stars, drift, warp, spread
-- Seconds since it opened, how fast the stars are (0 to 1), how far the bubbles came (0 to 1).
local clock, last, speed, out, landed, left = 0, 0, 0, 0, false, 0
local since = 0

-- ---------------------------------------------------------------------------
-- Stars
-- ---------------------------------------------------------------------------

local function paintStar(star)
	star:SetVertexColor(Theme.Color("onNight"))
end

-- depth: 1 is far away, 0 is here. None begins in the middle, where the name stands.
local function placeStar(star, depth)
	local angle, away = random() * 2 * PI, 0.4 + 0.6 * random()
	star.x, star.y, star.depth = cos(angle) * away, sin(angle) * away, depth
end

local function drawStars(passed)
	local halfWide, halfHigh = sky:GetWidth() / 2, sky:GetHeight() / 2
	local reach, pace = min(halfWide, halfHigh) * 0.6, SPEED * (1 + (WARP - 1) * speed)
	local edge, fade = dp(EDGE), dp(FADE)
	for _, star in ipairs(stars) do
		star.depth = star.depth - pace * passed
		local near = max(star.depth, 0.02)
		local x, y = star.x / near * reach, star.y / near * reach
		local room = min(halfWide - abs(x), halfHigh - abs(y)) - edge
		if star.depth <= 0.02 or room <= 0 then
			placeStar(star, 1)
			star:SetAlpha(0)
		else
			local from = near + pace * TRAIL
			local tailX, tailY = star.x / from * reach, star.y / from * reach
			-- A line without a length would not be drawn.
			if abs(x - tailX) + abs(y - tailY) < star.thick then
				tailX = x - star.thick
				tailY = y
			end
			star:SetStartPoint("CENTER", sky, tailX, tailY)
			star:SetEndPoint("CENTER", sky, x, y)
			star:SetAlpha(min(1, room / fade, (1 - star.depth) * 5))
		end
	end
end

-- ---------------------------------------------------------------------------
-- What lies on them
-- ---------------------------------------------------------------------------

local function placeBubbles()
	local wide, high = sky:GetWidth() * WIDE * out, sky:GetHeight() * HIGH * out
	for i, bubble in ipairs(bubbles) do
		local angle = ((i - 1) / #bubbles + clock * TURN) * 2 * PI
		bubble:SetPoint("CENTER", sky, "CENTER", floor(sin(angle) * wide + 0.5), floor(cos(angle) * high + 0.5))
	end
end

local function placeLogo()
	local shake = speed * dp(SHAKE)
	logo:SetPoint("CENTER", sky, "CENTER", floor((2 * random() - 1) * shake + 0.5), floor((2 * random() - 1) * shake + 0.5))
end

local function step(passed)
	clock = clock + passed
	drawStars(passed)
	if landed then
		placeBubbles()
	else
		placeLogo()
	end
end

local function placeWords()
	words:ClearAllPoints()
	if landed then
		words:SetPoint("CENTER", sky, "CENTER")
	else
		words:SetPoint("TOP", sky, "CENTER", 0, -dp(LOGO / 2 + 24))
	end
end

-- Back to the logo, as when it opens.
local function begin()
	landed, since = false, GetTime()
	warp:Snap(0)
	spread:Snap(0)
	for _, bubble in ipairs(bubbles) do
		bubble:Hide()
	end
	logo:Show()
	placeWords()
	placeLogo()
end

local function land()
	landed, left = true, #bubbles
	logo:Hide()
	placeWords()
	for _, bubble in ipairs(bubbles) do
		bubble.gone = false
		bubble.fade:Snap(1)
		bubble:Show()
	end
	warp:To(0)
	spread:To(1)
end

local function pop(bubble)
	if bubble.gone then
		return
	end
	bubble.gone = true
	bubble.fade:To(0)
end

local function popped(bubble, value)
	bubble:SetAlpha(value)
	if value == 0 and bubble.gone and bubble:IsShown() then
		bubble:Hide()
		left = left - 1
		if left == 0 then
			begin()
		end
	end
end

-- ---------------------------------------------------------------------------
-- Making it
-- ---------------------------------------------------------------------------

-- Our logo from the shapes it is made of, in the colors of the theme.
local function newLogo(parent)
	local button = CreateFrame("Button", nil, parent)
	local inner, disc = CreateFrame("Frame", nil, button), CreateFrame("Frame", nil, button)
	inner:SetPoint("BOTTOMRIGHT")
	disc:SetPoint("BOTTOMRIGHT")
	Controls.Shape(button, "nightContainer", 28)
	Controls.Shape(inner, "nightFill", 28)
	disc.circle = Controls.Circle(disc, "nightPrimary")
	disc.circle:SetPoint("CENTER")
	inner:SetFrameLevel(button:GetFrameLevel() + 1)
	disc:SetFrameLevel(button:GetFrameLevel() + 2)
	Size.Bind(button, function(self)
		self:SetSize(dp(LOGO), dp(LOGO))
		inner:SetSize(dp(LOGO * 0.8), dp(LOGO * 0.8))
		disc:SetSize(dp(LOGO * 0.6), dp(LOGO * 0.6))
		disc.circle:Across(dp(LOGO * 0.52))
	end)
	button:SetScript("OnMouseDown", function(_, key)
		if key == "LeftButton" then
			warp:To(1)
		end
	end)
	button:SetScript("OnMouseUp", function()
		if not landed then
			warp:To(0)
		end
	end)
	return button
end

local function newBubble(parent, class)
	local bubble = CreateFrame("Button", nil, parent)
	Controls.Shape(bubble, "nightContainer", BUBBLE / 2)
	Controls.Interactive(bubble, BUBBLE / 2, "onNight")
	local icon = bubble:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	Size.Bind(bubble, function(self)
		self:SetSize(2 * dp(BUBBLE / 2), 2 * dp(BUBBLE / 2))
		icon:SetSize(dp(ICON), dp(ICON))
		Media.Class(icon, class, dp(ICON))
	end)
	bubble.fade = Tween.New("appear", 1, function(value)
		popped(bubble, value)
	end)
	bubble:SetScript("OnClick", pop)
	bubble:Hide()
	return bubble
end

local function newWords(parent)
	local holder = CreateFrame("Frame", nil, parent)
	local name = Controls.Label(holder, "headlineMedium", "onNight", "TonalUI")
	local version = Controls.Label(holder, "bodyLarge", "onNightVariant", C_AddOns.GetAddOnMetadata("TonalUI", "Version") or "")
	name:SetPoint("TOP")
	version:SetPoint("TOP", name, "BOTTOM", 0, 0)
	Size.Bind(holder, function(self)
		version:SetPoint("TOP", name, "BOTTOM", 0, -dp(4))
		self:SetSize(name:GetStringWidth() + 1, name:GetStringHeight() + dp(4) + version:GetStringHeight())
	end)
	return holder
end

local function build()
	sky = Controls.Cover("TonalUIEgg")
	Controls.Shape(sky, "scrim", 28)
	sky.panel = CreateFrame("Frame", nil, sky)
	sky.panel:SetAllPoints(sky)
	stars = {}
	for i = 1, STARS do
		local star = sky:CreateLine(nil, "ARTWORK")
		star:SetTexture("Interface\\Buttons\\WHITE8X8")
		-- Every other one is a little closer.
		star.wide = i % 2 == 0 and 3 or 2
		Size.Bind(star, function(self)
			self.thick = dp(self.wide)
			self:SetThickness(self.thick)
		end)
		Theme.Bind(star, paintStar)
		stars[i] = star
	end
	logo, words, bubbles = newLogo(sky.panel), newWords(sky.panel), {}
	for i, class in ipairs(CLASSES) do
		bubbles[i] = newBubble(sky.panel, class)
	end
	warp = Tween.New("warp", 0, function(value)
		speed = value
		if value == 1 and not landed then
			land()
		end
	end)
	spread = Tween.New("enter", 0, function(value)
		out = value
		placeBubbles()
	end)
	-- A clock that starts over, so the stars never stand still while it is open.
	drift = Tween.New("drift", 0, function(value)
		local passed = (value - last) * Tween.KINDS.drift[1]
		last = value
		if passed > 0 then
			step(passed)
		end
		if value == 1 then
			last = 0
			drift:Snap(0)
			drift:To(1)
		end
	end)
	sky:SetScript("OnClick", function(self)
		if GetTime() - since > CALM then
			self:Hide()
		end
	end)
	sky:HookScript("OnHide", function()
		drift:Stop()
		warp:Snap(0)
		spread:Stop()
	end)
end

function Egg.Open()
	if not sky then
		build()
	end
	for _, star in ipairs(stars) do
		placeStar(star, 0.1 + 0.8 * random())
	end
	Controls.OpenCover(sky)
	begin()
	clock, last = 0, 0
	drift:Snap(0)
	drawStars(0)
	-- With less motion the sky stands still, and the logo leads straight to the end.
	if not T.Settings.Get("motion.reduce") then
		drift:To(1)
	end
end

-- For what opens it: call it on every click.
function Egg.Tapper()
	local taps = {}
	return function()
		local now = GetTime()
		taps[#taps + 1] = now
		if #taps > TAPS then
			table.remove(taps, 1)
		end
		if #taps == TAPS and now - taps[1] <= WITHIN then
			taps = {}
			Egg.Open()
		end
	end
end
