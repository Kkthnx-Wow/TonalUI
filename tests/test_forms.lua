-- Reports and talent loadouts in our look.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T
end
local function clean(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local function shape(frame, role)
	for _, part in ipairs(frame.children) do if part.role == role then return part end end
end
local function hidden(border)
	for _, part in ipairs({ border:GetRegions() }) do if not part.role then equal(part.alpha, 0) end end
end

test("a report: its reasons are lines that fill when chosen, also those that are used again", function()
	local client, T = start()
	local window, rows = client:report("Torvald", { "Spam", "Harassment" })
	hidden(window.Border); equal(window.TopInset.alpha, 0)
	equal(shape(window.ReportButton, "nightPrimary") ~= nil, true)
	client:report("Torvald", { "Spam", "Harassment", "Hate Speech" })
	local count = 0
	for row in pairs(rows) do
		count = count + 1
		local r = T.Theme.Color("nightContainer")
		near(row:GetCheckedTexture().painted[1], r, 0.01)
		near(row:GetNormalTexture().painted[1], (T.Theme.Color("nightRaised")), 0.01)
	end
	equal(count, 3)
	clean(client)
end)

test("saving, changing and importing a loadout: no field lies on its label or a button", function()
	local client = start()
	for _, kind in ipairs({ "Create", "Edit", "Import" }) do
		local window = client:loadout(kind)
		hidden(window.Border)
		local name = window.NameControl
		equal(name.EditBox:GetTop() + 4 <= name.Label:GetBottom(), true, kind .. ": below its label")
		local below = window.UsesSharedActionBars or window.AcceptButton
		equal(name.EditBox:GetBottom() - 4 >= below:GetTop(), true, kind .. ": above what follows")
		equal(shape(window.AcceptButton, "nightPrimary") ~= nil, true, kind)
	end
	clean(client)
end)

test("dialogs.on = false leaves them as the game made them", function()
	local client = start({ ["dialogs.on"] = false })
	equal(client:report("Torvald", { "Spam" }).TopInset.alpha or 1, 1)
	equal(client:loadout("Edit").NameControl.EditBox:GetHeight() > 30, true)
	clean(client)
end)
