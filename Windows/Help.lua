--[[-----------------------------------------------------------------------------
	The game's help window, the card that says support has answered, and the bubble that points
	at a help button the first time a window opens.
	The help itself is a web page in a browser of the game, so only what lies around it is ours,
	and the browser is neither moved nor touched.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media = T.HUD, T.Look, T.Media
local CreateFrame = CreateFrame

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

-- The page begins 22 below the top and almost touches the sides, where its corners would lie
-- outside of ours. So the card reaches past the window until 8 are left on every side.
local LEFT, ABOVE, RIGHT, BELOW = 1, 16, 5, 4
-- The middle of the title, from the top of the window.
local MIDDLE, CLOSE = 3, 24

local function dressWindow(window)
	local C = T.Character
	window.NineSlice:SetAlpha(0)
	Look.Hide(window)
	local spot = CreateFrame("Frame", nil, window)
	spot:SetPoint("TOPLEFT", -LEFT, ABOVE)
	spot:SetPoint("BOTTOMRIGHT", RIGHT, -BELOW)
	spot:SetFrameLevel(window:GetFrameLevel())
	Look.Card(spot, C.RADIUS, window)

	local title, close = window.TitleContainer.TitleText, window.CloseButton
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", C.EDGE + 4, -MIDDLE)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -40, -MIDDLE)
	title:SetJustifyH("LEFT")
	Look.Words(title, "onNight", true, C.TITLE)
	close:SetSize(CLOSE, CLOSE)
	close:ClearAllPoints()
	close:SetPoint("RIGHT", window, "TOPRIGHT", RIGHT - C.EDGE, -MIDDLE)
	Look.IconButton(close, "close", 16)

	local inset = window.Browser.BrowserInset
	Look.Hide(inset)
	inset.NineSlice:SetAlpha(0)
end

-- ---------------------------------------------------------------------------
-- An answer from support
-- ---------------------------------------------------------------------------

-- The card is the button, which the game makes as large as its words.
local function dressTicket()
	local button = _G.TicketStatusFrameButton
	button.NineSlice:SetAlpha(0)
	local card = HUD.Layer(button)
	card:SetAllPoints(button)
	card:SetFrameLevel(button:GetFrameLevel())
	HUD.Backdrop(card, 12, 2, "night")
	Look.Words(_G.TicketStatusTitleText, "onNight", true)
	Look.Words(_G.TicketStatusTime, "onNightVariant")
end

-- ---------------------------------------------------------------------------
-- The bubble
-- ---------------------------------------------------------------------------

-- As the bubbles in Notices.lua. On Forever every help button hides itself
-- (Blizzard_HelpPlate/Camelot/HelpPlateOverrides.lua), so the overlay cannot be opened. The bubble
-- still comes with the first look at the map, and always stands to the right of its button.
local RADIUS, WIDE, HIGH = 12, 8, 16

local function dressBubble(bubble)
	Look.Hide(bubble)
	-- Its shades bring their own strength.
	bubble.BG:SetTexture(nil)
	Look.Card(bubble, RADIUS)
	local tail = T.Controls.Line(bubble, "night")
	tail:SetTexture(Media.Tail)
	tail:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	tail:SetSize(WIDE, HIGH)
	tail:SetPoint("RIGHT", bubble, "LEFT", 1, 0)
	HUD.Veil(tail)
	Look.Words(bubble.Text, "onNight")
end

HUD.Part(function()
	if not (T.Settings.Get("help.on") and T.Character) then
		return
	end
	if _G.HelpFrame then
		T.SafeCall(dressWindow, _G.HelpFrame)
		T.SafeCall(dressTicket)
	end
	if _G.HelpPlateTooltip then
		T.SafeCall(dressBubble, _G.HelpPlateTooltip)
	end
end)
