return function(open, client)
	local BLUE, GREEN, PURPLE, WHITE, GRAY = { 0, 0.44, 0.87 }, { 0.12, 1, 0 }, { 0.64, 0.21, 0.93 }, { 1, 1, 1 }, { 0.62, 0.62, 0.62 }
	function open.loot()
		client:lootWindow({ { "1 Gold, 24 Silver", "Icon1", WHITE, money = true }, { "Robe of the Void", "Icon2", PURPLE, quality = "Epic" }, { "Schematic: Goblin Rocket Fuel Recipe", "Icon3", GREEN, quality = "Uncommon", locked = true },
			{ "Linen Cloth", "Icon4", WHITE, count = 14 }, { "Head of the Overseer", "Icon5", WHITE, starts = true } })
	end
	function open.lootlong()
		local list = {}
		for i = 1, 5 do list[i] = { "Pattern: Heavy Scorpid Shoulders of the Whale", "Icon" .. i, i % 2 == 0 and BLUE or GRAY, quality = "Uncommon" } end
		list[6] = { "Cloth", "Icon1", WHITE }
		client:lootWindow(list)
	end
	function open.roll()
		client:roll(1, { "Staff of Jordan", "Icon1", PURPLE })
		client:roll(2, { "Girdle of the Unyielding Mountain Watchers", "Icon2", BLUE, need = false, left = 15000 })
		client:roll(3, { "Runecloth", "Icon3", GREEN, count = 5, transmog = true, left = 60000 })
		client:roll(4, { "Dragonstalker's Helm", "Icon4", PURPLE }); client:rolled(4, "87")
	end
	function open.master()
		open.loot()
		client:master({ "Girdle of the Unyielding Mountain Watchers", "Icon2", PURPLE }, { { "Kess", { 0.25, 0.78, 0.92 } }, { "Torvald", { 0.78, 0.61, 0.43 } }, { "Wrenholtington", WHITE }, { "Ilo", { 0.67, 0.83, 0.45 } }, { "Seriane", { 0.96, 0.55, 0.73 } } })
	end
	function open.history()
		client:history({ { "Staff of Jordan", "Icon1", PURPLE, leader = "Kess (87)", rolled = "need" }, { "Girdle of the Unyielding Mountain Watchers", "Icon2", BLUE, winner = { "Torvald", { 0.78, 0.61, 0.43 } }, rolled = "greed" },
			{ "Runecloth", "Icon3", GREEN, rolled = "transmog" }, { "Worn Boots", "Icon4", GREEN, passed = true }, { spacer = true }, { header = true }, { "Dull Blade", "Icon5", WHITE, winner = { "Ilo", { 0.67, 0.83, 0.45 } } } }, 0.6)
	end
	function open.nohistory() client:history({}) end
end
