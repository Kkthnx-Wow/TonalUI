--[[-----------------------------------------------------------------------------
	The action bars. They show the same slots as the game's bars and answer to the same key
	bindings, so nothing has to be set up again.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Bars, Size, dp = T.L, T.HUD, T.Bars, T.Size, T.dp
local ipairs, pairs, ceil, floor, max, min, select, tostring, concat = ipairs, pairs, math.ceil, math.floor, math.max, math.min, select, tostring, table.concat
local GetBindingKey, SetOverrideBindingClick, ClearOverrideBindings = GetBindingKey, SetOverrideBindingClick, ClearOverrideBindings

-- In dp. LOW is how far bar 1 stays above the edge of the screen, EDGE how far the upright
-- bars stay away from theirs.
local COUNT, GAP, PAD, RADIUS, LOW, EDGE = 12, 4, 4, 12, 24, 6

-- page: the page of the game's action table. Without one the bar turns pages with stances and
-- forms. The first three stand on each other, the others next to each other at the right.
-- The ids are saved, so they are never renamed.
local DEFS = {
	{ id = "bar1", binding = "ACTIONBUTTON" },
	{ id = "bar2", binding = "MULTIACTIONBAR1BUTTON", page = 6 },
	{ id = "bar3", binding = "MULTIACTIONBAR2BUTTON", page = 5 },
	{ id = "bar4", binding = "MULTIACTIONBAR3BUTTON", page = 3, right = true },
	{ id = "bar5", binding = "MULTIACTIONBAR4BUTTON", page = 4, right = true },
	{ id = "bar6", binding = "MULTIACTIONBAR5BUTTON", page = 13, right = true },
	{ id = "bar7", binding = "MULTIACTIONBAR6BUTTON", page = 14, right = true },
	{ id = "bar8", binding = "MULTIACTIONBAR7BUTTON", page = 15, right = true },
}

-- Two bars of other makers on the same keys would fight.
local OTHERS = { "Bartender4", "Dominos" }

-- Row -> bar. A bar is made when it is first switched on.
Bars.List = {}

-- Bar 1 is always there, because forms and vehicles need it.
local function isOn(def)
	return def.id == "bar1" or T.Settings.Get(def.id .. ".on")
end

local function inPlace(bar)
	return bar and isOn(bar.def) and not T.Settings.Position(bar.def.id)
end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

-- In the order the game uses: special bars, then the page chosen by hand, and the page of a
-- form or stance only on the first one.
local function paging()
	local api = C_ActionBar
	local parts = {
		("[overridebar] %d"):format(api.GetOverrideBarIndex()),
		("[vehicleui][possessbar] %d"):format(api.GetVehicleBarIndex()),
		("[shapeshift] %d"):format(api.GetTempShapeshiftBarIndex()),
	}
	for page = 2, 6 do
		parts[#parts + 1] = ("[bar:%d] %d"):format(page, page)
	end
	for form = 1, 5 do
		parts[#parts + 1] = ("[bonusbar:%d] %d"):format(form, 6 + form)
	end
	parts[#parts + 1] = "1"
	return concat(parts, "; ")
end

-- ---------------------------------------------------------------------------
-- Layout
-- ---------------------------------------------------------------------------

-- Buttons, buttons per row and the size of a button in dp.
local function shape(def)
	local get, id = T.Settings.Get, def.id
	local count = get(id .. ".count")
	return count, min(count, get(id .. ".columns")), get(id .. ".size")
end

local function measure(def)
	local count, columns, button = shape(def)
	local rows, size = ceil(count / columns), dp(button)
	local width = columns * size + (columns - 1) * dp(GAP) + 2 * dp(PAD)
	local height = rows * size + (rows - 1) * dp(GAP) + 2 * dp(PAD)
	-- An odd size would put the bar between two pixels in the middle of the screen.
	return width + width % 2, height + height % 2
end

local function arrange(bar)
	local count, columns, button = shape(bar.def)
	local size, pad, step = dp(button), dp(PAD), dp(button) + dp(GAP)
	for i, b in ipairs(bar.buttons) do
		Bars.Resize(b, button)
		b:SetSize(size, size)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", bar, "TOPLEFT", pad + (i - 1) % columns * step, -pad - floor((i - 1) / columns) * step)
		b:SetShown(i <= count)
	end
end

-- Bar 1 stands above the game's experience bars, the others on the one before.
local function upwards(row)
	return function()
		local _, factor = Size.Screen()
		local y = max(dp(LOW), Bars.Floor() + dp(GAP))
		for i = 1, row - 1 do
			if isOn(DEFS[i]) then
				y = y + select(2, measure(DEFS[i])) + dp(GAP)
			end
		end
		return y / factor
	end
end

-- How far in pixels the upright bars move down, or to the left, so that they do not stand on
-- the minimap. Down is better, but there are the bags.
local function beside()
	local across, down = T.Shell.MapReach()
	if down == 0 then
		return 0, 0
	end
	local tall, high = 0, HUD.Root:GetHeight()
	for row = 4, #DEFS do
		if inPlace(Bars.List[row]) then
			tall = max(tall, (select(2, measure(DEFS[row]))))
		end
	end
	local over = (high + tall) / 2 + dp(T.Shell.MARGIN) - (high - down)
	if tall == 0 or over <= 0 then
		return 0, 0
	elseif (high - tall) / 2 - over >= Bars.Corner() then
		return ceil(over), 0
	end
	return 0, across
end

local function lift()
	local _, factor = Size.Screen()
	return -beside() / factor
end

-- The width of bar 1 in pixels.
function Bars.Width()
	return (measure(DEFS[1]))
end

-- The upright bars, from the edge to the middle.
local function inwards(row)
	return function()
		local _, factor = Size.Screen()
		local x = dp(EDGE) + select(2, beside())
		for i = 4, row - 1 do
			if isOn(DEFS[i]) then
				x = x + measure(DEFS[i]) + dp(GAP)
			end
		end
		return -x / factor
	end
end

-- The highest of the bars that stand on each other at their default places.
function Bars.Highest()
	for row = 3, 1, -1 do
		if inPlace(Bars.List[row]) then
			return Bars.List[row]
		end
	end
end

-- The upper end of that stack, in dp from the middle of the screen.
function Bars.Top()
	local _, factor = Size.Screen()
	local top, bar = 0, Bars.Highest()
	if bar then
		local _, low, _, high = HUD.Rect(bar.mover)
		top = low + high
	end
	return (top - HUD.Root:GetHeight() / 2) / factor
end

-- How far up in pixels the bars and the castbar reach in the middle of the screen.
function Bars.Reach()
	local top = 0
	for _, mover in ipairs(HUD.Movers) do
		if mover.stacked and HUD.IsUsed(mover) and not T.Settings.Position(mover.id) then
			local _, low, _, high = HUD.Rect(mover)
			top = max(top, low + high)
		end
	end
	return top
end

-- How much room in pixels the upright bars take at the right edge. low: only count those that
-- reach higher than this, in pixels from the bottom.
function Bars.Side(low)
	local side = 0
	for row = 4, #DEFS do
		local bar = Bars.List[row]
		if inPlace(bar) then
			local left, bottom, _, height = HUD.Rect(bar.mover)
			if not low or bottom + height > low then
				side = max(side, HUD.Root:GetWidth() - left)
			end
		end
	end
	return side
end

-- ---------------------------------------------------------------------------
-- Keys
-- ---------------------------------------------------------------------------

local watcher = CreateFrame("Frame")
local routed

-- Sends the keys of the game's hidden buttons to ours. Doing so announces new bindings again,
-- so it stops when nothing changed. A left-out button keeps its key, because the game's hidden
-- one would cast from a page that no longer turns.
local function route()
	local keys = {}
	for row, def in ipairs(DEFS) do
		for i = 1, Bars.List[row] and isOn(def) and COUNT or 0 do
			local command = def.binding .. i
			for k = 1, select("#", GetBindingKey(command)) do
				keys[#keys + 1] = { (select(k, GetBindingKey(command))), Bars.List[row].buttons[i]:GetName() }
			end
		end
	end
	local list = {}
	for i, pair in ipairs(keys) do
		list[i] = pair[1] .. " " .. pair[2]
	end
	list = concat(list, "\n")
	if list == routed then
		return
	end
	routed = list
	ClearOverrideBindings(watcher)
	for _, pair in ipairs(keys) do
		-- The library needs this name to tell a key from a mouse click.
		SetOverrideBindingClick(watcher, false, pair[1], pair[2], "Keybind")
	end
end

-- The hint shows once a session: the player can switch devices again and again.
local toldReload = false

local function onEvent(_, event)
	if event == "INPUT_DEVICE_INTERFACE_TRANSITION" then
		if not toldReload and InputUtil.IsGamepadUIEnabled() then
			toldReload = true
			-- A card, not a chat line: the player did not ask. A click reloads.
			if T.Notify then
				T.Notify.Post({ kind = "reload", icon = "restart_alt", title = L["Reload for a controller"], text = L["Type /reload to use the game's bars for a controller."], open = ReloadUI })
			end
		end
		return
	end
	for _, bar in pairs(Bars.List) do
		for i, button in ipairs(bar.buttons) do
			Bars.ShowKey(button, bar.def.binding .. i)
		end
	end
	HUD.WhenSafe(route)
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

local function create(row, def)
	local name = "TonalUIBar" .. row
	local bar = CreateFrame("Frame", name, HUD.Root, "SecureHandlerStateTemplate")
	local _, _, size = shape(def)
	bar.def, bar.buttons = def, {}
	HUD.Backdrop(bar, RADIUS)
	for i = 1, COUNT do
		local button = Bars.Kit:CreateButton(bar, i, name .. "Button" .. i, Bars.Options)
		-- Leaves a level between the card and the buttons for a glow.
		button:SetFrameLevel(bar:GetFrameLevel() + 2)
		Bars.Dress(button, size)
		bar.buttons[i] = button
	end
	if def.page then
		Bars.Kit:SetFixedPage(bar, def.page)
	else
		Bars.Kit:SetPaging(bar, paging())
	end
	Bars.List[row] = bar
	HUD.Movable(bar, {
		id = def.id,
		words = L["Action bar %s"]:format(row),
		short = tostring(row),
		point = def.right and "RIGHT" or "BOTTOM",
		x = 0,
		y = 0,
		upwards = not def.right and upwards(row) or nil,
		stacked = not def.right,
		inwards = def.right and inwards(row) or nil,
		lift = def.right and lift or nil,
		measure = function()
			return measure(def)
		end,
		off = function()
			return not isOn(def)
		end,
		radius = RADIUS,
		inside = arrange,
	})
	Bars.AddFade(bar)
end

-- Option of the library -> ours.
local CHOICES = { showMacroName = "bars.names", showCount = "bars.counts", showGrid = "bars.empty", countdownNumbers = "bars.seconds" }

local function choose()
	local changed = false
	for option, key in pairs(CHOICES) do
		local value = T.Settings.Get(key)
		changed = changed or Bars.Options[option] ~= value
		Bars.Options[option] = value
	end
	if changed then
		for _, bar in pairs(Bars.List) do
			for _, button in ipairs(bar.buttons) do
				Bars.Kit:SetOptions(button, Bars.Options)
			end
		end
	end
end

-- Where an upright bar stands depends on the others, so they are placed together.
local function placeUpright()
	for row = 4, #DEFS do
		local bar = Bars.List[row]
		if bar then
			bar.mover.update()
		end
	end
end

-- Makes, shows and hides bars as the options say. Not in combat.
local function sync()
	choose()
	local made = false
	for row, def in ipairs(DEFS) do
		local on, bar = isOn(def), Bars.List[row]
		if on and not bar then
			create(row, def)
			bar, made = Bars.List[row], true
		end
		if bar and def.page and bar.on ~= on then
			bar.on = on
			if on then
				RegisterStateDriver(bar, "visibility", "[vehicleui][possessbar][overridebar] hide; show")
			else
				UnregisterStateDriver(bar, "visibility")
				bar:Hide()
			end
		end
	end
	if made then
		placeUpright()
	end
	onEvent()
	Bars.ShowPetKeys()
	Bars.UpdateFades()
end

-- The name of another addon that draws the bars.
function Bars.Other()
	return T.HUD.Running(OTHERS)
end

function Bars.Wanted()
	if Bars.Other() then
		return false
	end
	-- The game has other bars for a controller.
	return T.Settings.Get("bars.on") and not InputUtil.IsGamepadUIEnabled()
end

HUD.Part(function()
	if not Bars.Wanted() then
		return
	end
	Bars.HideGame()
	sync()
	Bars.WatchFades()
	-- Before the game's bars follow the new sizes.
	T.Listen("HudChanged", sync)
	-- A part being moved says so on every frame, and each bar places twelve buttons.
	local waiting = false
	T.Listen("PlacesChanged", function()
		if not waiting then
			waiting = true
			C_Timer.After(0.1, function()
				waiting = false
				HUD.WhenSafe(placeUpright)
			end)
		end
	end)
	Bars.DressGame()
	Bars.DressBags()
	Bars.PlaceGame()
	watcher:RegisterEvent("UPDATE_BINDINGS")
	watcher:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION")
	watcher:SetScript("OnEvent", onEvent)
end)
