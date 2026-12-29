--[[-----------------------------------------------------------------------------
	The game's menus: those of a right-click on a player and those that drop from a list.
	The game makes the rows anew for each menu and each click, out of parts it lends to other
	menus afterwards. So ours are set right after the game made a part, and nothing is kept.
	A row stays as high as the game makes it: Material's 48 would push long menus off the screen.
	Sizes and colors: MenuTokens.kt and ListTokens.kt in Compose Material3 1.3.2.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme, Controls = T.HUD, T.Look, T.Media, T.Theme, T.Controls
local ipairs, pairs, floor, rawget, wipe, hooksecurefunc, CreateFrame = ipairs, pairs, math.floor, rawget, wipe, hooksecurefunc, CreateFrame

-- In the game's units. SIGN: a box, a dot or an arrow. GAP: from there to the words.
local RADIUS, SIGN, GAP = 4, 16, 8
-- How much more room the game leaves below the rows than above them, for the shadow it draws.
local BELOW = 7

-- The words of a menu may only take a font object: the game refuses SetFont on what it lends
-- (seen 2026-12-21). It keeps the color it finds now for the time a row is usable.
local function face(text)
	text:SetFontObject(Look.Font("onNight", floor(Look.SizeOf(text) + 0.5)))
	text:SetTextColor(Theme.Color("onNight"))
	text:SetShadowOffset(0, 0)
end

local cards = {}

local function newCard(menu)
	local spot = CreateFrame("Frame", nil, menu)
	spot.card = HUD.Layer(menu)
	spot.card:SetAllPoints(spot)
	-- Solid, whatever the player chose for cards: a menu lies over other words.
	spot.card.shape = Controls.Shape(spot.card, "nightRaised", RADIUS)
	spot.shadow = Controls.Elevate(spot.card, 2, RADIUS)
	-- Read past the game's stand-in table, which would keep what we read.
	Look.ScrollBar(rawget(menu, "ScrollBar"))
	local glow = rawget(menu, "FrameGlow")
	spot.focus = glow and Look.FocusFrame(glow, spot.card, menu)
	cards[menu] = spot
	return spot
end

local function dressMenu(menu, below)
	Look.Hide(menu)
	local spot = cards[menu] or newCard(menu)
	spot:SetPoint("TOPLEFT")
	spot:SetPoint("BOTTOMRIGHT", 0, below)
	-- The game resets the level of a menu it lends again, but not that of our frames: left alone,
	-- they climb above the rows.
	local level = menu:GetFrameLevel()
	spot.card:SetFrameLevel(level + 1)
	spot.shadow:SetFrameLevel(level)
	-- Above the card and below the rows, which lie 20 above the menu (Menu.lua:1188).
	if spot.focus then
		spot.focus:SetFrameLevel(level + 2)
	end
	-- A long menu scrolls: its rows then lie in this box, only one level above the menu, and our card
	-- would cover them (Menu.lua:1793).
	rawget(menu, "ScrollBox"):SetFrameLevel(level + 3)
end

local function sign(texture, file, role)
	texture:SetTexture(file)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetVertexColor(Theme.Color(role))
	texture:SetSize(SIGN, SIGN)
end

-- What the game picks by a second picture is one of ours that shows both.
local function dressChoice(row, text, on, off)
	local box, tick, words = row.leftTexture1, row.leftTexture2, row.fontString
	sign(box, tick and on or off, tick and "nightPrimary" or "onNightVariant")
	box:ClearAllPoints()
	box:SetPoint("LEFT")
	if tick then
		tick:SetTexture(nil)
	end
	face(words)
	words:SetTextToFit(text)
	words:ClearAllPoints()
	words:SetPoint("LEFT", box, "RIGHT", GAP, 0)
end

-- Frames that hold a heading or a text. The game colors them after making them.
local texts = {}

local function calm(text)
	local r, g, b = text:GetTextColor()
	if r > 0.99 and g > 0.8 and g < 0.84 and b < 0.02 then
		text:SetTextColor(Theme.Color("onNightVariant"))
	end
end

local function finish()
	for _, frame in ipairs(texts) do
		Look.EachText(frame, calm)
	end
	wipe(texts)
end

local function dressRows(variants)
	hooksecurefunc(variants, "CreateCheckbox", function(text, row)
		dressChoice(row, text, Media.MenuTicked, Media.MenuBox)
	end)
	hooksecurefunc(variants, "CreateRadio", function(text, row)
		dressChoice(row, text, Media.MenuDot, Media.MenuRing)
	end)
	hooksecurefunc(variants, "CreateFontString", function(row)
		Look.EachText(row, face)
		if row:GetObjectType() == "Frame" then
			texts[#texts + 1] = row
		end
	end)
	hooksecurefunc(variants, "CreateSubmenuArrow", function(row)
		sign(row.arrow, Media.MenuArrow, "onNightVariant")
	end)
	-- As high as the game's, which is the room around it, with a thin line in the middle.
	hooksecurefunc(variants, "CreateDivider", function(row)
		for _, line in ipairs({ row:GetRegions() }) do
			line:SetTexture(Media.MenuLine)
			line:SetVertexColor(Theme.Color("nightLine"))
		end
	end)
	hooksecurefunc(variants, "CreateHighlight", function(row)
		local r, g, b = Theme.Color("onNight")
		row.highlight:SetBlendMode("BLEND")
		-- The game sets how strong it shows, so ours is in the color.
		row.highlight:SetColorTexture(r, g, b, Look.HOVER)
	end)
end

HUD.Part(function()
	local variants = _G.MenuVariants
	if not (T.Settings.Get("menus.on") and variants and _G.MenuStyle1Mixin) then
		return
	end
	dressRows(variants)
	for name, below in pairs({ MenuStyle1Mixin = BELOW, MenuStyle2Mixin = 0 }) do
		local style = _G[name]
		if style then
			hooksecurefunc(style, "Generate", function(menu)
				dressMenu(menu, below)
			end)
			-- The game asks for this once all rows are made, each time.
			hooksecurefunc(style, "GetChildExtentPadding", finish)
		end
	end
end)
