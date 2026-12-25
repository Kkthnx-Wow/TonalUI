--[[-----------------------------------------------------------------------------
	The game's windows for keys: quick keybind, where you point at a button and press its key,
	and click casting, where a click on a unit card casts a spell.
	Only looks change. The game binds, saves and fills the list itself, and what it writes in
	green and red says whether a line is bound, so those colors stay.
	Tokens of Compose Material3 1.3.2: dialogs 28, cards 12, everything to press round.
-----------------------------------------------------------------------------]]

local _, T = ...

local Look, Media = T.Look, T.Media
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame

-- In the units of the windows. DIALOG, LINE, ICON: corners. RING: a chosen line.
local DIALOG, LINE, ICON, WORDS, TITLE, RING = 28, 8, 5, 12, 14, 2
-- Between two buttons.
local GAP = 8

local function place(frame, ...)
	frame:ClearAllPoints()
	frame:SetPoint(...)
end

-- ---------------------------------------------------------------------------
-- Quick keybind
-- ---------------------------------------------------------------------------

-- The three buttons are as wide as the words above them, which the game makes 400 wide.
local MIDDLE, SIDE = 168, 108
-- The game's title stood on the edge of the window. Ours stands inside, so the words begin lower.
local LOWER = -36

local function dressKeys()
	local window = _G.QuickKeybindFrame
	local title = window.Header.Text
	Look.Hide(window.BG)
	Look.Hide(window.Header)
	Look.Card(window, DIALOG, window.BG)
	place(title, "TOP", window, "TOP", 0, -14)
	Look.Words(title, "onNight", true, TITLE)
	place(window.InstructionText, "TOP", 0, LOWER)
	Look.Words(window.InstructionText, "onNight")
	Look.Words(window.CancelDescriptionText, "onNightVariant")
	Look.Words(window.OutputText, "nightPrimary", true)
	Look.Check(window.UseCharacterBindingsButton, window.UseCharacterBindingsButton.Text)
	local middle, okay, cancel = window.DefaultsButton, window.OkayButton, window.CancelButton
	middle:SetWidth(MIDDLE)
	okay:SetWidth(SIDE)
	cancel:SetWidth(SIDE)
	place(okay, "RIGHT", middle, "LEFT", -GAP, 0)
	place(cancel, "LEFT", middle, "RIGHT", GAP, 0)
	T.Talk.Main(okay)
	T.Talk.Side(middle)
	T.Talk.Side(cancel)
end

-- ---------------------------------------------------------------------------
-- Click casting
-- ---------------------------------------------------------------------------

-- What a line of the list is for (Blizzard_ClickBindingUI.lua:35-41, which keeps the names to itself).
local NEW = 5
-- From the side of a line to its icon, and how wide its words may get: the line is 381 wide and has a button
-- that deletes it at its other end. The game lets them run 430.
local INSET, WIDE = 6, 300

-- The upper edge of the list, from the lower edge of the window. The game has 535.
local LIST = 518

local pluses = {}

-- An empty line shows a plus. The game puts its own there again each time.
local function fillLine(line, data)
	local empty = data.elementType == NEW and not data.bindingInfo
	line.Icon:SetAlpha(empty and 0 or 1)
	pluses[line]:SetShown(empty)
	if not empty then
		-- After an empty line the game's border would come back.
		line.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
end

local function dressLine(line)
	local icon, delete = line.Icon, line.DeleteButton
	line.Background:SetAlpha(0)
	Look.Shape(line, "nightRaised", LINE):SetAllPoints(line)
	Look.Relight(line.FrameHighlight, LINE, line)
	line.EmptySlotIconHighlight:SetTexture(nil)
	place(icon, "LEFT", INSET, 0)
	Look.Picture(icon, line)
	-- Both say where a spell goes: around the whole line, and around its icon.
	Look.Reuse(line.NewOutline, "nightPrimary", LINE, line)
	Media.Ring(line.NewOutline, LINE, RING)
	Look.Reuse(line.IconHighlight, "nightPrimary", ICON, icon)
	T.Bars.Ring(line.IconHighlight, icon:GetWidth(), RING)
	for _, text in ipairs({ line.Name, line.BindingText }) do
		text:SetWidth(WIDE)
	end
	Look.Words(line.Name, "onNight", true)
	Look.Words(line.BindingText, "onNightVariant")
	place(delete, "RIGHT", -INSET, 0)
	Look.IconButton(delete, "close", 16)
	local plus = Look.Glyph(line, "add", 24, "nightPrimary")
	plus:SetPoint("CENTER", icon)
	pluses[line] = plus
	-- A click fills the line again without telling the list.
	hooksecurefunc(line, "Init", fillLine)
end

local function dressRow(row)
	if row.BindingText then
		dressLine(row)
	else
		Look.Words(row.Name, "nightPrimary", true)
	end
end

local function eachRow(row, data)
	if pluses[row] then
		fillLine(row, data)
	end
end

local chosen = {}

local function choose(button, isOpen)
	chosen[button]:SetShown(isOpen)
end

-- Opens the book of spells or the macros beside the window. The one that is open has a ground.
local function dressSource(button, icon)
	local isOpen = not button.UnselectedFrame:IsShown()
	button.Portrait:SetAlpha(0)
	button.Frame:SetAlpha(0)
	button.UnselectedFrame:SetAlpha(0)
	chosen[button] = Look.Shape(button, "nightContainer", button:GetHeight() / 2)
	chosen[button]:SetAllPoints(button)
	Look.Relight(button.Highlight, button:GetHeight() / 2, button)
	Look.Glyph(button, icon, 20, "onNight"):SetPoint("CENTER")
	choose(button, isOpen)
	hooksecurefunc(button, "SetSelectedState", choose)
end

-- The game's picture of a click on a health bar: left, right, top, bottom in an atlas of 487 by 228, and the crop
-- counts within the atlas. The rest of it is an empty ground with square corners.
local PIC_L, PIC_R, PIC_T, PIC_B, PIC_WIDE, PIC_HIGH = 20, 250, 50, 165, 487, 228

local function dressLesson(window)
	local C, picture = T.Character, window.Tutorial
	window.NineSlice:SetAlpha(0)
	Look.Hide(window, picture)
	Look.Card(window, C.RADIUS)
	T.Talk.Close(window)
	picture:SetTexCoord(PIC_L / PIC_WIDE, PIC_R / PIC_WIDE, PIC_T / PIC_HIGH, PIC_B / PIC_HIGH)
	picture:SetSize(PIC_R - PIC_L, PIC_B - PIC_T)
	-- Where it lay before the rest was cut off.
	place(picture, "TOPLEFT", 25, -71)
	local spot = CreateFrame("Frame", nil, window)
	spot:SetAllPoints(picture)
	Media.Fade(picture, spot)
	Look.Words(window.TitleContainer.TitleText, "onNight", true, 14)
	Look.Words(window.SummaryText, "onNight", true, 16)
	Look.Words(window.InfoText, "onNightVariant")
	Look.Words(window.AlternateText, "onNight")
	Look.Words(window.ThrallName, "onNight")
end

local function dressClicks()
	local window, C, Talk = _G.ClickBindingFrame, T.Character, T.Talk
	Talk.Head(window)
	Talk.Title(window, Talk.ABOVE)
	Look.IconButton(window.CloseButton, "close", 16)
	Look.Help(window.TutorialButton)
	-- The game hangs it outside, on the corner of a picture that is smaller here. It is 64 wide and must not
	-- take the clicks of the close button.
	place(window.TutorialButton, "CENTER", window.CloseButton, "CENTER", -28, 0)
	window.TutorialButton:SetHitRectInsets(20, 20, 20, 20)

	-- The menu above it lay partly under the list.
	local ground = window.ScrollBoxBackground
	ground:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 4, LIST)
	ground.NineSlice:SetAlpha(0)
	Look.Shape(ground, "night", C.PANEL):SetAllPoints(ground)
	Look.List(window.ScrollBox, dressRow, eachRow)
	Look.ScrollBar(window.ScrollBar)

	Look.Check(window.EnableMouseoverCastCheckbox)
	Look.Dropdown(window.MouseoverCastKeyDropdown)
	Look.Words(window.MouseoverCastKeyDropdown.Label, "onNightVariant")
	dressSource(window.PlayerSpellsPortrait, "auto_stories")
	dressSource(window.MacrosPortrait, "code")

	place(window.SaveButton, "BOTTOMRIGHT", -C.EDGE, C.EDGE)
	place(window.AddBindingButton, "RIGHT", window.SaveButton, "LEFT", -GAP, 0)
	place(window.ResetButton, "BOTTOMLEFT", C.EDGE, C.EDGE)
	Talk.Main(window.SaveButton)
	Talk.Side(window.AddBindingButton)
	Talk.Side(window.ResetButton)
	Look.Face(window.UnboundText)
	dressLesson(window.TutorialFrame)
end

-- ---------------------------------------------------------------------------

local function whenLoaded(name, frame, fn)
	if _G[frame] then
		T.SafeCall(fn)
	else
		EventUtil.ContinueOnAddOnLoaded(name, function()
			T.SafeCall(fn)
		end)
	end
end

T.HUD.Part(function()
	if T.Settings.Get("binding.on") and T.Character then
		whenLoaded("Blizzard_QuickKeybind", "QuickKeybindFrame", dressKeys)
		whenLoaded("Blizzard_ClickBindingUI", "ClickBindingFrame", dressClicks)
	end
end)
