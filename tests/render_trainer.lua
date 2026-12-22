-- window=trainer, skills (a profession with its next rank), beasts (a pet), stable, stablefull, taxi and flights in render.lua.
return function(open, client)
	function open.trainer()
		client:trainer({ { "Frost" }, { "Frostbolt", "Icon1", "Rank 4", "Level 20", 1800, chosen = true }, { "Improved Counterspell of the Far North", "Icon2", "Rank 12", "Level 24, Frost Nova (Rank 2)", 24000, state = "unavailable" },
			{ "Arcane", folded = true }, { "Fire" }, { "Fireball", "Icon3", "Rank 5", nil, 32000, poor = true }, { "Scorch", "Icon4", nil, "Level 22", 100, state = "used" } }, { title = "Maginor Dumas" })
	end
	function open.skills()
		client:trainer({ { "Copper Chain Belt", "Icon5", nil, "Blacksmithing (35)", 50, chosen = true }, { "Runed Copper Gauntlets", "Icon6", nil, "Blacksmithing (40)", 90, state = "unavailable" } },
			{ title = "Ironforge Smith With A Long Name", rank = 48, most = 75, step = { "Journeyman Blacksmith", "Icon7", nil, "Level 10, Blacksmithing (50)", 500 } })
	end
	function open.beasts() client:trainer({ { "Growl", "Icon1", "Rank 3", "Level 20", 5, points = true }, { "Bite", "Icon2", "Rank 2", nil, 15, points = true, poor = true } }, { title = "Fang", points = 12 }) end
	function open.stable() client:stable({ { "Bloodfang", "Icon1", 24, "Wolf", "Best Friend", 3 }, { "Sticks", "Icon2", 12, "Owl", "Submissive", 1 } }) end
	function open.stablefull() client:stable({ { "Bloodfang the Ever Hungry", "Icon1", 24, "Wind Serpent", "Best Friend", 2 } }, { slots = 2 }) end
	function open.taxi() client:taxi() end
	function open.flights() client:flights() end
end
