-- Opens the windows of Windows/Legacy.lua with something in them, for window=name in render.lua.
return function(open, client)
	function open.legacytrack() client:legacy("track"); client:rewards(2) end
	function open.legacychallenges()
		client:legacy("challenges")
		client:challengeLists({ { "Dungeons", folder = true }, { "The Deadmines", chosen = true }, { "Shadowfang Keep", news = true }, { "Professions", folder = true, shut = true, news = true }, { "Exploration of the Eastern Kingdoms and Kalimdor", folder = true, shut = true } },
			{ { "Defias Brotherhood", "Defeat every boss in the Deadmines without anyone in the group dying.", open = true, shared = true, steps = { { "Rhahk'Zor", done = true }, { "Sneed" }, { "Gilnid" }, { "Defias Pillagers", count = { 12, 30 } } } },
				{ "A very long name for a challenge that has to end before the shield", "Reach the last boss.", done = true, shared = true }, { "Smelter", "Smelt 100 bars.", steps = {} } })
	end
	function open.legacytree() client:legacy("tree") end
	function open.dressup() client:dressUp(false) end
	function open.dressupsmall() client:dressUp(true) end
	function open.dressupset() client:dressUp(false, true) end
	function open.dressupside() client:dressUpBeside() end
end
