-- Opens the windows of Windows/Scoreboard.lua with something in them, for window=name in render.lua.
return function(open, client)
	local NAMES = { "Kess Vale", "Torvald Marr", "Ilo Marsh", "Wren Holt", "Bramblefoot Hale", "Ash Marlowe", "Corin Vex", "Dara Finch", "Edda Moss", "Finn Aldermarsh",
		"Gale Orrin", "Hob Tarn", "Isla Reed", "Jory Pell", "Kara Voss", "Lorn Ashby", "Mira Quill", "Nils Garrow", "Orla Wick", "Perrin Stone" }
	local players = {}
	for i, name in ipairs(NAMES) do
		players[i] = { name, i * 7 % 3 > 0 and 1 or 0, 21 - i, 40 - i, i % 6, (4200 - i * 180) .. "K", i % 4 == 0 and "860K" or "12K", i % 9 == 0 and 1 or 0, i % 5, 1890 - i * 31, me = i == 4 }
	end
	function open.scoreboard() client:scores(players, true) end
	function open.scoreresults() client:results(players) end
	function open.battlefieldmap() client:battlefieldMap(1) end
end
