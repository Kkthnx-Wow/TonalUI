-- The window of collections: window=appearances, sets, mounts, pets, toys or heirlooms.
return function(open, client)
	local MOUNTS = { { "Brown Horse", "Icon1", selected = true, active = true, favorite = true }, { "Black Stallion", "Icon2" }, { "Striped Frostsaber", "Icon3", unusable = true }, { "Swift Zulian Tiger", "Icon4", new = true }, { "Deathcharger's Reins", "Icon5", missing = true }, { "Red Mechanostrider of the Very Long Name", "Icon6", missing = true } }
	local TOYS = {}
	for i, name in ipairs({ "Orb of Deception", "Piccolo of the Flaming Fire", "Savory Deviate Delight", "Noggenfogger Elixir", "Winter Veil Disguise Kit", "Gnomish Shrink Ray", "Barov Peasant Caller", "Six Demon Bag" }) do
		TOYS[i] = { name, "Icon" .. i % 7 + 1, missing = i % 3 == 0, new = i == 2, favorite = i == 1, level = 60, special = i == 4 }
	end
	function open.appearances()
		client.onlyAppearances = true
		local list = {}
		for i = 1, 14 do list[i] = { isCollected = i < 13, isUsable = i % 5 ~= 0, isFavorite = i == 2, new = i == 4 } end
		client:collections("items", list)
	end
	function open.sets()
		client:collections("sets", { { "Battlegear of Valor", "Blackrock Spire", "Icon1", 5, 8, selected = true, items = { { 3, true, "Icon1" }, { 2, true, "Icon2" }, { 3, true, "Icon3" }, { 3, false, "Icon4" }, { 3, false, "Icon5" }, { 3, true, "Icon6" }, { 3, false, "Icon7" }, { 3, true, "Icon1" } } },
			{ "Beaststalker Armor", "Dungeon Set", "Icon2", 8, 8 }, { "Defias Leather", "The Deadmines", "Icon3", 2, 5, new = true }, { "Embrace of the Viper", "Wailing Caverns", "Icon4", 0, 5 } })
	end
	function open.mounts() client:collections("mounts", MOUNTS) end
	function open.pets() client:collections("pets", MOUNTS) end
	function open.toys() client:collections("toys", TOYS) end
	function open.heirlooms() client:collections("heirlooms", TOYS) end
end
