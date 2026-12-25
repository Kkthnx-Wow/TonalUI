-- The bars with controller hints below windows and the chat, the stick on scroll bars, the skip button of films.
local Fake = require("fake")

-- options: pad, set (options of the addon), early = function(client) before the addon loads, hidden = true for a film that runs at login, combat = true for a login in a fight, before = function(env).
local function start(options)
	options = options or {}
	local saved = { ["pad.on"] = true }
	for key, value in pairs(options.set or {}) do saved[key] = value end
	local pad = options.pad or { icons = "Letters" }
	pad.scales = true
	local client = Fake.new({ gamepad = true, pad = pad, saved = { version = 1, profiles = { Default = saved } } })
	if options.before then options.before(client.env, client) end
	if options.early then options.early(client) end
	local T = client:loadAll()
	client.combat = options.combat or false
	if options.hidden then client.env.UIParent:Hide() end
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end
local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end
local function window(client, level)
	local w = client.env.CreateFrame("Frame", nil, client.env.UIParent)
	w:SetSize(400, 300); w:SetPoint("CENTER"); w:SetFrameLevel(level or 10)
	return w
end
local function some() return { { "PAD1", "Send" }, { "PAD3", "Chat Channels" }, { "PAD4", "Tab Settings", off = true }, { "PAD2", "Back" } } end
local function art(client, frame) return table.concat(client:hintArt(frame), ", ") end
local function role(T, part, name)
	local r, g, b = T.Theme.Color(name)
	near(part.painted[1], r, 0.01, name); near(part.painted[2], g, 0.01, name); near(part.painted[3], b, 0.01, name)
end
local function combat(client, on)
	client.combat = on
	client:event(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end

test("a hint bar made before us and one made after us lose the golden rim", function()
	local early
	local client, T = start({ early = function(client) early = client:hintBar(window(client), some()); early:Show() end })
	local late = client:hintBar(window(client), some()); late:Show()
	local chat = client:hintChat(); client.env.ChatFrame1:Show(); chat:Show()
	for name, bar in pairs({ early = early, late = late, chat = chat }) do
		equal(art(client, bar.legend), "", name)
		local card = T.Hints.Bar(bar.legend)
		equal(card:IsVisible(), true, name)
		local ground
		for _, part in ipairs(card.children) do if part.role == "night" then ground = part end end
		role(T, ground, "night")
		for i, hint in ipairs(card.hints) do
			equal(hint.words:GetText(), bar.prompts[i][2])
			role(T, hint.words, "onNight")
			near(hint.words:GetLeft(), hint.prompt.ControlDescText:GetLeft(), 0.01, "where the game has its words")
		end
		equal(#card.hints, 4)
	end
	noErrors(client)
end)

test("a sign and a word that come later are dressed too", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "PAD1", "Select" }, { "PADBACK", "Search", gone = true } }); bar:Show()
	equal(#T.Hints.Bar(bar.legend).hints, 1)
	bar.prompts[2].gone = false; bar.prompts[1][2] = "Open"; bar:Refresh()
	local hints = T.Hints.Bar(bar.legend).hints
	equal(#hints, 2); equal(hints[1].words:GetText(), "Open"); equal(hints[2].words:GetText(), "Search")
	equal(art(client, bar.legend), "")
	noErrors(client)
end)

test("a word that is not available is at 0.38 and comes back to 1", function()
	local client, T = start()
	local bar = client:hintBar(window(client), some()); bar:Show()
	local hint = T.Hints.Bar(bar.legend).hints[3]
	near(hint.words:GetAlpha(), 0.38, 0.001); near(hint.signs[1].words:GetAlpha(), 0.38, 0.001)
	bar.prompts[3].off, bar.prompts[1].off = nil, true; bar:Refresh()
	equal(hint.words:GetAlpha(), 1); equal(hint.signs[1].words:GetAlpha(), 1)
	near(T.Hints.Bar(bar.legend).hints[1].words:GetAlpha(), 0.38, 0.001)
	T.Settings.Set("theme.dark", not T.Settings.Get("theme.dark")); client:padDevice("Shapes")
	near(T.Hints.Bar(bar.legend).hints[1].signs[1].words:GetAlpha(), 0.38, 0.001, "after new colors and another controller")
	noErrors(client)
end)

test("the game measures the same bar with us and without us", function()
	local sizes = {}
	for i, on in ipairs({ true, false }) do
		local client = start({ set = { ["pad.on"] = on } })
		local list = some(); list[5] = { { "PADLSHOULDER", "PADRSHOULDER" }, "Page" }
		local bar = client:hintBar(window(client), list); bar:Show()
		local all = { bar.legend:GetWidth(), bar.legend:GetHeight(), bar.legend.promptContainerFrame:GetWidth() }
		for n = 1, 5 do local p = bar:Prompt(n); all[#all + 1] = p:GetWidth(); all[#all + 1] = p:GetLeft() end
		sizes[i] = table.concat(all, " ")
		noErrors(client)
	end
	equal(sizes[1], sizes[2])
end)

test("a bar without hints shows no card and no shadow", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "PAD1", "Select", gone = true } }); bar:Show()
	equal(T.Hints.Bar(bar.legend):IsShown(), false)
	bar.prompts[1].gone = false; bar:Refresh()
	equal(T.Hints.Bar(bar.legend):IsShown(), true)
	bar.prompts[1].gone = true; bar:Refresh()
	equal(T.Hints.Bar(bar.legend):IsShown(), false)
	noErrors(client)
end)

test("the signs say what is printed on each controller", function()
	local KEYS = { "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER", "PADLSTICK", "PADRSTICK", "PADLSTICKAXIS", "PADRSTICKAXIS", "PADBACK", "PADFORWARD", "CENTERBUTTON", "DIRPAD", "PAD1", "PAD2", "PADDUP" }
	local WANTED = {
		Letters = "LB RB LT RT L3 R3 LS RS content_copy menu home open_with A B arrow_upward",
		Shapes = "L1 R1 L2 R2 L3 R3 LS RS toolbar menu home open_with close circle arrow_upward",
		Reverse = "L R ZL ZR L3 R3 LS RS remove add home open_with B A arrow_upward",
	}
	local list = {}
	for i, key in ipairs(KEYS) do list[i] = { key, "Word" } end
	for _, order in ipairs({ "first", "last" }) do
		local client, T = start({ pad = { icons = "Letters", callbacks = order } })
		local bar = client:hintBar(window(client), list); bar:Show()
		for _, set in ipairs({ "Letters", "Shapes", "Reverse" }) do
			client:padDevice(set)
			local said = {}
			for i, hint in ipairs(T.Hints.Bar(bar.legend).hints) do
				local sign = hint.signs[1]
				said[i] = sign.words.icon or sign.words:GetText()
				assert(sign:GetWidth() <= 24.01, "wider than the game's sign: " .. said[i])
				assert(sign.words:GetStringWidth() <= sign:GetWidth(), "does not fit: " .. said[i])
			end
			equal(table.concat(said, " "), WANTED[set])
			equal(art(client, bar.legend), "", set)
		end
		noErrors(client)
	end
end)

test("sticks and the d-pad with only two ways show arrows, and two keys a slash", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "DIRPADVERTICAL", "A" }, { "DIRPADHORIZONTAL", "B" }, { "<right-stick-vertical>", "Zoom" }, { "<right-stick-horizontal>", "Rotate" }, { { "PADLSHOULDER", "PADRSHOULDER" }, "Page" } }); bar:Show()
	local hints = T.Hints.Bar(bar.legend).hints
	local ways = {}
	for i = 1, 4 do local s = hints[i].signs[1]; ways[i] = (s.words:GetText() or "") .. "|" .. s.first.icon .. "|" .. s.second.icon end
	equal(table.concat(ways, " "), "|keyboard_arrow_up|keyboard_arrow_down |chevron_left|chevron_right R|keyboard_arrow_up|keyboard_arrow_down R|chevron_left|chevron_right")
	equal(#hints[5].signs, 2); equal(hints[5].slashes[1]:GetText(), "/")
	near(select(2, hints[5].slashes[1]:rect()) + hints[5].slashes[1]:GetHeight() / 2, select(2, hints[5].signs[1]:GetCenter()), 0.01, "the slash stands between the signs")
	equal(art(client, bar.legend), "")
	noErrors(client)
end)

test("letters have their colors where the player wants them", function()
	local client, T = start({ set = { ["pad.colors"] = true } })
	local bar = client:hintBar(window(client), some()); bar:Show()
	local hints = T.Hints.Bar(bar.legend).hints
	role(T, hints[1].signs[1].words, "nightGreen"); role(T, hints[4].signs[1].words, "nightRed")
	T.Settings.Set("pad.colors", false)
	role(T, hints[1].signs[1].words, "onNight")
	noErrors(client)
end)

test("a bar in a window of another size draws its signs as large as the game's", function()
	local client, T = start()
	local w = window(client)
	local bar = client:hintBar(w, some()); bar:Show()
	local hint = T.Hints.Bar(bar.legend).hints[1]
	equal(hint.signs[1]:GetHeight(), 20)
	local before = hint.words.fontSize
	bar:Hide(); w:SetScale(1.5); bar:Show()
	equal(hint.signs[1]:GetHeight(), 30); near(hint.words.fontSize, before * 1.5, 0.01)
	noErrors(client)
end)

test("another size of the screen changes bars, the stick and the skip button", function()
	local client, T, env = start()
	local w = window(client)
	local bar = client:hintBar(w, some()); bar:Show()
	client:hintScroll(w)
	local card, skip = T.Hints.Bar(bar.legend), T.Hints.Skip(env.GamepadMovieSkipButton)
	local air = bar.legend:GetTop() - card:GetTop()
	equal(air, 4); equal(skip.sign:GetHeight(), 18)
	env.UIParent:SetScale(2); T.Settings.Set("size.scale", 1.4)
	equal(bar.legend:GetTop() - card:GetTop(), 6)
	equal(card.hints[1].signs[1]:GetHeight(), 40); equal(T.Hints.Scroll():GetHeight(), 48)
	env.MovieFrame:SetScale(2); T.Settings.Set("size.scale", 1.2)
	equal(skip.sign:GetHeight(), 36)
	noErrors(client)
end)

test("another resolution changes bars, the stick and the skip button at once", function()
	local client, T, env = start()
	local w = window(client)
	local bar = client:hintBar(w, { { "PAD1", "Send" }, { "PAD3", "Open", hold = 0.5 } }); bar:Show()
	client:hintScroll(w)
	local hints, words = T.Hints.Bar(bar.legend).hints, nil
	equal(hints[1].signs[1]:GetHeight(), 20); equal(T.Hints.Scroll():GetHeight(), 24)
	words = hints[1].words.fontSize
	client.height, client.width = 2160, 3840; client:event("DISPLAY_SIZE_CHANGED")
	equal(hints[1].signs[1]:GetHeight(), 40, "sign"); near(hints[1].words.fontSize, words * 2, 0.01, "words")
	equal(hints[2].signs[1].hold:GetHeight(), 48, "ring")
	equal(T.Hints.Scroll():GetHeight(), 48, "stick"); equal(T.Hints.Skip(env.GamepadMovieSkipButton).sign:GetHeight(), 36)
	bar:Refresh(); client:hintScroll(w)
	equal(hints[1].signs[1]:GetHeight(), 40); equal(T.Hints.Scroll():GetHeight(), 48)
	noErrors(client)
end)

-- The game shrinks the corners of a picture that is lower than two of them.
local function fits(card, high)
	local ground = card.ground
	assert(2 * (ground.slice + 1) * ground:GetScale() <= high + 0.01, "the corners of the ground are higher than the card")
	local texture, shadow = card.shadow.texture, card.shadow
	local tall = shadow:GetHeight() - card:GetHeight() + high
	assert(2 * texture.slice * texture:GetScale() <= tall + 0.01, "the corners of the shadow are higher than it")
end

test("the corners of a card fit into it, also with a large size of our interface", function()
	local client, T, env = start()
	local w = window(client)
	local bar = client:hintBar(w, some()); bar:Show()
	local card = T.Hints.Bar(bar.legend)
	equal((card.ground.slice + 1) * card.ground:GetScale(), 12, "Material's corner while there is room")
	fits(card, 36)
	env.UIParent:SetScale(0.9); T.Settings.Set("size.scale", 1.4)
	equal(T.dp(4), 6)
	fits(card, 44 * 0.9 - 12)
	-- The bags get smaller on a full screen, without a message.
	w:SetScale(0.8); bar:Refresh()
	fits(card, 44 * 0.72 - 12)
	w:SetScale(2); bar:Refresh()
	equal((card.ground.slice + 1) * card.ground:GetScale(), 17)
	noErrors(client)
end)

test("a button that has to be held gets a ring of ours and none of the game's pictures", function()
	local client, T = start()
	-- The X in the bags sells, uses or opens.
	local bar = client:hintBar(window(client), { { "PAD1", "Pick up" }, { "PAD3", "Sell" } }); bar:Show()
	local hints = T.Hints.Bar(bar.legend).hints
	local sign = hints[2].signs[1]
	equal(sign.hold:IsShown(), false)
	bar.prompts[2][2], bar.prompts[2].hold = "Open", 0.5; bar:Refresh()
	equal(sign.hold:IsVisible(), true); equal(hints[1].signs[1].hold:IsShown(), false)
	role(T, sign.hold.rest, "outline")
	equal(sign.hold:GetHeight(), 24); near(sign.hold:GetWidth(), 24, 0.01, "in the box of the game's sign")
	equal(art(client, bar.legend), "")
	bar.prompts[2].off = true; bar:Refresh()
	near(sign.hold:GetAlpha(), 0.38, 0.001)
	bar.prompts[2].off, bar.prompts[2].hold = nil, nil; bar:Refresh()
	equal(sign.hold:IsShown(), false)
	noErrors(client)
end)

test("the ring fills in the time of the game while the button is held", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "PAD3", "Open", hold = 0.5 }, { "PAD4", "Revoke", hold = 1 } }); bar:Show()
	local hints = T.Hints.Bar(bar.legend).hints
	local open, revoke = hints[1].signs[1].hold.fill, hints[2].signs[1].hold.fill
	equal(client:swept(open), nil)
	bar:Hold(1, true); client:update(0.25)
	near(client:swept(open), 0.5, 0.001); equal(client:swept(revoke), nil); equal(open.reverse, true, "it fills, it does not empty")
	near(open.swipeColor[1], (T.Theme.Color("nightPrimary")), 0.01)
	equal(art(client, bar.legend), "", "the glow of the game")
	bar:Hold(1, false)
	equal(client:swept(open), nil, "let go too early"); equal(bar.done, nil)
	-- The player moves on to another button of the window: the game gives the press up.
	bar:Hold(1, true); client:update(0.2); near(client:swept(open), 0.4, 0.001)
	bar:Refresh()
	equal(client:swept(open), nil, "given up")
	client:update(0.2); equal(client:swept(open), nil); bar:Hold(1, false)
	client:update(0.2); equal(bar.done, nil, "the action is not done")
	-- A bar that closes during the press and opens again.
	bar:Hold(1, true); client:update(0.1); bar:Hide(); bar:Show()
	equal(client:swept(open), nil, "opened again")
	bar:Hold(2, true); client:update(0.25)
	near(client:swept(revoke), 0.25, 0.001)
	client:update(0.76)
	equal(client:swept(revoke), nil); bar:Hold(2, false); equal(bar.done, "Revoke")
	equal(art(client, bar.legend), "", "the game leaves its glow at full strength")
	noErrors(client)
end)

test("holding works in a fight and with new colors and controllers", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "PAD3", "Open", hold = 0.5 } }); bar:Show()
	local fill = T.Hints.Bar(bar.legend).hints[1].signs[1].hold.fill
	combat(client, true)
	bar:Hold(1, true); client:update(0.1); near(client:swept(fill), 0.2, 0.001)
	client:padDevice("Shapes")
	near(client:swept(fill), 0.2, 0.001)
	assert(fill.swipe:find("Ring"), "the file of the ring")
	bar:Hold(1, false); equal(client:swept(fill), nil)
	local before = fill.swipeColor[1]
	T.Settings.Set("theme.color", "#AA3300"); T.Settings.Set("theme.seed", "custom"); client:settle()
	assert(math.abs(fill.swipeColor[1] - before) > 0.1, "another color")
	near(fill.swipeColor[1], (T.Theme.Color("nightPrimary")), 0.01)
	equal(client.madeInCombat, 0)
	noErrors(client)
end)

test("a hint that could not be dressed only holds up the card while it is shown", function()
	local client, T = start({ early = function(client)
		local w = window(client)
		client.broken = client:hintBar(w, some())
		client.broken.legend.promptFrames.PAD3.ControlDescText = nil
	end })
	local bar = client.broken
	local card, broken = T.Hints.Bar(bar.legend), bar:Prompt(2)
	equal(card.hints[2], false)
	broken.SetPromptText, broken.EnablePrompt, broken.GetWidth = function() end, function() end, function() return 60 end
	bar:Show(); equal(card:IsShown(), true)
	for i = 1, 4 do bar.prompts[i].gone = i ~= 2 end
	bar:Refresh(); equal(card:IsShown(), true, "it still has the game's look and our ground")
	bar.prompts[2].gone = true; bar:Refresh()
	equal(card:IsShown(), false)
end)

test("a bar that breaks later is reported once and does not stop the game", function()
	local client, T = start()
	local bar = client:hintBar(window(client), some()); bar:Show()
	local hint = T.Hints.Bar(bar.legend).hints[1]
	local set = hint.words.SetAlpha
	hint.words.SetAlpha = function() error("broken on purpose") end
	for _ = 1, 5 do bar:Refresh() end
	equal(#client.errors, 1)
	hint.words.SetAlpha = set
	bar.prompts[1][2] = "Later"; bar:Refresh()
	equal(hint.words:GetText(), "Later", "it goes on when it can")
end)

test("a sign whose width the game hides takes the width of its box", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "PADLSHOULDER", "Page" } }); bar:Show()
	local sign = T.Hints.Bar(bar.legend).hints[1].signs[1]
	function sign.words:GetStringWidth() return Fake.hide(12) end
	for _, part in ipairs({ sign, sign.hold, sign.hold.fill, T.Hints.Bar(bar.legend) }) do
		function part:GetWidth() return Fake.hide(12) end
		function part:GetHeight() return Fake.hide(12) end
	end
	client:padDevice("Shapes")
	equal(sign.width, 24); equal(sign.hold.width, 28)
	noErrors(client)
end)

local function button(client, parent, words)
	local b = client.windowButton(parent, nil, 130, 22)
	b:SetPoint("BOTTOM", 0, 20); b:SetText(words or "Apply")
	return b
end
-- The words of the button stand clear of our sign, and both are in it.
local function clear(T, b, icon)
	local sign = T.Hints.Sign(icon).sign
	local wide = (sign.hold or sign):GetWidth() / 2
	local middle = (sign:GetLeft() + sign:GetRight()) / 2
	-- An odd size of the game is rounded up to an even one.
	assert(middle + wide <= b.words:GetLeft() - (sign.hold and 4.49 or 2.49), "the sign touches the words")
	assert(middle - wide >= b:GetLeft() + 4.99 and b.words:GetRight() <= b:GetRight() - 4.99, ("%s: %.1f and %.1f of air"):format(b.words.text, middle - wide - b:GetLeft(), b:GetRight() - b.words:GetRight()))
end

test("signs on buttons are ours, made before us and after us", function()
	local early, b1
	local client, T, env = start({ early = function(client) b1 = button(client, window(client)); early = client.env.GamepadMode.AddGamepadIconToButton(b1, "PAD1") end })
	local b2 = button(client, window(client))
	local late = env.GamepadMode.AddGamepadIconToButton(b2, "PAD3", { isHoldAction = true })
	for _, one in ipairs({ { b1, early, "A" }, { b2, late, "X" } }) do
		local layer = T.Hints.Sign(one[2])
		equal(art(client, one[2]), "", one[3]); equal(layer.sign.words:GetText(), one[3]); equal(layer:IsVisible(), true)
		role(T, layer.sign.ground, "nightRaised"); clear(T, one[1], one[2])
	end
	equal(T.Hints.Sign(early).sign.hold, nil); assert(T.Hints.Sign(late).sign.hold)
	near(T.Hints.Sign(late).sign.hold:GetHeight(), 17, 1.01, "in the box of the game's sign")
	client:padDevice("Shapes")
	equal(T.Hints.Sign(late).sign.words.icon, "square"); equal(art(client, late), "")
	client.height, client.width = 2160, 3840; client:event("DISPLAY_SIZE_CHANGED")
	near(T.Hints.Sign(early).sign:GetHeight(), 28, 1.01, "twice as many pixels")
	-- The game hides its sign on a button without use, and ours goes with it.
	b2:SetEnabled(false); equal(T.Hints.Sign(late):IsVisible(), false)
	b2:SetEnabled(true); equal(T.Hints.Sign(late):IsVisible(), true)
	env.GamepadMode.SetGamepadIconShown(late, false); equal(T.Hints.Sign(late):IsVisible(), false)
	noErrors(client)
end)

test("the buttons of the game's other windows have room for our sign beside their words", function()
	local client, T, env = start()
	client:spellbook("talents"); client:professions("craft"); client:legacy("tree")
	local popup = client:popup({ text = "Leave the group?", buttons = { "Yes", "No" } })
	local ready = client:readyCheck("Seriane Vale")
	env.PlayerSpellsFrame:Show(); env.ProfessionsFrame:Show(); env.LegacySystemFrame:Show()
	local page = env.ProfessionsFrame.CraftingPage
	for name, one in pairs({
		talents = { env.PlayerSpellsFrame.TalentsFrame.ApplyButton, "PAD3", true, "Appliquer changements" },
		legacy = { env.LegacySystemFrame.TreePage.LegacyTreeTraitPanel.ApplyButton, "PAD3", true, "Применить изменения" },
		create = { page.CreateButton, "PAD3" }, all = { page.CreateAllButton, "PAD3", true },
		ready = { ready.YesButton, "PAD1" }, notReady = { ready.NoButton, "PAD2" },
		yes = { popup.ButtonContainer.Buttons[1], "PAD1" }, no = { popup.ButtonContainer.Buttons[2], "PAD2" },
	}) do
		local b = one[1]
		if one[4] then b:SetText(one[4]) end
		b:SetEnabled(true)
		-- The game has put them on its question already.
		local icon = one[1]:GetParent() == popup.ButtonContainer and client.popupIcons[popup][one[2]] or env.GamepadMode.AddGamepadIconToButton(b, one[2], { isHoldAction = one[3] })
		equal(art(client, icon), "", name); assert(T.Hints.Sign(icon), name)
		equal(T.Hints.Sign(icon).sign.hold ~= nil, one[3] or false, name)
		clear(T, b, icon)
	end
	noErrors(client)
end)

test("the player who keeps the game's signs also keeps those on buttons whose glow we hide", function()
	local client, T, env = start({ set = { ["pad.on"] = false } })
	local b = button(client, window(client))
	local icon = env.GamepadMode.AddGamepadIconToButton(b, "PAD3", { isHoldAction = true })
	T.Look.HideInside(b)
	assert(#client:hintArt(icon) > 0); equal(T.Hints.Sign(icon), nil)
end)

test("the signs beside search fields and their filters are ours, in every size", function()
	local client, T, env = start({ early = function(client) client:worldMap() end })
	client:spellbook("talents"); client:professions("craft"); client:legacy("tree")
	local crafts, legacy = env.ProfessionsFrame.CraftingPage.RecipeList, env.LegacySystemFrame
	for name, one in pairs({
		bags = { env.ContainerFrameCombinedBags.SearchBoxIcon, 18 }, quests = { env.QuestScrollFrame.GamepadSearchFocusIcon, 22 },
		spells = { env.PlayerSpellsFrame.SpellBookFrame.SearchBoxIcon, 22 }, talents = { env.PlayerSpellsFrame.TalentsFrame.SearchBoxIcon, 22 },
		crafts = { crafts.SearchBox.GamepadFocusIcon, 28 }, craftFilter = { crafts.FilterDropdown.GamepadFocusIcon, 28, true },
		challenges = { legacy.ChallengesPage.CategoryList.SearchBox.GamepadFocusIcon, 28 }, kinds = { legacy.ChallengesPage.CategoryList.FilterDropdown.GamepadFocusIcon, 28, true },
		tree = { legacy.TreePage.LegacyTreeTraitPanel.SearchBox.GamepadFocusIcon, 28 },
	}) do
		local icon, layer = one[1], T.Hints.Sign(one[1])
		assert(layer, name)
		equal(layer:IsShown() and icon:IsShown(), false, name .. " hides with the game's")
		icon:Show()
		equal(#client:hintArt(icon), 0, name)
		near(layer.sign:GetHeight(), one[2] * 20 / 24, 1.01, name)
		equal(layer.sign.words.icon, one[3] and "menu" or "content_copy", name)
	end
	-- Whoever makes the game's sign larger makes ours larger.
	local icon = env.ContainerFrameCombinedBags.SearchBoxIcon
	icon:SetSize(36, 36)
	T.Hints.Sign(icon):SetSize(36, 36)
	near(T.Hints.Sign(icon).sign:GetHeight(), 30, 1.01)
	noErrors(client)
end)

test("the ring on a button fills, and empties when the bar of its window gives the press up", function()
	local client, T, env = start()
	local w = window(client)
	local bar = client:hintBar(w, some()); bar:Show()
	local lone, other = window(client), client:hintBar(window(client), some()); other:Show()
	local function make(parent)
		local icon = env.GamepadMode.AddGamepadIconToButton(button(client, parent), "PAD3", { isHoldAction = true })
		return icon, T.Hints.Sign(icon).sign.hold.fill
	end
	local icon, fill = make(w)
	local alone, own = make(lone)
	icon:BeginHold(0.5); alone:BeginHold(0.5); client:update(0.25)
	near(client:swept(fill), 0.5, 0.001); equal(art(client, icon), "", "the glow of the game")
	other:Refresh(); near(client:swept(fill), 0.5, 0.001, "the bar of another window")
	bar:Refresh(); equal(client:swept(fill), nil, "given up"); near(client:swept(own), 0.5, 0.001, "no bar, so its timer goes on")
	alone:EndHold(); equal(client:swept(own), nil, "let go")
	noErrors(client)
end)

test("a filled button shows a ring at rest that stands out from it, also when it was filled after the sign", function()
	local client, T, env = start()
	local w = window(client)
	local b = button(client, w)
	local icon = env.GamepadMode.AddGamepadIconToButton(b, "PAD3", { isHoldAction = true })
	local rest = T.Hints.Sign(icon).sign.hold.rest
	role(T, rest, "outline"); equal(rest.alpha or 1, 1)
	w:Hide(); T.Look.Button(b, "nightPrimary", "night", 12); w:Show()
	role(T, rest, "night"); near(rest.alpha, 0.55, 0.001)
	T.Settings.Set("theme.dark", false); client:settle()
	role(T, rest, "night"); near(rest.alpha, 0.55, 0.001, "new colors leave it")
	noErrors(client)
end)

test("a button keeps its look without use when the game sets its scripts after us", function()
	local client, T, env = start({ pad = { icons = "Letters", bare = true } })
	local b = button(client, window(client))
	T.Look.Button(b, "nightPrimary", "night", 12)
	env.GamepadMode.AddGamepadIconToButton(b, "PAD1")
	local ground
	for _, part in ipairs(b.children) do if part.role == "nightPrimary" then ground = part end end
	b:SetEnabled(false); role(T, ground, "onNight")
	b:SetEnabled(true); role(T, ground, "nightPrimary")
	noErrors(client)
end)

test("a sign that comes to a button in a fight waits for its end", function()
	local client, T, env = start()
	local b = button(client, window(client))
	combat(client, true)
	local icon = env.GamepadMode.AddGamepadIconToButton(b, "PAD1", { isHoldAction = true })
	equal(client.madeInCombat, 0); equal(T.Hints.Sign(icon), nil); assert(#client:hintArt(icon) > 0)
	-- The game may refuse a little longer than the fight lasts.
	local restricted = true
	env.C_RestrictedActions.IsAddOnRestrictionActive = function() return restricted end
	combat(client, false)
	equal(T.Hints.Sign(icon), nil, "not yet")
	local second = env.GamepadMode.AddGamepadIconToButton(button(client, window(client)), "PAD2")
	equal(T.Hints.Sign(second), nil, "nor one that comes only now")
	restricted = false; client:update(0.6)
	assert(T.Hints.Sign(icon)); equal(art(client, icon), ""); assert(T.Hints.Sign(second))
	noErrors(client)
end)

test("in a fight nothing of ours is made, and a new bar is dressed when it ends", function()
	local client, T = start()
	local old = client:hintBar(window(client), { { "PAD1", "Select" }, { "PAD3", "Use", gone = true } }); old:Show()
	combat(client, true)
	old.prompts[1][2], old.prompts[1].off = "Take", true; old:Refresh()
	local hint = T.Hints.Bar(old.legend).hints[1]
	equal(hint.words:GetText(), "Take"); near(hint.words:GetAlpha(), 0.38, 0.001)
	local new = client:hintBar(window(client), some()); new:Show(); new:Refresh()
	old.prompts[2].gone = false; old:Refresh(); old:Refresh()
	old.prompts[1].gone = true; old:Refresh()
	equal(T.Hints.Bar(old.legend):IsShown(), true, "a new hint alone still has a ground")
	old.prompts[1].gone = nil; old:Refresh()
	client:padDevice("Shapes")
	equal(client.madeInCombat, 0); equal(T.Hints.Bar(new.legend), nil)
	assert(#client:hintArt(new.legend) > 0 and #client:hintArt(old:Prompt(2)) > 0, "the game's look stays readable until then")
	equal(client.errors[1], nil)
	combat(client, false)
	equal(#T.Hints.Bar(new.legend).hints, 4); equal(#T.Hints.Bar(old.legend).hints, 2)
	equal(art(client, new.legend) .. art(client, old.legend), "")
	new.prompts[1][2] = "Later"; new:Refresh()
	equal(T.Hints.Bar(new.legend).hints[1].words:GetText(), "Later")
	noErrors(client)
end)

test("a window that opens during login in a fight is dressed after it", function()
	local bar
	local client, T = start({ combat = true, early = function(client) bar = client:hintBar(window(client), some()); bar:Show() end })
	equal(T.Hints.Bar(bar.legend), nil)
	combat(client, false)
	equal(#T.Hints.Bar(bar.legend).hints, 4)
	equal(T.Hints.Scroll() ~= nil, true)
	noErrors(client)
end)

test("bars deep in windows and beside forbidden frames are found", function()
	local bar
	local client, T = start({ early = function(client)
		local w = window(client)
		local shut = window(client)
		function shut:IsForbidden() return true end
		function shut:GetChildren() error("a forbidden frame was read") end
		for _ = 1, 3 do w = client.env.CreateFrame("Frame", nil, w) end
		bar = client:hintBar(w, some()); bar:Show()
	end })
	equal(#T.Hints.Bar(bar.legend).hints, 4)
	noErrors(client)
end)

test("one part that fails does not take the others with it", function()
	local broken, whole
	local client, T = start({ early = function(client)
		broken = client:hintBar(window(client), some())
		broken.legend.promptFrames.PAD3.ControlDescText = nil
		whole = client:hintBar(window(client), some()); whole:Show()
	end })
	assert(#client.errors > 0, "it is reported")
	equal(#T.Hints.Bar(whole.legend).hints, 4)
	equal(T.Hints.Bar(broken.legend).hints[4].words:GetText(), "Back")
	equal(T.Hints.Scroll() ~= nil, true)
end)

test("without the bars there is still the stick, and without the stick the bars", function()
	local _, T = start({ before = function(env) env.InputPromptLegends = nil end })
	equal(T.Hints.Scroll() ~= nil, true)
	local bar
	_, T = start({ before = function(env) env.GamepadScrollBarHint = nil end, early = function(client) bar = client:hintBar(window(client), some()) end })
	equal(#T.Hints.Bar(bar.legend).hints, 4)
end)

test("the sign on a scroll bar shows our disc and no picture of the game", function()
	local client, T = start()
	local small, large = window(client), window(client)
	large:SetScale(2)
	local hint = client:hintScroll(small)
	local sign = T.Hints.Scroll()
	equal(art(client, hint), ""); equal(sign:IsVisible(), true)
	equal(sign.first.icon .. " " .. sign.second.icon, "keyboard_arrow_up keyboard_arrow_down")
	equal(sign:GetHeight(), 24); near(sign:GetWidth(), sign:GetHeight(), 0.01)
	-- It moves from one bar to the next while it is shown.
	client:hintScroll(large)
	equal(sign:GetHeight(), 48)
	equal(hint:GetWidth(), 32)
	noErrors(client)
end)

test("the skip button of both films shows our card, also in the first film of a new character", function()
	for name, options in pairs({ normal = {}, hidden = { hidden = true }, late = { pad = { late = true, icons = "Letters" } }, latest = { pad = { skips = "late", icons = "Letters" } } }) do
		local client, T, env = start(options)
		if name == "late" then client:padLoaded(); client:settle() end
		if name == "latest" then client:hintSkips(); client:settle() end
		for button, kind in pairs({ GamepadMovieSkipButton = "movie", GamepadCinematicSkipButton = "cinematic" }) do
			client:film(kind); client:update(0.02)
			local b, card = env[button], T.Hints.Skip(env[button])
			assert(card, name .. ": " .. button .. " " .. tostring(client.errors[1]))
			equal(card:IsVisible(), true); equal(b.icon1:GetTexture(), nil)
			role(T, b.text, "onNight")
			equal(card.sign.words.icon, "menu")
			assert(card:GetRight() > b.text:GetRight() and card:GetLeft() < card.sign:GetLeft(), "sign and words lie on the card")
			local wide = card:GetWidth()
			b.scripts.OnClick(b, "LeftButton", true); client:update(0.1)
			equal(b.text:GetText(), "Skip 4"); assert(card:GetWidth() > wide, "the card grows with the words")
			b.scripts.OnClick(b, "LeftButton", false)
		end
		noErrors(client)
	end
end)

test("a skip button that is made in a fight waits for its end", function()
	local client, T, env = start({ pad = { skips = "late", icons = "Letters" } })
	combat(client, true); client:hintSkips(); client:settle()
	equal(client.madeInCombat, 0); equal(T.Hints.Skip(env.GamepadMovieSkipButton), nil)
	combat(client, false)
	assert(T.Hints.Skip(env.GamepadMovieSkipButton) and T.Hints.Skip(env.GamepadCinematicSkipButton))
	noErrors(client)
end)

test("with a mouse, or switched off, nothing is hooked and nothing dressed", function()
	local function mouse(env) env.InputUtil.IsGamepadUIEnabled = function() return false end end
	for name, options in pairs({ option = { set = { ["pad.on"] = false } }, mouse = { before = mouse } }) do
		local bar, kept
		options.early = function(client)
			local env = client.env
			bar = client:hintBar(window(client), some()); bar:Show()
			kept = { env.InputPromptLegends.CreateInputLegend, bar.legend.RefreshWithPromptedBindings, env.GamepadScrollBarHint.SetOwner, env.GamepadMode.CreateHoldButtonWithTextFromTemplate, env.GamepadMode.AddGamepadIconToButton }
		end
		local client, T, env = start(options)
		local now = { env.InputPromptLegends.CreateInputLegend, bar.legend.RefreshWithPromptedBindings, env.GamepadScrollBarHint.SetOwner, env.GamepadMode.CreateHoldButtonWithTextFromTemplate, env.GamepadMode.AddGamepadIconToButton }
		for i = 1, 5 do equal(now[i], kept[i], name .. " " .. i) end
		equal(T.Hints.Bar(bar.legend), nil); equal(T.Hints.Scroll(), nil); equal(T.Hints.Skip(env.GamepadMovieSkipButton), nil)
		assert(#client:hintArt(bar.legend) > 0 and env.GamepadMovieSkipButton.icon1:GetTexture())
		noErrors(client)
	end
end)

test("words that the game hides from addons are shown and not read", function()
	local client, T = start()
	local bar = client:hintBar(window(client), { { "PAD1", "Select" } }); bar:Show()
	local text = bar:Prompt(1).ControlDescText.FontString
	function text:GetText() return Fake.hide("Secret") end
	bar:Refresh()
	equal(T.Hints.Bar(bar.legend).hints[1].words:GetText(), "Secret")
	noErrors(client)
end)

test("a refresh of a dressed bar makes no garbage", function()
	local client, T = start()
	local bar = client:hintBar(window(client), some()); bar:Show()
	local made, on, runs = 0, false, 0
	-- What the hook does besides, without the widgets of the stand-in.
	local card = T.Hints.Bar(bar.legend)
	for _, widget in ipairs(client.widgets) do
		for _, key in ipairs({ "SetText", "SetAlpha", "SetShown" }) do if widget[key] then rawset(widget, key, function() if on then runs = runs + 1 end end) end end
	end
	rawset(bar.legend.promptContainerFrame, "GetEffectiveScale", function() return 1 end)
	rawset(card, "GetEffectiveScale", function() return 1 end)
	local compiled = jit and jit.status()
	if compiled then jit.off(); jit.flush() end
	card:Follow()
	collectgarbage("collect"); collectgarbage("stop")
	on = true
	local before = collectgarbage("count")
	for _ = 1, 50 do card:Follow() end
	made = collectgarbage("count") - before
	on = false
	collectgarbage("restart")
	if compiled then jit.on() end
	assert(runs > 200, "it ran"); equal(made * 1024, 0, "bytes")
end)
