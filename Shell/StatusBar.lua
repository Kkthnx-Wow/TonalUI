--[[-----------------------------------------------------------------------------
	The bar along the upper edge. What is drawn may change at any time. Clicks land on
	invisible protected buttons above it, which press buttons of the game, so that windows
	open in combat too. Those buttons only move out of combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Shell, Controls, Size, dp = T.HUD, T.Shell, T.Controls, T.Size, T.dp
local ipairs, ceil, type = ipairs, math.ceil, type
local C_Timer = C_Timer

-- In dp.
local EDGE, GAP, ICON, NEAR, REACH = 16, 16, 16, 5, 8
local TICK = 0.5

-- Goes first when there is no room: from the middle of the screen outwards.
local GIVE = { "coords", "fps", "date", "guild", "friends", "money", "bags", "armor", "mail", "latency", "zone" }

local bar, ticker
local items, byId = {}, {}

-- ---------------------------------------------------------------------------
-- Layout
-- ---------------------------------------------------------------------------

local function isOn(item)
	return item.text ~= nil and T.Settings.Get("status." .. item.def.id)
end

local function widthOf(item)
	local width = 0
	if item.glyph then
		width = dp(ICON)
	end
	if item.text ~= "" then
		width = width + (item.glyph and dp(NEAR) or 0) + item.wide
	end
	return width
end

-- The protected buttons follow what is drawn.
local function placeButtons()
	local last = 0
	for _, item in ipairs(items) do
		local button = item.button
		button:SetShown(item.x ~= nil)
		if item.x then
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", bar, "TOPLEFT", item.x - dp(REACH), 0)
			button:SetSize(item.width + 2 * dp(REACH), bar:GetHeight())
			if item.def.side == "left" then
				last = item.x + item.width + dp(REACH)
			end
		end
	end
	local toggle = bar.toggle
	toggle:ClearAllPoints()
	toggle:SetPoint("TOPLEFT", bar, "TOPLEFT", last, 0)
	toggle:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
end

-- Waits for combat to end, so that a click never lands on the button of a neighbour. Until
-- then texts change where they stand.
local function layOut()
	local total = HUD.Root:GetWidth()
	local used = 2 * dp(EDGE) + dp(ICON)
	for _, item in ipairs(items) do
		item.width = isOn(item) and widthOf(item) or nil
		used = used + (item.width and item.width + dp(GAP) or 0)
	end
	for _, id in ipairs(GIVE) do
		local item = byId[id]
		if used > total and item and item.width then
			used = used - item.width - dp(GAP)
			item.width = nil
		end
	end

	local left, right = dp(EDGE), total - dp(EDGE) - dp(ICON)
	for _, item in ipairs(items) do
		item.x = nil
		if item.width and item.def.side == "left" then
			item.x = left
			left = left + item.width + dp(GAP)
		end
	end
	for i = #items, 1, -1 do
		local item = items[i]
		if item.width and item.def.side == "right" then
			right = right - dp(GAP) - item.width
			item.x = right
		end
		item:SetShown(item.x ~= nil)
		if item.x then
			item:ClearAllPoints()
			item:SetPoint("TOPLEFT", bar, "TOPLEFT", item.x, 0)
			item:SetSize(item.width, dp(Shell.High))
		end
	end
	bar.pill:ClearAllPoints()
	bar.pill:SetPoint("TOPLEFT", bar, "TOPLEFT", right - dp(12), -dp(2))
	bar.pill:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -dp(4), dp(2))
	placeButtons()
end

local function arrange()
	HUD.WhenSafe(layOut)
end

-- ---------------------------------------------------------------------------
-- Values
-- ---------------------------------------------------------------------------

local function measureText(item)
	local label = item.label
	if item.def.widest then
		label:SetText(item.def.widest)
	end
	item.wide = ceil(label:GetStringWidth())
	label:SetText(item.text or "")
end

-- Returns whether the item takes another amount of room than before.
local function update(item)
	local text, role = item.def.read()
	role = role or item.def.role or item.plain
	if role ~= item.label.role then
		Controls.Paint(item.label, role)
		if item.glyph then
			Controls.Paint(item.glyph, role == "onSurface" and "onSurfaceVariant" or role)
		end
	end
	if text == item.text then
		return false
	end
	local was, came = item.wide, (item.text == nil) ~= (text == nil)
	item.text = text
	item.label:SetText(text or "")
	if text and not (item.def.widest and was > 0) then
		measureText(item)
	end
	return came or item.wide ~= was
end

local function onEvent(item)
	if T.Settings.Get("status." .. item.def.id) and update(item) then
		arrange()
	end
end

local function tick()
	local moved = false
	for _, item in ipairs(items) do
		if item.def.every and T.Settings.Get("status." .. item.def.id) then
			item.wait = item.wait - TICK
			if item.wait <= 0 then
				item.wait = item.def.every
				moved = update(item) or moved
			end
		end
	end
	if moved then
		arrange()
	end
end

local function updateAll()
	for _, item in ipairs(items) do
		update(item)
	end
	arrange()
end

-- Nothing asks for numbers while the interface is hidden.
local function wake()
	if not ticker then
		ticker = C_Timer.NewTicker(TICK, tick)
	end
end

local function sleep()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

-- A button of the game, by its name or by a function that finds it.
local function find(press)
	if type(press) == "function" then
		return press()
	end
	return press and _G[press]
end

-- A button that presses one of the game's. left and right: frames of the game, or nil.
function Shell.Presser(parent, name, left, right)
	local button = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyUp")
	button:SetAttribute("useOnKeyDown", false)
	if left then
		button:SetAttribute("type1", "click")
		button:SetAttribute("clickbutton1", left)
	end
	if right then
		button:SetAttribute("type2", "click")
		button:SetAttribute("clickbutton2", right)
	end
	return button
end

local function resizeText(item)
	if item.text then
		measureText(item)
	end
	if item.glyph then
		item.label:SetPoint("LEFT", item, "LEFT", dp(ICON) + dp(NEAR), 0)
	end
end

local function create(def)
	local item = CreateFrame("Frame", nil, bar)
	item.def, item.wide, item.wait = def, 0, def.every or 0
	item.plain = (def.strong or def.icon) and "onSurface" or "onSurfaceVariant"
	if def.icon then
		item.glyph = Controls.Glyph(item, def.icon, ICON, def.role or "onSurfaceVariant", def.filled)
		item.glyph:SetPoint("LEFT")
	end
	item.label = Controls.Label(item, (def.strong or def.icon) and "labelMedium" or "bodySmall", def.role or item.plain)
	item.label:SetPoint("LEFT")
	Size.Bind(item, resizeText)
	for _, event in ipairs(def.events or {}) do
		item:RegisterEvent(event)
	end
	item:SetScript("OnEvent", onEvent)

	local button = Shell.Presser(bar, nil, find(def.press), find(def.pressRight))
	button:SetFrameLevel(bar:GetFrameLevel() + 10)
	Controls.Interactive(button, 12, "onSurface")
	if def.tell then
		button:HookScript("OnEnter", function(self)
			Shell.ShowTip(self, def.tell)
		end)
		button:HookScript("OnLeave", Shell.HideTip)
	end
	item.button = button
	items[#items + 1] = item
	byId[def.id] = item
end

local function layout(self)
	self:SetHeight(dp(Shell.High))
	arrange()
end

-- What the arrow at the end and the empty part do is decided in QuickSettings.lua.
local function addToggle()
	local pill = CreateFrame("Frame", nil, bar)
	pill:SetFrameLevel(bar:GetFrameLevel())
	Controls.Shape(pill, "secondaryContainer", 12, "BORDER")
	local strength = T.Spring.New("effectsFast", 0, function(value)
		pill:SetAlpha(value)
	end)
	pill:SetAlpha(0)
	bar.pill = pill
	bar.arrow = Controls.Glyph(bar, "keyboard_arrow_down", 20, "onSurfaceVariant")
	local toggle = CreateFrame("Button", "TonalUIQuickToggle", bar, "SecureHandlerClickTemplate")
	toggle:SetFrameLevel(bar:GetFrameLevel() + 5)
	toggle:RegisterForClicks("AnyUp")
	local over, open = false, false
	local function show()
		strength:To(open and 1 or over and 0.5 or 0)
	end
	toggle:SetScript("OnEnter", function()
		over = true
		show()
	end)
	toggle:SetScript("OnLeave", function()
		over = false
		show()
	end)
	function bar.SetOpen(now)
		open = now
		Controls.SetIcon(bar.arrow, now and "keyboard_arrow_up" or "keyboard_arrow_down")
		show()
	end
	bar.toggle = toggle
end

local function placeArrow(self)
	self:SetPoint("CENTER", bar, "RIGHT", -dp(EDGE) - dp(ICON / 2), 0)
end

HUD.Part(function()
	if not Shell.IsOn("status") then
		return
	end
	bar = CreateFrame("Frame", "TonalUIStatusBar", HUD.Root)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:EnableMouse(true)
	local back = Controls.Line(bar, "surfaceContainer")
	back:SetAllPoints(bar)
	HUD.Veil(back)
	Shell.Bar = bar
	addToggle()
	local holder = CreateFrame("Frame", nil, bar)
	Size.Bind(holder, function()
		placeArrow(bar.arrow)
	end)
	for _, def in ipairs(Shell.Items) do
		create(def)
	end
	HUD.Bind(bar, layout)
	bar:SetScript("OnShow", wake)
	bar:SetScript("OnHide", sleep)
	wake()
	updateAll()
	if IsInGuild() then
		C_GuildInfo.GuildRoster()
	end
	T.Listen("HudChanged", updateAll)
	-- The game's own options for the clock.
	bar:RegisterEvent("CVAR_UPDATE")
	bar:SetScript("OnEvent", function(_, _, name)
		if name == "timeMgrUseLocalTime" or name == "timeMgrUseMilitaryTime" then
			onEvent(byId.clock)
			onEvent(byId.date)
		end
	end)
end)
