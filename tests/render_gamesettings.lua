-- The game's settings, for window=name in render.lua.
return function(open, client)
	function open.settings()
		client:settings({ { "head", "Mouse" }, { "check", "Lock Cursor to Window", on = true }, { "check", "Invert Mouse" }, { "check", "Not to change now", on = true, off = true }, { "slider", "Mouse Look Speed", at = 0.6, says = "7" }, { "slider", "Not to change now", at = 0.3, says = "3", off = true },
			{ "menu", "Mouse Look Mode", says = "Smart" }, { "menu", "Not to change now", says = "Never", off = true }, { "button", "Social", says = "Reset" }, { "color", "Color of the outline", color = { 0.9, 0.3, 0.2 } }, { "head", "Camera" }, { "check", "Water Collision" } })
	end
	function open.keys()
		client:settings({ { "keys", "Movement Keys", open = true, keys = { { "Move Forward", "W", "Up Arrow" }, { "Move Backward", "S", wait = 2 }, { "Jump" } } }, { "keys", "Action Bar", keys = {} }, { "found", "Interface" }, { "gone" }, { "key", { "Target Nearest Enemy", "Tab" } } })
	end
	function open.sound()
		client:settings({ { "head", "Voice Chat" }, { "talk", "Push to Talk Key" }, { "microphone", "Test Microphone" }, { "language", "Audio Language", says = "" }, { "note", "Speech to Text" } })
		client.env.SettingsPanel.Container.SettingsList.Header.TutorialButton:Show()
	end
	function open.graphics() client:settings({ { "quality" }, { "check", "Vertical Sync" } }) end
end
