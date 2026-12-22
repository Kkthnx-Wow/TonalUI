-- The game's window of collections, built like Blizzard_Collections on Forever. The game loads it when
-- it is opened: client:collections(page, data) does that the first time, then shows the page.
-- page: "mounts", "pets", "toys", "heirlooms", "items" or "sets". data: what lies on it, see fill below.
return function(_, client, env)
	local M = client.parts
	local at, child, atlas, words = M.at, M.child, M.atlas, M.words
	local GOLD, WHITE, GRAY, PAPER = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.5, 0.5, 0.5 }, { 0.33, 0.27, 0.20 }
	local TABS = { "MountsTab", "PetsTab", "ToysTab", "HeirloomsTab", "WardrobeTab" }
	local NAMES = { mounts = { "MountJournal", 1 }, pets = { "PetJournal", 2 }, toys = { "ToyBox", 3 }, heirlooms = { "HeirloomsJournal", 4 }, items = { "WardrobeCollectionFrame", 5 }, sets = { "WardrobeCollectionFrame", 5 } }

	local waiting = {}
	local before = env.EventUtil.ContinueOnAddOnLoaded
	env.EventUtil.ContinueOnAddOnLoaded = function(name, fn)
		if name ~= "Blizzard_Collections" then return before(name, fn) end
		if env.CollectionsJournal then fn() else waiting[#waiting + 1] = fn end
	end

	-- The game may move its own frames in combat, what the addon hangs on that may not.
	local fighting = false
	local function guarded(fn)
		return function(...)
			local before = client.combat
			client.combat = before or fighting
			fn(...)
			client.combat = before
		end
	end
	local hook, listen = env.hooksecurefunc, env.ScrollUtil.AddInitializedFrameCallback
	function env.hooksecurefunc(a, b, c) if c then hook(a, b, guarded(c)) else hook(a, guarded(b)) end end
	function env.ScrollUtil.AddInitializedFrameCallback(box, fn, owner) listen(box, guarded(fn), owner) end

	local function picture(frame, key, layer, width, height, name)
		local t = atlas(frame, name or "Game" .. key, layer, width, height)
		if width then t:ClearAllPoints() end
		frame[key] = t
		return t
	end
	local function text(frame, key, say, size, color, width)
		local f = words(frame, say, color or GOLD, size)
		if width then f:SetWidth(width) end
		f:SetJustifyH("LEFT")
		frame[key] = f
		return f
	end
	local function new(frame)
		at(text(frame, "new", "NEW", 12, WHITE), "RIGHT", -15, 0):Hide()
		picture(frame, "newGlow", "OVERLAY", 30, 20, "collections-newglow"):Hide()
	end
	local function button(parent, width, height, kind)
		return client.windowButton(parent, nil, width, height, kind)
	end
	-- InsetFrameTemplate and CollectionsBackgroundTemplate.
	local function inset(parent, frame)
		frame = frame or child(parent)
		if frame ~= parent then frame:SetFrameLevel(parent:GetFrameLevel()) end
		picture(frame, "Bg", "BACKGROUND", nil, nil, "UI-Background-Marble"); picture(frame, "BGCornerTopLeft", "ARTWORK", 40, 40, "collections-background-corner")
		at(frame.BGCornerTopLeft, "TOPLEFT")
		frame.NineSlice = child(frame)
		frame.NineSlice:SetAllPoints(frame)
		atlas(frame.NineSlice, "UI-Frame-Inner")
		return frame
	end
	local function search(parent, key, width)
		local box = child(parent, "EditBox", nil, width, 20)
		box.font, box.fontSize = "Fonts\\FRIZQT__.TTF", 12
		for _, part in ipairs({ "Left", "Middle", "Right", "searchIcon" }) do picture(box, part) end
		text(box, "Instructions", "Search")
		box.clearButton = button(box, 17, 17)
		picture(box.clearButton, "Icon")
		box.clearButton:Hide()
		parent[key] = box
		return box
	end
	local function filter(parent, key)
		local b = button(parent, 90, 18)
		picture(b, "Background"); at(text(b, "Text", "Filter"), "CENTER")
		b.ResetButton = at(button(b, 20, 20), "CENTER", b, "TOPRIGHT", -5, 0)
		b.ResetButton:Hide()
		parent[key] = b
		return b
	end
	local function dropdown(parent, key, say, width)
		local b = M.dropdown(parent, say)
		b:ClearAllPoints(); b:SetWidth(width or 120)
		b.Text:SetPoint("LEFT", 9, 0)
		parent[key] = b
		return b
	end
	local function paging(parent, x, y)
		local p = at(child(parent, nil, nil, 33, 32), "BOTTOM", x, y)
		p.PrevPageButton, p.NextPageButton = button(p, 32, 32), button(p, 32, 32)
		at(p.PrevPageButton, "LEFT", 0, 0); at(p.NextPageButton, "LEFT", p, "RIGHT", 3, 0)
		at(text(p, "PageText", "Page 1 / 2", 12, WHITE), "RIGHT", p, "LEFT", -11, 0)
		p.PrevPageButton:SetEnabled(false)
		parent.PagingFrame = p
	end
	local function count(parent, key, say)
		local c = child(parent, nil, nil, 130, 20)
		picture(c, "BorderTopLeft"); picture(c, "Bg", "BACKGROUND")
		at(text(c, "Count", "42", 10, WHITE), "RIGHT", -10, 0); at(text(c, "Label", say, 10), "LEFT", 10, 0)
		c:SetPoint("TOP", 16, -35)
		parent[key] = c
	end
	local function statusBar(parent, key, width, height)
		local b = child(parent, "StatusBar", nil, width, height)
		b:SetStatusBarTexture("Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar")
		at(text(b, "text", "3 / 12", 10, WHITE), "CENTER", 0, 1)
		picture(b, "border", "OVERLAY"); atlas(b, "black", "BACKGROUND")
		b:SetMinMaxValues(0, 12); b:SetValue(3)
		parent[key] = b
		return b
	end
	local function sideTab(host, id)
		local tab = child(host, nil, nil, 64, 55)
		for _, key in ipairs({ "Background", "SelectedTexture", "TabGlow", "HighlightTexture" }) do picture(tab, key, key == "HighlightTexture" and "HIGHLIGHT" or "OVERLAY") end
		tab.TabGlow:SetAlpha(0); tab.SelectedTexture:Hide()
		at(picture(tab, "Icon", "ARTWORK", 50, 50, "Icon" .. id), "CENTER", -3, 0)
		tab.Mask = tab:CreateMaskTexture()
		tab.Icon:AddMaskTexture(tab.Mask)
		function tab:SetChecked(on) self.SelectedTexture:SetShown(on); self.Icon:SetSize(50, 50); self.Icon:SetTexCoord(0.03, 0.97, 0.03, 0.97) end
		return tab
	end

	-- ------------------------------------------------------------------- lists
	local function creatureRow(box, drag)
		local row = button(box, 208, 46)
		picture(row, "background", "BACKGROUND")
		at(picture(row, "icon", "BORDER", 38, 38), "LEFT", -42, 0)
		picture(row, "iconBorder"):Hide()
		at(text(row, "name", "", 12, GOLD, 147), "LEFT", row.icon, "RIGHT", 10, 1)
		picture(row, "selectedTexture", "OVERLAY"):Hide()
		new(row)
		if drag == "DragButton" then
			at(text(row, "SteadyFlightLabel", "Steady flight only", 10, GRAY, 147), "TOPLEFT", row.name, "BOTTOMLEFT"):Hide()
			at(picture(row, "favorite", "OVERLAY", 20, 20), "TOPLEFT", row.icon, "TOPLEFT", -8, 8):Hide()
		else
			at(text(row, "subName", "", 10, WHITE, 147), "TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
		end
		local b = at(button(row, 40, 40), "CENTER", row.icon, "CENTER")
		b:GetNormalTexture():SetTexture(nil)
		picture(b, "ActiveTexture", "OVERLAY"):Hide()
		if drag == "dragButton" then
			at(picture(b, "favorite", "OVERLAY", 20, 20), "TOPLEFT", -8, 8):Hide()
			b.Cooldown = child(b, "Cooldown")
		end
		row:GetNormalTexture():SetTexture(nil)
		row[drag] = b
		return row
	end
	-- info: { name, icon, selected =, active =, missing =, unusable =, favorite =, new = }
	function env.MountJournal_InitMountButton(row, info)
		row.name:SetText(info[1]); row.icon:SetTexture(info[2])
		row.new:SetShown(info.new or false); row.newGlow:SetShown(info.new or false)
		row.DragButton.ActiveTexture:SetShown(info.active or false)
		row.selectedTexture:SetShown(info.selected or false)
		row.background:SetVertexColor(1, 1, 1, 1)
		row.icon:SetVertexColor(1, 1, 1)
		if info.unusable then row.background:SetVertexColor(1, 0, 0, 1); row.icon:SetVertexColor(0.59, 0.2, 0.2) end
		row.DragButton:SetEnabled(not info.missing)
		row.icon:SetAlpha(info.missing and 0.25 or info.unusable and 0.75 or 1)
		row.name:SetFont("Fonts\\FRIZQT__.TTF", 12, ""); row.name:SetTextColor(unpack(info.missing and GRAY or GOLD))
		row.favorite:SetShown(info.favorite or false)
	end
	function env.PetJournal_InitPetButton(row, info)
		row.name:SetText(info[1]); row.icon:SetTexture(info[2])
		row.new:SetShown(info.new or false); row.newGlow:SetShown(info.new or false)
		row.dragButton.ActiveTexture:SetShown(info.active or false)
		row.dragButton.favorite:SetShown(info.favorite or false)
		row.selectedTexture:SetShown(info.selected or false)
		row.background:SetVertexColor(1, 1, 1); row.icon:SetVertexColor(1, 1, 1)
		row.dragButton:SetEnabled(not info.missing)
		row.iconBorder:SetShown(not info.missing)
		row.name:SetFont("Fonts\\FRIZQT__.TTF", 12, ""); row.name:SetTextColor(unpack(info.missing and GRAY or GOLD))
	end
	local function setRow(box)
		local row = button(box, 208, 46)
		row:GetNormalTexture():SetTexture(nil)
		row.IconFrame = at(child(row, nil, nil, 38, 38), "LEFT", -42, 0)
		picture(row.IconFrame, "Icon"); picture(row.IconFrame, "Cover", "OVERLAY")
		at(picture(row.IconFrame, "Favorite", "OVERLAY", 20, 20), "TOPLEFT", -8, 8):Hide()
		picture(row, "Background", "BACKGROUND")
		at(text(row, "Name", "", 12, GOLD, 190), "LEFT", 6, 6)
		at(text(row, "Label", "", 10, { 0.33, 0.33, 0.33 }, 190), "TOPLEFT", row.Name, "BOTTOMLEFT", 0, -2)
		at(picture(row, "ProgressBar", "ARTWORK", 204, 2), "TOPLEFT", row.Background, "BOTTOMLEFT", 2, 4)
		picture(row, "SelectedTexture", "OVERLAY"):Hide()
		at(picture(row, "New", "OVERLAY", 56, 56), "CENTER", row.IconFrame):Hide()
		picture(row, "HighlightTexture", "HIGHLIGHT")
		-- info: { name, label, icon, have, of, selected =, new = }
		function row:Init(info)
			local have, of = info[4], info[5]
			self.Name:SetText(info[1]); self.Label:SetText(info[2])
			self.Name:SetTextColor(unpack(have == of and GOLD or have == 0 and GRAY or { 0.25, 0.75, 0.25 }))
			self.IconFrame.Icon:SetTexture(info[3]); self.IconFrame.Cover:SetShown(have < of)
			self.New:SetShown(info.new or false)
			self.ProgressBar:SetShown(have > 0 and have < of)
			if have > 0 then self.ProgressBar:SetWidth(204 * have / of) end
			self.SelectedTexture:SetShown(info.selected or false)
		end
		return row
	end
	local function list(owner, box, box2)
		box.told, box.rows, box.data, box.pad = {}, {}, {}, { 0, 44, 0, 0 }
		box.clips = true
		function box:ForEachFrame(fn) for i, row in ipairs(self.rows) do fn(row, self.data[i]) end end
		owner.ScrollBox = box
		local bar = M.scrollBar(owner)
		bar:ClearAllPoints()
		at(bar, "TOPLEFT", box, "TOPRIGHT", 8, 31); at(bar, "BOTTOMLEFT", box, "BOTTOMRIGHT", 8, -1)
		bar.Background:SetTexture(nil)
		owner.ScrollBar = bar
	end

	local function journal(window, name, drag)
		local page = child(window, nil, name)
		page:SetAllPoints(window); page:Hide()
		page.LeftInset, page.RightInset = inset(page), inset(page)
		page.LeftInset:SetWidth(260)
		at(page.LeftInset, "TOPLEFT", 4, -60); at(page.LeftInset, "BOTTOMLEFT", 4, 26)
		at(page.RightInset, "TOPRIGHT", -6, -60); at(page.RightInset, "BOTTOMLEFT", page.LeftInset, "BOTTOMRIGHT", 20, 0)
		at(search(page, "searchBox", 145), "TOPLEFT", page.LeftInset, "TOPLEFT", 15, -9)
		at(filter(page, "FilterDropdown"), "TOPRIGHT", page.LeftInset, "TOPRIGHT", -5, -10)
		local box = child(page)
		at(box, "TOPLEFT", page.LeftInset, "TOPLEFT", 3, -36); at(box, "BOTTOMRIGHT", page.LeftInset, "BOTTOMRIGHT", -2, 3)
		list(page, box)
		local go = M.button(page, "Summon", 160)
		go:ClearAllPoints(); go:SetPoint("BOTTOMLEFT", 4, 4)
		function page:fill(data)
			local init, makers = drag == "DragButton" and "MountJournal_InitMountButton" or "PetJournal_InitPetButton", {}
			for i, info in ipairs(data or {}) do makers[i] = { new = function(parent) return creatureRow(parent, drag) end, fill = function(row) env[init](row, info) end } end
			client:rows(box, makers)
		end
		return page, go
	end
	local function card(page, key)
		local c = child(page)
		at(c, "TOPLEFT", page.RightInset, "TOPLEFT", 3, -3); at(c, "BOTTOMRIGHT", page.RightInset, "BOTTOMRIGHT", -3, 3)
		c.ShadowOverlay = child(c)
		c.ShadowOverlay:SetAllPoints(c)
		atlas(c.ShadowOverlay, "Shadow", nil, 20, 20)
		page[key] = c
		return c
	end
	local function info(parent, key, icon, name)
		local b = at(button(parent, 208, 46), "TOPLEFT", 6, -6)
		b:GetNormalTexture():SetTexture(nil)
		at(picture(b, icon, "BORDER", 38, 38, "Icon3"), "LEFT", 20, -20)
		at(text(b, name, "Brown Horse", 16, WHITE, 270), "LEFT", b[icon], "RIGHT", 10, 0)
		b[name]:SetHeight(35)
		parent[key] = b
		return b
	end

	-- ------------------------------------------------------------------- toys and heirlooms
	local function thing(parent)
		local b = button(parent, 50, 50, "CheckButton")
		b.explicit = true
		b:protect()
		b:GetNormalTexture():SetTexture(nil)
		for _, key in ipairs({ "iconTexture", "iconTextureUncollected", "slotFrameUncollectedInnerGlow", "slotFrameCollected", "slotFrameUncollected" }) do picture(b, key, key:find("^icon") and "ARTWORK" or "OVERLAY"):Hide() end
		b.iconTextureUncollected:SetAlpha(0.18)
		b.HighlightTexture = b:GetHighlightTexture()
		at(text(b, "name", "", 12, GOLD, 135), "LEFT", b, "RIGHT", 9, 3)
		new(b)
		b.new:ClearAllPoints(); b.new:SetPoint("CENTER", b, "TOPLEFT", 8, 0)
		b.cooldown, b.cooldownWrapper = child(b, "Cooldown"), child(b)
		b.cooldownWrapper:SetAllPoints(b)
		at(picture(b.cooldownWrapper, "slotFavorite", "OVERLAY", 26, 26), "TOPLEFT", -12, 13):Hide()
		-- it: { name, icon, missing =, new =, favorite =, level =, special = }
		function b:show(it)
			self.iconTexture:SetTexture(it[2]); self.iconTextureUncollected:SetTexture(it[2])
			for key, on in pairs({ iconTexture = not it.missing, slotFrameCollected = not it.missing, iconTextureUncollected = it.missing or false, slotFrameUncollected = it.missing or false, slotFrameUncollectedInnerGlow = it.missing or false }) do self[key]:SetShown(on) end
			self.name:SetTextColor(unpack(it.missing and PAPER or GOLD))
			self.new:SetShown(it.new or false); self.newGlow:SetShown(it.new or false)
			self.cooldownWrapper.slotFavorite:SetShown(it.favorite or false)
		end
		return b
	end
	local function shelf(window, name, key)
		local page = child(window, nil, name)
		page:SetAllPoints(window); page:Hide()
		page.iconsFrame = inset(page, at(at(child(page), "TOPLEFT", 4, -60), "BOTTOMRIGHT", -6, 5))
		at(search(page, key, 115), "TOPRIGHT", -107, -35)
		at(filter(page, "FilterDropdown"), "TOPRIGHT", -12, -35)
		paging(page, 21, 43)
		return page
	end

	local function toys(window)
		local page = shelf(window, "ToyBox", "searchBox")
		count(page, "ProgressTracker", "Toys")
		page.ProgressTracker:ClearAllPoints(); page.ProgressTracker:SetPoint("TOPLEFT", 70, -35)
		for i = 1, 18 do
			page.iconsFrame["spellButton" .. i] = at(thing(page.iconsFrame), "TOPLEFT", 40 + (i - 1) % 3 * 208, -53 - math.floor((i - 1) / 3) * 66)
			-- Kept by the button itself, as in the game.
			page.iconsFrame["spellButton" .. i].updateFunction = function(b, it)
				b:SetShown(it ~= nil)
				if it then b:show(it); b.name:SetText(it[1]) end
			end
		end
		function page:fill(data) for i = 1, 18 do local b = self.iconsFrame["spellButton" .. i]; b.updateFunction(b, (data or {})[i]) end end
	end

	local function heirlooms(window)
		local page = shelf(window, "HeirloomsJournal", "SearchBox")
		at(statusBar(page, "progressBar", 196, 13), "TOP", 0, -39)
		at(dropdown(page, "ClassDropdown", "Hunter", 150), "TOPLEFT", 70, -30)
		page.heirloomEntryFrames, page.heirloomHeaderFrames = {}, {}
		function page:UpdateButton(b, it)
			b.name:SetText(it[1])
			b:show(it)
			b.special:SetShown(it.special or false); b.special:SetTextColor(unpack(it.missing and PAPER or { 0.43, 0.35, 0 }))
			b.levelBackground:SetAtlas("collections-levelplate-black")
			b.level:SetFont("Fonts\\FRIZQT__.TTF", 10, ""); b.level:SetText(it.level or "")
			b.levelBackground:SetShown(not it.missing); b.level:SetShown(not it.missing)
		end
		function page:LayoutCurrentPage(data)
			local header = self.heirloomHeaderFrames[1] or at(child(self.iconsFrame, nil, nil, 625, 24), "TOP", 0, -20)
			if not header.text then atlas(header, "collections-slotheader", "BACKGROUND"); at(text(header, "text", "Weapons", 16, { 0.47, 0.44, 0.28 }), "CENTER") end
			self.heirloomHeaderFrames[1] = header
			for i, it in ipairs(data or {}) do
				local b = self.heirloomEntryFrames[i]
				if not b then
					b = at(thing(self.iconsFrame), "TOPLEFT", 40 + (i - 1) % 3 * 208, -61 - math.floor((i - 1) / 3) * 66)
					at(text(b, "special", "PvP", 10), "TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
					at(picture(b, "levelBackground", "OVERLAY", 32, 20), "BOTTOM", b, "BOTTOMRIGHT", -12, -3)
					-- The game calls this text level, as the stand-in calls the height of a frame. So it counts as both.
					local high = b.level
					at(text(b, "level", "", 10, WHITE), "TOPLEFT", b.levelBackground, "TOPLEFT", 1, -1)
					setmetatable(b.level, { __mul = function(_, n) return high * n end, __add = function(_, n) return high + n end })
					self.heirloomEntryFrames[i] = b
				end
				self:UpdateButton(b, it)
			end
		end
		function page:fill(data) self:LayoutCurrentPage(data) end
	end

	-- ------------------------------------------------------------------- appearances
	local SLOTS = { "head", "shoulder", "back", "chest", "shirt", "tabard", "wrist", 19, "hands", "waist", "legs", "feet", 19, "mainhand", "secondaryhand", "ranged" }
	local function slotButton(parent, size, slot)
		local b = child(parent, "Button", nil, size, size)
		b.slot = slot:upper() .. "SLOT"
		picture(b, "NormalTexture", "ARTWORK", size, size, "transmog-nav-slot-" .. slot)
		at(b.NormalTexture, "CENTER")
		picture(b, "Highlight", "HIGHLIGHT"); picture(b, "SelectedTexture", "OVERLAY"):Hide()
		parent.Buttons[#parent.Buttons + 1] = b
		return b
	end
	local function items(page)
		local f = child(page)
		at(f, "TOPLEFT", 4, -60); at(f, "BOTTOMRIGHT", -6, 5)
		page.ItemsCollectionFrame = inset(page, f)
		paging(f, 22, 29)
		at(dropdown(f, "WeaponDropdown", "Daggers", 157), "TOPRIGHT", -25, -58)
		f.SlotsFrame = at(child(f, nil, nil, 10, 10), "TOPLEFT", 180, -20)
		f.SlotsFrame.Buttons = {}
		local last, gap = nil, 2
		for _, slot in ipairs(SLOTS) do
			if type(slot) == "number" then gap = slot else
				local b = slotButton(f.SlotsFrame, 31, slot)
				if last then at(b, "LEFT", last, "RIGHT", gap, 0) else at(b, "TOPLEFT") end
				last, gap = b, 2
				if slot == "mainhand" or slot == "secondaryhand" then
					local small = at(slotButton(f.SlotsFrame, 25, "enchant"), "BOTTOMRIGHT", b, "TOPRIGHT", 16, -15)
					small:SetFrameLevel(20)
				end
			end
		end
		f.Models = {}
		for i = 1, 18 do
			local m = child(f, "DressUpModel", nil, 78, 104)
			at(m, "TOPLEFT", f, "TOP", -277 + (i - 1) % 6 * 94, -94 - math.floor((i - 1) / 6) * 128)
			atlas(m, "black", "BACKGROUND")
			picture(m, "Border", "OVERLAY", nil, nil, "transmog-wardrobe-border-collected")
			for _, key in ipairs({ "DisabledOverlay", "TransmogStateTexture", "SlotInvalidTexture", "NewGlow" }) do picture(m, key, "OVERLAY"):Hide() end
			at(text(m, "NewString", "NEW", 12, WHITE), "TOP", 0, 8):Hide()
			atlas(m, "transmog-wardrobe-border-highlighted", "HIGHLIGHT")
			for _, key in ipairs({ "Favorite", "HideVisual" }) do
				m[key] = child(m); m[key]:SetAllPoints(m)
				at(picture(m[key], "Icon", "ARTWORK", 26, 26), "TOPLEFT", -12, 13):Hide()
			end
			f.Models[i] = m
		end
		-- list: { { isCollected =, isUsable =, isFavorite =, new = } }
		function f:UpdateItems(slot)
			for i, m in ipairs(self.Models) do
				local visual = (self.list or {})[i]
				m:SetShown(visual ~= nil)
				m.visualInfo = visual
				if visual then
					m.Border:SetAtlas("transmog-wardrobe-border-" .. (not visual.isCollected and "uncollected" or not visual.isUsable and "unusable" or "collected"))
					m.NewString:SetShown(visual.new or false); m.NewGlow:SetShown(visual.new or false)
					m.Favorite.Icon:SetShown(visual.isFavorite or false)
				end
			end
			for _, b in ipairs(self.SlotsFrame.Buttons) do b.SelectedTexture:SetShown(b.slot == slot) end
		end
	end
	local function sets(page)
		local f = child(page)
		at(f, "TOPLEFT", 4, -60); at(f, "BOTTOMRIGHT", -6, 5)
		f:Hide()
		page.SetsCollectionFrame = f
		f.LeftInset, f.RightInset = inset(f), inset(f)
		f.LeftInset:SetWidth(260)
		at(f.LeftInset, "TOPLEFT"); at(f.LeftInset, "BOTTOMLEFT")
		at(f.RightInset, "TOPLEFT", f.LeftInset, "TOPRIGHT", 22, 0); at(f.RightInset, "BOTTOMRIGHT")
		f.ListContainer = at(child(f, nil, nil, 255, 499), "TOPLEFT", 3, -36)
		local box = child(f.ListContainer)
		box:SetAllPoints(f.ListContainer)
		list(f.ListContainer, box)
		f.Model = child(f, "DressUpModel")
		local d = child(f)
		at(d, "TOPLEFT", f.RightInset, "TOPLEFT", 0, -3); at(d, "BOTTOMRIGHT", f.RightInset, "BOTTOMRIGHT", -3, 2)
		f.DetailsFrame = d
		picture(d, "ModelFadeTexture", "BACKGROUND"); picture(d, "IconRowBackground", "BORDER")
		at(text(d, "Name", "", 24, GOLD, 380), "TOP", 0, -37):SetJustifyH("CENTER"); at(text(d, "LongName", "", 16, GOLD, 380), "TOP", 0, -30):Hide(); at(text(d, "Label", "", 12, WHITE, 380), "TOP", 0, -63):SetJustifyH("CENTER")
		at(dropdown(d, "VariantSetsDropdown", "Normal"), "TOPRIGHT", -6, -6)
		d.itemFramesPool = M.pool()
		local made = {}
		function f:SetItemFrameQuality(item)
			item.IconBorder:SetAtlas("loottab-set-itemborder-" .. (item.collected and "green" or "white"))
			item.IconBorder:SetVertexColor(1, 1, 1)
		end
		-- set: { name, label, items = { { quality, collected, icon } } }
		function f:DisplaySet(set)
			d.Name:SetText(set[1]); d.Label:SetText(set[2])
			for item in pairs(d.itemFramesPool.active) do item:Hide(); d.itemFramesPool.active[item] = nil end
			for i, it in ipairs(set.items) do
				local item = made[i]
				if not item then
					item = child(d, nil, nil, 32, 32)
					at(picture(item, "Icon", "BORDER", 28, 28), "CENTER")
					picture(item, "IconBorder", "OVERLAY"); picture(item, "New", "OVERLAY"):Hide()
					made[i] = item
				end
				d.itemFramesPool.active[item] = true
				item.sourceID, item.collected = it[1], it[2]
				item.Icon:SetTexture(it[3]); item.Icon:SetAlpha(it[2] and 1 or 0.3); item.IconBorder:SetAlpha(it[2] and 1 or 0.3)
				self:SetItemFrameQuality(item)
				item:ClearAllPoints(); item:SetPoint("TOP", d, "TOP", -math.floor((#set.items - 1) * 37 / 2) + (i - 1) * 37, -94)
				item:Show()
			end
		end
	end
	local function wardrobe(window)
		local page = child(window, nil, "WardrobeCollectionFrame")
		page:SetAllPoints(window); page:Hide()
		page.InfoButton = client.windowHelp(page)
		page.Tabs = {}
		for i, key in ipairs({ "ItemsTab", "SetsTab" }) do
			local tab = button(page, 70, 32)
			tab:GetNormalTexture():SetTexture(nil)
			for _, part in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight" }) do picture(tab, part, "BACKGROUND") end
			tab.Text = tab.words
			function tab:Enable() self:SetEnabled(true) end
			function tab:Disable() self:SetEnabled(false) end
			tab:SetText(i == 1 and "Items" or "Sets")
			page[key], page.Tabs[i] = tab, tab
		end
		at(page.ItemsTab, "TOPLEFT", 58, -28); at(page.SetsTab, "LEFT", page.ItemsTab, "RIGHT")
		page.SetsTab.FlashFrame = child(page.SetsTab)
		atlas(page.SetsTab.FlashFrame, "UI-Character-Tab-Highlight-yellow"); page.SetsTab.FlashFrame:Hide()
		local box = search(page, "SearchBox", 115)
		local wait = child(box, nil, nil, 1, 24)
		at(wait, "TOPLEFT", box, "BOTTOMLEFT", -7, 0); at(wait, "TOPRIGHT", box, "BOTTOMRIGHT", 3, 0)
		wait:Hide()
		box.ProgressFrame = wait
		picture(wait, "background", "BACKGROUND")
		wait.LoadingFrame = child(wait); wait.LoadingFrame:SetAllPoints(wait)
		at(text(wait.LoadingFrame, "Text", "Loading", 12, WHITE), "CENTER", 14, 1)
		at(statusBar(wait, "ProgressBar", 1, 1), "TOPLEFT", 4, -4):SetPoint("BOTTOMRIGHT", -4, 6)
		at(filter(page, "FilterButton"), "LEFT", box, "RIGHT", 5, 0)
		dropdown(page, "ClassDropdown", "Hunter", 150)
		items(page); sets(page)
		function page:SetTab(id)
			for i, tab in ipairs(self.Tabs) do env[i == id and "PanelTemplates_SelectTab" or "PanelTemplates_DeselectTab"](tab) end
			self.selectedCollectionTab = id
			self.ItemsCollectionFrame:SetShown(id == 1); self.SetsCollectionFrame:SetShown(id == 2)
			self.SearchBox:ClearAllPoints(); self.ClassDropdown:ClearAllPoints()
			if id == 1 then
				self.SearchBox:SetPoint("TOPRIGHT", -107, -35); self.SearchBox:SetWidth(115)
				self.ClassDropdown:SetPoint("TOPRIGHT", self.ItemsCollectionFrame.SlotsFrame, "TOPLEFT", -12, -2)
			else
				self.SearchBox:SetPoint("TOPLEFT", 19, -69); self.SearchBox:SetWidth(145)
				self.ClassDropdown:SetPoint("BOTTOMRIGHT", self.SetsCollectionFrame, "TOPRIGHT", -9, 4)
			end
		end
	end

	local function load()
		env.C_TransmogCollection = env.C_TransmogCollection or {}
		-- Sources here are named by their quality.
		env.C_TransmogCollection.GetSourceInfo = function(id) return { quality = id } end
		env.C_PaperDollInfo = env.C_PaperDollInfo or {}
		env.C_PaperDollInfo.GetInventorySlotInfo = function(name) return 1, "Slot" .. name, false end
		env.ITEM_QUALITY_COLORS = env.ITEM_QUALITY_COLORS or {}
		env.ITEM_QUALITY_COLORS[2], env.ITEM_QUALITY_COLORS[3] = env.ITEM_QUALITY_COLORS[2] or { r = 0.12, g = 1, b = 0 }, env.ITEM_QUALITY_COLORS[3] or { r = 0, g = 0.44, b = 0.87 }
		local function mark(tab, on) for _, part in ipairs({ "Left", "Middle", "Right" }) do tab[part]:SetShown(not on); tab[part .. "Active"]:SetShown(on) end tab:SetEnabled(not on) end
		env.PanelTemplates_SelectTab = env.PanelTemplates_SelectTab or function(tab) mark(tab, true); tab.Text:SetPoint("CENTER", tab, "CENTER", 0, -3) end
		env.PanelTemplates_DeselectTab = env.PanelTemplates_DeselectTab or function(tab) mark(tab, false); tab.Text:SetPoint("CENTER", tab, "CENTER", 0, 2) end
		env.PanelTemplates_SetDisabledTabState = env.PanelTemplates_SetDisabledTabState or function() end

		local window = client.windowFrame("CollectionsJournal", 703, 606)
		local host = child(window, nil, nil, 55, 1)
		at(host, "TOPLEFT", window, "TOPRIGHT"); at(host, "BOTTOMLEFT", window, "BOTTOMRIGHT")
		window.TabContainer, host.Tabs = host, {}
		for i, key in ipairs(TABS) do host.Tabs[i] = sideTab(host, i); host[key] = host.Tabs[i] end
		function env.CollectionsJournal_CheckAndDisplayTabs()
			local last
			for i, tab in ipairs(host.Tabs) do
				tab:SetShown(not client.onlyAppearances or i == 5)
				if tab:IsShown() then
					tab:ClearAllPoints()
					if last then tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2) else tab:SetPoint("TOPLEFT", host, "TOPLEFT", 0, -60) end
					last = tab
				end
			end
		end

		local page, go = journal(window, "MountJournal", "DragButton")
		page.MountButton = go
		count(page, "MountCount", "Total Mounts")
		page.BottomLeftInset = inset(page); page.BottomLeftInset:Hide()
		local display = card(page, "MountDisplay")
		picture(display, "YesMountsTex", "BACKGROUND"); picture(display, "NoMountsTex", "BACKGROUND"):Hide()
		at(text(display, "NoMounts", "You have no mounts.", 16, WHITE), "CENTER"):Hide()
		local b = info(display, "InfoButton", "Icon", "Name")
		at(text(b, "Source", "Vendor: Merideth", 12, WHITE, 345), "TOPLEFT", b.Icon, "BOTTOMLEFT", 0, -6)
		at(text(b, "Lore", "A favorite among the farmers of Westfall.", 12, GOLD, 345), "TOPLEFT", b.Source, "BOTTOMLEFT")
		text(b, "New", "NEW", 12, WHITE):Hide(); picture(b, "NewGlow"):Hide()
		local scene = child(display, "ModelScene")
		scene:SetAllPoints(display)
		display.ModelScene = scene
		scene.ControlFrame = at(child(scene, nil, nil, 136, 32), "BOTTOM", 0, 10)
		for i, key in ipairs({ "zoomInButton", "zoomOutButton", "rotateLeftButton", "rotateRightButton", "resetButton" }) do scene.ControlFrame[key] = at(button(scene.ControlFrame, 32, 32), "LEFT", (i - 1) * 26, 0) end
		scene.TogglePlayer = at(button(scene, 32, 32, "CheckButton"), "BOTTOMRIGHT")
		at(text(scene.TogglePlayer, "TogglePlayerText", "Show Character", 10), "RIGHT", scene.TogglePlayer, "LEFT")

		page, go = journal(window, "PetJournal", "dragButton")
		page.SummonButton = go
		count(page, "PetCount", "Total Pets")
		local pet = card(page, "PetCard")
		picture(pet, "PetBackground", "BACKGROUND")
		b = info(pet, "PetInfo", "icon", "name")
		at(text(b, "subName", "", 10, WHITE), "TOPLEFT", b.name, "BOTTOMLEFT", 0, -2); new(b)
		pet.modelScene = child(pet, "ModelScene")
		pet.modelScene:SetAllPoints(pet)
		pet.modelScene.RotateLeftButton = at(button(pet.modelScene, 35, 35), "TOPRIGHT", pet.modelScene, "BOTTOM", -5, 50)
		pet.modelScene.RotateRightButton = at(button(pet.modelScene, 35, 35), "TOPLEFT", pet.modelScene, "BOTTOM", 5, 50)

		toys(window); heirlooms(window); wardrobe(window)
	end

	function client:collections(name, data)
		fighting, client.combat = client.combat, false
		if not env.CollectionsJournal then
			load()
			for _, fn in ipairs(waiting) do guarded(fn)() end
		end
		local window, page = env.CollectionsJournal, env[NAMES[name][1]]
		for _, other in pairs(NAMES) do env[other[1]]:SetShown(env[other[1]] == page) end
		env.CollectionsJournal_CheckAndDisplayTabs()
		for i, tab in ipairs(window.TabContainer.Tabs) do tab:SetChecked(i == NAMES[name][2]) end
		window.TitleContainer.TitleText:SetText(({ mounts = "Mounts", pets = "Pet Journal", toys = "Toy Box", heirlooms = "Heirlooms" })[name] or "Appearances")
		if name == "items" then
			page:SetTab(1)
			page.ItemsCollectionFrame.list = data
			page.ItemsCollectionFrame:UpdateItems("HEADSLOT")
		elseif name == "sets" then
			page:SetTab(2)
			local makers = {}
			for i, set in ipairs(data or {}) do makers[i] = { new = setRow, fill = function(row) row:Init(set) end } end
			client:rows(page.SetsCollectionFrame.ListContainer.ScrollBox, makers)
			for _, set in ipairs(data or {}) do if set.selected then page.SetsCollectionFrame:DisplaySet(set) end end
		else
			page:fill(data)
		end
		window:Show()
		client.combat, fighting = fighting, false
		return page, window
	end
end
