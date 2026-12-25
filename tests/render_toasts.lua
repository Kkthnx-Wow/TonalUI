-- Opens rolls, announcements, film questions and the windows of Recruit a Friend, for window=name in render.lua.
return function(open, client)
	local PURPLE = { 0.64, 0.21, 0.93 }
	function open.bonus() client:bonus({ icon = "Icon1", spec = "Icon3", left = 120 }) end
	function open.bonuschest() client:bonus({ chest = true, left = 40 }) end
	function open.bonusrolling() client:bonus({ icon = "Icon1" }); client:bonusRolling() end
	function open.bonuswon() client:bonus({ icon = "Icon1" }); client:bonusRolling(); client:bonusWon("You won an item!") end
	for name, d in pairs({
		level = { "NormalTitleAndSubTitle", { title = "Level 12", subtitle = "You've reached" } },
		single = { "NormalSingleLine", { title = "Talent point earned" } },
		tinted = { "NormalSingleLine", { title = "Quest zone complete", colorTint = { r = 0.3, g = 0.7, b = 1 } } },
		block = { "NormalBlockText", { title = "The gates of the city are open. Speak with the herald to learn where the first of the caravans leaves." } },
		spell = { "NormalTextWithIcon", { title = "Frost Nova", subtitle = "New ability learned", iconFileID = "Icon2" } },
		large = { "LargeTextWithIcon", { title = "New dungeon", subtitle = "Ragefire Chasm", iconFileID = "Icon4" } },
		rare = { "NormalTextWithIconAndRarity", { title = "New appearance", subtitle = "Robe of the Void", iconFileID = "Icon1", quality = PURPLE, qualityString = "Epic" } },
		flight = { "FlightpointDiscovered", { title = "Flight point discovered", subtitle = "Crossroads, The Barrens" } },
		capstone = { "CapstoneUnlocked", { title = "Capstone", subtitle = "Unlocked in your Legacy", subIcon = "legacy-icon" } },
		iconline = { "SingleLineWithIcon", { title = "New mail", iconFileID = "Icon5" } },
	}) do
		open["toast" .. name] = function() client:announce(d[1], d[2]) end
		-- With a long line of instructions: toastspellhelp and so on, for the kinds with an icon.
		open["toast" .. name .. "help"] = function() d[2].instructionText = "Open your map to see where the entrance lies and which quests lead you there."; client:announce(d[1], d[2]) end
	end
	function open.quickjoin() client:quickToast("Kess Vale is looking for more: Wailing Caverns") end
	function open.film() client:film("cinematic") end
	function open.movie() client:film("movie", "The orcs of the Frostwolf clan leave the valley. Long ago they came through the Dark Portal, and now they look for a home of their own.") end
	function open.rewards(chosen)
		client:rewards({ { "Icon1", "1 month", claimed = true }, { "Icon2", "2 months", claimed = true, time = true }, { "Icon3", "4 months", can = true }, { "Icon4", "5 months" }, { "Icon5", "6 months" }, { "Icon6", "7 months" }, { "Icon7", "9 months", time = true }, { "Icon1", "12 months" }, { "Icon2", "Every 3 months after" } }, chosen and 3, chosen)
	end
	function open.rewardslegacy() open.rewards(2) end
	function open.recruitment() client:recruitment({ url = "https://battle.net/recruit/ABCDEF1234", used = 1, uses = 4 }) end
	function open.norecruitment() client:recruitment(nil) end
	function open.fullrecruitment() client:recruitment(nil, true) end
end
