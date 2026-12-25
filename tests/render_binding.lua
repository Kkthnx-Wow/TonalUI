-- The windows for keys, for window=name in render.lua.
return function(open, client)
	local LINES = { "Default bindings", { "Interaction: Target Unit", "Icon1", "Left Button", kind = 2 }, { "Interaction: Open Menu", "Icon2", "Right Button", kind = 2 }, "Custom bindings",
		{ "Flash Heal", "Icon3", "Shift + Left Button" }, { "Renew", "Icon4", "Unbound" }, { "Power Word: Shield", "Icon5", "Click here with the button you want", kind = 5 } }
	function open.keybind() client:quickKeybind("Key bound successfully") end
	function open.clicks() client:clickBinding(LINES) end
	function open.newclick() local list = { unpack(LINES) }; list[#list] = { "Empty", nil, "Click a spell or macro, or drag it here", kind = 5 }; client:clickBinding(list) end
	function open.lesson() client:clickBinding(LINES, true) end
end
