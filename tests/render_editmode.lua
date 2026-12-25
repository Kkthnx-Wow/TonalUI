-- The game's Edit Mode, for window=name in render.lua.
return function(open, client)
	local ROWS = { { "dropdown", "Orientation", "Horizontal" }, { "slider", "Icon Size", 0.4, "100%" }, { "slider", "Padding", 0, "2" }, { "check", "Always Show Buttons", true }, { "check", "Hide Bar Art", false }, { "check", "Hide Bar Scrolling", true, disabled = true } }
	function open.editmode() client:editMode(false); client:selectPart(1, ROWS, { "Reset To Default Position", "Quick Keybind Mode" }) end
	function open.advanced() client:editMode(true) end
	function open.layout() client:editMode(false); client:ask("new") end
	function open.import() client:ask("import") end
	function open.unsaved() client:ask("unsaved") end
end
