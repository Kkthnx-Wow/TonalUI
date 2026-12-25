--[[-----------------------------------------------------------------------------
	The inventory with a controller: the game's one window for all bags, with our sections in it.

	A window of our own cannot be used there. The d-pad, the button that uses an item and the hints
	below belong to the game's code, which trusts no button and no window of an addon in a fight. So
	the window, its buttons, its hints and its keys stay the game's. After the game has laid out its
	items (ContainerFrame.lua:1080), this file gives them other places. The look is in
	Windows/Bags.lua; without this file the game's order is back, in our look.

	- No field is written into the game's frames, and none of its functions that fill or build the
	  window is called.
	- The d-pad walks a strict grid here. Sections are none, so it is told to look for the next button
	  by direction. An addon may tell it only outside of a fight. Bags that open in a fight therefore
	  show one grid in our order, without headings, and the sections come when the fight ends.
	- The player can turn to the mouse without a reload. Then the game lays the bags out by itself.
	- While the window is open an item keeps its place: a used up one leaves a gap, a new one goes to
	  the end of its section. So nothing slips under the button about to be pressed.
	- No frame is made after login. The game's navigation listens to CreateFrame.

	Favorites, junk marks and the bags of other characters need the mouse. Marks show here too.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Bars, Look, Media, Theme, dp = T.L, T.HUD, T.Bars, T.Look, T.Media, T.Theme, T.dp
local ipairs, pairs, next, type, wipe, max, min, floor, ceil = ipairs, pairs, next, type, wipe, math.max, math.min, math.floor, math.ceil
local CreateFrame, hooksecurefunc, InCombatLockdown, issecretvalue = CreateFrame, hooksecurefunc, InCombatLockdown, issecretvalue

local Inventory = T.Inventory
local Store, Rules = Inventory.Store, Inventory.Rules

-- In the units of the window. A slot is 37 with 5 to the next one (ContainerFrame.lua:26-28 and its
-- template). SIDE is what the items keep on both sides, as WIDE in Windows/Bags.lua, where the game
-- keeps the MONEY 8 from the edge (2784). BASE is how far above the money they begin; the game has 4
-- (3033), too little to tell the money from the bags. OVER is the game's room above them (2992) with
-- the 20 of Windows/Bags.lua and the 8 that BASE has more.
local SIZE, STEP, SIDE, MONEY, OVER, BASE = 37, 42, 12, 8, 63 + 20 + 8, 12
-- A heading is titleSmall, 20 high, 4 above its slots; 16 to the next section (as in Window.lua).
local HEAD, HEAD_GAP, SECTION_GAP = 20, 4, 16
-- The number beside a heading, and what a heading keeps from the next one in its line.
local NUMBER_GAP, WORDS_GAP = 8, 16
-- Marks are a glyph of 12 on a disc of 16, as in Slot.lua.
local DISC, GLYPH = 16, 12
local LEAST, MOST = 10, 20
-- Items that load late come one by one, so a short time is one change (as in Window.lua).
local WAIT = 0.2

local window, money, layer
local slots = {}      -- bag * 1000 + slot -> button, as the game handed them out
local locked = {}     -- the slots that only open with an authenticator
local bags = {}       -- the bags whose items show
local plan            -- "sections" or "grid" while the window has our places
local columns = LEAST
local sections = {}   -- of the plan "sections": { id, name, records }, in their order
local line = {}       -- of the plan "grid": buttons from the upper left, without the bags
local member = {}     -- record -> true once it has a place
local held = {}       -- record -> whether an item lay there when the places were made
local free = {}       -- { button, record, count }: one slot for all free ones of a kind
local placed = {}     -- button -> true
local stale = false   -- an item came or went since then
local renew = false   -- the whole order anew as soon as the fight is over
local loose = false   -- the d-pad was told to leave the grid since the window was shown
local high = 0        -- of everything between the field and the money
local headings = {}
local row = {}        -- { button } for each bag, for its section
local barred = {}     -- the bag buttons we gave a place

local function buttonOf(record)
	return slots[record.bag * 1000 + record.slot]
end

-- Outside of a fight, and the game takes calls to its navigation (SecureHelper.lua:26).
local function calm()
	return not InCombatLockdown() and not C_RestrictedActions.IsAddOnRestrictionActive(Enum.AddOnRestrictionType.Combat)
end

local function mayMove()
	local first = window.Items[1]
	return HUD.MayMove(window) and (not first or HUD.MayMove(first))
end

local function byKind()
	return T.Settings.Get("inventory.view") == "categories"
end

-- ---------------------------------------------------------------------------
-- What stands where
-- ---------------------------------------------------------------------------

-- One slot stands for all free ones of a kind of bag. It keeps its place as long as it is free.
-- The free slots of the keyring are left out: only keys go there.
local function countFree()
	local kinds = {} -- family -> the free slots of its bags
	-- Where an item was used up in a fight, the pointer still stands on the button.
	local chosen = SmartNavigation:GetCurrentButton()
	wipe(free)
	for _, bag in ipairs(bags) do
		local size, family = Store.Size(bag)
		family = family or 0
		for slot = 1, bag ~= Store.KEYRING and size or 0 do
			local record = Store.Record(bag, slot)
			if not record.link and buttonOf(record) then
				local kind = kinds[family]
				if not kind then
					kind = { count = 0 }
					kinds[family] = kind
				end
				kind.count = kind.count + 1
				-- In the grid a gap may stand for them, or there would be two empty slots.
				local better
				if plan == "grid" then
					better = not kind.record or member[record] and not member[kind.record]
				else
					better = not member[record] and (not kind.record or buttonOf(record) == chosen)
				end
				if better then
					if not kind.record then
						free[#free + 1] = kind
					end
					kind.record, kind.button = record, buttonOf(record)
				end
			end
		end
	end
end

local function sectionOf(id)
	for _, section in ipairs(sections) do
		if section.id == id then
			return section
		end
	end
	local section = { id = id, name = Rules.Name(id), records = {} }
	sections[#sections + 1] = section
	return section
end

-- What came in while the window is open.
local function addNew()
	for _, bag in ipairs(bags) do
		for slot = 1, Store.Size(bag) or 0 do
			local record = Store.Record(bag, slot)
			local button = record.key and not member[record] and buttonOf(record)
			if button then
				member[record] = true
				if plan == "grid" then
					table.insert(line, 1, button)
				else
					local records = sectionOf(Rules.File(record)).records
					records[#records + 1] = record
				end
			end
			held[record] = record.key ~= nil
		end
	end
	if plan == "sections" then
		countFree()
	elseif byKind() then
		countFree()
		for _, kind in ipairs(free) do
			if not member[kind.record] then
				member[kind.record] = true
				table.insert(line, 1, kind.button)
			end
		end
	end
end

-- The whole order anew, for bags that just opened.
local function arrange()
	wipe(sections)
	wipe(line)
	wipe(member)
	wipe(held)
	wipe(free)
	local kinds = byKind()
	plan = kinds and calm() and "sections" or "grid"
	if kinds then
		for _, section in ipairs((Rules.Sections(bags))) do
			if plan == "sections" then
				sections[#sections + 1] = section
			end
			for _, record in ipairs(section.records) do
				local button = buttonOf(record)
				member[record] = true
				if plan == "grid" and button then
					line[#line + 1] = button
				end
			end
		end
		if plan == "grid" then
			-- At the end of the items here; what comes later goes in front.
			countFree()
			for _, kind in ipairs(free) do
				member[kind.record] = true
				line[#line + 1] = kind.button
			end
		end
	else
		for _, bag in ipairs(bags) do
			for slot = 1, Store.Size(bag) or 0 do
				local record = Store.Record(bag, slot)
				local button = buttonOf(record)
				if button then
					member[record] = true
					line[#line + 1] = button
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Places
-- ---------------------------------------------------------------------------

local function heading(index)
	local head = headings[index]
	if not head then
		head = { name = layer:CreateFontString(nil, "ARTWORK"), count = layer:CreateFontString(nil, "ARTWORK") }
		Look.Words(head.name, "onNightVariant", true, 14)
		Look.Words(head.count, "onNightVariant", true, 12)
		head.count:SetPoint("LEFT", head.name, "RIGHT", NUMBER_GAP, 0)
		headings[index] = head
	end
	head.name:Show()
	head.count:Show()
	return head
end

local function hideHeadings(from)
	for i = from, #headings do
		headings[i].name:Hide()
		headings[i].count:Hide()
	end
end

-- Column from the left, y down from the first line. With draw the button goes there. The game hangs
-- its items on the money as well, which stands higher when currencies show.
local function put(button, column, y, draw)
	if draw and button then
		placed[button] = true
		button:ClearAllPoints()
		button:SetPoint("BOTTOMRIGHT", money, "TOPRIGHT", (column + 1 - columns) * STEP + MONEY - SIDE, BASE + high - y - SIZE)
	end
end

-- Every row starts at a column of the same grid, so that the d-pad finds what is above and below.
-- at is where the last section ended: line, column and height of the line.
local function putSection(index, name, sum, things, at, draw)
	local head = heading(index)
	head.name:SetText(name)
	head.count:SetText(sum)
	-- One column stays free between two sections of a line, and a heading may reach into it.
	local words = head.name:GetStringWidth() + NUMBER_GAP + head.count:GetStringWidth()
	local wide = min(columns, max(#things, ceil((words + WORDS_GAP - (STEP + STEP - SIZE)) / STEP)))
	if at.column > 0 and (at.column + wide > columns or at.column * STEP + words > columns * STEP - (STEP - SIZE)) then
		at.y, at.column, at.high = at.y + at.high + SECTION_GAP, 0, 0
	end
	local top = at.y + HEAD + HEAD_GAP
	for i, thing in ipairs(things) do
		put(thing.button or buttonOf(thing), at.column + (i - 1) % columns, top + floor((i - 1) / columns) * STEP, draw)
	end
	if draw then
		head.name:ClearAllPoints()
		head.name:SetPoint("LEFT", money, "TOPRIGHT", (at.column - columns) * STEP + STEP - SIZE + MONEY - SIDE, BASE + high - at.y - HEAD / 2)
	end
	at.high = max(at.high, HEAD + HEAD_GAP + ceil(#things / columns) * STEP - (STEP - SIZE))
	at.column = at.column + wide + 1
end

-- The bags from left to right, as the shoulder buttons step through them.
local function eachBag(fn)
	local bar = _G.GamepadBagBar
	for _, bag in ipairs(Store.BAGS) do
		local button = bar and bar:GetBagButton(bag)
		if button then
			barred[button] = true
			fn(button, bag)
		end
	end
end

local function putSections(draw)
	local at, n = { column = 0, y = 0, high = 0 }, 0
	for _, section in ipairs(sections) do
		local sum = 0
		for _, record in ipairs(section.records) do
			if record.key then
				sum = sum + 1
			end
		end
		n = n + 1
		putSection(n, section.name, sum, section.records, at, draw)
	end
	if #free > 0 then
		local sum = 0
		for _, kind in ipairs(free) do
			sum = sum + kind.count
		end
		n = n + 1
		putSection(n, L["Free slots"], sum, free, at, draw)
	end
	local y = n > 0 and at.y + at.high + SECTION_GAP or 0
	if #locked > 0 then
		for i, button in ipairs(locked) do
			put(button, i - 1, y, draw)
		end
		y = y + SIZE + SECTION_GAP
	end
	-- Named, because a bag looks like an item and the button that uses one folds the other.
	wipe(row)
	eachBag(function(button) row[#row + 1] = { button = button } end)
	at.column, at.y, at.high = 0, y, 0
	putSection(n + 1, L["Bags"], "", row, at, draw)
	hideHeadings(n + 2)
	return y + at.high
end

-- Without a hole from the lower right corner, as the d-pad needs it while it walks the grid.
local function putGrid(draw)
	hideHeadings(1)
	local all = {}
	for _, list in ipairs({ locked, line }) do
		for _, button in ipairs(list) do
			all[#all + 1] = button
		end
	end
	eachBag(function(button) all[#all + 1] = button end)
	local rows = ceil(#all / columns)
	for i, button in ipairs(all) do
		local back = #all - i
		put(button, columns - 1 - back % columns, (rows - 1 - floor(back / columns)) * STEP, draw)
	end
	return rows * STEP - (STEP - SIZE)
end

local function measure(draw)
	return (plan == "sections" and putSections or putGrid)(draw)
end

-- As many slots in a row as the player chose. A window that is too high for the screen gets more, one
-- that would lie over the controller buttons fewer.
local function chooseColumns()
	local scale, margin, root = Bars.Scaled(window:GetParent()), dp(T.Shell.MARGIN), HUD.Root
	local x, y = T.Bags.Corner(scale, LEAST * STEP - (STEP - SIZE) + 2 * SIDE)
	local most, buttons = MOST, _G.GamepadMainActionBarFrame
	local right = buttons and buttons:IsShown() and buttons:GetRight()
	-- Without an answer the player's number counts.
	if right and not issecretvalue(right) then
		local room = (root:GetWidth() - right * Bars.Scaled(buttons) - margin) / scale - x
		most = max(LEAST, min(MOST, floor((room - 2 * SIDE + STEP - SIZE) / STEP)))
	end
	columns = min(T.Settings.Get("inventory.columns"), most)
	-- With room for one more line of a section, for what comes in while the window is open.
	local room = (root:GetHeight() - margin) / scale - y - OVER - window:CalculateExtraHeight() - STEP - HEAD - HEAD_GAP
	while columns < most and measure(false) > room do
		columns = columns + 1
	end
end

local function resize()
	window:SetSize(columns * STEP - (STEP - SIZE) + 2 * SIDE, high + OVER + window:CalculateExtraHeight())
end

local function putAll()
	wipe(placed)
	measure(true)
	for _, button in ipairs(window.Items) do
		if not placed[button] then
			-- As the game leaves the items of a closed bag: without a place they are not there.
			button:ClearAllPoints()
		end
	end
end

-- Brings the order up to date. True when the places changed.
local function update()
	if plan and not stale then
		return false
	end
	stale = false
	if not plan then
		arrange()
		addNew()
		chooseColumns()
	else
		addNew()
	end
	high = measure(false)
	return true
end

-- ---------------------------------------------------------------------------
-- Signs on the slots
-- ---------------------------------------------------------------------------

-- Button -> its parts, made when first needed. Textures and texts only, so also in a fight.
local numbers, discs, glyphs, tints = {}, {}, {}, {}

local function numberOn(button)
	local text = numbers[button]
	if not text then
		text = button:CreateFontString(nil, "OVERLAY")
		Media.Font(text, Media.Medium, 14, "OUTLINE")
		text:SetPoint("BOTTOMRIGHT", -5, 2)
		numbers[button] = text
		text:SetTextColor(1, 1, 1)
	end
	return text
end

local function markOn(button)
	if not glyphs[button] then
		local disc = Look.Shape(button, "night", DISC / 2, "OVERLAY", 5)
		Look.Place(disc, DISC, DISC, button, (DISC - SIZE) / 2 + 1, (DISC - SIZE) / 2 + 1)
		local glyph = Look.Glyph(button, "star", GLYPH, "onNight", true)
		glyph:SetPoint("CENTER", button, "BOTTOMLEFT", DISC / 2 + 1, DISC / 2 + 1)
		discs[button], glyphs[button] = disc, glyph
	end
	return glyphs[button]
end

local function paintTint(texture)
	texture:SetVertexColor(Theme.Color("tertiaryContainer"))
end

local function tintOn(button)
	local tint = tints[button]
	if not tint then
		tint = button:CreateTexture(nil, "BACKGROUND", nil, 0)
		tint:SetAllPoints(button)
		tint:SetTexture(Media.IconShape)
		Theme.Bind(tint, paintTint)
		tints[button] = tint
	end
	return tint
end

local function hide(part)
	if part then
		part:Hide()
	end
end

local function drawSigns()
	if not plan then
		return
	end
	for _, button in ipairs(window.Items) do
		local bag = button:GetBagID()
		local record = Store.Record(bag, button:GetID())
		hide(numbers[button])
		local mark = record and Rules.Mark(record)
		if mark then
			local glyph = markOn(button)
			Look.SetIcon(glyph, mark == "favorite" and "star" or "paid")
			glyph:Show()
			discs[button]:Show()
		else
			hide(glyphs[button])
			hide(discs[button])
		end
		-- A slot of a bag for one kind of thing, as with the mouse.
		if record and not record.link and (select(2, Store.Size(bag)) or 0) ~= 0 then
			tintOn(button):Show()
		else
			hide(tints[button])
		end
	end
	for _, kind in ipairs(free) do
		if kind.count > 1 then
			local text = numberOn(kind.button)
			text:SetText(kind.count)
			text:Show()
		end
	end
end

-- ---------------------------------------------------------------------------
-- The d-pad
-- ---------------------------------------------------------------------------

local later, whenCalm -- below

-- The backpack has a jump to the portrait and back (ContainerFrame.lua, SmartNavPanelInfoAdded), the game
-- sets it anew each time the bags open. With sections the way up leads there by itself, and the jump
-- would pass by all items.
local function freeWalk()
	if plan ~= "sections" or not window:IsShown() then
		return
	end
	if not calm() then
		-- The game's grid does until it ends.
		later()
		return
	end
	local backpack = _G.GamepadBagBar:GetBagButton(0)
	if backpack then
		SmartNavigation_ClearJumpNavigationOverridesInDirection(backpack, SMART_NAV_INPUT_DIRECTION.UP)
		SmartNavigation_ClearJumpNavigationOverridesInDirection(window.PortraitButton, SMART_NAV_INPUT_DIRECTION.DOWN)
	end
	SmartNavigation:SetUseGridNavigation(window, false)
	loose = true
end

-- ---------------------------------------------------------------------------
-- Following the game
-- ---------------------------------------------------------------------------

local function redraw()
	resize()
	putAll()
	T.Bags.Place()
	drawSigns()
end

-- A fight that begins in the frame in which the bags open, or a window shown again in a fight, has the game's
-- grid on, and sections have holes.
-- Runs before the game looks where its buttons are now (ContainerFrame.lua:2866-2872).
local function regrid()
	if plan == "sections" and not loose and window:IsShown() and not calm() and mayMove() then
		plan = nil
		update()
		redraw()
		later()
	end
end

-- After a fight in which the window opened, could not be moved or should have changed.
local function afterFight()
	if not (window:IsShown() and next(slots)) then
		return
	end
	if not calm() then
		later()
		return
	end
	if renew or plan == "grid" and byKind() then
		plan = nil
	end
	renew = false
	if update() then
		redraw()
	end
	freeWalk()
end

-- The game's own answer to the end of the fight comes first.
function whenCalm()
	C_Timer.After(0, afterFight)
end

-- The game may hold on to its navigation a little longer than to its fight. While it tells of the change
-- it still answers no (RestrictedActionsDocumentation.lua), so whenCalm waits a frame here too.
local waiter = CreateFrame("Frame")
waiter:SetScript("OnEvent", function(self, event)
	self:UnregisterEvent(event)
	whenCalm()
end)

function later()
	if InCombatLockdown() then
		HUD.WhenSafe(whenCalm)
	else
		waiter:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
	end
end

-- With the mouse nothing of ours stays in the window. T.Pad.On() answers for the whole session, so the
-- game is asked.
local function steppedBack()
	if InputUtil.IsGamepadUIEnabled() then
		return false
	end
	if next(barred) or next(slots) then
		plan, stale, renew, loose = nil, false, false, false
		wipe(slots)
		wipe(locked)
		wipe(bags)
		wipe(free)
		hideHeadings(1)
		for _, parts in ipairs({ numbers, discs, glyphs, tints }) do
			for _, part in pairs(parts) do
				part:Hide()
			end
		end
		-- The game forgets them where they are, and they would lie on the items.
		for button in pairs(barred) do
			if HUD.MayMove(button) then
				button:ClearAllPoints()
				barred[button] = nil
			end
		end
		Store.Want(false)
	end
	return true
end

local function readSlots()
	if steppedBack() then
		return
	end
	wipe(slots)
	wipe(locked)
	wipe(bags)
	plan, renew = nil, false
	for _, button in ipairs(window.Items) do
		if button:IsExtended() then
			-- The game counts them down, so they stand from the last to the first.
			table.insert(locked, 1, button)
		else
			slots[button:GetBagID() * 1000 + button:GetID()] = button
		end
	end
	local bar = _G.GamepadBagBar
	for _, bag in ipairs(Store.BAGS) do
		local button = bar and bar:GetBagButton(bag)
		if slots[bag * 1000 + 1] and not (button and button.isCollapsed) then
			bags[#bags + 1] = bag
		end
	end
	local backpack = bar and bar:GetBagButton(0)
	if backpack and backpack.isCollapsed then
		wipe(locked)
	end
	-- The game may hear of another bag before the store does, so the store reads them all again.
	Store.Dirty()
	Store.Want(true)
end

local function sizeWindow()
	if steppedBack() then
		return
	end
	if next(slots) and mayMove() then
		update()
		resize()
	end
end

local function layOut()
	if steppedBack() or not next(slots) then
		return
	end
	if not mayMove() then
		-- The game's own order stands until the fight is over.
		plan = nil
		wipe(free)
		hideHeadings(1)
		later()
		return
	end
	update()
	putAll()
	if plan == "sections" then
		if not loose then
			C_Timer.After(0, regrid)
		end
	elseif byKind() then
		later()
	end
end

-- The first step of the game's Update, right before the navigation looks for the buttons again
-- (ContainerFrame.lua, UpdateSearchBox).
local function follow()
	if not next(slots) or not plan then
		return
	end
	Store.Flush()
	if not stale then
		return
	end
	if not mayMove() then
		later()
		return
	end
	update()
	resize()
	putAll()
	T.Bags.Place()
end

local function changed(records)
	for _, record in ipairs(records) do
		if held[record] ~= nil and held[record] ~= (record.key ~= nil) then
			stale = true
			return
		end
	end
end

local function closed()
	-- Also when only what is around it is hidden: the game forgets how the d-pad walked.
	loose = false
	if window:IsShown() then
		return
	end
	Store.Want(false)
	plan = nil
	wipe(slots)
end

-- The whole order anew while the bags are open. One grid instead of sections keeps the free way of the
-- d-pad until the next opening: in the game's grid only the jump that freeWalk took leads to the portrait.
local function orderAnew()
	if not (window:IsVisible() and next(slots)) then
		return
	end
	if not calm() then
		renew = true
		later()
		return
	end
	plan = nil
	update()
	redraw()
	freeWalk()
end

local function settingChanged(key)
	if key == "inventory.view" or key == "inventory.columns" then
		orderAnew()
	end
end

local coming = false

local function sortLate()
	coming = false
	for _, section in ipairs(plan == "sections" and sections or {}) do
		for _, record in ipairs(section.records) do
			if record.key and Rules.File(record) ~= section.id then
				orderAnew()
				return
			end
		end
	end
end

-- The game knows the quality of an item later than its kind, and junk goes by quality.
local function loaded()
	if not coming and plan == "sections" then
		coming = true
		C_Timer.After(WAIT, sortLate)
	end
end

-- Without one of these the order cannot be ours, and the window keeps the game's in our look.
local checked, complete

local function need(object, label, names)
	for _, name in ipairs(names) do
		if type(object and object[name]) ~= "function" then
			T.Fire("GameLacks", label .. name)
			complete = false
		end
	end
end

local function works()
	if not checked then
		checked, complete = true, true
		need(_G.ContainerFrameCombinedBags, "ContainerFrameCombinedBags.", { "UpdateItemSlots", "UpdateFrameSize", "UpdateItemLayout", "UpdateFilterIcon", "UpdateItems", "CalculateExtraHeight" })
		need(_G.GamepadBagBar, "GamepadBagBar.", { "GetBagButton" })
		need(_G.SmartNavigation, "SmartNavigation.", { "SetUseGridNavigation", "GetCurrentButton" })
		need(_G, "", { "SmartNavigation_ClearJumpNavigationOverridesInDirection" })
		need(_G.C_RestrictedActions, "C_RestrictedActions.", { "IsAddOnRestrictionActive" })
	end
	return complete
end

-- For Windows/Bags.lua, which is built first and keeps the same margins.
Inventory.Pad = { Works = works }

HUD.Part(function()
	window = _G.ContainerFrameCombinedBags
	if not (window and _G.GamepadBagBar and T.Pad.On() and T.Settings.Get("inventory.on")) then
		return
	end
	if not works() then
		return
	end
	money = window.MoneyFrame
	layer = CreateFrame("Frame", nil, window)
	layer:SetAllPoints(window)
	Store.Start()
	T.Listen("InventoryChanged", changed)
	T.Listen("InventoryItemsLoaded", loaded)
	T.Listen("SettingChanged", settingChanged)
	T.Listen("SizeChanged", orderAnew)
	T.Listen("ProfileChanged", orderAnew)
	hooksecurefunc(window, "UpdateItemSlots", readSlots)
	hooksecurefunc(window, "UpdateFrameSize", sizeWindow)
	hooksecurefunc(window, "UpdateItemLayout", layOut)
	hooksecurefunc(window, "UpdateFilterIcon", follow)
	hooksecurefunc(window, "UpdateItems", drawSigns)
	-- A frame later, when the game's navigation knows the window.
	window:HookScript("OnShow", function() C_Timer.After(0, freeWalk) end)
	window:HookScript("OnHide", closed)
end)
