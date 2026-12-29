--[[-----------------------------------------------------------------------------
	A member of the group who lacks a buff the player can cast. Only outside of
	fights: there the game hides auras, and a buff nobody can read is not missing.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Values, Media, Size, dp = T.HUD, T.Values, T.Media, T.Size, T.dp
local After, InCombatLockdown, IsInGroup, UnitIsVisible = C_Timer.After, InCombatLockdown, IsInGroup, UnitIsVisible
local ipairs, issecretvalue, select, wipe = ipairs, issecretvalue, select, wipe

-- By class: the first rank of a buff and of the one for the whole group. Only their names are used, so every rank
-- counts. The IDs are proven in tests/test_signs.lua. mana: of no use to those without.
local BUFFS = {
	PRIEST = { { 1243, 21562 }, { 14752, 27681, mana = true } },
	DRUID = { { 1126, 21849 } },
	MAGE = { { 1459, 23028, mana = true } },
}
-- What a campfire gives. Its list of benefits can hold one that excludes a buff of ours (first aid kit, incense
-- candle, enchanted lute, banner), and the aura does not say which. So who has it lacks nothing.
local CAMP = 1229741
local NO_MANA = { WARRIOR = true, ROGUE = true }
-- As large as the icon of a debuff on a raid card and in its place (raid in Auras.lua). gap: to the health number
-- of a party card. In dp.
local SIZE, EDGE, TOP, GAP = 18, 4, 3, 6
-- Half see-through, so nobody takes it for a buff that is there.
local FAINT = 0.5
-- One cast on the whole raid changes forty people at once.
local WAIT = 0.5

local cards, events = {}, CreateFrame("Frame")
local campName
-- What the player can cast: { id, group, name, groupName, icon, mana }.
local castable = {}
-- on: somebody could lack something now. stale: who has to be looked at, everybody with all.
local on, asked, all, stale = false, false, false, {}

-- The units of our cards. Others have auras too, and there can be many of them.
local GROUP = { player = true }
for i = 1, 4 do
	GROUP["party" .. i] = true
end
for i = 1, 40 do
	GROUP["raid" .. i] = true
end

local function myBuffs()
	return BUFFS[select(2, UnitClass("player"))]
end

-- Training finds a spell by the name too, whatever ID its rank has.
local function knows(id, name)
	return C_SpellBook.IsSpellKnown(id) or C_SpellBook.FindSpellBookSlotForSpell(name) ~= nil
end

local function learn()
	wipe(castable)
	campName = C_Spell.GetSpellName(CAMP)
	for _, buff in ipairs(myBuffs()) do
		local name, groupName = C_Spell.GetSpellName(buff[1]), C_Spell.GetSpellName(buff[2])
		if name and groupName and knows(buff[1], name) then
			castable[#castable + 1] = { id = buff[1], group = buff[2], name = name, groupName = groupName, icon = C_Spell.GetSpellTexture(buff[1]), mana = buff.mana }
		end
	end
end

local function isSecret(id)
	local secret = C_Secrets.ShouldSpellAuraBeSecret(id)
	return issecretvalue(secret) or secret
end

-- The game says nothing about a hidden aura, just as if it were not there. So this has to be asked first.
local function readable()
	if not HUD.AreAurasReadable() then
		return false
	end
	for _, buff in ipairs(castable) do
		buff.hidden = isSecret(buff.id) or isSecret(buff.group) or isSecret(CAMP)
	end
	return true
end

-- For Shell/Reminders.lua.
HUD.IsAuraSecret, HUD.CAMP = isSecret, CAMP

function HUD.AreAurasReadable()
	local secret = C_Secrets.ShouldAurasBeSecret()
	return not (issecretvalue(secret) or secret)
end

local function has(unit, name)
	local aura = C_UnitAuras.GetAuraDataBySpellName(unit, name, "HELPFUL")
	return issecretvalue(aura) or aura ~= nil
end

local function useful(buff, unit)
	if not buff.mana then
		return true
	end
	local class = Values.Class(unit)
	return class ~= nil and not NO_MANA[class]
end

-- The icon of the first buff the unit lacks, or nil.
local function lacking(unit)
	local seen = UnitIsVisible(unit)
	if issecretvalue(seen) or not seen or Values.State(unit) then
		return nil
	end
	for _, buff in ipairs(castable) do
		if not buff.hidden and useful(buff, unit) and not has(unit, buff.name) and not has(unit, buff.groupName) then
			-- Asked last: nearly everybody has either the buff or no camp.
			return not (campName and has(unit, campName)) and buff.icon or nil
		end
	end
end

-- icon: what is missing, or nil.
local function show(card, icon)
	if icon then
		card.missing.icon:SetTexture(icon)
	end
	card.missing:SetShown(icon ~= nil)
	HUD.EndName(card)
end

local function hideAll()
	for _, card in ipairs(cards) do
		show(card, nil)
	end
end

local function look()
	asked = false
	if on and readable() then
		for _, card in ipairs(cards) do
			if card:IsVisible() and (all or stale[card.unit]) then
				show(card, lacking(card.unit))
			end
		end
	elseif on then
		hideAll()
	end
	all = false
	wipe(stale)
end

local function ask(unit)
	if not on then
		return
	elseif unit then
		stale[unit] = true
	else
		all = true
	end
	if not asked then
		asked = true
		After(WAIT, look)
	end
end

-- For a card that stands for someone else, or for a first look.
HUD.AskMissing = ask

-- Asks again when the member of a card came into sight or left it. The game has no event for that. The one for range
-- hides its unit, so the card that hears it says whom it means (updateFade in Card.lua).
function HUD.WatchSight(card)
	local seen = UnitIsVisible(card.unit)
	if issecretvalue(seen) then
		seen = nil
	end
	if seen ~= card.seen then
		card.seen = seen
		ask(card.unit)
	end
end

-- What tells that a member gained or lost a buff, or can be buffed again.
local ABOUT = { "UNIT_AURA", "UNIT_FLAGS", "UNIT_CONNECTION" }

-- In a fight, alone, or with nothing to cast, nobody listens to auras.
local function fit(fighting)
	local wanted = castable[1] ~= nil and not fighting and IsInGroup() and T.Settings.Get("group.missing")
	if wanted ~= on then
		on = wanted
		for _, event in ipairs(ABOUT) do
			if on then
				events:RegisterEvent(event)
			else
				events:UnregisterEvent(event)
			end
		end
	end
	if on then
		ask()
	else
		hideAll()
	end
end

events:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_REGEN_DISABLED" then
		fit(true)
	elseif event == "SPELLS_CHANGED" then
		learn()
		fit(InCombatLockdown())
	elseif event == "PLAYER_REGEN_ENABLED" or event == "GROUP_ROSTER_UPDATE" then
		fit(InCombatLockdown())
	elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
		-- It only ends after its event, and the look comes later.
		ask()
	elseif not issecretvalue(unit) and GROUP[unit] then
		ask(unit)
	end
end)

local function arrange(sign)
	local card = sign.card
	sign:SetSize(dp(SIZE), dp(SIZE))
	if card.compact then
		sign:SetPoint("TOPRIGHT", card, "TOPRIGHT", -dp(EDGE), -dp(TOP))
	else
		-- A party card shows a debuff only as a line.
		sign:SetPoint("RIGHT", card.healthText, "LEFT", -dp(GAP), 0)
	end
end

-- Adds the sign to a party or raid card: card.missing, for classes that have such buffs.
function HUD.Missing(card)
	if not myBuffs() then
		return
	end
	local sign = CreateFrame("Frame", nil, card)
	-- Below the icons the game draws, and below a notice.
	sign:SetFrameLevel(card:GetFrameLevel() + 2)
	sign.card, sign.room = card, EDGE + SIZE + 4
	-- The color of the card behind it. Radius 3 as that of the icon (raid in Auras.lua).
	T.Controls.Shape(sign, "surfaceContainer", 3)
	sign.icon = sign:CreateTexture(nil, "ARTWORK")
	sign.icon:SetAllPoints(sign)
	sign.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	sign.icon:SetAlpha(FAINT)
	Media.ClipIcon(sign.icon, sign)
	-- Half see-through, some icons are as light or as dark as the card. Above the icon, or that covers it.
	T.Controls.Outline(sign, "outline", 3, 1):SetDrawLayer("OVERLAY")
	sign:Hide()
	Size.Bind(sign, arrange)
	card.missing = sign
	cards[#cards + 1] = card
	if not cards[2] then
		learn()
		for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE", "ADDON_RESTRICTION_STATE_CHANGED" }) do
			events:RegisterEvent(event)
		end
		fit(InCombatLockdown())
	end
end

T.Listen("HudChanged", function()
	if cards[1] then
		fit(InCombatLockdown())
	end
end)
