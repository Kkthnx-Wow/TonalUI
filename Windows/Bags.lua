--[[-----------------------------------------------------------------------------
	The game's bag windows: one for each bag, or one for all of them. The game keeps filling
	them, sorting them and counting the money, and keeps every click, so items can be used and
	sold as before. Only pictures, fonts and the places of a few parts are ours.

	With a controller there is one window for all, and the row of bags lies among the items. The
	d-pad walks the game's own grid there, so the items stay where the game put them. The order of
	our inventory comes from Inventory/Pad.lua. That window is dressed at login; what the game makes
	later, also in a fight, only gets pictures and texts: a new frame below it would make the game's
	navigation run from our code, which it refuses in a fight (SmartNavigation.lua:260-264).
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Look, Media, Theme, dp = T.HUD, T.Bars, T.Look, T.Media, T.Theme, T.dp
local DISABLED = T.Controls.DisabledContent
local ipairs, type, max, min, hooksecurefunc, CreateFrame = ipairs, type, math.max, math.min, hooksecurefunc, CreateFrame
local GetQuestInfo = C_Container.GetContainerItemQuestInfo

-- RADIUS in dp, the rest in the units of the window. EDGE: from its side to what lies in it,
-- as far as the game keeps its slots. MIDDLE: how far down the middle of the first line is, and
-- SEARCH that of the second.
local RADIUS, EDGE, PORTRAIT, MIDDLE, SEARCH = 16, 8, 28, 22, 54
local FIELD, BUTTON, TITLE, WORDS = 24, 24, 14, 12
-- TITLE is 14 and not 16 as elsewhere: the window of one bag is narrow and bags have long names.
-- With a controller there is only the wide window, seen from farther away: titleLarge as in the
-- inventory, bodyMedium in the field.
local PAD_SEARCH, PAD_FIELD, PAD_TITLE, PAD_WORDS = 58, 32, 22, 14
-- With a controller: how much more room the head needs, the size of the game's sign for the search,
-- the height of the hints below the window with the gap under them, and what the game keeps from the
-- side (ContainerFrame.lua:1323). WIDE is what the inventory keeps in the place of EDGE: 12, because
-- with its 16 the window would lie over the target's target card. AIR is what the hints keep.
local GROW, SIGN, HINTS, SIDE, WIDE, AIR = 20, 18, 44 + 4, 20, 12, 8
-- The dot of a new item: its size with the dark edge, and how far it lies in the corner.
local DOT, INSET = 10, 2
-- The ring around the chosen button: how far it reaches out, its line, and the corner of our icons
-- (Media.IconShape). The game puts 5 between two buttons.
local REACH, LINE, CORNER = 3, 2, 9 / 64
-- The rings of a new item, and the size of the sign for an item that starts a quest.
local QUEST_R, QUEST_G, QUEST_B = Look.QUEST_R, Look.QUEST_G, Look.QUEST_B

-- ---------------------------------------------------------------------------
-- Items
-- ---------------------------------------------------------------------------

-- Button -> the sign on it for an item that starts a quest.
local signs = {}
-- Whether the game shows its interface for a controller. Known once the parts are built.
local pad = false
-- Whether its interface is on right now. pad says how the window was built at login; the player can turn
-- to the mouse and back without a reload, and then only places change.
local playing = false
-- What this window keeps at its sides: EDGE, or WIDE where Inventory/Pad.lua lays out the items.
local edge, wide = EDGE, EDGE

local function paintDot(texture)
	texture:SetVertexColor(Theme.Color("nightRed"))
end

-- Hooks what the running game has. Our copy of its code can be older, so a method may be gone: then
-- nothing is hooked, and what hangs on it stays the game's. True when it was there.
local function follow(object, name, fn)
	if type(object[name]) ~= "function" then
		T.Fire("GameLacks", (object.GetName and object:GetName() or "?") .. "." .. name)
		return false
	end
	hooksecurefunc(object, name, fn)
	return true
end

-- The game keeps the light of the button on that the d-pad has chosen (SmartNavigation.lua:694), and
-- everything in that layer with it. So our ring needs no event.
local function addFocus(button)
	-- The game's own frame for the same (ContainerFrame.lua:1665-1667).
	if button.Highlight then
		button.Highlight:SetAlpha(0)
	end
	local size = button:GetWidth()
	local ring = button:CreateTexture(nil, "HIGHLIGHT", nil, 2)
	Media.Ring(ring, size * CORNER + REACH, LINE)
	Look.Place(ring, size + 2 * REACH, size + 2 * REACH, button)
	Theme.Bind(ring, Look.PaintPrimary)
end

local function dressItem(button)
	Look.Item(button)
	T.BagKinds.Dress(button, true)
	-- What is filtered out, or cannot be put where you are about to put something, goes dark.
	Media.ClipIcon(button.ItemContextOverlay, button)

	-- The game lets both flash. Each time it also picks a picture for the first of them.
	local new, flash = button.NewItemTexture, button.flash
	new:SetBlendMode("BLEND")
	new:SetDrawLayer("OVERLAY", 4)
	Theme.Bind(new, pad and paintDot or Look.PaintPrimary)
	flash:SetTexture(Media.IconShape)
	flash:SetTexCoord(0, 1, 0, 1)
	flash:ClearAllPoints()
	flash:SetAllPoints(button)

	signs[button] = Look.SlotSigns(button)
	if pad then
		addFocus(button)
	end
end

local function refreshItem(button)
	if not signs[button] then
		dressItem(button)
	end
	local filled = button:HasItem()
	Look.RefreshItem(button, not filled)
	if not filled then
		-- The game draws a slot there, and in the window for all bags a picture of the bag.
		-- Ours is the tile below.
		button.icon:SetAlpha(0)
		button.EmptyBagIcon:SetAlpha(0)
	end
	-- What fits in an empty slot, where the bag is for one kind of thing.
	if filled then T.BagKinds.Show(button) else T.BagKinds.ShowAt(button, button:GetBagID()) end

	local quest, starts = button.IconQuestTexture, false
	if filled and quest:IsShown() then
		local info = GetQuestInfo(button:GetBagID(), button:GetID())
		starts = info.questID and not info.isActive
		Look.TintItem(button, QUEST_R, QUEST_G, QUEST_B)
	end
	quest:SetAlpha(0)
	signs[button]:SetShown(starts)

	local new = button.NewItemTexture
	if new:IsShown() then
		new:SetTexCoord(0, 1, 0, 1)
		new:ClearAllPoints()
		if pad then
			-- A ring means chosen there, so a new item has the dot of the inventory. It is the game's
			-- own picture, which it fades and hides by itself, so the dark edge is part of the file.
			new:SetPoint("TOPRIGHT", -INSET, -INSET)
			new:SetSize(DOT, DOT)
			Media.Dot(new, DOT * Bars.Scaled(button))
			paintDot(new)
		else
			new:SetAllPoints(button)
			Bars.Ring(new, button:GetWidth(), Look.NEW)
			Look.PaintPrimary(new)
		end
	end
end

-- Right after the game handed out its buttons, and each time it filled them.
local function refreshItems(window)
	for _, button in ipairs(window.Items) do
		refreshItem(button)
	end
end

-- ---------------------------------------------------------------------------
-- The row of bags, only with a controller
-- ---------------------------------------------------------------------------

-- Bag button -> the icon on it for an empty place and for a closed bag.
local bagSigns = {}

-- The game puts all its pictures back when a bag changes, opens or closes
-- (Shared/MainMenuBarBagButtons.lua:232-247).
local function refreshBag(button)
	local there, closed = button:HasBag(), button.isCollapsed
	Bars.Hover(button)
	button:GetNormalTexture():SetAlpha(0)
	button.IconBorder:SetAlpha(0)
	button.SlotHighlightTexture:SetAlpha(0)
	if there then
		button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	button.icon:SetAlpha(not there and 0 or closed and DISABLED or 1)
	local sign = bagSigns[button]
	Look.SetIcon(sign, there and "chevron_right" or "add")
	sign:SetShown(closed or not there)
end

local function dressBag(button)
	Look.Item(button, true)
	if button.SquareMask then
		button.icon:RemoveMaskTexture(button.SquareMask)
	end
	Media.ClipIcon(button.ItemContextOverlay, button)
	bagSigns[button] = Look.Glyph(button, "add", 20, "onNight")
	bagSigns[button]:SetPoint("CENTER")
	addFocus(button)
	refreshBag(button)
	if not follow(button, "UpdateBorderAtlases", refreshBag) then
		follow(button, "UpdateTextures", refreshBag)
	end
end

-- ---------------------------------------------------------------------------
-- Money and currencies
-- ---------------------------------------------------------------------------

local function dressMoney(money)
	-- Without the game's box: there is hardly room between the items and the edge.
	Look.Hide(money.Border)
	for _, button in ipairs({ money.GoldButton, money.SilverButton, money.CopperButton }) do
		button:SetNormalFontObject(Look.Font("onNight", WORDS))
	end
end

local function refreshTokens(tokens)
	for _, token in ipairs(tokens.Tokens) do
		Look.Words(token.Count, "onNight", true)
	end
end

-- The currencies you watch come with another part of the game, which may load later.
local watched

local function dressTokens()
	local tokens = _G.BackpackTokenFrame
	if watched or not tokens then
		return
	end
	watched = tokens
	Look.Hide(tokens.Border)
	follow(tokens, "Update", refreshTokens)
	if tokens.Tokens then
		refreshTokens(tokens)
	end
end

-- ---------------------------------------------------------------------------
-- The windows
-- ---------------------------------------------------------------------------

local function placeClose(window)
	window.CloseButton:ClearAllPoints()
	window.CloseButton:SetPoint("CENTER", window, "TOPRIGHT", -EDGE - BUTTON / 2, -MIDDLE)
end

-- The first line of the window. The count of the free slots stands where the mouse has the button to close.
local function placeHead(window)
	local portrait, title, count, sign = window.PortraitContainer.portrait, window.TitleContainer.TitleText, window.CountContainer, window.SearchBoxIcon
	portrait:ClearAllPoints()
	portrait:SetPoint("CENTER", window, "TOPLEFT", edge + PORTRAIT / 2, -MIDDLE)
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", edge + PORTRAIT + 8, -MIDDLE)
	if playing and count then
		count.Count:ClearAllPoints()
		count.Count:SetPoint("RIGHT", window, "TOPRIGHT", -edge, -MIDDLE)
		title:SetPoint("RIGHT", count.Count, "LEFT", -8, 0)
	else
		title:SetPoint("RIGHT", window, "TOPRIGHT", -EDGE - BUTTON - 2, -MIDDLE)
	end
	if playing and sign then
		sign:ClearAllPoints()
		sign:SetPoint("LEFT", window, "TOPLEFT", edge, -PAD_SEARCH)
	end
end

local function dressWindow(window)
	window.NineSlice:SetAlpha(0)
	window.Bg:SetAlpha(0)
	Look.Card(window, RADIUS)

	-- The game keeps its round mask on the portrait.
	local portrait = window.PortraitContainer.portrait
	placeHead(window)
	portrait:SetSize(PORTRAIT, PORTRAIT)
	-- Pictures of bags have a light frame of their own at the edge.
	portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	-- A click on it, or on the title, opens the menu of the bag.
	local menu = window.PortraitButton
	menu.Highlight:SetAlpha(0)
	local spot = CreateFrame("Frame", nil, menu)
	spot:SetSize(PORTRAIT + 8, PORTRAIT + 8)
	spot:SetPoint("CENTER", portrait)
	Look.Press(menu, Look.Light(menu, PORTRAIT / 2 + 4, spot))
	if pad then
		local ring = Look.Shape(menu, "nightPrimary", PORTRAIT / 2 + 4, "HIGHLIGHT", 2)
		Media.RoundRing(ring, PORTRAIT / 2 + 4, LINE)
		ring:SetAllPoints(spot)
	end
	local filter = window.FilterIcon
	if filter then
		filter:SetSize(16, 16)
		filter:ClearAllPoints()
		filter:SetPoint("CENTER", portrait, "BOTTOMRIGHT", -3, 3)
	end

	local title = window.TitleContainer.TitleText
	title:SetJustifyH("LEFT")
	-- The window of one bag is too narrow for "Small Brown Pouch" on one line, and beside others its name counts.
	title:SetWordWrap(not pad)
	title:SetMaxLines(pad and 1 or 2)
	Look.Words(title, "onNight", not pad, pad and PAD_TITLE or TITLE)

	window.CloseButton:SetSize(BUTTON, BUTTON)
	Look.IconButton(window.CloseButton, "close", 16)
	placeClose(window)
	if window.MoneyFrame then
		dressMoney(window.MoneyFrame)
		follow(window, "UpdateCurrencyFrames", dressTokens)
	end
	refreshItems(window)
	follow(window, "UpdateItemSlots", refreshItems)
	follow(window, "UpdateItems", refreshItems)
end

-- What the window has only with a controller.
local function dressPad(window)
	local count, bar = window.CountContainer, _G.GamepadBagBar
	if count then
		Look.Words(count.Count, "onNightVariant", true, WORDS)
	end
	if bar then
		for _, button in ipairs(bar.BagButtonArray) do
			T.SafeCall(dressBag, button)
		end
	end
end

-- The game leaves less room above the items than with the mouse, too little for our field. They hang on
-- the money at the bottom, so the window grows upward and nothing in it moves.
local function grow(window)
	local now = InputUtil.IsGamepadUIEnabled()
	if now ~= playing then
		playing = now
		edge = now and wide or EDGE
		placeHead(window)
	end
	if playing and HUD.MayMove(window) then
		window:SetHeight(window:GetHeight() + GROW)
	end
end

-- The field to search and the button to clean up move to the window that holds the backpack.
local function placeSearch(window)
	local box, sort = _G.BagItemSearchBox, _G.BagItemAutoSortButton
	if box:GetParent() ~= window or not box:IsShown() then
		return
	end
	if not pad and InputUtil.IsGamepadUIEnabled() then
		-- Built for the mouse: the game's places are right for its sign until the player reloads.
		return
	end
	-- With a controller the game cleans up from the menu of the portrait.
	local left, right, down = playing and SIGN + 8 or 0, playing and 0 or BUTTON + 8, playing and PAD_SEARCH or SEARCH
	if not playing then
		sort:ClearAllPoints()
		sort:SetPoint("CENTER", window, "TOPRIGHT", -EDGE - BUTTON / 2, -SEARCH)
	end
	box:ClearAllPoints()
	box:SetPoint("LEFT", window, "TOPLEFT", edge + left, -down)
	box:SetPoint("RIGHT", window, "TOPRIGHT", -edge - right, -down)
	box:SetHeight(pad and PAD_FIELD or FIELD)
end

-- The game knows nothing of our upright bars. It stands the first bag on the side of the screen,
-- and every other one on the first.
local windows = {}

-- The widest bar of hints seen below the window. It begins at the left edge of the window and can be
-- wider than that, in German for example. Its words change with every step of the d-pad, so it is
-- only looked at when the bags open and close, and the window holds still in between.
local widest = 0

local function readHints(window)
	local legend = window.gamepadFooter and window.gamepadFooter.inputLegend
	local width = legend and legend:GetWidth() or 0
	if width <= widest then
		return false
	end
	widest = width
	return true
end

-- How far a window of this scale and width stands from the right and the lower edge of the screen, in
-- its units.
local function corner(scale, width)
	local margin = dp(T.Shell.MARGIN)
	local x, y = (Bars.Side() + margin) / scale, (max(Bars.Corner(), margin) + margin) / scale
	if playing then
		-- The hints hang below the window.
		x, y = max(x, SIDE, widest + AIR - width), max(y, (Bars.Floor() + margin) / scale + HINTS)
	end
	return x, y
end

local function standAside()
	for _, window in ipairs(windows) do
		local _, to = window:GetPoint(1)
		if window:IsShown() and to == window:GetParent() and HUD.MayMove(window) then
			local scale = Bars.Scaled(window)
			local x, y = corner(scale, window:GetWidth())
			if playing then
				-- The game made it small enough for the place it chose itself, so it never goes
				-- higher than the screen allows.
				y = max(HINTS, min(y, HUD.Root:GetHeight() / scale - window:GetHeight()))
			end
			window:ClearAllPoints()
			window:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", -x, y)
		end
	end
end

-- For Inventory/Pad.lua, which gives this window another size.
T.Bags = { Place = standAside, Corner = corner }

HUD.Part(function()
	local whole = _G.ContainerFrameCombinedBags
	local ours = T.Settings.Get("inventory.on")
	pad = T.Pad.On()
	playing = pad
	-- With the mouse the inventory puts these windows away and has its own. With a controller it
	-- sorts the game's window, which needs our look too.
	local wanted
	if pad then
		wanted = ours or T.Settings.Get("bags.on")
	else
		wanted = not ours and T.Settings.Get("bags.on")
	end
	if not (whole and wanted) then
		return
	end
	windows[1] = whole
	local i = 1
	-- With a controller the game only ever shows the one for all bags (ContainerFrame.lua:2178).
	while not pad and _G["ContainerFrame" .. i] do
		windows[#windows + 1] = _G["ContainerFrame" .. i]
		i = i + 1
	end
	if pad and ours and T.Inventory.Pad and T.Inventory.Pad.Works() then
		edge, wide = WIDE, WIDE
	end
	Look.Search(_G.BagItemSearchBox, pad and PAD_FIELD or FIELD, pad and PAD_WORDS or WORDS)
	_G.BagItemAutoSortButton:SetSize(BUTTON, BUTTON)
	Look.IconButton(_G.BagItemAutoSortButton, "sort", 18)
	for _, window in ipairs(windows) do
		dressWindow(window)
		follow(window, "UpdateSearchBox", placeSearch)
		placeSearch(window)
	end
	dressTokens()
	if pad then
		dressPad(whole)
		follow(whole, "UpdateFrameSize", grow)
		-- The game writes its hints while it opens the window, and they have their size a frame later.
		whole:HookScript("OnShow", function()
			C_Timer.After(0, function()
				if whole:IsShown() and readHints(whole) then
					standAside()
				end
			end)
		end)
		whole:HookScript("OnHide", readHints)
	end
	if type(_G.UpdateContainerFrameAnchors) == "function" then
		hooksecurefunc("UpdateContainerFrameAnchors", standAside)
	else
		T.Fire("GameLacks", "UpdateContainerFrameAnchors")
	end
	standAside()
end)
