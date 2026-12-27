--[[-----------------------------------------------------------------------------
	The window, the small bar and the minimap button of LayerWeaver in our look. LayerWeaver
	hands over every part it makes (NS.setSkin in its UI/Theme.lua) and takes our colors for
	its texts, so nothing here follows what it shows. It keeps its own look without us.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Talk, Theme, L = T.HUD, T.Look, T.Talk, T.Theme, T.L
local pairs, ipairs, max, hooksecurefunc, CreateFrame = pairs, ipairs, math.max, hooksecurefunc, CreateFrame

-- Tops of the layer list and the options, bottom of the options. RIM, TRACK: the empty edge in the game's art for
-- buttons and the bar. BIG: from this size on a text is Medium. SMALL: Material's labelSmall.
local LIST, PAGE, FOOT, RIM, TRACK, BIG, SMALL = -238, -70, 30, 2, 4, 16, 11
local SIGN, ICON, BAR, THICK = 18, 24, 12, 14
-- MAIN leaves GAP above and below the swap button. LOW: small words stand high in a pill, signs low (measured
-- 2026-12-26). NEAR moves a heading to its rows. WIDER: room our font needs in the three small buttons.
local GAP, MAIN, LOW, NEAR, WIDER, END, LABEL = 8, -134, 1, 6, 8, 9, 22

-- What LayerWeaver calls its colors, and our role for each.
local ROLES = {
	accent = "nightPrimary",
	title = "nightPrimary",
	text = "onNight",
	gold = "onNight",
	dim = "onNightVariant",
	ok = "nightPrimary",
	warn = "nightYellow",
	danger = "nightDanger",
	info = "onNightVariant",
	off = "nightFaint",
}

-- The sign for what the swap button does, and its color on the small bar.
local ACTIONS = { swap = "swap_horiz", stop = "hourglass_top", joining = "hourglass_top", leave = "logout" }
local STATES = {
	swap = { "swap_horiz", "nightPrimary" },
	dry = { "swap_horiz", "nightDanger" },
	asking = { "hourglass_top", "nightYellow" },
	leave = { "logout", "onNight" },
}

local weaver
local tabs = {}

local function recolor()
	local colors = {}
	for name, role in pairs(ROLES) do
		colors[name] = { Theme.Color(role) }
	end
	weaver.themeRecolor(colors)
end

-- A place in a part, for a shape, which would count its scale for its own.
local function spotIn(frame, left, top, right, bottom)
	local spot = CreateFrame("Frame", nil, frame)
	spot:SetPoint("TOPLEFT", left, top)
	spot:SetPoint("BOTTOMRIGHT", right, bottom)
	return spot
end

local Dress = {}

function Dress.text(text)
	local size = Look.SizeOf(text)
	Look.Face(text, size >= BIG, max(size, SMALL))
end

-- LayerWeaver gives the name of the layer a larger font than the name of a dungeon.
function Dress.title(text)
	text.line:SetAlpha(0)
	hooksecurefunc(text, "SetFontObject", Dress.text)
end

function Dress.heading(heading)
	heading.art:SetAlpha(0)
	Look.Face(heading.Text, true)
	weaver.setColor(heading.Text, weaver.themeColors.accent)
	-- Without its art a heading in a list would belong to the rows above it as much as to its own.
	if heading:GetParent():GetParent():IsObjectType("ScrollFrame") then
		heading.Text:SetPoint("CENTER", 0, 1 - NEAR)
	end
end

function Dress.button(button)
	Look.Button(button, "nightLine", "onNight", Talk.WORDS, spotIn(button, RIM, 0, -RIM, 0))
	button.Text:ClearAllPoints()
	button.Text:SetPoint("CENTER", 0, -LOW)
end

function Dress.main(button)
	Look.Button(button, "nightPrimary", "night", 14, spotIn(button, RIM, 0, -RIM, 0))
	local words = button.Text
	local glyph = Look.Glyph(button, "swap_horiz", SIGN, "night")
	-- Sign and words together stand in the middle, and long words stay clear of the sign and the round ends.
	words:ClearAllPoints()
	words:SetPoint("CENTER", (SIGN + GAP) / 2, 0)
	words:SetWidth(button:GetWidth() - SIGN - GAP - button:GetHeight())
	local function follow()
		Look.SetIcon(glyph, ACTIONS[weaver.requestRole()] or "swap_horiz")
		glyph:SetPoint("RIGHT", words, "CENTER", -words:GetStringWidth() / 2 - GAP, LOW)
	end
	hooksecurefunc(words, "SetText", follow)
	button:HookScript("OnShow", follow)
	follow()
end

function Dress.check(box)
	Look.Check(box)
	Dress.text(box.Text)
	local light = box:GetHighlightTexture()
	if light then
		light:SetAlpha(0)
	end
end

-- The whole row can be clicked, so the light lies on all of it.
function Dress.row(box)
	box.wash:SetAlpha(0)
	local light = Look.Shape(box, "onNight", Talk.CARD, "HIGHLIGHT")
	light:SetAlpha(Look.HOVER)
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", box.wash)
	spot:SetPoint("BOTTOMRIGHT", box.wash)
	light:SetAllPoints(spot)
	Look.Press(box, light)
end

function Dress.stripe(stripe)
	stripe:SetAlpha(0)
end

function Dress.scroll(scroll)
	local bar = scroll.ScrollBar
	Look.ScrollBar(bar)
	-- Without the arrows the thumb runs as far as the list does.
	bar.Back:Hide()
	bar.Forward:Hide()
	bar.Track:SetPoint("TOP")
	bar.Track:SetPoint("BOTTOM")
end

function Dress.bar(bar)
	-- As wide as the cards below it.
	bar.FillArea:SetPoint("TOPLEFT", TRACK, 0)
	bar.FillArea:SetPoint("BOTTOMRIGHT", -TRACK, 0)
	Look.Bar(bar)
	-- The bar lies on the window itself, where the ground of our bars would not be seen.
	local spot = CreateFrame("Frame", nil, bar)
	spot:SetPoint("LEFT", bar.FillArea)
	spot:SetPoint("RIGHT", bar.FillArea)
	spot:SetHeight(THICK)
	Look.Shape(bar, "nightLine", THICK / 2, "BACKGROUND", 1):SetAllPoints(spot)
	Look.Face(bar.Text, false, SMALL)
	bar.Text:SetShadowOffset(1, -1)
end

function Dress.card(card)
	Look.Hide(card)
	Look.Shape(card, "night", Talk.CARD)
	-- Not the picture itself: the game's art for it has corners of its own, which stay when its file is changed.
	local mark = Look.Shape(card, "nightContainer", Talk.CARD, "BORDER")
	hooksecurefunc(card._mark, "SetShown", function(_, shown)
		mark:SetShown(shown)
	end)
	-- After a reload in a fight the window can be older than our look.
	mark:SetShown(card._mark:IsShown())
	Look.Press(card, Look.Light(card, Talk.CARD))
	local glyph = Look.Glyph(card, "swap_horiz", SIGN, "onNightVariant")
	glyph:SetPoint("CENTER", card._icon)
	hooksecurefunc(card._icon, "SetShown", function(_, shown)
		glyph:SetShown(shown)
	end)
	glyph:SetShown(card._icon:IsShown())
end

function Dress.tab(tab)
	tabs[#tabs + 1] = tab
end

function Dress.window(window)
	local C = T.Character
	Talk.Head(window)
	-- The large title is its second line. Both together stand beside the middle of the round picture.
	Talk.Title(window, Talk.ABOVE)
	Look.IconButton(window.CloseButton, "close", 16)
	local round = window.PortraitContainer
	round.portrait:SetAlpha(0)
	Look.Place(Look.Shape(round, "nightContainer", C.PORTRAIT / 2), C.PORTRAIT, C.PORTRAIT, round.portrait)
	Look.Glyph(round, "layers", ICON, "nightPrimary", true):SetPoint("CENTER", round.portrait)
	window._swapBtn:SetPoint("TOP", 0, MAIN)
	Talk.Panel(window._layers, C.EDGE, LIST, -C.EDGE, C.EDGE)
	Talk.Panel(window._options, C.EDGE, PAGE, -C.EDGE, FOOT)
	local guild, host = window._guildBtn, window._hostBtn
	local point, around, to, x, y = host:GetPoint()
	host:SetPoint(point, around, to, x + WIDER, y)
	host:SetWidth(host:GetWidth() - WIDER)
	guild:SetWidth(guild:GetWidth() + WIDER)
	for _, button in ipairs({ guild, host }) do
		button.Text:SetWidth(button:GetWidth() - GAP)
	end
	window._options.stats:SetPoint("BOTTOMLEFT", LABEL, 13)
	-- The rail of the character window, which asks for tabs the way the game keeps them.
	local holder = CreateFrame("Frame", nil, window)
	holder:SetFrameLevel(window:GetFrameLevel())
	holder.Tabs = tabs
	C.Rail({ ModeTabs = holder, Changed = T.Nothing }, { "layers", "settings" }, "Changed")
end

function Dress.minibar(bar)
	bar.NineSlice:SetAlpha(0)
	-- Room below it for the card and the shadow of the card.
	bar:SetFrameLevel(bar:GetFrameLevel() + 2)
	Look.Card(bar, BAR)
	local button = bar._actBtn
	Look.Press(bar, Look.Light(bar, BAR))
	button:SetPoint("RIGHT", -END, 0)
	button._icon:SetAlpha(0)
	button._glow:SetAlpha(0)
	Look.Press(button, Look.Light(button, button:GetHeight() / 2))
	local glyph = Look.Glyph(button, "swap_horiz", ICON, "nightPrimary")
	glyph:SetPoint("CENTER")
	weaver.miniBarDrawWith(function(_, state)
		local look = STATES[state] or STATES.swap
		Look.SetIcon(glyph, look[1])
		T.Controls.Paint(glyph, look[2])
	end)
end

function Dress.minimap(button)
	Look.Hide(button)
	local radius = button:GetHeight() / 2
	Look.Shape(button, "nightContainer", radius)
	Look.Press(button, Look.Light(button, radius))
	Look.Glyph(button, "layers", SIGN, "nightPrimary", true):SetPoint("CENTER")
end

HUD.Part(function()
	weaver = _G.LayerWeaver
	-- LayerWeaver 1.0.0 has no setSkin.
	if not T.Settings.Get("layerweaver.on") or not weaver or not weaver.setSkin then
		return
	end
	weaver.setSkin(function(kind, part)
		if Dress[kind] then
			T.SafeCall(Dress[kind], part)
		end
	end)
	recolor()
	T.Listen("ThemeChanged", recolor)
end)
