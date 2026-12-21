--[[-----------------------------------------------------------------------------
	The card below the right end of the status bar. It opens and closes in combat as well:
	the panel and its toggle are protected and the game runs their snippets. What is drawn
	hangs on an inner frame, which may move and fade at any time.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, Size, Spring, dp = T.L, T.HUD, T.Shell, T.Controls, T.Size, T.Spring, T.dp
local ipairs, floor, tonumber, issecretvalue = ipairs, math.floor, tonumber, issecretvalue
local GetCVarBool, SetCVar, InCombatLockdown = C_CVar.GetCVarBool, C_CVar.SetCVar, InCombatLockdown
local Get = T.Settings.Get

-- In dp.
local WIDTH, RADIUS, SIDE, GAP, TILE, SLIDE = 360, 28, 16, 8, 56, 24
-- Seconds the pointer may be away.
local AWAY = 1.5

local panel, content, shade
local tiles = {}

-- ---------------------------------------------------------------------------
-- Tiles
-- ---------------------------------------------------------------------------

local function cvar(name)
	return function()
		return GetCVarBool(name)
	end, function(on)
		SetCVar(name, on and "1" or "0")
	end
end

local function dark()
	return Get("theme.dark")
end

local function setDark(on)
	T.Settings.Set("theme.dark", on)
end

-- The game hides this while it locks chat. The tile then keeps what it showed last.
local quiet = false
local function isQuiet()
	local now = UnitIsDND("player")
	if not issecretvalue(now) then
		quiet = now
	end
	return quiet
end

-- safe: the game refuses a change in combat. macro: only a protected button may do it.
local function defs()
	local sound, setSound = cvar("Sound_EnableAllSound")
	local music, setMusic = cvar("Sound_EnableMusic")
	local loot, setLoot = cvar("autoLootDefault")
	local lock, setLock = cvar("lockActionBars")
	return {
		{ icon = "dark_mode", words = L["Dark theme"], read = dark, write = setDark },
		{ icon = "volume_up", words = L["Sound"], read = sound, write = setSound },
		{ icon = "music_note", words = L["Music"], read = music, write = setMusic },
		{ icon = "do_not_disturb_on", words = L["Do not disturb"], read = isQuiet, macro = SLASH_CHAT_DND1 or "/dnd" },
		{ icon = "back_hand", words = L["Auto loot"], read = loot, write = setLoot, safe = true },
		{ icon = "lock", words = L["Lock the bars"], read = lock, write = setLock, safe = true },
	}
end

local function showTile(tile)
	local on = tile.def.read() and true or false
	tile.on = on
	Controls.Paint(tile.shape, on and "primary" or "surfaceContainerHighest")
	local role = on and "onPrimary" or "onSurface"
	Controls.Paint(tile.glyph, role)
	Controls.Paint(tile.name, role)
	Controls.Paint(tile.word, on and "onPrimary" or "onSurfaceVariant")
	Controls.Paint(tile.state.layer, role)
	tile.word:SetText(on and L["On"] or L["Off"])
	tile:SetAlpha(tile.def.safe and InCombatLockdown() and Controls.DisabledContent or 1)
	tile.corner:To(on and 16 or TILE / 2)
end

local function showTiles()
	for _, tile in ipairs(tiles) do
		showTile(tile)
	end
end

local function onClick(tile)
	if tile.def.write and not (tile.def.safe and InCombatLockdown()) then
		tile.def.write(not tile.on)
		showTile(tile)
	end
end

local function fitTile(tile)
	tile.glyph:SetPoint("LEFT", dp(16), 0)
	-- A long name takes two lines, and both texts stay in the middle together.
	tile.name:SetWidth(dp((WIDTH - 2 * SIDE - GAP) / 2 - 46 - 8))
	local high = tile.name:GetStringHeight()
	tile.name:SetPoint("TOPLEFT", tile, "LEFT", dp(46), floor((high + dp(16)) / 2))
	tile.word:SetPoint("TOPLEFT", tile.name, "BOTTOMLEFT", 0, 0)
	local pixels = dp(tile.corner.value)
	T.Media.Round(tile.shape, pixels)
end

local function newTile(def)
	local tile = CreateFrame("Button", nil, content)
	tile.def = def
	tile.shape = Controls.Shape(tile, "surfaceContainerHighest", TILE / 2)
	tile.glyph = Controls.Glyph(tile, def.icon, 20, "onSurface", true)
	tile.name = Controls.Label(tile, "labelMedium", "onSurface", def.words)
	tile.word = Controls.Label(tile, "bodySmall", "onSurfaceVariant")
	Controls.Interactive(tile, TILE / 2, "onSurface")
	tile.corner = Spring.New("spatialFast", TILE / 2, function(value)
		local pixels = dp(value)
		T.Media.Round(tile.shape, pixels)
		T.Media.Round(tile.state.layer, pixels)
	end, 0.05)
	tile:SetScript("OnClick", onClick)
	if def.macro then
		local press = CreateFrame("Button", nil, panel, "SecureActionButtonTemplate")
		press:SetFrameLevel(panel:GetFrameLevel() + 60)
		press:RegisterForClicks("AnyUp")
		press:SetAttribute("useOnKeyDown", false)
		press:SetAttribute("type1", "macro")
		press:SetAttribute("macrotext1", def.macro)
		press:SetScript("OnEnter", function()
			tile:GetScript("OnEnter")(tile)
		end)
		press:SetScript("OnLeave", function()
			tile:GetScript("OnLeave")(tile)
		end)
		tile.press = press
	end
	Size.Bind(tile, fitTile)
	tiles[#tiles + 1] = tile
end

-- ---------------------------------------------------------------------------
-- The rest of the card
-- ---------------------------------------------------------------------------

local function close()
	if not InCombatLockdown() then
		panel:Hide()
	end
end

local function say(answer)
	if answer then
		print("TonalUI: " .. answer)
	end
end

local function percent(value)
	return ("%d%%"):format(value * 100)
end

local function hundredths(value)
	return floor(value * 100 + 0.5) / 100
end

local function setVolume(value)
	SetCVar("Sound_MasterVolume", ("%.2f"):format(value))
end

local function showTime()
	content.clock:SetText((GameTime_GetTime(false)))
	content.date:SetText(Shell.Date())
end

local function buildContent()
	content.clock = Controls.Label(content, "headlineLarge", "onSurface")
	content.date = Controls.Label(content, "bodyMedium", "onSurfaceVariant")
	content.date:SetWordWrap(false)
	content.gear = Controls.IconButton(content, "settings", function()
		close()
		T.Window.Open()
	end)
	for _, def in ipairs(defs()) do
		newTile(def)
	end
	content.speaker = Controls.Glyph(content, "volume_up", 20, "onSurfaceVariant", true)
	content.volume = Controls.Slider(content, { min = 0, max = 1, clean = hundredths, show = percent, onMove = setVolume })
	content.menu = Controls.Label(content, "titleSmall", "primary", L["Menu"])
	content.move = Controls.Button(content, "outlined", L["Move frames"], function()
		close()
		say(HUD.MoveMode())
	end, "open_with")
	content.keys = Controls.Button(content, "outlined", L["Bind keys"], function()
		close()
		say(T.Bars.BindMode())
	end, "keyboard")
end

-- From top to bottom. Nothing in here may run in combat.
local function arrange(self)
	local width, side, gap = dp(WIDTH), dp(SIDE), dp(GAP)
	local half = floor((width - 2 * side - gap) / 2)
	local y = dp(12)
	content.gear:SetPoint("TOPRIGHT", -dp(12), -y - dp(4))
	content.clock:SetPoint("LEFT", content, "TOPLEFT", dp(24), -y - dp(24))
	content.date:SetPoint("LEFT", content.clock, "RIGHT", dp(12), -dp(2))
	content.date:SetPoint("RIGHT", content.gear, "LEFT", -dp(8), 0)
	y = y + dp(48) + gap

	for i, tile in ipairs(tiles) do
		local x = side + (i - 1) % 2 * (half + gap)
		local top = y + floor((i - 1) / 2) * (T.dpEven(TILE) + gap)
		tile:SetSize(half, T.dpEven(TILE))
		tile:SetPoint("TOPLEFT", content, "TOPLEFT", x, -top)
		if tile.press then
			tile.press:SetSize(half, T.dpEven(TILE))
			tile.press:SetPoint("TOPLEFT", self, "TOPLEFT", x, -top)
		end
	end
	y = y + 3 * (T.dpEven(TILE) + gap)

	content.volume:SetPoint("TOPLEFT", content, "TOPLEFT", dp(56), -y)
	content.volume:SetWidth(width - dp(56) - dp(24))
	content.speaker:SetPoint("CENTER", content, "TOPLEFT", dp(34), -y - dp(22))
	y = y + dp(44) + gap

	content.menu:SetPoint("TOPLEFT", content, "TOPLEFT", dp(24), -y)
	y = y + dp(28)
	y = y + Shell.Menu.Arrange(content, side, y, width - 2 * side) + gap

	-- Next to each other, or below each other where the words are long.
	content.move:SetLabel(L["Move frames"])
	content.keys:SetLabel(L["Bind keys"])
	local stacked = content.move:GetWidth() > half or content.keys:GetWidth() > half
	for i, button in ipairs({ content.move, content.keys }) do
		if stacked then
			button:SetPoint("TOPLEFT", content, "TOPLEFT", side, -y - (i - 1) * (T.dpEven(40) + gap))
			button:SetWidth(width - 2 * side)
		else
			button:SetPoint("TOPLEFT", content, "TOPLEFT", side + (i - 1) * (half + gap), -y)
			button:SetWidth(half)
		end
	end
	y = y + T.dpEven(40) + (stacked and T.dpEven(40) + gap or 0) + dp(20)

	self:SetSize(width, y)
	self:ClearAllPoints()
	self:SetPoint("TOPRIGHT", HUD.Root, "TOPRIGHT", -dp(Shell.MARGIN), -Shell.Top() - dp(Shell.MARGIN))
	-- The list of notifications may grow as high as the panel.
	if shade then
		shade.room = y
		shade:SetSize(dp(WIDTH), y)
		shade:ClearAllPoints()
		shade:SetPoint("TOPRIGHT", self, "TOPLEFT", -dp(GAP), 0)
		if Shell.FitShade then
			Shell.FitShade()
		end
	end
end

-- ---------------------------------------------------------------------------
-- Opening
-- ---------------------------------------------------------------------------

local slide, fade, clock

local function refresh()
	showTime()
	showTiles()
	content.volume:Set(hundredths(tonumber(C_CVar.GetCVar("Sound_MasterVolume")) or 1))
	Shell.Menu.Refresh()
end

local function onShow()
	refresh()
	Shell.Bar.SetOpen(true)
	slide:Snap(1)
	fade:Snap(0)
	slide:To(0)
	fade:To(1)
	clock = clock or C_Timer.NewTicker(2, showTime)
end

local function onHide()
	Shell.Bar.SetOpen(false)
	if clock then
		clock:Cancel()
		clock = nil
	end
end

-- Escape presses the toggle as long as the panel is open, and closing gives the key back.
local ON_SHOW = ([[
	self:SetBindingClick(true, "ESCAPE", "TonalUIQuickToggle")
	self:RegisterAutoHide(%s)
	self:AddToAutoHide(self:GetFrameRef("toggle"))
]]):format(AWAY)
local ON_HIDE = [[ self:ClearBindings() ]]
-- The frame that holds the list of notifications shows with the panel, and the pointer may be
-- on it without the panel closing.
local SHADE_SHOW = [[
	local shade = self:GetFrameRef("shade")
	shade:Show()
	self:AddToAutoHide(shade)
]]
local SHADE_HIDE = [[ self:GetFrameRef("shade"):Hide() ]]
local ON_CLICK = [[
	local panel = self:GetFrameRef("panel")
	if panel:IsShown() then
		panel:Hide()
	else
		panel:Show()
	end
]]

HUD.Part(function()
	if not Shell.IsOn("status") then
		return
	end
	panel = CreateFrame("Frame", "TonalUIQuick", HUD.Root, "SecureHandlerShowHideTemplate")
	panel:SetFrameStrata("HIGH")
	panel:EnableMouse(true)
	panel:Hide()
	content = CreateFrame("Frame", nil, panel)
	content:SetFrameLevel(panel:GetFrameLevel() + 5)
	Controls.Shape(content, "surfaceContainer", RADIUS)
	Controls.Shadow(content, 0.5)
	Shell.Quick = panel

	slide = Spring.New("spatial", 0, function(value)
		local away = floor(dp(SLIDE) * value + 0.5)
		content:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, away)
		content:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, away)
	end)
	fade = Spring.New("effects", 1, function(value)
		content:SetAlpha(value)
	end)
	slide:Snap(0)

	if Get("notify.on") then
		shade = CreateFrame("Frame", "TonalUIShade", HUD.Root, "SecureFrameTemplate")
		shade:SetFrameStrata("HIGH")
		shade:Hide()
		Shell.Shade = shade
	end

	buildContent()
	local function rearrange()
		arrange(panel)
	end
	Shell.Menu.Build(panel, content, rearrange)
	HUD.Bind(panel, arrange)

	local toggle = Shell.Bar.toggle
	SecureHandlerSetFrameRef(panel, "toggle", toggle)
	SecureHandlerSetFrameRef(toggle, "panel", panel)
	if shade then
		SecureHandlerSetFrameRef(panel, "shade", shade)
		panel:SetAttribute("_onshow", ON_SHOW .. SHADE_SHOW)
		panel:SetAttribute("_onhide", ON_HIDE .. SHADE_HIDE)
	else
		panel:SetAttribute("_onshow", ON_SHOW)
		panel:SetAttribute("_onhide", ON_HIDE)
	end
	toggle:SetAttribute("_onclick", ON_CLICK)
	panel:HookScript("OnShow", onShow)
	panel:HookScript("OnHide", onHide)

	T.Listen("ThemeChanged", function()
		if panel:IsVisible() then
			showTiles()
		end
	end)
	for _, event in ipairs({ "CVAR_UPDATE", "PLAYER_FLAGS_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
		content:RegisterEvent(event)
	end
	content:SetScript("OnEvent", function(_, _, name)
		-- The volume has no tile, and its slider changes it many times in a row.
		if panel:IsVisible() and name ~= "Sound_MasterVolume" then
			showTiles()
		end
	end)
end)
