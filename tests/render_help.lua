return function(open, client)
	function open.help() client:help() end
	function open.helpnotes()
		client:ticket("You have a response", "Click to read it"); client:helpBubble("Click here to learn more about the map and the quest log.")
	end
end
