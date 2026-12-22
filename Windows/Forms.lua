--[[-----------------------------------------------------------------------------
	The game's small windows with something to fill in: reporting a player, and saving, changing
	and importing a talent loadout.
	They only change their look. What a report says and how it is sent stays the game's.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Look, Theme = T.HUD, T.Look, T.Theme
local ipairs, hooksecurefunc = ipairs, hooksecurefunc

-- FIELD: a line to write in, 28 high with the 4 that Look.Field adds above and below.
local FIELD, SIDE, LINE = 20, 4, 8

-- The part to write in of a field with several lines. Friends dresses what lies around it.
local function dressPaper(paper)
	local box = paper.EditBox
	T.Social.Face(box)
	box:SetTextColor(Theme.Color("onNight"))
	T.Social.Words(box.Instructions, "onNightVariant")
end

-- ---------------------------------------------------------------------------
-- Reporting a player
-- ---------------------------------------------------------------------------

local rows = {}

-- A reason is a line that stays filled while it is chosen. The game colors its words.
local function dressReason(row)
	rows[row] = true
	Look.Reuse(row:GetNormalTexture(), "nightRaised", 8, row)
	Look.Relight(row:GetHighlightTexture(), 8, row)
	Look.Reuse(row:GetCheckedTexture(), "nightContainer", 8, row)
	T.Social.Face(row.Text)
end

-- The game makes the lines when a reason is chosen, and uses them again.
local function dressReasons(window)
	for row in window.MinorCategoryButtonPool:EnumerateActive() do
		if not rows[row] then
			dressReason(row)
		end
	end
end

local function dressReport()
	local window = _G.ReportFrame
	T.Social.Dialog(window, window.Border)
	T.Social.Words(window.TitleText, "onNight", true, 16)
	T.Social.Button(window.ReportButton, true)
	dressPaper(window.Comment)
	hooksecurefunc(window, "MajorTypeSelected", dressReasons)
end

-- ---------------------------------------------------------------------------
-- Talent loadouts
-- ---------------------------------------------------------------------------

-- The game stretches the field over the end of its label, and only draws a line in the middle.
local function dressName(control)
	local box = control.EditBox
	local below = -Look.SizeOf(control.Label) - LINE
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", SIDE, below)
	box:SetPoint("TOPRIGHT", -SIDE, below)
	box:SetHeight(FIELD)
end

local function dressLoadouts()
	for _, name in ipairs({ "Create", "Edit", "Import" }) do
		local window = _G["ClassTalentLoadout" .. name .. "Dialog"]
		dressName(window.NameControl)
		T.Social.Dialog(window, window.Border)
		T.Social.Words(window.Title, "onNight", true, 14)
	end
	local shared = _G.ClassTalentLoadoutEditDialog.UsesSharedActionBars
	T.Social.Check(shared.CheckButton)
	T.Social.Words(shared.Label, "onNight")
	dressPaper(_G.ClassTalentLoadoutImportDialog.ImportControl.InputContainer)
end

HUD.Part(function()
	if T.Settings.Get("dialogs.on") and T.Character then
		T.SafeCall(dressReport)
		EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", function()
			T.SafeCall(dressLoadouts)
		end)
	end
end)
