--[[-----------------------------------------------------------------------------
	The game's spellbook and talents, one window with two pages. The game fills it, turns its
	pages and casts what is clicked. A spell that is clicked must reach the game untouched, so
	its buttons get no scripts of ours, only pictures, and nothing is written into them.
	The window holds a protected button (the one of the combat assistant), so the game guards
	the whole window in combat. Frames are only moved while it is dressed, outside of combat.
	What happens on every refill touches pictures and texts, which are never guarded.
	Talents and their lines keep the game's look: their colors say what can be learned.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Look, Media, Theme = T.HUD, T.Bars, T.Controls, T.Look, T.Media, T.Theme
local ipairs, hooksecurefunc, CreateFrame = ipairs, hooksecurefunc, CreateFrame

local WHITE = "Interface\\Buttons\\WHITE8X8"
-- The pill behind a page's icon, as on the rail of the character window. Its height is that of
-- the game's tabs. ICON: the picture in it, and GAME: how large the game makes that picture.
local PILL, ICON, GAME = 32, 24, 36
-- The tabs of the talents have words. The game gives its row there less room than in the
-- spellbook, so the pill is lower than Material's 32, or it would touch title and panel. MARK:
-- the sign behind the words, and the room before it.
local LOW, MARK, SPACE = 28, 16, 4
-- Where the panel begins below the top of the window: under the row of tabs.
local TOP = 78
-- Buttons in the head of the window, and their icons.
local SMALL, SIGN = 24, 20
-- The words of a spell, those below them, and the heading of a group: Material's titleSmall,
-- bodySmall and titleLarge.
local NAME, SUB, HEADING = 14, 12, 22
-- The ring of a spell that is on no bar, and the light of a button under the pointer and held down.
local RING, HOVER, HELD = 2, Look.HOVER, Look.HELD

local Spells = {}
T.Spells = Spells

-- ---------------------------------------------------------------------------
-- Shared with the window of the professions
-- ---------------------------------------------------------------------------

local function paintLine(line)
	line:SetVertexColor(Theme.Color("nightLine"))
end

-- One of the game's ornaments as a plain line. It keeps its place. high: standing up.
function Spells.Line(texture, high)
	texture:SetTexture(WHITE)
	texture:SetTexCoord(0, 1, 0, 1)
	if high then
		texture:SetWidth(1)
	else
		texture:SetHeight(1)
	end
	Theme.Bind(texture, paintLine)
end

-- The button that explains the window. The game makes it large, for its picture, and lays it
-- over the portrait.
function Spells.Help(button, ...)
	HUD.Strip(button)
	button:SetSize(SMALL, SMALL)
	button:SetHitRectInsets(0, 0, 0, 0)
	button:ClearAllPoints()
	button:SetPoint(...)
	Look.IconButton(button, "help", SIGN)
end

-- Background, title, portrait and close button. right: the room the buttons need there.
function Spells.Frame(window, right)
	local title = T.Talk.Head(window)
	title:ClearAllPoints()
	title:SetPoint("LEFT", window, "TOPLEFT", T.Character.WORDS, -19)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -right, -19)
	T.Talk.Close(window)
end

-- ---------------------------------------------------------------------------
-- Tabs
-- ---------------------------------------------------------------------------

-- Tab -> the pill behind it while it is open, and tab -> the sign behind its words.
local pills, marks = {}, {}

-- The game writes its check mark and its lock into the words. Ours stand beside them, so the
-- words are the plain name again. forceDisabled: the player has not learned a second set yet.
local function refreshWords(tab)
	local locked, mark, words = tab.forceDisabled, marks[tab], tab.Text
	local role = locked and "nightFaint" or tab.isSelected and "onNight" or "onNightVariant"
	local font, icon = Look.Font(role, NAME), locked and "lock" or tab.isActive and "check"
	tab:SetNormalFontObject(font)
	tab:SetHighlightFontObject(font)
	-- The open one is a disabled button of the game.
	tab:SetDisabledFontObject(font)
	words:SetText(tab.tabText)
	words:ClearAllPoints()
	words:SetPoint("CENTER", icon and -(MARK + SPACE) / 2 or 0, 0)
	mark:SetShown(icon and true or false)
	if icon then
		Look.SetIcon(mark, icon)
		Controls.Paint(mark, role)
		mark:SetPoint("LEFT", words, "CENTER", words:GetStringWidth() / 2 + SPACE, 0)
	end
end

-- Without a pet the game adds its tab without a picture, and hides it. So the words tell which
-- kind a tab is (error for every hunter without a pet, 2026-12-21).
local function refreshTab(tab)
	pills[tab]:SetShown(tab.isSelected)
	if not tab.tabText then
		-- The game puts its picture back to where it was each time.
		tab.Icon:ClearAllPoints()
		tab.Icon:SetPoint("CENTER")
	else
		refreshWords(tab)
	end
end

local function dressTab(tab)
	Look.Hide(tab, tab.Icon)
	local around, high = tab, PILL
	if tab.tabText then
		around, high = CreateFrame("Frame", nil, tab), LOW
		around:SetPoint("LEFT")
		around:SetPoint("RIGHT")
		around:SetHeight(LOW)
	end
	pills[tab] = Look.Shape(tab, "nightContainer", high / 2, "BACKGROUND", 1)
	pills[tab]:SetAllPoints(around)
	Look.Press(tab, Look.Light(tab, high / 2, around))
	if not tab.tabText then
		-- The game measures the picture to size the tab, so it gets a scale and keeps its size.
		tab.Icon:SetScale(ICON / GAME)
		tab.Icon:RemoveMaskTexture(tab.IconMask)
		Look.Picture(tab.Icon, tab)
	else
		marks[tab] = Look.Glyph(tab, "check", MARK, "onNight")
		hooksecurefunc(tab, "UpdateTabText", refreshTab)
	end
	hooksecurefunc(tab, "SetTabSelected", refreshTab)
end

local function dressTabs(system)
	for _, tab in ipairs(system.tabs) do
		if not pills[tab] then
			dressTab(tab)
		end
		refreshTab(tab)
	end
end

-- The game throws the tabs away and adds them again whenever spells change.
local function followTabs(system)
	dressTabs(system)
	hooksecurefunc(system, "AddTab", dressTabs)
end

-- ---------------------------------------------------------------------------
-- Spells
-- ---------------------------------------------------------------------------

-- Spell -> our mask, which makes a rounded square of its picture.
local masks = {}

local function paintMark(mark)
	mark:SetVertexColor(Theme.Color("nightPrimary"))
end

-- The light of the game's button, on the picture instead of the whole button. It gets the mask of
-- the game too, so it is round where the picture is.
local function lighten(texture, button)
	texture:ClearAllPoints()
	texture:SetAllPoints(button.Icon)
	texture:AddMaskTexture(button.IconMask)
end

local function dressSpell(item)
	local button = item.Button
	item.Backplate:SetTexture(nil)
	for _, key in ipairs({ "BorderShadow", "Border", "BorderSheen", "TrainableShadow", "TrainableBackplate" }) do
		button[key]:SetAlpha(0)
	end
	button.FxModelScene:SetAlpha(0)

	local icon = button.Icon
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local mask = Media.ClipIcon(icon, button)
	if mask then
		mask:SetAllPoints(icon)
		-- The shades the game lays over the picture have the same corners.
		button.LevelLinkIconCover:AddMaskTexture(mask)
		button.ClickBindingIconCover:AddMaskTexture(mask)
		masks[item] = mask
	else
		masks[item] = false
	end

	button:SetPushedTexture(Media.IconShape)
	Bars.Hover(button)
	lighten(button:GetHighlightTexture(), button)
	lighten(button:GetPushedTexture(), button)

	-- A spell on no bar: the game lets this one glow, so it only gets another picture.
	local free = button.ActionBarHighlight
	free:ClearAllPoints()
	free:SetAllPoints(icon)
	Bars.Ring(free, icon:GetWidth(), RING)
	free:SetTexCoord(0, 1, 0, 1)
	free:SetBlendMode("BLEND")
	Theme.Bind(free, paintMark)
	for _, key in ipairs({ "Corners", "Shine" }) do
		local part = button.AutoCastOverlay[key]
		part:SetDesaturated(true)
		Theme.Bind(part, paintMark)
	end

	button.Cooldown:SetSwipeTexture(Media.IconShape, 0, 0, 0, 0.65)
	Look.Words(item.Name, "onNight", true, NAME)
	Look.Words(item.SubName, "onNightVariant", false, SUB)
	Look.Words(item.RequiredLevel, "onNightVariant", false, SUB)
end

-- ready: the page around the spells is dressed. Until then they keep the game's look as well.
-- followed: the spells whose functions tell us when they change.
local ready, followed = false, {}

-- The game measures the words right after this, so they need our font by then.
local function prepareSpell(item)
	followed[item] = true
	if not ready then
		return
	end
	if masks[item] == nil then
		dressSpell(item)
	end
	-- What is not learned cannot be used, so it does not light up. Nor does an empty place.
	local dead, button = item.isUnlearned or item.isFiller, item.Button
	button:GetHighlightTexture():SetAlpha(dead and 0 or HOVER)
	button:GetPushedTexture():SetAlpha(dead and 0 or HELD)
end

local function refreshSpell(item)
	prepareSpell(item)
	if not ready then
		return
	end
	local button, info = item.Button, item.spellBookItemInfo
	button.IconHighlight:SetTexture(nil)
	-- What is always active stays round, as the game shows it.
	local round = info ~= nil and info.isPassive
	if masks[item] then
		masks[item]:SetShown(not round)
		button.IconMask:SetShown(round)
	end
end

-- Before the first spell is made: each takes over the functions of these tables then.
-- The rows of outfits have their own copy of them.
local ours = {}

local function followSpells()
	for _, name in ipairs({ "SpellBookItemMixin", "SpellBookOutfitItemMixin" }) do
		local mixin = _G[name]
		if mixin then
			hooksecurefunc(mixin, "ApplyBorderArt", prepareSpell)
			hooksecurefunc(mixin, "UpdateVisuals", refreshSpell)
			ours[mixin.UpdateVisuals] = true
		end
	end
end

-- One that was made before that, as after a reload with the window open, has the functions
-- without our part.
local function adoptSpell(item)
	if not followed[item] and not ours[item.UpdateVisuals] then
		hooksecurefunc(item, "ApplyBorderArt", prepareSpell)
		hooksecurefunc(item, "UpdateVisuals", refreshSpell)
	end
	refreshSpell(item)
end

local headings = {}

-- Headings lie among the spells, in a list the game fills again for each page.
local function dressPage(pages)
	for _, frame in ipairs(pages.frames) do
		if frame.Border and frame.Text and not headings[frame] then
			headings[frame] = true
			frame.Backplate:SetAlpha(0)
			Spells.Line(frame.Border)
			Look.Words(frame.Text, "onNight", false, HEADING)
		elseif frame.Button and frame.UpdateVisuals and masks[frame] == nil then
			adoptSpell(frame)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Searching
-- ---------------------------------------------------------------------------

local function dressResult(row)
	Look.Hide(row, row.Icon)
	Look.Relight(row.HighlightTexture, 4, row)
	Look.Picture(row.Icon, row)
	Look.Words(row.Name, "onNight", false, SUB)
end

local suggested = {}

local function dressSuggested(box)
	for button in box.suggestedResultButtonsPool:EnumerateActive() do
		if not suggested[button] then
			suggested[button] = true
			Look.Hide(button, button.Icon)
			Look.Relight(button.HighlightTexture, 4, button)
			Look.Words(button.Text, "onNight", false, SUB)
		end
	end
end

-- The list below the box to search in: a menu of ours.
local function dressSearch(page)
	Look.Search(page.SearchBox, 30, SUB)
	local box = page.SearchPreviewContainer
	Look.Hide(box)
	Look.Shape(box, "nightLine", 4)
	Look.List(box.ScrollBox, dressResult)
	Look.Words(box.OverflowCount.Text, "onNightVariant", false, SUB)
	hooksecurefunc(box, "UpdateResultsDisplay", dressSuggested)
end

-- ---------------------------------------------------------------------------
-- The spellbook
-- ---------------------------------------------------------------------------

-- The protected button of the combat assistant, in the head of the window. Only its pictures.
local function dressAssistant(frame)
	Look.Hide(frame)
	Look.Words(frame.Label, "onNightVariant", false, SUB)
	local button = frame.Button
	button.Border:SetAlpha(0)
	Look.Picture(button.Icon, button)
end

local function dressBook(window)
	local C, page = T.Character, window.SpellBookFrame
	Look.Hide(page)
	-- The page lies a little lower than the window, and the panel keeps the window's edges.
	local panel = C.Panel(page, 0, 0, 0, 0)
	panel:SetPoint("TOPLEFT", window, "TOPLEFT", C.EDGE, -TOP)
	panel:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -C.EDGE, C.EDGE)

	-- In line with the title.
	page.CategoryTabSystem:ClearAllPoints()
	page.CategoryTabSystem:SetPoint("TOPLEFT", C.WORDS, -26)
	followTabs(page.CategoryTabSystem)
	local paging = page.PagedSpellsFrame.PagingControls
	Look.IconButton(paging.PrevPageButton, "chevron_left", SIGN)
	Look.IconButton(paging.NextPageButton, "chevron_right", SIGN)
	Look.Words(paging.PageText, "onNightVariant", false, SUB)
	ready = true
	hooksecurefunc(page.PagedSpellsFrame, "DisplayViewsForCurrentPage", dressPage)
	if page.PagedSpellsFrame.frames then
		dressPage(page.PagedSpellsFrame)
	end

	page.SettingsDropdown:SetSize(SMALL, SMALL)
	Look.IconButton(page.SettingsDropdown, "settings", SIGN)
	T.SafeCall(Spells.Help, page.HelpPlateButton, "RIGHT", window.MaximizeMinimizeButton, "LEFT", -4, 0)
	T.SafeCall(dressSearch, page)
	T.SafeCall(dressAssistant, page.AssistedCombatRotationSpellFrame)
end

-- ---------------------------------------------------------------------------
-- The talents
-- ---------------------------------------------------------------------------

local LIVING = { "Clouds1", "Clouds2", "AirParticlesClose", "AirParticlesFar", "ActivationExpandFx", "ActivationTitansFX" }

-- The game sets these each time, and its animations set how strong they are, so the picture goes.
local function clearScene(page)
	for _, picture in ipairs(page.specBackgrounds) do
		picture:SetTexture(nil)
	end
	if page.BackgroundFlash then
		page.BackgroundFlash:SetTexture(nil)
	end
end

local function clearFlashes(page)
	for _, picture in ipairs(page.classActivationTextures) do
		picture:SetTexture(nil)
	end
end

local trees = {}

local function paintPill(back)
	back:SetVertexColor(Theme.Color("nightContainer"))
end

local function dressTree(header)
	trees[header] = true
	header.MainRing:SetAlpha(0)
	header.Divider:SetAlpha(0)
	-- The game's round mask cuts the corners of the square picture. It has no name.
	for i = header.Icon:GetNumMaskTextures(), 1, -1 do
		header.Icon:RemoveMaskTexture(header.Icon:GetMaskTexture(i))
	end
	Look.Picture(header.Icon, header)
	-- How many points are in the tree: a small pill on the edge of its picture.
	local back = header.TextBackground
	Media.Round(back, 8)
	back:SetTexCoord(0, 1, 0, 1)
	Look.Place(back, 28, 16, header.Icon, 14, -14)
	Theme.Bind(back, paintPill)
	Look.Words(header.Name, "onNight", true, 16)
	Look.Face(header.Text, true, SUB)
end

local function dressTrees(page)
	for _, header in ipairs(page.treeHeaders) do
		if not trees[header] then
			dressTree(header)
		end
	end
end

local function dressCommands(page)
	-- As much room above it as below. The game's button to copy talents has the same place.
	page.ApplyButton:ClearAllPoints()
	page.ApplyButton:SetPoint("BOTTOM", 0, 3)
	Look.Apply(page.ApplyButton)
	Look.Button(page.InspectCopyButton, "nightLine", "onNight", SUB)
	local spec = page.ActiveSpec
	Look.Button(spec.ActivateButton, "nightPrimary", "night", SUB)
	Look.HideInside(spec.ActivateButton)
	Look.Face(spec.ActiveLabel, true, 16)
	Look.IconButton(page.ResetButton, "restart_alt", SIGN)
	Look.IconButton(page.UndoButton, "undo", SIGN)
	Look.IconButton(page.SearchOptionsDropdown, "tune", SIGN)
end

local function dressTalents(window)
	local C, page = T.Character, window.TalentsFrame
	for _, key in ipairs({ "Background", "ClassBackground", "BackgroundBorder", "DividerHorizontalLeft", "DividerHorizontalRight" }) do
		page[key]:SetAlpha(0)
	end
	for _, key in ipairs(LIVING) do
		page[key]:SetTexture(nil)
	end
	clearScene(page)
	clearFlashes(page)
	hooksecurefunc(page, "UpdateSpecBackground", clearScene)
	hooksecurefunc(page, "UpdateClassVisuals", clearFlashes)
	Spells.Line(page.DividerVerticalLeft, true)
	Spells.Line(page.DividerVerticalRight, true)

	-- As high as the game's frame around the trees, as wide as the panel of the spellbook.
	local panel = C.Panel(page, 0, 0, 0, 0)
	panel:ClearAllPoints()
	panel:SetPoint("TOP", page.BackgroundBorder, "TOP")
	panel:SetPoint("BOTTOM", page.BackgroundBorder, "BOTTOM")
	panel:SetPoint("LEFT", window, "LEFT", C.EDGE, 0)
	panel:SetPoint("RIGHT", window, "RIGHT", -C.EDGE, 0)

	-- The game lets its tabs reach into the frame below; a pill stands clear of the panel. In
	-- line with the title, and with the middle of the box to search in.
	page.TabSystem:ClearAllPoints()
	page.TabSystem:SetPoint("BOTTOMLEFT", panel, "TOPLEFT", C.WORDS - C.EDGE, 3)
	followTabs(page.TabSystem)
	hooksecurefunc(page, "RefreshTreeHeaders", dressTrees)
	if page.treeHeaders then
		dressTrees(page)
	end
	-- The number keeps the game's color: it says whether there is a point to spend.
	local points = page.ClassCurrencyDisplay
	points.Border:SetAlpha(0)
	Look.Words(points.UnspentLabel, "onNightVariant", false, NAME)
	Look.Face(points.CurrentAmountContainer.CurrencyAmount, true, HEADING)
	T.SafeCall(dressCommands, page)
	T.SafeCall(dressSearch, page)
end

-- ---------------------------------------------------------------------------
-- Starting
-- ---------------------------------------------------------------------------

-- The class on the page of the talents. The icon has room around it, or the game's round mask would
-- cut its tips: what lies beyond the picture is clear. The spellbook sets a picture of its own.
local CLASS = 28
local function swapPortrait(window)
	local info = C_CreatureInfo.GetClassInfo(window:GetClassID())
	if not info then
		return
	end
	local portrait = window.PortraitContainer.portrait
	T.Roles.Class(portrait, info.classFile)
	local beyond = (portrait:GetWidth() / CLASS - 1) / 2
	portrait:SetTexCoord(-beyond, 1 + beyond, -beyond, 1 + beyond)
end

local function dressFrame(window)
	Spells.Frame(window, 110)
	local tab = window:GetTab()
	if tab and tab ~= window.spellBookTabID then
		swapPortrait(window)
	end
	hooksecurefunc(window, "SetTalentPortrait", swapPortrait)
	local size = window.MaximizeMinimizeButton
	Look.IconButton(size.MaximizeButton, "chevron_right", SIGN, SMALL / 2)
	Look.IconButton(size.MinimizeButton, "chevron_left", SIGN, SMALL / 2)
end

local function dress()
	local window = _G.PlayerSpellsFrame
	if not (window and T.Character) then
		return
	end
	-- Each part on its own: one that the game changes leaves the others alone.
	T.SafeCall(dressFrame, window)
	T.SafeCall(dressBook, window)
	T.SafeCall(dressTalents, window)
end

HUD.Part(function()
	if not T.Settings.Get("spells.on") then
		return
	end
	EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", function()
		followSpells()
		-- Opened for the first time in combat, the window keeps the game's look until it ends.
		HUD.WhenSafe(dress)
	end)
end)
