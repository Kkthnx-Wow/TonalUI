-- Gossip, quests, letters and books in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end

local function role(T, text, name, label)
	local r, g, b = T.Theme.Color(name)
	local r2, g2, b2 = text:GetTextColor()
	near(r2, r, 0.01, label); near(g2, g, 0.01, label); near(b2, b, 0.01, label)
end

local function color(text, r, g, b)
	local r2, g2, b2 = text:GetTextColor()
	near(r2, r, 0.01); near(g2, g, 0.01); near(b2, b, 0.01)
end

-- A part of ours on a frame: by its color role, or by a word in its picture.
local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end
local function picture(frame, word)
	for _, part in ipairs(frame.children) do
		if part.kind == "Texture" and not (frame.GetCheckedTexture and part == frame:GetCheckedTexture()) and tostring(part.texture):find(word) then return part end
	end
end

test("gossip: the window is dressed and every line is light", function()
	local client, T, env = start()
	local w = client:gossip("Hello, traveler.", { { "Make this inn your home" }, { "Old errand", faint = true } })
	for _, part in ipairs({ w.NineSlice, w.Bg, w.TopTileStreaks, w.Background, w.Inset.Bg, w.Inset.NineSlice, w.GreetingPanel.MaterialTopLeft }) do equal(part.alpha, 0) end
	equal(shape(w, "nightRaised") ~= nil, true)
	equal(w.TitleContainer.TitleText.justify, "LEFT")
	local rows = w.GreetingPanel.ScrollBox.rows
	role(T, rows[1].GreetingText, "onNight"); equal(rows[1].GreetingText.fixed, true)
	role(T, rows[3].words, "onNight"); role(T, rows[4].words, "onNightVariant")
	equal(rows[3].words.fixed, true)
	-- The same rows for someone else.
	client:gossip("Buy something!", { { "Old errand", faint = true }, { "Show me your goods" }, { "Goodbye" } })
	role(T, rows[3].words, "onNightVariant"); role(T, rows[4].words, "onNight"); role(T, rows[5].words, "onNight")
	-- The game changes its paper.
	w:UpdateTheme()
	role(T, rows[4].words, "onNight")
	noErrors(client)
end)

test("gossip: the title makes room for the friendship bar", function()
	local client = start()
	local w = client:gossip("Hello", {})
	local title = w.TitleContainer.TitleText
	local alone = title:GetTop()
	client:gossip("Hello", {}, true)
	equal(title:GetTop() > alone, true)
	equal(title:GetBottom() >= w.FriendshipStatusBar:GetTop(), true)
	client:gossip("Hello", {})
	near(title:GetTop(), alone, 0.01)
	noErrors(client)
end)

local ITEMS = { { "Sword", { 0, 0.44, 0.87 } }, { "Cloth", { 1, 1, 1 }, usable = false } }

test("quest: the page with the offer has light text, cards and quality rings", function()
	local client, T, env = start()
	local w = client:talkTo("Detail", { items = ITEMS, done = 2, spell = "Fire", title = true })
	for _, part in ipairs({ w.Bg, env.QuestFrameDetailPanel.Bg, env.QuestFrameDetailPanel.MaterialTopLeft, env.QuestFrameDetailPanel.SealMaterialBG }) do equal(part.alpha, 0) end
	equal(env.QuestFramePortrait.alpha ~= 0, true)
	role(T, env.QuestInfoTitleHeader, "onNight"); role(T, env.QuestInfoDescriptionText, "onNightVariant")
	local objectives = env.QuestInfoObjectivesFrame.Objectives
	role(T, objectives[1], "onNightVariant"); color(objectives[2], 0.5, 0.9, 0.5)
	local rewards = env.QuestInfoRewardsFrame
	local first = rewards.RewardButtons[1]
	equal(first.NameFrame.alpha, 0); equal(first.IconBorder.alpha, 0)
	equal(shape(first, "nightLine"):IsShown(), true)
	local ring = picture(first, "Ring")
	equal(ring:IsShown(), true); near(ring:GetVertexColor(), 0, 0.01); near(select(3, ring:GetVertexColor()), 0.87, 0.01)
	-- What cannot be used stays red.
	near(select(2, rewards.RewardButtons[2].Icon:GetVertexColor()), 0, 0.01)
	equal(rewards.TitleFrame.FrameLeft.alpha, 0)
	for button in rewards.spellRewardPool:EnumerateActive() do equal(shape(button, "nightLine"):IsShown(), true) end
	for header in rewards.spellHeaderPool:EnumerateActive() do role(T, header, "onNightVariant") end
	noErrors(client)
end)

test("quest: an item that arrives late gets its ring and stays without the game's pictures", function()
	local client, _, env = start()
	client:talkTo("Reward", { items = { { "Sword", { 0.64, 0.21, 0.93 }, late = true } } })
	local first = env.QuestInfoRewardsFrame.RewardButtons[1]
	equal(picture(first, "Ring"):IsShown(), false)
	client:lateItems()
	equal(picture(first, "Ring"):IsShown(), true)
	equal(first.NameFrame.alpha, 0); equal(first.IconBorder.alpha, 0)
	env.QuestInfoRewardsFrame.ItemHighlight:Show()
	equal(shape(env.QuestInfoRewardsFrame.ItemHighlight, "nightPrimary"):IsShown(), true)
	noErrors(client)
end)

-- What the quest log on the map gets must be what the game would show without us.
local function look(env)
	local seen, r = {}, env.QuestInfoRewardsFrame
	local function text(t) local a, b, c = t:GetTextColor(); seen[#seen + 1] = ("%s %.2f %.2f %.2f"):format(tostring(t.font), a, b, c) end
	for _, name in ipairs({ "QuestInfoTitleHeader", "QuestInfoDescriptionText", "QuestInfoObjectivesText", "QuestInfoQuestType", "QuestInfoRewardText" }) do text(env[name]) end
	for _, t in ipairs(env.QuestInfoObjectivesFrame.Objectives) do text(t) end
	text(r.Header); text(r.ItemReceiveText); text(r.XPFrame.ReceiveText)
	for _, b in ipairs({ r.RewardButtons[1], r.TitleFrame }) do
		text(b.Name)
		seen[#seen + 1] = tostring((b.NameFrame or b.FrameLeft).alpha or 1)
		seen[#seen + 1] = tostring(b.Icon.mask ~= nil)
	end
	return table.concat(seen, "\n")
end

test("quest: texts and rewards are given back when the window closes and when the log takes them", function()
	local data = { items = { ITEMS[1] }, title = true, done = 1 }
	local plain = start({ set = { ["talk.on"] = false, ["worldmap.on"] = false } })
	plain:talkTo("Detail", data); plain.env.QuestFrame:Hide(); plain:questLog()
	local want = look(plain.env)

	local client, T, env = start({ set = { ["worldmap.on"] = false } })
	-- The stand-in has the page open from the start, so the texts are ours until it closes.
	env.QuestFrame:Hide()
	env.QuestInfoTitleHeader:SetShadowOffset(1, -1)
	client:talkTo("Detail", data)
	equal(look(env) ~= want, true)
	equal((env.QuestInfoTitleHeader:GetShadowOffset()), 0, "no shadow on ours")
	env.QuestFrame:Hide()
	equal((env.QuestInfoTitleHeader:GetShadowOffset()), 1, "the game's shadow is back")
	client:questLog()
	equal(look(env), want)
	equal(shape(env.QuestInfoRewardsFrame.RewardButtons[1], "nightLine"):IsShown(), false)
	-- Once more, and now the log takes them while the window is open.
	client:talkTo("Reward", data)
	role(T, env.QuestInfoTitleHeader, "onNight")
	client:questLog()
	equal(look(env), want)
	-- Fills while the log shows them leave them alone.
	env.QuestInfo_ShowRewards()
	equal(look(env), want)
	noErrors(client)
end)

test("quest: with our quest log, the texts stay light when it takes them from the open window", function()
	local client, T, env = start()
	client:talkTo("Detail", { items = ITEMS })
	client:questLog()
	T.QuestTexts.Take("log", "onNight")
	role(T, env.QuestInfoTitleHeader, "onNight"); role(T, env.QuestInfoDescriptionText, "onNightVariant")
	-- Closing the quest window later does not take them from the log.
	env.QuestFrame:Hide()
	role(T, env.QuestInfoTitleHeader, "onNight")
	-- The large rewards are the game's again.
	equal(shape(env.QuestInfoRewardsFrame.RewardButtons[1], "nightLine"):IsShown(), false)
	-- And ours once more with the next quest.
	client:talkTo("Detail", { items = ITEMS })
	equal(shape(env.QuestInfoRewardsFrame.RewardButtons[1], "nightLine"):IsShown(), true)
	noErrors(client)
end)

test("quest: turning our quest log on counts only after a reload", function()
	local client, T, env = start({ set = { ["worldmap.on"] = false } })
	env.QuestFrame:Hide()
	client:questLog()
	local want = look(env)
	client:talkTo("Detail", {})
	T.Settings.Set("worldmap.on", true)
	client:questLog()
	equal(look(env), want)
	noErrors(client)
end)

test("quest: handing in and the greeting", function()
	local client, T, env = start()
	client:talkTo("Progress", { items = { { "Hide" } }, poor = true })
	role(T, env.QuestProgressTitleText, "onNight"); role(T, env.QuestProgressText, "onNightVariant"); role(T, env.QuestProgressRequiredMoneyText, "onNightVariant")
	equal(env.QuestProgressItem1.NameFrame.alpha, 0)
	-- Too little money stays red.
	near(env.QuestProgressRequiredMoneyFrame.GoldButton.words:GetTextColor(), 1, 0.01)
	client:talkTo("Greeting", { lines = { { "Wolves" }, { "Old errand", faint = true } } })
	role(T, env.GreetingText, "onNightVariant"); role(T, env.CurrentQuestsText, "onNight")
	local n = 0
	for line in env.QuestFrameGreetingPanel.titleButtonPool:EnumerateActive() do
		n = n + 1
		role(T, line.words, line.words.text == "Wolves" and "onNight" or "onNightVariant")
	end
	equal(n, 2)
	equal(env.QuestGreetingFrameHorizontalBreak.alpha, 0)
	noErrors(client)
end)

test("book: light text, with a line for the pages only when there are several", function()
	local client, T, env = start()
	local w = client:book(1, false)
	equal(env.ItemTextFramePageBg.alpha, 0); equal(env.ItemTextMaterialTopLeft.alpha, 0)
	equal(client.bookIcon.alpha ~= 0, true)
	local r = T.Theme.Color("onNight")
	for _, tag in ipairs({ "P", "H1", "H2", "H3" }) do near(env.ItemTextPageText.colors[tag][1], r, 0.01); equal(env.ItemTextPageText.fonts[tag][1], T.Media.Regular) end
	local title = w.TitleContainer.TitleText
	local alone = w:GetTop() - title:GetTop()
	client:book(1, true)
	equal(w:GetTop() - title:GetTop() < alone, true)
	client:book(2, false, true)
	equal(w:GetTop() - title:GetTop() < alone, true)
	equal(client.bookBorder.alpha, 0)
	noErrors(client)
end)

test("talk: switched off, the game's windows stay as they are", function()
	local client, _, env = start({ set = { ["talk.on"] = false } })
	local w = client:gossip("Hello", { { "Line" } })
	equal(w.NineSlice.alpha ~= 0, true)
	color(w.GreetingPanel.ScrollBox.rows[3].words, 0.18, 0.12, 0.06)
	client:talkTo("Detail", { items = ITEMS })
	color(env.QuestInfoDescriptionText, 0.18, 0.12, 0.06)
	equal(client:book(1).Bg.alpha ~= 0, true)
	noErrors(client)
end)
