--[[-----------------------------------------------------------------------------
	A window to look through what all your characters have (Records): who at the left, a search
	and their things at the right, in sections by place. Only to look: nothing in it moves an
	item. A shift-click links it in the chat, a ctrl-click tries it on, as anywhere in the game.

	Sizes: the card, the search and the slots are those of the inventory window, the rows are
	Material's list items with the shape of an entry that opens a page.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Controls, Theme, Media, Size, Bars, dp = T.L, T.HUD, T.Controls, T.Theme, T.Media, T.Size, T.Bars, T.dp
local ipairs, max, min, floor, sort, date = ipairs, math.max, math.min, math.floor, table.sort, date
local CreateFrame = T.CreateFrame

local Inventory = T.Inventory
local Store, Records, Slot = Inventory.Store, Inventory.Records, Inventory.Slot
local Browse = {}
Inventory.Browse = Browse

-- In dp.
local WIDTH, HEIGHT, LIST, RADIUS, PAD, TOP, EDGE = 760, 560, 264, 16, 16, 64, 4
local HEAD, HEAD_GAP, SECTION_GAP, RING = 20, 4, 16, 2
-- Seconds after the last letter until the search runs.
local PAUSE = 0.2
-- Seconds in which items that were loaded are gathered before the window is drawn again.
local LOADED = 0.3
local EVERYONE = 0

local frame, list, area, search, nothing, forget
local rows, tiles, headings = {}, {}, {}
local open = EVERYONE -- whose things are shown: a name, or everyone
local words = ""

-- ---------------------------------------------------------------------------
-- What is shown
-- ---------------------------------------------------------------------------

-- An item answers to its name, its kind and its quality.
local function fits(link)
	if words == "" then return true end
	local item = Store.Item(link)
	if not item then return false end
	local text = (item.name or "") .. "\n" .. (item.class and C_Item.GetItemClassInfo(item.class) or "") .. "\n"
		.. (item.quality and _G["ITEM_QUALITY" .. item.quality .. "_DESC"] or "")
	return text:lower():find(words, 1, true) ~= nil
end

local function before(a, b)
	local x, y = a.item, b.item
	local p, q = x and x.class or 99, y and y.class or 99
	if p ~= q then return p < q end
	p, q = x and x.quality or -1, y and y.quality or -1
	if p ~= q then return p > q end
	p, q = x and x.name or "", y and y.name or ""
	if p ~= q then return p < q end
	return a.link < b.link
end

-- { { title, items = { { link, count, item }, ... } }, ... }
local function gather()
	local sections = {}
	for _, name in ipairs(Records.People()) do
		if open == EVERYONE or open == name then
			for _, place in ipairs(Records.PLACES) do
				local items = {}
				Records.Each(name, place, function(link, count)
					if fits(link) then items[#items + 1] = { link = link, count = count, item = Store.Item(link) } end
				end)
				if #items > 0 then
					sort(items, before)
					local title = Records.NAMES[place]
					sections[#sections + 1] = { title = open == EVERYONE and name .. ": " .. title or title, items = items }
				end
			end
		end
	end
	return sections
end

-- ---------------------------------------------------------------------------
-- Slots
-- ---------------------------------------------------------------------------

local function paintTile(self)
	self:SetVertexColor(Theme.Color("surfaceContainerHighest"))
end

local function paintLight(self)
	self:SetVertexColor(Theme.Color("onSurface"))
end

local function onEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(self.link)
	GameTooltip:Show()
end

local function onLeave()
	GameTooltip:Hide()
end

-- With the name in it, as the chat needs a whole link.
local function onClick(self)
	local _, link = C_Item.GetItemInfo(self.link)
	if link then HandleModifiedItemClick(link) end
end

local function fitTile(self)
	local size = dp(Slot.SIZE)
	self:SetSize(size, size)
	Bars.Ring(self.ring, size, dp(RING))
	Media.Text(self.count, "labelMedium", "OUTLINE")
	self.count:SetPoint("BOTTOMRIGHT", -dp(2), dp(1))
end

local function tile(index)
	local button = tiles[index]
	if button then return button end
	button = CreateFrame("Button", nil, area.content)
	local ground = button:CreateTexture(nil, "BACKGROUND")
	ground:SetAllPoints()
	ground:SetTexture(Media.IconShape)
	Theme.Bind(ground, paintTile)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.icon, button)
	button.ring = button:CreateTexture(nil, "OVERLAY")
	button.ring:SetAllPoints()
	button.count = button:CreateFontString(nil, "OVERLAY")
	-- Only the light of the pointer, without the wave of a press.
	local light = button:CreateTexture(nil, "HIGHLIGHT")
	light:SetAllPoints()
	light:SetTexture(Media.IconShape)
	light:SetAlpha(Controls.Hover)
	Theme.Bind(light, paintLight)
	button:SetScript("OnEnter", onEnter)
	button:SetScript("OnLeave", onLeave)
	button:SetScript("OnHide", function(self)
		if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
	end)
	button:SetScript("OnClick", onClick)
	Size.Bind(button, fitTile)
	tiles[index] = button
	return button
end

local function drawTile(button, one)
	local item = one.item
	if button.link ~= one.link and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
	button.link = one.link
	button.icon:SetTexture(item and item.icon or nil)
	button.count:SetText(one.count > 1 and one.count or "")
	local color = item and item.quality and item.quality > 1 and ITEM_QUALITY_COLORS[item.quality]
	button.ring:SetShown(color and true or false)
	if color then button.ring:SetVertexColor(color.r, color.g, color.b) end
	button:Show()
end

local function heading(index)
	local text = headings[index]
	if not text then
		text = Controls.Label(area.content, "titleSmall", "onSurfaceVariant")
		text:SetWordWrap(false)
		headings[index] = text
	end
	text:Show()
	return text
end

-- What there is, from top to bottom: { y, high, title } or { y, high, items, from }. Only the
-- lines that can be seen have frames, as all characters together can have thousands of items.
local lines, columns, first, final = {}, 1, nil, nil

local function drawLines(self, offset)
	local view = self:GetHeight()
	local from, to = #lines + 1, 0
	for i, one in ipairs(lines) do
		if one.y + one.high > offset and one.y < offset + view then
			from, to = min(from, i), i
		end
	end
	if from == first and to == final then return end
	first, final = from, to
	local step = dp(Slot.SIZE) + dp(Slot.GAP)
	local used, named = 0, 0
	for i = from, to do
		local one = lines[i]
		if one.title then
			named = named + 1
			local text = heading(named)
			text:ClearAllPoints()
			text:SetPoint("TOPLEFT", 0, -one.y)
			text:SetSize(dp(WIDTH - LIST - 2 * PAD), dp(HEAD))
			text:SetText(one.title)
		else
			for k = one.from, min(one.from + columns - 1, #one.items) do
				used = used + 1
				local button = tile(used)
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", (k - one.from) * step, -one.y)
				drawTile(button, one.items[k])
			end
		end
	end
	for i = used + 1, #tiles do
		tiles[i]:Hide()
		-- Without a place the right stick of a controller never chooses it.
		tiles[i]:ClearAllPoints()
	end
	for i = named + 1, #headings do headings[i]:Hide() end
end

local function fillArea()
	local width, size, gap = dp(WIDTH - LIST - 2 * PAD), dp(Slot.SIZE), dp(Slot.GAP)
	columns = max(1, floor((width + gap) / (size + gap)))
	lines = {}
	local y = 0
	for i, section in ipairs(gather()) do
		if i > 1 then y = y + dp(SECTION_GAP) end
		lines[#lines + 1] = { y = y, high = dp(HEAD), title = section.title }
		y = y + dp(HEAD) + dp(HEAD_GAP)
		for from = 1, #section.items, columns do
			lines[#lines + 1] = { y = y, high = size, items = section.items, from = from }
			y = y + size + gap
		end
		y = y - gap
	end
	-- Everything is drawn anew, also where the same lines are seen.
	area:SetContent(width, y)
	first = nil
	drawLines(area, area.glide.value)
	nothing:SetShown(#lines == 0)
	nothing:SetText(words ~= "" and L["None of your characters has this"] or L["Nothing written down yet. Bags are read by themselves, the bank and the mail when you open them."])
end

-- ---------------------------------------------------------------------------
-- Who
-- ---------------------------------------------------------------------------

-- When the bank was last seen, as it is the one that gets old.
local function told(name)
	local seen = Records.Seen(name, "bank")
	return seen and L["Bank as of %s"]:format(date("%Y-%m-%d", seen)) or L["Bank not seen yet"]
end

local function pick(self)
	open = self.who
	Browse.Fill()
	area:ScrollTo(0, true)
end

local function fillList()
	local names = Records.People()
	table.insert(names, 1, EVERYONE)
	local width, y = dp(LIST) - 2 * dp(PAD / 2), 0
	for i, name in ipairs(names) do
		local row = rows[i]
		if not row then
			row = Controls.ListItem(list.content, { icon = "person", radius = 28, onClick = pick })
			row.title:SetWordWrap(false)
			rows[i] = row
		end
		row.who = name
		Controls.SetIcon(row.glyph, name == EVERYONE and "groups" or "person", true)
		row:SetWords(name == EVERYONE and L["All characters"] or name, name ~= EVERYONE and told(name) or nil)
		row:SetSelected(name == open)
		row:SetSize(width, row:Arrange(width))
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:Show()
		y = y + row:GetHeight()
	end
	for i = #names + 1, #rows do rows[i]:Hide() end
	list:SetContent(width, y)
	-- The one you play is written down again at once, so only the others can be forgotten.
	forget:SetShown(open ~= EVERYONE and open ~= T.Settings.Me())
end

function Browse.Fill()
	if open ~= EVERYONE and not Records.Class(open) then open = EVERYONE end
	fillList()
	fillArea()
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function place()
	local saved, root = T.Settings.Place("browse"), Size.Root
	frame:ClearAllPoints()
	if saved.x and saved.y then
		frame:SetPoint("TOPLEFT", root, "BOTTOMLEFT", floor(saved.x * root:GetWidth() + 0.5), floor(saved.y * root:GetHeight() + 0.5))
	else
		frame:SetPoint("TOPLEFT", root, "TOPLEFT", floor((root:GetWidth() - dp(WIDTH)) / 2), -floor((root:GetHeight() - dp(HEIGHT)) / 2))
	end
end

local function dropped()
	local saved, root = T.Settings.Place("browse"), Size.Root
	saved.x, saved.y = frame:GetLeft() / root:GetWidth(), frame:GetTop() / root:GetHeight()
	place()
end

local function fit(self)
	self:SetSize(dp(WIDTH), min(dp(HEIGHT), Size.Root:GetHeight() - 2 * dp(PAD)))
	local middle = -floor(dp(TOP) / 2)
	self.title:SetPoint("LEFT", self, "TOPLEFT", dp(PAD), middle)
	self.close:SetPoint("RIGHT", self, "TOPRIGHT", -dp(EDGE), middle)
	forget:SetPoint("RIGHT", self.close, "LEFT")
	self.handle:SetHeight(dp(TOP))
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", dp(PAD / 2), -dp(TOP))
	list:SetPoint("BOTTOMLEFT", dp(PAD / 2), dp(PAD))
	list:SetWidth(dp(LIST) - 2 * dp(PAD / 2))
	search:ClearAllPoints()
	search:SetPoint("TOPLEFT", dp(LIST + PAD), -dp(TOP))
	search:SetPoint("TOPRIGHT", -dp(PAD), -dp(TOP))
	area:ClearAllPoints()
	area:SetPoint("TOPLEFT", dp(LIST + PAD), -dp(TOP + 56 + PAD))
	area:SetPoint("BOTTOMRIGHT", -dp(PAD), dp(PAD))
	nothing:SetWidth(dp(WIDTH - LIST - 2 * PAD))
	nothing:SetPoint("TOP", area, "TOP", 0, -dp(PAD))
end

local function askForget()
	local name = open
	Controls.OpenDialog({
		title = L["Forget this character?"],
		text = L["What TonalUI wrote down about %s is deleted. It comes back when you play that character again."]:format(name),
		yes = L["Forget"],
		danger = true,
		window = frame,
		radius = RADIUS,
		onConfirm = function() Records.Forget(name) end,
	})
end

local function build()
	frame = CreateFrame("Frame", "TonalUIBrowse", Size.Root)
	frame:Hide()
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	Controls.Shape(frame, "surfaceContainerLow", RADIUS)
	Controls.Elevate(frame, 3)
	UISpecialFrames[#UISpecialFrames + 1] = "TonalUIBrowse"
	frame.handle = CreateFrame("Frame", nil, frame)
	frame.handle:SetPoint("TOPLEFT")
	frame.handle:SetPoint("TOPRIGHT")
	Controls.Drag(frame.handle, frame, dropped)
	frame.title = Controls.Label(frame, "titleLarge", "onSurface", L["Items of your characters"])
	frame.close = Controls.IconButton(frame, "close", function() frame:Hide() end, L["Close"])
	forget = Controls.IconButton(frame, "delete", askForget, L["Forget this character"])
	for _, button in ipairs({ frame.close, forget }) do button:SetFrameLevel(frame.handle:GetFrameLevel() + 2) end
	list, area = Controls.Scroll(frame), Controls.Scroll(frame)
	area.moved = drawLines
	nothing = Controls.Label(frame, "bodyMedium", "onSurfaceVariant")
	nothing:SetJustifyH("CENTER")
	local typing
	search = Controls.Search(frame, L["Name, kind or quality"], function(text)
		if typing then typing:Cancel() end
		typing = C_Timer.NewTimer(text == "" and 0 or PAUSE, function()
			typing = nil
			words = strtrim(text):lower()
			if frame:IsShown() then
				fillArea()
				area:ScrollTo(0, true)
			end
		end)
	end)
	Size.Bind(frame, fit)
	-- The store tells when the game has loaded an item that had no name yet.
	Store.Start()
	local function again()
		if frame:IsShown() then Browse.Fill() end
	end
	frame:SetScript("OnShow", Browse.Fill)
	T.Steer.Add(frame, { scroll = area })
	T.Listen("RecordsChanged", again)
	-- Loaded items come in on many frames in a row.
	local waiting = false
	T.Listen("InventoryItemsLoaded", function()
		if waiting or not frame:IsShown() then return end
		waiting = true
		C_Timer.After(LOADED, function()
			waiting = false
			again()
		end)
	end)
	T.Listen("SizeChanged", function()
		place()
		again()
	end)
end

function Browse.Open()
	if not frame then
		build()
		place()
	end
	if not frame:IsShown() then
		Records.Flush()
		frame:Show()
	end
end

function Browse.Toggle()
	if frame and frame:IsShown() then frame:Hide() else Browse.Open() end
end

-- For the tests.
function Browse.Parts()
	return { frame = frame, rows = rows, tiles = tiles, headings = headings, search = search, forget = forget, nothing = nothing, area = area }
end

-- Named in Bindings.xml.
function TonalUI_ToggleItems()
	Browse.Toggle()
end

BINDING_NAME_TONALUI_ITEMS = L["Look through the items of your characters"]
