-- The small windows of the game, for window=name in render.lua.
return function(open, client)
	function open.split() client:split() end
	function open.stacks() client:split(5) end
	function open.ready() client:readyCheck("Seriane Vale") end
	function open.roles() client:rolePoll({ Tank = true, DPS = "weak" }, "Tank") end
	function open.invite() client:groupInvite("Torvald Marr", { Tank = true, DPS = true }, true, "Accepting will remove you from all queues.") end
	function open.invitation() client:groupInvite("Torvald Marr", { Healer = true }) end
	function open.battleground() client:battleground({ "Warsong Gulch", game = "Capture the Flag", role = "HEALER" }) end
	function open.rated() client:battleground({ "Arathi Basin", game = "Control Points", rated = true }) end
	function open.arena() client:battleground({ "", kind = "ARENA" }) end
	function open.wargame() client:challenge("Torvald Marr", "Warsong Gulch", 27) end
	function open.gather() client:gather({ { "TANK", 1, 1 }, { "HEALER", 1, 3, 1 }, { "DAMAGER", 4, 6 } }) end
	function open.guildinvite() client:guildInvite({ "Seriane Vale", "The Lamplighters" }) end
	function open.guildchange() client:guildInvite({ "Seriane Vale", "The Lamplighters", old = "Dawnwatch", points = 40 }) end
	function open.petition() client:petition({ title = "Guild Charter", name = "The Lamplighters", master = "Wren Holt", "Ash Marlowe", "Corin Vex", "Dara Finch" }) end
	function open.charter() client:petition({ title = "Guild Charter", name = "The Lamplighters", master = "Wren Holt", mine = true, "Ash Marlowe" }) end
	function open.registrar() client:registrar("Aldwin Laughlin") end
	function open.purchase() client:registrar("Aldwin Laughlin", true); client.env.GuildRegistrarFrameEditBox:SetText("The Lamplighters") end
	function open.tabard() client:tabard(true) end
	function open.ghost() client:ghost() end
	function open.recap()
		client:recap({ { 1240, "Mortal Strike", "Blackrock Warlord", "Icon1" }, { 2310, "Lava Burst", "Molten Elemental", "Icon2", avoidable = true, deadly = true }, { 380, "Melee", "Blackrock Grunt", "Icon3" },
			{ 95, "Falling", "", "Icon4", avoidable = true } })
	end
end
