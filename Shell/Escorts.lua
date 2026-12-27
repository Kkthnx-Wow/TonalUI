--[[-----------------------------------------------------------------------------
	Quests that begin the moment they are accepted: somebody walks off, or a fight starts. The game does
	not say which ones do. Put together from what thott.bot (community data, December 2026) says about them,
	so one may be missing.
-----------------------------------------------------------------------------]]

local _, T = ...

-- By quest number.
local ESCORTS = {
	155, 219, 309, 435, 648, 660, 665, 667, 731, 836, 863, 898, 938, 945, 976, 994, 995,
	1144, 1222, 1270, 1273, 1393, 1440, 1560, 1651, 2742, 2767, 2845, 2904, 2969,
	3367, 3382, 3525, 3982, 4121, 4245, 4261, 4322, 4491, 4770, 4901, 4904, 4966,
	5203, 5321, 5713, 5821, 5943, 5944, 6132, 6403, 6482, 6523, 6544, 6641, 7046, 7622, 8736,
	87491, 88857, 93125, 93585, 94556, 94861, 94927, 94963, 94969, 94992, 96204, 96811, 97331, 98430, 99053, 99123, 99144,
}
local FIGHTS = {
	434, 452, 590, 778, 1090, 1173, 1249, 1324, 1447, 1640, 4021,
	94670, 94739, 94962, 94964, 94965, 95063, 95508, 96067,
}

local begins = {}
for _, list in ipairs({ ESCORTS, FIGHTS }) do
	for _, id in ipairs(list) do
		begins[id] = true
	end
end

function T.Shell.BeginsAtOnce(id)
	return begins[id] or false
end
