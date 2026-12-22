-- Opens the game's window for its chat, for window=name in render.lua.
return function(open, client)
	for name, page in pairs({ chatpage = "Chat", chatchannels = "Channels", chatother = "Other", chatspeech = "Speech", chatspeechtypes = "SpeechTypes", chatspeechchannels = "SpeechChannels" }) do
		open[name] = function() client:chatSettings(page) end
	end
	for i, name in ipairs({ "combatsources", "combattypes", "combatcolors", "combatformat", "combatsettings" }) do
		open[name] = function() client:chatSettings("Combat", i) end
	end
	function open.guildbankname() client:guildBankNaming() end
end
