-- Opens one of the game's windows with something in it, for window=name in render.lua.
return function(Fake, client, name)
	local BLUE, GREEN, PURPLE = { 0, 0.44, 0.87 }, { 0.12, 1, 0 }, { 0.64, 0.21, 0.93 }
	local ITEMS = { { "Icon1", BLUE }, { "Icon2", { 1, 1, 1 }, usable = false } }
	local open = {}
	function open.friends()
		local rows = { { "header", fill = function(row) row.ButtonText:SetText("Friends list 2/5") end } }
		for i, name in ipairs({ "Kess", "Torvald", "Ilo", "Wren Holt" }) do
			rows[#rows + 1] = { "friend", fill = function(row)
				row.Background:SetAtlas(i > 2 and "friends-card-disabled" or "friends-card-default")
				row.FriendName:SetText(name)
				row.Name:SetText("Ke Sun"); row.Level:SetText("Lvl 60"); row.Class:SetText("Warrior"); row.Class:SetTextColor(0.78, 0.61, 0.43); row.Location:SetText("Zul'Farrak")
			end }
		end
		client:people(client:social("Friends").FriendsList.ScrollBox, rows)
	end
	function open.raid() client:social("RaidList") end
	function open.guild() client:guild("CHAT") end
	function open.noguild() client.inGuild = false; client:guild("GUILD_FINDER") end
	function open.book() client:spellbook("book", { spells = { { "Dodge", "Icon7", passive = true }, { "Frostbolt", "Icon3" }, { "Fire Ward", "Icon4" } } }) end
	function open.talents() client:spellbook("talents") end
	function open.professions() client:professions("book") end
	function open.craft() client:professions("craft") end
	function open.map()
		client:quests({ { head = "Durotar" }, { "The Demon Seed", tracked = true, steps = { "0/1 Destroy the Demon Seed" } }, { head = "The Barrens" },
			{ "Chen's Empty Keg", tracked = true, steps = { "0/5 Savannah Lion Tusk", "0/5 Plainstrider Kidney" } }, { "Stolen Booty", steps = { "0/1 Shipment of Boots" } }, { head = "Westfall", collapsed = true } })
	end
	function open.mapquest() client:showQuest({ objectives = { "Slay 8 Kobolds", { "Find the camp", done = true } }, rewards = { { "Icon1", 0.12, 1, 0 }, { "Icon2" } } }) end
	function open.gossip() client:gossip("Hello, traveler. What can I do for you?", { { "Show me your goods" }, { "Make this inn your home" }, { "Old errand", faint = true } }, true) end
	function open.quest() client:talkTo("Detail", { items = ITEMS, done = 2, spell = "Icon5", title = true }) end
	function open.reward() client:talkTo("Reward", { items = ITEMS }) end
	function open.merchant() client:merchant({ { "Sword", "Icon1", BLUE }, { "Bread", "Icon2", nil, poor = true }, { "Plate", "Icon3", GREEN, usable = false } }, { sold = { "Dagger", "Icon4", GREEN }, pages = true, junk = true }) end
	function open.buyback() client:buyback({ { "Sword", "Icon1", BLUE } }) end
	function open.trade() client:trade({ { "Sword", "Icon1", BLUE } }, { [2] = { "Bread", "Icon2" } }); client:accept(true, false) end
	function open.mail() client:mail({ { "Anna", "Your sword", "Icon1", color = BLUE }, { "Berta", "Hello", "Icon2", read = true, color = PURPLE } }) end
	function open.letter() open.mail(); client:openMail({ items = { { "Icon1", BLUE } }, money = true }) end
	function open.menu()
		client:menu({ { "title", "Mavestar" }, { "button", "Set Focus" }, { "button", "Player vs. Player", sub = true }, { "divider" }, { "title", "Loot Options" }, { "check", "Pass on Loot", on = true }, { "check", "Show Ranks" },
			{ "divider" }, { "radio", "Group Loot", on = true }, { "radio", "Free for All" } })
	end
	function open.meter()
		local rows = { { "Kess", "52,463 (198.0)", 1, { 0.25, 0.78, 0.92 } }, { "Torvald", "47,838 (180.5)", 0.9, { 0.78, 0.61, 0.43 } }, { "Wren Holt", "20,610 (78.7)", 0.4, { 1, 1, 1 } }, { "Ilo", "214 (0.8)", 0.02, { 0.67, 0.83, 0.45 } } }
		client:meter(rows)
		client:source(rows)
	end
	function open.popup() client:popup({ text = "Do you want to destroy Worn Shortsword?", buttons = { "Yes", "No" } }) end
	function open.popups() client:popup({ text = "Enter the name of the friend to add:", sub = "The name must be exact.", box = true, item = true, money = true, close = true, buttons = { "Accept", "Cancel" }, extra = "Block" }) end
	function open.send() client:mail({}); client:sendPage({ { "Icon1", BLUE } }) end;
	for _, part in ipairs({ "loot", "notices", "trainer", "auction", "tools", "dialogs", "binding", "forms", "vault", "legacy", "collections", "chatsettings","scoreboard", "toasts", "cooldowns", "help", "editmode", "gamesettings", "layerweaver", "callboard" }) do require("render_" .. part)(open, client) end
	(open[name] or error("no such window: " .. name))()
	client:settle()
end
