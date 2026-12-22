--[[-----------------------------------------------------------------------------
	The game's mail: the inbox, the page to send a letter, and the window with an open one.
	The game loads them on its own, fills the rows and slots and sends the letters. Letters were
	written in dark ink on paper, so their text becomes light, and the paper goes.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Controls, Look, Media, Theme, Talk = T.HUD, T.Bars, T.Controls, T.Look, T.Media, T.Theme, T.Talk
local ipairs, pairs, unpack, hooksecurefunc, CreateFrame = ipairs, pairs, unpack, hooksecurefunc, CreateFrame

local LINE = "Interface\\Buttons\\WHITE8X8"
-- In the units of the window. PAPER: where a letter begins. FOOT: the row of buttons below it.
-- RULE: a line from side to side of the panel.
local RULE = 322
local PAPER, FOOT, INBOX_TOP, INBOX_FOOT, ROWS = 80, 30, 62, 38, 7
-- A field, its line while you write, and the game's round button with the dot in it.
local FIELD, RADIO, DOT = 4, 16, 8
-- Letters that were read keep the game's gray icon. Gold senders are new ones.
local READ = 0.8

-- ---------------------------------------------------------------------------
-- Parts
-- ---------------------------------------------------------------------------

local function paintLine(line)
	line:SetVertexColor(Theme.Color("nightLine"))
end

-- A line where the game draws a bar, which it moves up and down with what lies below.
local function divide(bar, frame, width)
	bar:SetAlpha(0)
	local line = frame:CreateTexture(nil, "ARTWORK")
	line:SetTexture(LINE)
	line:SetPoint("CENTER", bar, "LEFT", 6 + width / 2, 0)
	line:SetSize(width, 1)
	Theme.Bind(line, paintLine)
end

-- Fields. The game's border stays where it is and only gives the size, because the game makes
-- some fields wider in other languages. The coin inside a field for money is ours.
local function dressField(box, left, right, role)
	left:SetAlpha(0)
	right:SetAlpha(0)
	_G[box:GetName() .. "Middle"]:SetAlpha(0)
	for _, region in ipairs({ box:GetRegions() }) do
		if region:IsObjectType("FontString") then
			Look.Words(region, "onNightVariant")
		end
	end
	local spot = CreateFrame("Frame", nil, box)
	spot:SetPoint("TOPLEFT", left, "TOPLEFT")
	spot:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT")
	Look.Shape(box, role, FIELD):SetAllPoints(spot)
	Look.FocusRing(box, FIELD, spot)
	Look.Words(box, "onNight")
end

-- One of two choices: a ring, with a dot in the chosen one.
local radios = {}

local function refreshRadio(button)
	local role = not button:IsEnabled() and "nightFaint" or button:GetChecked() and "nightPrimary" or "onNightVariant"
	Controls.Paint(radios[button], role)
end

local function dressRadio(button)
	button:GetNormalTexture():SetAlpha(0)
	local ring = Look.Shape(button, "onNightVariant", RADIO / 2, "ARTWORK")
	Media.Ring(ring, RADIO / 2, 2)
	radios[button] = ring
	local dot = button:GetCheckedTexture()
	Look.Reuse(dot, "nightPrimary", DOT / 2, button)
	Look.Place(dot, DOT, DOT, button)
	Look.Relight(button:GetHighlightTexture(), RADIO / 2, button)
	Look.Face(button.text)
	Look.Calm(button.text)
	button:HookScript("OnEnable", refreshRadio)
	button:HookScript("OnDisable", refreshRadio)
	refreshRadio(button)
end

-- Slots that are no item buttons of the game: the letters in the inbox and what you send.
local borders = {}

local function dressSlot(button, count)
	for _, region in ipairs({ button:GetRegions() }) do
		if region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
			-- The game colors one of them for new letters, which would bring it back.
			region:SetTexture(nil)
		end
	end
	Bars.Hover(button)
	local _, size = count:GetFont()
	if size and size > 0 then
		Media.Font(count, Media.Medium, size, "OUTLINE")
	end
	local ring = button:CreateTexture(nil, "OVERLAY", nil, 3)
	ring:SetAllPoints(button)
	Bars.Ring(ring, button:GetWidth(), Talk.RING)
	borders[button] = ring
end

local function refreshSlot(button)
	local border, ring = button.IconBorder, borders[button]
	ring:SetShown(border:IsShown())
	local r, g, b = border:GetVertexColor()
	ring:SetVertexColor(r, g, b)
	border:SetAlpha(0)
end

-- ---------------------------------------------------------------------------
-- Inbox
-- ---------------------------------------------------------------------------

local letters = {}

local function dressLetter(i)
	local name = "MailItem" .. i
	local row, button = _G[name], _G[name .. "Button"]
	Look.Hide(row)
	local spot = CreateFrame("Frame", nil, row)
	spot:SetPoint("TOPLEFT", 0, -1)
	spot:SetPoint("BOTTOMRIGHT", 0, 1)
	local letter = {
		button = button,
		sender = _G[name .. "Sender"],
		subject = _G[name .. "Subject"],
		time = _G[name .. "ExpireTime"],
		card = Look.Shape(row, "night", Talk.CARD, "BACKGROUND", 1),
	}
	letter.card:SetAllPoints(spot)
	Look.Face(letter.sender, true)
	Look.Face(letter.subject)
	Talk.Texts("onNight", name .. "ButtonCOD")
	dressSlot(button, _G[name .. "ButtonCount"])
	Look.Picture(button.Icon, button)
	-- The letter that is open beside the window.
	local open = button:GetCheckedTexture()
	Look.Reuse(open, "nightPrimary", Talk.CARD, button)
	Bars.Ring(open, button:GetWidth(), Talk.RING)
	letters[i] = letter
end

local function paintLetter(letter)
	letter.sender:SetTextColor(Theme.Color(letter.read and "onNightVariant" or "nightPrimary"))
	letter.subject:SetTextColor(Theme.Color(letter.read and "onNightVariant" or "onNight"))
end

-- Only right after the game has filled the rows: its color says which letters were read.
local function refreshInbox()
	for _, letter in ipairs(letters) do
		local shown = letter.button:IsShown()
		letter.card:SetShown(shown)
		if shown then
			letter.read = letter.sender:GetTextColor() < READ
			paintLetter(letter)
			refreshSlot(letter.button)
			-- The game makes this text when it first sets it. Its colors warn, so they stay.
			local time = not letter.faced and letter.time:GetFontString()
			if time then
				letter.faced = true
				Look.Face(time)
			end
		end
	end
end

local function dressInbox()
	local inbox = _G.InboxFrame
	Look.Hide(inbox)
	Talk.Panel(inbox, T.Character.EDGE, -INBOX_TOP, -T.Character.EDGE, INBOX_FOOT)
	for i = 1, ROWS do
		dressLetter(i)
	end
	-- In the middle of the panel. The page has no width yet when the game has just loaded it, so
	-- nothing is measured here.
	local first = _G.MailItem1
	first:ClearAllPoints()
	first:SetPoint("TOP", 0, -69)

	Talk.Pager(inbox.PrevPageButton, inbox.NextPageButton)
	inbox.PrevPageButton:ClearAllPoints()
	inbox.PrevPageButton:SetPoint("BOTTOMLEFT", 10, 3)
	inbox.NextPageButton:ClearAllPoints()
	inbox.NextPageButton:SetPoint("BOTTOMRIGHT", -10, 3)
	Talk.Side(inbox.OpenAllMail)
	inbox.OpenAllMail:ClearAllPoints()
	inbox.OpenAllMail:SetPoint("CENTER", inbox, "BOTTOM", 0, 19)
	-- Red, because letters are waiting that do not fit.
	Look.Face(_G.InboxTooMuchMailText)
	Look.Calm(_G.InboxTooMuchMailText)

	hooksecurefunc(inbox, "Update", refreshInbox)
	T.Listen("ThemeChanged", function()
		for _, letter in ipairs(letters) do
			paintLetter(letter)
		end
	end)
	refreshInbox()
end

-- ---------------------------------------------------------------------------
-- Sending
-- ---------------------------------------------------------------------------

-- What is sent is the normal picture of its slot, which the game makes and takes away.
local masks, masked = {}, setmetatable({}, { __mode = "k" })

local function refreshSend()
	for button, mask in pairs(masks) do
		local picture = button:GetNormalTexture()
		if picture then
			picture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			if not masked[picture] then
				masked[picture] = true
				picture:AddMaskTexture(mask)
			end
		end
		refreshSlot(button)
	end
	Look.Calm(_G.SendMailCODButton.text)
end

local function paintTile(tile)
	tile:SetVertexColor(Theme.Color("nightLine"))
end

local function dressSend()
	local page = _G.SendMailFrame
	-- Each bar has a second half without a name. The coin beside the warning stays.
	Look.Hide(page, _G.SendMailErrorCoin)
	T.Coins.Set(_G.SendMailErrorCoin, "gold")
	divide(_G.SendMailHorizontalBarLeft, page, RULE)
	divide(_G.SendMailHorizontalBarLeft2, page, RULE)
	Talk.Panel(page, T.Character.EDGE, -PAPER, -T.Character.EDGE, FOOT)
	Look.Hide(_G.SendMailScrollFrame)
	Look.ScrollBar(_G.SendMailScrollFrame.ScrollBar)
	Look.Words(_G.SendMailBodyEditBox, "onNight")
	for _, name in ipairs({ "SendMailNameEditBox", "SendMailSubjectEditBox" }) do
		dressField(_G[name], _G[name .. "Left"], _G[name .. "Right"], "nightRaised")
	end
	local money = _G.SendMailMoney
	for _, box in ipairs({ money.gold, money.silver, money.copper }) do
		dressField(box, box.left, box.right, "night")
	end
	for _, which in ipairs({ "gold", "silver", "copper" }) do
		T.Coins.Set(money[which].texture, which)
	end

	for _, button in ipairs(page.SendMailAttachments) do
		dressSlot(button, button.Count)
		local tile = button:CreateTexture(nil, "BACKGROUND", nil, -1)
		tile:SetAllPoints(button)
		tile:SetTexture(Media.IconShape)
		Theme.Bind(tile, paintTile)
		-- Without a picture yet, so the mask waits for it.
		local mask = button:CreateMaskTexture()
		mask:SetAllPoints(button)
		mask:SetTexture(Media.IconShape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		masks[button] = mask
	end

	local cost = _G.SendMailCostMoneyFrame
	for _, region in ipairs({ cost:GetRegions() }) do
		if region:IsObjectType("FontString") then
			Look.Words(region, "onNightVariant")
		end
	end
	Talk.Coins(cost)
	Talk.Coins(_G.SendMailMoneyFrame)
	Talk.Texts("onNightVariant", "SendMailMoneyText")
	Look.Hide(_G.SendMailMoneyInset)
	_G.SendMailMoneyInset.NineSlice:SetAlpha(0)
	Look.Hide(_G.SendMailMoneyBg)
	dressRadio(_G.SendMailSendMoneyButton)
	dressRadio(_G.SendMailCODButton)
	-- The game's gold frame was below the amount. On the panel it needs room there, and so do the
	-- two rings between them.
	_G.SendMailMoneyButton:ClearAllPoints()
	_G.SendMailMoneyButton:SetPoint("BOTTOMLEFT", 15, 41)
	_G.SendMailCODButton:ClearAllPoints()
	_G.SendMailCODButton:SetPoint("TOPLEFT", _G.SendMailSendMoneyButton, "BOTTOMLEFT", 0, -2)
	hooksecurefunc("SendMailRadioButton_OnClick", function()
		refreshRadio(_G.SendMailSendMoneyButton)
		refreshRadio(_G.SendMailCODButton)
	end)

	Talk.Main(_G.SendMailMailButton)
	Talk.Side(_G.SendMailCancelButton)
	_G.SendMailMailButton:ClearAllPoints()
	_G.SendMailMailButton:SetPoint("RIGHT", _G.SendMailCancelButton, "LEFT", -4, 0)
	hooksecurefunc("SendMailFrame_Update", refreshSend)
	refreshSend()
end

-- ---------------------------------------------------------------------------
-- An open letter
-- ---------------------------------------------------------------------------

local INVOICE = { "OpenMailInvoiceItemLabel", "OpenMailInvoicePurchaser", "OpenMailInvoiceSalePrice", "OpenMailInvoiceDeposit", "OpenMailInvoiceHouseCut",
	"OpenMailInvoiceAmountReceived", "OpenMailInvoiceNotYetSent", "OpenMailInvoiceMoneyDelay" }
local AMOUNTS = { "OpenMailTransactionAmountMoneyFrame", "OpenMailDepositMoneyFrame", "OpenMailHouseCutMoneyFrame", "OpenMailSalePriceMoneyFrame" }
local ORDER = { "OpeningText", "CrafterText", "CommissionReceived", "CrafterNote", "ConsortiumNote" }

local contents = {}

local function refreshOpen()
	for _, button in ipairs(contents) do
		if button:IsShown() then
			Look.RefreshItem(button)
		end
	end
	Look.Calm(_G.OpenMailAttachmentText)
end

-- Bills of the auction house, and letters about work that was ordered.
local function dressBills()
	Talk.Texts("onNight", unpack(INVOICE))
	for _, name in ipairs(AMOUNTS) do
		local money = _G[name]
		for _, region in ipairs({ money:GetRegions() }) do
			if region:IsObjectType("FontString") then
				Look.Words(region, "onNightVariant")
			end
		end
		Talk.Coins(money)
	end
	local sum = _G.OpenMailArithmeticLine
	sum:SetAlpha(0)
	local line = _G.OpenMailInvoiceFrame:CreateTexture(nil, "ARTWORK")
	line:SetTexture(LINE)
	line:SetPoint("CENTER", sum, "CENTER")
	line:SetSize(228, 1)
	Theme.Bind(line, paintLine)

	local order = _G.ConsortiumMailFrame
	for _, key in ipairs(ORDER) do
		Look.Words(order[key], "onNight")
	end
	Look.Words(order.CommissionPaidDisplay.CommissionPaidText, "onNight")
end

local function dressOpen()
	local window = _G.OpenMailFrame
	Talk.Window(window, Talk.ABOVE)
	Talk.Panel(window, T.Character.EDGE, -PAPER, -T.Character.EDGE, FOOT)
	divide(_G.OpenMailHorizontalBarLeft, window, RULE)
	Talk.Texts("onNightVariant", "OpenMailSenderLabel", "OpenMailSubjectLabel")
	Talk.Texts("onNight", "OpenMailSubject")
	Look.Words(_G.OpenMailSender.Name, "onNight")
	Look.Face(_G.OpenMailAttachmentText)

	Look.Hide(_G.OpenMailScrollFrame)
	Look.ScrollBar(_G.OpenMailScrollFrame.ScrollBar)
	Talk.Page(_G.OpenMailBodyText)
	T.SafeCall(dressBills)

	for _, button in ipairs(window.OpenMailAttachments) do
		contents[#contents + 1] = button
	end
	contents[#contents + 1] = _G.OpenMailLetterButton
	contents[#contents + 1] = _G.OpenMailMoneyButton
	for _, button in ipairs(contents) do
		Look.Item(button)
	end

	-- The game puts the three buttons side to side. Round ones need a little room.
	Talk.Main(window.ReplyButton)
	for _, button in ipairs({ window.DeleteButton, window.CancelButton, window.ReportSpamButton }) do
		Talk.Side(button)
	end
	window.DeleteButton:ClearAllPoints()
	window.DeleteButton:SetPoint("RIGHT", window.CancelButton, "LEFT", -4, 0)
	window.ReplyButton:ClearAllPoints()
	window.ReplyButton:SetPoint("RIGHT", window.DeleteButton, "LEFT", -4, 0)
	hooksecurefunc(window, "Update", refreshOpen)
end

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local function dressWindow()
	local window = _G.MailFrame
	Talk.Window(window, Talk.ABOVE)
	Look.Face(window.trialError)
	Look.Calm(window.trialError)
	Talk.Tabs(window, { _G.MailFrameTab1, _G.MailFrameTab2 })
end

local function dress()
	-- Each page on its own: one that the game changes leaves the others alone.
	T.SafeCall(dressWindow)
	T.SafeCall(dressInbox)
	T.SafeCall(dressSend)
	T.SafeCall(dressOpen)
end

HUD.Part(function()
	if not (T.Settings.Get("mail.on") and T.Character) then
		return
	end
	if _G.MailFrame then
		dress()
	else
		EventUtil.ContinueOnAddOnLoaded("Blizzard_MailFrame", dress)
	end
end)
