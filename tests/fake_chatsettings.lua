-- The game's window for its chat, built like Blizzard_ChatFrame: Mainline/ChatConfigFrame and Shared/TextToSpeechFrame.
-- client:chatSettings(page, tab) opens a page: "Chat", "Combat", "Channels", "Other", "Speech", "SpeechTypes" or "SpeechChannels",
-- and one of the five tabs of the combat log. The rows are made when the player enters the world, those of the channels when they show.
return function(Fake, client, env)
	local B = client.build
	local at, child, pic, words, GOLD, WHITE = B.at, B.child, B.pic, B.words, B.GOLD, B.WHITE
	local before = #client.widgets
	env.FILTER_NAME = "Filter Name"

	local function put(w, ...) w:ClearAllPoints(); return at(w, ...) end
	local function box(parent, name, width, height)
		local f = child(parent, "Frame", name, width or 10, height or 10)
		f.NineSlice = child(f); f.NineSlice:SetAllPoints(f); pic(f.NineSlice, "Tooltip")
		return f
	end
	local function group(parent, name, title, colors)
		local f = box(parent, name)
		at(words(f, title or "", GOLD, 12, name .. "Title"), "BOTTOMLEFT", f, "TOPLEFT", 0, 2)
		if colors then at(words(f, "Color", GOLD, 10, name .. "ColorHeader"), "BOTTOM", f, "TOPLEFT", colors, 2) end
		return f
	end
	local function button(parent, name, width, height, kind)
		local b = client.windowButton(parent, name, width, height or width, kind)
		b.words:SetText("")
		function b:Enable() self:SetEnabled(true) end
		function b:Disable() self:SetEnabled(false) end
		if kind ~= "CheckButton" then b.GetCheckedTexture, b.GetDisabledCheckedTexture = nil, nil end
		return b
	end
	-- Its words are a text of its own, not that of the button.
	local function check(parent, name, text, size, kind)
		local c = button(parent, name, size or 24, nil, "CheckButton")
		for i, part in ipairs(c.children) do if part == c.words then table.remove(c.children, i) break end end
		function c:GetFontString() end
		local small = size == 20
		local label = words(c, text, WHITE, small and 10 or 12, name and name .. "Text")
		label:SetPoint("LEFT", c, "RIGHT", small and -2 or 0, 2)
		if kind == "radio" then c.GetPushedTexture, c.GetDisabledCheckedTexture = function() end, function() end end
		c:SetChecked(#(text or "") % 3 ~= 0)
		return c, label
	end
	local function swatch(parent, name, r, g, b)
		local s = button(parent, name, 16)
		local ground = pic(s, "White", "BACKGROUND", 14, 14); ground:SetPoint("CENTER"); env[name .. "SwatchBg"] = ground
		env[name .. "NormalTexture"] = s:GetNormalTexture()
		s:GetNormalTexture():SetTexture("ChatFrameColorSwatch"); s:GetNormalTexture():SetVertexColor(r, g, b)
		s:GetPushedTexture():SetTexture(nil); s:GetHighlightTexture():SetTexture(nil)
		return s
	end
	-- ColorSwatchTemplate: the game sets the sizes when it shows, and the color of the edge under the pointer.
	local function newSwatch(parent, name, r, g, b)
		local s = child(parent, "Button", name, 16, 16)
		s.SwatchBg, s.InnerBorder, s.Color = pic(s, "White", "BACKGROUND", 14, 14, -3), pic(s, "Black", "BACKGROUND", 12, 12, -2), pic(s, "White", "BACKGROUND", 10, 10, -1)
		for _, key in ipairs({ "SwatchBg", "InnerBorder", "Color" }) do s[key]:SetPoint("CENTER") end
		s.Color:SetVertexColor(r, g, b)
		s:SetScript("OnShow", function(self) self.SwatchBg:SetSize(14, 14); self.InnerBorder:SetSize(12, 12); self.Color:SetSize(10, 10) end)
		s:SetScript("OnEnter", function(self) self.SwatchBg:SetVertexColor(1, 0.82, 0, 1) end)
		return s
	end
	local COLORS = { { 1, 1, 1 }, { 1, 0.5, 1 }, { 0.25, 1, 0.25 }, { 1, 0.5, 0 }, { 0.67, 0.67, 1 }, { 1, 0.28, 0.04 }, { 0.1, 0.1, 0.3 } }
	local function color(i) return unpack(COLORS[(i - 1) % #COLORS + 1]) end

	-- ---------------------------------------------------------------- makers
	local ROWS = {
		plain = { 200, 26 }, small = { 200, 23 }, swatched = { 200, 26 }, wide = { 550, 26 }, movable = { 550, 23 },
	}
	env.ChatConfig_CreateCheckboxes = function(frame, list, template)
		local size, name = ROWS[template], frame:GetName() .. "Checkbox"
		for i, text in ipairs(list) do
			local row = env[name .. i]
			if not row then
				row = box(frame, name .. i, size[1], size[2])
				local label
				row.CheckButton, label = check(row, name .. i .. "Check"); row.CheckButton:SetPoint("LEFT", 5, 0)
				row.CheckButton.Text = label
				row.BlankText = at(words(row, "", WHITE), "LEFT", label, "LEFT"); row.BlankText:Hide()
				if template ~= "plain" and template ~= "small" then
					row.ColorSwatch = at(newSwatch(row, name .. i .. "ColorSwatch", color(i)), "LEFT", template == "swatched" and 178 or 348, 0)
				end
				if template == "movable" then
					row.CloseChannel = at(button(row, nil, 14), "RIGHT", -8, 0)
					row.ArtOverlay = child(row); row.ArtOverlay:SetAllPoints(row)
					row.ArtOverlay.GrayedOut = pic(row.ArtOverlay, "Black", "OVERLAY"); row.ArtOverlay.GrayedOut:Hide()
				end
			end
			put(row, "TOPLEFT", i > 1 and env[name .. i - 1] or frame, i > 1 and "BOTTOMLEFT" or "TOPLEFT", i > 1 and 0 or 4, i > 1 and 0 or -4)
			row:Show()
			row.CheckButton.Text:SetText(text); row.BlankText:SetText(text)
		end
		frame:SetSize(size[1] + 8, #list * size[2] + 8)
	end
	env.ChatConfig_CreateTieredCheckboxes = function(frame, list, columns, spacing)
		local name, down, count = frame:GetName() .. "Checkbox", 0, 0
		for i, entry in ipairs(list) do
			if not env[name .. i] then
				local c = check(frame, name .. i, entry[1])
				if i == 1 then at(c, "TOPLEFT", 4, -4)
				elseif columns and i % columns ~= 1 then at(c, "TOPLEFT", env[name .. i - 1], "TOPRIGHT", spacing, 0)
				else at(c, "TOPLEFT", env[name .. i - (columns or 1)], "BOTTOMLEFT", 0, down) end
				count, down = count + 1, 0
				for k = 2, #entry do
					local s = check(c, name .. i .. "_" .. k - 1, entry[k], 20)
					if k == 2 then at(s, "TOPLEFT", c, "BOTTOMLEFT", 15, 2)
					elseif k % 2 == 1 then at(s, "LEFT", env[name .. i .. "_" .. k - 2], "RIGHT", 60, 0)
					else at(s, "TOPLEFT", env[name .. i .. "_" .. k - 3], "BOTTOMLEFT", 0, 2) end
					count, down = count + 0.6, -(22 * math.ceil((#entry - 1) / 2) + 8)
				end
			end
		end
		if count > 0 then frame:SetSize(32, count * 24 + 8) end
	end
	env.ChatConfig_CreateColorSwatches = function(frame, list)
		local name = frame:GetName() .. "Swatch"
		for i, text in ipairs(list) do
			if not env[name .. i] then
				local row = box(frame, name .. i, 200, 26)
				at(words(row, text, WHITE, 12, name .. i .. "Text"), "LEFT", 7, 1)
				at(swatch(row, name .. i .. "ColorSwatch", color(i)), "RIGHT", -6, 0)
				at(row, "TOPLEFT", i > 1 and env[name .. i - 1] or frame, i > 1 and "BOTTOMLEFT" or "TOPLEFT", i > 1 and 0 or 4, i > 1 and 0 or -4)
			end
		end
		frame:SetSize(208, #list * 26 + 8)
	end

	-- ---------------------------------------------------------------- window
	local w = at(child(env.UIParent, "Frame", "ChatConfigFrame", 745, 605), "CENTER"); w:SetFrameStrata("HIGH"); w:Hide()
	w.Border = child(w); w.Border:SetAllPoints(w); w.Border:SetFrameLevel(w:GetFrameLevel()); for _ = 1, 9 do pic(w.Border, "DiamondMetal") end
	w.Header = at(child(w, nil, nil, 200, 39), "TOP", 0, 12)
	for _ = 1, 3 do pic(w.Header, "DiamondHeader") end
	w.Header.Text = at(words(w.Header, "Chat Settings"), "TOP", 0, -14)
	local side = box(w, "ChatConfigCategoryFrame"); at(side, "TOPLEFT", 12, -57); at(side, "BOTTOMRIGHT", w, "BOTTOMLEFT", 137, 35)
	local ground = box(w, "ChatConfigBackgroundFrame"); at(ground, "TOPLEFT", side, "TOPRIGHT", 1, 0); at(ground, "BOTTOMRIGHT", -12, 35)
	local PAGES = { "Chat", "Combat", "Channels", "Other", "Speech", "SpeechTypes", "SpeechChannels" }
	local FRAMES = { "ChatConfigChatSettings", "ChatConfigCombatSettings", "ChatConfigChannelSettings", "ChatConfigOtherSettings", "ChatConfigTextToSpeechSettings",
		"ChatConfigTextToSpeechMessageSettingsScroll", "ChatConfigTextToSpeechChannelSettings" }
	env.CHAT_CONFIG_CATEGORIES = FRAMES
	local function row(parent, name, text)
		local b = button(parent, name, 10, 16)
		b.NormalText, b.Highlight = b.words, b:GetHighlightTexture()
		if name then env[name .. "NormalText"] = b.words end
		b.words:SetText(text); put(b.words, "LEFT", 2, 1)
		return b
	end
	for i, text in ipairs({ "Chat", "Combat", "Global Channels", "Other", "Settings", "Chat", "Global Channels" }) do
		local b = row(side, "ChatConfigCategoryFrameButton" .. i, text)
		if i == 1 or i == 5 then at(b, "TOPLEFT", 5, -7); at(b, "TOPRIGHT", -5, -7)
		else local up = env["ChatConfigCategoryFrameButton" .. i - 1]; at(b, "TOPLEFT", up, "BOTTOMLEFT", 0, -1); at(b, "TOPRIGHT", up, "BOTTOMRIGHT", 0, -1) end
		b:SetScript("OnClick", function(self) env.ChatConfigCategory_OnClick(self) end)
	end
	env.ChatConfigCategory_OnClick = function(clicked)
		for i, name in ipairs(FRAMES) do env[name]:SetShown(env["ChatConfigCategoryFrameButton" .. i] == clicked) end
		put(ground, "TOPLEFT", side, "TOPRIGHT", 1, env.ChatConfigCombatSettings:IsShown() and -135 or 0); at(ground, "BOTTOMRIGHT", -12, 35)
		env.ChatConfig_ShowCombatTabs()
	end
	local function page(name, around) local p = at(child(w, "Frame", name, 10, 10), "TOPLEFT", around or ground); p:Hide(); return p end

	-- ---------------------------------------------------------------- tabs of the chat windows
	local manager = at(child(w, "Frame", "ChatConfigFrameChatTabManager", 1, 1), "BOTTOMLEFT", side, "TOPLEFT", 0, -2)
	w.ChatTabManager = manager
	local open, free, live = 1, {}, {}
	local paint = env.FCFTab_UpdateColors
	env.FCFTab_UpdateColors = function(tab, selected)
		if tab.ActiveLeft then for _, key in ipairs({ "ActiveLeft", "ActiveMiddle", "ActiveRight" }) do tab[key]:SetShown(selected or false) end end
		paint(tab, selected)
	end
	function manager:UpdateSelection() for i, tab in ipairs(live) do env.FCFTab_UpdateColors(tab, i == open) end end
	function manager:UpdateTabDisplay(names)
		for i = #live, 1, -1 do live[i]:Hide(); free[#free + 1] = table.remove(live) end
		for i, text in ipairs(names or { "General", "Combat Log", "Loot and trade" }) do
			local tab = table.remove(free)
			if not tab then
				tab = button(manager, nil, 64, 32)
				tab.Text = put(tab.words, "CENTER", 0, -5)
				for _, key in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight", "glow" }) do tab[key] = pic(tab, "ChatFrameTab") end
				tab:SetAlpha(0.6)
			end
			tab.Text:SetText(text); live[i] = tab; tab:Show()
			put(tab, "BOTTOMLEFT", i > 1 and live[i - 1] or manager, i > 1 and "BOTTOMRIGHT" or "TOPLEFT", i > 1 and 1 or 10, i > 1 and 0 or -1)
		end
		self:UpdateSelection()
		for _, tab in ipairs(live) do tab:SetWidth(tab.Text:GetStringWidth() + 20) end
	end
	manager:SetScript("OnShow", function(self) self:UpdateTabDisplay() end)
	function client:chatTab(i, names) open = i; manager:UpdateTabDisplay(names) end

	-- ---------------------------------------------------------------- chat, channels, other
	local chat, channels, other = page("ChatConfigChatSettings"), page("ChatConfigChannelSettings"), page("ChatConfigOtherSettings")
	at(group(chat, "ChatConfigChatSettingsLeft", "Displayed Messages", 361), "TOPLEFT", 13, -30)
	at(group(channels, "ChatConfigChannelSettingsLeft", "Channels", 361), "TOPLEFT", 13, -30)
	channels:SetScript("OnShow", function()
		local first = #client.widgets
		env.ChatConfig_CreateCheckboxes(env.ChatConfigChannelSettingsLeft, { "1. General - Elwynn Forest", "2. Trade - City", "3. LocalDefense", "4. World", "5. Looking for group" }, "movable")
		env.ChatConfigChannelSettingsLeftCheckbox3.CheckButton:Hide(); env.ChatConfigChannelSettingsLeftCheckbox3.BlankText:Show(); env.ChatConfigChannelSettingsLeftCheckbox3.ColorSwatch:Hide(); env.ChatConfigChannelSettingsLeftCheckbox3.CloseChannel:Hide()
		env.ChatConfigChannelSettingsLeftCheckbox4.CheckButton:Disable()
		client:remember(first)
	end)
	local o = "ChatConfigOtherSettings"
	at(group(other, o .. "Combat", "Combat"), "TOPLEFT", 13, -30)
	at(group(other, o .. "PVP", "PvP"), "TOPLEFT", env[o .. "Combat"], "BOTTOMLEFT", 0, -25)
	at(group(other, o .. "AdditionalColors", "Additional Colors"), "TOPLEFT", env[o .. "PVP"], "BOTTOMLEFT", 0, -25)
	at(group(other, o .. "System", "Other"), "TOPLEFT", env[o .. "Combat"], "TOPRIGHT", 50, 0)
	at(group(other, o .. "Creature", "Creature Messages"), "TOPLEFT", env[o .. "System"], "BOTTOMLEFT", 0, -25)

	-- ---------------------------------------------------------------- combat log
	local combat = child(w, "Frame", "ChatConfigCombatSettings"); at(combat, "TOPLEFT", side, "TOPRIGHT", 1, 0); at(combat, "BOTTOMRIGHT", -12, 35); combat:Hide()
	local filters = box(combat, "ChatConfigCombatSettingsFilters", 0, 0); at(filters, "TOPLEFT"); at(filters, "BOTTOMRIGHT", combat, "TOPRIGHT", 0, -85)
	combat.Filters, filters.selectedFilter = filters, 1
	client.meterList(filters, 5, -6, -28, 4)
	at(B.button(filters, "ChatConfigCombatSettingsFiltersDeleteButton", "Delete", 60), "TOPRIGHT", filters, "BOTTOMRIGHT")
	at(B.button(filters, "ChatConfigCombatSettingsFiltersAddFilterButton", "Add", 80), "RIGHT", env.ChatConfigCombatSettingsFiltersDeleteButton, "LEFT")
	at(B.button(filters, "ChatConfigCombatSettingsFiltersCopyFilterButton", "Copy", 80), "RIGHT", env.ChatConfigCombatSettingsFiltersAddFilterButton, "LEFT")
	at(button(filters, "ChatConfigMoveFilterUpButton", 28), "TOPLEFT", filters, "BOTTOMLEFT")
	at(button(filters, "ChatConfigMoveFilterDownButton", 28), "LEFT", env.ChatConfigMoveFilterUpButton, "RIGHT", -8, 0)
	local function fill()
		local made = {}
		for i, text in ipairs({ "My actions", "What happened to me?", "Everything", "Kills" }) do made[i] = { new = function(host) return row(host, nil, "") end, fill = function(b) b:SetHeight(16); b.words:SetText(text); filters.ScrollBox.data[i].index = i end } end
		client:rows(filters.ScrollBox, made)
	end
	filters:SetScript("OnShow", fill)
	function client:chooseFilter(i) filters.selectedFilter = i; fill() end

	env.COMBAT_CONFIG_TABS = { { text = "Message Sources", frame = "CombatConfigMessageSources" }, { text = "Message Types", frame = "CombatConfigMessageTypes" }, { text = "Colors", frame = "CombatConfigColors" },
		{ text = "Formatting", frame = "CombatConfigFormatting" }, { text = "Settings", frame = "CombatConfigSettings" } }
	local function part(name) local p = at(child(combat, "Frame", name, 10, 10), "TOPLEFT", ground); p:Hide(); return p end
	local sources, types, colors, format, settings = part("CombatConfigMessageSources"), part("CombatConfigMessageTypes"), part("CombatConfigColors"), part("CombatConfigFormatting"), part("CombatConfigSettings")
	sources:Show()
	for i, tabInfo in ipairs(env.COMBAT_CONFIG_TABS) do
		local tab = button(ground, "CombatConfigTab" .. i, 64, 32)
		tab.Text = put(tab.words, "CENTER", 0, -5); tab.Text:SetText(tabInfo.text)
		for _, key in ipairs({ "Left", "Right", "Middle" }) do tab[key] = pic(tab, "ChatFrameTab") end
		at(tab, "BOTTOMLEFT", i > 1 and env["CombatConfigTab" .. i - 1] or ground, i > 1 and "BOTTOMRIGHT" or "TOPLEFT", i > 1 and 0 or 2, i > 1 and 0 or -1)
		tab:SetScript("OnClick", function() env.ChatConfig_UpdateCombatTabs(i) end); tab:Hide()
	end
	env.ChatConfig_UpdateCombatTabs = function(id)
		for i, tabInfo in ipairs(env.COMBAT_CONFIG_TABS) do
			env[tabInfo.frame]:SetShown(i == id)
			env["CombatConfigTab" .. i]:SetAlpha(i == id and 1 or 0.75)
			env["CombatConfigTab" .. i].Text:SetVertexColor(1, i == id and 1 or 0.82, i == id and 1 or 0)
		end
	end
	env.ChatConfig_ShowCombatTabs = function() for i = 1, 5 do env["CombatConfigTab" .. i]:SetShown(combat:IsShown()) end end

	at(group(sources, "CombatConfigMessageSourcesDoneBy", "Done By"), "TOPLEFT", 13, -25)
	at(group(sources, "CombatConfigMessageSourcesDoneTo", "Done To"), "TOPLEFT", env.CombatConfigMessageSourcesDoneBy, "TOPRIGHT", 50, 0)
	local left, right, misc = child(types, "Frame", "CombatConfigMessageTypesLeft", 10, 10), child(types, "Frame", "CombatConfigMessageTypesRight", 10, 10), child(types, "Frame", "CombatConfigMessageTypesMisc", 10, 10)
	at(left, "TOPLEFT", 11, -10); at(right, "TOPLEFT", left, "TOPRIGHT", 230, 0); at(misc, "TOPLEFT", right, "BOTTOMLEFT", 16, 0)
	at(words(misc, "Miscellaneous", WHITE), "BOTTOMLEFT", misc, "TOPLEFT", -6, 0)

	local function example(host, name)
		local a = at(words(host, "[Kaelin]'s Fireball hits [Mottled Boar] for 214 Fire.", { 1, 1, 0.5 }, 12, name .. "ExampleString1"), "TOPLEFT", 25, -27)
		local b = at(words(host, "[Mottled Boar] attacks [Kaelin] and misses. (Dodge)", { 1, 0.4, 0.3 }, 12, name .. "ExampleString2"), "TOPLEFT", a, "BOTTOMLEFT")
		a:SetWidth(450); b:SetWidth(450); a:SetJustifyH("LEFT"); b:SetJustifyH("LEFT")
		at(words(host, "Example Text", GOLD, 10, name .. "ExampleTitle"), "BOTTOM", a, "TOP", 0, 3)
	end
	example(colors, "CombatConfigColors"); example(format, "CombatConfigFormatting")
	local unit = at(group(colors, "CombatConfigColorsUnitColors", "Unit Colors"), "BOTTOMLEFT", ground, "BOTTOMLEFT", 13, 89)
	local high = at(group(colors, "CombatConfigColorsHighlighting", "Highlighting"), "TOPLEFT", unit, "BOTTOMLEFT", 0, -25); high:SetSize(200, 53)
	at(check(high, "CombatConfigColorsHighlightingLine", "Kills"), "TOPLEFT", 6, -4); at(check(high, "CombatConfigColorsHighlightingAbility", "Ability"), "LEFT", env.CombatConfigColorsHighlightingLine, "RIGHT", 60, 0)
	at(check(high, "CombatConfigColorsHighlightingDamage", "Damage"), "TOPLEFT", env.CombatConfigColorsHighlightingLine, "BOTTOMLEFT", 0, 3); at(check(high, "CombatConfigColorsHighlightingSchool", "School"), "LEFT", env.CombatConfigColorsHighlightingDamage, "RIGHT", 60, 0)
	local column, above = at(child(colors, "Frame", "CombatConfigColorsColorize", 10, 10), "TOPLEFT", unit, "TOPRIGHT", 50, 0), nil
	for i, e in ipairs({ { "UnitName", "Unit Names", 32 }, { "SpellNames", "Spell Names", 52, true }, { "DamageNumber", "Damage Number", 52, true }, { "DamageSchool", "Damage School", 32 }, { "EntireLine", "Entire Line", 52 } }) do
		local name = "CombatConfigColorsColorize" .. e[1]
		local b = box(column, name, 200, e[3])
		at(b, "TOPLEFT", above or column, above and "BOTTOMLEFT" or "TOPLEFT"); above = b
		if i == 1 then at(words(b, "Colorize"), "BOTTOMLEFT", b, "TOPLEFT", 0, 2) end
		at(check(b, name .. "Check", e[2]), "TOPLEFT", 7, -4)
		if e[4] then at(check(b, name .. "SchoolColoring", "By School", 20), "TOPLEFT", env[name .. "Check"], "BOTTOMLEFT", 10, 0); at(swatch(b, name .. "ColorSwatch", color(i + 1)), "TOPRIGHT", -8, -8) end
		if i == 5 then
			at(check(b, name .. "BySource", "By Source", 16, "radio"), "TOPLEFT", env[name .. "Check"], "BOTTOMLEFT", 10, 0)
			at(check(b, name .. "ByTarget", "By Target", 16, "radio"), "LEFT", env[name .. "BySourceText"], "RIGHT", 10, 0)
			env[name .. "BySource"]:SetChecked(true); env[name .. "ByTarget"]:SetChecked(false)
		end
	end
	local over
	for _, e in ipairs({ { "ShowTimeStamp", "Timestamps", 0 }, { "ShowBraces", "Show Braces", 0 }, { "UnitNames", "Unit Names", 10 }, { "SpellNames", "Spell Names", 0 }, { "ItemNames", "Item Names", 0 }, { "FullText", "Verbose Mode", -10 } }) do
		local c = check(format, "CombatConfigFormatting" .. e[1], e[2])
		if over then at(c, "TOPLEFT", over, "BOTTOMLEFT", e[3], -4) else at(c, "TOPLEFT", 20, -75) end
		over = c
	end
	env.CombatConfigFormattingItemNames:Disable()
	local name = at(child(settings, "EditBox", "CombatConfigSettingsNameEditBox", 150, 20), "TOPLEFT", format, "TOPLEFT", 27, -26)
	name.Left, name.Middle, name.Right = pic(name, "Input"), pic(name, "Input"), pic(name, "Input"); name:SetFont("Game", 12, ""); name:SetText("My actions")
	at(words(name, "Filter Name", GOLD, 10), "BOTTOMLEFT", name, "TOPLEFT", 0, 2)
	at(B.button(settings, "CombatConfigSettingsSaveButton", "Save", 78), "LEFT", name, "RIGHT", 8, -1)
	at(check(settings, "CombatConfigSettingsShowQuickButton", "Show Quick Button"), "TOPLEFT", name, "BOTTOMLEFT", -6, -19)
	at(check(settings, "CombatConfigSettingsSolo", "Solo", 20), "TOPLEFT", env.CombatConfigSettingsShowQuickButton, "BOTTOMLEFT", 20, 0)
	at(check(settings, "CombatConfigSettingsParty", "Party", 20), "LEFT", env.CombatConfigSettingsSolo, "RIGHT", 60, 0); at(check(settings, "CombatConfigSettingsRaid", "Raid", 20), "LEFT", env.CombatConfigSettingsParty, "RIGHT", 60, 0)

	-- ---------------------------------------------------------------- text to speech
	for key, size in pairs({ UserScaledFontGameHighlight = 12, UserScaledFontGameNormal = 12 }) do env[key] = env[key] or env.CreateFont(key); env[key]:SetFont("Fonts\\FRIZQT__.TTF", size) end
	local function scroller(key, childName, width, height)
		local s = child(w, "ScrollFrame", key); at(s, "TOPLEFT", ground, "TOPLEFT", 0, -5); at(s, "BOTTOMRIGHT", ground, "BOTTOMRIGHT", -24, 5); s:Hide()
		s.ScrollBar = B.bar(s); at(s.ScrollBar, "TOPLEFT", s, "TOPRIGHT", 6, -5); at(s.ScrollBar, "BOTTOMLEFT", s, "BOTTOMRIGHT", 6, 0)
		local inner = child(s, "Frame", childName, width, height); s:SetScrollChild(inner)
		return inner
	end
	local speech = scroller("ChatConfigTextToSpeechSettings", "TextToSpeechFrame", 590, 400)
	local kinds = scroller("ChatConfigTextToSpeechMessageSettingsScroll", "ChatConfigTextToSpeechMessageSettings", 570, 500)
	local p = child(speech); p:SetAllPoints(speech); speech.PanelContainer = p
	local function big(host, nameOf, text) local c, label = check(host, nameOf, text, 32); c.text = label; put(label, "LEFT", c, "RIGHT", 4, 1); label:SetFont("Game", 12, ""); return c end
	local function boxOf(key, text, ...) p[key] = at(big(p, nil, text), ...); p[key].text:SetWidth(240); p[key].text:SetJustifyH("LEFT"); return p[key] end
	local first = boxOf("PlaySoundSeparatingChatLinesCheckButton", "Play a sound between chat lines", "TOPLEFT", 16, -32)
	local second = boxOf("AddCharacterNameToSpeechCheckButton", "Say the character's name first", "TOPLEFT", first, "BOTTOMLEFT", 0, -4)
	boxOf("PlayActivitySoundWhenNotFocusedCheckButton", "Play a sound for windows that are not open", "LEFT", first.text, "RIGHT", 16, 0)
	boxOf("NarrateMyMessagesCheckButton", "Read my own messages", "LEFT", second.text, "RIGHT", 16, 0)
	p.TextToSpeechFrameSeparator = pic(p, "Line", "ARTWORK", 0, 1); at(p.TextToSpeechFrameSeparator, "TOPLEFT", 16, -118); at(p.TextToSpeechFrameSeparator, "TOPRIGHT", -16, -118)
	p.VoiceOptionsLabel = at(words(p, "Voice Options", WHITE), "TOPLEFT", p.TextToSpeechFrameSeparator, "BOTTOMLEFT", 2, -20)
	p.MoreVoicesURLContainer = at(child(p), "TOPLEFT", p.VoiceOptionsLabel, "BOTTOMLEFT", 0, -13)
	p.MoreVoicesURLContainer.Text = at(words(p.MoreVoicesURLContainer, "Find more voices for your system", WHITE), "TOPLEFT"); p.MoreVoicesURLContainer.Text:SetWidth(240); p.MoreVoicesURLContainer.Text:SetJustifyH("LEFT")
	local function voice(key, ...) local d = at(client.parts.dropdown(p, "Microsoft Hazel"), ...); put(d, ...); put(d.Text, "LEFT", 9, 0); d:SetWidth(200); p[key] = d end
	local function sample(key, under) p[key] = at(B.button(p, nil, "Play Sample", 175), "TOPLEFT", under, "BOTTOMLEFT", 0, -10) end
	voice("TtsVoiceDropdown", "TOPLEFT", p.MoreVoicesURLContainer.Text, "BOTTOMLEFT", 0, -10); sample("PlaySampleButton", p.TtsVoiceDropdown)
	boxOf("UseAlternateVoiceForSystemMessagesCheckButton", "Use another voice for system messages", "TOPLEFT", p.PlaySampleButton, "BOTTOMLEFT", 0, -20)
	voice("TtsVoiceAlternateDropdown", "TOPLEFT", p.UseAlternateVoiceForSystemMessagesCheckButton, "BOTTOMLEFT", 36, -10); sample("PlaySampleAlternateButton", p.TtsVoiceAlternateDropdown)
	local function slider(key, text, low, highest, share, ...)
		local f = at(child(p, "Frame", nil, 200, 45), ...); p[key] = f
		local s = at(child(f, "Slider", nil, 200, 17), "CENTER"); f.Slider = s
		s.NineSlice = child(s); s.NineSlice:SetAllPoints(s); pic(s.NineSlice, "SliderBorder")
		s.Thumb = pic(s, "SliderThumb", "ARTWORK", 32, 32)
		function s:GetThumbTexture() return self.Thumb end
		-- The middle of the handle stays half its width inside.
		s.Thumb.rect = function(t) local l, b, r = s:rect(); local half = t.width / 2; local x, y = l + half + (r - l - 2 * half) * share, (b + select(4, s:rect())) / 2; return x - half, y - t.height / 2, x + half, y + t.height / 2 end
		f.Text, f.Low, f.High = at(words(f, text), "BOTTOM", s, "TOP", 0, 4), at(words(f, low, WHITE), "TOPLEFT", s, "BOTTOMLEFT", 0, -2), at(words(f, highest, WHITE), "TOPRIGHT", s, "BOTTOMRIGHT", 0, -2)
	end
	slider("AdjustRateSlider", "Speech Rate", "Slow", "Fast", 0.5, "TOPRIGHT", p.TextToSpeechFrameSeparator, "BOTTOMRIGHT", -36, -45)
	slider("AdjustVolumeSlider", "Speech Volume", "Low", "High", 0.8, "TOP", p.AdjustRateSlider, "BOTTOM", 0, -40)
	env.TextToSpeechFrame_UpdateElementsForTextScale = function(self) for _, key in ipairs({ "PlaySampleButton", "PlaySampleAlternateButton" }) do self.PanelContainer[key]:SetHeight(22) end end
	env.TextToSpeechFrame_UpdateAlternate = function(self, on)
		local c, on = self.PanelContainer, on ~= false
		c.UseAlternateVoiceForSystemMessagesCheckButton:SetEnabled(on); c.UseAlternateVoiceForSystemMessagesCheckButton.text:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
		c.TtsVoiceAlternateDropdown:SetEnabled(on); c.PlaySampleAlternateButton:SetEnabled(on)
	end
	kinds.SubTitle = words(kinds, "Read these messages aloud"); put(kinds.SubTitle, "TOPLEFT", 8, 0); kinds.SubTitle:SetFont("Game", 12, "")
	local made = {}
	env.TextToSpeechFrame_UpdateCheckboxLayout = function()
		for i, c in ipairs(made) do
			if i == 15 then put(c, "TOP", kinds.SubTitle, "BOTTOM", 0, -8); at(c, "LEFT", kinds, "CENTER")
			else put(c, "TOPLEFT", i > 1 and made[i - 1] or kinds.SubTitle, "BOTTOMLEFT", 0, i > 1 and 4 or -8) end
		end
	end
	env.TextToSpeechFrame_CreateCheckboxes = function(frame, list)
		for i, text in ipairs(list) do
			made[i] = made[i] or big(frame, frame:GetName() .. "Checkbox" .. i, text)
			made[i].text:SetVertexColor(color(i))
		end
		env.TextToSpeechFrame_UpdateCheckboxLayout(frame)
	end
	at(group(page("ChatConfigTextToSpeechChannelSettings"), "ChatConfigTextToSpeechChannelSettingsLeft", "Channels"), "TOPLEFT", 13, -30)

	-- ---------------------------------------------------------------- buttons below
	w.DefaultButton = at(B.button(w, "ChatConfigFrameDefaultButton", "Chat Defaults", 130), "BOTTOMLEFT", 11, 12)
	w.RedockButton = at(B.button(w, "ChatConfigFrameRedockButton", "Reset Chat Positions", 148), "BOTTOMLEFT", w.DefaultButton, "BOTTOMRIGHT")
	at(B.button(w, "CombatLogDefaultButton", "Combat Log Defaults", 170), "BOTTOMLEFT", w.DefaultButton); at(B.button(w, "TextToSpeechDefaultButton", "Text to Speech Defaults", 170), "BOTTOMLEFT", w.DefaultButton)
	at(check(w, "TextToSpeechCharacterSpecificButton", "Character Specific Settings", 30), "LEFT", env.TextToSpeechDefaultButton, "RIGHT", 5, 0)
	at(B.button(w, "ChatConfigFrameCancelButton", "Cancel", 78), "BOTTOMRIGHT", -11, 13):Hide()
	at(B.button(w, "ChatConfigFrameOkayButton", "Okay", 78), "RIGHT", env.ChatConfigFrameCancelButton, "RIGHT", -11, 0)

	local loader = env.CreateFrame("Frame")
	loader:RegisterEvent("PLAYER_ENTERING_WORLD")
	loader:SetScript("OnEvent", function()
		local start = #client.widgets
		env.ChatConfig_CreateCheckboxes(env.ChatConfigChatSettingsLeft, { "Say", "Emote", "Yell", "Guild Chat", "Officer Chat", "Guild Achievements", "Achievements", "Whisper", "Blizzard Whisper", "Party", "Party Leader", "Raid", "Raid Leader", "Raid Warning", "Battleground", "Battleground Leader" }, "wide")
		env.ChatConfig_CreateCheckboxes(env[o .. "Combat"], { "Experience", "Honor", "Reputation", "Skill Ups", "Item Loot", "Money Loot" }, "swatched")
		env.ChatConfig_CreateCheckboxes(env[o .. "PVP"], { "Horde Messages", "Alliance Messages", "Neutral Messages" }, "swatched")
		env.ChatConfig_CreateColorSwatches(env[o .. "AdditionalColors"], { "Battle.net Conversation", "Clickable links in a long language" })
		env.ChatConfig_CreateCheckboxes(env[o .. "System"], { "System Messages", "Errors", "Ignored", "Channel", "Target Icons", "Battle.net Alerts" }, "swatched")
		env.ChatConfig_CreateCheckboxes(env[o .. "Creature"], { "Creature Say", "Creature Emote", "Creature Yell", "Creature Whisper", "Boss Emote", "Boss Whisper" }, "swatched")
		local who = { "Me", "Pet", "Party", "Raid", "Friendly Units", "Enemy Players", "Enemy Units", "Neutral Units", "Unknown" }
		env.ChatConfig_CreateCheckboxes(env.CombatConfigMessageSourcesDoneBy, who, "plain"); env.ChatConfig_CreateCheckboxes(env.CombatConfigMessageSourcesDoneTo, who, "plain")
		env.ChatConfig_CreateTieredCheckboxes(left, { { "Melee", "Damage", "Misses" }, { "Ranged", "Damage", "Misses" }, { "Auras", "Benefits", "Hostile", "Dispels", "Enchants" }, { "Periodic", "Damage", "Misses", "Heals", "Power", "Other" } })
		env.ChatConfig_CreateTieredCheckboxes(right, { { "Spells", "Damage", "Misses", "Heals", "Power", "Drains", "Interrupts", "Special", "Extra Attacks", "Summons", "Resurrect", "Building", "Casts" } })
		env.ChatConfig_CreateTieredCheckboxes(misc, { { "Damage Shields" }, { "Environment" }, { "Kills" }, { "Deaths" } }, 2, 90)
		env.ChatConfig_CreateColorSwatches(unit, { "My units", "Friendly Units", "Enemy Units", "Enemy Players", "Unknown" })
		if not made[1] then
			env.TextToSpeechFrame_CreateCheckboxes(kinds, { "Say", "Emote", "Yell", "Guild", "Officer", "Whisper", "Party", "Party Leader", "Raid", "Raid Leader", "Raid Warning", "Battleground", "Instance", "Instance Leader", "System", "Errors", "Loot", "Money", "Experience", "Honor", "Reputation", "Skill" })
			env.ChatConfig_CreateCheckboxes(env.ChatConfigTextToSpeechChannelSettingsLeft, { "1. General", "2. Trade" }, "small")
		end
		client:remember(start)
	end)
	client:remember(before)

	function client:chatSettings(which, tab)
		local n = 1
		for i, key in ipairs(PAGES) do if key == which then n = i end end
		open = n == 2 and 2 or 1
		local speaks = n > 4
		for i = 1, 7 do env["ChatConfigCategoryFrameButton" .. i]:SetShown((i > 4) == speaks and not (n == 2 and i == 1) and not (n < 5 and n ~= 2 and i == 2)) end
		local third = env.ChatConfigCategoryFrameButton3
		put(third, "TOPLEFT", env[n == 2 and "ChatConfigCategoryFrameButton2" or "ChatConfigCategoryFrameButton1"], "BOTTOMLEFT", 0, -1); at(third, "TOPRIGHT", env[n == 2 and "ChatConfigCategoryFrameButton2" or "ChatConfigCategoryFrameButton1"], "BOTTOMRIGHT", 0, -1)
		put(env.ChatConfigCategoryFrameButton2, "TOPLEFT", 5, -7); at(env.ChatConfigCategoryFrameButton2, "TOPRIGHT", -5, -7)
		w:Show()
		env.ChatConfigCategory_OnClick(env["ChatConfigCategoryFrameButton" .. n])
		manager:SetShown(not speaks)
		w.DefaultButton:SetShown(not speaks and n ~= 2); w.RedockButton:SetShown(not speaks and n ~= 2)
		env.CombatLogDefaultButton:SetShown(n == 2); env.TextToSpeechDefaultButton:SetShown(speaks); env.TextToSpeechCharacterSpecificButton:SetShown(speaks)
		if n == 2 then env.ChatConfig_UpdateCombatTabs(tab or 1) end
		return w
	end
end
