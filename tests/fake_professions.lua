-- The game's window of the professions, built like Blizzard_Professions on Forever. The game loads it
-- when it is opened: client:professions(page, data) does that the first time, then shows the page.
-- page: "book" or "craft". data: { have = 3 (professions with a tab), reagents = { quality or false } }.
return function(Fake, client, env, options)
	local GOLD = { 1, 0.82, 0 }
	local function at(w, ...) w:SetPoint(...); return w end
	local function child(parent, kind, width, height, name)
		local f = env.CreateFrame(kind or "Frame", name, parent)
		f:SetSize(width or 1, height or 1)
		return f
	end
	local function picture(frame, key, layer, width, height)
		local t = frame:CreateTexture(nil, layer or "ARTWORK")
		t:SetAtlas("Game" .. key)
		if width then t:SetSize(width, height) else t:SetAllPoints(frame) end
		frame[key] = t
		return t
	end
	local function words(frame, key, text, size, color)
		local f = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		f.fontSize = size or 12
		f:SetText(text or "")
		f:SetTextColor(unpack(color or GOLD))
		frame[key] = f
		return f
	end
	local function button(frame, key, width, height, kind)
		local b = client.windowButton(frame, nil, width, height, kind)
		if key then frame[key] = b end
		return b
	end
	env.ITEM_QUALITY_COLORS = env.ITEM_QUALITY_COLORS or {}
	env.ITEM_QUALITY_COLORS[2] = env.ITEM_QUALITY_COLORS[2] or { r = 0.12, g = 1, b = 0 }
	env.ITEM_QUALITY_COLORS[3] = env.ITEM_QUALITY_COLORS[3] or { r = 0, g = 0.44, b = 0.87 }

	local waiting = {}
	local before = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_Professions" then return before(name, fn) end
		if env.ProfessionsFrame then fn() else waiting[#waiting + 1] = fn end
	end

	local function scroll(pane)
		local box = child(pane)
		box.told, box.rows, box.data, box.pad = {}, {}, {}, { 0, 0, 0, 0 }
		function box:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
		pane.ScrollBox = box
		local bar = child(pane, nil, 8, 100)
		pane.ScrollBar = bar
		bar.Track = child(bar, nil, 8, 80)
		bar.Track.Thumb = child(bar.Track, "Button", 8, 20)
		picture(bar.Track.Thumb, "Middle")
		bar.Back, bar.Forward = child(bar, "Button"), child(bar, "Button")
		return box
	end

	local function rankBar(parent, key, width, off, from)
		local bar = child(parent, nil, width, 18)
		parent[key] = bar
		bar.overrideMaskRightOffset = off
		picture(bar, "Background"); picture(bar, "Border"); picture(bar, "Flare")
		at(picture(bar, "Fill", "ARTWORK", 441, 18), "TOPLEFT", from or 2, -3)
		bar.Mask = bar:CreateMaskTexture()
		at(bar.Mask, "LEFT", bar.Fill, "LEFT", 1, 0)
		bar.Fill:AddMaskTexture(bar.Mask)
		-- The game takes a width below 0 here.
		local size = bar.Mask.SetWidth
		function bar.Mask:SetWidth(width) if width < 0 then self.width = width else size(self, width) end end
		bar.Rank = child(bar)
		words(bar.Rank, "Text", "Cooking 1/300")
		picture(button(bar, "ExpansionDropdownButton", 19, 19), "Texture")
		function bar:Update(share)
			self.Fill:SetAtlas("GameFill"); self.Flare:SetAtlas("GameFlare")
			self.ratio = share
			self.Mask:SetWidth(self:GetWidth() * share + (self.overrideMaskRightOffset or 0))
		end
		return bar
	end

	local function castButton(card)
		local b = button(card, nil, 40, 40, "CheckButton")
		b.explicit = true
		b:protect()
		for _, key in ipairs({ "IconTexture", "IconTextureOverlay", "Flash", "IconBorder" }) do picture(b, key) end
		b.highlightTexture = b:GetHighlightTexture()
		b.OutlineMask = b:CreateMaskTexture()
		b.IconTexture:AddMaskTexture(b.OutlineMask)
		at(words(b, "spellString", "Cooking"), "LEFT", b, "RIGHT", 5, 7):SetWidth(100)
		at(words(b, "subSpellString", "Apprentice", 10), "TOPLEFT", b.spellString, "BOTTOMLEFT", 0, -1)
		b.cooldown = child(b, "Cooldown")
		function b:UpdateButton(passive)
			self.highlightTexture:SetTexture("GameLight")
			self.IconTextureOverlay:SetAtlas("GameFrame")
			if passive then self.spellString:SetTextColor(0.77, 0.64, 0) else self.spellString:SetTextColor(1, 0.82, 0) end
		end
		return b
	end

	local function sideTab(window)
		local tab = child(window, nil, 64, 55)
		for _, key in ipairs({ "Background", "SelectedTexture", "TabGlow", "HighlightTexture" }) do picture(tab, key) end
		at(picture(tab, "Icon", "ARTWORK", 50, 50), "CENTER", -4, 0)
		tab.Mask = tab:CreateMaskTexture()
		tab.Icon:AddMaskTexture(tab.Mask)
		function tab:SetChecked(on) self.SelectedTexture:SetShown(on); self.Icon:SetSize(50, 50) end
		return tab
	end

	local function itemButton(parent, key, size)
		local b = button(parent, key, size, size)
		for _, name in ipairs({ "icon", "Icon", "SlotBackground", "IconBorder" }) do picture(b, name) end
		b.IconBorder:Hide()
		words(b, "Count", "3")
		function b:SetItemButtonQuality(quality)
			self.IconBorder:SetShown(quality ~= nil)
			local c = quality and env.ITEM_QUALITY_COLORS[quality]
			if c then self.IconBorder:SetVertexColor(c.r, c.g, c.b, 1) end
		end
		return b
	end

	local function newSlot(form)
		local slot = child(form, nil, 160, 50)
		words(slot, "Name", "Linen Cloth", 12, { 1, 1, 1 })
		button(slot, "Checkbox", 23, 23, "CheckButton")
		local b = itemButton(slot, "Button", 39)
		function b:SetSlotQuality(quality) self.IconBorder:Show(); self.IconBorder:SetAtlas("GameQuality" .. quality); self.IconBorder:SetVertexColor(1, 1, 1, 1) end
		function b:Update() end
		function b:SetModifyingRequired(on)
			self.showLargeAddIcon = on
			self:GetNormalTexture():SetAlpha(1)
			self:SetNormalTexture("GameSlot"); self:SetPushedTexture(on and "GamePlusHeld" or "GameHeld"); self:SetHighlightTexture("GameLight")
		end
		function b:SetReagent(quality)
			self.reagent = { itemID = quality }
			if quality then self:SetSlotQuality(quality) else self.reagent = nil; self.IconBorder:Hide() end
			self:Update()
		end
		return slot
	end

	local CARDS = { "PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3" }

	local function load()
		env.C_Item = env.C_Item or {}
		-- Items here are named by their quality.
		env.C_Item.GetItemQualityByID = function(id) return id end
		env.PaperDollItemSlotButton_Update = env.PaperDollItemSlotButton_Update or function() end
		local window = client.windowFrame("ProfessionsFrame", 673, 594)
		window.ProfessionsOverviewTab = at(sideTab(window), "TOPLEFT", window, "TOPRIGHT", 0, -60)
		window.rightProfessionTabs = {}
		for i = 1, 7 do
			local tab = sideTab(window)
			at(tab, "TOPLEFT", window.rightProfessionTabs[i - 1] or window.ProfessionsOverviewTab, "BOTTOMLEFT", 0, -2)
			window.rightProfessionTabs[i] = tab
		end
		function window:RefreshRightTabs() for i, tab in ipairs(self.rightProfessionTabs) do tab:SetShown(i <= self.have) end end
		function window:RightTabSelected(which)
			self.ProfessionsOverviewTab:SetChecked(which == self.ProfessionsOverviewTab)
			for _, tab in ipairs(self.rightProfessionTabs) do tab:SetChecked(tab == which) end
		end

		-- ------------------------------------------------------------- the book
		local book = child(window)
		book:SetAllPoints(window)
		window.BookPage = book
		local content = child(book)
		content:SetAllPoints(book)
		book.ProfessionsContentFrame = content
		for i, key in ipairs(CARDS) do
			local main = i <= 2
			local card = child(content, nil, main and 664 or 225, main and 142 or 275)
			content[key] = card
			if i == 1 then at(card, "TOPLEFT", 5, -41)
			elseif i <= 3 then at(card, "TOPLEFT", content[CARDS[i - 1]], "BOTTOMLEFT", 0, i == 2 and 5 or 4)
			else at(card, "TOPLEFT", content[CARDS[i - 1]], "TOPRIGHT", -6, 0) end
			picture(card, "Background", "BACKGROUND")
			for key, text in pairs({ ProfessionName = "Cooking", missingHeader = "First Profession" }) do at(words(card, key, text), main and "TOPLEFT" or "TOP", main and 20 or 0, -24) end
			words(card, "missingText", "Visit a trainer.")
			card.spellButtons = {}
			for n = 1, main and 2 or 4 do card.spellButtons[n] = castButton(card) end
			card.isPrimary, card.SpellButton1, card.SpellButton2 = main or nil, card.spellButtons[1], card.spellButtons[2]
			for n, b in ipairs(card.spellButtons) do
				if n == 1 then at(b, "BOTTOMLEFT", main and 15 or 20, main and 10 or 25) else at(b, "BOTTOMLEFT", card.spellButtons[n - 1], "TOPLEFT") end
			end
			local bar = rankBar(card, "StatusBar", main and 441 or 190, main and -7 or -5)
			if main then at(bar, "RIGHT", -40, 0) else at(bar, "TOP", 0, -47) end
			if main then
				words(card, "specialization")
				local gone = at(button(card, "UnlearnButton", 20, 20), "LEFT", bar, "RIGHT", 1, -4)
				picture(gone, "Icon"); picture(gone, "Overlay")
			end
		end
		-- two: how many spells the first two have.
		function book:Update(two)
			for _, key in ipairs(CARDS) do
				local card = content[key]
				if card.isPrimary then
					card.SpellButton1:SetPoint("BOTTOMLEFT", 15, two and 60 or 46)
					if two then card.SpellButton2:ClearAllPoints(); card.SpellButton2:SetPoint("BOTTOMLEFT", 15, 10) end
				end
				card.Background:SetAtlas("GameCard")
				card.StatusBar:Update(0.5)
				for n, b in ipairs(card.spellButtons) do b:UpdateButton(n == 2) end
			end
		end

		-- ------------------------------------------------------------- the list
		local page = child(window)
		page:SetAllPoints(window)
		page:Hide()
		window.CraftingPage = page
		picture(page, "Template2", "BACKGROUND")
		page.TutorialButton = client.windowHelp(page)
		at(rankBar(page, "RankBar", 453, nil, 5), "TOPLEFT", 110, -40)
		local list = child(page, nil, 304, 1)
		page.RecipeList = list
		at(list, "TOPLEFT", 5, -72); at(list, "BOTTOMLEFT", 5, 5)
		picture(list, "Background", "BACKGROUND")
		list.BackgroundNineSlice = child(list)
		words(list, "NoResultsText", "None")
		local filter = button(list, "FilterDropdown", 90, 22)
		picture(filter, "Background"); words(filter, "Text", "Filter")
		picture(button(filter, "ResetButton", 20, 20), "Icon")
		client.windowSearch(list, 20)
		if client.fieldSign then client.fieldSign(list.SearchBox, "GamepadFocusIcon", "PADBACK", 28); client.fieldSign(filter, "GamepadFocusIcon", "PADFORWARD", 28) end
		scroll(list)

		-- ------------------------------------------------------------- the recipe
		local form = child(page, nil, 360, 484)
		page.SchematicForm = form
		at(form, "TOPLEFT", list, "TOPRIGHT", 2, 0)
		picture(form, "Background", "BACKGROUND"); picture(form, "MinimalBackground", "BACKGROUND"); picture(form, "Inside", "BORDER")
		form.NineSlice = child(form)
		local output = itemButton(form, "OutputIcon", 47)
		output.Icon:ClearAllPoints(); output.Icon:SetSize(53, 53); output.Icon:SetPoint("CENTER")
		output.CircleMask = output:CreateMaskTexture()
		output.Icon:AddMaskTexture(output.CircleMask)
		picture(output, "CountShadow")
		for _, key in ipairs({ "OutputText", "OutputSubText", "RequiredTools", "Description" }) do words(form, key, key) end
		words(form, "Cooldown", "Cooldown", 10, { 1, 0.1, 0.1 })
		for _, key in ipairs({ "Reagents", "OptionalReagents", "FinishingReagents" }) do form[key] = child(form); words(form[key], "Label", key) end
		form.RecipeSourceButton, form.FirstCraftBonus = child(form, "Button"), child(form)
		words(form.RecipeSourceButton, "Text", "Not learned"); words(form.FirstCraftBonus, "Text", "First")
		for _, key in ipairs({ "TrackRecipeCheckbox", "AllocateBestQualityCheckbox" }) do words(button(form, key, 30, 29, "CheckButton"), "Text", "Track") end
		local details = child(form, nil, 200, 200)
		form.Details = details
		for _, key in ipairs({ "BackgroundTop", "BackgroundMiddle", "BackgroundBottom", "BackgroundMinimized", "Line" }) do picture(details, key) end
		words(details, "Label", "Details")
		details.StatLines = child(details)
		for _, key in ipairs({ "DifficultyStatLine", "SkillStatLine", "ConcentrationStatLine" }) do
			local line = child(details.StatLines)
			details.StatLines[key] = line
			words(line, "LeftLabel", "Skill"); words(line, "RightLabel", "12")
		end
		local active, made = {}, {}
		form.reagentSlotPool = { EnumerateActive = function() return pairs(active) end }
		function form:Init(reagents)
			for slot in pairs(active) do active[slot] = nil end
			for i, quality in ipairs(reagents) do
				made[i] = made[i] or newSlot(self)
				active[made[i]] = true
				made[i].Button:SetModifyingRequired(self.choose or false)
				made[i].Button:SetReagent(quality)
			end
			output:SetItemButtonQuality(3)
			self.made = made
		end

		-- ------------------------------------------------------------- making it
		for _, key in ipairs({ "CreateButton", "CreateAllButton", "ViewGuildCraftersButton" }) do picture(button(page, key, 80, 28), "Left") end
		at(page.CreateButton, "BOTTOMRIGHT", -9, 7)
		at(page.CreateAllButton, "BOTTOMLEFT", page, "BOTTOMRIGHT", -362, 7)
		local amount = child(page, "EditBox", 31, 20)
		page.CreateMultipleInputBox = amount
		at(amount, "BOTTOMLEFT", page, "BOTTOMRIGHT", -185, 11)
		amount.font, amount.fontSize = "Fonts\\FRIZQT__.TTF", 12
		picture(amount, "Left")
		at(button(amount, "IncrementButton", 23, 22), "LEFT", amount, "RIGHT"); at(button(amount, "DecrementButton", 23, 22), "RIGHT", amount, "LEFT", -6, 0)
		local link = at(button(page, "LinkButton", 23, 23), "LEFT", page.RankBar, "RIGHT", -2, -4)
		picture(link, "Icon"); picture(link, "Background")
		page.InventorySlots = {}
		-- The tools worn for it: client.worn[number of the slot] = icon.
		for i = 1, 3 do
			page.InventorySlots[i] = itemButton(page, nil, 37)
			page.InventorySlots[i].GetID = function() return 19 + i end
		end
		client.worn = {}
		local others = env.GetInventoryItemTexture
		env.GetInventoryItemTexture = function(unit, id) return client.worn[id] or others(unit, id) end
		page.GearSlotDivider = child(page)
		picture(page.GearSlotDivider, "Line")

		local log = child(page, nil, 220, 290)
		page.CraftingOutputLog = log
		log:Hide()
		log.NineSlice, log.Bg, log.TitleContainer = child(log), child(log), child(log)
		picture(log.Bg, "BottomLeft")
		words(log.TitleContainer, "TitleText", "Results")
		button(log, "ClosePanelButton", 28, 28)
		scroll(log)
		local guild = child(page, nil, 260, 353)
		page.GuildFrame = guild
		guild:Hide()
		picture(guild, "Bg"); words(guild, "Title", "Crafters")
		guild.Container = child(guild)
		guild.Container.NineSlice = child(guild.Container)
		scroll(guild.Container)
	end

	-- One row of the list of recipes, as the game makes them.
	local function heading(name, folded)
		return { new = function(parent)
			local row = button(parent, nil, 270, 25)
			local fold = button(row, "CollapseButton", 20, 20)
			picture(fold, "Icon")
			function fold:UpdateCollapsedState(on) self.collapsed = on; self.Icon:SetAtlas("GameFold") end
			row.RankBar = child(row, "StatusBar", 58, 14)
			row.RankBar:SetStatusBarTexture("GameBar")
			for _, key in ipairs({ "BorderLeft", "BorderMid", "BorderRight" }) do picture(row.RankBar, key) end
			words(row.RankBar, "Rank", "")
			row:SetScript("OnLeave", function(self) self.words:SetTextColor(1, 0.82, 0) end)
			return row
		end, fill = function(row) row:SetText(name); row.words:SetTextColor(1, 0.82, 0); row.CollapseButton:UpdateCollapsedState(folded) end }
	end
	local function recipe(name, selected)
		return { new = function(parent)
			local row = child(parent, "Button", 270, 20)
			row.SkillUps = child(row, "Button", 26, 15)
			picture(row.SkillUps, "Icon"); words(row.SkillUps, "Text", "")
			words(row, "Label", ""); words(row, "Count", "")
			picture(row, "SelectedOverlay", "OVERLAY"); picture(row, "HighlightOverlay", "HIGHLIGHT")
			return row
		end, fill = function(row) row.Label:SetText(name); row.Label:SetTextColor(0.9, 0.8, 0.6); row.SelectedOverlay:SetShown(selected or false) end }
	end
	local function divider()
		return { new = function(parent)
			local row = child(parent, nil, 270, 30)
			words(row, "Label", "Not learned"); picture(row, "Line")
			return row
		end, fill = function() end }
	end

	function client:professions(which, data)
		data = data or {}
		if not env.ProfessionsFrame then
			-- The game may build its own windows in combat.
			client:asGame(load)
			for _, fn in ipairs(waiting) do fn() end
		end
		local window = env.ProfessionsFrame
		window.shown, window.have = true, data.have or 3
		window.BookPage.shown, window.CraftingPage.shown = which ~= "craft", which == "craft"
		window:RefreshRightTabs()
		window:RightTabSelected(which == "craft" and window.rightProfessionTabs[1] or window.ProfessionsOverviewTab)
		if which == "craft" then
			local page = window.CraftingPage
			page.RankBar:Update(0.25)
			client:rows(page.RecipeList.ScrollBox, { heading("Cloth", data.folded or false), recipe("Linen Bandage", true), recipe("Bolt of Linen"), divider() })
			page.SchematicForm:Init(data.reagents or { 2, 3 })
			for _, b in ipairs(page.InventorySlots) do env.PaperDollItemSlotButton_Update(b) end
		else
			-- The game may move its own buttons in combat.
			client:asGame(function() window.BookPage:Update(data.two) end)
		end
		return window
	end
	-- What was made, and who else can make it.
	function client:crafted(quality)
		local page = env.ProfessionsFrame.CraftingPage
		page.CraftingOutputLog:Show(); page.GuildFrame:Show()
		client:rows(page.CraftingOutputLog.ScrollBox, { { new = function(parent)
			local row = child(parent, nil, 157, 46)
			local box = child(row, nil, 157, 46)
			row.ItemContainer = box
			itemButton(box, "Item", 37)
			picture(box, "NameFrame"); picture(box, "BorderFrame"); words(box, "Text", "Linen Bandage")
			return row
		end, fill = function() end } })
		page.CraftingOutputLog.ScrollBox.rows[1].ItemContainer.Item:SetItemButtonQuality(quality)
		client:rows(page.GuildFrame.Container.ScrollBox, { { new = function(parent) return button(parent, nil, 136, 16) end, fill = function(row) row:SetText("Torvald"); row.words:SetTextColor(0.2, 0.4, 1) end } })
		return page
	end
end
