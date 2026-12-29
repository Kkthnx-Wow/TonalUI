--[[-----------------------------------------------------------------------------
	A sign on a spell of which the player knows a higher rank. Whoever has that one on their
	bars too keeps the lower one on purpose, to save mana, so it gets no sign.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, Bars, Controls, Size, Theme, dp = T.L, T.Bars, T.Controls, T.Size, T.Theme, T.dp
local ipairs, pairs, wipe, issecretvalue, hooksecurefunc = ipairs, pairs, wipe, issecretvalue, hooksecurefunc

local Kit = Bars.Kit
local GetActionInfo = Kit.api.GetActionInfo

-- In dp. Material's badge with something in it is 16 high (BadgeTokens.kt), and lies over the upper right corner of
-- what it is on. Here the key stands there, and the count below it, so the sign takes the lower left one.
-- OUT: how far it reaches past the corner, half the gap to the next button.
local BADGE, SIGN, OUT = 16, 12, 2

local events = CreateFrame("Frame")
-- The IDs of spells with a higher rank that is known. stale: the spellbook has changed since they were read.
local low, stale = {}, true
-- Button -> its sign, made when it is first needed.
local signs = {}
local asked = false

local function read()
	stale = false
	wipe(low)
	local bank = Enum.SpellBookSpellBank.Player
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
		for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
			if C_SpellBook.IsSpellBookItemLowRank(slot, bank) then
				local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
				if item and item.itemType == Enum.SpellBookItemType.Spell then
					low[item.actionID] = true
					if item.spellID then
						low[item.spellID] = true
					end
				end
			end
		end
	end
end

local function place(sign)
	local size = T.dpEven(BADGE)
	sign:SetSize(size, size)
	sign:SetPoint("BOTTOMLEFT", sign:GetParent(), "BOTTOMLEFT", -dp(OUT), -dp(OUT))
	sign.disc:Across(size)
end

local function create(button)
	local sign = CreateFrame("Frame", nil, button)
	sign:SetFrameLevel(button.TextOverlay:GetFrameLevel() + 1)
	sign.disc = Controls.Circle(sign, "primary")
	sign.disc:SetPoint("CENTER")
	Controls.Glyph(sign, "arrow_upward", SIGN, "onPrimary"):SetPoint("CENTER")
	Size.Bind(sign, place)
	return sign
end

local function show(button, on)
	if on and not signs[button] then
		signs[button] = create(button)
	end
	if signs[button] then
		signs[button]:SetShown(on)
	end
end

-- The spell in a slot, and whether it lies there itself. A macro that names a rank does so on purpose.
local function spellIn(slot)
	local kind, id, subkind = GetActionInfo(slot)
	if issecretvalue(kind) or issecretvalue(id) or issecretvalue(subkind) then
		return nil
	elseif kind == "spell" or kind == "macro" and subkind == "spell" then
		return id, kind == "spell"
	end
end

local function spellOn(button)
	local slot = Kit:GetSlot(button)
	if slot and button:IsShown() then
		return spellIn(slot)
	end
end

-- The slots of bar 1 on its second page, and in stances and forms (NUM_ACTIONBAR_BUTTONS times the page).
local PAGES = { { 1, 24 }, { 73, 120 } }
-- The names of the spells that the player has in their highest rank on a bar.
local highest = {}

local function note(id)
	if id and not low[id] then
		highest[C_Spell.GetSpellName(id) or id] = true
	end
end

local function look()
	asked = false
	local on = T.Settings.Get("bars.ranks")
	if on and stale then
		read()
	end
	wipe(highest)
	for _, bar in pairs(on and Bars.List or {}) do
		for _, button in ipairs(bar.buttons) do
			note((spellOn(button)))
		end
	end
	for _, page in ipairs(on and PAGES or {}) do
		for slot = page[1], page[2] do
			note((spellIn(slot)))
		end
	end
	for _, bar in pairs(Bars.List) do
		for _, button in ipairs(bar.buttons) do
			local id, itself = nil, false
			if on then
				id, itself = spellOn(button)
			end
			show(button, itself and low[id] and not highest[C_Spell.GetSpellName(id)] or false)
		end
	end
end

local function ask()
	if not asked then
		asked = true
		C_Timer.After(0, look)
	end
end

function Bars.WatchRanks()
	events:RegisterEvent("SPELLS_CHANGED")
	events:SetScript("OnEvent", function()
		stale = true
		ask()
	end)
	Kit.RegisterCallback(events, "ButtonUpdated", ask)
	T.Listen("HudChanged", ask)
	-- The library writes the tooltip again and again while the pointer rests.
	hooksecurefunc(GameTooltip, "SetAction", function(tip)
		local sign = signs[tip:GetOwner()]
		if sign and sign:IsShown() then
			tip:AddLine(L["You know a higher rank. It is in your spellbook"], Theme.Color("tertiary"))
		end
	end)
	ask()
end
