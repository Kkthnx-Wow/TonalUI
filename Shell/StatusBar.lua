--[[-----------------------------------------------------------------------------
	The bar along the upper edge. What is drawn may change at any time. Clicks land on
	invisible protected buttons above it, which press buttons of the game, so that windows
	open in combat too. Those buttons only move out of combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Shell, Controls, Size, dp = T.HUD, T.Shell, T.Controls, T.Size, T.dp
local ipairs, ceil, floor, max, min, type = ipairs, math.ceil, math.floor, math.max, math.min, type
local C_Timer = C_Timer

-- In dp.
local EDGE, GAP, ICON, NEAR, REACH, DOT, NEAR_DOT = 16, 16, 16, 5, 8, 6, 2
local TICK = 0.5

-- Goes first when there is no room: from the middle of the screen outwards.
local GIVE = { "coords", "itemlevel", "fps", "experience", "date", "guild", "friends", "messages", "money", "ammo", "bags", "armor", "mail", "latency", "zone" }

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
local function placeButtons(last)
	for _, item in ipairs(items) do
		local button = item.button
		button:SetShown(item.x ~= nil)
		if item.x then
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", bar, "TOPLEFT", item.x - dp(REACH), 0)
			button:SetSize(item.width + 2 * dp(REACH), bar:GetHeight())
		end
	end
	local toggle = bar.toggle
	toggle:ClearAllPoints()
	toggle:SetPoint("TOPLEFT", bar, "TOPLEFT", last, 0)
	toggle:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
end

-- Puts the items of one list side by side from x on. Returns where the next one would start.
local function line(ids, x)
	for _, id in ipairs(ids) do
		local item = byId[id]
		if item and item.width then
			item.x = x
			x = x + item.width + dp(GAP)
		end
	end
	return x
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

	local order = Shell.Order()
	for _, item in ipairs(items) do
		item.x, item.atEnd = nil, false
	end
	for _, id in ipairs(order.right) do
		if byId[id] then
			byId[id].atEnd = true
		end
	end
	local left = line(order.left, dp(EDGE))
	local wide = line(order.middle, 0) - dp(GAP)
	local right = total - dp(EDGE) - dp(ICON) - line(order.right, 0)
	line(order.right, right)
	local last = left
	if wide > 0 then
		-- In the middle of the screen, unless a side needs the room.
		last = line(order.middle, max(left, min(floor((total - wide) / 2), right - dp(GAP) - wide)))
	end
	for _, item in ipairs(items) do
		item:SetShown(item.x ~= nil)
		if item.x then
			item:ClearAllPoints()
			item:SetPoint("TOPLEFT", bar, "TOPLEFT", item.x, 0)
			-- In a frame without width the game does not measure the text, ever.
			item:SetSize(max(1, item.width), dp(Shell.High))
		end
	end
	bar.pill:ClearAllPoints()
	bar.pill:SetPoint("TOPLEFT", bar, "TOPLEFT", right - dp(12), -dp(2))
	bar.pill:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -dp(4), dp(2))
	placeButtons(last > dp(EDGE) and last - dp(GAP) + dp(REACH) or 0)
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

-- The pill behind the open panel is light with more contrast. Red words could not be read there, so only the icon warns.
local function paint(item)
	local role = item.role
	local onPill = item.atEnd and bar.open
	local words = onPill and "onSecondaryContainer" or role
	if words ~= item.label.role then
		Controls.Paint(item.label, words)
	end
	if item.glyph then
		local sign = onPill and (role == "danger" and "errorOnPill" or words) or role == "onSurface" and "onSurfaceVariant" or role
		if sign ~= item.glyph.role then
			Controls.Paint(item.glyph, sign)
		end
	end
end

-- Returns whether the item takes another amount of room than before.
local function update(item)
	local text, role = item.def.read()
	item.role = role or item.def.role or item.plain
	paint(item)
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

local function drawDot(item)
	if item.dot then
		item.dot:SetShown(item.def.dot())
	end
end

-- For what an item only knows itself, such as that its window was opened.
function Shell.DrawDots()
	for _, item in ipairs(items) do
		drawDot(item)
	end
end

local function onEvent(item)
	drawDot(item)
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
		drawDot(item)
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

-- Material's small badge: 6 across, without a number (BadgeTokens.kt). It lies in the room that an item
-- has on its right anyway, so nothing moves when it comes. NEAR_DOT keeps it from reading as part of the time.
local function placeDot(self)
	self:SetSize(T.dpEven(DOT), T.dpEven(DOT))
	self:SetPoint("CENTER", self:GetParent().label, "TOPRIGHT", dp(DOT / 2) + dp(NEAR_DOT), -dp(DOT / 2))
end

local function addDot(item)
	item.dot = CreateFrame("Frame", nil, item)
	Controls.Shape(item.dot, "danger", DOT / 2)
	item.dot:Hide()
	Size.Bind(item.dot, placeDot)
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
	if def.dot then
		addDot(item)
	end
	for _, event in ipairs(def.events or {}) do
		-- What others in the group put on is no news here.
		if event:find("^UNIT_") then
			item:RegisterUnitEvent(event, "player")
		else
			item:RegisterEvent(event)
		end
	end
	item:SetScript("OnEvent", onEvent)

	local button = Shell.Presser(bar, nil, find(def.press))
	button:SetFrameLevel(bar:GetFrameLevel() + 10)
	Controls.Interactive(button, 12, "onSurface")
	if def.tell then
		button:HookScript("OnEnter", function(self)
			Shell.ShowTip(self, def.tell)
		end)
		button:HookScript("OnLeave", Shell.HideTip)
	elseif def.people then
		button:HookScript("OnEnter", function(self)
			if def.refresh then
				def.refresh()
			end
			Shell.PeopleCard.Open(self, def.people)
		end)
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
	local ground = Controls.Shape(pill, "secondaryContainer", 12, "BORDER")
	local light = Controls.Shape(pill, "onSurface", 12, "BORDER", 1)
	-- The pill shows while the panel is open, as behind the open page of a navigation rail.
	pill.on = T.Tween.New("indicator", 0, function(value)
		ground:SetAlpha(value)
	end)
	pill.hover = T.Tween.New("state", 0, function(value)
		light:SetAlpha(value)
	end)
	ground:SetAlpha(0)
	light:SetAlpha(0)
	bar.pill = pill
	bar.arrow = Controls.Glyph(bar, "keyboard_arrow_down", 20, "onSurfaceVariant")
	local toggle = CreateFrame("Button", "TonalUIQuickToggle", bar, "SecureHandlerClickTemplate")
	toggle:SetFrameLevel(bar:GetFrameLevel() + 5)
	toggle:RegisterForClicks("AnyUp")
	local over, open = false, false
	local function show()
		pill.on:To(open and 1 or 0)
		pill.hover:To(over and Controls.Hover or 0)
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
		open, bar.open = now, now
		for _, item in ipairs(items) do
			paint(item)
		end
		Controls.Paint(bar.arrow, now and "onSecondaryContainer" or "onSurfaceVariant")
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
