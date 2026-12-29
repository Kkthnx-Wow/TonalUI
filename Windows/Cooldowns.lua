--[[-----------------------------------------------------------------------------
	The game's own display of cooldowns and buffs, the window that sorts them, and the bar that
	counts down to the start of a match.
	Times, stacks and pictures can be hidden from addons in combat, and the game makes and fills
	the icons there. So nothing here reads a value: only pictures, masks, fonts and places change.
	What the colors of an icon, its sweep and its border say stays the game's.
	The displays measure their children, so nothing of ours is a child of them, only of an icon.
	The large numbers of the last seconds stay the game's: they are pictures that it animates.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Media, Theme = T.HUD, T.Look, T.Media, T.Theme
local ipairs, pairs, abs, hooksecurefunc, issecretvalue = ipairs, pairs, math.abs, hooksecurefunc, issecretvalue
local max = math.max

-- ---------------------------------------------------------------------------
-- Icons and bars on the screen
-- ---------------------------------------------------------------------------

-- The game lays the icons 4 closer than the player chose, because its mask leaves an edge of each
-- one empty. Ours fill their shape, so they are 2 smaller on every side.
local INSET = 2
-- The corners of a bar as high as a line of text, as those of the swing timers.
local BAR = 4
local COUNT, SMALL = 14, 12

local dressed = {}

local function fit(part, around)
	part:ClearAllPoints()
	part:SetPoint("TOPLEFT", around, "TOPLEFT", INSET, -INSET)
	part:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", -INSET, INSET)
end

-- holder: the frame the icon lies on. far: the game's shade for a target out of range, which stays.
local function dressIcon(icon, holder, far)
	for _, region in ipairs({ holder:GetRegions() }) do
		if region:IsObjectType("Texture") and region ~= icon and region ~= far then
			region:SetAlpha(0)
		end
	end
	for i = icon:GetNumMaskTextures(), 1, -1 do
		icon:RemoveMaskTexture(icon:GetMaskTexture(i))
	end
	fit(icon, holder)
	Look.Picture(icon, holder)
	if far then
		fit(far, holder)
		Media.ClipIcon(far, holder):SetAllPoints(far)
	end
end

-- The number lies on pictures of any color.
local function dressCount(text, size)
	Media.Font(text, Media.Medium, size, "OUTLINE")
end

local function dressSpell(item, count)
	dressIcon(item.Icon, item, item.OutOfRange)
	-- The game gives the sweep its color again with each time: dark, or golden for a buff.
	fit(item.Cooldown, item)
	item.Cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.7)
	local flash = item.CooldownFlash
	if flash then
		-- The game puts it 1 higher than the icon.
		flash:SetPoint("TOPLEFT", INSET, 1 - INSET)
		flash:SetPoint("BOTTOMRIGHT", -INSET, 1 + INSET)
	end
	dressCount(item.ChargeCount and item.ChargeCount.Current or item.Applications.Applications, count)
end

local function dressBar(item)
	local bar = item.Bar
	dressIcon(item.Icon.Icon, item.Icon)
	dressCount(item.Icon.Applications, SMALL)
	Look.Hide(bar)
	T.Talk.Fill(bar, BAR, "night")
	Look.Words(bar.Name, "onNight", true, SMALL)
	Look.Words(bar.Duration, "onNight", true, SMALL)
end

local function dressItem(viewer, item)
	if not dressed[item] then
		dressed[item] = true
		T.SafeCall(item.Bar and dressBar or dressSpell, item, viewer == _G.UtilityCooldownViewer and SMALL or COUNT)
	end
end

-- The warning before a buff ends reaches 6 past an icon, and is measured from the item.
local WARNING = 6 - INSET

local function placeWarning(_, frame, item)
	if not item.Bar then
		frame:SetPoint("TOPLEFT", item, "TOPLEFT", -WARNING, WARNING)
		frame:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", WARNING, -WARNING)
	end
end

local function dressViewers()
	for _, name in ipairs({ "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }) do
		local viewer = _G[name]
		hooksecurefunc(viewer, "OnAcquireItemFrame", dressItem)
		hooksecurefunc(viewer, "AnchorPandemicStateFrame", placeWarning)
		for item in viewer.itemFramePool:EnumerateActive() do
			dressItem(viewer, item)
		end
	end
end

-- ---------------------------------------------------------------------------
-- The window that sorts them: headings and what lies below them
-- ---------------------------------------------------------------------------

-- An empty slot holds a drawing, as faint as in the bags.
local EMPTY = 0.45

-- Bar -> whether it stands for a spell the player does not have.
local idle, shaded = {}, {}

local function paintHeading(header)
	header.Name:SetTextColor(Theme.Color("nightPrimary"))
end

local function turn(header, collapsed)
	Look.Fold(header, not collapsed, header.Name, "nightBand", "nightPrimary")
end

local function dressHeading(header, open)
	turn(header, not open)
	hooksecurefunc(header, "UpdateCollapsedState", turn)
	-- The game colors the words whenever the pointer comes or goes.
	hooksecurefunc(header, "CheckHighlightTitle", paintHeading)
end

local function paintBar(fill)
	fill:SetVertexColor(Theme.Color(idle[fill] and "nightBand" or "nightFill"))
end

-- The game has just colored the bar: orange, or gray for a spell the player does not have.
local function refreshBar(item)
	local fill = item.Bar.FillTexture
	local r, g, b = fill:GetVertexColor()
	idle[fill] = abs(r - g) < 0.02 and abs(g - b) < 0.02
	paintBar(fill)
end

local function dressEntry(item)
	Look.Picture(item.Icon, item)
	local light = item.Highlight
	light:SetTexture(Media.IconShape)
	light:SetBlendMode("BLEND")
	light:SetAlpha(Look.HOVER)
	local bar = item.Bar
	if bar then
		-- An empty line has no fill, and the game says so with the opacity.
		local fill = bar.FillTexture
		local strength = fill:GetAlpha()
		refreshBar(item)
		Look.Hide(bar)
		T.Talk.Fill(bar, BAR, "night")
		fill:SetAlpha(strength)
		Theme.Bind(fill, paintBar)
		Look.Words(bar.Name, "onNight", true, SMALL)
		hooksecurefunc(item, "RefreshIconState", refreshBar)
	end
end

-- The shade over what the search leaves out. The game makes it when it is needed.
local function clipShade(shade, radius)
	if shade and not shaded[shade] then
		shaded[shade] = true
		if radius then
			local mask = Media.Clip(shade, shade:GetParent())
			mask:SetAllPoints(shade)
			Media.Round(mask, radius)
		else
			Media.ClipIcon(shade, shade:GetParent()):SetAllPoints(shade)
		end
	end
end

local function refreshGroup(group)
	if not dressed[group] then
		dressed[group] = true
		dressHeading(group.Header, group.Container:IsShown())
	end
	for item in group.itemPool:EnumerateActive() do
		if not dressed[item] then
			dressed[item] = true
			dressEntry(item)
		end
		-- An icon loses its edge, the drawing of an empty slot stays whole: an atlas keeps the
		-- corners of the picture before it, unless told otherwise. The picture of a spell can be
		-- hidden from addons, that of an empty slot never is.
		local atlas = item.Icon:GetAtlas()
		local empty = not issecretvalue(atlas) and atlas ~= nil
		item.Icon:SetAlpha(empty and EMPTY or 1)
		if empty then
			item.Icon:SetAtlas(atlas, false, nil, true)
		else
			item.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
		clipShade(item.FilterOverlay)
		clipShade(item.BarFilterOverlay, BAR)
	end
end

-- ---------------------------------------------------------------------------
-- The window itself
-- ---------------------------------------------------------------------------

-- The tabs, with the numbers of the collections: the game draws them 4 left of their middle.
local SHIFT, GAP = 4, 12
-- HIGH: the search box and what stands at the lower edge. TOP: where the panel begins.
local HIGH, TOP = 24, 62
local TABS = { SpellsTab = "hourglass_top", AurasTab = "shield", GroupBuffsTab = "groups" }

local function refreshTabs(window)
	for key, icon in pairs(TABS) do
		local tab = window[key]
		-- The game gives the one it switches off its opacity again.
		tab.Icon:SetAlpha(0)
		T.Social.TabIcon(tab, icon, not tab.isTabDisabled)
	end
end

local function dressTabs(window)
	for key, icon in pairs(TABS) do
		local tab = window[key]
		T.Social.Tab(tab, icon, tab.SelectedTexture, tab.HighlightTexture, -SHIFT)
		-- The dot for something new.
		if tab.NewOptionsFrame then
			tab.NewOptionsFrame:SetAlpha(1)
		end
	end
	local first, last = window.SpellsTab, window.GroupBuffsTab
	first:ClearAllPoints()
	first:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, -28)
	local rail = T.Social.Rail(window)
	rail:SetPoint("TOP", first, "TOP", -SHIFT, 4)
	rail:SetPoint("BOTTOM", last, "BOTTOM", -SHIFT, -4)
	rail:Show()
	-- The game puts these a tab and 7 beside the window, which can end on our rail.
	local reach = max(first:GetWidth() + 7, GAP + first:GetWidth() / 2 - SHIFT + rail:GetWidth() / 2 + T.Character.EDGE)
	for _, alert in ipairs({ _G.CooldownViewerSettingsEditAlert, _G.GroupBuffFilterEditVisualAlert }) do
		alert:SetPoint("TOPLEFT", window, "TOPRIGHT", reach, 0)
	end
	refreshTabs(window)
	hooksecurefunc(window, "UpdateGroupBuffsTabState", refreshTabs)
end

local function dressWindow(window)
	local C, Talk = T.Character, T.Talk
	local side, foot = C.EDGE, C.EDGE * 2 + HIGH
	Talk.Window(window, Talk.ABOVE)
	Talk.Panel(window, side, -TOP, -side, foot)

	local search, menu = window.SearchBox, window.SettingsDropdown
	search:ClearAllPoints()
	search:SetPoint("TOPLEFT", C.WORDS, -31)
	search:SetPoint("TOPRIGHT", -side - HIGH - 6, -31)
	search:SetHeight(HIGH)
	T.Social.Search(search, HIGH, 12)
	menu:SetSize(HIGH, HIGH)
	menu:ClearAllPoints()
	menu:SetPoint("LEFT", search, "RIGHT", 6, 0)
	Look.IconButton(menu, "settings", 18)

	for _, page in ipairs({ window.CooldownScroll, window.GroupBuffFilter }) do
		page:ClearAllPoints()
		page:SetPoint("TOPLEFT", side + 8, -TOP - 8)
		page:SetPoint("BOTTOMRIGHT", -30, foot + 8)
	end
	Look.ScrollBar(window.CooldownScroll.ScrollBar)
	Look.ScrollBar(window.GroupBuffFilter.Scroll.ScrollBar)

	-- The game makes the menu 220 wide each time, which would touch the button. Held on both sides
	-- it cannot.
	local undo, layout = window.UndoButton, window.LayoutDropdown
	undo:SetHeight(HIGH)
	undo:ClearAllPoints()
	undo:SetPoint("BOTTOMRIGHT", -side, side)
	Talk.Side(undo)
	layout:SetHeight(HIGH)
	layout:ClearAllPoints()
	layout:SetPoint("BOTTOMLEFT", side, side)
	layout:SetPoint("BOTTOMRIGHT", undo, "BOTTOMLEFT", -side, 0)
	T.Social.Dropdown(layout)
end

local function dressSettings(window)
	T.SafeCall(dressWindow, window)
	T.SafeCall(dressTabs, window)
	T.Roles.OwnPortrait(window)
	hooksecurefunc(window, "SetPortraitToSpecIcon", T.Roles.OwnPortrait)
	local function refresh()
		for group in window.categoryPool:EnumerateActive() do
			refreshGroup(group)
		end
	end
	-- Its event for new data calls RefreshLayout without asking the window for it, so a hook on
	-- that misses it. This one is called at its end, when all groups are filled.
	hooksecurefunc(window, "UpdateGroupBuffsTabState", refresh)
	hooksecurefunc(window, "RefreshVisibleCategories", refresh)
	hooksecurefunc(window, "ApplyFilter", refresh)
	refresh()

	local filter = window.GroupBuffFilter
	for _, section in ipairs({ filter.shownSection, filter.hiddenSection }) do
		hooksecurefunc(section, "RefreshLayout", refreshGroup)
		hooksecurefunc(section, "ApplyFilter", refreshGroup)
		refreshGroup(section)
	end
end

-- ---------------------------------------------------------------------------
-- Its small windows: an alert for a spell
-- ---------------------------------------------------------------------------

local function dressAlert(window)
	T.Social.Dialog(window, window.BG)
	Look.Picture(window.Icon, window)
	T.Social.Button(window.AddButton, true)
end

-- ---------------------------------------------------------------------------
-- The bar before a match, and for a countdown of the group
-- ---------------------------------------------------------------------------

-- The game stacks these 24 apart.
local COUNTDOWN = 18

-- The game fades the bar in and out, and all of ours lies on it.
local function dressCountdown(timer)
	local bar = timer.bar
	Look.Hide(bar)
	bar:SetHeight(COUNTDOWN)
	T.Talk.Fill(bar, BAR, "night")
	Look.Words(bar.timeText, "onNight", true, SMALL)
end

local function dressCountdowns()
	for _, timer in ipairs(_G.TimerTracker.timerList) do
		if not dressed[timer] then
			dressed[timer] = true
			dressCountdown(timer)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Start
-- ---------------------------------------------------------------------------

HUD.Part(function()
	if not (T.Settings.Get("cooldowns.on") and T.Character and T.Social and T.Talk) then
		return
	end
	if _G.TimerTracker then
		hooksecurefunc("TimerTracker_StartTimerOfType", dressCountdowns)
		T.SafeCall(dressCountdowns)
	end
	EventUtil.ContinueOnAddOnLoaded("Blizzard_CooldownViewer", function()
		T.SafeCall(dressViewers)
		T.SafeCall(dressSettings, _G.CooldownViewerSettings)
		T.SafeCall(dressAlert, _G.CooldownViewerSettingsEditAlert)
		T.SafeCall(dressAlert, _G.GroupBuffFilterEditVisualAlert)
		-- The game makes these two from templates of Edit Mode.
		T.SafeCall(T.Layouts.Question, _G.CooldownViewerLayoutDialog)
		T.SafeCall(T.Layouts.Import, _G.CooldownViewerImportLayoutDialog)
	end)
end)
