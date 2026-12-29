-- What Shell/Reminders.lua and Bars/Ranks.lua ask the game: the spellbook, weapons and what is on them, bags, pet.
-- client.knownRanks = { { id, low }, ... }. client.weapons[slot] = { id, subclass }. client.enchants[slot] = { kind, ... }.
-- client.carries[id] = count. client.place = "party" for a dungeon. client.riding, client.broke for a spell not payable.
return function(_, client, env)
	client.knownRanks, client.weapons, client.enchants, client.carries, client.broke = {}, {}, {}, {}, {}
	env.INVSLOT_MAINHAND, env.INVSLOT_OFFHAND = env.INVSLOT_MAINHAND or 16, env.INVSLOT_OFFHAND or 17
	env.Enum.ItemEnchantType = { None = 0, Permanent = 1, Temporary = 2, Imbue = 3 }
	env.Enum.WeaponSlot = { MainHand = 0, OffHand = 1, Ranged = 2 }
	env.Enum.SpellBookSpellBank = rawget(env.Enum, "SpellBookSpellBank") or { Player = 0, Pet = 1 }
	env.Enum.SpellBookItemType = rawget(env.Enum, "SpellBookItemType") or { None = 0, Spell = 1, FutureSpell = 2, PetAction = 3, Flyout = 4 }
	env.IsInInstance = env.IsInInstance or function() return client.place ~= nil, client.place or "none" end

	env.UnitIsDeadOrGhost = env.UnitIsDeadOrGhost or function(unit) return client.units[unit] ~= nil and client.units[unit].dead or false end
	env.IsMounted = env.IsMounted or function() return client.riding or false end
	env.UnitOnTaxi = env.UnitOnTaxi or function() return client.flying or false end

	local book, spell = env.C_SpellBook, env.C_Spell
	local function keep(of, name, fn) of[name] = of[name] or fn end
	keep(book, "GetNumSpellBookSkillLines", function() return 1 end)
	keep(book, "GetSpellBookSkillLineInfo", function() return { itemIndexOffset = 0, numSpellBookItems = #client.knownRanks } end)
	keep(book, "IsSpellBookItemLowRank", function(slot) return client.knownRanks[slot] and client.knownRanks[slot][2] or false end)
	keep(book, "GetSpellBookItemInfo", function(slot) return { actionID = client.knownRanks[slot][1], spellID = client.knownRanks[slot][1], itemType = 1 } end)
	keep(spell, "GetSpellIDForSpellIdentifier", function(name) for id, other in pairs(client.spells) do if other == name then return id end end end)
	spell.IsSpellUsable = function(name) return not client.broke[name], false end

	local worn, instant = env.GetInventoryItemID, env.C_Item.GetItemInfoInstant
	env.GetInventoryItemID = function(unit, slot)
		if client.weapons[slot] then return client.weapons[slot][1] end
		return worn and worn(unit, slot)
	end
	env.C_Item.GetItemInfoInstant = function(what)
		for _, weapon in pairs(client.weapons) do
			if weapon[1] == what then return what, "Weapon", "", "", 1, 2, weapon[2] end
		end
		return instant(what)
	end
	local count = env.C_Item.GetItemCount
	env.C_Item.GetItemCount = function(what, ...) return client.carries[what] or count and count(what, ...) or 0 end
	keep(env.C_Item, "GetItemInfo", function(id) if client.unloaded then return nil end return "Item " .. id, "link", 1, 1, client.needs and client.needs[id] or 1 end)
	keep(env.C_Item, "GetItemIconByID", function(id) return "Item" .. id end)
	env.C_Item.GetWeaponEnchantInfo = function(slot)
		local list = {}
		for i, kind in ipairs(client.enchants[slot] or {}) do list[i] = { hasEnchant = true, enchantType = kind } end
		return list
	end
	-- Every button of the game can be given its pictures.
	local create = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local w = create(kind, name, parent, template)
		if kind == "Button" and template == "SecureActionButtonTemplate" and not w.SetPushedTexture then client.special.CheckButton(w) end
		return w
	end
	local tip = env.GameTooltip
	keep(tip, "SetSpellByID", function(self, id) self:AddLine("Spell " .. id) end)
	keep(tip, "SetItemByID", function(self, id) self:AddLine("Item " .. id) end)
end
