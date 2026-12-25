--[[-----------------------------------------------------------------------------
	The menu that opens with Escape. The game makes its buttons anew each time, and other
	addons may add theirs, so each one is dressed as it is added.
	The card hangs on the border: the menu measures its own children.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Controls = T.HUD, T.Look, T.Controls
local ipairs, pairs, type, hooksecurefunc, InCombatLockdown, CreateFrame = ipairs, pairs, type, hooksecurefunc, InCombatLockdown, CreateFrame

-- RADIUS: for Look.Card, the corners of a dialog. The rest in the game's units. GAP: between two
-- buttons, which touch each other.
local RADIUS, CORNER, GAP, EDGE, ICON, WORDS, SIZE = 28, 16, 4, 14, 18, 44, 14

-- Words of the game -> icon. Some only exist in some regions.
local ICONS = {}
for name, icon in pairs({ GAMEMENU_EXTERNALEVENT = "star", GAMEMENU_OPTIONS = "settings", BLIZZARD_STORE = "shopping_cart", GAME_MENU_SHOW_REWARDS = "diamond",
	ADDONS = "extension", GAMEMENU_NEW_BUTTON = "info", HUD_EDIT_MODE_MENU = "edit", RATINGS_MENU = "person", GAMEMENU_SUPPORT = "help", MACROS = "code",
	LOG_OUT = "logout", EXIT_GAME = "power_settings_new", RETURN_TO_GAME = "arrow_back" }) do
	if _G[name] then
		ICONS[_G[name]] = icon
	end
end
ICONS.TonalUI = "palette"

local dressed = {}

local function addParts(button)
	Look.Hide(button)
	local parts = {}
	parts.shape = Look.Shape(button, "nightRaised", CORNER)
	parts.light = Look.Light(button, CORNER)
	Look.Press(button, parts.light)
	Look.Place(parts.shape, button:GetWidth(), button:GetHeight() - GAP, button)
	Look.Place(parts.light, button:GetWidth(), button:GetHeight() - GAP, button)
	parts.glyph = Look.Glyph(button, "chevron_right", ICON, "onNightVariant")
	parts.glyph:SetPoint("CENTER", button, "LEFT", EDGE + ICON / 2, 0)
	local words = button:GetFontString()
	words:ClearAllPoints()
	words:SetPoint("LEFT", WORDS, 0)
	words:SetPoint("RIGHT", -EDGE, 0)
	words:SetJustifyH("LEFT")
	return parts
end

-- The way back is the one in color. The game hands buttons out again for other words.
local function dress(button)
	local parts = dressed[button]
	if not parts then
		parts = addParts(button)
		dressed[button] = parts
	end
	local words = button:GetText()
	local back = words == RETURN_TO_GAME
	local font = Look.Font(back and "night" or "onNight", SIZE)
	button:SetNormalFontObject(font)
	button:SetHighlightFontObject(font)
	button:SetDisabledFontObject(Look.Font("nightFaint", SIZE))
	Controls.Paint(parts.shape, back and "nightPrimary" or "nightRaised")
	Controls.Paint(parts.glyph, not button:IsEnabled() and "nightFaint" or back and "night" or "nightPrimary")
	Look.SetIcon(parts.glyph, ICONS[words] or "chevron_right")
end

-- ---------------------------------------------------------------------------
-- Our own button, right below the game's options
-- ---------------------------------------------------------------------------

local own

-- It hangs on the border like the card, so the game does not count it.
local function ownButton(menu, like)
	if not own then
		own = CreateFrame("Button", nil, menu.Border)
		own:SetSize(like:GetSize())
		own:SetFrameLevel(like:GetFrameLevel())
		own:SetFontString(own:CreateFontString(nil, "ARTWORK", "GameFontHighlight"))
		own:SetText("TonalUI")
		-- The game closes its windows for an addon only outside of a fight.
		own:SetScript("OnClick", function()
			if not InCombatLockdown() then
				HideUIPanel(menu)
				T.Window.Open()
			end
		end)
	end
	own:SetEnabled(not InCombatLockdown())
	dress(own)
	return own
end

-- The game has just set all places and the height, so the room is added once each time.
local function makeRoom(menu)
	local options
	for button in menu.buttonPool:EnumerateActive() do
		if button:GetText() == GAMEMENU_OPTIONS then
			options = button
		end
	end
	if not options or not HUD.MayMove(menu) then
		if own then
			own:Hide()
		end
		return
	end
	local button = ownButton(menu, options)
	local step, from = button:GetHeight(), options:GetTop()
	-- Other addons may have rows of their own here. Those the game lays out have a number.
	for _, row in ipairs({ menu:GetChildren() }) do
		if type(row.layoutIndex) == "number" and row:IsShown() and row:GetTop() and row:GetTop() < from then
			local point, on, to, x, y = row:GetPoint(1)
			row:SetPoint(point, on, to, x, y - step)
		end
	end
	menu:SetHeight(menu:GetHeight() + step)
	button:ClearAllPoints()
	button:SetPoint("TOP", options, "BOTTOM")
	button:Show()
end

HUD.Part(function()
	local menu = _G.GameMenuFrame
	if not (T.Settings.Get("gamemenu.on") and menu and menu.buttonPool) then
		return
	end
	Look.Hide(menu.Border)
	Look.HideInside(menu.Border)
	Look.Hide(menu.Header)
	Look.Card(menu, RADIUS, menu.Border)
	local title = menu.Header.Text
	title:ClearAllPoints()
	-- The game starts its buttons 48 down: as much room above the title as below it.
	title:SetPoint("TOPLEFT", menu, "TOPLEFT", 28, -12)
	Look.Words(title, "onNight", false, 24)

	local function update()
		for button in menu.buttonPool:EnumerateActive() do
			dress(button)
		end
	end
	update()
	hooksecurefunc(menu, "AddButton", update)
	hooksecurefunc(menu, "Layout", makeRoom)
end)
