-- The auction house, built like Blizzard_AuctionHouseUI (Shared and Mainline). It loads late.
-- client:auction(page, data) opens it: "browse", "item", "goods", "sell", "sellgoods", "mine", "bids", "offer" or "ask".
-- data.rows fills the list of the page. Its cells depend on the layout, see LAYOUTS. client:posting() shows the bar.
return function(_, client, env)
	local B, P = client.build, client.parts
	local at, child, words = B.at, B.child, B.words
	local function pic(frame, name, layer, width, height, level) local t = B.pic(frame, name, layer, width, height, level); return width and at(t, "CENTER") or t end
	local GOLD, WHITE, GRAY, GREEN = B.GOLD, B.WHITE, { 0.5, 0.5, 0.5 }, { 0.1, 1, 0.1 }
	local atlas = P.atlas
	local waiting, register = nil, env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn) if name == "Blizzard_AuctionHouseUI" then waiting = fn else register(name, fn) end end
	env.AuctionHouseSortOrderState = { None = 1, PrimarySorted = 2, PrimaryReversed = 3, Sorted = 4, Reversed = 5 }
	local STATE = env.AuctionHouseSortOrderState
	local COLORS = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 } }
	local NAMES = { [0] = "gray", "white", "green", "blue", "purple" }
	env.ITEM_QUALITY_COLORS = env.ITEM_QUALITY_COLORS or {}
	for q, c in pairs(COLORS) do env.ITEM_QUALITY_COLORS[q] = env.ITEM_QUALITY_COLORS[q] or { r = c[1], g = c[2], b = c[3] } end
	env.ColorManager = env.ColorManager or {}
	env.ColorManager.GetAtlasDataForAuctionHouseItemQuality = function(q) return NAMES[q] and { atlas = "auctionhouse-itemicon-border-" .. NAMES[q] } or nil end
	local function text(f, font, color, size) f:SetFont(font, size, ""); f:SetTextColor(unpack(color)) end

	-- --------------------------------------------------------------- money
	local COINS = { GoldDisplay = { 0.95, 0.78, 0.2 }, SilverDisplay = { 0.75, 0.76, 0.8 }, CopperDisplay = { 0.75, 0.45, 0.25 } }
	local function money(parent, left, fit)
		local m = child(parent, nil, nil, 128, 13)
		for key, color in pairs(COINS) do
			local d = child(m, nil, nil, 26, 13); m[key] = d
			d.Text = words(d, "", WHITE, 14)
			d.Icon = pic(d, nil, "ARTWORK", 12, 14); d.Icon:ClearAllPoints(); at(d.Icon, "RIGHT"); d.Icon:SetAtlas("coin-" .. key:sub(1, 4):lower()); d.Icon.painted = color
		end
		function m:SetAmount(copper, color)
			local parts = { { "GoldDisplay", math.floor(copper / 10000) }, { "SilverDisplay", math.floor(copper / 100) % 100 }, { "CopperDisplay", copper % 100 } }
			local wide = 0
			for i, part in ipairs(parts) do
				local d = m[part[1]]
				d.Text:SetTextColor(unpack(color or WHITE)); d.Text:SetText(part[2]); d.Text:ClearAllPoints(); at(d.Text, "RIGHT", -14, 0)
				d:SetWidth(d.Text:GetStringWidth() + 14); d:ClearAllPoints(); d:SetShown(i > 1 or part[2] > 0)
				if not left then at(d, "RIGHT", (i - 3) * 36, 0) end
				wide = wide + (d:IsShown() and (wide > 0 and 36 or d:GetWidth()) or 0)
			end
			if fit then m:SetWidth(wide) end
			if left then
				local g, s, c = m.GoldDisplay, m.SilverDisplay, m.CopperDisplay
				at(g, "LEFT"); if g:IsShown() then at(s, "RIGHT", g, "RIGHT", 36, 0) else at(s, "LEFT") end; at(c, "RIGHT", s, "RIGHT", 36, 0)
			end
		end
		return m
	end
	local function edit(parent, width, height)
		local b = P.field(parent); b:ClearAllPoints(); b:SetSize(width, height); b.fontSize = 14
		return b
	end
	local function largeMoney(parent)
		local m = child(parent, nil, nil, 190, 33)
		for _, set in ipairs({ { "CopperBox", 50, "CopperDisplay" }, { "SilverBox", 50, "SilverDisplay" }, { "GoldBox", 78, "GoldDisplay" } }) do
			local b = edit(m, set[2], 33); m[set[1]] = b
			b.Icon = pic(b, "coin", "ARTWORK", 12, 14); b.Icon:ClearAllPoints(); at(b.Icon, "RIGHT", -10, 2); b.Icon.painted = COINS[set[3]]
			b.Text = words(b, "", WHITE, 14); b:SetText("12")
		end
		at(m.CopperBox, "RIGHT"); at(m.SilverBox, "RIGHT", m.CopperBox, "LEFT", -6, 0); at(m.GoldBox, "RIGHT", m.SilverBox, "LEFT", -6, 0)
		return m
	end
	local function smallMoney(parent)
		local m, last = child(parent, nil, nil, 176, 18), nil
		for _, set in ipairs({ { "gold", 70, "GoldDisplay" }, { "silver", 48, "SilverDisplay" }, { "copper", 48, "CopperDisplay" } }) do
			local b = edit(m, set[2], 20); m[set[1]] = b
			b.texture = pic(b, "coin", "ARTWORK", 12, 14); b.texture:ClearAllPoints(); at(b.texture, "RIGHT", -4, 0); b.texture.painted = COINS[set[3]]
			b:SetText("12")
			if last then at(b, "LEFT", last, "RIGHT", 10, 0) else at(b, "TOPLEFT") end
			last = b
		end
		return m
	end

	-- ------------------------------------------------------------- shared
	local function ground(frame)
		frame.Background = pic(frame, "auctionhouse-background", "BACKGROUND")
		frame.NineSlice = child(frame); frame.NineSlice:SetAllPoints(frame); frame.NineSlice:SetFrameLevel(frame:GetFrameLevel()); pic(frame.NineSlice, "Inset")
		return frame
	end
	local function square(parent) local b = client.windowButton(parent, nil, 32, 32); b.Icon = pic(b, "sign", "ARTWORK", 16, 16); return b end
	local function favorite(parent, width, height)
		local b = client.windowButton(parent, nil, width, height)
		b.NormalTexture, b.HighlightTexture = b:GetNormalTexture(), b:GetHighlightTexture()
		b.NormalTexture:SetAtlas("auctionhouse-icon-favorite")
		function b:show(on, always)
			self.NormalTexture:SetAtlas(on and "auctionhouse-icon-favorite" or always and "auctionhouse-icon-favorite-off" or nil)
			self.HighlightTexture:SetAtlas(on and "auctionhouse-icon-favorite" or "auctionhouse-icon-favorite-off"); self.HighlightTexture:SetAlpha(on and 0.2 or 0.4)
		end
		return b
	end
	local function display(parent, width, height, round, x, y)
		local d = ground(child(parent, "Button", nil, width, height))
		pic(d, "auctionhouse-itemheaderframe")
		local b = at(client.windowButton(d, nil, 54, 54), "LEFT", x, y); d.ItemButton = b
		b:GetNormalTexture():SetTexture(nil)
		b.Icon = pic(b, nil, "BORDER", round and 46 or 50, round and 46 or 50)
		local mask = b:CreateMaskTexture(); b.Icon:AddMaskTexture(mask); b[round and "CircleMask" or "IconMask"] = mask
		b.IconBorder = pic(b, "auctionhouse-itemicon-border-white", "OVERLAY", 68, 68); b.IconBorder:Hide()
		b.IconOverlay, b.IconOverlay2, b.Count = pic(b, nil, "OVERLAY"), pic(b, nil, "OVERLAY"), words(b, "", WHITE)
		if round then d.FavoriteButton = at(favorite(d, 20, 18), "TOPRIGHT", -6, -6)
		else b.EmptyBackground, b.Highlight = pic(b, "auctionhouse-itemicon-empty", "BACKGROUND"), b:GetHighlightTexture() end
		d.Name = words(d, "", WHITE, 16); d.Name:ClearAllPoints(); d.Name:SetHeight(64); d.Name:SetJustifyH("LEFT")
		at(d.Name, "LEFT", b, "RIGHT", 11, 1); at(d.Name, "RIGHT", d, "RIGHT", round and -31 or -12, 1)
		function d:SetItem(item)
			env.SetItemButtonTexture(b, item and item[2])
			if item then b.IconBorder:SetAtlas("auctionhouse-itemicon-border-" .. NAMES[item[3]]) end
			env.SetItemButtonQuality(b, item and WHITE)
			d.Name:SetText(item and item[1] or "")
			if round then d.FavoriteButton:show(item and item[4], true) end
		end
		d:SetItem(nil)
		return d
	end

	-- --------------------------------------------------------------- lists
	-- Cells: kind, width (nil fills), left, right, heading, sorted.
	local LAYOUTS = {
		browse = { { "money", 168, 0, 14, "Price", true }, { "item", nil, 10, 0, "Name", true }, { "text", 60, 10, 0, "Available" }, { "star", 29, 10, 5 } },
		offers = { { "money", 146, 10, 0, "Current Bid", true }, { "money", 168, 10, 0, "Buyout", true }, { "text", nil, 10, 0 }, { "info", 24, 0, 0 }, { "text", 140, 10, 10 } },
		goods = { { "money", 168, 10, 0 }, { "text", nil, 0, 10 } },
		sell = { { "money", 146, 10, 0, "Bid", true }, { "money", nil, 20, 0, "Buyout", true }, { "text", 60, 0, 10 } },
		mine = { { "item", nil, 10, 0, "Name", true }, { "money", 146, 10, 0, "Bid", true }, { "money", 146, 10, 0, "Buyout", true }, { "text", 50, 0, 10 } },
	}
	local MAKE = {
		money = function(c) c.MoneyDisplay = money(c); c.Checkmark = pic(c, "auctionhouse-icon-checkmark", "BACKGROUND", 16, 16); c.Checkmark:ClearAllPoints(); at(c.Checkmark, "RIGHT"); 
			-- The first list has its prices at the right, the others give them the width of the longest one.
			if c.right then at(c.MoneyDisplay, "RIGHT", c.Checkmark, "LEFT", -6, 0); at(c.MoneyDisplay, "LEFT") else at(c.MoneyDisplay, "LEFT"); c.MoneyDisplay:SetWidth(112); c.Checkmark:ClearAllPoints(); at(c.Checkmark, "LEFT", c.MoneyDisplay, "RIGHT", 6, 0) end
		end,
		item = function(c)
			c.Icon = pic(c, nil, "BACKGROUND", 14, 14, 1); c.Icon:ClearAllPoints(); at(c.Icon, "LEFT"); c.IconBorder = pic(c, "auctionhouse-itemicon-small-border", "BACKGROUND", 16, 16, 2)
			c.Text, c.ExtraInfo = words(c, "", WHITE, 14), words(c, "", WHITE, 14); c.ExtraInfo:Hide()
			c.Text:ClearAllPoints(); at(c.Text, "LEFT", c.Icon, "RIGHT", 4, -1); at(c.Text, "RIGHT", 1, 0); c.Text:SetJustifyH("LEFT"); c.Text:SetWordWrap(false)
		end,
		text = function(c) c.Text = words(c, "", WHITE, 14); c.Text:ClearAllPoints(); c.Text:SetAllPoints(c); c.Text:SetJustifyH("LEFT"); c.Text:SetWordWrap(false) end,
		info = function(c) c.Icon = pic(c, "auctionhouse-icon-socket", "BACKGROUND", 16, 16); c.Text = words(c, "", WHITE, 13) end,
		star = function(c) c.FavoriteButton = favorite(c, 13, 12); at(c.FavoriteButton, "CENTER", 0, 1) end,
	}
	-- The game sets the fonts again each time a cell is filled.
	local FILL = {
		money = function(c, v) c.MoneyDisplay:SetShown(v ~= false); if v then c.MoneyDisplay:SetAmount(v[1] or v, v.gray and GRAY or v.green and GREEN or WHITE) end; c.Checkmark:SetShown(type(v) == "table" and v.own or false) end,
		item = function(c, v) c.Icon:SetTexture(v[2]); c.Icon:SetAlpha(1); if not c.filled then text(c.Text, "Arial", WHITE, 14) end; c.filled = true; c.Text:SetText(v[1]) end,
		text = function(c, v) text(c.Text, "Arial", v.red and { 1, 0.1, 0.1 } or v.gray and GRAY or WHITE, 13); c.Text:SetText(v[1]) end,
		info = function(c, v) c.Icon:SetShown(v or false); text(c.Text, "Arial", WHITE, 13); c.Text:Hide() end,
		star = function(c, v) c.FavoriteButton:show(v) end,
	}
	local function header(parent)
		local h = client.windowButton(parent, nil, 10, 19)
		h.Left, h.Right, h.Middle = pic(h, "WhoFrame-ColumnTabs", "BACKGROUND"), pic(h, "WhoFrame-ColumnTabs", "BACKGROUND"), pic(h, "WhoFrame-ColumnTabs", "BACKGROUND")
		h.Text = h.words; h.Text:ClearAllPoints(); at(h.Text, "LEFT", 8, 0); h.Text:SetTextColor(1, 1, 1); h.Text.fontSize = 10
		h.Arrow = pic(h, "auctionhouse-ui-sortarrow", "OVERLAY", 9, 8); h.Arrow:ClearAllPoints(); at(h.Arrow, "LEFT", h.Text, "RIGHT", 3, 0)
		function h.Arrow:SetTexCoord(l, r, t, b) self.corners = { l, t, l, b, r, t, r, b } end
		function h.Arrow:GetTexCoord() return unpack(self.corners or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
		function h:SetArrowState(state)
			self.Arrow:SetShown(state == STATE.PrimarySorted or state == STATE.PrimaryReversed)
			if state == STATE.PrimarySorted then self.Arrow:SetTexCoord(0, 1, 1, 0) elseif state == STATE.PrimaryReversed then self.Arrow:SetTexCoord(0, 1, 0, 1) end
		end
		return h
	end
	local function line(box)
		local r = client.windowButton(box, nil, 1, 20)
		r.NormalTexture = r:GetNormalTexture(); r.NormalTexture:SetAtlas("auctionhouse-rowstripe-1")
		r.SelectedHighlight, r.HighlightTexture = pic(r, "auctionhouse-ui-row-select", "OVERLAY"), pic(r, "auctionhouse-ui-row-highlight", "OVERLAY")
		r.SelectedHighlight:Hide(); r.HighlightTexture:Hide(); r.cells = {}
		function r.SelectedHighlight:GetAlpha() return self.alpha end
		r:SetScript("OnEnter", function() r.HighlightTexture:Show() end); r:SetScript("OnLeave", function() r.HighlightTexture:Hide() end)
		return r
	end
	local function columns(layout, width)
		local fixed, x, out = 0, 0, {}
		for _, c in ipairs(layout) do fixed = fixed + (c[2] or 0) end
		for i, c in ipairs(layout) do local w = c[2] or width - fixed; out[i] = { x, w }; x = x + w end
		return out
	end
	local function builderFor(list)
		local b = { rows = {}, heads = {} }
		function b:ArrangeCells(row)
			local spots = columns(list.layout, list.ScrollBox:GetWidth())
			for i, cell in ipairs(row.cells) do
				local c = list.layout[i]
				cell:ClearAllPoints(); cell:SetSize(spots[i][2] - c[3] - c[4], 16); cell:SetPoint("LEFT", spots[i][1] + c[3], 0)
			end
		end
		function b:Arrange()
			local spots, n = columns(list.layout, list.ScrollBox:GetWidth()), 0
			for i, c in ipairs(list.layout) do
				if c[5] then
					n = n + 1
					local h = self.heads[n] or header(list.HeaderContainer); self.heads[n] = h
					h:ClearAllPoints(); h:SetPoint("LEFT", spots[i][1], 0); h:SetWidth(spots[i][2]); h:Show(); h:SetText(c[5]); h:SetEnabled(c[6] or false)
					h:SetArrowState(n == list.sorted and STATE.PrimarySorted or STATE.None)
				end
			end
			for i = n + 1, #self.heads do self.heads[i]:Hide() end
			for _, row in ipairs(self.rows) do self:ArrangeCells(row) end
		end
		return b
	end
	local function itemList(parent, layout, x, y)
		local l = ground(child(parent))
		l.NineSlice:ClearAllPoints(); at(l.NineSlice, "TOPLEFT", 0, -19); at(l.NineSlice, "BOTTOMRIGHT", -22, 0)
		l.layout, l.sorted, l.tableBuilder = LAYOUTS[layout], 1, false
		l.RefreshFrame = at(child(l, nil, nil, 200, 20), "TOPRIGHT", x or 0, y or 0)
		l.RefreshFrame:SetShown(x ~= nil)
		l.RefreshFrame.RefreshButton = at(square(l.RefreshFrame), "RIGHT")
		l.RefreshFrame.TotalQuantity = at(words(l.RefreshFrame, "", GOLD, 10), "RIGHT", l.RefreshFrame.RefreshButton, "LEFT", -3, 0)
		l.RefreshFrame.TotalQuantity.points.CENTER = nil
		l.HeaderContainer = child(l, nil, nil, 1, 19); at(l.HeaderContainer, "TOPLEFT", 4, -1); at(l.HeaderContainer, "TOPRIGHT", -26, -1)
		client.meterList(l, 4, -26, -26, 3)
		l.ScrollBar:ClearAllPoints(); at(l.ScrollBar, "TOPLEFT", l.ScrollBox, "TOPRIGHT", 9, 0); at(l.ScrollBar, "BOTTOMLEFT", l.ScrollBox, "BOTTOMRIGHT", 9, 4)
		l.LoadingSpinner = at(child(l, nil, nil, 90, 90), "CENTER", -12, -15); l.LoadingSpinner:Hide()
		l.LoadingSpinner.SearchingText = at(words(l.LoadingSpinner, "Searching", GOLD, 20), "BOTTOM", l.LoadingSpinner, "TOP", 0, 10)
		l.ResultsText = words(l, "", GOLD, 12); l.ResultsText:ClearAllPoints(); at(l.ResultsText, "TOP", l.ScrollBox, "TOP", 0, -45); at(l.ResultsText, "LEFT", 45, 0); at(l.ResultsText, "RIGHT", -67, 0); l.ResultsText:Hide()
		-- The table is made when the list is shown, before anything that hooks this script.
		l:SetScript("OnShow", function(self) if not self.tableBuilder then self.tableBuilder = builderFor(self); self.tableBuilder:Arrange() end end)
		function l:fill(rows, chosen)
			local makers, builder = {}, self.tableBuilder
			for i, data in ipairs(rows) do
				makers[i] = { new = line, fill = function(row)
					for n, c in ipairs(l.layout) do
						local cell = row.cells[n]
						if not cell then cell = child(row); cell.right = l.layout == LAYOUTS.browse; MAKE[c[1]](cell); row.cells[n] = cell end
						FILL[c[1]](cell, data[n])
					end
					if not builder.rows[i] then builder.rows[i] = row end
					builder:ArrangeCells(row)
					row.SelectedHighlight:SetShown(i == chosen); row.SelectedHighlight:SetAlpha(i == chosen and 1 or 1)
				end }
			end
			client:rows(self.ScrollBox, makers)
			for i, row in ipairs(self.ScrollBox.rows) do row:SetShown(i <= #rows) end
			self.ResultsText:SetShown(#rows == 0); self.ResultsText:SetText("No results found.")
		end
		return l
	end

	-- --------------------------------------------------------------- pages
	local function control(parent, label)
		local c = child(parent, nil, nil, 200, 30)
		c.Label, c.LabelTitle, c.Subtext = words(c, label, GOLD), words(c, label, GOLD), words(c, "(per item)", GRAY, 10)
		for key, y in pairs({ Label = 0, LabelTitle = 7, Subtext = -6 }) do local t = c[key]; t:SetWidth(key == "Label" and 93 or 90); t:SetJustifyH("RIGHT"); t:ClearAllPoints(); at(t, "LEFT", 0, y); t:SetShown(key == "Label") end
		function c:SetLabelColor(color) self.Label:SetTextColor(unpack(color)); self.LabelTitle:SetTextColor(unpack(color)) end
		return c
	end
	local function quantity(parent)
		local c = control(parent, "Quantity")
		c.InputBox = at(edit(c, 134, 33), "LEFT", c.Label, "RIGHT", 18, -2); c.InputBox:SetText("20")
		c.MaxButton = at(B.button(c, nil, "Max", 75), "LEFT", c.InputBox, "RIGHT", 6, 2)
		return c
	end
	local function price(parent, label)
		local c = control(parent, label)
		c.MoneyInputFrame = at(largeMoney(c), "LEFT", c.Label, "RIGHT", 18, -2)
		c.PriceError = at(child(c, nil, nil, 20, 20), "LEFT", c.MoneyInputFrame, "RIGHT", 10, 0); c.PriceError:Hide()
		c.PerItemPostfix = words(c, "per item", GRAY, 10); c.PerItemPostfix:ClearAllPoints(); at(c.PerItemPostfix, "LEFT", c.MoneyInputFrame, "RIGHT", 4, 4); c.PerItemPostfix:Hide()
		return c
	end
	local function sum(parent, label, amount)
		local c = control(parent, label)
		c.MoneyDisplayFrame = at(money(c, true), "LEFT", c.Label, "RIGHT", 18, 0); c.MoneyDisplayFrame:SetAmount(amount)
		return c
	end
	-- VerticalLayoutFrame: one below the other. It must get no children from the addon.
	local function stack(frame, parts, top, left)
		local y = top
		for _, p in ipairs(parts) do p[1]:ClearAllPoints(); at(p[1], "TOPLEFT", left + (p[2] or 0), -y); y = y + p[1]:GetHeight() + 15 + (p[3] or 0) end
		frame.own = #frame.children
	end
	local function back(parent) return at(B.button(parent, nil, "Back", 110), "TOPLEFT", 11, -9) end
	local function buyout(parent) local f = child(parent, nil, nil, 110, 22); f.BuyoutButton = at(B.button(f, nil, "Buyout", 110), "RIGHT"); return f end
	local function bid(parent, buy) local f = at(child(parent, nil, nil, 240, 22), "RIGHT", buy, "LEFT", -60, 0); f.BidAmount = at(smallMoney(f), "LEFT"); f.BidButton = at(B.button(f, nil, "Bid", 110), "LEFT", f.BidAmount, "RIGHT"); return f end
	local function sellPage(w, single)
		local s = ground(child(w, nil, nil, 363, 0)); s:SetHeight(442); at(s, "TOPLEFT", 4, -69)
		s.CreateAuctionTabLeft = at(pic(s, "auctionhouse-selltab-left", "ARTWORK", 10, 23), "BOTTOMLEFT", s, "TOPLEFT", 42, -3)
		s.CreateAuctionTabMiddle, s.CreateAuctionTabRight = pic(s, "auctionhouse-selltab-middle", "BORDER"), pic(s, "auctionhouse-selltab-right", "BORDER")
		s.CreateAuctionLabel = at(words(s, "Create Auction", GOLD, 10), "LEFT", s.CreateAuctionTabLeft, "RIGHT", 12, 0)
		s.Overlay = child(s, "Button"); s.Overlay:SetAllPoints(s)
		s.ItemDisplay = display(s, 342, 72, false, 12, 0)
		s.QuantityInput, s.PriceInput = quantity(s), price(s, single and "Buyout Price" or "Unit Price")
		s.Duration = control(s, "Duration"); s.Duration.Dropdown = P.dropdown(s.Duration, "24 Hours"); s.Duration.Dropdown:ClearAllPoints(); at(s.Duration.Dropdown, "LEFT", s.Duration.Label, "RIGHT", 19, -2); s.Duration.Dropdown.Text:ClearAllPoints(); at(s.Duration.Dropdown.Text, "LEFT", 9, 0)
		s.Deposit, s.TotalPrice, s.PostButton = sum(s, "Deposit", 1250), sum(s, "Total Price", 123456), B.button(s, nil, "Create Auction", 194)
		local parts = { { s.ItemDisplay, 0, 8 }, { s.QuantityInput }, { s.PriceInput }, { s.Duration }, { s.Deposit }, { s.TotalPrice }, { s.PostButton, 74 } }
		if single then
			s.SecondaryPriceInput = price(s, "Bid Price"); s.SecondaryPriceInput:SetHeight(20); table.insert(parts, 3, { s.SecondaryPriceInput })
			s.BuyoutModeCheckButton = at(client.windowButton(s, nil, 36, 36, "CheckButton"), "BOTTOMLEFT", 8, 8)
			local c = s.BuyoutModeCheckButton; c.Text = words(c, "Buyout only", GOLD); c.Text:ClearAllPoints(); at(c.Text, "LEFT", c, "RIGHT", 0, 1); c:SetChecked(true)
			s.DisabledOverlay = child(s, "Button"); s.DisabledOverlay:SetAllPoints(s); pic(s.DisabledOverlay, "Color", "OVERLAY"); s.DisabledOverlay:Hide()
		end
		stack(s, parts, 12, 11)
		return s
	end
	env.AuctionHouseFilterButton_SetUp = function(b, info)
		local main = info.type == "category"
		b:SetNormalFontObject({ font = "Game", fontSize = 10, painted = info.isToken and { 0.51, 0.773, 1 } or main and GOLD or WHITE })
		b.NormalTexture:SetAtlas("auctionhouse-nav-button"); b.NormalTexture:SetAlpha(info.type == "subSubCategory" and 0 or 1)
		for _, key in ipairs({ "SelectedTexture", "HighlightTexture" }) do b[key]:SetAtlas("auctionhouse-nav-button-" .. key); b[key]:SetSize(132, 21); b[key]:ClearAllPoints(); at(b[key], "LEFT") end
		b:SetText(info.name); b.Text:SetPoint("LEFT", b, "LEFT", main and 8 or info.type == "subCategory" and 18 or 26, 0)
		b.Lines:SetShown(info.type == "subSubCategory"); b.SelectedTexture:SetShown(info.selected or false)
	end
	local function category(box)
		local b = client.windowButton(box, nil, 132, 21)
		b.Text = b.words; b.Text:ClearAllPoints(); b.Text:SetHeight(8); b.Text:SetWordWrap(false); b.Text:SetJustifyH("LEFT"); at(b.Text, "LEFT", 4, 0); at(b.Text, "RIGHT", -4, 0)
		b.Lines, b.NormalTexture, b.HighlightTexture, b.SelectedTexture = pic(b, "filterline", "BACKGROUND"), pic(b, "auctionhouse-nav-button", "BACKGROUND"), pic(b, "highlight", "BORDER"), pic(b, "select")
		b:GetNormalTexture():SetTexture(nil); b.HighlightTexture:Hide(); b.SelectedTexture:Hide()
		return b
	end
	local function summary(box)
		local b = client.windowButton(box, nil, 1, 21); b:GetNormalTexture():SetTexture(nil)
		b.Icon = pic(b, nil, "BORDER", 14, 14); b.Icon:ClearAllPoints(); at(b.Icon, "LEFT", 4, 0); b.IconBorder = pic(b, "auctionhouse-itemicon-small-border", "ARTWORK", 16, 16)
		b.Text = words(b, "", GOLD, 13); b.Text:ClearAllPoints(); b.Text:SetJustifyH("LEFT"); b.Text:SetWordWrap(false); at(b.Text, "RIGHT", -4, 0)
		b.SelectedHighlight, b.HighlightTexture = pic(b, "auctionhouse-ui-row-select", "OVERLAY"), b:GetHighlightTexture(); b.SelectedHighlight:SetAlpha(0.8)
		return b
	end

	local function build()
		local first = #client.widgets
		local w = P.window("AuctionHouseFrame", 800, 538)
		w.TitleContainer.TitleText:SetText("Auction House")
		w.MoneyFrameInset, w.MoneyFrameBorder = B.inset(w), child(w, nil, nil, 158, 19)
		at(w.MoneyFrameInset, "TOPLEFT", w, "BOTTOMLEFT", 2, 27); at(w.MoneyFrameInset, "BOTTOMRIGHT", w, "BOTTOMLEFT", 167, 3)
		for _ = 1, 3 do pic(w.MoneyFrameBorder, "ThinGoldEdge") end
		at(w.MoneyFrameBorder, "BOTTOMLEFT", 5, 6); w.MoneyFrameBorder.MoneyFrame = at(money(w.MoneyFrameBorder), "RIGHT", -6, 0); w.MoneyFrameBorder.MoneyFrame:SetAmount(1234567)
		w.Tabs = {}
		for i, set in ipairs({ { "BuyTab", "Buy" }, { "SellTab", "Sell" }, { "AuctionsTab", "Auctions" } }) do
			w[set[1]] = B.tab(w, nil, set[2]); w.Tabs[i] = w[set[1]]
			if i == 1 then at(w.BuyTab, "BOTTOMLEFT", 20, -28) else at(w[set[1]], "LEFT", w.Tabs[i - 1], "RIGHT", -15, 0) end
		end
		local bar = at(child(w, nil, nil, 618, 40), "TOPRIGHT", -12, -29); w.SearchBar = bar
		bar.FavoritesSearchButton = at(square(bar), "LEFT")
		local box = at(edit(bar, 241, 22), "LEFT", bar.FavoritesSearchButton, "RIGHT", 9, 0); bar.SearchBox = box
		box.searchIcon, box.Instructions = pic(box, "common-search-magnifyingglass", "OVERLAY", 10, 10), words(box, "Search", GRAY, 12)
		box.clearButton = at(client.windowButton(box, nil, 17, 17), "RIGHT"); box.clearButton.Icon = pic(box.clearButton, "clear"); box.clearButton:Hide()
		bar.SearchButton = at(B.button(bar, nil, "Search", 132), "RIGHT")
		local f = P.dropdown(bar, "Filter"); bar.FilterButton = f; f:ClearAllPoints(); f:SetSize(93, 18); at(f, "RIGHT", bar.SearchButton, "LEFT", -10, 0); f.Text:ClearAllPoints(); at(f.Text, "LEFT", 9, 0)
		for _, key in ipairs({ "ClearFiltersButton", "ResetButton" }) do f[key] = at(client.windowButton(f, nil, 23, 23), "CENTER", f, "TOPRIGHT", -3, 0); f[key]:Hide() end
		local c = ground(child(w, nil, nil, 168, 438)); w.CategoriesList = c
		at(c, "TOPLEFT", 4, -73); client.meterList(c, 3, -6, -25, 2)
		w.BrowseResultsFrame = child(w); at(w.BrowseResultsFrame, "TOPLEFT", c, "TOPRIGHT"); at(w.BrowseResultsFrame, "BOTTOMRIGHT", w, "BOTTOMRIGHT", -23, 27)
		w.BrowseResultsFrame.ItemList = itemList(w.BrowseResultsFrame, "browse"); at(w.BrowseResultsFrame.ItemList, "TOPLEFT", 0, -1); at(w.BrowseResultsFrame.ItemList, "BOTTOMRIGHT", 18, 0)

		local goods = child(w); w.CommoditiesBuyFrame = goods; at(goods, "TOPLEFT", c, "TOPRIGHT", 0, 4); at(goods, "BOTTOMRIGHT", w, "BOTTOMRIGHT", -1, 27)
		goods.BackButton = back(goods)
		local buy = ground(child(goods, nil, nil, 373, 401)); goods.BuyDisplay = buy; at(buy, "TOPLEFT", 0, -41)
		buy.ItemDisplay, buy.QuantityInput, buy.UnitPrice, buy.TotalPrice, buy.BuyButton = display(buy, 342, 72, true, 11, 0), quantity(buy), sum(buy, "Unit Price", 4200), sum(buy, "Total Price", 84000), B.button(buy, nil, "Buy Now", 196)
		stack(buy, { { buy.ItemDisplay, 0, 8 }, { buy.QuantityInput }, { buy.UnitPrice }, { buy.TotalPrice }, { buy.BuyButton, 110 } }, 19, 15)
		goods.ItemList = itemList(goods, "goods", -4, 30); at(goods.ItemList, "TOPLEFT", buy, "TOPRIGHT", 1, 0); at(goods.ItemList, "BOTTOMRIGHT", -4, 0)

		local item = child(w); w.ItemBuyFrame = item; at(item, "TOPLEFT", c, "TOPRIGHT", 0, 4); at(item, "BOTTOMRIGHT", w, "BOTTOMRIGHT", -1, 5)
		item.BackButton, item.ItemDisplay = back(item), at(display(item, 622, 86, true, 22, -2), "TOPLEFT", 0, -41)
		item.BuyoutFrame = at(buyout(item), "BOTTOMRIGHT"); item.BidFrame = bid(item, item.BuyoutFrame)
		item.ItemList = itemList(item, "offers", -4, 132); at(item.ItemList, "TOPLEFT", item.ItemDisplay, "BOTTOMLEFT", 0, -14); at(item.ItemList, "BOTTOMRIGHT", item.BuyoutFrame, "TOPRIGHT", -4, 0)

		w.ItemSellFrame, w.CommoditiesSellFrame = sellPage(w, true), sellPage(w)
		for _, key in ipairs({ "ItemSellList", "CommoditiesSellList" }) do w[key] = itemList(w, "sell", key == "ItemSellList" and -4 or -8, 30); at(w[key], "TOPLEFT", w.ItemSellFrame, "TOPRIGHT", 1, 0); at(w[key], "BOTTOMRIGHT", w, "BOTTOMRIGHT", -5, 27) end

		local a = child(w); w.AuctionsFrame = a; at(a, "TOPLEFT", 5, -42); at(a, "BOTTOMRIGHT", 0, 27)
		a.AuctionsTab, a.BidsTab = at(B.tab(a, nil, "Auctions"), "TOPLEFT", 47, -1), B.tab(a, nil, "Bids"); at(a.BidsTab, "LEFT", a.AuctionsTab, "RIGHT")
		a.CancelAuctionButton = at(B.button(a, nil, "Cancel Auction", 158), "BOTTOMRIGHT", -3, -22)
		a.BuyoutFrame = at(buyout(a), "RIGHT", a.CancelAuctionButton, "RIGHT"); a.BidFrame = bid(a, a.BuyoutFrame)
		local s = ground(child(a, nil, nil, 168, 0)); a.SummaryList = s; at(s, "TOP", a.AuctionsTab, "BOTTOM", 0, 2); s.points.TOP = nil
		at(s, "TOPLEFT", -1, -31); at(s, "BOTTOMRIGHT", a, "BOTTOMLEFT", 167, 0); client.meterList(s, 3, -3, -27, 3)
		s.anchor = a.AuctionsTab
		a.ItemDisplay = at(display(a, 623, 86, true, 22, -2), "TOPLEFT", s, "TOPRIGHT")
		a.AllAuctionsList, a.BidsList, a.ItemList, a.CommoditiesList = itemList(a, "mine", -4, 34), itemList(a, "mine", -4, 34), itemList(a, "offers", -4, 133), itemList(a, "goods", -4, 133)
		for _, l in ipairs({ a.AllAuctionsList, a.BidsList }) do at(l, "TOPLEFT", s, "TOPRIGHT", 0, -1); at(l, "BOTTOMRIGHT", a, "BOTTOMRIGHT", -5, 0) end
		for _, l in ipairs({ a.ItemList, a.CommoditiesList }) do at(l, "TOPLEFT", a.ItemDisplay, "BOTTOMLEFT", 0, -14); at(l, "BOTTOMRIGHT", a, "BOTTOMRIGHT", -5, 0) end

		local d = at(child(w, nil, nil, 420, 100), "CENTER", 0, 50); w.BuyDialog = d; d:SetFrameLevel(1000)
		d.Border = child(d); d.Border:SetAllPoints(d); pic(d.Border, "DialogBorderDark")
		d.ItemDisplay = at(child(d), "TOP", 0, -17); d.ItemDisplay.ItemText = words(d.ItemDisplay, "", WHITE, 15); d.ItemDisplay.ItemText:ClearAllPoints(); at(d.ItemDisplay.ItemText, "TOP")
		d.PriceFrame = at(money(d, false, true), "TOP", d.ItemDisplay.ItemText, "BOTTOM", 0, -6)
		for key, set in pairs({ BuyNowButton = { "Buy Now", -64 }, CancelButton = { "Cancel", 64 }, OkayButton = { "Okay", 0 } }) do d[key] = at(B.button(d, nil, set[1], 120), "BOTTOM", set[2], 18) end
		d.OkayButton:Hide()
		d.Notification = child(d); d.Notification.Text = words(d.Notification, "", WHITE, 13); d.Notification:Hide()
		function d.Notification:SetNotificationText(t, font) self.Text:SetFontObject(font); self.Text:SetText(t) end
		d.DarkOverlay = child(d); at(d.DarkOverlay, "TOPLEFT", 11, -11); at(d.DarkOverlay, "BOTTOMRIGHT", -11, 11); pic(d.DarkOverlay, "Color", "OVERLAY"); d.DarkOverlay:Hide()
		d.TimeLeftText = words(d, "28", { 1, 0.1, 0.1 }, 12); d.TimeLeftText:ClearAllPoints(); at(d.TimeLeftText, "RIGHT", d, "BOTTOMRIGHT", -25, 29)

		local m = at(child(env.UIParent, "Frame", "AuctionHouseMultisellProgressFrame", 300, 64), "BOTTOM", 0, 200); m:Hide()
		for _, key in ipairs({ "Fill", "Left", "Right", "Middle" }) do m[key] = pic(m, "UI-AuctionPost") end
		m.ProgressBar = at(child(m, "StatusBar", nil, 195, 11), "CENTER", 3, 5); m.ProgressBar:SetStatusBarTexture("ui-castingbar"); m.ProgressBar:SetMinMaxValues(0, 20)
		for _, key in ipairs({ "Background", "Border", "Spark", "Flash" }) do m.ProgressBar[key] = pic(m.ProgressBar, key) end
		m.ProgressBar.Icon = pic(m.ProgressBar, "Icon3", "ARTWORK", 24, 24); m.ProgressBar.Icon:ClearAllPoints(); at(m.ProgressBar.Icon, "RIGHT", m.ProgressBar, "LEFT", -10, -6)
		m.ProgressBar.Text = at(words(m.ProgressBar, "", WHITE, 10), "CENTER")
		m.CancelButton = at(client.windowButton(m, nil, 32, 32), "LEFT", m.ProgressBar, "RIGHT", 2, -7)
		w.pages = { w.SearchBar, c, w.BrowseResultsFrame, goods, item, w.ItemSellFrame, w.CommoditiesSellFrame, w.ItemSellList, w.CommoditiesSellList, a, d }
		for _, page in ipairs(w.pages) do page:Hide() end
		client:remember(first)
		if waiting then waiting(); waiting = nil end
	end

	local CATEGORIES = { { "Weapons" }, { "Armor" }, { "Containers" }, { "Consumables", selected = true }, { "Potions", 1 }, { "Food and Drink", 1, selected = true }, { "Raw Fish and Other Things", 2 }, { "Trade Goods" }, { "WoW Token", token = true } }
	function client:auction(page, data)
		data = data or {}
		if not env.AuctionHouseFrame then build() end
		local w = env.AuctionHouseFrame
		local a, rows = w.AuctionsFrame, data.rows or {}
		for _, p in ipairs(w.pages) do p:Hide() end
		w:Show()
		local function show(...) for _, p in ipairs({ ... }) do p:Show() end end
		local list
		if page == "browse" or page == "ask" then list = w.BrowseResultsFrame.ItemList; show(w.SearchBar, w.CategoriesList, w.BrowseResultsFrame)
		elseif page == "item" then list = w.ItemBuyFrame.ItemList; show(w.SearchBar, w.CategoriesList, w.ItemBuyFrame); w.ItemBuyFrame.ItemDisplay:SetItem(data.item)
		elseif page == "goods" then list = w.CommoditiesBuyFrame.ItemList; show(w.SearchBar, w.CategoriesList, w.CommoditiesBuyFrame); w.CommoditiesBuyFrame.BuyDisplay.ItemDisplay:SetItem(data.item)
		elseif page == "sell" then list = w.ItemSellList; show(w.ItemSellFrame, list); w.ItemSellFrame.ItemDisplay:SetItem(data.item)
		elseif page == "sellgoods" then list = w.CommoditiesSellList; show(w.CommoditiesSellFrame, list); w.CommoditiesSellFrame.ItemDisplay:SetItem(data.item)
		else
			list = page == "mine" and a.AllAuctionsList or page == "bids" and a.BidsList or a.ItemList
			for _, p in ipairs({ a.AllAuctionsList, a.BidsList, a.ItemList, a.CommoditiesList, a.ItemDisplay, a.BidFrame, a.BuyoutFrame, a.CancelAuctionButton }) do p:Hide() end
			show(a, list); a.ItemDisplay:SetItem(data.item); a.ItemDisplay:SetShown(page == "offer")
			a.CancelAuctionButton:SetShown(page == "mine"); a.BidFrame:SetShown(page ~= "mine"); a.BuyoutFrame:SetShown(page ~= "mine")
			B.setTab({ a.AuctionsTab, a.BidsTab }, page == "mine" and 1 or 2)
			local makers = {}
			for i, s in ipairs(data.items or { { "All Auctions" } }) do
				makers[i] = { new = summary, fill = function(b)
					b.Icon:SetShown(i > 1); b.IconBorder:SetShown(i > 1); b.Icon:SetTexture(s[2]); b.Text:SetText(s[1])
					if i > 1 then b.Text:SetPoint("LEFT", b.Icon, "RIGHT", 4, 0) else b.Text:SetPoint("LEFT", 4, 0) end
					b.SelectedHighlight:SetShown(i == (data.open or 1))
				end }
			end
			client:rows(a.SummaryList.ScrollBox, makers)
		end
		B.setTab(w.Tabs, w.SearchBar:IsShown() and 1 or a:IsShown() and 3 or 2)
		list.RefreshFrame.TotalQuantity:SetText("Available: 1,240")
		-- In the game OnShow runs only for a frame that was hidden.
		if not list.tableBuilder then list:Hide(); list:Show() end
		if w.CategoriesList:IsShown() then
			local makers, infos = {}, {}
			for i, s in ipairs(data.categories or CATEGORIES) do
				infos[i] = { name = s[1], type = ({ [0] = "category", "subCategory", "subSubCategory" })[s[2] or 0], selected = s.selected or false, isToken = s.token }
				makers[i] = { new = category, fill = function(b) env.AuctionHouseFilterButton_SetUp(b, infos[i]) end }
			end
			client:rows(w.CategoriesList.ScrollBox, makers)
			w.CategoriesList.ScrollBox.data = infos
		end
		list:fill(rows, data.chosen)
		if page == "ask" then
			local d = w.BuyDialog; d:Show(); d.ItemDisplay.ItemText:SetText("Silk Cloth (20)"); d.PriceFrame:SetAmount(84000)
		end
		return w, list
	end
	function client:posting(done)
		if not env.AuctionHouseFrame then build() end
		local m = env.AuctionHouseMultisellProgressFrame
		m:Show(); m.ProgressBar:SetValue(done); m.ProgressBar.Text:SetText("Creating " .. done .. "/20")
		return m
	end
end
