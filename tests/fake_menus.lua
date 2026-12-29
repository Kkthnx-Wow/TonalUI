-- The game's menus and questions: client:menu(rows, style) with rows such as { "check", "Words", on = true },
-- and client:popup({ text, sub, box, item, money, list, close, extra, buttons, off = the number of a button without use }, index).
return function(Fake, client, env, options)
	local GOLD = { 1, 0.82, 0 }
	local button = client.windowButton
	local function mix(frame, from) for k, v in pairs(from) do frame[k] = v end end
	local function part(row, kind)
		local p = row["Create" .. kind](row, nil, "ARTWORK")
		p:SetSize(1, 1)
		if kind == "FontString" then p.font, p.fontSize = "Game", 12; 
			-- The game's menus take a font object only, and it brings its color along.
			local setFont = p.SetFont
			function p:SetFont() error("Use of function 'SetFont' is disallowed.") end
			function p:SetFontObject(o) self.object = o; setFont(self, o.font, o.fontSize, ""); if o.painted then self:SetTextColor(unpack(o.painted)) end end
			function p:SetTextToFit(text) self:SetText(text); self:SetWidth(self:GetStringWidth()) end
		end
		return p
	end

	env.MenuVariants = {}
	local V = env.MenuVariants
	function V.CreateFontString(row) local f = part(row, "FontString"); f:SetPoint("LEFT"); f:SetHeight(20); row.made = f; return f end
	local function choice(row, text, on, x)
		row.leftTexture1 = part(row, "Texture"); row.leftTexture1:SetAtlas("GameChoice"); row.leftTexture1:SetPoint("LEFT", x, 0)
		row.leftTexture2 = on and part(row, "Texture") or nil
		if on then row.leftTexture2:SetAtlas("GameTick") end
		row.fontString = part(row, "FontString"); row.fontString:SetPoint("LEFT", row.leftTexture1, "RIGHT", 7, 1); row.fontString:SetHeight(20); row.fontString:SetTextToFit(text)
	end
	function V.CreateCheckbox(text, row, isSelected, data) choice(row, text, isSelected(data), 0) end
	function V.CreateRadio(text, row, isSelected, data) choice(row, text, isSelected(data), -3) end
	function V.CreateSubmenuArrow(row) row.arrow = part(row, "Texture"); row.arrow:SetPoint("RIGHT"); row.arrow:SetTexture("GameArrow"); return row.arrow end
	function V.CreateHighlight(row) row.highlight = part(row, "Texture"); row.highlight:SetAllPoints(row); row.highlight:SetTexture("GameLight"); row.highlight:Hide(); return row.highlight end
	function V.CreateDivider(row) local d = part(row, "Texture"); d:SetPoint("LEFT"); d:SetPoint("RIGHT"); d:SetTexture("GameLine"); d:SetHeight(13); return d end

	local function style(inset, reach)
		local M = {}
		function M:Generate() local b = part(self, "Texture"); b:SetAtlas("common-dropdown-bg"); b:SetPoint("TOPLEFT", -reach, reach); b:SetPoint("BOTTOMRIGHT", reach, -reach); b:SetAlpha(0.925) end
		function M:GetInset() return inset end
		function M:GetChildExtentPadding() return { width = 20, height = 0 } end
		return M
	end
	env.MenuStyle1Mixin = style({ left = 8, top = 8, right = 8, bottom = 15 }, 10)
	env.MenuStyle2Mixin = style({ left = 3, top = 6, right = 3, bottom = 7 }, 17)

	-- from: the row of an open menu that opens this one beside it, as GenerateSubmenuInternal does (Menu.lua:2141).
	local menus = {}
	-- scroll: how high the rows may be before the menu scrolls, as SetScrollMode does.
	function client:menu(rows, which, from, scroll)
		local depth = from and from.depth + 1 or 1
		local menu = menus[depth]
		if not menu then
			menu = env.CreateFrame("Frame", nil, env.UIParent)
			menu.ScrollBox = env.CreateFrame("Frame", nil, menu)
			menu.ScrollBox:SetClipsChildren(true)
			local bar = env.CreateFrame("Frame", nil, menu)
			menu.ScrollBar = bar
			for _, key in ipairs({ "Track", "Back", "Forward" }) do bar[key] = env.CreateFrame("Frame", nil, bar) end
			bar.Track.Thumb = env.CreateFrame("Frame", nil, bar.Track)
			menu.ScrollBox:Hide(); bar:Hide()
			client.focusGlow(menu)
			menus[depth] = menu
		end
		menu.rows = {}
		menu:ClearAllPoints()
		local side = env[which or "MenuStyle1Mixin"]:GetInset()
		if from then menu:SetPoint("TOPLEFT", from, "TOPRIGHT", side.left, side.top) else menu:SetPoint("TOPLEFT", 600, -300) end
		menu:SetFrameStrata("FULLSCREEN_DIALOG")
		-- A lent menu starts at its lowest level again, but what lies in it keeps the level it had.
		menu.level = 0
		mix(menu, env[which or "MenuStyle1Mixin"])
		menu:Generate()
		for i, data in ipairs(rows) do
			local kind, text = data[1], data[2]
			local press = kind ~= "title" and kind ~= "divider"
			local row = env.CreateFrame(press and "Button" or "Frame", nil, menu)
			function row:GetObjectType() return press and "Button" or "Frame" end
			menu.rows[i], row.depth = row, depth
			row:SetFrameLevel(menu:GetFrameLevel() + 20)
			local function selected() return data.on end
			if press then
				if data.sub then V.CreateSubmenuArrow(row) end
				V.CreateHighlight(row)
			end
			if kind == "check" then V.CreateCheckbox(text, row, selected)
			elseif kind == "radio" then V.CreateRadio(text, row, selected)
			elseif kind == "divider" then V.CreateDivider(row)
			else
				row.fontString = V.CreateFontString(row)
				row.fontString:SetTextToFit(text)
				if kind == "title" then row.fontString:SetTextColor(unpack(data.color or GOLD)) end
			end
			row:SetSize(180, kind == "divider" and 13 or 20)
		end
		menu:GetChildExtentPadding()
		local inset = menu:GetInset()
		local y = inset.top
		for _, row in ipairs(menu.rows) do row:SetPoint("TOPLEFT", inset.left, -y); y = y + row:GetHeight() end
		menu:SetSize(180 + inset.left + inset.right, y + inset.bottom)
		local box, bar = menu.ScrollBox, menu.ScrollBar
		local scrolls = scroll and y - inset.top > scroll or false
		box:SetShown(scrolls); bar:SetShown(scrolls)
		if scrolls then
			-- Menu.lua:1861-1876, and the rows go into the box (Menu.lua:1815): they lose their 20 levels.
			box:ClearAllPoints(); box:SetPoint("TOPLEFT", inset.left, -inset.top); box:SetPoint("BOTTOMRIGHT", -(inset.right + 8), inset.bottom)
			bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", box, "TOPRIGHT"); bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT"); bar:SetWidth(8)
			local at = 0
			for _, row in ipairs(menu.rows) do row:SetParent(box); row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -at); at = at + row:GetHeight() end
			menu:SetSize(180 + inset.left + inset.right + 18, scroll + inset.top + inset.bottom)
		end
		-- Menu.lua:2515-2531, for a menu without an owner.
		menu:SetFrameLevel(9500 + depth)
		menu:Show()
		return menu
	end

	-- ------------------------------------------------------------- questions
	local function child(parent, key, kind, width, height)
		local f = env.CreateFrame(kind or "Frame", nil, parent)
		f:SetSize(width or 1, height or 1)
		parent[key] = f
		return f
	end
	local function text(parent, key, color)
		local f = parent:CreateFontString(nil, "ARTWORK"); f.font, f.fontSize = "Game", 12; f:SetTextColor(unpack(color)); parent[key] = f
		return f
	end
	local function popupButton(parent, words)
		local b = button(parent, nil, 128, 21)
		b.Flash = b:CreateTexture(nil, "OVERLAY"); b.Flash:SetTexture("GameGlow"); b.Flash:SetSize(140, 40); b.Flash:SetPoint("CENTER"); b.Flash:SetAlpha(0)
		return b
	end
	local function field(parent, key, width)
		local box = child(parent, key, "EditBox", width, 24)
		box.font, box.fontSize = "Game", 12
		return box
	end
	for i = 1, 4 do
		local p = env.CreateFrame("Frame", "StaticPopup" .. i, env.UIParent)
		p:SetSize(320, 72); p:SetPoint("TOP", 0, -135 - (i - 1) * 200); p:SetFrameStrata("DIALOG")
		local bg = child(p, "BG"); bg:SetAllPoints(p)
		for _, key in ipairs({ "Bottom", "Top" }) do bg[key] = bg:CreateTexture(nil, "BACKGROUND"); bg[key]:SetAtlas("UI-DialogBox"); bg[key]:SetAllPoints(p) end
		p.CloseButton = button(p, nil, 24, 24); p.CloseButton:SetPoint("TOPRIGHT", -3, -3)
		text(p, "Text", { 1, 1, 1 }); text(p, "ConfirmText", { 1, 1, 1 }); text(p, "SubText", GOLD)
		p.Text:SetPoint("TOP", 0, -16)
		p.Separator = p:CreateTexture(nil, "ARTWORK"); p.Separator:SetHeight(1)
		local holder = child(p, "ButtonContainer", nil, 266, 21)
		holder.Buttons = {}
		for n = 1, 4 do holder.Buttons[n] = popupButton(holder); holder.Buttons[n]:SetPoint("TOPLEFT", (n - 1) * 138, 0) end
		p.ExtraButton = popupButton(p)
		local box = field(p, "EditBox", 130)
		text(box, "Instructions", { 0.35, 0.35, 0.35 }); box.Instructions:SetPoint("LEFT", 8, 0)
		local slice = child(box, "NineSlice"); slice:SetAllPoints(box); slice.Center = slice:CreateTexture(); slice.Center:SetAtlas("GameTooltip")
		p.Dropdown = button(p, nil, 120, 24); p.Dropdown.Text = p.Dropdown.words
		local money = child(p, "MoneyInputFrame", nil, 176, 24)
		for n, which in ipairs({ "gold", "silver", "copper" }) do
			local b = field(money, which, 30); b:SetPoint("LEFT", (n - 1) * 60, 0)
			b.texture = b:CreateTexture(nil, "BACKGROUND"); b.texture:SetTexture("GameCoin"); b.texture:SetSize(13, 13); b.texture:SetPoint("LEFT", b, "RIGHT", 2, 0)
		end
		local item = child(p, "ItemFrame", nil, 150, 38)
		text(item, "Text", GOLD); item.Text:SetPoint("RIGHT")
		item.NameFrame = item:CreateTexture(); item.NameFrame:SetTexture("GameNameFrame")
		local slot = button(item, nil, 37, 37); item.Item = slot; slot:SetPoint("LEFT")
		slot.icon = slot:CreateTexture(nil, "BORDER"); slot.icon:SetAllPoints(slot)
		slot.IconBorder = slot:CreateTexture(nil, "OVERLAY"); slot.IconBorder:Hide()
		slot.Count = text(slot, "Number", { 1, 1, 1 })
		p:Hide()
	end
	function client:popup(set, index)
		local p = env["StaticPopup" .. (index or 1)]
		p:Hide()
		local y = 16
		local function place(part, shown, height, gap)
			part:SetShown(shown and true or false)
			if shown then y = y + (gap or 0); part:ClearAllPoints(); part:SetPoint("TOP", p, "TOP", 0, -y); y = y + height end
		end
		p.Text:SetText(set.text); p.Text:SetWidth(290); y = y + 14
		p.ConfirmText:SetText("")
		p.SubText:SetText(set.sub or ""); p.SubText:SetTextColor(unpack(GOLD)); place(p.SubText, set.sub, 12, 6)
		place(p.ItemFrame, set.item, 38, 5)
		if set.item then p.ItemFrame.Text:SetText("Worn Shortsword"); p.ItemFrame.Item.icon:SetTexture("Icon1") end
		place(p.MoneyInputFrame, set.money, 24, 5); place(p.Dropdown, set.list, 24, 5); place(p.EditBox, set.box, 24, 8)
		place(p.ButtonContainer, true, 21, 12)
		-- GameDialog.lua:317-332 and :362-376.
		for n, b in ipairs(p.ButtonContainer.Buttons) do
			b:SetText(set.buttons[n] or ""); b:SetShown(set.buttons[n] ~= nil)
			if set.buttons[n] then b:Enable() end
		end
		if set.off then p.ButtonContainer.Buttons[set.off]:Disable() end
		p.Separator:SetShown(set.extra ~= nil); place(p.ExtraButton, set.extra, 21, 26); p.ExtraButton:SetText(set.extra or "")
		p.CloseButton:SetShown(set.close or false)
		p:SetSize(set.close and 420 or 320, y + 16)
		p:Show()
		-- Blizzard_StaticPopup/StaticPopupGamepad.lua:47-82, at the first opening.
		local Mode = options.gamepad and env.GamepadMode
		if Mode and Mode.AddGamepadIconToButton and not p.gamepadIcons then
			local icons, buttons = {}, p.ButtonContainer.Buttons
			for n, key in ipairs({ "PAD1", "PAD2", "PAD3", "PAD4" }) do icons[key] = Mode.AddGamepadIconToButton(buttons[n], key) end
			icons.PADDDOWN = Mode.AddGamepadIconToButton(p.ExtraButton, "PADDDOWN")
			rawset(p, "gamepadIcons", icons)
			client.popupIcons = client.popupIcons or {}; client.popupIcons[p] = icons
		end
		return p
	end
end
