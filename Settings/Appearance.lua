--[[-----------------------------------------------------------------------------
	Options of the Appearance page.
-----------------------------------------------------------------------------]]

local _, T = ...
local L = T.L
local add = T.Options.Register

add({
	key = "theme.seed",
	type = "choice",
	values = { "class", "custom" },
	default = "class",
	page = "appearance",
	name = L["Color"],
	desc = L["The color every other color is made from"],
})
add({
	key = "theme.color",
	type = "color",
	default = "#4285F4",
	page = "appearance",
	name = L["Custom color"],
	desc = L["Used when the color is set to Custom"],
})
add({
	key = "theme.dark",
	type = "toggle",
	default = true,
	page = "appearance",
	name = L["Dark theme"],
	desc = L["For the settings, cards and bars. Turned off, they are stone grey. The game's windows, chat and quests are always dark"],
})
add({
	key = "theme.contrast",
	type = "choice",
	values = { "standard", "medium", "high" },
	labels = { L["Standard"], L["Medium"], L["High"] },
	default = "standard",
	page = "appearance",
	name = L["Contrast"],
	desc = L["Makes text, signs and lines stand out more from the cards"],
})
add({
	key = "motion.reduce",
	type = "toggle",
	default = false,
	page = "appearance",
	name = L["Reduce motion"],
	desc = L["Skip movement and ripples"],
})
add({
	key = "size.scale",
	type = "range",
	min = 0.8,
	max = 1.4,
	step = 0.05,
	-- Applies when the slider is let go, because the slider sits in what it resizes.
	late = true,
	default = 1,
	page = "appearance",
	name = L["UI size"],
	desc = L["Makes what TonalUI draws larger or smaller. The game's own windows keep their size"],
})
