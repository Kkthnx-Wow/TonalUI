-- The windows of Recruit a Friend in our look.
local Fake = require("fake")
local GREEN, PURPLE, RED = { 0.1, 1, 0.1 }, { 0.64, 0.21, 0.93 }, { 1, 0.1, 0.1 }

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	return client, T, client.env
end
local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local function color(part, c, what) for i = 1, 3 do near(part.painted[i], c[i], 0.01, what) end end
local function role(T, part, name, what) color(part, { T.Theme.Color(name) }, what) end
local function by(w, text) for f in w.rewardPool:EnumerateActive() do if f.Months.Text.text == text then return f end end end
local function rail(w) for _, part in ipairs(w.Border.children) do if part.isFrame and part.width and part.width > 1 then return part end end end
local ROWS = { { "Icon1", "1 month", claimed = true }, { "Icon2", "2 months", can = true }, { "Icon3", "3 months" } }

test("rewards say what the game's colors said", function()
	local client, T = start()
	local w = client:rewards(ROWS)
	color(by(w, "1 month").Months.Text, GREEN); role(T, by(w, "2 months").Months.Text, "onNight"); role(T, by(w, "3 months").Months.Text, "onNightVariant")
	color(by(w, "2 months").Button.IconBorder, PURPLE); role(T, by(w, "3 months").Button.IconBorder, "nightLine")
	equal(by(w, "1 month").Button.CheckMark:IsShown(), true); equal(by(w, "2 months").Button.CheckMark:IsShown(), false)
	equal(w.Background.alpha, 0); equal(w.Watermark.alpha, 0)
	noErrors(client)
end)

test("rewards that are used again are not dressed twice", function()
	local client, T = start()
	local w = client:rewards(ROWS)
	local count = #client.widgets
	client:rewards({ { "Icon1", "1 month" }, { "Icon2", "2 months", claimed = true }, { "Icon3", "3 months", can = true } })
	equal(#client.widgets, count)
	role(T, by(w, "1 month").Months.Text, "onNightVariant"); color(by(w, "2 months").Months.Text, GREEN); role(T, by(w, "3 months").Months.Text, "onNight")
	color(by(w, "3 months").Button.IconBorder, PURPLE)
	noErrors(client)
end)

test("the window that measures its parts gets none of ours", function()
	local client, off = start(), start({ ["recruit.on"] = false })
	equal(#client:rewards(ROWS, 2).children, #off:rewards(ROWS, 2).children)
end)

test("the rail is as long as the tabs, and gone without them", function()
	local client = start()
	local w = client:rewards(ROWS, 3, 2)
	local r, top, bottom = rail(w)
	for t in w.rewardTabPool:EnumerateActive() do top, bottom = math.max(top or 0, t:GetTop()), math.min(bottom or 1e9, t:GetBottom()); equal(t.Tab.alpha, 0) end
	equal(r:IsShown(), true); near(r:GetTop(), top + 8, 0.01); near(r:GetBottom(), bottom - 8, 0.01)
	client:rewards(ROWS); equal(r:IsShown(), false)
	noErrors(client)
end)

test("a tab with a reward pulses as our ring", function()
	local client, T = start()
	local w = client:rewards(ROWS, 3, 2)
	T.Settings.Set("theme.color", "#AA3300"); T.Settings.Set("theme.seed", "custom")
	for t in w.rewardTabPool:EnumerateActive() do
		local glow = t.BorderGlow
		assert(glow.texture:find("Ring")); near(glow:GetWidth(), 52, 0.01); near(glow:GetHeight(), 32, 0.01)
		equal(glow.alpha, 0, "waits for the game's animation"); role(T, glow, "onNight")
	end
	noErrors(client)
end)

test("the link: white becomes ours, red stays, and the button follows", function()
	local client, T = start()
	local w = client:recruitment({ url = "https://example.test/abc", used = 1, uses = 4 })
	role(T, w.InfoText1, "onNight"); role(T, w.InfoText2, "onNight")
	assert(w.EditBox:GetRight() < w.GenerateOrCopyLinkButton:GetLeft())
	client:recruitment({ url = "https://example.test/abc", used = 4, uses = 4 })
	color(w.InfoText2, RED); equal(w.GenerateOrCopyLinkButton:IsEnabled(), false)
	client:recruitment(nil, true); color(w.InfoText1, RED)
	client:recruitment({ url = "https://example.test/abc", used = 0, uses = 4 }); role(T, w.InfoText1, "onNight")
	noErrors(client)
end)

test("with the option off the game keeps its look", function()
	local client = start({ ["recruit.on"] = false })
	local w = client:rewards(ROWS, 2)
	equal(w.Background.alpha, 1); equal(by(w, "1 month").Button.IconBorder.texture, "WhiteIconFrame")
	equal((client:recruitment(nil).Border:GetRegions()).alpha, 1)
	noErrors(client)
end)
