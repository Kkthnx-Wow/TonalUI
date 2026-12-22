-- Run from the addon folder: luajit tests/run.lua, or with names for only those: luajit tests/run.lua chat bars
-- bars:2/4 runs the second of four parts of a slow group, so that parts can run side by side.
package.path = "tests/?.lua;" .. package.path

local files = { "core", "settings", "color", "tween", "controls", "media", "boot", "window", "egg", "hud", "movers", "states", "group", "boss", "options", "bars", "shell", "tooltip", "class", "chat", "extras", "questie", "plates", "windows", "bags", "bank", "inspect", "friends", "guild", "spells", "professions", "worldmap", "talk", "merchant", "mail", "finder", "menus", "popups", "meter", "loot", "notices", "trainer", "auction", "tools", "dialogs", "forms", "vault", "legacy", "collections", "chatsettings","scoreboard", "manager", "helpers", "notify", "setup", "locales", "probe", "inventory", "records", "messages" }
if arg[1] then files = { unpack(arg) } end
local passed, failed = 0, 0
local part, parts, count = 1, 1, 0

function test(name, fn)
	count = count + 1
	if count % parts ~= part % parts then return end
	local ok, err = xpcall(fn, debug.traceback)
	if ok then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL  " .. name .. "\n      " .. err)
	end
end

function equal(actual, expected, what)
	if actual ~= expected then
		error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
	end
end

function near(actual, expected, tolerance, what)
	if math.abs(actual - expected) > tolerance then
		error((what or "value") .. ": expected about " .. expected .. ", got " .. actual, 2)
	end
end

for _, wanted in ipairs(files) do
	local name, one, of = wanted:match("^(.-):(%d+)/(%d+)$")
	name, part, parts, count = name or wanted, tonumber(one) or 1, tonumber(of) or 1, 0
	local chunk, err = loadfile("tests/test_" .. name .. ".lua")
	if chunk then
		chunk()
	else
		failed = failed + 1
		print("FAIL  " .. err)
	end
end

print(passed .. " passed, " .. failed .. " failed")
os.exit(failed == 0 and 0 or 1)
