--[[-----------------------------------------------------------------------------
	The window of Callboard, its small box to write in and its tab at the game's group finder in
	our look. Callboard makes both windows when they are first needed and tells nobody, so we
	watch for their names. Nothing is written into its frames, none of its functions are called,
	and none of its settings change.
	Callboard fills the rows on the screen again without telling the list (Place in its
	UI/Window.lua). So what a fill sets is followed on the pictures and texts themselves, and
	everything else is set once, before the first fill: a row measures its size and its label.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, pairs, hooksecurefunc, CreateFrame = ipairs, pairs, hooksecurefunc, T.CreateFrame
local issecretvalue = issecretvalue

-- In the units of the window. CARD: the corners of a card in a list, as in the group finder. ROW: those of a
-- heading. DIALOG: those of a question. RIM: how far Callboard keeps its own pictures from the edge of a row.
-- HEAD: the free room above a heading. FOLD: from its right end to the middle of the game's sign for folding.
local CARD, ROW, DIALOG, RIM, HEAD, FOLD = 12, 8, 28, 3, 6, 15
-- The line around the chosen row.
local CHOSEN = 2
-- The Filters menu is 18 high in the game. It stands beside boxes of 24. RESET: the button that clears it.
local MENU, RESET = 24, 20
-- So far it ends before the Search button above it.
local SHORT = 4
-- The corner of the window is round, so the grip moves in to stay on the card.
local GRIP = 7
-- The word "New": Material's labelSmall, and the room around it. More would touch the title or the size.
local LABEL, PAD = 11, 3

-- A place in a part, for a shape, which would count its scale for its own.
local function spotIn(frame, left, top, right, bottom, around)
	local spot = CreateFrame("Frame", nil, frame)
	spot:SetPoint("TOPLEFT", around or frame, "TOPLEFT", left, top)
	spot:SetPoint("BOTTOMRIGHT", around or frame, "BOTTOMRIGHT", right, bottom)
	return spot
end

local function paintQuiet(texture)
	texture:SetVertexColor(Theme.Color("onNightVariant"))
end

-- A small picture of the game that says something, without its own color.
local function quiet(texture)
	texture:SetDesaturated(true)
	Theme.Bind(texture, paintQuiet)
end

-- ---------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------

-- The pictures of a row that only decorate it have no names. They are the lowest and the highest.
local function hideArt(row)
	for _, region in ipairs({ row:GetRegions() }) do
		if region:IsObjectType("Texture") then
			local layer = region:GetDrawLayer()
			if layer == "BACKGROUND" or layer == "HIGHLIGHT" then
				region:SetAlpha(0)
			end
		end
	end
end

-- Our picture is set as a file, so this does not run again for it. Grey and faded for a place that is still
-- open belong to the texture, and Callboard sets both after the picture.
local function swapIcons(icons)
	for _, icon in ipairs(icons) do
		-- A row that is older than our look is filled already.
		T.Roles.Swap(icon)
		hooksecurefunc(icon, "SetAtlas", T.Roles.Swap)
	end
end

-- What Callboard says quietly in a line, and the sand of its numbers (QUIET and SAND in its UI/Rows.lua). Ours
-- take their place. Its other colors say something, so they stay.
local QUIET = { "|cffa89e8c", "|cffc8bda8" }

local function swapInText(text, words)
	if issecretvalue(words) or not words then
		return
	end
	local ours = T.Roles.InText(words)
	local r, g, b = Theme.Color("onNightVariant")
	local color = ("|cff%02x%02x%02x"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
	for _, code in ipairs(QUIET) do
		ours = ours:gsub(code, color)
	end
	-- Nothing is left to swap the second time.
	if ours ~= words then
		text:SetText(ours)
	end
end

-- The game lets the glow behind the word pulse through its alpha, so it loses its picture instead. The label
-- measures what lies in it. Ours is smaller than that glow, so it changes nothing there.
local function dressNew(new)
	local scale, word = new:GetScale(), new.Label
	new.Glow:SetTexture(nil)
	new.BGLabel:SetAlpha(0)
	Look.Words(word, "night", true, LABEL / scale)
	-- The game fixed its width for its own font (NewFeatureLabel.lua:5).
	word:SetTextToFit(word:GetText())
	local spot = spotIn(new, -PAD / scale, 1, PAD / scale, -1, word)
	Look.Shape(new, "nightPrimary", (LABEL + 2 * PAD) / 2 / scale):SetAllPoints(spot)
end

local function dressRow(row)
	hideArt(row)
	local spot = spotIn(row, RIM, -RIM, -RIM, 0)
	Look.Shape(row, "nightRaised", CARD, "BACKGROUND", -1):SetAllPoints(spot)
	-- A line and no fill: names in the color of a class and the button of the row could hardly be seen on it.
	Look.Reuse(row.Selected, "nightPrimary", CARD, spot)
	Media.Ring(row.Selected, CARD, CHOSEN)
	row.Selected:SetDrawLayer("BACKGROUND", 1)
	Look.Press(row, Look.Light(row, CARD, spot))
	-- The parts that people wrote, a name in the color of its class and how full a group is keep their colors: those
	-- stand in the text.
	Look.Words(row.Title, "onNight", true)
	Look.Words(row.Size, "onNight")
	Look.Words(row.Line, "onNight")
	for _, text in ipairs({ row.Line, row.Size }) do
		swapInText(text, text:GetText())
		hooksecurefunc(text, "SetText", swapInText)
	end
	swapIcons(row.Slots)
	swapIcons(row.Classes)
	for _, arrow in ipairs(row.Arrows) do
		quiet(arrow)
	end
	local action = row.Action
	T.Social.Button(action)
	-- Without use it still says something, such as "Asked 12s", so its words stay readable and its ground goes.
	Look.Plain(action)
	action:SetDisabledFontObject(Look.Font("onNightVariant", Look.SizeOf(action:GetFontString())))
	T.SafeCall(dressNew, row.New)
end

-- The game's sign for a folded section -> its heading, and the heading -> our arrow.
local owners, folds = {}, {}

local function turnFold(sign)
	local header = owners[sign]
	Look.SetIcon(folds[header], header.ExpandIcon:IsShown() and "keyboard_arrow_down" or "keyboard_arrow_up")
end

local function dressHeader(header)
	hideArt(header)
	local spot = spotIn(header, RIM, -HEAD, -RIM, 0)
	Look.Press(header, Look.Light(header, ROW, spot))
	Look.Words(header.Label, "onNightVariant", true)
	folds[header] = Look.Glyph(header, "keyboard_arrow_up", 18, "onNightVariant")
	folds[header]:SetPoint("CENTER", spot, "RIGHT", -FOLD, 0)
	for _, sign in ipairs({ header.ExpandIcon, header.CollapseIcon }) do
		sign:SetAlpha(0)
		owners[sign] = header
		hooksecurefunc(sign, "SetShown", turnFold)
	end
	turnFold(header.ExpandIcon)
end

local known = {}

local function dressLine(line)
	if not known[line] then
		known[line] = true
		T.SafeCall(line.Slots and dressRow or dressHeader, line)
	end
end

local function dressList(list)
	list:ForEachFrame(dressLine)
	-- The list tells of a row before Callboard fills it for the first time. Look.List would come after that.
	ScrollUtil.AddAcquiredFrameCallback(list, function(_, line)
		dressLine(line)
	end, known)
end

-- ---------------------------------------------------------------------------
-- The parts of the window
-- ---------------------------------------------------------------------------

-- Callboard lights the button up when the list no longer fits what is chosen. Then it is the one to click, so it
-- is filled. It says so on every draw.
local function dressSearch(button)
	local function call()
		if Look.GroundOf(button) ~= "nightPrimary" then
			T.Social.Button(button, true)
		end
	end
	local function rest()
		if Look.GroundOf(button) ~= "nightBand" then
			T.Social.Button(button)
		end
	end
	rest()
	hooksecurefunc(button, "LockHighlight", call)
	hooksecurefunc(button, "UnlockHighlight", rest)
end

local function dressRoles(boxes)
	for _, box in ipairs(boxes) do
		Look.Tick(box)
		-- The icon beside it has no name.
		for _, region in ipairs({ box:GetRegions() }) do
			if region:IsObjectType("Texture") then
				T.Roles.Swap(region)
			end
		end
	end
end

-- The button that clears the filters takes the place of the arrow while there is something to clear, as the sign
-- at the end of a filter chip in Material.
local function dressFilters(menu)
	local arrow, reset = Look.Dropdown(menu), menu.ResetButton
	menu:SetHeight(MENU)
	menu.Text:ClearAllPoints()
	menu.Text:SetPoint("CENTER", -8, 0)
	local point, to, at, x, y = menu:GetPoint(1)
	menu:SetPoint(point, to, at, x + SHORT, y)
	reset:SetSize(RESET, RESET)
	reset:ClearAllPoints()
	reset:SetPoint("RIGHT", -2, 0)
	Look.IconButton(reset, "close", 14)
	local function turn()
		arrow:SetShown(not reset:IsShown())
	end
	reset:HookScript("OnShow", turn)
	reset:HookScript("OnHide", turn)
	turn()
end

local function dressEmpty(page)
	Look.Words(page.Text, "onNightVariant")
	T.Social.Button(page.Clear, true)
	Look.Hide(page.Spinner.BackgroundFrame)
	Look.Sign(page.Spinner.AnimFrame.Circle)
	Look.Sign(page.Spinner.AnimFrame.Spark)
end

local function dressAlerts(box)
	Look.Tick(box)
	-- Its label has no name either.
	Look.EachText(box, function(text)
		Look.Words(text, "onNight")
	end)
end

-- The list lies on the window itself, as in the group finder: its cards would not show on a panel of the same color.
local function dressInset(inset)
	Look.Hide(inset)
	for _, child in ipairs({ inset:GetChildren() }) do
		if child.Track and child.Back then
			Look.ScrollBar(child)
		end
	end
end

local function dressGrip(window)
	for _, child in ipairs({ window:GetChildren() }) do
		if child.resizeStoppedCallback then
			for _, picture in ipairs({ child:GetNormalTexture(), child:GetHighlightTexture(), child:GetPushedTexture() }) do
				quiet(picture)
			end
			child:ClearAllPoints()
			child:SetPoint("BOTTOMRIGHT", -GRIP, GRIP)
		end
	end
end

local function words(role)
	return function(text)
		Look.Words(text, role)
	end
end

-- In the order of the window. A part that another version of Callboard does not have is left out.
local PARTS = {
	{ "Inset", dressInset },
	{ "Search", dressSearch },
	{ "Category", Look.Dropdown },
	{ "Activity", Look.Dropdown },
	{ "RoleLabel", words("onNightVariant") },
	{ "RoleBoxes", dressRoles },
	{ "Level", words("onNight") },
	{ "Filters", dressFilters },
	{ "List", dressList },
	{ "Empty", dressEmpty },
	{ "Alerts", dressAlerts },
	{ "ListYourself", function(button)
		T.Social.Button(button)
	end },
	{ "Status", words("onNightVariant") },
}

-- Both windows lie right above the screen itself, and the card and its shadow need a level each below them.
local function makeRoom(window)
	window:SetFrameLevel(window:GetFrameLevel() + 2)
end

local function dressHead(window)
	makeRoom(window)
	T.Talk.Head(window)
	-- The two menus stand beside the portrait, so the title has the line above them.
	T.Talk.Title(window, T.Talk.ABOVE)
	Look.IconButton(window.CloseButton, "close", 16)
end

local function dressWindow(window)
	T.SafeCall(dressHead, window)
	for _, part in ipairs(PARTS) do
		if window[part[1]] then
			T.SafeCall(part[2], window[part[1]])
		end
	end
	T.SafeCall(dressGrip, window)
end

-- ---------------------------------------------------------------------------
-- The box to write in
-- ---------------------------------------------------------------------------

local function dressPrompt(box)
	makeRoom(box)
	for _, child in ipairs({ box:GetChildren() }) do
		if child.Bg then
			Look.Hide(child)
			Look.Card(box, DIALOG, child)
		end
	end
	Look.Words(box.Title, "onNight", true)
	Look.Field(box.Edit, 4, 0)
	Look.Words(box.Note, "onNightVariant")
	T.Social.Button(box.Accept, true)
	T.Social.Button(box.Cancel)
end

-- ---------------------------------------------------------------------------
-- Waiting for Callboard
-- ---------------------------------------------------------------------------

-- What each frame is dressed by. A window has nothing in it yet when it is made, and Callboard sets the scripts of
-- the window itself later, which would take ours off. So a frame of ours in it waits until it shows.
local function onceShown(dress)
	return function(frame)
		local watcher = CreateFrame("Frame", nil, frame)
		watcher:SetScript("OnShow", function(self)
			self:SetScript("OnShow", nil)
			T.SafeCall(dress, frame)
		end)
	end
end

local function dressTab(tab)
	if T.Settings.Get("finder.on") then
		T.SafeCall(T.Finder.AddTab, tab, "push_pin")
	end
end

local FRAMES = { CallboardFrame = dressWindow, CallboardPrompt = dressPrompt, CallboardSideTab = dressTab }
local WAITS = { CallboardFrame = onceShown(dressWindow), CallboardPrompt = onceShown(dressPrompt), CallboardSideTab = dressTab }

HUD.Part(function()
	if not T.Settings.Get("callboard.on") or not HUD.Running({ "Callboard" }) then
		return
	end
	for name, dress in pairs(FRAMES) do
		if _G[name] then
			T.SafeCall(dress, _G[name])
		end
	end
	hooksecurefunc("CreateFrame", function(_, name)
		local wait = name and WAITS[name]
		if wait then
			wait(_G[name])
		end
	end)
end)
