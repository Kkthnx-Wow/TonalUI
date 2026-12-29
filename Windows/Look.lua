--[[-----------------------------------------------------------------------------
	The parts that the game's own windows share: card, buttons, bars, lists and texts. The
	windows stay the game's. Their pictures go see-through, so the game may set them again,
	and ours are drawn in the game's units, so they grow with the window.
	Nothing is written into the game's frames, and none of their functions are called.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local HUD, Bars, Controls, Media, Theme, Size = T.HUD, T.Bars, T.Controls, T.Media, T.Theme, T.Size
local ipairs, abs, floor, max, hooksecurefunc, CreateFrame = ipairs, math.abs, math.floor, math.max, hooksecurefunc, CreateFrame
local issecretvalue, select = issecretvalue, select

local Look = {}
T.Look = Look

-- The ring around a slot that is new or whose bag is pointed at, and the size of a quest sign.
local SIGN = 18
Look.NEW = 3

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- How strong the light under the pointer is, and what cannot be used. Both as in Material.
-- HELD: the light under the pointer and Material's 0.10 for pressed on top of it, as our own
-- controls show with their ripple.
local HOVER, HELD, DISABLED = 0.08, 0.18, Controls.DisabledContent
Look.HOVER, Look.HELD = HOVER, HELD
-- The ring in the color of the quality, and how strong the game's drawing in an empty slot is.
local RING, EMPTY = 2, 0.45
-- The height of a bar and of a box to tick, and the width of a scroll bar, in the game's units.
local BAR, BOX, THUMB = 14, 18, 4
-- The corners of a box to tick, and of a field, as in Material.
local CHECK, FIELD = 2, 4

-- ---------------------------------------------------------------------------
-- The game's pictures
-- ---------------------------------------------------------------------------

-- Makes the pictures of a frame see-through. Call it before adding ours.
function Look.Hide(frame, keep)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("Texture") and region ~= keep then
			region:SetAlpha(0)
		end
	end
end

-- The same for the frames inside it, such as those that only hold a line. The sign of a controller stays: Hints
-- puts ours in its place, unless the player wants those of the game.
function Look.HideInside(frame)
	for _, child in ipairs({ frame:GetChildren() }) do
		if not child.mappedButtonKey then
			Look.Hide(child)
		end
	end
end

-- Every text that lies on the frame itself.
function Look.EachText(frame, fn)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("FontString") then
			fn(region)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Shapes
-- ---------------------------------------------------------------------------

local function paintTexture(self)
	self:SetVertexColor(Theme.Color(self.role))
end

-- Any radius here is in the units of the frame.
function Look.Shape(frame, role, radius, layer, level)
	local shape = frame:CreateTexture(nil, layer or "BACKGROUND", nil, level)
	shape:SetAllPoints(frame)
	Media.Round(shape, radius)
	shape.role, shape.paint = role, paintTexture
	Theme.Bind(shape, paintTexture)
	return shape
end

-- A shape carries a scale for its corners, which would count for its size and place as well.
function Look.Place(shape, width, height, around, x, y)
	local scale = shape:GetScale()
	shape:ClearAllPoints()
	shape:SetPoint("CENTER", around, "CENTER", (x or 0) / scale, (y or 0) / scale)
	shape:SetSize(width / scale, height / scale)
end

-- Shows under the pointer by itself, on anything that takes the mouse.
function Look.Light(frame, radius, around)
	local light = Look.Shape(frame, "onNight", radius, "HIGHLIGHT")
	light:SetAllPoints(around or frame)
	light:SetAlpha(HOVER)
	return light
end

-- The light of a button is stronger while it is held down.
local lights = {}

local function press(button)
	if button:IsEnabled() then
		lights[button]:SetAlpha(HELD)
	end
end

local function letGo(button)
	lights[button]:SetAlpha(HOVER)
end

function Look.Press(button, light)
	lights[button] = light
	button:HookScript("OnMouseDown", press)
	button:HookScript("OnMouseUp", letGo)
	button:HookScript("OnHide", letGo)
end

-- One of the game's pictures that comes and goes with a state, drawn as a shape of ours.
local reused = {}

local function paintReused(texture)
	texture:SetVertexColor(Theme.Color(reused[texture]))
end

function Look.Reuse(texture, role, radius, around, alpha)
	Media.Round(texture, radius)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetBlendMode("BLEND")
	texture:ClearAllPoints()
	texture:SetAllPoints(around)
	texture:SetAlpha(alpha or 1)
	reused[texture] = role
	Theme.Bind(texture, paintReused)
end

-- The game's light under the pointer becomes ours.
function Look.Relight(texture, radius, around)
	Look.Reuse(texture, "onNight", radius, around, HOVER)
end

-- A tick or another small sign of the game, in our color.
local function paintSign(sign)
	sign:SetVertexColor(Theme.Color("nightPrimary"))
end

function Look.Sign(texture)
	texture:SetDesaturated(true)
	Theme.Bind(texture, paintSign)
end

-- ---------------------------------------------------------------------------
-- Pictures of items
-- ---------------------------------------------------------------------------

local function crop(picture)
	picture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

-- An icon with round corners, without the edge that is drawn into it.
function Look.Picture(picture, frame)
	crop(picture)
	local mask = Media.ClipIcon(picture, frame)
	if mask then
		mask:SetAllPoints(picture)
	end
end

local function paintTile(tile)
	tile:SetVertexColor(Theme.Color(tile.role))
end

local rings = {}

-- The color the game gives to quest items. Gameplay data, not a role.
Look.QUEST_R, Look.QUEST_G, Look.QUEST_B = 1, 0.82, 0

-- Call it after the game has filled the button. empty: it holds a drawing instead of an item.
function Look.RefreshItem(button, empty)
	local normal, border, ring = button:GetNormalTexture(), button.IconBorder, rings[button]
	-- The game colors both with three values, and the fourth is how see-through they are.
	if normal then
		normal:SetAlpha(0)
	end
	crop(button.icon)
	button.icon:SetAlpha(empty and EMPTY or 1)
	if ring then
		ring:SetShown(border:IsShown())
		local r, g, b = border:GetVertexColor()
		ring:SetVertexColor(r, g, b)
	end
	border:SetAlpha(0)
end

-- A color that says more than the quality does. It lasts until the button is filled again.
function Look.TintItem(button, r, g, b)
	rings[button]:SetVertexColor(r, g, b)
	rings[button]:Show()
end

-- The quality ring again, after the button changed size. width: of the ring, in the units of
-- the button; RING when not given.
function Look.ResizeItem(button, width)
	local ring = rings[button]
	if ring then
		Bars.Ring(ring, button:GetWidth(), width or RING)
	end
end

-- A button that holds an item. plain: the game shows no quality on it. role: of the empty slot, where the
-- button does not stand in a dark window of the game.
function Look.Item(button, plain, role)
	local tile = button:CreateTexture(nil, "BACKGROUND", nil, -1)
	tile:SetAllPoints(button)
	tile:SetTexture(Media.IconShape)
	tile.role = role or "nightBand"
	Theme.Bind(tile, paintTile)
	Media.ClipIcon(button.icon, button)
	Bars.Hover(button)
	local cooldown = button.Cooldown or button.cooldown
	if cooldown then
		cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.65)
	end
	-- The number lies on pictures of any color.
	local count = button.Count
	local _, size = count:GetFont()
	if size and size > 0 then
		Media.Font(count, Media.Medium, size, "OUTLINE")
	end
	if not plain then
		local ring = button:CreateTexture(nil, "OVERLAY", nil, 3)
		ring:SetAllPoints(button)
		Bars.Ring(ring, button:GetWidth(), RING)
		rings[button] = ring
	end
end

-- ---------------------------------------------------------------------------
-- Text and icons
-- ---------------------------------------------------------------------------

-- Our font in the size the game chose, because it measures many of these.
function Look.Face(text, medium, size)
	local _, now = text:GetFont()
	size = size or now
	if size and size > 0 then
		Media.Font(text, medium and Media.Medium or Media.Regular, size, "")
	end
	-- A new font leaves the shadow of the game's font on the text. Ours lies on a plain ground.
	text:SetShadowOffset(0, 0)
end

local roles = {}

local function paintWords(text)
	if roles[text] then
		text:SetTextColor(Theme.Color(roles[text]))
	end
end

function Look.Words(text, role, medium, size)
	Look.Face(text, medium, size)
	roles[text] = role
	Theme.Bind(text, paintWords)
end

-- The size the game gave a text, for one that gets our font.
function Look.SizeOf(text)
	local size = text and select(2, text:GetFont())
	return size and size > 0 and size or 12
end

-- The client can hand the name of a picture back in another case. A hidden name counts as another picture.
function Look.Shows(texture, atlas)
	local name = texture:GetAtlas()
	return not issecretvalue(name) and name ~= nil and name:lower() == atlas:lower()
end

-- What each slot of the game's bags and bank gets: a ring while the pointer is on the button of
-- its bag, and a sign for an item that starts a quest, which is returned.
function Look.SlotSigns(button)
	local bag = button.BagIndicator
	bag:SetBlendMode("BLEND")
	bag:ClearAllPoints()
	bag:SetAllPoints(button)
	bag:SetDrawLayer("OVERLAY", 4)
	Bars.Ring(bag, button:GetWidth(), Look.NEW)
	Theme.Bind(bag, Look.PaintPrimary)

	local sign = button:CreateFontString(nil, "OVERLAY")
	Media.Font(sign, Media.Medium, SIGN, "OUTLINE")
	sign:SetPoint("TOPLEFT", 4, -1)
	sign:SetTextColor(Look.QUEST_R, Look.QUEST_G, Look.QUEST_B)
	sign:SetText("!")
	return sign
end

function Look.PaintPrimary(texture)
	texture:SetVertexColor(Theme.Color("nightPrimary"))
end

-- The game's gold and white become ours. Any other color says something, so it stays.
function Look.Calm(text)
	local r, g, b = text:GetTextColor()
	-- A color can come from a class that may not be read.
	if issecretvalue(r) then
		return
	end
	local gold = abs(r - 1) < 0.02 and abs(g - 0.82) < 0.02 and b < 0.02
	local white = r > 0.99 and g > 0.99 and b > 0.99
	local ours = roles[text]
	if gold or white then
		roles[text] = gold and "onNightVariant" or "onNight"
	elseif ours then
		local or_, og, ob = Theme.Color(ours)
		if abs(r - or_) > 0.02 or abs(g - og) > 0.02 or abs(b - ob) > 0.02 then
			roles[text] = nil
		end
	end
	Theme.Bind(text, paintWords)
end

local function styleGlyph(self)
	local _, factor = Size.Screen()
	Media.Icon(self, self.icon, self.units / factor, self.filled)
end

local function paintGlyph(self)
	self:SetTextColor(Theme.Color(self.role))
end

-- units: its size in the units of the frame.
function Look.Glyph(frame, icon, units, role, filled)
	local glyph = frame:CreateFontString(nil, "OVERLAY")
	glyph:SetDrawLayer("OVERLAY", 7)
	glyph.icon, glyph.units, glyph.filled, glyph.role, glyph.paint = icon, units, filled, role, paintGlyph
	Size.Bind(glyph, styleGlyph)
	Theme.Bind(glyph, paintGlyph)
	return glyph
end

function Look.SetIcon(glyph, icon)
	if glyph.icon ~= icon then
		glyph.icon = icon
		styleGlyph(glyph)
	end
end

-- Buttons take their text color from a font object for each state.
local fonts = {}

local function paintFont(font)
	font:SetTextColor(Theme.Color(font.role))
end

function Look.Font(role, size)
	local id = "TonalUI" .. role .. size
	if not fonts[id] then
		local font = CreateFont(id)
		Media.Font(font, Media.Medium, size, "")
		font.role = role
		Theme.Bind(font, paintFont)
		fonts[id] = font
	end
	return fonts[id]
end

-- ---------------------------------------------------------------------------
-- Whole controls
-- ---------------------------------------------------------------------------

-- Sizes in dp grow with our scale, a window of the game does not: at 1.4 the question of a film, 84
-- high, was almost a pill. So the corners stay what they are at our normal scale.
local function corner(radius)
	return radius / T.Settings.Get("size.scale")
end

-- The shadow at level 3 as in Controls.Elevate: its smallest size, and its corners at full size.
local SHADOW, SHADOW_ROUND = 0.66, 28

-- Runs before the shape and the shadow draw themselves again, because the card was bound first.
local function fitCard(card)
	local radius = corner(card.radius)
	card.shape.radius = radius
	card.shadow.size = max(SHADOW, radius / SHADOW_ROUND)
end

-- Runs after fitCard, because the card was bound first. Like the corners, the line does not grow with our scale.
local function fitFocus(ring)
	ring.radius = ring.card.shape.radius
	Media.NearRing(ring, T.dp(ring.radius), T.dp(corner(RING)))
end

-- The game draws the frame of its questions below everything (DialogFrameGlowTemplate). Ours lies on the
-- edge of the card, so it has to lie above it. The game may move the question higher, which can take the glow
-- along and leaves only its level too low. The glow of the map lies above its window and stays there.
local function raiseFocus(layer)
	local glow, window = layer:GetParent():GetFrameStrata(), layer.window
	local strata, level = window:GetFrameStrata(), window:GetFrameLevel()
	if glow == "BACKGROUND" or glow == strata and layer:GetFrameLevel() <= level then
		layer:SetFrameStrata(strata)
		layer:SetFrameLevel(level + 1)
	end
end

local focused = {}

-- A ring along our card in place of the game's frame. It hangs on that frame, so the game shows it, hides
-- it and gives it the opacity that the player chose. The line is that of a focused text field in Material;
-- for a whole window the width is UNCONFIRMED, because the pinned sources name none.
-- Returns the frame that holds the ring, or nil without a controller: the game never shows its frame then.
function Look.FocusFrame(glow, card, window)
	if focused[glow] or not T.Pad.On() then
		return focused[glow]
	end
	Look.Hide(glow)
	local layer = HUD.Layer(glow)
	focused[glow] = layer
	layer:SetAllPoints(card)
	layer:SetFrameLevel(glow:GetFrameLevel())
	layer.window = window
	local ring = layer:CreateTexture(nil, "BORDER")
	ring:SetAllPoints(layer)
	ring.card, ring.role = card, "nightPrimary"
	Size.Bind(ring, fitFocus)
	Theme.Bind(ring, paintTexture)
	layer.ring = ring
	layer:SetScript("OnShow", raiseFocus)
	raiseFocus(layer)
	return layer
end

-- Finds the game's frame around the window that the controller is in (FocusEffects.lua:100). The window of the
-- master looter has a second one, which shows all the time with a controller (GroupLootFrame.lua:833). It
-- would say that this window is chosen, so only its picture goes.
local function focusWindow(window, card, spot)
	local root = window.FocusFrameParent and window[window.FocusFrameParent] or window
	local glow, second = root.FrameGlow, window.HighlightFrame
	if glow and glow.GlowTexture then
		Look.FocusFrame(glow, card, spot)
	end
	if second and second.GlowTexture then
		Look.Hide(second)
	end
end

-- The card behind a window, with its shadow. parent: where it hangs, if not on the window.
function Look.Card(window, radius, parent, role)
	local card = HUD.Layer(parent or window)
	card:SetAllPoints(window)
	card:SetFrameLevel(max(0, window:GetFrameLevel() - 1))
	card.radius, card.shape = radius, Controls.Shape(card, role or "night", corner(radius))
	HUD.Veil(card.shape)
	card.shadow = Controls.Elevate(card, 3, corner(radius))
	card.fit = fitCard
	focusWindow(window, card, window)
	-- window may be a frame of ours in the window itself, where the card has other sides.
	if parent and window:GetParent() == parent then
		focusWindow(parent, card, window)
	end
	return card
end

-- Buttons without scripts of their own, see OnUse.
local bare = {}

-- Runs fn(button) when a button of the game can be used again or no longer. Where the button has no script for that,
-- ours would be the only one. The game reads it when it puts the sign of a controller on the button
-- (GS/FrameReformUtility.lua:45-46) and goes on to what only it may do, such as destroying an item. So there we
-- follow the three functions that switch it.
function Look.OnUse(button, fn)
	if not bare[button] and button:GetScript("OnEnable") and button:GetScript("OnDisable") then
		button:HookScript("OnEnable", fn)
		button:HookScript("OnDisable", fn)
	else
		bare[button] = true
		hooksecurefunc(button, "Enable", fn)
		hooksecurefunc(button, "Disable", fn)
		hooksecurefunc(button, "SetEnabled", fn)
	end
end

local looks = {}

local function dim(button)
	looks[button]:SetAlpha(button:IsEnabled() and 1 or DISABLED)
end

-- Fades one part of a button while it cannot be used.
local function follow(button, part)
	looks[button] = part
	Look.OnUse(button, dim)
	dim(button)
end

-- A button that only holds an icon.
function Look.IconButton(button, icon, units, radius)
	Look.Hide(button)
	Look.Press(button, Look.Light(button, radius or button:GetHeight() / 2))
	local glyph = Look.Glyph(button, icon, units, "onNightVariant")
	glyph:SetPoint("CENTER")
	follow(button, glyph)
	return glyph
end

-- Button with words -> the light on it, and the color of its ground while it can be used.
local faces, grounds = {}, {}
-- Those that lose their ground while they cannot be used.
local plain = {}

-- Faded, a filled ground swallowed the words (auction house, 2026-12-22). Without use every button
-- has the same faint ground, whatever its color was.
local function ground(button)
	local usable = button:IsEnabled()
	Controls.Paint(looks[button], usable and grounds[button] or "onNight", usable and 1 or plain[button] and 0 or Controls.DisabledContainer)
end

-- For a button that still says something without use: its faint ground looks like that of a quiet button.
function Look.Plain(button)
	plain[button] = true
	ground(button)
end

-- The role of its ground, or nil for a button that is not ours.
function Look.GroundOf(button)
	return grounds[button]
end

-- For a button whose scripts the game set again after us, which may have taken ours off. The functions of a button
-- without scripts are still followed.
function Look.Rehook(button)
	if grounds[button] and not bare[button] then
		button:HookScript("OnEnable", ground)
		button:HookScript("OnDisable", ground)
	end
end

-- A button with words. size: that of the words. around: what its ground covers, if not the button.
function Look.Button(button, role, words, size, around)
	local shape = looks[button]
	if not shape then
		local radius = button:GetHeight() / 2
		Look.Hide(button)
		shape = Look.Shape(button, role, radius)
		shape:SetAllPoints(around or button)
		faces[button] = Look.Light(button, radius, around)
		Look.Press(button, faces[button])
		looks[button] = shape
		Look.OnUse(button, ground)
	end
	grounds[button] = role
	ground(button)
	-- The light has the color of the words, or it would not show on a filled button.
	Controls.Paint(faces[button], words)
	button:SetNormalFontObject(Look.Font(words, size))
	button:SetHighlightFontObject(Look.Font(words, size))
	button:SetDisabledFontObject(Look.Font("nightFaint", size))
end

-- Shares a row between two buttons with words, so that both have the same air around theirs. Only right once the
-- fonts are read, so it is done again whenever the window opens.
function Look.Share(left, right, room)
	local more = left:GetFontString():GetStringWidth() - right:GetFontString():GetStringWidth()
	local wide = floor((room + more) / 2 + 0.5)
	left:SetWidth(wide)
	right:SetWidth(room - wide)
end

-- The button of the talents and of the legacy tree, 164 wide. With a controller a sign stands beside its words, which
-- did not fit in French and Russian.
function Look.Apply(button)
	Look.Button(button, "nightPrimary", "night", 12)
	-- The yellow light around it says the same as its color.
	Look.HideInside(button)
	if T.Pad.On() then
		button:SetWidth(200)
	end
end

-- Whole pictures: a line as thick as its corner fills a stretched one. Their box is 18 of 20.
function Look.DrawBox(box, button, role, file)
	if box then
		Look.Reuse(box, role, CHECK, button)
		box:SetTexture(file)
		box:ClearTextureSlice()
		box:SetScale(1)
		Look.Place(box, BOX * 20 / 18, BOX * 20 / 18, button)
	end
end

-- A box to tick, with its label. Ticked it is filled, with the tick cut out.
-- label: its words, when they are not on the box itself.
function Look.Check(button, label)
	label = label or button.Label
	for _, box in ipairs({ button:GetNormalTexture(), button:GetPushedTexture() }) do
		Look.DrawBox(box, button, "onNightVariant", Media.MenuBox)
	end
	Look.DrawBox(button:GetCheckedTexture(), button, "nightPrimary", Media.MenuTicked)
	Look.DrawBox(button:GetDisabledCheckedTexture(), button, "nightFaint", Media.MenuTicked)
	if label then
		Look.Face(label)
		Look.Calm(label)
	end
end

local function dimBox(button)
	local alpha = button:IsEnabled() and 1 or DISABLED
	button:GetNormalTexture():SetAlpha(alpha)
	button:GetCheckedTexture():SetAlpha(alpha)
end

-- The same with a round light under the pointer, for a box that can be out of use without a tick.
-- The light is as high as the game's button: Material's 40 is more than a row of the game has.
function Look.Tick(button, label)
	Look.Check(button, label)
	local light, radius = button:GetHighlightTexture(), button:GetHeight() / 2
	if light then
		Look.Relight(light, radius, button)
	else
		-- SettingsCheckboxTemplate has none.
		Look.Light(button, radius)
	end
	Look.OnUse(button, dimBox)
	dimBox(button)
end

local rings = {}

local function showRing(box)
	rings[box]:Show()
end

local function hideRing(box)
	rings[box]:Hide()
end

-- A line around a box while the player writes in it.
function Look.FocusRing(box, radius, around)
	local ring = Look.Shape(box, "nightPrimary", radius, "BORDER")
	Media.Ring(ring, radius, RING)
	ring:SetAllPoints(around or box)
	-- HasFocus() can answer with a secret value (seen in the game 2026-12-24), so the two events tell.
	local focus = box:HasFocus()
	ring:SetShown(not issecretvalue(focus) and focus)
	rings[box] = ring
	box:HookScript("OnEditFocusGained", showRing)
	box:HookScript("OnEditFocusLost", hideRing)
end

-- A box to write in. left, right: how far our shape reaches past it. reach: above and below, 4
-- when not given.
function Look.Field(box, left, right, reach)
	reach = reach or 4
	Look.Hide(box)
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", -left, reach)
	spot:SetPoint("BOTTOMRIGHT", right, -reach)
	Look.Shape(box, "nightRaised", FIELD):SetAllPoints(spot)
	Look.FocusRing(box, FIELD, spot)
	Look.Face(box)
	box:SetTextColor(Theme.Color("onNight"))
end

-- The game's box to search in. It colors its own signs again and again, so they lose their picture.
function Look.Search(box, high, size)
	box.searchIcon:SetTexture(nil)
	Look.Hide(box)
	Look.Shape(box, "nightRaised", high / 2)
	Look.FocusRing(box, high / 2)
	Look.Glyph(box, "search", 16, "onNightVariant"):SetPoint("CENTER", box, "LEFT", high / 2 + 2, 0)
	box:SetTextInsets(high + 4, high, 0, 0)
	Look.Words(box, "onNight", false, size)
	local hint = box.Instructions
	hint:ClearAllPoints()
	hint:SetPoint("LEFT", high + 4, 0)
	hint:SetPoint("RIGHT", -high, 0)
	Look.Words(hint, "onNightVariant", false, size)
	local clear = box.clearButton
	clear.Icon:SetTexture(nil)
	clear:SetSize(high, high)
	clear:ClearAllPoints()
	clear:SetPoint("RIGHT")
	Look.IconButton(clear, "close", 14)
end

local function colorMenu(button)
	roles[button.Text] = button:IsEnabled() and "onNight" or "nightFaint"
	paintWords(button.Text)
end

-- keep: a picture of the menu that says something, such as the name of a language. Returns our arrow.
function Look.Dropdown(button, keep)
	Look.Hide(button, keep)
	Look.Shape(button, "nightRaised", FIELD)
	Look.Press(button, Look.Light(button, FIELD))
	Look.Words(button.Text, "onNight")
	local arrow = Look.Glyph(button, "arrow_drop_down", 18, "onNightVariant")
	arrow:SetPoint("RIGHT", -4, 0)
	-- The game colors the words of some menus again with every change of their state.
	if button.OnButtonStateChanged then
		hooksecurefunc(button, "OnButtonStateChanged", colorMenu)
		colorMenu(button)
		follow(button, arrow)
	end
	return arrow
end

-- A menu with a button on each side that steps through it (Blizzard_Settings_Shared).
function Look.StepMenu(control, keep)
	Look.Dropdown(control.Dropdown, keep)
	Look.IconButton(control.DecrementButton, "remove", 18)
	Look.IconButton(control.IncrementButton, "add", 18)
end

-- The game's slider with an arrow on each side (MinimalSliderWithSteppersTemplate). It is 19 high,
-- too low for Material's track of 16 and handle of 44. So both are smaller, as in the chat
-- settings, and the track has no gap at the handle.
local TRACK, HANDLE_W, HANDLE_H, STEPPER = 8, 4, 18, 20
local STEP_TEXTS = { "LeftText", "RightText", "TopText", "MinText", "MaxText" }
local sliders = {}

local function refreshSteps(steps)
	local parts, usable = sliders[steps], steps.Slider:IsEnabled()
	steps.Slider.Thumb:SetAlpha(0)
	Controls.Paint(parts.track, usable and "nightBand" or "onNight", usable and 1 or Controls.DisabledContainer)
	Controls.Paint(parts.filled, usable and "nightPrimary" or "onNight", usable and 1 or DISABLED)
	Controls.Paint(parts.handle, usable and "nightPrimary" or "onNight", usable and 1 or DISABLED)
	for _, key in ipairs(STEP_TEXTS) do
		local text = steps[key]
		if text then
			-- The game colors these through their vertices, which would tint our color.
			text:SetVertexColor(1, 1, 1)
			roles[text] = usable and "onNightVariant" or "nightFaint"
			paintWords(text)
		end
	end
end

local function sliderPart(slider, role, radius, level)
	local spot = CreateFrame("Frame", nil, slider)
	local shape = Look.Shape(slider, role, radius, "ARTWORK", level)
	shape:SetAllPoints(spot)
	return shape, spot
end

local function stepper(button, icon)
	Look.Hide(button)
	local spot = CreateFrame("Frame", nil, button)
	spot:SetSize(STEPPER, STEPPER)
	spot:SetPoint("CENTER")
	Look.Press(button, Look.Light(button, STEPPER / 2, spot))
	-- The game fades the whole button at the ends of the slider.
	Look.Glyph(button, icon, 18, "onNightVariant"):SetPoint("CENTER")
end

function Look.Steps(steps)
	local slider, parts, spot = steps.Slider, {}, nil
	local thumb = slider.Thumb
	Look.Hide(slider)
	parts.track, spot = sliderPart(slider, "nightBand", TRACK / 2, 1)
	spot:SetHeight(TRACK)
	spot:SetPoint("LEFT")
	spot:SetPoint("RIGHT")
	parts.filled, spot = sliderPart(slider, "nightPrimary", TRACK / 2, 2)
	spot:SetHeight(TRACK)
	spot:SetPoint("LEFT")
	spot:SetPoint("RIGHT", thumb, "CENTER")
	parts.handle, spot = sliderPart(slider, "nightPrimary", HANDLE_W / 2, 3)
	spot:SetSize(HANDLE_W, HANDLE_H)
	spot:SetPoint("CENTER", thumb, "CENTER")
	stepper(steps.Back, "chevron_left")
	stepper(steps.Forward, "chevron_right")
	for _, key in ipairs(STEP_TEXTS) do
		if steps[key] then
			Look.Words(steps[key], "onNightVariant")
		end
	end
	sliders[steps] = parts
	hooksecurefunc(steps, "SetEnabled", refreshSteps)
	refreshSteps(steps)
end

-- The game's small tab (MinimalTabTemplate). The open one stands on a pill, as in the other windows.
local TAB = 22
local pills = {}

local function refreshTab(tab)
	local open = Look.Shows(tab.Left, "Options_Tab_Active_Left")
	pills[tab]:SetShown(open)
	Look.Words(tab.Text, open and "onNight" or "onNightVariant", true)
end

function Look.Tab(tab)
	Look.Hide(tab)
	-- The words stand at the lower edge of the tab.
	local spot = CreateFrame("Frame", nil, tab)
	spot:SetPoint("BOTTOMLEFT", 2, 0)
	spot:SetPoint("BOTTOMRIGHT", -2, 0)
	spot:SetHeight(TAB)
	pills[tab] = Look.Shape(tab, "nightContainer", TAB / 2)
	pills[tab]:SetAllPoints(spot)
	Look.Press(tab, Look.Light(tab, TAB / 2, spot))
	hooksecurefunc(tab, "OnSelected", refreshTab)
	tab:HookScript("OnEnter", refreshTab)
	tab:HookScript("OnLeave", refreshTab)
	refreshTab(tab)
end

-- The game's field with a color (ColorSwatchTemplate). The color is the player's, so it stays.
local SWATCH = 18
local swatches = {}

local function refreshSwatch(swatch)
	local r, g, b = swatch.Color:GetVertexColor()
	swatches[swatch]:SetVertexColor(r, g, b)
end

function Look.Swatch(swatch)
	Look.Hide(swatch)
	local spot = CreateFrame("Frame", nil, swatch)
	spot:SetSize(SWATCH, SWATCH)
	spot:SetPoint("CENTER")
	local color = swatch:CreateTexture(nil, "ARTWORK")
	Media.Round(color, FIELD)
	color:SetAllPoints(spot)
	swatches[swatch] = color
	-- A dark color would not show on a dark card without its edge.
	local ring = Look.Shape(swatch, "onNightVariant", FIELD, "OVERLAY")
	Media.Ring(ring, FIELD, 1)
	ring:SetAllPoints(spot)
	Look.Light(swatch, FIELD, spot)
	for _, name in ipairs({ "SetColor", "SetColorRGB" }) do
		if swatch[name] then
			hooksecurefunc(swatch, name, refreshSwatch)
		end
	end
	refreshSwatch(swatch)
end

-- A heading that opens and folds what is under it. open: whether it is open now. text: its words, if
-- not in button.Text. ground, role: the colors of the heading and of its words.
local folds = {}

function Look.Fold(button, open, text, ground, role)
	local sign = folds[button]
	if not sign then
		Look.Hide(button)
		Look.Shape(button, ground or "nightRaised", 8)
		Look.Press(button, Look.Light(button, 8))
		sign = Look.Glyph(button, "keyboard_arrow_down", 18, "onNightVariant")
		sign:SetPoint("RIGHT", -8, 0)
		folds[button] = sign
	end
	Look.Words(text or button.Text, role or "onNight", true)
	Look.SetIcon(sign, open and "keyboard_arrow_down" or "chevron_right")
end

-- The game's round help button (MainHelpPlateButton): 64 wide with a sign of 46. HELP is our light, as
-- high as a close button.
local HELP = 24

function Look.Help(button)
	-- The game lets these two pulse through their alpha, so they lose their picture instead.
	button.BigIPulse:SetTexture(nil)
	button.RingPulse:SetTexture(nil)
	Look.Hide(button)
	local spot = CreateFrame("Frame", nil, button)
	spot:SetSize(HELP, HELP)
	spot:SetPoint("CENTER")
	Look.Press(button, Look.Light(button, HELP / 2, spot))
	Look.Glyph(button, "help", 18, "onNightVariant"):SetPoint("CENTER")
end

function Look.ScrollBar(bar)
	Look.Hide(bar.Track)
	for _, stepper in ipairs({ bar.Back, bar.Forward }) do
		Look.Hide(stepper)
	end
	local thumb = bar.Track.Thumb
	Look.Hide(thumb)
	local shape = Look.Shape(thumb, "nightLine", THUMB / 2, "ARTWORK")
	shape:ClearAllPoints()
	shape:SetPoint("TOP")
	shape:SetPoint("BOTTOM")
	shape:SetWidth(THUMB / shape:GetScale())
	Look.Light(thumb, THUMB / 2, shape):SetAlpha(0.5)
end

-- The game's progress bar keeps filling itself. It sets its picture again for some of them.
-- White ones take our color. Any other color of the game says something, so it stays, and
-- the game may give it after the bar is dressed.
local painted = {}

local function paintFill(fill)
	local r, g, b = fill:GetVertexColor()
	local last = painted[fill]
	local ours = last and abs(r - last[1]) < 0.02 and abs(g - last[2]) < 0.02 and abs(b - last[3]) < 0.02
	if ours or r > 0.99 and g > 0.99 and b > 0.99 then
		last = last or {}
		last[1], last[2], last[3] = Theme.Color("nightFill")
		painted[fill] = last
		fill:SetVertexColor(last[1], last[2], last[3])
	end
end

local function refill(bar)
	local fill = bar.Fill
	if fill:GetAtlas() then
		fill:SetTexture(WHITE)
		fill:SetHeight(BAR)
	end
	paintFill(fill)
end

function Look.Bar(bar)
	if looks[bar] then
		return
	end
	local fill = bar.Fill
	Look.Hide(bar, fill)
	local track = Look.Shape(bar, "night", BAR / 2)
	track:ClearAllPoints()
	track:SetPoint("LEFT", bar.FillArea, "LEFT")
	track:SetPoint("RIGHT", bar.FillArea, "RIGHT")
	track:SetHeight(BAR / track:GetScale())
	looks[bar] = track
	if bar.Mask then
		fill:RemoveMaskTexture(bar.Mask)
	end
	local mask = Media.Clip(fill, bar)
	if mask then
		mask:ClearAllPoints()
		mask:SetAllPoints(track)
		Media.Round(mask, BAR / 2)
	end
	Look.Words(bar.Text, "onNight")
	-- The game's own colors for a standing are lighter than ours.
	bar.Text:SetShadowColor(0, 0, 0, 0.8)
	bar.Text:SetShadowOffset(1, -1)
	refill(bar)
	Theme.Bind(fill, paintFill)
	hooksecurefunc(bar, "SetFillPercent", refill)
end

-- Rows that lie under each other as one card: the first has round corners above, the last below.
-- The shape of each reaches past its row, and what is too much is cut off.
-- gap: the room above the shape inside the row, for the first one.
local segments = {}

local function segment(row, role, radius, gap)
	local clip = CreateFrame("Frame", nil, row)
	clip:SetPoint("TOPLEFT", 0, -gap)
	clip:SetPoint("BOTTOMRIGHT")
	clip:SetClipsChildren(true)
	clip:SetFrameLevel(max(0, row:GetFrameLevel() - 1))
	local body = CreateFrame("Frame", nil, clip)
	body:SetFrameLevel(clip:GetFrameLevel())
	Look.Shape(body, role, radius)
	segments[row] = { body = body, radius = radius }
end

-- isFirst, isLast: which ends of the card this row holds.
function Look.Segment(row, role, radius, gap, isFirst, isLast)
	if not segments[row] then
		segment(row, role, radius, gap)
	end
	local body, over = segments[row].body, segments[row].radius
	body:SetPoint("TOPLEFT", 0, isFirst and 0 or over)
	body:SetPoint("BOTTOMRIGHT", 0, isLast and 0 or -over)
end

-- Every row of a list that the game reuses. first: called once for each, each: every time it
-- is filled, with what the game filled it with and the list. A row that fails is reported, and the
-- others still get their look.
function Look.List(box, first, each)
	local known = {}
	local function dress(row, data)
		if not known[row] then
			known[row] = true
			T.SafeCall(first, row)
		end
		if each then
			T.SafeCall(each, row, data, box)
		end
	end
	box:ForEachFrame(function(row, data)
		dress(row, data)
	end)
	ScrollUtil.AddInitializedFrameCallback(box, function(_, row, data)
		dress(row, data)
	end, known)
end

-- A page of the game with a list and its scroll bar.
function Look.Rows(pane, first, each)
	Look.HideInside(pane.ScrollBox)
	Look.ScrollBar(pane.ScrollBar)
	Look.List(pane.ScrollBox, first, each)
end
