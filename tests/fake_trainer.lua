-- Someone who teaches, the stable and the two flight maps, built like Blizzard_TrainerUI/Mainline,
-- Blizzard_StableUI/Camelot, Blizzard_UIPanels_Game/Shared/TaxiFrame and Blizzard_FlightMap.
-- client:trainer(rows, data) loads the window the first time: rows = { { name, icon, sub, need, cost, state = "unavailable" or
-- "used", poor = true, chosen = true } or { heading, folded = true } }, data = { rank, most, step = row, points = 12 }.
-- client:stable(pets, data): pets = { { name, icon, level, family, loyalty, mood } }, data = { slots, chosen, poor }.
-- client:taxi() and client:flights().
return function(_, client, env)
	local B, P = client.build, client.parts
	local at, child, pic, words = B.at, B.child, B.pic, B.words
	local before = #client.widgets
	local SMALL = 10
	-- The first two are there from the start, the others load late.
	local waiting, register = {}, env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name == "Blizzard_TrainerUI" or name == "Blizzard_FlightMap" then waiting[name] = fn else register(name, fn) end
	end
	local function arrive(name) if waiting[name] then waiting[name](); waiting[name] = nil end end
	local function late(make) local first = #client.widgets; local w = make(); client:remember(first); return w end
	-- MoneyFrame_Update: each part is as wide as its number and its coin.
	local COINS = { GoldButton = { 0.95, 0.78, 0.2 }, SilverButton = { 0.75, 0.76, 0.8 }, CopperButton = { 0.75, 0.45, 0.25 } }
	local function fit(money, copper)
		local wide = 13
		local last
		for _, part in ipairs({ { "CopperButton", copper % 100 }, { "SilverButton", math.floor(copper / 100) % 100 }, { "GoldButton", math.floor(copper / 10000) } }) do
			local b, amount = money[part[1]], part[2]
			b:SetText(amount); b:SetWidth(b.words:GetStringWidth() + 13); b:SetShown(amount > 0)
			if amount > 0 then
				b:ClearAllPoints()
				if last then at(b, "RIGHT", last, "LEFT", -4, 0) else at(b, "RIGHT", -13, 0) end
				last, wide = b, wide + b:GetWidth() + 4
			end
		end
		money:SetWidth(wide); money:Show()
	end
	local function sums(money)
		for key, color in pairs(COINS) do
			local coin = money[key]:GetNormalTexture()
			coin:ClearAllPoints(); coin:SetSize(13, 13); at(coin, "RIGHT"); coin.painted = color
			money[key].words:ClearAllPoints(); at(money[key].words, "RIGHT", -13, 0)
		end
		return money
	end

	-- -------------------------------------------------------------- trainer
	local function service(parent, name, width, height)
		local b = client.windowButton(parent, name, width or 298, height or 47)
		b.icon = at(pic(b, nil, "OVERLAY", 36, 36), "LEFT", 6, 0)
		b.name = at(words(b, "", B.GOLD, 12), "TOPLEFT", b.icon, "TOPRIGHT", 6, -1); b.name:SetHeight(12); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
		b.subText = at(words(b, "", B.WHITE, SMALL), "LEFT", b.name, "LEFT", 0, -19); b.subText:SetWidth(240); b.subText:SetJustifyH("LEFT")
		b.nameSubText = at(words(b, "", B.GOLD, SMALL), "BOTTOMLEFT", b.name, "BOTTOMRIGHT", 5, -1); b.nameSubText:SetHeight(12)
		b.money = at(sums(B.money(b)), "TOPRIGHT", 5, -7)
		b.alternateCost = at(words(b, "", B.GOLD, SMALL), "BOTTOMRIGHT", b.money, "BOTTOMRIGHT", -15, 0); b.alternateCost:Hide()
		b.selectedTex = pic(b, "TrainerTextures", "OVERLAY", nil, nil, 1); b.selectedTex:Hide()
		b.lock = at(pic(b, "GuildFrame", "OVERLAY", 17, 21, 1), "BOTTOMRIGHT", b.icon, "BOTTOMRIGHT"); b.lock:Hide()
		b.disabledBG = pic(b, "Color", "BACKGROUND"); b.disabledBG:Hide()
		return b
	end
	local function heading(parent)
		local b = child(parent, "Button", nil, 298, 25)
		b.Label = at(words(b, "", B.GOLD, 12), "LEFT", 10, 2)
		for _, key in ipairs({ "LeftPiece", "RightPiece", "CenterPiece" }) do b[key] = pic(b, "Professions-recipe-header", "BACKGROUND") end
		b.CollapseIcon = at(pic(b, nil, "ARTWORK", 13, 13), "RIGHT", -10, 2)
		b.CollapseIconAlphaAdd = at(pic(b, nil, "HIGHLIGHT", 13, 13), "CENTER", b.CollapseIcon)
		return b
	end
	env.ClassTrainerFrame_InitServiceButton = function(b, s)
		b.icon:SetTexture(s[2]); b.icon:SetDesaturated(s.state == "unavailable")
		b.disabledBG:SetShown(s.state == "unavailable")
		b.name:SetText(s[1]); b.nameSubText:SetText(s[3] and "(" .. s[3] .. ")" or "")
		b.subText:SetText(s.state == "used" and "Already known" or s[4] and "Requires: " .. s[4] or "")
		local cost = s.state ~= "used" and s[5]
		if cost and not s.points then
			fit(b.money, cost); env.SetMoneyFrameColorByFrame(b.money, s.poor and "red" or "white")
		else b.money:SetWidth(1); b.money:Hide() end
		b.alternateCost:SetShown(s.points or false)
		if s.points then b.alternateCost:SetText(cost .. " TP"); b.alternateCost:SetTextColor(unpack(s.poor and { 1, 0.13, 0.13 } or { 1, 0.6, 0 })) end
		-- UpdateNameWidth in Blizzard_TrainerUI_Camelot.lua.
		local taken = b.money:IsShown() and b.money:GetWidth() or b.alternateCost:IsShown() and b.alternateCost:GetStringWidth() + 15 or 0
		local room = b:GetWidth() + 5 - taken - 48 - 5
		local width = math.max(1, math.min(b.name:GetUnboundedStringWidth(), room))
		b.name:SetWidth(width)
		local rest = room - width - 5
		b.nameSubText:SetShown(rest >= 1 and s[3] ~= nil)
		if b.nameSubText:IsShown() then b.nameSubText:SetWordWrap(false); b.nameSubText:SetWidth(math.min(b.nameSubText:GetUnboundedStringWidth(), rest)) end
		b.selectedTex:SetShown(s.chosen or false)
		if s.chosen then env.ClassTrainerTrainButton:SetEnabled(s.state == nil and not s.poor) end
		b:Hide(); b:Show()
	end
	env.ClassTrainerFrame_InitCategoryButton = function(b, s)
		b.Label:SetText(s[1])
		local function turn(folded)
			local atlas = folded and "Professions-recipe-header-expand" or "Professions-recipe-header-collapse"
			b.CollapseIcon:SetAtlas(atlas); b.CollapseIconAlphaAdd:SetAtlas(atlas)
		end
		turn(s.folded)
		b:SetScript("OnClick", function() s.folded = not s.folded; turn(s.folded) end)
		b:SetScript("OnEnter", function() b.Label:SetFontObject({ "Game", 12, B.WHITE }) end)
		b:SetScript("OnLeave", function() b.Label:SetFontObject({ "Game", 12, B.GOLD }) end)
	end
	local function makeTrainer()
		local w = B.window("ClassTrainerFrame", 338, 424)
		env.ClassTrainerFramePortrait = w.PortraitContainer.portrait
		env.ClassTrainerFrameMoneyBg = at(pic(w, "MoneyBorder", "ARTWORK", 148, 34), "BOTTOMLEFT", 5, -9)
		w.BG = pic(w, "TrainerTextures", "BACKGROUND")
		local bar = at(child(w, "StatusBar", "ClassTrainerStatusBar", 130, 18), "TOPLEFT", 64, -35)
		bar:SetStatusBarTexture("SkillsBar"); bar:SetStatusBarColor(0, 0, 1)
		for _, key in ipairs({ "Left", "Right", "Middle" }) do pic(bar, "Guild" .. key) end
		pic(bar, "Blue", "BACKGROUND")
		bar.rankText = at(words(bar, "", B.WHITE, SMALL), "CENTER")
		w.FilterDropdown = P.dropdown(w, "Settings"); w.FilterDropdown:ClearAllPoints(); at(w.FilterDropdown, "TOPRIGHT", -13, -35); w.FilterDropdown:SetWidth(100)
		w.FilterDropdown.Text:SetPoint("LEFT", 8, 0)
		w.TrainButton = at(B.button(w, "ClassTrainerTrainButton", "Train", 80), "BOTTOMRIGHT")
		w.money = at(sums(B.money(w)), "RIGHT", env.ClassTrainerFrameMoneyBg, "RIGHT", 8, 6)
		w.trainingPoints = at(child(w, nil, nil, 128, 13), "LEFT", env.ClassTrainerFrameMoneyBg, "LEFT", 8, 6)
		w.trainingPoints.text = at(words(w.trainingPoints, "", B.GOLD, SMALL), "LEFT")
		w.skillStepButton = at(service(w, "ClassTrainerFrameSkillStepButton", 316, 40), "TOPLEFT", w.Inset, "TOPLEFT", 6, -5); w.skillStepButton:Hide()
		w.bottomInset = B.inset(w, "ClassTrainerFrameBottomInset"); w.bottomInset:Hide()
		at(w.bottomInset, "TOPLEFT", w.Inset, "BOTTOMLEFT", 0, -3); at(w.bottomInset, "BOTTOMRIGHT", w, "BOTTOMRIGHT", -6, 26)
		client.meterList(w, 5, -5, -25, 5, w.Inset)
		w.ScrollBox:ClearAllPoints(); w.ScrollBox:SetSize(302, 330); w.ScrollBox:SetFrameStrata("HIGH"); w.ScrollBar:SetFrameStrata("HIGH")
		w.ScrollBox.pad = { 1, 0, 1, 0 }
		return w
	end
	function client:trainer(rows, data)
		data = data or {}
		local w = env.ClassTrainerFrame or late(makeTrainer)
		arrive("Blizzard_TrainerUI")
		w:Show(); w:SetTitle(data.title or "Trainer")
		local box, step = w.ScrollBox, data.step
		box:ClearAllPoints()
		at(box, "TOPLEFT", step and w.bottomInset or w.Inset, "TOPLEFT", 5, -5); box:SetHeight(step and 278 or 330)
		w.bottomInset:SetShown(step ~= nil)
		at(w.Inset, "BOTTOMRIGHT", w, step and "TOPRIGHT" or "BOTTOMRIGHT", -6, step and -107 or 26)
		if step then env.ClassTrainerFrame_InitServiceButton(w.skillStepButton, step) else w.skillStepButton:Hide() end
		local bar = env.ClassTrainerStatusBar
		bar:SetShown(data.rank ~= nil)
		if data.rank then bar:SetMinMaxValues(1, data.most); bar:SetValue(data.rank); bar.rankText:SetText(data.rank .. "/" .. data.most) end
		fit(w.money, 123456); w.money:SetShown(not data.points); w.trainingPoints:SetShown(data.points ~= nil)
		w.trainingPoints.text:SetText("Training Points: " .. (data.points or 0))
		-- The view hands out rows by their template.
		local makers = {}
		for i, s in ipairs(rows) do
			local head = s[2] == nil
			local old = box.rows[i]
			if old and (old.Label ~= nil) ~= head then old:Hide(); box.rows[i] = nil end
			makers[i] = { new = head and heading or service, fill = function(row) env[head and "ClassTrainerFrame_InitCategoryButton" or "ClassTrainerFrame_InitServiceButton"](row, s) end }
		end
		client:rows(box, makers)
		return w
	end

	-- --------------------------------------------------------------- stable
	local pets, stable = {}, { slots = 1, chosen = 1 }
	env.C_StableInfo = { GetStablePetInfo = function(id) local p = pets[id]; return p and { name = p[1], icon = p[2], level = p[3], familyName = p[4] } or nil end,
		GetNumStableSlots = function() return stable.slots end, GetNextStableSlotCost = function() return 50000 end }
	local w = P.window("PetStableFrame", 384, 522)
	w.TitleContainer:ClearAllPoints(); at(w.TitleContainer, "TOPLEFT", 58, -1); at(w.TitleContainer, "TOPRIGHT", -24, -1)
	at(words(w, "", B.GOLD, 16, "PetStableLevelText"), "TOP", 0, -31)
	at(words(w, "", B.WHITE, 12, "PetStableLoyaltyText"), "TOP", env.PetStableLevelText, "BOTTOM", 0, -3)
	at(words(w, "Would you like to purchase another slot?", B.GOLD, SMALL, "PetStableSlotText"), "BOTTOM", 0, 60)
	at(words(w, "Cost:", B.GOLD, 12, "PetStableCostLabel"), "BOTTOMLEFT", 100, 35)
	at(pic(w, "ui-stables-footer-bg", "BACKGROUND", 376, 132), "BOTTOMLEFT", 4, 20); at(pic(w, "ui-stables-subheader-bg", "BACKGROUND", 376, 50), "TOPLEFT", 4, -20)
	w.insideFrameBottom = at(pic(w, "common-insideframe", "BORDER", 374, 126), "BOTTOMLEFT", 4, 22)
	local scene = child(w); w.modelScene = scene
	at(scene, "TOPLEFT", 6, -72); at(scene, "BOTTOMRIGHT", -6, 150)
	scene.Background, scene.PetShadow = pic(scene, "ui-stables-pet-model-bg", "BACKGROUND"), at(pic(scene, "perks-char-shadow", "ARTWORK", 410, 90), "CENTER", -8, -80)
	scene.PetShadow:SetAlpha(0.6)
	scene.ControlFrame = at(child(scene, nil, nil, 160, 32), "TOP", 0, -10)
	for i, key in ipairs({ "zoomInButton", "zoomOutButton", "rotateLeftButton", "rotateRightButton", "resetButton" }) do
		scene.ControlFrame[key] = at(client.windowButton(scene.ControlFrame, nil, 32, 32), "LEFT", (i - 1) * 32, 0)
		scene.ControlFrame[key].Icon = pic(scene.ControlFrame[key], "sign")
	end
	scene.Inset = B.inset(scene); scene.Inset:SetAllPoints(scene)
	scene.PetModelSceneShadow = child(scene); pic(scene.PetModelSceneShadow, "Shadow")
	w.diet = at(child(w, nil, nil, 24, 23), "TOPLEFT", scene, "TOPLEFT", 14, -18)
	w.diet.Texture = pic(w.diet, nil)
	function w.diet:UpdateHappiness() self.Texture:SetAtlas(({ "UI-PetMad", "UI-PetNeutral", "UI-PetHappiness" })[(pets[stable.chosen] or {})[6] or 3]) end
	local bar = at(child(w, nil, "PetStableFrameExpBar", 257, 29), "BOTTOM", scene, "BOTTOM", 0, 10); w.expBar = bar
	pic(bar, "common-stat-bar-BG", "BACKGROUND")
	bar.FillArea = child(bar); at(bar.FillArea, "TOPLEFT", 6, 0); at(bar.FillArea, "BOTTOMRIGHT", -6, 0)
	bar.Fill = bar:CreateTexture(nil, "BORDER"); bar.Fill:SetAtlas("common-stat-bar-white"); bar.Fill:SetSize(10, 15); at(bar.Fill, "LEFT", bar.FillArea, "LEFT")
	bar.Mask = bar:CreateMaskTexture(); bar.Fill:AddMaskTexture(bar.Mask)
	bar.Text = at(words(bar, "", B.WHITE, 12), "CENTER")
	function bar:SetFillPercent(p) self.Fill:SetShown(p > 0); self.Fill:SetWidth(p * self.FillArea:GetWidth()) end
	local slots = {}
	for i, name in ipairs({ "PetStableCurrentPet", "PetStableStabledPet1", "PetStableStabledPet2" }) do
		local s = client.windowButton(w, name, 37, 37, "CheckButton")
		s:GetNormalTexture():SetTexture(nil)
		slots[i], s.GetID = s, function() return i end
		env[name .. "IconTexture"] = pic(s, nil, "BORDER")
		for key, layer in pairs({ currentGlow = "BACKGROUND", genericPetIcon = "BACKGROUND", unlockedBackground = "ARTWORK", currentBackground = "ARTWORK", lockedBackground = "ARTWORK", lockIcon = "ARTWORK" }) do
			s[key] = at(pic(s, "ui-stables-" .. key, layer, 50, 50), "CENTER"); s[key]:Hide()
		end
		function s:Update()
			local pet, open = env.C_StableInfo.GetStablePetInfo(i), i == 1 or i - 2 < stable.slots
			env[name .. "IconTexture"]:SetTexture(pet and pet.icon or 0)
			self.lockedBackground:SetShown(not open); self.unlockedBackground:SetShown(i > 1 and open); self.currentBackground:SetShown(i == 1)
			self.lockIcon:SetShown(not open); self.genericPetIcon:SetShown(open); self.currentGlow:SetShown(i == 1)
		end
	end
	at(slots[1], "TOP", scene, "BOTTOM", -69, -34); at(slots[2], "LEFT", slots[1], "RIGHT", 53, 0); at(slots[3], "LEFT", slots[2], "RIGHT", 15, 0)
	slots[1].Text = at(words(slots[1], "Current Pet", B.GOLD, SMALL), "BOTTOM", slots[1], "TOP", 0, 6)
	slots[2].Text = at(words(slots[2], "Stabled Pets", B.GOLD, SMALL), "BOTTOM", slots[2], "TOP", 24, 6)
	w.purchaseButton = at(B.button(w, nil, "Purchase", 105), "BOTTOMRIGHT", -85, 31)
	local money, cost = sums(B.money(w, "PetStableMoneyFrame")), sums(B.money(w, "PetStableCostMoneyFrame"))
	at(money, "BOTTOMRIGHT", -6, 8); at(cost, "LEFT", env.PetStableCostLabel, "RIGHT")
	fit(money, 123456); fit(cost, 50000)
	money.Border = child(money); for _ = 1, 3 do pic(money.Border, "common-coinbox") end
	function w.purchaseButton:Update()
		self:SetShown(stable.slots < 2)
		for _, name in ipairs({ "PetStableCostLabel", "PetStableCostMoneyFrame", "PetStableSlotText" }) do env[name]:SetShown(stable.slots < 2) end
		if stable.slots < 2 then
			self:SetEnabled(not stable.poor)
			-- The game hands over the parts of a color, which gives the font for "white".
			for _, key in ipairs({ "GoldButton", "SilverButton", "CopperButton" }) do cost[key]:SetNormalFontObject({ font = "Game", fontSize = 12, painted = B.WHITE }) end
		end
	end
	for _, name in ipairs({ "BottomDividerFrame", "TopDividerFrame" }) do
		w[name] = child(w); w[name]:SetAllPoints(w); w[name]:SetFrameLevel(500)
		w[name].horzDivider = at(pic(w[name], "ui-stables-horz-divider", "OVERLAY", 372, 12), "TOP", scene, name == "BottomDividerFrame" and "BOTTOM" or "TOP", 0, 6)
	end
	function client:stable(list, data)
		pets, stable = list, { slots = data and data.slots or 1, chosen = data and data.chosen or 1, poor = data and data.poor }
		w:Show(); w.TitleContainer.TitleText:SetText("Stables")
		local pet = pets[stable.chosen]
		w.diet:UpdateHappiness()
		if pet then
			env.PetStableLevelText:SetText(pet[1] .. " Level " .. pet[3] .. " " .. pet[4]); env.PetStableLoyaltyText:SetText("(Loyalty Level 6) " .. pet[5])
		end
		for i, slot in ipairs(slots) do slot:SetChecked(i == stable.chosen); slot:Update() end
		bar:SetShown(pet ~= nil); bar.Text:SetText("XP 1200 / 4000"); bar:SetFillPercent(0.3)
		w.purchaseButton:Update()
		at(slots[1], "TOP", scene, "BOTTOM", -69, stable.slots < 2 and -34 or -48)
		return w
	end

	-- -------------------------------------------------------------- flights
	local taxi = at(child(env.UIParent, "Frame", "TaxiFrame", 590, 608), "TOPLEFT", 16, -116)
	taxi:SetFrameLevel(10); taxi:Hide()
	for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner", "BotRightCorner", "BottomBorder", "LeftBorder", "RightBorder", "Bg", "TitleBg", "TopTileStreaks", "InsetBorderTop", "InsetBorderLeft" }) do
		taxi[key] = pic(taxi, key, "BORDER")
	end
	taxi.TitleText = at(words(taxi, "", B.GOLD, 12), "TOP", -6, -4)
	taxi.InsetBg = pic(taxi, "TaxiMap", "BACKGROUND"); taxi.InsetBg:ClearAllPoints(); at(taxi.InsetBg, "TOPLEFT", 4, -24); at(taxi.InsetBg, "BOTTOMRIGHT", -6, 4)
	taxi.InsetBg.painted = { 0.25, 0.3, 0.22 }
	taxi.CloseButton = at(client.windowButton(taxi, nil, 32, 32), "TOPRIGHT", 4, 5)
	function client:taxi() taxi:Show(); taxi.TitleText:SetText("Dun Morogh, Ironforge"); return taxi end

	local function makeFlights()
		local f = at(child(env.UIParent, "Frame", "FlightMapFrame", 1004, 689), "CENTER")
		f:SetFrameLevel(10); f:Hide()
		local border = child(f); border:SetAllPoints(f); f.BorderFrame = border
		border.NineSlice = child(border); pic(border.NineSlice, "Metal")
		border.PortraitContainer = child(border); border.PortraitContainer.portrait = at(pic(border.PortraitContainer, "Feather", "OVERLAY", 62, 62), "TOPLEFT", border, "TOPLEFT", -5, 7)
		border.TitleContainer = child(border, nil, nil, 1, 20); at(border.TitleContainer, "TOPLEFT", 58, -1); at(border.TitleContainer, "TOPRIGHT", -24, -1)
		border.TitleContainer.TitleText = at(words(border.TitleContainer, "Flight Map", B.WHITE), "TOP", 0, -5)
		border.CloseButton = at(client.windowButton(border, nil, 28, 28), "TOPRIGHT", 0, 3)
		border.TopTileStreaks, border.TopBorder, border.Underlay = pic(border, "Streaks", "BORDER"), pic(border, "AdventureMap_TopBorder", "BORDER"), pic(border, "Shade")
		border.Underlay:Hide()
		border.Bg = pic(f, "Black", "BACKGROUND")
		f.ScrollContainer = child(f); at(f.ScrollContainer, "TOPLEFT", 0, -22); at(f.ScrollContainer, "BOTTOMRIGHT", 0, 0)
		f.ScrollContainer.map = pic(f.ScrollContainer, "Continent", "BACKGROUND"); f.ScrollContainer.map.painted = { 0.25, 0.3, 0.22 }
		return f
	end
	function client:flights() local f = env.FlightMapFrame or late(makeFlights); arrive("Blizzard_FlightMap"); f:Show(); return f end
	client:remember(before)
end
