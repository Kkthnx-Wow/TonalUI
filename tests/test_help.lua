-- The help window, the note from support and the bubble of a help button in our look.
local Fake = require("fake")

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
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

local function glyph(frame) for _, part in ipairs(frame.children) do if part.kind == "FontString" and part.icon then return part end end end

test("the help window gets a card and the web page stays where it was", function()
	local client = start()
	local w = client:help()
	client:settle()
	equal(w.NineSlice.alpha, 0); equal(w.Bg.alpha, 0); equal(w.Browser.BrowserInset.NineSlice.alpha, 0)
	equal(glyph(w.CloseButton).icon, "close")
	near(w.Browser:GetLeft() - w:GetLeft(), 7, 0.01, "left"); near(w:GetTop() - w.Browser:GetTop(), 22, 0.01, "top")
	equal(w.Browser.page.alpha or 1, 1)
	equal(w.CloseButton:GetBottom() >= w.Browser:GetTop(), true, "the button is above the page")
	noErrors(client)
end)

test("the note from support keeps its icon and the size of its button", function()
	local client, T, env = start()
	local card = client:ticket("You have a response", "Click to read it")
	client:settle()
	equal(card.NineSlice.alpha, 0); equal(env.TicketStatusFrameIcon.alpha or 1, 1)
	near(card:GetWidth(), 206, 0.01, "width")
	local bar = env.TonalUIStatusBar
	assert(env.TicketStatusFrame:GetTop() * T.Bars.Scaled(env.TicketStatusFrame) <= bar:GetBottom(), "on the status bar")
	near(env.TicketStatusFrame:GetLeft() * T.Bars.Scaled(env.TicketStatusFrame), T.dp(8), 0.5, "at the left edge")
	for _, part in ipairs(card.children) do
		if part ~= card.NineSlice and part.GetFrameLevel and part.kind == "Frame" then
			equal(part:GetFrameLevel() < env.TicketStatusFrame:GetFrameLevel(), true, "the card lies below the words")
		end
	end
	noErrors(client)
end)

test("the bubble shows one tail of ours and none of the game's", function()
	local client, T = start()
	local tip = client:helpBubble("Click here")
	client:settle()
	equal(tip.ArrowRIGHT.alpha, 0); equal(tip.ArrowGlowRIGHT.alpha, 0)
	local tails, widgets = 0, #client.widgets
	for _, part in ipairs(tip.children) do if part.texture == T.Media.Tail then tails = tails + 1; equal(part:GetRight() <= tip:GetLeft() + 1.01, true, "beside the bubble") end end
	equal(tails, 1)
	client:helpBubble("Another one, longer than the first and on several lines of text so that it grows")
	equal(#client.widgets, widgets)
	noErrors(client)
end)

test("switched off, all of it stays the game's", function()
	local client = start({ ["help.on"] = false })
	local w = client:help()
	local tip, card = client:helpBubble("Click here"), client:ticket("You have a response", "")
	equal(w.NineSlice.alpha or 1, 1); equal(w.Bg.alpha or 1, 1); equal(glyph(w.CloseButton), nil)
	equal(tip.BG.texture, "Color"); equal(card.NineSlice.alpha or 1, 1)
	noErrors(client)
end)
