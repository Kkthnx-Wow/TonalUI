--[[-----------------------------------------------------------------------------
	The settings window: pages and search on the left, the open page on the right.
	Nothing is built before the window is opened for the first time.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Size, dp, L = T.Controls, T.Size, T.dp, T.L
local ipairs, pairs, floor, max, min = ipairs, pairs, math.floor, math.max, math.min
local sort = table.sort

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

local Pages = {}
T.Pages = Pages

local list, byId = {}, {}

-- def: id, order, title, desc (text or a function), icon, build(page, column), and
-- optionally shown(), refresh(page) and reveal(page, key). build fills the column once, reveal
-- makes sure that a found option can be seen. A page with hidden is a step of the setup and
-- stands in no list.
function Pages.Register(def)
	byId[def.id] = def
	if def.hidden then
		return
	end
	list[#list + 1] = def
	sort(list, function(a, b)
		return a.order < b.order
	end)
end

-- ---------------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------------

local Window = {}
T.Window = Window

local frame, current
local searching = ""
-- While the setup runs: { steps = { page ids }, at, next(at) -> words, leave(at) -> may go on, done(skipped) }.
local setup

local function pageOf(def)
	if not def.page then
		local column = T.Layout.Column(frame.scroll.content, 8, 0, 0)
		column:SetPoint("TOPLEFT")
		local page = { column = column, rows = {} }
		def.page = page
		def.build(page, column)
	end
	return def.page
end

local function arrangePage()
	local page = byId[current].page
	local width = frame.scroll:GetWidth()
	local height = page.column:Arrange(width)
	page.column:SetSize(width, height)
	frame.scroll:SetContent(width, height)
end

local function refreshPage(instant)
	local def = byId[current]
	for _, row in pairs(def.page.rows) do
		if row.Refresh then
			row:Refresh(instant)
		end
	end
	if def.refresh then
		def.refresh(def.page)
	end
end

-- Rows on the left: the pages, or what the search found.
local function listRow(i)
	local row = frame.rows[i]
	if not row then
		row = Controls.ListItem(frame.list.content, {
			icon = "settings",
			title = "",
			radius = 28,
			onClick = function(self)
				self.run()
			end,
		})
		frame.rows[i] = row
	end
	return row
end

local function fillList()
	local count = 0
	local function put(icon, title, desc, selected, run)
		count = count + 1
		local row = listRow(count)
		Controls.SetIcon(row.glyph, icon, true)
		row:SetWords(title, desc)
		row:SetSelected(selected)
		row.run = run
	end
	if setup then
		for i, id in ipairs(setup.steps) do
			local def = byId[id]
			put(def.icon, def.title, type(def.desc) == "function" and def.desc() or def.desc, i == setup.at, function()
				Window.Step(i)
			end)
		end
	elseif searching == "" then
		for _, def in ipairs(list) do
			if not def.shown or def.shown() then
				local desc = type(def.desc) == "function" and def.desc() or def.desc
				put(def.icon, def.title, desc, def.id == current, function()
					Window.Open(def.id)
				end)
			end
		end
	else
		for _, option in ipairs(T.Options.Search(searching)) do
			local def = byId[option.page]
			if not def.shown or def.shown() then
				put(def.icon, option.name, def.title, false, function()
					Window.Open(def.id, option.key)
				end)
			end
		end
	end
	frame.nothing:SetShown(count == 0)
	local width, y = frame.list:GetWidth(), 0
	for i, row in ipairs(frame.rows) do
		row:SetShown(i <= count)
		if i <= count then
			local height = row:Arrange(width)
			row:SetPoint("TOPLEFT", 0, -y)
			row:SetSize(width, height)
			y = y + height + dp(4)
		end
	end
	frame.list:SetContent(width, y)
end

local function place()
	local saved = T.Settings.Place("window")
	frame:ClearAllPoints()
	local root = Size.Root
	local x = (0.5 + (saved.x or 0)) * root:GetWidth() - frame:GetWidth() / 2
	local y = (0.5 + (saved.y or 0)) * root:GetHeight() - frame:GetHeight() / 2
	-- Whole pixels, or every edge in the window turns soft.
	frame:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", floor(x + 0.5), floor(y + 0.5))
end

local function arrange()
	local root, edge = Size.Root, dp(16)
	local width = floor(min(dp(960), root:GetWidth() - 2 * edge))
	local height = floor(min(dp(640), root:GetHeight() - 2 * edge))
	frame:SetSize(width, height)
	place()

	local side = min(dp(340), max(dp(240), width * 0.36))
	side = side - side % 1
	frame.handle:SetPoint("TOPLEFT")
	frame.handle:SetPoint("TOPRIGHT")
	frame.handle:SetHeight(dp(76))
	frame.title:SetPoint("TOPLEFT", dp(28), -dp(24))
	frame.search:SetPoint("TOPLEFT", edge, -dp(76))
	frame.search:SetWidth(side - 2 * edge)
	frame.search:SetShown(not setup)
	-- The steps of the setup stand where the search was.
	local top = setup and dp(76) or dp(76) + T.dpEven(56) + edge
	frame.list:SetPoint("TOPLEFT", edge, -top)
	frame.list:SetSize(side - 2 * edge, height - top - edge)
	frame.nothing:SetPoint("TOPLEFT", frame.list, "TOPLEFT", edge, -dp(8))
	frame.nothing:SetWidth(side - 4 * edge)

	frame.main:SetPoint("TOPLEFT", side, -edge)
	frame.main:SetSize(width - side - edge, height - 2 * edge)
	frame.heading:SetPoint("TOPLEFT", dp(24), -dp(20))
	frame.heading:SetWidth(width - side - edge - 2 * dp(24) - dp(40))
	frame.heading:SetWordWrap(false)
	frame.close:SetPoint("TOPRIGHT", -dp(12), -dp(16))
	frame.scroll:SetPoint("TOPLEFT", dp(24), -dp(68))
	-- The row of buttons of the setup: Back at the left, Skip and Next at the right, dots between.
	local bar = setup and T.dpEven(40) + 2 * edge or 0
	frame.scroll:SetSize(width - side - edge - 2 * dp(24), height - 2 * edge - dp(68) - edge - bar)
	frame.bar:SetShown(setup ~= nil)
	frame.bar:SetPoint("BOTTOMLEFT", dp(24), edge)
	frame.bar:SetPoint("BOTTOMRIGHT", -dp(24), edge)
	frame.bar:SetHeight(T.dpEven(40))
end

-- The dots and buttons of the setup for the step it is at.
local function fillBar()
	local bar = frame.bar
	local count = #setup.steps
	local size = T.dpEven(8)
	for i = 1, max(count, #bar.dots) do
		local dot = bar.dots[i]
		if not dot and i <= count then
			dot = CreateFrame("Frame", nil, bar)
			dot.shape = Controls.Shape(dot, "outlineVariant", 4)
			bar.dots[i] = dot
		end
		if dot then
			dot:SetShown(i <= count)
			dot:SetSize(i == setup.at and 3 * size or size, size)
			Controls.Paint(dot.shape, i == setup.at and "primary" or i < setup.at and "primaryContainer" or "outlineVariant")
		end
	end
	bar.back:SetUsable(setup.at > 1)
	bar.next:SetLabel(setup.next(setup.at))
	bar.back:SetPoint("LEFT")
	bar.next:SetPoint("RIGHT")
	bar.skip:SetPoint("RIGHT", bar.next, "LEFT", -dp(8), 0)
	bar.skip:SetShown(setup.at < count)
	local wide = (count - 1) * (size + dp(8)) + 3 * size
	local x = -wide / 2
	for i = 1, count do
		local dot = bar.dots[i]
		dot:ClearAllPoints()
		dot:SetPoint("LEFT", bar, "CENTER", floor(x + 0.5), 0)
		x = x + dot:GetWidth() + dp(8)
	end
end

-- Ends the setup; skipped when the player left it before the last step.
local function endSetup(skipped)
	local ended = setup
	setup = nil
	if ended then
		ended.done(skipped)
	end
end

local function dropped()
	local root = Size.Root
	local x = frame:GetLeft() + frame:GetWidth() / 2 - root:GetWidth() / 2
	local y = frame:GetBottom() + frame:GetHeight() / 2 - root:GetHeight() / 2
	local saved = T.Settings.Place("window")
	saved.x, saved.y = x / root:GetWidth(), y / root:GetHeight()
	place()
end

local function build()
	frame = CreateFrame("Frame", "TonalUIWindow", Size.Root)
	frame:Hide()
	-- Above Blizzard's options window, which may stay open behind this one.
	frame:SetFrameStrata("DIALOG")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	Controls.Shape(frame, "surface", 28)
	Controls.Elevate(frame, 3, 28)
	Controls.SetOverlayHost(frame)

	local handle = CreateFrame("Frame", nil, frame)
	Controls.Drag(handle, frame, dropped)
	frame.handle = handle

	frame.title = Controls.Label(frame, "headlineMedium", "onSurface", "TonalUI")
	frame.rows = {}
	frame.list = Controls.Scroll(frame)
	frame.nothing = Controls.Label(frame, "bodyLarge", "onSurfaceVariant", L["Nothing found"])
	frame.search = Controls.Search(frame, L["Search settings"], function(text)
		text = text:match("^%s*(.-)%s*$")
		if text ~= searching then
			searching = text
			fillList()
			frame.list:ScrollTo(0, true)
		end
	end)

	frame.main = CreateFrame("Frame", nil, frame)
	frame.main:SetFrameLevel(handle:GetFrameLevel())
	Controls.Shape(frame.main, "surfaceContainerLow", 16)
	frame.heading = Controls.Label(frame.main, "headlineSmall", "onSurface")
	frame.close = Controls.IconButton(frame.main, "close", function()
		frame:Hide()
	end, L["Close"])
	frame.close:SetFrameLevel(handle:GetFrameLevel() + 2)
	frame.scroll = Controls.Scroll(frame.main)
	frame.bar = CreateFrame("Frame", nil, frame.main)
	frame.bar.dots = {}
	frame.bar.back = Controls.Button(frame.bar, "text", L["Back"], function()
		Window.Step(setup.at - 1)
	end)
	frame.bar.skip = Controls.Button(frame.bar, "text", L["Skip"], function()
		frame:Hide()
	end)
	frame.bar.next = Controls.Button(frame.bar, "filled", L["Next"], function()
		if setup.leave and not setup.leave(setup.at) then
			return
		end
		if setup.at < #setup.steps then
			Window.Step(setup.at + 1)
		else
			endSetup(false)
			frame:Hide()
		end
	end)
	T.Steer.Add(frame, { scroll = frame.scroll })
	T.Steer.OnHide(frame, function()
		frame.search.box:ClearFocus()
		-- Closed some other way before the end: the setup counts as skipped. Not when the game
		-- hides everything for a while, as for a film.
		if setup and not frame:IsShown() then
			endSetup(true)
			arrange()
		end
	end)
	arrange()
end

-- Opens a page, and lights up one option on it when a key is given.
function Window.Open(id, key)
	local def = byId[id] or byId[current] or list[1]
	-- The setup is over, but its last step is still the current page.
	if not id and not setup and def.hidden then
		def = list[1]
	end
	if def.shown and not def.shown() then
		def = list[1]
	end
	if not frame then
		build()
	end
	local changed = def.id ~= current
	if changed and current then
		byId[current].page.column:Hide()
		-- With a controller the game scrolls to what is nearest, also when it is hidden, unless it has no place.
		byId[current].page.column:ClearAllPoints()
	end
	current = def.id
	local page = pageOf(def)
	page.column:SetPoint("TOPLEFT")
	page.column:Show()
	if key and def.reveal then
		def.reveal(page, key)
	end
	frame.heading:SetText(def.title)
	if not frame:IsShown() then
		arrange()
		frame:Show()
	else
		T.Steer.Enter(frame)
	end
	refreshPage(true)
	arrangePage()
	fillList()
	T.Steer.Changed()
	if changed then
		frame.scroll:ScrollTo(0, true)
	end
	local row = key and page.rows[key]
	-- What is not there while another option is off: show that one.
	while row and row.needs and not T.Settings.Get(row.needs) do
		row = page.rows[row.needs]
	end
	-- Or while another has the wrong value.
	if row and row.instead and not row:IsVisible() then
		row = page.rows[row.instead]
	end
	if row then
		frame.scroll:Reveal(row)
		row:Flash()
	end
end

-- Runs the setup in this window. spec: steps (ids of hidden pages), next(at) -> words for the
-- main button, leave(at) -> false to stay on a step, done(skipped).
function Window.Setup(spec)
	Controls.CloseOverlays()
	if not frame then
		build()
	end
	if setup then
		endSetup(true)
	end
	setup = spec
	searching = ""
	frame.search.box:SetText("")
	Window.Step(1)
end

function Window.Step(at)
	if not setup or not setup.steps[at] then
		return
	end
	setup.at = at
	if not frame:IsShown() then
		arrange()
	end
	Window.Open(setup.steps[at])
	arrange()
	arrangePage()
	fillBar()
	fillList()
end

function Window.InSetup()
	return setup ~= nil
end

function Window.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		Window.Open()
	end
end

function Window.IsOpen()
	return frame ~= nil and frame:IsShown()
end

-- Lays the open page out again after something on it appeared, went away or changed size.
function Window.Rearrange()
	if Window.IsOpen() then
		refreshPage()
		arrangePage()
		fillList()
		T.Steer.Changed()
	end
end

T.Listen("SizeChanged", function()
	if frame then
		Controls.CloseOverlays()
		arrange()
		Window.Rearrange()
		if setup then
			fillBar()
		end
	end
end)
T.Listen("ProfileChanged", Window.Rearrange)
T.Listen("SettingChanged", Window.Rearrange)
T.Listen("InterfaceSwitched", Window.Rearrange)
