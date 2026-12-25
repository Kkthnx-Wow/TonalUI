-- The bonus roll, announcements and the lines beside the friends button in our look.
local Fake = require("fake")
local PURPLE, GREEN = { 0.64, 0.21, 0.93 }, { 0.1, 1, 0.1 }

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
local function role(T, part, name, what)
	local r, g, b = T.Theme.Color(name)
	near(part.painted[1], r, 0.01, what); near(part.painted[2], g, 0.01, what); near(part.painted[3], b, 0.01, what)
end
local function color(part, c, what) for i = 1, 3 do near(part.painted[i], c[i], 0.01, what) end end
-- Our card behind an announcement: the frame that holds a ring.
local function card(toast)
	for _, part in ipairs(toast.TitleTextMouseOverFrame.children) do if part.ring then return part end end
end
local function progress(frame)
	for _, part in ipairs(frame.children) do
		if part.activeShape then return part end
		local found = part.isFrame and progress(part)
		if found then return found end
	end
end

test("the bonus roll keeps its parts on our card, and nothing overlaps", function()
	local client, T, env = start()
	local f = client:bonus({ icon = "Icon1", spec = "Icon3", left = 90 })
	local p = f.PromptFrame
	for _, part in ipairs({ f.Background, f.IconBorder, f.SpecRing, f.RollingFrame.DieIcon, f.BlackBackgroundHoist.Background, p.Timer }) do equal(part.alpha, 0) end
	assert(p.InfoFrame:GetLeft() >= p.Icon:GetRight() + 8 - 0.01)
	assert(p.InfoFrame:GetRight() <= p.RollButton:GetLeft())
	near(p.PassButton:GetLeft() - p.RollButton:GetRight(), 4, 0.01)
	near(f:GetRight() - p.PassButton:GetRight(), 10, 0.01); near(f:GetRight() - f.CurrentCountFrame:GetRight(), 10, 0.01)
	local bar = progress(p)
	assert(bar:GetRight() <= f.CurrentCountFrame:GetLeft(), "bar beside the number")
	assert(bar:GetTop() <= p.Icon:GetBottom(), "bar below the icon")
	equal(bar.most, 180); equal(bar.value, 90)
	p.Timer:SetValue(30); equal(bar.value, 30)
	noErrors(client)
end)

test("the icon of an item loses its edge, the chest does not", function()
	local client = start()
	near(client:bonus({ icon = "Icon1" }).PromptFrame.Icon.cut, 0.84, 0.001)
	equal(client:bonus({ chest = true }).PromptFrame.Icon.cut, 1)
	noErrors(client)
end)

test("a roll that cannot be taken looks like it, and can be taken again", function()
	local client = start()
	local b = client:bonus({ chest = true }).PromptFrame.RollButton
	equal(b:GetNormalTexture().alpha, 1); equal(b:GetNormalTexture().texture, "UI-GroupLoot-Dice-Up")
	b:SetEnabled(false); near(b:GetNormalTexture().alpha, 0.38, 0.001)
	b:SetEnabled(true); equal(b:GetNormalTexture().alpha, 1)
	noErrors(client)
end)

test("what was won waits unseen, also when the colors change", function()
	local client, T = start()
	local f = client:bonus({ icon = "Icon1" })
	local final = f.RollingFrame.LootSpinnerFinalText
	equal(final.alpha, 0)
	T.Settings.Set("theme.color", "#AA3300"); T.Settings.Set("theme.seed", "custom")
	equal(final.alpha, 0); role(T, final, "onNight")
	client:bonusRolling(); client:bonusWon("You won!")
	equal(final.alpha, 1); equal(f.WhiteFade.texture, nil); equal(f.LootSpinnerBG:IsShown(), true)
	noErrors(client)
end)

test("an announcement gets a card around its words that the game does not measure", function()
	local client, T = start()
	local other = start({ ["toasts.on"] = false })
	local info = function() return { title = "Level 12", subtitle = "You've reached" } end
	local toast, m = client:announce("NormalTitleAndSubTitle", info())
	local plain = other:announce("NormalTitleAndSubTitle", info())
	equal(#toast.children, #plain.children, "children the game measures")
	local c = card(toast)
	near(toast.Title:GetLeft() - c:GetLeft(), 16, 0.01); near(c:GetTop() - toast.SubTitle:GetTop(), 16, 0.01); near(toast.Title:GetBottom() - c:GetBottom(), 16, 0.01)
	assert(c.level < toast.level)
	equal(m.BlackBG.alpha, 0); equal(m.GLine.alpha, 0); equal(m.GLine2.alpha, 0)
	role(T, toast.Title, "onNight"); role(T, toast.SubTitle, "onNight")
	equal(c.ring:IsShown(), false)
	noErrors(client)
end)

test("a toast that is used again is not dressed twice, and gets our font again", function()
	local client, T = start()
	local toast = client:announce("NormalTitleAndSubTitle", { title = "Level 12", subtitle = "You've reached" })
	local count = #client.widgets
	local again, m = client:announce("NormalTitleAndSubTitle", { title = "Level 13", subtitle = "You've reached", colorTint = { r = 0.3, g = 0.7, b = 1 } })
	equal(again, toast); equal(#client.widgets, count)
	assert(toast.Title.font:find("TonalUI", 1, true)); role(T, toast.Title, "onNight")
	-- The color of the game's lines says something, so our card shows it.
	equal(card(toast).ring:IsShown(), true); color(card(toast).ring, { 0.3, 0.7, 1 }); equal(m.GLine.alpha, 0)
	-- When another banner was in the way, the game sets its shadow only later.
	m:SetupBlackBGAtlas(); equal(m.BlackBG.alpha, 0)
	noErrors(client)
end)

test("quality and green keep the game's color, and our ring takes the first", function()
	local client = start()
	local rare = client:announce("NormalTextWithIconAndRarity", { title = "New appearance", subtitle = "Robe", iconFileID = "Icon1", quality = PURPLE, qualityString = "Epic" })
	color(rare.IconBorder, PURPLE); color(rare.RarityValue, PURPLE); assert(rare.IconBorder.texture:find("Ring"))
	client:announce("NormalTextWithIconAndRarity", { title = "New title", subtitle = "Robe", iconFileID = "Icon1" })
	equal(rare.IconBorder:IsShown(), false)
	color(client:announce("NormalTextWithIcon", { title = "Frost Nova", subtitle = "New", iconFileID = "Icon2" }).SubTitle, GREEN)
	noErrors(client)
end)

test("each kind of announcement keeps its words on the card", function()
	local client = start()
	for kind, d in pairs({ NormalSingleLine = {}, NormalBlockText = {}, NormalTextWithIcon = { iconFileID = "Icon1" }, LargeTextWithIcon = { iconFileID = "Icon1" }, NormalTextWithIconAndRarity = { iconFileID = "Icon1" },
		CapstoneUnlocked = { subIcon = "x" }, SingleLineWithIcon = { iconFileID = "Icon1" }, FlightpointDiscovered = {} }) do
		d.title, d.subtitle = "A title", "What it is about"
		local toast = client:announce(kind, d)
		local l, b, r, t = card(toast):rect()
		for _, part in ipairs({ toast.Title, toast.SubTitle or toast.Title, toast.Icon or toast.Title }) do
			local pl, pb, pr, pt = part:rect()
			assert(pl >= l and pr <= r and pb >= b and pt <= t, kind)
		end
	end
	noErrors(client)
end)

test("a line of instructions lies on the card, however long it is", function()
	for _, kind in ipairs({ "NormalTextWithIcon", "LargeTextWithIcon", "NormalTextWithIconAndRarity", "FlightpointDiscovered" }) do
		for _, long in ipairs({ 1, 5, 9 }) do
			local client, T = start()
			local toast = client:announce(kind, { title = "New dungeon", subtitle = "Ragefire Chasm", iconFileID = "Icon1", instructionText = ("Open your map now "):rep(long) })
			local line, c = toast.InstructionalText, card(toast)
			for _, side in ipairs({ { "GetLeft", -1 }, { "GetRight", 1 }, { "GetTop", 1 }, { "GetBottom", -1 } }) do
				local read, sign = side[1], side[2]
				assert((c[read](c) - line[read](line)) * sign >= 16 - 0.01, kind .. " " .. long .. " " .. read)
			end
			role(T, line, "onNight")
			-- The game's own places stay.
			local point, on, onPoint, x = line:GetPoint()
			equal(point, "TOP"); equal(on, kind == "NormalTextWithIconAndRarity" and toast.Title or toast.SubTitle); equal(onPoint, "BOTTOM"); equal(x, 0)
			noErrors(client)
			-- Without the line the card shrinks again.
			local tall = c:GetHeight()
			client:announce(kind, { title = "New dungeon", subtitle = "Ragefire Chasm", iconFileID = "Icon1" })
			-- By rarity the game lays the line over the other words, so there the height stays.
			assert(c:GetHeight() < tall or kind == "NormalTextWithIconAndRarity" and c:GetHeight() == tall, kind)
		end
	end
end)

test("a large announcement leaves no room for a line without words", function()
	local client = start()
	local d = { title = "New dungeon", subtitle = "Ragefire Chasm", iconFileID = "Icon1" }
	local toast = client:announce("LargeTextWithIcon", d)
	local c = card(toast)
	near(toast.SubTitle:GetBottom() - c:GetBottom(), 16, 0.01); near(c:GetRight() - toast:GetRight(), 16, 0.01)
	d.instructionText = "Look at your map"
	client:announce("LargeTextWithIcon", d)
	assert(c:GetBottom() < toast.InstructionalText:GetBottom())
	noErrors(client)
end)

test("announcements with pictures of their own keep them, and the game's ground comes back", function()
	local client = start()
	client:announce("NormalSingleLine", { title = "Talent point" })
	local toast, m = client:announce("ChallengeMode", { title = "Done", subtitle = "In time" })
	equal(card(toast), nil); equal(m.BlackBG.alpha, 0.6); equal(m.GLine.alpha, 1)
	assert(not toast.Title.font:find("TonalUI", 1, true))
	local normal = client:announce("NormalTitleAndSubTitle", { title = "Level", subtitle = "x" })
	client:announce("NormalTitleAndSubTitle", { title = "Win", subtitle = "x", custom = "plunderstorm-toast-finish-win" })
	equal(card(normal):IsShown(), false)
	client:announce("NormalTitleAndSubTitle", { title = "Level", subtitle = "x" })
	equal(card(normal):IsShown(), true)
	noErrors(client)
end)

test("the lines beside the friends button wait unseen, also when the colors change", function()
	local client, T, env = start()
	local t = env.QuickJoinToastButton.Toast
	equal(t.Background.alpha, 0); equal(t.Text.alpha, 0); equal(t.Line.texture, nil)
	T.Settings.Set("theme.color", "#AA3300"); T.Settings.Set("theme.seed", "custom")
	equal(t.Background.alpha, 0); equal(t.Text.alpha, 0)
	client:quickToast("Kess is looking for more")
	role(T, t.Background, "night"); role(T, t.Text, "onNight"); equal(t.Background.alpha, 1)
	near(t.Text:GetTop() + t.Text:GetBottom(), t.Background:GetTop() + t.Background:GetBottom(), 0.01)
	noErrors(client)
end)

test("in combat an announcement works, and with the option off all stays the game's", function()
	local client = start()
	client.combat = true
	assert(card(client:announce("NormalSingleLine", { title = "Level" })))
	noErrors(client)
	local off, _, env = start({ ["toasts.on"] = false })
	local toast, m = off:announce("NormalSingleLine", { title = "Level" })
	equal(card(toast), nil); equal(m.BlackBG.alpha, 0.6); equal(off:bonus({ icon = "Icon1" }).Background.alpha, 1)
	equal(env.QuickJoinToastButton.Toast.Line.texture, "quickjoin-toast-lines")
	noErrors(off)
end)
