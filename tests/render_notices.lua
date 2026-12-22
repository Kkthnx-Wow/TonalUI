return function(open, client)
	function open.places() client:place("Stranglethorn Vale", "Booty Bay", "Contested Territory", "contested") end
	function open.plain() client:place("The Hinterlands", "Aerie Peak"); client:follow("Following Seriane") end
	function open.errors()
		client.env.UIErrorsFrame:AddMessage("You are too far away!", 1, 0.1, 0.1)
		client:warn("Onyxia takes in a deep breath..."); client:warn("Spread out and stay away from the tail", { 1, 0.28, 0 })
		client:status("Screen Captured")
	end
	function open.timers()
		client:breath(1, "Breath", 45, 60); client:breath(2, "Fatigue", 10, 60); client:breath(3, "Feign Death", 0, 60)
		client:swing("MainHand", 0.6, "1.1"); client:swing("OffHand", 0.15, "2.2"); client:swing("Ranged", 0, "0.0", true)
	end
	function open.tips()
		client:explain("Share this custom set by linking it in chat or online", "Down", { x = -260, y = 80 })
		client:explain("You have unspent talent points", "Up", { x = 0, y = 80, button = true })
		client:explain("Drag this to an action bar", "Left", { x = -260, y = -60 })
		client:explain("Something new is here", "Right", { x = 0, y = -60 })
	end
	function open.held() client:hold("Stunned", "6.4") end
	function open.silenced() client:hold("Interrupted (Shadow Magic)", "12") end
	function open.queue()
		client:queue({ { "The Deadmines", roles = { "DAMAGER", "TANK" }, need = { TANK = 0, HEALER = 1, DAMAGER = 2 }, sub = "Dungeon" }, { "Warsong Gulch", status = "In queue" } })
	end
end
