--[[-----------------------------------------------------------------------------
	The filters above the combat log, as chips. The game loads its combat log later than us, and
	fills the row anew for each change. Clicks and filters stay the game's.
-----------------------------------------------------------------------------]]

local _, T = ...

local Chat, Look = T.Chat, nil
local hooksecurefunc = hooksecurefunc

-- In the game's units: the size of the words, what they keep from the sides of a chip, and how
-- high a chip is.
local WORDS, SIDE, HIGH = 12, 8, 20

local chips = {}

-- The game has just measured the button and said whether its filter is the one in use.
local function refreshChip(button, open, first)
	local chip = chips[button]
	chip:SetShown(open)
	button:SetNormalFontObject(Look.Font(open and "onNight" or "onNightVariant", WORDS))
	button:SetWidth(button:GetTextWidth() + 2 * SIDE)
	if first then
		button:SetPoint("LEFT", button:GetParent(), "LEFT", 0, 0)
	end
end

local function dressChip(button, first)
	chips[button] = Look.Shape(button, "nightContainer", HIGH / 2)
	Look.Light(button, HIGH / 2)
	button:SetHighlightFontObject(Look.Font("onNight", WORDS))
	hooksecurefunc(button, "LockHighlight", function(self)
		refreshChip(self, true, first)
	end)
	hooksecurefunc(button, "UnlockHighlight", function(self)
		refreshChip(self, false, first)
	end)
end

-- The game makes its buttons when it needs them, through names that only it knows.
local function find()
	local i = 1
	local button = _G.CombatLogQuickButtonFrameButton1
	while button do
		if not chips[button] then
			local filters = _G.Blizzard_CombatLog_Filters
			dressChip(button, i == 1)
			refreshChip(button, filters and filters.currentFilter == button:GetID() or false, i == 1)
		end
		i = i + 1
		button = _G["CombatLogQuickButtonFrameButton" .. i]
	end
end

local row

-- Also called each time the game went over its windows, until there is a combat log.
function Chat.DressFilters()
	row = row or _G.CombatLogQuickButtonFrame_Custom
	if not row or chips[row] then
		return
	end
	Look = T.Look
	chips[row] = true
	_G.CombatLogQuickButtonFrame_CustomTexture:SetTexture(nil)
	row:SetIgnoreParentAlpha(true)
	local more = _G.CombatLogQuickButtonFrame_CustomAdditionalFilterButton
	Look.IconButton(more, "keyboard_arrow_down", 16, 10)
	local bar = _G.CombatLogQuickButtonFrame_CustomProgressBar
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
	T.Theme.Bind(bar, function(self)
		self:SetStatusBarColor(T.Theme.Color("nightPrimary"))
	end)
	row:HookScript("OnShow", find)
	-- Other filters can show in a group than alone.
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("GROUP_ROSTER_UPDATE")
	watcher:SetScript("OnEvent", function()
		C_Timer.After(0, find)
	end)
	find()
end

function Chat.FadeFilters(strength)
	if row then
		row:SetAlpha(strength)
	end
end
