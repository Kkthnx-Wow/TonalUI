--[[-----------------------------------------------------------------------------
	A slot of the inventory: the game's own item button (ContainerFrameItemButtonTemplate), so
	using, moving, splitting, selling and the rest stay the game's.

	The button finds its bag through its parent's ID when none was set on it
	(ContainerFrame.lua:1845), so each bag has a holder frame of ours with the bag as its ID,
	and nothing is written into the button: no field, no Blizzard method that writes one
	(UpdateCooldown, Initialize, UpdateExtended, SetBagID). Tried in the game with the probe
	(2026-12-21): such buttons used potions and whetstones in combat and sold at a merchant.
	Our own state about a button lives in weak tables here.

	The look is the one the game's bag windows have in TonalUI (Look.Item), in pixels under our
	window. Sizes in dp (design, section 5): slot 36, count labelMedium, the sign for a new item
	a 6 dp dot in `error` on an 8 dp disc of the card's color (so it shows on any art), the sign
	for a quest starter "!" in the game's quest color. A star for a favorite and a coin for junk
	stand on such a disc too, 16 with a 12 glyph (a WoW extension, no token). Alt and a left click
	change the mark: with the default keys the game's own click does nothing with Alt
	(ContainerFrame.lua:1770-1812). A player who gave Alt one of its jobs there gets only that. State layers in `onSurface`: hover 0.08,
	pressed 0.10. A locked slot fades to 0.38 as a whole, like disabled content.

	The quality ring is 2 dp, not the design's 1 dp: the ring file is drawn at the size of the
	shared icon corner, so 1 dp came out as 0.84-1.27 pixels, a soft line (review 2026-12-21).
	2 is also what the game's bag windows in TonalUI use (Look.lua's RING).

	Buttons are only made out of combat. A bag that grows in combat gets its new slots when
	combat ends.
-----------------------------------------------------------------------------]]

local _, T = ...

local Look, Controls, Media, Size, Theme, dp = T.Look, T.Controls, T.Media, T.Size, T.Theme, T.dp
local Kinds = T.BagKinds
local pairs, CreateFrame, InCombatLockdown = pairs, CreateFrame, InCombatLockdown

local Inventory = T.Inventory
local Store, Rules = Inventory.Store, Inventory.Rules
local Slot = {}
Inventory.Slot = Slot

-- In dp.
Slot.SIZE, Slot.GAP = 36, 4
local RING, DOT, BACK, MARK, GLYPH = 2, 6, 8, 16, 12
local HOVER, PRESSED = Controls.Hover, Controls.Pressed

local holders = {}                               -- bag -> holder frame
local buttons = {}                               -- bag -> { [slot] = button }
local signs = setmetatable({}, { __mode = "k" }) -- button -> { quest, new, mark }
local shown = setmetatable({}, { __mode = "k" }) -- button -> the record it shows
local free = setmetatable({}, { __mode = "k" })  -- button -> how many free slots it stands for

-- The frame whose ID is the bag. All slots of a bag hang on it.
function Slot.Holder(bag, parent)
	local holder = holders[bag]
	if not holder then
		holder = CreateFrame("Frame", nil, parent)
		holder:SetID(bag)
		holder:SetAllPoints(parent)
		holders[bag], buttons[bag] = holder, {}
	end
	return holder
end

local function fit(button)
	local size = dp(Slot.SIZE)
	button:SetSize(size, size)
	Look.ResizeItem(button, dp(RING))
	Media.Text(button.Count, "labelMedium", "OUTLINE")
	button.Count:ClearAllPoints()
	button.Count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -dp(2), dp(1))
	local sign = signs[button]
	Media.Text(sign.quest, "labelLarge", "OUTLINE")
	sign.quest:SetPoint("TOPLEFT", button, "TOPLEFT", dp(3), -dp(1))
	-- Discs are an even number of pixels, twice their radius, so they stay round.
	local back, dot = 2 * dp(BACK / 2), 2 * dp(DOT / 2)
	sign.new:SetSize(back, back)
	sign.new:SetPoint("TOPRIGHT", button, "TOPRIGHT", -dp(2), -dp(2))
	sign.dot:SetSize(dot, dot)
	local mark = 2 * dp(MARK / 2)
	sign.mark:SetSize(mark, mark)
	sign.mark:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", dp(1), dp(1))
end

local function paintLayer(texture)
	texture:SetVertexColor(Theme.Color("onSurface"))
end

local function dress(button)
	button:SetSize(dp(Slot.SIZE), dp(Slot.SIZE))
	Look.Item(button, false, "pictureSlot")
	Kinds.Dress(button)
	-- The shared look has the action bars' layers (0.10 and 0.24, Bars/Button.lua); a slot is
	-- a plain control, so it has Material's.
	local light, press = button:GetHighlightTexture(), button:GetPushedTexture()
	light:SetAlpha(HOVER)
	Theme.Bind(light, paintLayer)
	if press then
		press:SetAlpha(PRESSED)
		Theme.Bind(press, paintLayer)
	end
	-- The game's own sign for a new item and its flash stay hidden; ours is the dot.
	button.NewItemTexture:SetAlpha(0)
	button.flash:SetAlpha(0)
	button.IconQuestTexture:SetAlpha(0)
	-- Shown in the template (ContainerFrame.xml:121); the game hides it only in code ours never runs.
	button.BattlepayItemTexture:SetAlpha(0)
	-- What cannot be used where you are about to put something goes dark, in the slot's shape.
	Media.ClipIcon(button.ItemContextOverlay, button)

	local quest = button:CreateFontString(nil, "OVERLAY")
	Media.Text(quest, "labelLarge", "OUTLINE")
	quest:SetTextColor(Look.QUEST_R, Look.QUEST_G, Look.QUEST_B)
	quest:SetText("!")
	quest:Hide()
	-- A small disc: Controls.Shape with half its size as the radius (Media.Circle is jagged small).
	local new = CreateFrame("Frame", nil, button)
	new:SetFrameLevel(button:GetFrameLevel() + 2)
	Controls.Shape(new, "surfaceContainerLow", BACK / 2)
	local dot = CreateFrame("Frame", nil, new)
	dot:SetPoint("CENTER")
	Controls.Shape(dot, "error", DOT / 2)
	new:Hide()
	local mark = CreateFrame("Frame", nil, button)
	mark:SetFrameLevel(button:GetFrameLevel() + 2)
	Controls.Shape(mark, "surfaceContainerLow", MARK / 2)
	mark.glyph = Controls.Glyph(mark, "star", GLYPH, "onSurface", true)
	mark.glyph:SetPoint("CENTER")
	mark:Hide()
	signs[button] = { quest = quest, new = new, dot = dot, mark = mark }
	Size.Bind(button, fit)
	-- The game forgets that an item is new when the pointer is on it (ContainerFrame.lua:1738).
	button:HookScript("OnEnter", function(self)
		signs[self].new:Hide()
		-- Or the next drawing of this slot would bring the dot back.
		if shown[self] then shown[self].new = false end
	end)
end

-- Runs after the game's own click. Only a left click: should the game ever do something with it,
-- it picks the item up, and then nothing is marked.
local function clicked(button, mouse)
	local record = shown[button]
	if mouse ~= "LeftButton" or not record or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() or CursorHasItem()
		or IsModifiedClick("CHATLINK") or IsModifiedClick("DRESSUP") or IsModifiedClick("SPLITSTACK") then
		return
	end
	Rules.NextMark(record)
end

local function make(bag, slot)
	local button = CreateFrame("ItemButton", nil, holders[bag], "ContainerFrameItemButtonTemplate")
	button:SetID(slot)
	dress(button)
	button:HookScript("OnClick", clicked)
	buttons[bag][slot] = button
	return button
end

-- A slot that only shows a record, for the gallery. It takes no mouse, so it never acts on a
-- bag. record: as the store makes them, with bag and slot of none. sampleBag, family: of the bag an empty one would lie in.
function Slot.Sample(parent, record)
	-- A holder of ours takes what the layout writes, so nothing is written into the button.
	local holder = CreateFrame("Frame", nil, parent)
	local button = CreateFrame("ItemButton", nil, holder, "ContainerFrameItemButtonTemplate")
	button:EnableMouse(false)
	button:SetPoint("TOPLEFT")
	dress(button)
	Slot.Draw(button, record)
	button:Show()
	Size.Bind(holder, function(self)
		self:SetSize(dp(Slot.SIZE), dp(Slot.SIZE))
	end)
	return holder
end

-- The button of a slot, made if it can be. nil in combat for a slot never made.
function Slot.Get(bag, slot)
	local button = buttons[bag] and buttons[bag][slot]
	if button or InCombatLockdown() or not holders[bag] then return button end
	return make(bag, slot)
end

-- Every button made for a bag, by slot.
function Slot.Buttons(bag)
	return buttons[bag] or {}
end

function Slot.Record(button)
	return shown[button]
end

-- The button stands for this many free slots, or with nil only for its own. Drawn with Slot.Draw.
function Slot.Stand(button, count)
	free[button] = count
end

local searching = false

-- Whether the player searches. Records say so only of slots with an item.
function Slot.Search(on)
	if on == searching then return end
	searching = on
	for button, record in pairs(shown) do
		if record.bag and not record.key then Slot.Draw(button, record) end
	end
end

-- Shows a record on its button: picture, count, quality, lock, cooldown, signs.
function Slot.Draw(button, record)
	shown[button] = record
	local filled = record.key ~= nil
	local icon, sign = button.icon, signs[button]
	icon:SetTexture(record.icon)
	icon:SetDesaturated(record.locked)
	-- Locked, or left out by the search: drawn as disabled content. The search finds no empty slot.
	button:SetAlpha((record.locked or record.filtered or searching and not filled) and Controls.DisabledContent or 1)
	local count = record.count or not filled and free[button] or nil
	button.Count:SetText(count and count > 1 and count or "")
	button.Count:SetShown(count ~= nil and count > 1)
	-- Quality is the game's color, as data. Missing quality draws no ring.
	local color = record.quality and record.quality > 1 and ITEM_QUALITY_COLORS[record.quality]
	if color then
		button.IconBorder:SetVertexColor(color.r, color.g, color.b)
	end
	button.IconBorder:SetShown(color and true or false)
	Look.RefreshItem(button, not filled)
	if not filled then
		-- Our tile is the empty slot.
		icon:SetAlpha(0)
	end
	-- An empty slot of a bag for one kind of thing shows what fits in it.
	if filled then
		Kinds.Show(button)
	elseif record.bag then
		local _, family = Store.Size(record.bag)
		Kinds.Show(button, record.bag, family)
	else
		Kinds.Show(button, record.sampleBag, record.family)
	end
	if filled and record.quest then
		Look.TintItem(button, Look.QUEST_R, Look.QUEST_G, Look.QUEST_B)
	end
	sign.quest:SetShown(filled and record.starts)
	sign.new:SetShown(filled and record.new)
	local mark = Rules.Mark(record)
	sign.mark:SetShown(mark ~= nil)
	if mark then Controls.SetIcon(sign.mark.glyph, mark == "favorite" and "star" or "paid", true) end
	if filled and record.bag then
		Slot.Cooldown(button, record)
	else
		icon:SetVertexColor(1, 1, 1)
		button.Cooldown:Hide()
	end
end

-- As the game does it (ContainerFrame.lua:1994-2000): an item that cannot be used until
-- something happens (a potion after combat) is drawn darker.
function Slot.Cooldown(button, record)
	local start, duration, enable = Store.Cooldown(record.bag, record.slot)
	CooldownFrame_Set(button.Cooldown, start, duration, enable)
	local dark = duration and duration > 0 and enable == 0
	local shade = dark and 0.4 or 1
	button.icon:SetVertexColor(shade, shade, shade)
end

-- Cooldowns of every slot that can be seen.
function Slot.Cooldowns()
	for button, record in pairs(shown) do
		if record.key and record.bag and button:IsVisible() then
			Slot.Cooldown(button, record)
		end
	end
end
