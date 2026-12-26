-- What each character has (Inventory/Records.lua), and the window to look through it (Browse.lua).
local Fake = require("fake")
local bags = require("fake_inventory")

local function login(people)
	local client = Fake.new({ saved = { version = 1, profiles = { Default = {} }, inventory = { people = people } } })
	bags(client)
	client.letters = {}
	local env = client.env
	env.ATTACHMENTS_MAX_RECEIVE = 16
	env.GetInboxNumItems = function() return #client.letters, #client.letters end
	env.GetInboxItem = function(letter, i)
		local item = client.letters[letter][i]
		if item then return "Item " .. item[1], item[1], 1, item[2] end
	end
	env.GetInboxItemLink = nil
	env.strtrim = env.strtrim or function(text) return (text:gsub("^%s+", ""):gsub("%s+$", "")) end
	env.C_Item.GetItemClassInfo = function(class) return class == 2 and "Weapon" or "Tradegoods" end
	env.ITEM_QUALITY1_DESC, env.ITEM_QUALITY3_DESC = "Common", "Rare"
	client.known[2589] = { name = "Linen Cloth", quality = 1, level = 5 }
	client.known[2169] = { name = "Buzzer Blade", quality = 3, level = 20, class = 2 }
	client.held[0][1] = { id = 2589, count = 12 }
	client.held[0][2] = { id = 2589, count = 20 }
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	client:settle()
	return client, T, env, T.Inventory.Records
end

local function has(Records, name, place)
	local list = {}
	Records.Each(name, place, function(link, count) list[#list + 1] = link:match("item:(%d+)") .. "x" .. count end)
	table.sort(list)
	return table.concat(list, " ")
end

test("bags are written down a moment after they change, stacks as one", function()
	local client, T, _, Records = login()
	local me = T.Settings.Me()
	equal(has(Records, me, "bags"), "2589x32")
	client:loot(0, 3, 2169, 1)
	client:settle()
	equal(has(Records, me, "bags"), "2169x1 2589x32")
	equal(client.errors[1], nil)
end)

test("nothing is read in a fight; the end of it does", function()
	local client, T, env, Records = login()
	client.combat = true
	client.reads = 0
	client:loot(0, 3, 2169, 1)
	client:settle()
	equal(client.reads, 0)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(has(Records, T.Settings.Me(), "bags"), "2169x1 2589x32")
end)

test("the bank and the mail are read while open, and what was known stays after they close", function()
	local client, T, _, Records = login()
	local me = T.Settings.Me()
	equal(Records.Seen(me, "bank"), nil)
	client.held[6] = { size = 28, family = 0, [4] = { id = 2169, count = 1 } }
	client:event("BANKFRAME_OPENED")
	client:settle()
	equal(has(Records, me, "bank"), "2169x1")
	-- Closing right after a change, when the game already gives nothing.
	client:event("PLAYERBANKSLOTS_CHANGED")
	client.held[6] = { size = 28, family = 0 }
	client:event("BANKFRAME_CLOSED")
	client:settle()
	equal(has(Records, me, "bank"), "2169x1")
	client.letters = { { { 2589, 5 } }, {} }
	client:event("MAIL_SHOW")
	client:event("MAIL_INBOX_UPDATE")
	client:event("MAIL_CLOSED")
	equal(has(Records, me, "mail"), "2589x5")
	equal(client.errors[1], nil)
end)

test("taking the last thing out of the mail is written down, also when it closes at once", function()
	local client, T, _, Records = login()
	local me = T.Settings.Me()
	client.letters = { { { 2589, 5 } } }
	client:event("MAIL_SHOW")
	client:event("MAIL_INBOX_UPDATE")
	client:settle()
	equal(has(Records, me, "mail"), "2589x5")
	client.letters = { {} }
	client:event("MAIL_INBOX_UPDATE")
	client:event("MAIL_CLOSED")
	equal(has(Records, me, "mail"), "")
	-- The next visit: closed before the letters have come.
	client.letters = { { { 2589, 5 } } }
	client:event("MAIL_SHOW")
	client:event("MAIL_INBOX_UPDATE")
	client:settle()
	client:event("MAIL_CLOSED")
	client.letters = {}
	client:event("MAIL_SHOW")
	client:event("MAIL_INBOX_UPDATE")
	client:event("MAIL_CLOSED")
	equal(has(Records, me, "mail"), "2589x5")
end)

local function other() return { Bramble = { class = "MAGE", bank = { seen = 1700000000, "item:2589::::::;40", "item:2169::::::;1" }, bags = { seen = 1, "broken", 7 } } } end

test("who has an item: every character with the places, the most first", function()
	local _, T, _, Records = login(other())
	local list, sum = Records.Who(2589)
	equal(#list, 2)
	equal(list[1].name, "Bramble"); equal(list[1].words, "Bank 40")
	equal(list[2].name, T.Settings.Me()); equal(list[2].words, "Bags 32")
	equal(sum, 72)
	equal(#Records.Who(1), 0)
	Records.Forget("Bramble")
	equal(#Records.Who(2589), 1)
end)

test("with thousands of items only what can be seen has frames", function()
	local many = { seen = 1 }
	for i = 1, 2000 do many[i] = "item:" .. 100000 + i .. "::::::;1" end
	local client, T = login({ Bramble = { class = "MAGE", bank = many } })
	T.Inventory.Browse.Open()
	client:settle()
	local parts = T.Inventory.Browse.Parts()
	local count = #parts.tiles
	equal(count > 20 and count < 200, true, count)
	local last = parts.area.content:GetHeight()
	parts.area:ScrollTo(last, true)
	equal(#parts.tiles < 200, true)
	equal(parts.tiles[1]:IsShown(), true)
	equal(client.errors[1], nil)
end)

local function shown(parts)
	local n = 0
	for _, tile in ipairs(parts.tiles) do if tile:IsShown() then n = n + 1 end end
	return n
end

test("the window shows everyone's things, one character's, and what the search finds", function()
	local client, T, _, Records = login(other())
	local Browse = T.Inventory.Browse
	Browse.Toggle()
	client:settle()
	local parts = Browse.Parts()
	equal(shown(parts), 3)
	equal(parts.rows[1].state.usable, true)
	client:click(parts.rows[3])
	equal(shown(parts), 2, "only Bramble")
	equal(parts.forget:IsShown(), true)
	equal(parts.headings[1].text, "Bank")
	for _, try in ipairs({ { "linen", 1 }, { "weapon", 1 }, { "rare", 1 }, { "nothing", 0 } }) do
		local text, count = try[1], try[2]
		parts.search.box:SetText(text)
		client:settle()
		equal(shown(parts), count, text)
	end
	equal(parts.nothing:IsShown(), true)
	Records.Forget("Bramble")
	equal(parts.forget:IsShown(), false, "back to everyone")
	Browse.Toggle()
	equal(parts.frame:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("what is taken out of the mail in a fight is written down, bags wait for its end", function()
	local client, T, _, Records = login()
	local me = T.Settings.Me()
	client.combat = true
	client.letters = { { { 2589, 5 } } }
	client:event("MAIL_SHOW")
	client:event("MAIL_INBOX_UPDATE")
	client:settle()
	equal(has(Records, me, "mail"), "2589x5")
	client:loot(0, 3, 2169, 1)
	client.letters = { {} }
	client:event("MAIL_INBOX_UPDATE")
	client:event("MAIL_CLOSED")
	client:settle()
	equal(has(Records, me, "mail"), "")
	equal(has(Records, me, "bags"), "2589x32")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(has(Records, me, "bags"), "2169x1 2589x32")
	equal(client.errors[1], nil)
end)
