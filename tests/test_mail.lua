-- The game's mail in our look.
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

local BLUE = { 0, 0.44, 0.87 }
local LETTERS = { { "Anna", "Your sword", "Sword", color = BLUE }, { "Berta", "Hello", "Letter", read = true, color = BLUE } }

test("mail: the inbox is dressed when the game loads it", function()
	local client, T, env = start()
	equal(env.MailFrame, nil)
	local w = client:mail(LETTERS)
	for _, part in ipairs({ w.NineSlice, w.Bg, w.Inset.Bg, env.InboxFrameBg }) do equal(part.alpha, 0) end
	equal(shape(env.MailItem1, "night"):IsShown(), true); equal(shape(env.MailItem3, "night"):IsShown(), false)
	role(T, env.MailItem1Sender, "nightPrimary"); role(T, env.MailItem1Subject, "onNight")
	role(T, env.MailItem2Sender, "onNightVariant"); role(T, env.MailItem2Subject, "onNightVariant")
	local ring = picture(env.MailItem1Button, "Ring")
	equal(ring:IsShown(), true); equal(env.MailItem1Button.IconBorder.alpha, 0); equal(env.MailItem1ButtonSlot.texture, nil)
	equal(env.MailItem2Button.Icon.gray, true)
	near(env.MailItem1:GetLeft() - w:GetLeft(), w:GetRight() - env.MailItem1:GetRight(), 0.6)
	-- Other colors do not turn a new letter into an old one.
	T.Fire("ThemeChanged"); T.Fire("ThemeChanged")
	role(T, env.MailItem1Sender, "nightPrimary"); role(T, env.MailItem2Sender, "onNightVariant")
	-- The next page.
	client:mail({ { "Clara", "Old", "Letter", read = true } })
	role(T, env.MailItem1Sender, "onNightVariant"); equal(shape(env.MailItem2, "night"):IsShown(), false)
	noErrors(client)
end)

test("mail: also when the game loaded it before us", function()
	local client = start({ mailLoaded = true })
	equal(client:mail(LETTERS).NineSlice.alpha, 0)
	noErrors(client)
end)

test("mail: the page to send, its fields, coins and choices", function()
	local client, T, env = start()
	local page = client:sendPage({})
	equal(env.SendMailHorizontalBarLeft.alpha, 0); equal(env.SendMailErrorCoin.alpha ~= 0, true)
	equal(env.SendStationeryBackgroundLeft.alpha, 0)
	role(T, env.SendMailBodyEditBox, "onNight"); role(T, env.SendMailNameEditBox, "onNight")
	for _, box in ipairs({ env.SendMailMoney.gold, env.SendMailMoney.silver, env.SendMailMoney.copper }) do
		equal(box.left.alpha, 0); equal(box.texture.alpha ~= 0, true)
		local ring = shape(box, "nightPrimary")
		equal(ring:IsShown(), false)
		box:SetFocus(); equal(ring:IsShown(), true)
		box:ClearFocus(); equal(ring:IsShown(), false)
	end
	local slot = page.SendMailAttachments[1]
	equal(picture(slot, "Ring"):IsShown(), false)
	client:sendPage({ { "Sword", BLUE } })
	equal(picture(slot, "Ring"):IsShown(), true); equal(slot.IconBorder.alpha, 0); equal(slot.item.mask ~= nil, true)
	client:sendPage({}); client:sendPage({ { "Shield", BLUE } })
	equal(slot.item.mask ~= nil, true)
	-- The chosen one of the two is marked.
	equal(shape(env.SendMailSendMoneyButton, "nightPrimary") ~= nil, true)
	env.SendMailRadioButton_OnClick(2)
	equal(shape(env.SendMailCODButton, "onNightVariant"), nil)
	equal(shape(env.SendMailSendMoneyButton, "onNightVariant") ~= nil, true)
	client:sendPage({})
	equal(shape(env.SendMailCODButton, "nightFaint") ~= nil, true)
	client.broke = true; env.SendMailFrame_Update()
	near(select(2, env.SendMailCostMoneyFrame.GoldButton.words:GetTextColor()), 0.1, 0.01)
	noErrors(client)
end)

test("mail: an open letter with items, money and a bill", function()
	local client, T, env = start()
	local w = client:openMail({ items = { { "Sword", BLUE } }, money = true })
	equal(w.NineSlice.alpha, 0); equal(env.OpenStationeryBackgroundLeft.alpha, 0); equal(env.OpenMailHorizontalBarLeft.alpha, 0)
	near(env.OpenMailBodyText.colors.P[1], (T.Theme.Color("onNight")), 0.01)
	equal(picture(w.OpenMailAttachments[1], "Ring"):IsShown(), true)
	role(T, env.OpenMailInvoicePurchaser, "onNight"); role(T, env.ConsortiumMailFrame.CrafterNote, "onNight")
	near(select(2, env.OpenMailHouseCutMoneyFrame.GoldButton.words:GetTextColor()), 0.1, 0.01)
	role(T, env.OpenMailAttachmentText, "onNight")
	client:openMail({})
	color(env.OpenMailAttachmentText, 0.5, 0.5, 0.5)
	noErrors(client)
end)

test("mail: switched off, the game's windows stay as they are", function()
	local client, _, env = start({ set = { ["mail.on"] = false } })
	equal(client:mail(LETTERS).NineSlice.alpha ~= 0, true)
	color(env.MailItem1Sender, 1, 0.82, 0)
	client:sendPage({}); client:openMail({})
	equal(env.OpenMailFrame.NineSlice.alpha ~= 0, true)
	noErrors(client)
end)
