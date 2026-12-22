-- The game's mail, built like Blizzard_MailFrame. It loads with the first mailbox, or at once with options.mailLoaded.
-- client:mail(letters): letters = { { sender, subject, icon, read, color, count, cod } }. client:sendPage(items), items[i] = { icon, color }.
-- client:openMail(data): data = { items = { { icon, color } }, money, invoice }.
return function(Fake, client, env, options)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words

	local waiting = {}
	local wait = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_MailFrame" then return wait(name, fn) end
		if env.MailFrame then fn() else waiting[#waiting + 1] = fn end
	end
	-- Buttons that only have a light and a mark, as CheckButton and Button in the mail's XML.
	local function slot(parent, name, checks)
		local b = client.windowButton(parent, name, 37, 37)
		for _, key in ipairs({ "Normal", "Pushed", "DisabledChecked", not checks and "Checked" or nil }) do
			local t = b["Get" .. key .. "Texture"](b)
			if t then t:SetTexture(nil) end
			b["Get" .. key .. "Texture"] = function() end
		end
		b.IconBorder = pic(b, "White", "OVERLAY"); b.IconBorder:Hide()
		b.IconOverlay = pic(b, nil, "OVERLAY"); b.IconOverlay:Hide()
		return b
	end
	local function label(frame, text) return words(frame, text, B.GOLD, 10) end
	local function field(parent, name, width, text)
		local e = child(parent, "EditBox", name, width, 20)
		env[name .. "Left"] = at(pic(e, "Border", "BACKGROUND", 8, 20), "TOPLEFT", -8, 0)
		env[name .. "Middle"] = at(pic(e, "Border", "BACKGROUND", width, 20), "LEFT", env[name .. "Left"], "RIGHT")
		env[name .. "Right"] = at(pic(e, "Border", "BACKGROUND", 8, 20), "LEFT", env[name .. "Middle"], "RIGHT")
		e:SetFont("Game", 12, "")
		label(e, text)
		return e
	end
	local function coinField(parent, name, width)
		local e = child(parent, "EditBox", name, width, 20)
		e.left, e.right = at(pic(e, "Border", "BACKGROUND", 8, 20), "TOPLEFT", -5, 0), at(pic(e, "Border", "BACKGROUND", 8, 20), "TOPRIGHT")
		env[name .. "Middle"] = pic(e, "Border", "BACKGROUND")
		e.texture, e.label = at(pic(e, "Coin", "OVERLAY", 13, 13), "RIGHT", -4, 0), words(e, "", B.WHITE)
		e:SetFont("Game", 12, "")
		return e
	end
	local function build()
		local before = #client.widgets
		local w = B.window("MailFrame", 338, 424)
		w.trialError = words(w, "", { 1, 0.1, 0.1 })
		local tabs = { B.tab(w, "MailFrameTab1", "Inbox"), B.tab(w, "MailFrameTab2", "Send Mail") }

		-- ------------------------------------------------------------- inbox
		local inbox = child(w, "Frame", "InboxFrame", 0, 0)
		at(inbox, "TOPLEFT"); at(inbox, "BOTTOMRIGHT")
		-- The game has not laid it out when it says that it loaded.
		local measure = inbox.GetWidth
		function inbox:GetWidth() return w:IsShown() and measure(self) or 0 end
		w.InboxFrame = inbox
		env.InboxFrameBg = pic(inbox, "InboxPaper", "BACKGROUND")
		words(inbox, "", { 1, 0.1, 0.1 }, 10, "InboxTooMuchMailText")
		for i = 1, 7 do
			local name = "MailItem" .. i
			local row = child(inbox, "Frame", name, 305, 45)
			if i == 1 then at(row, "TOPLEFT", 13, -70) else at(row, "TOPLEFT", env["MailItem" .. i - 1], "BOTTOMLEFT") end
			for _ = 1, 3 do pic(row, "RowPaper", "BACKGROUND") end
			words(row, "", B.GOLD, 12, name .. "Sender"); words(row, "", B.WHITE, 10, name .. "Subject")
			local time = child(row, "Button", name .. "ExpireTime", 60, 14)
			time.filled = false
			time.words = words(time, "", B.WHITE, 10)
			function time:GetFontString() return self.filled and self.words or nil end
			local b = at(slot(row, name .. "Button", true), "TOPLEFT", 4, -3)
			env[name .. "ButtonSlot"] = pic(b, "Slot", "BACKGROUND")
			env[name .. "ButtonCODBackground"] = pic(b, "Black", "ARTWORK")
			b.Icon = pic(b, nil, "BORDER")
			words(b, "COD", B.GOLD, 10, name .. "ButtonCOD"); words(b, "", B.WHITE, 12, name .. "ButtonCount")
			b:Hide()
		end
		inbox.PrevPageButton, inbox.NextPageButton = B.arrow(inbox, "InboxPrevPageButton", "Prev"), B.arrow(inbox, "InboxNextPageButton", "Next")
		inbox.OpenAllMail = B.button(inbox, "OpenAllMail", "Open All", 120, 24)
		function inbox:Update()
			for i = 1, 7 do
				local name, letter = "MailItem" .. i, (client.letters or {})[i]
				local b = env[name .. "Button"]
				b:SetShown(letter ~= nil)
				env[name .. "Sender"]:SetText(letter and letter[1] or ""); env[name .. "Subject"]:SetText(letter and letter[2] or "")
				if letter then
					b.Icon:SetTexture(letter[3])
					env.SetItemButtonQuality(b, letter.color)
					env[name .. "ExpireTime"].filled = true
					local v = letter.read and 0.75
					env[name .. "Sender"]:SetTextColor(unpack(v and { v, v, v } or B.GOLD)); env[name .. "Subject"]:SetTextColor(unpack(v and { v, v, v } or B.WHITE))
					env[name .. "ButtonSlot"]:SetVertexColor(unpack(v and { 0.5, 0.5, 0.5, 1 } or { 1, 0.82, 0, 1 }))
					if v then b.IconBorder:SetVertexColor(0.5, 0.5, 0.5) end
					b.Icon:SetDesaturated(letter.read or false)
				end
			end
		end

		-- -------------------------------------------------------------- send
		local send = at(child(w, "Frame", "SendMailFrame", 338, 424), "TOPLEFT")
		send:Hide()
		words(send, "", { 1, 0.1, 0.1 }, 10, "SendMailErrorText")
		env.SendMailErrorCoin = pic(send, "Coin", nil, 13, 13)
		for i, name in ipairs({ "SendMailHorizontalBarLeft", "SendMailHorizontalBarLeft2" }) do
			env[name] = at(pic(send, "Bar", nil, 256, 16), "BOTTOMLEFT", 2, 60 * i)
			at(pic(send, "Bar", nil, 75, 16), "LEFT", env[name], "RIGHT")
		end
		local scroll, inner = B.scroll(send, "SendMailScrollFrame", "SendMailScrollChildFrame", 296, 257)
		at(scroll, "TOPLEFT", 8, -83)
		env.SendStationeryBackgroundLeft, env.SendStationeryBackgroundRight = pic(scroll, "Paper"), pic(scroll, "Paper")
		child(inner, "EditBox", "SendMailBodyEditBox", 280, 200):SetTextColor(unpack(B.INK))
		env.SendMailBodyEditBox:SetFont("Game", 13, "")
		at(field(send, "SendMailNameEditBox", 109, "To:"), "TOPLEFT", 90, -30)
		at(field(send, "SendMailSubjectEditBox", 220, "Subject:"), "TOPLEFT", env.SendMailNameEditBox, "BOTTOMLEFT")
		label(B.money(send, "SendMailCostMoneyFrame"), "Postage:")
		send.SendMailAttachments = {}
		for i = 1, 16 do
			local b = at(slot(send, "SendMailAttachment" .. i), "BOTTOMLEFT", 40 * ((i - 1) % 8), 70)
			pic(b, "Slot", "BACKGROUND")
			b.Count = words(b, "", B.WHITE)
			function b:GetNormalTexture() return self.item or nil end
			b.item = false
			local made
			function b:SetNormalTexture(path) made = made or pic(self, nil); self.item = made; made:SetTexture(path) end
			function b:ClearNormalTexture() if self.item then self.item:SetTexture(nil); self.item = false end end
			send.SendMailAttachments[i] = b
		end
		local amount = at(child(send, "Frame", "SendMailMoneyButton", 37, 37), "BOTTOMLEFT", 15, 37)
		at(words(amount, "Send Money:", B.GOLD, 10, "SendMailMoneyText"), "TOPLEFT", 0, -5)
		local money = at(child(amount, "Frame", "SendMailMoney", 180, 20), "TOPLEFT", env.SendMailMoneyText, "BOTTOMLEFT", 5, -3)
		money.gold, money.silver, money.copper = at(coinField(money, "SendMailMoneyGold", 70), "TOPLEFT"), at(coinField(money, "SendMailMoneySilver", 48), "TOPLEFT", 80, 0), at(coinField(money, "SendMailMoneyCopper", 48), "TOPLEFT", 134, 0)
		for _, name in ipairs({ "SendMailSendMoneyButton", "SendMailCODButton" }) do
			local r = client.windowButton(send, name, 16, 16)
			r.GetPushedTexture, r.GetDisabledCheckedTexture = function() end, function() end
			r.text = words(r, name, B.GOLD, 10)
		end
		at(env.SendMailSendMoneyButton, "TOPLEFT", money, "TOPRIGHT", 20, 12); at(env.SendMailCODButton, "TOPLEFT", env.SendMailSendMoneyButton, "BOTTOMLEFT", 0, 1)
		env.SendMailSendMoneyButton:SetChecked(true)
		B.inset(send, "SendMailMoneyInset"); B.edge(send, "SendMailMoneyBg"); B.money(send, "SendMailMoneyFrame")
		B.button(send, "SendMailCancelButton", "Cancel", 80); B.button(send, "SendMailMailButton", "Send", 80)
		env.SendMailRadioButton_OnClick = function(index) env.SendMailSendMoneyButton:SetChecked(index == 1); env.SendMailCODButton:SetChecked(index == 2) end
		env.SendMailFrame_Update = function()
			for i, b in ipairs(send.SendMailAttachments) do
				local item = (client.sending or {})[i]
				if item then b:SetNormalTexture(item[1]) else b:ClearNormalTexture() end
				env.SetItemButtonQuality(b, item and item[2])
			end
			local any = client.sending and client.sending[1]
			env.SendMailCODButton:SetEnabled(any ~= nil)
			env.SendMailCODButton.text:SetTextColor(unpack(any and B.GOLD or { 0.5, 0.5, 0.5 }))
			env.SetMoneyFrameColor("SendMailCostMoneyFrame", client.broke and "red" or "white")
		end

		-- -------------------------------------------------------------- open
		local o = B.window("OpenMailFrame", 338, 424)
		words(o, "", B.WHITE, 10, "OpenMailAttachmentText")
		for name, color in pairs({ OpenMailSenderLabel = B.GOLD, OpenMailSubjectLabel = B.GOLD, OpenMailSubject = B.GOLD }) do words(o, name, color, 10, name) end
		env.OpenMailHorizontalBarLeft = at(pic(o, "Bar", nil, 256, 16), "BOTTOMLEFT", 2, 80); pic(o, "Bar", nil, 75, 16)
		child(o, "Frame", "OpenMailSender").Name = words(env.OpenMailSender, "", B.WHITE)
		o.ReportSpamButton = B.button(o, "OpenMailReportSpamButton", "Report", 110)
		o.CancelButton, o.DeleteButton, o.ReplyButton = B.button(o, "OpenMailCancelButton", "Close", 80), B.button(o, "OpenMailDeleteButton", "Delete", 80), B.button(o, "OpenMailReplyButton", "Reply", 80)
		local page, body = B.scroll(o, "OpenMailScrollFrame", "OpenMailScrollChildFrame", 296, 257)
		env.OpenStationeryBackgroundLeft, env.OpenStationeryBackgroundRight = pic(page, "Paper"), pic(page, "Paper")
		B.html(body, "OpenMailBodyText")
		local order = child(body, "Frame", "ConsortiumMailFrame")
		for _, key in ipairs({ "OpeningText", "CrafterText", "CommissionReceived", "CrafterNote", "ConsortiumNote" }) do order[key] = words(order, key, B.INK) end
		order.CommissionPaidDisplay = child(order); order.CommissionPaidDisplay.CommissionPaidText = words(order.CommissionPaidDisplay, "", B.INK)
		order.CommissionPaidDisplay.Separator = pic(order.CommissionPaidDisplay, "Line")
		local bill = child(body, "Frame", "OpenMailInvoiceFrame")
		for _, key in ipairs({ "ItemLabel", "Purchaser", "SalePrice", "Deposit", "HouseCut", "AmountReceived", "NotYetSent", "MoneyDelay" }) do words(bill, key, B.INK, 12, "OpenMailInvoice" .. key) end
		env.OpenMailArithmeticLine = at(pic(bill, "Line", nil, 256, 32), "TOP")
		for _, key in ipairs({ "TransactionAmount", "Deposit", "HouseCut", "SalePrice" }) do words(B.money(bill, "OpenMail" .. key .. "MoneyFrame"), "+", B.INK) end
		o.OpenMailAttachments = {}
		for i = 1, 16 do o.OpenMailAttachments[i] = B.item(o, "OpenMailAttachmentButton" .. i); o.OpenMailAttachments[i]:Hide() end
		B.item(o, "OpenMailLetterButton"):Hide(); B.item(o, "OpenMailMoneyButton"):Hide()
		function o:Update()
			local data = client.opened
			for i, b in ipairs(self.OpenMailAttachments) do
				local item = data.items and data.items[i]
				b:SetShown(item ~= nil)
				if item then env.SetItemButtonTexture(b, item[1]); env.SetItemButtonQuality(b, item[2]) end
			end
			env.OpenMailMoneyButton:SetShown(data.money or false)
			if data.money then env.SetItemButtonTexture(env.OpenMailMoneyButton, "Gold") end
			local v = data.items and 1 or 0.5
			env.OpenMailAttachmentText:SetTextColor(v, v, v)
			env.SetMoneyFrameColor("OpenMailHouseCutMoneyFrame", "red")
		end
		client.mailTabs = tabs
		client:remember(before)
	end
	function client:loadMail()
		if env.MailFrame then return end
		build()
		for _, fn in ipairs(waiting) do fn() end
	end
	function client:mail(letters)
		self:loadMail()
		self.letters = letters
		env.MailFrame:SetTitle("Inbox")
		env.MailFrame:Show(); env.InboxFrame:Show(); env.SendMailFrame:Hide()
		B.setTab(self.mailTabs, 1)
		env.InboxFrame:Update()
		return env.MailFrame
	end
	function client:sendPage(items)
		self:loadMail()
		self.sending = items
		env.MailFrame:Show(); env.InboxFrame:Hide(); env.SendMailFrame:Show()
		B.setTab(self.mailTabs, 2)
		env.SendMailFrame_Update()
		return env.SendMailFrame
	end
	function client:openMail(data)
		self:loadMail()
		self.opened = data
		env.OpenMailFrame:SetTitle("Open Mail")
		env.OpenMailFrame:Show()
		env.OpenMailFrame:Update()
		return env.OpenMailFrame
	end
	if options.mailLoaded then build() end
end
