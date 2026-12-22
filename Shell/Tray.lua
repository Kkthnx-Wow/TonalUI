--[[-----------------------------------------------------------------------------
	The buttons that other addons put around the minimap, collected on a small card beside
	it. They stay the addons' own: who shows, hides or clicks them does not change.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Size, dp = T.L, T.HUD, T.Shell, T.Size, T.dp
local ipairs, max, min, ceil, floor, sort, hooksecurefunc = ipairs, math.max, math.min, math.ceil, math.floor, table.sort, hooksecurefunc
local After = C_Timer.After

-- In dp.
local CELL, GAP, PAD, COLUMNS, RADIUS = 32, 4, 8, 4, 16
-- Seconds until it closes by itself.
local AWAY, TICK = 1.5, 0.25
-- In the units of the game. Buttons around the map are this large.
local LEAST, MOST = 15, 45

local tray, corner, icons
local held, list = {}, {}

-- ---------------------------------------------------------------------------
-- Layout
-- ---------------------------------------------------------------------------

local arranging, pending

local function place(button, index)
	local step, size = dp(CELL) + dp(GAP), dp(CELL)
	local width, height = button:GetSize()
	local scale = size / max(width, height, 1)
	-- Some addons put theirs back on the map.
	if button:GetParent() ~= tray then
		button:SetParent(tray)
		button:SetFrameLevel(tray:GetFrameLevel() + 2)
	end
	-- Some are set to show only while the pointer is on the map, and would be holes in here.
	local name = icons and button:GetName():match("^LibDBIcon10_(.+)")
	if name and button.showOnMouseover then
		icons:ShowOnEnter(name, false)
	end
	-- Dragging one along the edge of the map makes no sense in here, and some set it again.
	button:SetScript("OnDragStart", nil)
	button:SetScript("OnDragStop", nil)
	button:SetScale(scale)
	button:ClearAllPoints()
	local x = dp(PAD) + (index - 1) % COLUMNS * step + size / 2
	local y = dp(PAD) + floor((index - 1) / COLUMNS) * step + size / 2
	button:SetPoint("CENTER", tray, "TOPLEFT", x / scale, -y / scale)
end

-- On the side of the map where there is more room.
local function placeTray()
	local card = Shell.Map.Card
	local left = card:GetLeft() + card:GetWidth() / 2 < HUD.Root:GetWidth() / 2
	tray:ClearAllPoints()
	if left then
		tray:SetPoint("BOTTOMLEFT", card, "BOTTOMRIGHT", dp(GAP), 0)
	else
		tray:SetPoint("BOTTOMRIGHT", card, "BOTTOMLEFT", -dp(GAP), 0)
	end
end

local function arrange()
	pending = false
	arranging = true
	local count = 0
	for _, button in ipairs(list) do
		if button:IsShown() then
			count = count + 1
			if HUD.MayMove(button) then
				-- One odd button must not stop the others.
				T.SafeCall(place, button, count)
			else
				HUD.WhenSafe(arrange)
			end
		end
	end
	arranging = false
	corner:SetShown(count > 0)
	if count == 0 then
		tray:Hide()
		return
	end
	local columns, rows, step = min(count, COLUMNS), ceil(count / COLUMNS), dp(CELL) + dp(GAP)
	tray:SetSize(columns * step - dp(GAP) + 2 * dp(PAD), rows * step - dp(GAP) + 2 * dp(PAD))
	placeTray()
end

-- Addons often move and show a button several times in a row.
local function later()
	if not pending and not arranging then
		pending = true
		After(0, arrange)
	end
end

-- ---------------------------------------------------------------------------
-- Collecting
-- ---------------------------------------------------------------------------

local function byName(a, b)
	return a:GetName() < b:GetName()
end

local function hold(button)
	held[button] = true
	list[#list + 1] = button
	sort(list, byName)
	button:SetParent(tray)
	button:SetFrameStrata(tray:GetFrameStrata())
	button:SetFrameLevel(tray:GetFrameLevel() + 2)
	for _, method in ipairs({ "Show", "Hide", "SetShown", "SetPoint", "SetParent" }) do
		hooksecurefunc(button, method, later)
	end
	later()
end

-- A protected button would make the tray protected too, which could not close in combat then.
local function isButton(frame)
	if held[frame] or frame:IsForbidden() or frame:IsProtected() then
		return false
	end
	local name = frame:GetName()
	-- The pins that addons draw on the map have no name, or come in numbers. The buttons of
	-- LibDBIcon end with the name of their addon, which may have a number as well.
	if not name or name:find("%d$") and not name:find("^LibDBIcon10_") or name:find("^TonalUI") or not frame:IsObjectType("Button") then
		return false
	end
	local width, height = frame:GetSize()
	return width >= LEAST and width <= MOST and height >= LEAST and height <= MOST
end

-- What belongs to the game.
local GAME = {
	ExpansionLandingPageMinimapButton = true,
	QueueStatusButton = true,
}

local function scan()
	for _, parent in ipairs({ _G.Minimap, _G.MinimapBackdrop }) do
		for _, frame in ipairs({ parent:GetChildren() }) do
			if isButton(frame) and not GAME[frame:GetName()] then
				hold(frame)
			end
		end
	end
	-- The game's own list of addons, unless only we are on it.
	local game = _G.AddonCompartmentFrame
	if game and not held[game] and game.registeredAddons and #game.registeredAddons > 1 then
		hold(game)
	end
end

local function look()
	HUD.WhenSafe(scan)
end

-- ---------------------------------------------------------------------------
-- Opening
-- ---------------------------------------------------------------------------

local ticker, away

local function watch()
	if tray:IsMouseOver() or corner:IsMouseOver() then
		away = 0
	else
		away = away + TICK
		if away >= AWAY then
			tray:Hide()
		end
	end
end

local function toggle()
	if not tray:IsShown() then
		placeTray()
	end
	tray:SetShown(not tray:IsShown())
end

HUD.Part(function()
	if not Shell.Map.Card or not T.Settings.Get("map.tray") then
		return
	end
	tray = CreateFrame("Frame", "TonalUITray", HUD.Root)
	tray:SetFrameStrata("HIGH")
	tray:SetClampedToScreen(true)
	tray:EnableMouse(true)
	HUD.Backdrop(tray, RADIUS)
	tray:Hide()
	corner = Shell.Map.NewCorner("BOTTOMRIGHT", "extension", toggle, L["Buttons of addons"])
	corner:Hide()
	tray:SetScript("OnShow", function()
		away = 0
		ticker = ticker or C_Timer.NewTicker(TICK, watch)
	end)
	tray:SetScript("OnHide", function()
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
	end)

	look()
	-- Most addons make theirs while they load, some a little later.
	After(5, look)
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
	watcher:RegisterEvent("ADDON_LOADED")
	watcher:SetScript("OnEvent", function()
		After(1, look)
	end)
	icons = LibStub and LibStub("LibDBIcon-1.0", true)
	if icons then
		icons.RegisterCallback(tray, "LibDBIcon_IconCreated", look)
	end
	Size.Bind(tray, arrange)
	T.Listen("PlacesChanged", later)
end)
