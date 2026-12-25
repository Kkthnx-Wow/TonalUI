-- The help window, the note that support has answered (Blizzard_HelpFrame) and the bubble beside a help
-- button (Blizzard_HelpPlate). client:help(), client:ticket(title, about), client:helpBubble(text, button).
return function(_, client, env)
	local B = client.build
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets

	local w = at(child(env.UIParent, "Frame", "HelpFrame", 974, 628), "CENTER")
	w:SetFrameLevel(10); w:Hide()
	w.NineSlice = child(w); w.NineSlice:SetAllPoints(w); pic(w.NineSlice, "Metal")
	w.Bg, w.TopTileStreaks = pic(w, "Rock", "BACKGROUND"), pic(w, "Streaks", "BACKGROUND")
	w.TitleContainer = child(w, nil, nil, 1, 20); at(w.TitleContainer, "TOPLEFT", 58, -1); at(w.TitleContainer, "TOPRIGHT", -24, -1)
	w.TitleContainer.TitleText = at(words(w.TitleContainer, "Customer Support", B.WHITE), "TOP", 0, -5)
	w.CloseButton = at(client.windowButton(w, "HelpFrameCloseButton", 28, 28), "TOPRIGHT", 0, 3); w.CloseButton.words:SetText("")
	-- The page itself is the game's and white here.
	local page = child(w, "Frame", "HelpBrowser"); w.Browser = page
	page:SetPoint("TOPLEFT", 7, -22); page:SetPoint("BOTTOMRIGHT", -3, 4)
	page.page = pic(page, "Color"); page.page:SetColorTexture(1, 1, 1)
	page.BrowserInset = B.inset(page); page.BrowserInset:SetAllPoints(page)
	page.BrowserInset.NineSlice = page.BrowserInset.NineSlice or child(page.BrowserInset)
	function client:help() w:Show(); return w end

	-- Its place is from StatusTrayManager.lua:5.
	local status = at(child(env.UIParent, "Frame", "TicketStatusFrame", 208, 75), "TOPRIGHT", -230, 0); status:Hide()
	-- StatusTrayManager.lua:3-32, HelpFrame.lua:272-278.
	env.StatusTrayManager = {}
	function env.StatusTrayManager.UpdateLayout()
		if status:IsShown() then status:ClearAllPoints(); status:SetPoint("TOPRIGHT", -230, 0) end
		return status:IsShown() and status:GetHeight() or 0
	end
	status:SetScript("OnShow", function() env.StatusTrayManager.UpdateLayout() end)
	-- The words and the icon lie on the frame, the button around them one level below.
	status:SetFrameLevel(5)
	local title, about = words(status, "", B.GOLD, 10, "TicketStatusTitleText"), words(status, "", B.WHITE, 10, "TicketStatusTime")
	title:SetPoint("TOPLEFT", 10, -8); title:SetWidth(168); title:SetJustifyH("LEFT")
	about:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2); about:SetWidth(168); about:SetJustifyH("LEFT")
	env.TicketStatusFrameIcon = at(pic(status, "OpenTicketIcon", "ARTWORK", 32, 32), "TOPRIGHT", -3, 0)
	local card = child(status, "Button", "TicketStatusFrameButton"); card:SetFrameLevel(4)
	card:SetPoint("TOPLEFT", title, "TOPLEFT", -8, 8); card:SetPoint("BOTTOMRIGHT", about, "BOTTOMRIGHT", 30, -8)
	card.NineSlice = child(card); card.NineSlice:SetAllPoints(card); pic(card.NineSlice, "Tooltip")
	function client:ticket(head, text) title:SetText(head); about:SetText(text); status:Show(); return card end

	local tip = child(env.UIParent, "Frame", "HelpPlateTooltip", 226, 40); tip:SetFrameLevel(30); tip:Hide()
	tip.BG = pic(tip, "Color", "BACKGROUND")
	for _, key in ipairs({ "ArrowUP", "ArrowDOWN", "ArrowLEFT", "ArrowRIGHT", "ArrowGlowUP", "ArrowGlowDOWN", "ArrowGlowLEFT", "ArrowGlowRIGHT" }) do tip[key] = pic(tip, "HelpPlateArrow", "ARTWORK", 53, 21); tip[key]:Hide() end
	tip.Text = at(words(tip, "", B.WHITE, 12), "CENTER"); tip.Text:SetWidth(190)
	-- HelpPlateTooltipMixin:InitFromMainHelpPlateButton: always to the right of the button.
	function client:helpBubble(text, button)
		tip:ClearAllPoints(); tip:SetPoint("LEFT", button or env.UIParent, button and "RIGHT" or "CENTER", 10, 0)
		tip.ArrowRIGHT:Show(); tip.ArrowGlowRIGHT:Show()
		tip.Text:SetText(text); tip:SetHeight(tip.Text:GetHeight() + 30); tip:Show()
		return tip
	end
	client:remember(before)
end
