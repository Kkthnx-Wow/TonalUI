-- The game's tools, for window=name in render.lua.
return function(open, client)
	local list = { { "Charge", "Icon1", "#showtooltip\n/startattack\n/cast [nocombat] Charge; Intercept" }, { "Focus", "Icon2", "/focus" }, { "Bandage self", "Icon3", "/use [@player] Heavy Runecloth Bandage" }, { "Mount", "Icon4", "/mount" } }
	function open.macro() client:macroWindow(list, 1) end
	function open.macroicon() client:macroWindow(list, 2); client:macroNaming() end
	function open.addons()
		client:addonList({ "Interface", { "TonalUI", "loads", on = "all" }, { "An addon with a very long name that does not end before the next column starts", "loads", on = "some" }, { "Old Bags", "broken", "Out of date", on = "all" },
			"Quests", { "Quest Notes", "off", "Disabled" }, { "Quest Sounds", "off", reload = true }, { "Raid Tools", "loads", on = "all", lod = true } })
	end
	function open.clock() client:clock("8:14 PM") end
	function open.stopwatch() client:stopwatch(true) end
	function open.stopped() client:stopwatch(false) end
	function open.color() client:colorPicker(true) end
	function open.colors() client:colorPicker() end
end
