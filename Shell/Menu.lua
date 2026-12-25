--[[-----------------------------------------------------------------------------
	The game's menu as round buttons in quick settings. What is drawn moves with the panel.
	Clicks land on invisible protected buttons that press the game's own, which are hidden,
	so the windows open in combat too.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Shell, Controls, Size, dp = T.L, T.HUD, T.Shell, T.Controls, T.Size, T.dp
local ipairs, type, ceil, floor, sort = ipairs, type, math.ceil, math.floor, table.sort
local HelpTip, hooksecurefunc, InCombatLockdown = HelpTip, hooksecurefunc, InCombatLockdown

-- In dp. COLUMNS next to each other.
-- DOT is Material's small badge.
local COLUMNS, ROUND, HIGH, DOT = 4, 44, 72, 6

local Menu = {}
Shell.Menu = Menu

-- The icons of the game's buttons, and names short enough to stand below them.
local LOOKS = {
	CharacterMicroButton = { "person", L["Character"] },
	ProfessionMicroButton = { "handyman", L["Professions"] },
	SpellbookMicroButton = { "menu_book", L["Spells"] },
	PlayerSpellsMicroButton = { "menu_book", L["Spells"] },
	TalentMicroButton = { "star", L["Talents"] },
	AchievementMicroButton = { "star", L["Achievements"] },
	LegacyMicroButton = { "history_edu", L["Legacy"] },
	QuestLogMicroButton = { "assignment", L["Quests"] },
	HousingMicroButton = { "home", L["Housing"] },
	GuildMicroButton = { "groups", L["Guild"] },
	LFDMicroButton = { "search", L["Groups"] },
	CollectionsMicroButton = { "collections_bookmark", L["Collections"] },
	EJMicroButton = { "auto_stories", L["Journal"] },
	HelpMicroButton = { "help", L["Help"] },
	StoreMicroButton = { "shopping_cart", L["Shop"] },
	MainMenuMicroButton = { "menu", L["Game menu"] },
}

local panel, cells = nil, {}

local function byIndex(a, b)
	return a.layoutIndex < b.layoutIndex
end

-- The buttons that this character and this version of the game have, in the game's order.
local function collect()
	local found = {}
	for _, button in ipairs({ _G.MicroMenu:GetChildren() }) do
		if button.layoutIndex and LOOKS[button:GetName()] then
			found[#found + 1] = button
		end
	end
	sort(found, byIndex)
	return found
end

-- The game hides some of its buttons, such as Help where there is a shop.
local function hasChanged()
	for _, cell in ipairs(cells) do
		if cell.game:IsShown() ~= cell:IsShown() then
			return true
		end
	end
	return false
end

-- Locked buttons are dimmed, and those the game points out get a dot.
function Menu.Refresh()
	for _, cell in ipairs(cells) do
		local game = cell.game
		cell:SetAlpha(game:IsEnabled() and 1 or Controls.DisabledContent)
		local hint = game.NotificationOverlay and game.NotificationOverlay:IsShown() or game.FlashBorder and game.FlashBorder:IsShown()
		cell.dot:SetShown(game:IsEnabled() and hint or false)
	end
end

local function resize(cell)
	cell.round:SetSize(T.dpEven(ROUND), T.dpEven(ROUND))
	cell.dot:SetSize(T.dpEven(DOT), T.dpEven(DOT))
	cell.dot:SetPoint("TOPRIGHT", cell.round, "TOPRIGHT", -dp(2), -dp(2))
	cell.label:SetPoint("TOP", cell.round, "BOTTOM", 0, -dp(4))
end

-- The game's text has the key in it, and why a button is locked.
local function tell(game)
	return function(tip)
		tip:AddLine(game.tooltipText or LOOKS[game:GetName()][2], 1, 1, 1)
		if not game:IsEnabled() then
			if game.disabledTooltip then
				local words = game.disabledTooltip
				tip:AddLine(type(words) == "function" and words(game) or words, 1, 0.3, 0.3, true)
			elseif game.minLevel then
				tip:AddLine(L["From level %s"]:format(game.minLevel), 1, 0.3, 0.3)
			end
		end
	end
end

local function newCell(content, game)
	local look = LOOKS[game:GetName()]
	local cell = CreateFrame("Frame", nil, content)
	cell.game = game
	cell.round = CreateFrame("Frame", nil, cell)
	cell.round:SetPoint("TOP")
	Controls.Shape(cell.round, "surfaceContainerHighest", ROUND / 2)
	local light = Controls.Shape(cell.round, "onSurface", ROUND / 2, "BACKGROUND", 1)
	light:SetAlpha(0)
	Controls.Glyph(cell.round, look[1], 24, "onSurface", true):SetPoint("CENTER")
	-- A shape of its own size: the large circle picture turns jagged this small.
	cell.dot = CreateFrame("Frame", nil, cell.round)
	cell.dot:SetFrameLevel(cell.round:GetFrameLevel() + 3)
	Controls.Shape(cell.dot, "danger", DOT / 2)
	cell.label = Controls.Label(cell, "labelSmall", "onSurface", look[2])
	cell.label:SetJustifyH("CENTER")
	cell.label:SetWordWrap(false)
	Size.Bind(cell, resize)

	cells[#cells + 1] = cell
	if game == _G.MainMenuMicroButton then
		-- This one only answers while the pointer is on it. So it lies here itself, invisible.
		game:SetParent(panel)
		game:SetFrameLevel(panel:GetFrameLevel() + 60)
		game:SetAlpha(0)
		game:HookScript("OnEnter", function()
			light:SetAlpha(0.08)
		end)
		game:HookScript("OnLeave", function()
			light:SetAlpha(0)
		end)
		game:HookScript("OnClick", function()
			light:SetAlpha(0)
			if not InCombatLockdown() then
				panel:Hide()
			end
		end)
		cell.button = game
		return
	end

	local button = Shell.Presser(panel, nil, game, game)
	button:SetFrameLevel(panel:GetFrameLevel() + 60)
	local fill = tell(game)
	button:SetScript("OnEnter", function(self)
		light:SetAlpha(0.08)
		Shell.ShowTip(self, fill)
	end)
	button:SetScript("OnLeave", function(self)
		light:SetAlpha(0)
		Shell.HideTip(self)
	end)
	button:SetScript("OnHide", function(self)
		light:SetAlpha(0)
		Shell.HideTip(self)
	end)
	-- The panel closes behind a window that opens.
	SecureHandlerWrapScript(button, "OnClick", panel, "return nil, true", "owner:Hide()")
	cell.button = button
end

-- The game points at its buttons with a yellow note, also while they are hidden. The note is
-- made invisible and not closed, because closing it from here would taint the menu.
local function restore(tip)
	tip:SetAlpha(1)
	tip:SetScale(1)
end

local hooked = {}
local function hideNotes()
	for tip in HelpTip.framePool:EnumerateActive() do
		if tip:MatchesSystem("MicroButtons") then
			if not hooked[tip] then
				hooked[tip] = true
				tip:HookScript("OnHide", restore)
			end
			tip:SetAlpha(0)
			tip:SetScale(0.001)
		end
	end
end

-- Two things hang on the game's menu and would go away with it: the button of an answered
-- ticket and the frame rate. Both go below the left end of the status bar, and with a controller
-- beside the game's box with hints.
local function fromLeft()
	return 8 + T.Pad.HintsReach()
end

local function keepTicket()
	local ticket = _G.HelpOpenWebTicketButton
	if ticket then
		ticket:ClearAllPoints()
		ticket:SetPoint("TOPLEFT", Shell.Bar, "BOTTOMLEFT", fromLeft(), -32)
	end
end

local function keepFrameRate(frame)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", Shell.Bar, "BOTTOMLEFT", fromLeft(), -8)
end

local function keepOthers()
	if _G.HelpOpenWebTicketButton then
		_G.HelpOpenWebTicketButton:SetParent(UIParent)
		hooksecurefunc(_G.MicroMenu, "UpdateHelpTicketButtonAnchor", keepTicket)
		keepTicket()
	end
	if _G.FramerateFrame then
		hooksecurefunc(_G.FramerateFrame, "UpdatePosition", keepFrameRate)
		keepFrameRate(_G.FramerateFrame)
	end
	-- The box comes once the game has loaded its settings.
	if T.Pad.On() then
		EventUtil.ContinueOnVariablesLoaded(function()
			keepTicket()
			if _G.FramerateFrame then
				keepFrameRate(_G.FramerateFrame)
			end
		end)
	end
end

-- Into content, whose place in the panel stays the same for the buttons. rearrange places the
-- whole panel anew.
function Menu.Build(owner, content, rearrange)
	panel = owner
	for _, game in ipairs(collect()) do
		newCell(content, game)
	end
	-- The container lays itself out around its children, also while nobody sees it.
	Shell.PutAway(_G.MicroMenuContainer)
	keepOthers()
	hooksecurefunc(HelpTip, "Show", hideNotes)
	hideNotes()
	hooksecurefunc("UpdateMicroButtons", function()
		if hasChanged() then
			HUD.WhenSafe(rearrange)
		end
		if panel:IsVisible() then
			Menu.Refresh()
		end
	end)
end

-- Places everything below y pixels in a room of some pixels from x. Returns the height.
-- Not in combat.
function Menu.Arrange(content, x, y, width)
	local wide = floor(width / COLUMNS)
	local count = 0
	for _, cell in ipairs(cells) do
		local used = cell.game:IsShown()
		cell:SetShown(used)
		if cell.button ~= cell.game then
			cell.button:SetShown(used)
		end
		if used then
			local left = x + count % COLUMNS * wide
			local top = y + floor(count / COLUMNS) * dp(HIGH)
			count = count + 1
			cell:SetSize(wide, dp(HIGH))
			cell:SetPoint("TOPLEFT", content, "TOPLEFT", left, -top)
			cell.label:SetWidth(wide - dp(2))
			-- The game's own button has another size and may have another scale.
			cell.button:ClearAllPoints()
			cell.button:SetPoint("TOPLEFT", panel, "TOPLEFT", left, -top)
			cell.button:SetPoint("BOTTOMRIGHT", panel, "TOPLEFT", left + wide, -top - dp(HIGH))
		end
	end
	return ceil(count / COLUMNS) * dp(HIGH)
end
