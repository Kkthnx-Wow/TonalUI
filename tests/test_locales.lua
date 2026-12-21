local Fake = require("fake")

local LOCALES = { "deDE", "frFR", "koKR", "ruRU", "zhCN", "zhTW" }

test("every text has a translation in all six languages, and none is left over", function()
	local used, count = {}, 0
	for line in io.lines("TonalUI.toc") do
		local path = line:gsub("%s+$", ""):gsub("\\", "/")
		if path:find("%.lua$") and not path:find("^Locales") then
			local file = assert(io.open(path))
			for key in file:read("*a"):gmatch('%f[%w]L%["([^"]+)"%]') do
				used[key] = true
			end
			file:close()
		end
	end
	for _, locale in ipairs(LOCALES) do
		local client = Fake.new({ locale = locale })
		local L = client:loadAll().L
		for key in pairs(used) do
			local text = rawget(L, key)
			assert(text and text ~= "", locale .. " lacks: " .. key)
			equal(select(2, text:gsub("%%s", "")), select(2, key:gsub("%%s", "")), key)
			count = count + 1
		end
		for key in pairs(L) do
			assert(used[key], locale .. " has a text nobody uses: " .. key)
		end
	end
	assert(count > 200)
end)

test("the window opens in every language at the largest size", function()
	for _, locale in ipairs(LOCALES) do
		local client = Fake.new({ locale = locale })
		local T = client:loadAll()
		client:event("PLAYER_LOGIN")
		T.Settings.Set("size.scale", 1.4)
		for _, page in ipairs({ "appearance", "hud", "frames", "groups", "castbars", "plates", "bars", "status", "minimap", "buffs", "tooltip", "chat", "tracker", "inventory", "windows", "profiles", "about" }) do
			T.Window.Open(page)
			client:settle()
		end
		equal(client.errors[1], nil, locale)
	end
end)
