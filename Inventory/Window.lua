--[[-----------------------------------------------------------------------------
	The inventory window (phase 3 of the design): a top row with title, sort and close, the
	search bar, the slots of the bags, then the bags themselves, the money, the currencies the
	player watches and how full the bags are. The slots stand in sections by kind (Rules), or all
	in one grid as they lie in the bags.

	It opens and closes with the game's bags (Takeover). While it is closed the store only
	marks bags, and nothing is drawn.

	Card (design, section 5): modelled on the navigation drawer container, surfaceContainerLow,
	radius 16 on all four corners and padding 16. Recorded adaptation: it floats free over the
	world, so it has all four corners and a shadow.

	Its options are on the settings page "Inventory"; `/tonal inventory` turns it on and off too.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Bars, Shell, Controls, Theme, Media, Size, dp = T.L, T.HUD, T.Bars, T.Shell, T.Controls, T.Theme, T.Media, T.Size, T.dp
local ipairs, pairs, select, wipe, tostring, max, min, floor, ceil = ipairs, pairs, select, wipe, tostring, math.max, math.min, math.floor, math.ceil
local CreateFrame, hooksecurefunc = CreateFrame, hooksecurefunc
local BreakUpLargeNumbers, AbbreviateNumbers, strlenutf8 = BreakUpLargeNumbers, AbbreviateNumbers, strlenutf8

local Inventory = T.Inventory
local Store, Rules, Slot, Takeover = Inventory.Store, Inventory.Rules, Inventory.Slot, Inventory.Takeover
local Window = {}
Inventory.Window = Window

-- The most slots per row, for the setting and for a window that would not fit on the screen.
local MOST = 20

T.Options.Register({ key = "inventory.on", type = "toggle", default = false, reload = true, page = "inventory", name = L["Inventory"], desc = L["One window for all your bags, in place of the game's"] })
T.Options.Register({ key = "inventory.view", type = "choice", values = { "categories", "unified" }, labels = { L["Categories"], L["One grid"] }, default = "categories", page = "inventory", name = L["View"], desc = L["Sorted by kind, or as the items lie in your bags"] })
-- At least as many as the bags and a full purse need side by side under the grid.
T.Options.Register({ key = "inventory.columns", type = "range", min = 10, max = MOST, step = 1, default = 10, page = "inventory", name = L["Slots per row"], desc = L["More make the window wider and lower"], show = tostring })

-- In dp.
local RADIUS, PAD = 16, 16
-- Small top app bar 64 high, its trailing icons 4 from the edge; the search bar 56 (design,
-- section 5). The bags below the grid are 32: smaller than a slot so they do not read as items.
local TOP, EDGE, SEARCH_HEIGHT, BAG, ROW = 64, 4, 56, 32, 12
-- Capacity: a linear progress indicator 4 high, the count in labelMedium beside it.
local THICK = 4
-- How high the strip under the slots of a bag for one kind of thing is.
local STRIP = 2
-- A currency: labelLarge is 20 high (line height token), its icon 16 as the coins beside it, 4
-- between the two and 16 to the next one (the 4 dp grid; no token, UNCONFIRMED).
-- A section: its heading titleSmall, 20 high (line height token), 4 above its slots; 16 to the next
-- section beside or below it (design, section 5: no token in the pinned set, UNCONFIRMED).
local HEAD, HEAD_GAP, SECTION_GAP = 20, 4, 16
-- Seconds between looks whether the pointer left the slots, only while a new order waits for that.
local WAIT = 0.2
local TOKEN, TOKEN_ICON, TOKEN_GAP = 20, 16, 16

local frame
local missing = false -- slots that could not be made in combat
local search, money, count, capacity, sort, close, view, others
local grid               -- the place of the slots, with the headings on it
local headings = {}      -- made when first needed
local filed = {}         -- record -> what it was when the sections were laid out
local tiles = {}         -- button -> Store.Group of the bags whose free slots it stands for
local lanes = {}         -- bag -> what its slots lie on, one for each row
local placed = {}        -- button -> true for the slots the last layout shows
local waiting            -- the ticker that waits for the pointer to leave the slots
local nothing            -- the line that stands in for the slots when the search finds nothing
local blank = false      -- whether it does
local inUse = {}         -- bag -> true for the bags the grid shows
local bagButtons = {}
local tokens = {}        -- the currencies: buttons, made when first needed
local watched = {}       -- what they show: { icon, text, id }
local focused -- the bag whose slots stand out while the pointer is on it

-- The bags in the order they are shown: backpack, bags, reagent bag, and the keyring when the
-- game shows it (Camelot's MainMenuBarBagButtons.lua:116, 141-154).
local function bags()
	local list = { 0, 1, 2, 3, 4, 5 }
	if C_ActionBar and C_ActionBar.ShouldShowKeyring and C_ActionBar.ShouldShowKeyring() and GetCVarBool("showKeyring") then
		list[#list + 1] = Store.KEYRING
	end
	return list
end

-- Where the game's bags stand in TonalUI: right, above the corner, clear of upright bars.
-- Or where the player dragged it: its top right corner, as a part of the screen, so the window
-- grows downward and stays put when the UI size changes.
local function place()
	local saved = T.Settings.Place("inventory")
	frame:ClearAllPoints()
	if saved.x and saved.y then
		local root = HUD.Root
		frame:SetPoint("TOPRIGHT", root, "BOTTOMLEFT", saved.x * root:GetWidth(), saved.y * root:GetHeight())
		return
	end
	local margin = dp(Shell.MARGIN)
	frame:SetPoint("BOTTOMRIGHT", HUD.Root, "BOTTOMRIGHT", -(Bars.Side() + margin), max(Bars.Corner(), margin) + margin)
end

local function dropped()
	local root = HUD.Root
	local saved = T.Settings.Place("inventory")
	saved.x, saved.y = frame:GetRight() / root:GetWidth(), frame:GetTop() / root:GetHeight()
	place()
end

-- The top row moves the window. A right click on it puts it back where it starts.
local function makeHandle()
	local handle = CreateFrame("Frame", nil, frame)
	Controls.Drag(handle, frame, dropped)
	handle:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" then
			local saved = T.Settings.Place("inventory")
			saved.x, saved.y = nil, nil
			place()
		elseif CursorHasItem() then
			PutItemInBackpack()
		end
	end)
	Size.Bind(handle, function(self)
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT")
		self:SetPoint("TOPRIGHT")
		self:SetHeight(dp(TOP))
	end)
	return handle
end

-- The bags as the player has them equipped, for the row under the grid.
local function equipped(bag)
	if bag == 0 then return nil end
	return C_Container.ContainerIDToInventoryID(bag)
end

-- Other bags step back while the pointer is on one.
local function focus(bag)
	focused = bag
	for _, other in ipairs(Store.BAGS) do
		Slot.Holder(other, frame):SetAlpha((bag == nil or bag == other) and 1 or Controls.DisabledContent)
	end
	-- The slot for all free ones belongs to one bag, but stands for others of its kind too.
	local group = bag and Store.Group(bag)
	for button, kind in pairs(tiles) do button:SetIgnoreParentAlpha(kind == group) end
end

local function drawBags()
	for _, button in ipairs(bagButtons) do
		local slot = equipped(button.bag)
		local texture = slot and GetInventoryItemTexture("player", slot)
		button.picture:SetTexture(texture)
		button.picture:SetShown(texture and true or false)
		button.glyph:SetShown(not texture)
		button.picture:SetDesaturated(slot and IsInventoryItemLocked(slot) or false)
		-- In the color its slots have in the grid.
		local kind = texture and Store.Kind(button.bag)
		button.ring:SetShown(kind and true or false)
		if kind then Controls.Paint(button.ring, "bag" .. kind .. "Edge") end
	end
end

local function drawFooter()
	local free, all = Store.Free()
	count:SetText(("%d / %d"):format(all - free, all))
	Controls.Paint(count, free == 0 and all > 0 and "error" or "onSurfaceVariant")
	capacity:SetValue(all > 0 and (all - free) / all or 0)
	capacity:SetEmpty(all == free)
	money:SetText(T.Coins.Text(GetMoney()))
end

-- ---------------------------------------------------------------------------
-- Nothing found
-- ---------------------------------------------------------------------------

local function findsNothing()
	if search.box:GetText() == "" then return false end
	for bag in pairs(inUse) do
		for slot = 1, Store.Size(bag) or 0 do
			local record = Store.Record(bag, slot)
			if record and record.key and not record.filtered then return false end
		end
	end
	return true
end

-- Dimmed slots alone do not say that nothing was found, so a line takes their place. The window
-- keeps its size, or it would jump while the player types.
local function drawBlank()
	local was = blank
	blank = findsNothing()
	for _, bag in ipairs(Store.BAGS) do
		Slot.Holder(bag, frame):SetShown(not blank and inUse[bag] or false)
	end
	nothing:SetShown(blank)
	grid:SetShown(not blank)
	-- Slots out of sight were left out when cooldowns changed.
	if was and not blank then Slot.Cooldowns() end
end

local function makeNothing()
	nothing = CreateFrame("Frame", nil, frame)
	nothing:Hide()
	nothing.label = Controls.Label(nothing, "bodyMedium", "onSurfaceVariant", L["Nothing in your bags matches"])
	nothing.button = Controls.Button(nothing, "text", L["Clear search"], function()
		search.box:SetText("")
		search.box:ClearFocus()
	end)
	nothing.button:SetPoint("RIGHT")
	Size.Bind(nothing.label, function(self)
		self:ClearAllPoints()
		self:SetPoint("LEFT")
		self:SetPoint("RIGHT", nothing.button, "LEFT", -dp(8), 0)
	end)
end

-- ---------------------------------------------------------------------------
-- Currencies
-- ---------------------------------------------------------------------------

-- Reads the currencies the player watches, written as the game does under its own bags
-- (Camelot's Blizzard_TokenUI.lua:666-688). True when something shown changed.
local function readTokens()
	local n, differs = 0, false
	while true do
		local info = C_CurrencyInfo.GetBackpackCurrencyInfo(n + 1)
		if not info then break end
		n = n + 1
		local text = BreakUpLargeNumbers(info.quantity)
		if strlenutf8(text) > 5 then text = AbbreviateNumbers(info.quantity) end
		local entry = watched[n]
		if not entry then
			entry = {}
			watched[n] = entry
		end
		if entry.id ~= info.currencyTypesID or entry.icon ~= info.iconFileID or entry.text ~= text then
			entry.id, entry.icon, entry.text = info.currencyTypesID, info.iconFileID, text
			differs = true
		end
	end
	for i = #watched, n + 1, -1 do
		watched[i] = nil
		differs = true
	end
	return differs
end

local function makeToken(index)
	local button = CreateFrame("Button", nil, frame)
	button.label = Controls.Label(button, "labelLarge", "onSurface")
	button.label:SetPoint("LEFT")
	-- The picture of a currency is the game's art.
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetPoint("RIGHT")
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetBackpackToken(index)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnClick", function()
		local entry = watched[index]
		if entry and IsModifiedClick("CHATLINK") then
			HandleModifiedItemClick(C_CurrencyInfo.GetCurrencyLink(entry.id))
		end
	end)
	tokens[index] = button
	return button
end

-- From the right edge to the left, as the game has them, and on to a next row when one is full.
-- Returns how high they are together.
local function placeTokens(top, width)
	local pad, gap, line, picture = dp(PAD), dp(TOKEN_GAP), T.dpEven(TOKEN), T.dpEven(TOKEN_ICON)
	local x, row = 0, 0
	for i, entry in ipairs(watched) do
		local button = tokens[i] or makeToken(i)
		button.icon:SetTexture(entry.icon)
		button.icon:SetSize(picture, picture)
		button.label:SetText(entry.text)
		local wide = ceil(button.label:GetStringWidth()) + dp(4) + picture
		if x > 0 and x + wide > width - 2 * pad then
			x, row = 0, row + 1
		end
		button:SetSize(wide, line)
		button:ClearAllPoints()
		button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -pad - x, -(top + row * (line + dp(4))))
		button:Show()
		x = x + wide + gap
	end
	for i = #watched + 1, #tokens do tokens[i]:Hide() end
	return #watched > 0 and (row + 1) * line + row * dp(4) or 0
end

-- ---------------------------------------------------------------------------
-- The slots
-- ---------------------------------------------------------------------------

local function byKind()
	return T.Settings.Get("inventory.view") == "categories"
end

-- x and y in pixels from the corner of the card, so rounding never adds up. A slot that has no
-- button yet gets one when combat ends.
local function put(record, bag, slot, x, y, stands)
	local button = Slot.Get(bag, slot)
	if not button then
		missing = true
		return
	end
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
	button:Show()
	placed[button] = true
	Slot.Stand(button, stands)
	if record then Slot.Draw(button, record) end
end

local function paintLane(lane)
	lane:SetVertexColor(Theme.Color(lane.role))
end

-- A strip under the slots of a bag for one kind of thing, so full ones show it too. Anything around
-- them would look like the quality of the item. x, y: of the first slot. It hangs on the holder of the
-- bag, and so dims and hides with the slots.
local function putLane(bag, kind, row, x, y, wide)
	local rows = lanes[bag]
	if not rows then
		rows = {}
		lanes[bag] = rows
	end
	local lane = rows[row]
	if not lane then
		lane = Slot.Holder(bag, frame):CreateTexture(nil, "BACKGROUND")
		lane:SetTexture("Interface\\Buttons\\WHITE8X8")
		lane.role = "bagOtherEdge"
		Theme.Bind(lane, paintLane)
		rows[row] = lane
	end
	lane:ClearAllPoints()
	lane:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(y + dp(Slot.SIZE) + dp(1)))
	lane:SetSize(wide, dp(STRIP))
	lane:SetAlpha(search.box:GetText() ~= "" and Controls.DisabledContent or 1)
	lane.role = "bag" .. kind .. "Edge"
	paintLane(lane)
	lane:Show()
end

local function dimLanes(on)
	for _, rows in pairs(lanes) do
		for _, lane in ipairs(rows) do lane:SetAlpha(on and Controls.DisabledContent or 1) end
	end
end

local function hideLanes()
	for _, rows in pairs(lanes) do
		for _, lane in ipairs(rows) do lane:Hide() end
	end
end

-- Every slot, bag after bag.
local function putGrid(list, columns, step, pad, top)
	local i = 0
	for _, bag in ipairs(list) do
		local kind, first, size = Store.Kind(bag), i, Store.Size(bag) or 0
		for slot = 1, size do
			put(Store.Record(bag, slot), bag, slot, pad + i % columns * step, top + floor(i / columns) * step)
			i = i + 1
		end
		local row = 0
		while kind and first < i do
			local column = first % columns
			local count = min(columns - column, i - first)
			row = row + 1
			putLane(bag, kind, row, pad + column * step, top + floor(first / columns) * step, count * step - dp(Slot.GAP))
			first = first + count
		end
	end
end

local function heading(index)
	local line = headings[index]
	if not line then
		line = { name = Controls.Label(grid, "titleSmall", "onSurfaceVariant"), count = Controls.Label(grid, "labelMedium", "onSurfaceVariant") }
		line.count:SetPoint("LEFT", line.name, "RIGHT", dp(8), 0)
		headings[index] = line
	end
	return line
end

-- What decides where an item stands. A count alone moves nothing.
local function sign(record)
	return record.key and Rules.File(record) .. " " .. record.key or ""
end

-- What the sections view shows: the groups of Rules with the width of their headings.
local function gather(list)
	local groups, free = Rules.Sections(list)
	if #free > 0 then groups[#groups + 1] = { name = L["Free slots"], free = free } end
	for n, group in ipairs(groups) do
		local line, sum = heading(n), #(group.records or group.free)
		if group.free then
			sum = 0
			for _, kind in ipairs(group.free) do sum = sum + kind.count end
		end
		line.name:SetText(group.name)
		line.count:SetText(sum)
		line.count:SetPoint("LEFT", line.name, "RIGHT", dp(8), 0)
		group.words = ceil(line.name:GetStringWidth()) + dp(8) + ceil(line.count:GetStringWidth())
	end
	return groups
end

-- One section after the other. Sections of one row share a line while there is room. Tells each
-- group its place and returns the height.
local function flow(groups, columns, step, gap)
	local room, apart = columns * step - gap, dp(SECTION_GAP)
	local head = T.dpEven(HEAD) + dp(HEAD_GAP)
	local x, y, high = 0, 0, 0
	for _, group in ipairs(groups) do
		local sum = #(group.records or group.free)
		local wide = max(group.words, min(sum, columns) * step - gap)
		if x > 0 and (sum > columns or x + wide > room) then
			x, y, high = 0, y + high + apart, 0
		end
		group.x, group.y = x, y
		high = max(high, head + ceil(sum / columns) * step - gap)
		x = x + wide + apart
	end
	return max(y + high, step - gap)
end

local function putSections(list, groups, columns, step, pad, top)
	local head = T.dpEven(HEAD) + dp(HEAD_GAP)
	for n, group in ipairs(groups) do
		local line = heading(n)
		line.name:ClearAllPoints()
		line.name:SetPoint("LEFT", frame, "TOPLEFT", pad + group.x, -(top + group.y + T.dpEven(HEAD) / 2))
		line.name:Show()
		line.count:Show()
		for i, thing in ipairs(group.records or group.free) do
			local record = group.free and thing.record or thing
			put(record, record.bag, record.slot, pad + group.x + (i - 1) % columns * step, top + group.y + head + floor((i - 1) / columns) * step, group.free and thing.count or nil)
			if group.free then
				local button = Slot.Buttons(record.bag)[record.slot]
				if button then tiles[button] = Store.Group(record.bag) end
			end
		end
	end
	for _, bag in ipairs(list) do
		for slot = 1, Store.Size(bag) or 0 do
			local record = Store.Record(bag, slot)
			filed[record] = sign(record)
		end
	end
end

local function stopWaiting()
	if waiting then
		waiting:Cancel()
		waiting = nil
	end
end

-- For what changes by itself, such as an item, a currency or the end of a fight: lays everything
-- out again, but not under the pointer: a used up item would let the next one
-- slip under it, and the next click would use or sell that. Until then the slots stay in place.
-- Not after a clean-up: that moves items into slots that are not shown, so they would be gone from view.
local function reorder()
	if not frame:IsVisible() then return end
	if not grid:IsMouseOver() or Store.Sorting() then
		Window.Layout()
	elseif not waiting then
		waiting = C_Timer.NewTicker(WAIT, function()
			if not grid:IsMouseOver() then Window.Layout() end
		end)
	end
end

function Window.Layout()
	stopWaiting()
	if not frame or not frame:IsShown() then return end
	wipe(filed)
	wipe(placed)
	for button in pairs(tiles) do button:SetIgnoreParentAlpha(false) end
	wipe(tiles)
	hideLanes()
	-- The step in whole pixels, so every gap is the same.
	local gap, pad = dp(Slot.GAP), dp(PAD)
	local step = dp(Slot.SIZE) + gap
	local top = dp(TOP) + T.dpEven(SEARCH_HEIGHT) + pad
	local columns = T.Settings.Get("inventory.columns")
	local list = bags()
	missing = false
	wipe(inUse)
	for _, bag in ipairs(list) do inUse[bag] = true end
	local kinds = byKind()
	if not kinds then
		for _, line in ipairs(headings) do
			line.name:Hide()
			line.count:Hide()
		end
	end
	readTokens()
	-- What stands below the slots, with one row of currencies.
	local below = 2 * pad + T.dpEven(BAG) + dp(ROW) + T.dpEven(16) + (#watched > 0 and T.dpEven(TOKEN) + dp(ROW) or 0)
	local most = HUD.Root:GetHeight() - 2 * dp(Shell.MARGIN) - top - below
	local groups, all = kinds and gather(list), 0
	for _, bag in ipairs(list) do all = all + (Store.Size(bag) or 0) end
	local function measure()
		return kinds and flow(groups, columns, step, gap) or max(1, ceil(all / columns)) * step - gap
	end
	-- The setting is where it starts: a window higher than the screen gets more slots per row.
	local high = measure()
	while high > most and columns < MOST do
		columns = columns + 1
		high = measure()
	end
	if kinds then
		for n = #groups + 1, #headings do
			headings[n].name:Hide()
			headings[n].count:Hide()
		end
		putSections(list, groups, columns, step, pad, top)
	else
		putGrid(list, columns, step, pad, top)
	end
	-- A section shows one slot for all free ones, and bags can shrink. Only what has no place is
	-- hidden: a slot that hides closes the game's window for splitting its stack.
	for _, bag in ipairs(Store.BAGS) do
		for _, button in pairs(Slot.Buttons(bag)) do
			if not placed[button] then button:Hide() end
		end
	end
	local width = 2 * pad + columns * step - gap
	local bottom = top + high + pad
	grid:ClearAllPoints()
	grid:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -top)
	grid:SetSize(width - 2 * pad, high)
	nothing:ClearAllPoints()
	nothing:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -top)
	nothing:SetSize(width - 2 * pad, high)
	drawBlank()
	-- The bags, the money on their right, and below them how full the bags are.
	-- Each bag stands centered under a column of the grid.
	local size = T.dpEven(BAG)
	local inset = floor((dp(Slot.SIZE) - size) / 2)
	for n, button in ipairs(bagButtons) do
		button:SetSize(size, size)
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", frame, "TOPLEFT", pad + (n - 1) * step + inset, -bottom)
	end
	money:ClearAllPoints()
	money:SetPoint("RIGHT", frame, "TOPRIGHT", -pad, -(bottom + size / 2))
	money:SetPoint("LEFT", bagButtons[#bagButtons], "RIGHT", dp(8), 0)
	bottom = bottom + size + dp(ROW)
	local line = placeTokens(bottom, width)
	if line > 0 then bottom = bottom + line + dp(ROW) end
	-- labelMedium is 16 high (line height token).
	line = T.dpEven(16)
	count:ClearAllPoints()
	count:SetPoint("RIGHT", frame, "TOPRIGHT", -pad, -(bottom + line / 2))
	capacity:ClearAllPoints()
	capacity:SetPoint("LEFT", frame, "TOPLEFT", pad, -(bottom + line / 2))
	capacity:SetPoint("RIGHT", count, "LEFT", -dp(8), 0)
	frame:SetSize(width, bottom + line + pad)
	drawBags()
	drawFooter()
	if focused then focus(focused) end
	if missing then
		frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	end
end

-- The game plays these when its own windows show and hide (ContainerFrame.lua:785-820), which
-- no longer happens under the hidden frame.
local function sound(kit)
	if PlaySound and SOUNDKIT and SOUNDKIT[kit] then PlaySound(SOUNDKIT[kit]) end
end

-- What is left to do once the bags are closed for good.
local function finish()
	stopWaiting()
	-- The game clears the search when the last of its bags closes, and calls the search itself
	-- rather than trust the box's own script (UIPanelTemplatesShared.lua:15-17).
	if search.box:GetText() ~= "" then search.box:SetText("") end
	C_Container.SetItemSearch("")
	for _, bag in ipairs(Store.BAGS) do
		for _, button in pairs(Slot.Buttons(bag)) do
			local record = Slot.Record(button)
			if record and record.new and button:IsShown() then
				C_NewItems.RemoveNewItem(record.bag, record.slot)
				Store.Dirty(bag)
			end
		end
	end
end

local function opened(open)
	if open then
		frame:Show()
		sound("IG_BACKPACK_OPEN")
	else
		-- Closed while the whole interface is hidden (Alt+Z): OnHide ran before and does not again.
		local seen = frame:IsVisible()
		frame:Hide()
		if not seen then finish() end
		sound("IG_BACKPACK_CLOSE")
	end
end

-- Only slots that changed are drawn again, unless a bag changed size.
local function changed(records, resized)
	if not frame:IsShown() then return end
	if #resized > 0 then
		Window.Layout()
		return
	end
	local moved = false
	for _, record in ipairs(records) do
		local button = Slot.Buttons(record.bag)[record.slot]
		if button and button:IsShown() then Slot.Draw(button, record) end
		moved = moved or filed[record] ~= nil and filed[record] ~= sign(record)
	end
	if moved then reorder() end
	drawBlank()
	drawBags()
	drawFooter()
end

local function slotChanged(record)
	if not frame:IsShown() then return end
	local button = Slot.Buttons(record.bag)[record.slot]
	if button and button:IsShown() then Slot.Draw(button, record) end
end

-- An item was marked: its sign changes at once, on every stack of it.
local function marked(key)
	if not frame:IsShown() then return end
	for bag in pairs(inUse) do
		for _, button in pairs(Slot.Buttons(bag)) do
			local record = Slot.Record(button)
			if record and record.key == key and button:IsShown() then Slot.Draw(button, record) end
		end
	end
	if byKind() then reorder() end
end

-- Names and levels came in, which decide the order. They come one by one, so a moment later all
-- at once; by then the slots were read again too.
local coming = false
local function loaded()
	if coming or not frame:IsVisible() or not byKind() then return end
	coming = true
	C_Timer.After(WAIT, function()
		coming = false
		reorder()
	end)
end

local function drawView()
	local kinds = byKind()
	Controls.SetIcon(view.glyph, kinds and "apps" or "grid_view")
	view.tip = kinds and L["Show one grid"] or L["Show categories"]
end

local function onShow()
	place()
	Store.Want(true)
	Window.Layout()
	frame:RegisterEvent("BAG_UPDATE_COOLDOWN")
	frame:RegisterEvent("PLAYER_MONEY")
	frame:RegisterEvent("ITEM_LOCK_CHANGED")
	frame:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
end

-- A currency came in, or the player chose which ones to watch.
local function currencies()
	if frame:IsShown() and readTokens() then reorder() end
end

-- The game clears new items when its own window hides (ContainerFrame.lua:393-397), which no
-- longer happens; and nothing says that it sends an event after RemoveNewItem.
local function onHide()
	stopWaiting()
	frame:UnregisterEvent("BAG_UPDATE_COOLDOWN")
	frame:UnregisterEvent("PLAYER_MONEY")
	frame:UnregisterEvent("ITEM_LOCK_CHANGED")
	frame:UnregisterEvent("CURRENCY_DISPLAY_UPDATE")
	search.box:ClearFocus()
	focus(nil)
	-- Hidden with the whole interface (Alt+Z) while the bags stay open: the search and the new
	-- items are kept for when it comes back.
	if Takeover.IsOpen() then
		Store.Want(false)
		return
	end
	finish()
	Store.Want(false)
end

local function onEvent(self, event, slot, inBag)
	if event == "BAG_UPDATE_COOLDOWN" then
		Slot.Cooldowns()
	elseif event == "PLAYER_MONEY" then
		drawFooter()
	elseif event == "CURRENCY_DISPLAY_UPDATE" then
		currencies()
	elseif event == "ITEM_LOCK_CHANGED" then
		-- Without a second number it is an equipped slot, such as a bag being picked up.
		if inBag == nil then drawBags() end
	elseif event == "PLAYER_REGEN_ENABLED" then
		self:UnregisterEvent(event)
		reorder()
	end
end

-- What the menu of the game's bag windows holds for one bag (ContainerFrame.lua:665-720). Those windows stay
-- hidden, so a bag that was once set to be ignored could not be set back.
local function bagFlags(bag)
	local Flags = Enum.BagSlotFlags
	local function get(flag, backpack)
		return function()
			if bag == 0 then return C_Container[backpack]() end
			return C_Container.GetBagSlotFlag(bag, flag)
		end
	end
	local sort, junk = get(Flags.DisableAutoSort, "GetBackpackAutosortDisabled"), get(Flags.ExcludeJunkSell, "GetBackpackSellJunkDisabled")
	return sort, junk, function()
		local value = not sort()
		if bag == 0 then C_Container.SetBackpackAutosortDisabled(value) else C_Container.SetBagSlotFlag(bag, Flags.DisableAutoSort, value) end
	end, function()
		local value = not junk()
		if bag == 0 then C_Container.SetBackpackSellJunkDisabled(value) else C_Container.SetBagSlotFlag(bag, Flags.ExcludeJunkSell, value) end
	end
end

local function openBagMenu(button)
	GameTooltip:Hide()
	local sort, junk, setSort, setJunk = bagFlags(button.bag)
	MenuUtil.CreateContextMenu(button, function(_, root)
		root:CreateTitle(BAG_FILTER_IGNORE)
		root:CreateCheckbox(BAG_FILTER_CLEANUP, sort, setSort)
		root:CreateCheckbox(SELL_ALL_JUNK_ITEMS_EXCLUDE_FLAG, junk, setJunk)
	end)
end

-- Whether the clean-up leaves out every bag the player has.
local function allIgnored()
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		if C_Container.GetContainerNumSlots(bag) > 0 and not bagFlags(bag)() then return false end
	end
	return true
end

-- One of the bags under the grid. Like the game's bag buttons (MainMenuBarBagButtons.lua:70-95):
-- an item let go on it is put in or equipped, dragging it picks the bag up.
local function bagButton(bag)
	local button = CreateFrame("Button", nil, frame)
	button.bag = bag
	Controls.Shape(button, "surfaceContainerHighest", 4, "BACKGROUND")
	button.picture = button:CreateTexture(nil, "ARTWORK")
	button.picture:SetAllPoints(button)
	-- Without the game's own edge of the picture, as the slots do.
	button.picture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.picture, button)
	-- An empty place for a bag shows "add", so it does not read as a second backpack.
	button.glyph = Controls.Glyph(button, bag == 0 and "backpack" or "add", 20, "onSurfaceVariant", bag == 0)
	button.glyph:SetPoint("CENTER")
	button.ring = Controls.Outline(button, "bagOtherEdge", 4, 2)
	button.ring:SetDrawLayer("OVERLAY")
	Controls.Interactive(button, 4, "onSurface")
	button:RegisterForDrag("LeftButton")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", function(self, mouse)
		local slot = equipped(self.bag)
		if CursorHasItem() then
			if slot then PutItemInBag(slot) else PutItemInBackpack() end
		elseif mouse == "RightButton" and C_Container.GetContainerNumSlots(self.bag) > 0 then
			openBagMenu(self)
		end
	end)
	button:SetScript("OnDragStart", function(self)
		local slot = equipped(self.bag)
		if slot then PickupBagFromSlot(slot) end
	end)
	button:SetScript("OnReceiveDrag", function(self)
		local slot = equipped(self.bag)
		if slot then PutItemInBag(slot) else PutItemInBackpack() end
	end)
	button:HookScript("OnEnter", function(self)
		-- An empty place has no slots to show.
		local slot = equipped(self.bag)
		if self.bag == 0 or (slot and GetInventoryItemTexture("player", slot)) then focus(self.bag) end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		if self.bag == 0 then
			GameTooltip_SetTitle(GameTooltip, BACKPACK_TOOLTIP or L["Bags"])
		elseif not (slot and GameTooltip:SetInventoryItem("player", slot)) then
			-- The last place takes only a bag for reagents.
			GameTooltip_SetTitle(GameTooltip, self.bag > NUM_BAG_SLOTS and EQUIP_CONTAINER_REAGENT or EQUIP_CONTAINER or L["Bags"])
		end
		if C_Container.GetContainerNumSlots(self.bag) > 0 then GameTooltip:AddLine(L["Right-click for more"], 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", function()
		focus(nil)
		GameTooltip:Hide()
	end)
	return button
end

-- What CloseAllBags does (ContainerFrame.lua:2282-2302), without its write of which frame opened
-- the bags: from our code that write would leave it tainted for the game's merchant and mailbox.
local function closeBags()
	CloseBackpack()
	for bag = 1, NUM_TOTAL_BAG_FRAMES do CloseBag(bag) end
	if C_ActionBar.ShouldShowKeyring() then CloseBag(KEYRING_CONTAINER) end
end

local function sortBags()
	PlaySound(SOUNDKIT.UI_BAG_SORTING_01)
	C_Container.SortBags()
	-- By kind, the slots of the bags are not seen, so the button seemed to do nothing (reported 2026-12-26).
	if allIgnored() then
		Controls.Snack(L["Every bag is left out of the clean-up. Right-click a bag at the bottom to change that."], { window = frame })
	elseif byKind() then
		Controls.Snack(L["The bags are cleaned up. Here items always stand by kind."], {
			window = frame, action = L["Show one grid"],
			onAction = function() T.Settings.Set("inventory.view", "unified") end,
		})
	end
end

local function makeTop()
	local title = Controls.Label(frame, "titleLarge", "onSurface", L["Bags"])
	local handle = makeHandle()
	close = Controls.IconButton(frame, "close", closeBags, L["Close"])
	sort = Controls.IconButton(frame, "sort", sortBags, BAG_CLEANUP_BAGS)
	view = Controls.IconButton(frame, "apps", function()
		T.Settings.Set("inventory.view", byKind() and "unified" or "categories")
	end, L["Show one grid"])
	drawView()
	others = Controls.IconButton(frame, "groups", function() Inventory.Browse.Toggle() end, L["Items of your characters"])
	others:SetFrameLevel(handle:GetFrameLevel() + 2)
	view:SetFrameLevel(handle:GetFrameLevel() + 2)
	close:SetFrameLevel(handle:GetFrameLevel() + 2)
	sort:SetFrameLevel(handle:GetFrameLevel() + 2)
	search = Controls.Search(frame, SEARCH, function(text)
		C_Container.SetItemSearch(text)
		Slot.Search(text ~= "")
		dimLanes(text ~= "")
		if frame:IsShown() then
			-- Read at once, or slots that come back are still dimmed for a frame.
			Store.Flush()
			drawBlank()
		end
	end)
	Size.Bind(title, function(self)
		local middle = -floor(dp(TOP) / 2)
		self:ClearAllPoints()
		self:SetPoint("LEFT", frame, "TOPLEFT", dp(PAD), middle)
		close:ClearAllPoints()
		close:SetPoint("RIGHT", frame, "TOPRIGHT", -dp(EDGE), middle)
		sort:ClearAllPoints()
		sort:SetPoint("RIGHT", close, "LEFT", 0, 0)
		view:ClearAllPoints()
		view:SetPoint("RIGHT", sort, "LEFT", 0, 0)
		others:ClearAllPoints()
		others:SetPoint("RIGHT", view, "LEFT", 0, 0)
		search:ClearAllPoints()
		search:SetPoint("TOPLEFT", frame, "TOPLEFT", dp(PAD), -dp(TOP))
		search:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -dp(PAD), -dp(TOP))
	end)
end

local function makeBottom()
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS do
		bagButtons[#bagButtons + 1] = bagButton(bag)
	end
	money = Controls.Label(frame, "labelLarge", "onSurface")
	money:SetJustifyH("RIGHT")
	money:SetWordWrap(false)
	count = Controls.Label(frame, "labelMedium", "onSurfaceVariant")
	count:SetJustifyH("RIGHT")
	-- As wide as the widest count, so the bar beside it does not jump.
	Size.Bind(count, function(self)
		local text = self:GetText()
		self:SetText("000 / 000")
		self:SetWidth(ceil(self:GetStringWidth()) + 1)
		self:SetText(text)
	end)
	-- The shared linear progress indicator: primary on secondaryContainer.
	capacity = T.Bar.New(frame, THICK)
	-- The stop at the end of the track (linear progress indicator), so the room left can be seen.
	local stop = CreateFrame("Frame", nil, capacity)
	stop:SetPoint("RIGHT")
	Controls.Shape(stop, "primary", THICK / 2)
	Size.Bind(stop, function(self) self:SetSize(2 * dp(THICK / 2), 2 * dp(THICK / 2)) end)
	Theme.Bind(capacity, function(self)
		self:SetLook(Theme.Color("primary"))
		self.trackShape:SetVertexColor(Theme.Color("secondaryContainer"))
		self.trackShape:SetAlpha(1)
	end)
end

local function build()
	frame = CreateFrame("Frame", "TonalUIInventory", HUD.Root)
	frame:SetFrameStrata("MEDIUM")
	frame:SetToplevel(true)
	-- Many bags can make it taller than a small screen; more slots per row make it lower.
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:Hide()
	Controls.Shape(frame, "surfaceContainerLow", RADIUS)
	Controls.Elevate(frame, 3)
	-- A carried item let go over the card goes to the backpack.
	frame:SetScript("OnMouseUp", function()
		if CursorHasItem() then PutItemInBackpack() end
	end)
	frame:SetScript("OnShow", onShow)
	frame:SetScript("OnHide", onHide)
	-- A tooltip that is up makes room, also when the window grows.
	local function moved() T.Fire("InventoryMoved") end
	frame:HookScript("OnShow", moved)
	frame:HookScript("OnHide", moved)
	frame:HookScript("OnSizeChanged", moved)
	frame:SetScript("OnEvent", onEvent)
	for _, bag in ipairs(Store.BAGS) do Slot.Holder(bag, frame) end
	grid = CreateFrame("Frame", nil, frame)
	makeTop()
	makeBottom()
	makeNothing()
	-- Every slot there is now is made at login, out of combat.
	Store.Want(true)
	Store.Flush()
	for _, bag in ipairs(Store.BAGS) do
		for slot = 1, Store.Size(bag) or 0 do Slot.Get(bag, slot) end
	end
	Store.Want(false)
	T.Listen("InventoryOpen", opened)
	T.Listen("InventoryChanged", changed)
	T.Listen("InventorySlot", slotChanged)
	T.Listen("InventoryMark", marked)
	T.Listen("InventoryItemsLoaded", loaded)
	local function again()
		if frame:IsShown() then
			Window.Layout()
			place()
		end
	end
	T.Listen("SizeChanged", again)
	T.Listen("ProfileChanged", function()
		drawView()
		again()
	end)
	T.Listen("SettingChanged", function(key)
		if key == "inventory.view" then drawView() end
		if key == "inventory.columns" or key == "inventory.view" then again() end
	end)
	-- No event says which currencies are watched; both of the game's ways to choose end here
	-- (Camelot's Blizzard_TokenUI.lua:468, 779).
	hooksecurefunc(C_CurrencyInfo, "SetCurrencyBackpack", currencies)
	hooksecurefunc(C_CurrencyInfo, "SetCurrencyBackpackByID", currencies)
	T.Listen("PlacesChanged", function()
		if frame:IsShown() then place() end
	end)
end

function Window.Frame()
	return frame
end

-- For the tests.
function Window.Parts()
	return { search = search, money = money, count = count, capacity = capacity, sort = sort, close = close, bags = bagButtons, nothing = nothing, tokens = tokens, view = view, headings = headings, grid = grid }
end

HUD.Part(function()
	if not T.Settings.Get("inventory.on") or InputUtil.IsGamepadUIEnabled() then
		return
	end
	Store.Start()
	build()
	Takeover.Start()
end)

-- /tonal inventory
function Window.Turn(on)
	T.Settings.Set("inventory.on", on)
end
