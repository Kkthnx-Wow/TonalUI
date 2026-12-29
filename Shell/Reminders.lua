--[[-----------------------------------------------------------------------------
	A row of icons for what the player lacks: buffs of their own, a poison, imbue or stone on
	the weapon, the pet. A click casts or uses it. Only outside of fights: the buttons are
	protected, and in a fight the game hides auras. A hunter without a pet may want none, so
	that one has a button of its own, which the game shows once a fight begins.
-----------------------------------------------------------------------------]]

local _, T = ...

local L, HUD, Bars, Shell, Media, Size, Theme, dp = T.L, T.HUD, T.Bars, T.Shell, T.Media, T.Size, T.Theme, T.dp
local ipairs, max, select, wipe, issecretvalue = ipairs, math.max, select, wipe, issecretvalue
local After, GetTime, InCombatLockdown, IsInInstance, IsMounted = C_Timer.After, GetTime, InCombatLockdown, IsInInstance, IsMounted
local UnitExists, UnitIsDead, UnitIsDeadOrGhost, UnitOnTaxi = UnitExists, UnitIsDead, UnitIsDeadOrGhost, UnitOnTaxi

-- In dp, as on the bars. COUNT: the most that can be missing at once. ABOVE: how far over the castbar the middle of
-- the row stands, clear of the card of a flight and of combo points that stand on their own.
local SIZE, GAP, PAD, RADIUS, COUNT, ABOVE = 36, 4, 4, 12, 5, 118
-- In seconds. PET: after getting off a mount or through a portal the pet comes back a little later.
local WAIT, PET = 0.5, 3

-- ---------------------------------------------------------------------------
-- What there is. Every spell stands here with its first rank, and only its name is used, so every rank counts.
-- Names and IDs from thott.bot, build 1.60.1.71619.
-- ---------------------------------------------------------------------------

-- have: any of these is enough. cast: what is offered, the first one the player knows, or the last one they cast.
-- camp: a campfire can give a benefit that excludes it, see HUD/Missing.lua.
local BUFFS = {
	-- Frost Armor, Ice Armor, Mage Armor. Arcane Intellect, Arcane Brilliance.
	MAGE = { { have = { 168, 7302, 6117 }, cast = { 6117, 7302, 168 } }, { have = { 1459, 23028 }, cast = { 1459 }, camp = true } },
	-- Power Word: Fortitude, Divine Spirit and the prayers. Inner Fire.
	PRIEST = {
		{ have = { 1243, 21562 }, cast = { 1243 }, camp = true },
		{ have = { 14752, 27681 }, cast = { 14752 }, camp = true },
		{ have = { 588 }, cast = { 588 } },
	},
	-- Mark of the Wild, Gift of the Wild.
	DRUID = { { have = { 1126, 21849 }, cast = { 1126 }, camp = true } },
	-- Demon Skin, Demon Armor.
	WARLOCK = { { have = { 687, 706 }, cast = { 706, 687 } } },
	PALADIN = {
		-- Auras: Devotion, Retribution, Concentration, and against shadow, frost and fire.
		{ have = { 465, 7294, 19746, 19876, 19888, 19891 }, cast = { 465, 7294, 19746, 19876, 19888, 19891 } },
		-- Blessings of Kings, Might and Wisdom, and the greater ones.
		{ have = { 20217, 19740, 19742, 25898, 25782, 25894 }, cast = { 20217, 19740, 19742 }, camp = true },
	},
	HUNTER = {
		-- Aspects: Hawk, Monkey, Beast, Cheetah, Pack, Wild.
		{ have = { 13165, 13163, 13161, 5118, 13159, 20043 }, cast = { 13165, 13163, 13161 } },
		-- Trueshot Aura, a talent.
		{ have = { 1299346 }, cast = { 1299346 } },
	},
	-- Lightning Shield, and Water Shield, a talent. Only one can be active.
	SHAMAN = { { have = { 324, 408510 }, cast = { 408510, 324 } } },
}

-- Weapons: Windfury, Flametongue, Frostbrand, Rockbiter.
local IMBUES = { 8232, 8024, 8033, 8017 }
-- Voidwalker, Imp, Succubus, Incubus, Felhunter. All but the Imp cost a soul shard.
local DEMONS = { 697, 688, 712, 713, 691 }
-- What a sacrificed demon leaves behind. Another one would end it.
local SACRIFICED = { 18789, 18790, 18791, 18792 }
local CALL_PET, REVIVE_PET = 883, 982
-- A talent that rewards a hunter for having no pet.
local LONE_WOLF = 415370

-- Items, the best one first. INSTANT is for the main hand, DEADLY for the other one (Occult Poison counts as deadly).
local INSTANT = { 8928, 8927, 8926, 6950, 6949, 6947 }
local DEADLY = { 234444, 20844, 226374, 8985, 8984, 2893, 2892 }
-- Wound, Crippling and Mind-numbing Poison.
local OTHER = { 10922, 10921, 10920, 10918, 3776, 3775, 9186, 6951, 5237 }
-- Spellstones, then firestones.
local STONES = { 13603, 13602, 5522, 13701, 13700, 13699, 1254 }
local OILS = { 20749, 20748, 20750, 20747, 20746, 20745, 20744 }
local WHETSTONES = { 18262, 12404, 7964, 2871, 2863, 2862 }
local WEIGHTSTONES = { 12643, 7965, 3241, 3240, 3239 }
-- Kinds of weapons (Enum.ItemWeaponSubclass): axes, polearms, swords and daggers; maces, staves and fist weapons.
local SHARP = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [15] = true }
local BLUNT = { [4] = true, [5] = true, [10] = true, [13] = true }
local WEAPON = 2

local MAIN, OFF = INVSLOT_MAINHAND, INVSLOT_OFFHAND

-- ---------------------------------------------------------------------------
-- Looking
-- ---------------------------------------------------------------------------

local class, row, card
-- For a hunter: what shows in a fight without a pet, its button, and whether the game may show it.
local alarm, caller, armed
local buttons, wanted = {}, {}
local events = CreateFrame("Frame")
-- on: whether anything is looked for now. gone: since when the pet is away. died: whether it was dead when last seen.
local on, asked, gone, died = false, false, nil, false
-- The name of a spell -> the list it is offered in, and the list -> the one of it that was cast last.
local listOf, last = {}, {}

local function nameOf(id)
	return C_Spell.GetSpellName(id)
end

local function knows(id)
	local name = nameOf(id)
	return C_SpellBook.IsSpellKnown(id) or name ~= nil and C_SpellBook.FindSpellBookSlotForSpell(name) ~= nil
end

local function choose(list)
	if last[list] and knows(last[list]) then
		return last[list]
	end
	for _, id in ipairs(list) do
		if knows(id) then
			return id
		end
	end
end

-- For what the player can choose from a list, so that their own choice is offered next time.
local function remember(name)
	local found = listOf[name]
	if found then
		last[found.list] = found.id
	end
end

-- true, false, or nil when the game does not tell. It says nothing about a hidden aura, as if it were not there.
local function has(list)
	local hidden = false
	for _, id in ipairs(list) do
		local name = nameOf(id)
		local aura = name and C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")
		if issecretvalue(aura) then
			return nil
		elseif aura then
			-- And not what the player casts: a blessing may be for someone else.
			remember(name)
			return true
		end
		hidden = hidden or not name or HUD.IsAuraSecret(id)
	end
	if hidden then
		return nil
	end
	return false
end

local function add(kind, id, why, slot)
	if #wanted < COUNT then
		wanted[#wanted + 1] = { kind = kind, id = id, why = why, slot = slot }
	end
end

local CAMP

local function lookForBuffs()
	if not HUD.AreAurasReadable() then
		return
	end
	for _, buff in ipairs(BUFFS[class] or {}) do
		local id = choose(buff.cast)
		if id and has(buff.have) == false and not (buff.camp and has(CAMP) ~= false) then
			add("buff", id, L["You lack this buff"])
		end
	end
end

-- The first one in the bags that the player may use.
local function carried(list)
	for _, id in ipairs(list) do
		-- The level is nil until the game has loaded the item, and GET_ITEM_INFO_RECEIVED says when.
		local level = C_Item.GetItemCount(id) > 0 and select(5, C_Item.GetItemInfo(id))
		if level and level <= UnitLevel("player") then
			return id
		end
	end
end

-- What kind of weapon is in a hand, or nil. A fishing pole is none that takes anything.
local function weaponIn(slot)
	local id = GetInventoryItemID("player", slot)
	if id then
		local _, _, _, _, _, kind, subkind = C_Item.GetItemInfoInstant(id)
		return kind == WEAPON and (SHARP[subkind] or BLUNT[subkind]) and subkind or nil
	end
end

-- An imbue and an oil or stone can be on a weapon at the same time, so the game tells them apart.
local function isOn(slot, kind)
	for _, enchant in ipairs(C_Item.GetWeaponEnchantInfo(slot == OFF and Enum.WeaponSlot.OffHand or Enum.WeaponSlot.MainHand)) do
		if enchant.hasEnchant and enchant.enchantType == kind then
			return true
		end
	end
	return false
end

local BARE = { [MAIN] = L["Nothing is on the weapon in your main hand"], [OFF] = L["Nothing is on the weapon in your off hand"] }

local function offer(slot, ...)
	for i = 1, select("#", ...) do
		local id = carried((select(i, ...)))
		if id then
			return add("item", id, BARE[slot], slot)
		end
	end
end

local function lookForWeapons()
	local imbue, temporary = Enum.ItemEnchantType.Imbue, Enum.ItemEnchantType.Temporary
	local main = weaponIn(MAIN)
	if main and not isOn(MAIN, imbue) then
		if class == "ROGUE" then
			offer(MAIN, INSTANT, DEADLY, OTHER)
		elseif class == "WARLOCK" then
			offer(MAIN, STONES)
		elseif class == "SHAMAN" then
			local id = choose(IMBUES)
			if id then
				add("spell", id, BARE[MAIN])
			end
		end
	end
	if class == "ROGUE" and weaponIn(OFF) and not isOn(OFF, imbue) then
		offer(OFF, DEADLY, INSTANT, OTHER)
	end
	-- Elsewhere most players save these.
	local inside, place = IsInInstance()
	if main and inside and (place == "party" or place == "raid") and not isOn(MAIN, temporary) then
		offer(MAIN, OILS, SHARP[main] and WHETSTONES or WEIGHTSTONES)
	end
end

local function payable(id)
	local usable, tooLittle = C_Spell.IsSpellUsable(nameOf(id))
	return usable or tooLittle
end

local function chooseDemon()
	local id = choose(DEMONS)
	if id and payable(id) then
		return id
	end
	-- No soul shard left.
	for _, other in ipairs(DEMONS) do
		if knows(other) and payable(other) then
			return other
		end
	end
end

local ask

local function lookForPet()
	if class ~= "HUNTER" and class ~= "WARLOCK" then
		return
	elseif IsMounted() then
		-- It is away then, and PET counts from getting off.
		gone = nil
		return
	elseif UnitExists("pet") then
		gone, died = nil, UnitIsDead("pet")
		if died and class == "HUNTER" and knows(REVIVE_PET) then
			add("spell", REVIVE_PET, L["Your pet is dead"])
		end
		return
	elseif not gone then
		gone = GetTime()
		After(PET, ask)
	end
	if GetTime() - gone < PET then
		return
	elseif class == "HUNTER" then
		if died and knows(REVIVE_PET) and not knows(LONE_WOLF) then
			add("spell", REVIVE_PET, L["Your pet is dead"])
		end
	elseif HUD.AreAurasReadable() and has(SACRIFICED) == false then
		local id = chooseDemon()
		if id then
			add("spell", id, L["You have no pet"])
		end
	end
end

-- ---------------------------------------------------------------------------
-- The row
-- ---------------------------------------------------------------------------

local function tell(tip)
	local entry = tip:GetOwner().entry
	if entry.kind == "item" then
		tip:SetItemByID(entry.id)
	else
		tip:SetSpellByID(C_Spell.GetSpellIDForSpellIdentifier(nameOf(entry.id)) or entry.id)
	end
	tip:AddLine(entry.why, Theme.Color("tertiary"))
end

-- Only outside of fights.
local function set(button, entry)
	local old = button.entry
	button.entry = entry
	if old and old.kind == entry.kind and old.id == entry.id and old.slot == entry.slot then
		return
	end
	local isItem = entry.kind == "item"
	button.icon:SetTexture(isItem and C_Item.GetItemIconByID(entry.id) or not isItem and C_Spell.GetSpellTexture(entry.id) or nil)
	button:SetAttribute("type1", isItem and "item" or "spell")
	button:SetAttribute("item", isItem and "item:" .. entry.id or nil)
	-- By name the game casts the highest rank.
	button:SetAttribute("spell", not isItem and nameOf(entry.id) or nil)
	-- Or a friendly target would get it.
	button:SetAttribute("unit", entry.kind == "buff" and "player" or nil)
	button:SetAttribute("target-slot", entry.slot)
end

local function widthOf(count)
	return count * dp(SIZE) + (count - 1) * dp(GAP) + 2 * dp(PAD)
end

local function fill()
	local count = #wanted
	card:SetShown(count > 0)
	if count > 0 then
		card:SetWidth(widthOf(count))
	end
	for i, button in ipairs(buttons) do
		if wanted[i] then
			set(button, wanted[i])
		elseif GameTooltip:IsOwned(button) then
			GameTooltip:Hide()
		end
		button:SetShown(wanted[i] ~= nil)
	end
end

-- Only outside of fights. on: whether the game shows the alarm once one begins without a pet.
local function arm(now)
	if now then
		if died and knows(REVIVE_PET) then
			set(caller, { kind = "spell", id = REVIVE_PET, why = L["Your pet is dead"] })
		else
			set(caller, { kind = "spell", id = CALL_PET, why = L["You have no pet"] })
		end
	end
	if armed ~= now then
		armed = now
		if now then
			RegisterStateDriver(alarm, "visibility", "[mounted][vehicleui][possessbar][overridebar] hide; [combat,nopet] show; hide")
		else
			UnregisterStateDriver(alarm, "visibility")
			alarm:Hide()
		end
	end
end

local function look()
	asked = false
	if not on or InCombatLockdown() then
		return
	end
	wipe(wanted)
	if not UnitIsDeadOrGhost("player") and not UnitOnTaxi("player") then
		local get = T.Settings.Get
		if get("remind.buffs") then
			lookForBuffs()
		end
		if get("remind.weapons") then
			lookForWeapons()
		end
		if get("remind.pet") then
			lookForPet()
		end
	else
		-- After a flight and after death too the pet comes back a little later.
		gone = nil
	end
	if alarm then
		arm(T.Settings.Get("remind.pet") and knows(CALL_PET) and not knows(LONE_WOLF))
	end
	fill()
end

function ask()
	if on and not asked then
		asked = true
		After(WAIT, look)
	end
end

-- These only matter outside of fights, and the first two come often in them.
local ABOUT = { "UNIT_AURA", "UNIT_PET", "UNIT_INVENTORY_CHANGED" }
local OTHERS = {
	"BAG_UPDATE_DELAYED",
	"GET_ITEM_INFO_RECEIVED",
	"WEAPON_ENCHANT_CHANGED",
	"SPELLS_CHANGED",
	"PLAYER_ENTERING_WORLD",
	"PLAYER_LEVEL_UP",
	"PLAYER_CONTROL_GAINED",
	"PLAYER_CONTROL_LOST",
	"PLAYER_ALIVE",
	"PLAYER_UNGHOST",
	"PLAYER_DEAD",
	"ADDON_RESTRICTION_STATE_CHANGED",
}

local function listen(fighting)
	local now = T.Settings.Get("remind.on") and not fighting
	if now ~= on then
		on = now
		for _, event in ipairs(ABOUT) do
			if on then
				events:RegisterUnitEvent(event, "player", "pet")
			else
				events:UnregisterEvent(event)
			end
		end
		for _, event in ipairs(OTHERS) do
			if on then
				events:RegisterEvent(event)
			else
				events:UnregisterEvent(event)
			end
		end
	end
	ask()
end

events:SetScript("OnEvent", function(_, event, _, _, spell)
	if event == "PLAYER_REGEN_DISABLED" then
		listen(true)
	elseif event == "PLAYER_REGEN_ENABLED" then
		listen(false)
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local name = not issecretvalue(spell) and nameOf(spell)
		-- An aura is remembered when it is on the player.
		if name and listOf[name] and not listOf[name].aura then
			remember(name)
		end
	elseif event == "UNIT_FLAGS" then
		-- Also in a fight: when the body goes before it ends, nothing else tells why the pet is gone.
		if UnitExists("pet") then
			local dead = UnitIsDead("pet")
			if not issecretvalue(dead) then
				died = dead
			end
		end
		ask()
	else
		ask()
	end
end)

local shown

-- Outside of fights. The game hides the row itself when one begins, because an addon may not.
local function sync()
	local now = T.Settings.Get("remind.on")
	if shown ~= now then
		shown = now
		if now then
			RegisterStateDriver(row, "visibility", "[combat][mounted][vehicleui][possessbar][overridebar] hide; show")
		else
			UnregisterStateDriver(row, "visibility")
			row:Hide()
			if alarm then
				arm(false)
			end
		end
	end
	listen(false)
end

local function arrange()
	card:SetSize(widthOf(max(#wanted, 1)), dp(SIZE) + 2 * dp(PAD))
	for i, button in ipairs(buttons) do
		button:SetSize(dp(SIZE), dp(SIZE))
		button:SetPoint("LEFT", card, "LEFT", dp(PAD) + (i - 1) * (dp(SIZE) + dp(GAP)), 0)
	end
	if alarm then
		alarm:SetSize(widthOf(1), widthOf(1))
		caller:SetSize(dp(SIZE), dp(SIZE))
	end
end

local function create(parent)
	local button = Shell.Presser(parent)
	button:SetFrameLevel(parent:GetFrameLevel() + 3)
	Bars.Tile(button)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints(button)
	button.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Media.ClipIcon(button.icon, button)
	button:SetPushedTexture(Media.IconShape)
	Bars.Hover(button)
	button:SetScript("OnEnter", function(self)
		Shell.ShowTip(self, tell)
	end)
	button:SetScript("OnLeave", Shell.HideTip)
	return button
end

-- In the middle of the row, which the game hides in a fight.
local function createAlarm()
	alarm = CreateFrame("Frame", nil, HUD.Root)
	alarm:Hide()
	alarm:SetPoint("CENTER", row)
	HUD.Backdrop(alarm, RADIUS)
	caller = create(alarm)
	caller:SetPoint("CENTER")
end

local function offered(id, list, aura)
	local name = nameOf(id)
	if name then
		listOf[name] = { id = id, list = list, aura = aura }
	end
end

HUD.Part(function()
	class, CAMP = select(2, UnitClass("player")), { HUD.CAMP }
	for _, buff in ipairs(BUFFS[class] or {}) do
		for _, id in ipairs(buff.cast) do
			offered(id, buff.cast, true)
		end
	end
	for _, list in ipairs({ class == "SHAMAN" and IMBUES or {}, class == "WARLOCK" and DEMONS or {} }) do
		for _, id in ipairs(list) do
			offered(id, list)
		end
	end
	row = CreateFrame("Frame", nil, HUD.Root)
	-- The buttons hang on it, so the game counts it as protected too.
	card = CreateFrame("Frame", nil, row)
	card:SetPoint("CENTER")
	card:SetFrameLevel(row:GetFrameLevel() + 1)
	HUD.Backdrop(card, RADIUS)
	for i = 1, COUNT do
		buttons[i] = create(row)
		buttons[i]:Hide()
	end
	if class == "HUNTER" then
		createAlarm()
	end
	Shell.Reminders = { row = row, card = card, buttons = buttons, alarm = alarm, caller = caller }
	HUD.Movable(row, {
		id = "reminders",
		words = L["Reminders"],
		x = 0,
		upwards = function()
			return HUD.CastPlace() + ABOVE
		end,
		measure = function()
			local width, height = widthOf(COUNT), dp(SIZE) + 2 * dp(PAD)
			return width + width % 2, height + height % 2
		end,
		off = function()
			return not T.Settings.Get("remind.on")
		end,
		radius = RADIUS,
		inside = arrange,
	})
	T.Pad.OnMoved(row.mover.update)
	sync()
	events:RegisterEvent("PLAYER_REGEN_DISABLED")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	if class == "HUNTER" then
		events:RegisterUnitEvent("UNIT_FLAGS", "pet")
	end
	T.Listen("HudChanged", sync)
end)
