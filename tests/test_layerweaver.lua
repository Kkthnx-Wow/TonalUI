-- LayerWeaver's window, small bar and minimap button in our look. Runs LayerWeaver's own files from the folder beside ours.
local Fake, W = require("fake"), require("fake_layerweaver")
if not W.there then
	print("  layerweaver: skipped, LayerWeaver is not in the folder beside ours")
	return
end

local function start(set, state)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local T = client:loadAll()
	local w = W.add(client, state or { layers = { { "A", "The Barrens" }, { "B", "The Barrens" }, { "D", "Durotar" } } })
	-- The bar is there before our look, the window comes later.
	w.lw.miniBarInit()
	client:event("PLAYER_LOGIN")
	w.lw.minimapInit()
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, w
end

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end
local function strip(card) for _, part in ipairs(card.children) do if part.role == "nightContainer" then return part end end end
local function wears(T, text, role)
	local r, g, b = T.Theme.Color(role)
	near(text.painted[1], r, 0.01, role .. " red"); near(text.painted[2], g, 0.01, role .. " green"); near(text.painted[3], b, 0.01, role .. " blue")
end

test("LayerWeaver's window gets a card, our signs and our font", function()
	local client, T, w = start()
	local p = w.panel()
	client:settle()
	equal(client.errors[1], nil, "errors")
	equal(p.NineSlice.alpha, 0); equal(p.PortraitContainer.portrait.alpha, 0)
	equal(glyph(p.PortraitContainer).icon, "layers"); equal(glyph(p.CloseButton).icon, "close")
	equal(glyph(p._tabLayers).icon, "layers"); equal(glyph(p._tabOptions).icon, "settings")
	assert(p._layerText.font:find("Medium"), "the name of the layer is Medium")
	assert(p._zoneText.font:find("TonalUI"), "our font")
	assert(p._hostText.fontSize >= 11, "smaller than any text of Material")
	near(p._capBar:GetTop() - p._capBar:GetHeight() / 2 - 7 - p._swapBtn:GetTop(), 8, 1, "above the swap button"); near(p._swapBtn:GetBottom() - p._hostBtn:GetTop(), 8, 0.1, "below it")
	wears(T, p._layerText, "nightPrimary"); wears(T, p._zoneText, "onNight"); wears(T, p._notice, "onNightVariant")
end)

test("the name of a dungeon keeps our font", function()
	local client, T, w = start()
	local p = w.panel()
	w.state.dungeon = "Razorfen Downs"; w.refresh()
	equal(p._layerText.text, "Razorfen Downs")
	assert(p._layerText.font:find("TonalUI"), "the game's font came back")
	wears(T, p._layerText, "onNightVariant")
	equal(client.errors[1], nil, "errors")
end)

test("only layers of this zone show the sign to swap, and yours is marked", function()
	local client, _, w = start()
	w.panel(); w.refresh()
	local cards = client.env.LayerWeaverPanel._layers._cards
	equal(glyph(cards[1]).shown, false); equal(strip(cards[1]).shown, true); equal(cards[1]._mark.alpha, 0)
	equal(glyph(cards[2]).shown, true); equal(strip(cards[2]).shown, false)
	equal(glyph(cards[3]).shown, false)
	equal(cards[2]._icon.alpha, 0, "the painted icon")
	client:click(cards[2])
	equal(w.calls[#w.calls - 1][1] == "requestSwap" or w.calls[#w.calls][1] == "requestSwap", true, "the click still asks")
end)

test("the swap button's sign says what it does", function()
	local _, _, w = start()
	local p = w.panel()
	for role, icon in pairs({ swap = "swap_horiz", stop = "hourglass_top", joining = "hourglass_top", leave = "logout" }) do
		w.state.role = role; w.refresh()
		equal(glyph(p._swapBtn).icon, icon, role)
		assert(glyph(p._swapBtn):GetRight() <= p._swapBtn.Text:GetLeft() + p._swapBtn.Text:GetWidth() / 2 - p._swapBtn.Text:GetStringWidth() / 2, "the sign lies on the words")
		local words, middle = p._swapBtn.Text, (p._swapBtn:GetLeft() + p._swapBtn:GetRight()) / 2
		near((glyph(p._swapBtn):GetLeft() + (words:GetLeft() + words:GetRight()) / 2 + words:GetStringWidth() / 2) / 2, middle, 1.5, "sign and words are not in the middle")
	end
end)

test("the small bar shows each state with a sign and its color", function()
	local client, T, w = start()
	local bar = client.env.LayerWeaverMiniBar
	equal(bar.NineSlice.alpha, 0)
	local sign = glyph(bar._actBtn)
	for _, case in ipairs({ { "swap", 5, "swap_horiz", "nightPrimary" }, { "swap", 0, "swap_horiz", "nightDanger" }, { "stop", 5, "hourglass_top", "nightYellow" }, { "leave", 0, "logout", "onNight" } }) do
		w.state.role, w.state.left = case[1], case[2]; w.refresh()
		equal(sign.icon, case[3]); wears(T, sign, case[4])
		equal(bar._actBtn._icon.alpha, 0); equal(w.pulse:IsPlaying(), false)
	end
	equal(client.errors[1], nil, "errors")
end)

test("a window that is older than our look is dressed as it stands", function()
	local client = Fake.new()
	client:loadAll()
	local w = W.add(client, { layers = { { "A", "The Barrens" }, { "B", "The Barrens" }, { "D", "Durotar" } } })
	local cards = w.panel()._layers._cards
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	equal(client.errors[1], nil, "errors")
	for i, here in ipairs({ true, false, false }) do equal(strip(cards[i]).shown, here, "card " .. i) end
	for i, sign in ipairs({ false, true, false }) do equal(glyph(cards[i]).shown, sign, "sign " .. i) end
end)

test("the options and the minimap button follow", function()
	local client, _, w = start()
	local p = w.panel()
	client:click(p._tabOptions)
	equal(p._options.shown, true)
	local box = p._options.controls[1]
	local step
	for _, control in ipairs(p._options.controls) do step = step or control.label and control end
	-- A box is 18 wide in the middle of its button, the pill has an edge of 2.
	near(step:GetRight() - 2, (box:GetLeft() + box:GetRight()) / 2 + 9, 0.1, "pills and boxes end together")
	equal(box.wash.alpha, 0); assert(box.Text.font:find("TonalUI"), "our font")
	equal(glyph(w.button).icon, "layers"); equal(w.button.icon.alpha, 0)
	equal(client.errors[1], nil, "errors")
end)

test("a new color of ours reaches LayerWeaver's texts at once", function()
	local _, T, w = start()
	local p = w.panel()
	T.Settings.Set("theme.color", "#B3261E"); T.Settings.Set("theme.seed", "custom")
	wears(T, p._layerText, "nightPrimary"); wears(T, p._layers._cards[1]._letter, "nightPrimary")
end)

test("LayerWeaver keeps its own look when ours is off, or when it is too old", function()
	local client, _, w = start({ ["layerweaver.on"] = false })
	local p = w.panel()
	equal(p.NineSlice.alpha, 1); equal(glyph(p.PortraitContainer), nil); equal(client.env.LayerWeaverMiniBar.NineSlice.alpha, 1)
	equal(client.errors[1], nil, "errors")

	client = Fake.new()
	client:loadAll()
	client.env.LayerWeaver = {}
	client:event("PLAYER_LOGIN"); client:event("PLAYER_ENTERING_WORLD"); client:settle()
	equal(client.errors[1], nil, "errors")
end)
