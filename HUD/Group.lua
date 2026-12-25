--[[-----------------------------------------------------------------------------
	Party and raid. The game's own group headers hand out the cards, in combat too,
	so who stands where is never decided here. Sorted by group, each raid group has a
	header of its own. How large the cards of a raid are, and which groups stand first,
	is decided here, and only out of combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Media, Theme, dpEven = T.HUD, T.Media, T.Theme, T.dpEven
local ipairs, select, ceil, floor, max, issecretvalue = ipairs, select, math.ceil, math.floor, math.max, issecretvalue
local GetRaidRosterInfo, GetNumGroupMembers, IsInRaid = GetRaidRosterInfo, GetNumGroupMembers, IsInRaid
local Get = T.Settings.Get

local MEMBERS, GROUPS = 5, 8

-- In dp. y is from the middle of the screen. x and y are for the whole block.
local PARTY = { width = T.HUD.PARTY, height = 52, gap = 8, x = 32, y = 16 }
-- top: where the raid begins, so it starts at the same corner with cards of any size.
local RAID = { gap = 4, x = 32, top = 356 }
-- Party cards side by side: in the middle of where the raid stands.
local SIDE = 248
-- The sizes of raid cards, for so many members in so many groups. No block is wider than the last one.
local SIZES = {
	{ members = 10, groups = 5, width = 144, height = 48 },
	{ members = 20, groups = 6, width = 120, height = 44 },
	{ members = GROUPS * MEMBERS, groups = GROUPS, width = 92, height = 40 },
}
-- For the number of a group, above its column or left of its row.
local ROOM = 16

local function across()
	local count = Get("group.self") and MEMBERS or MEMBERS - 1
	if Get("group.stack") == "side" then
		return count, 1
	end
	return 1, count
end

-- The game puts a header's cards in place again for every attribute that changes, so it is told
-- to ignore all but the last. level: whether its cards stand side by side. Sizes in pixels.
local function arrangeHeader(header, width, height, gap, level)
	header:SetAttribute("_ignore", "attributeChanges")
	for n = 1, header.count do
		local card = header:GetAttribute("child" .. n)
		-- The game only adds points, and another layout uses others.
		card:ClearAllPoints()
		card:SetSize(width, height)
		card:arrange()
	end
	header:SetAttribute("columnSpacing", gap)
	header:SetAttribute("columnAnchorPoint", level and "TOP" or "LEFT")
	header:SetAttribute("point", level and "LEFT" or "TOP")
	header:SetAttribute("xOffset", gap)
	header:SetAttribute("_ignore", nil)
	header:SetAttribute("yOffset", -gap)
end

local function arrangeParty(holder)
	local header = holder.headers[1]
	header:ClearAllPoints()
	header:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	header:SetAttribute("_ignore", "attributeChanges")
	header:SetAttribute("showPlayer", Get("group.self"))
	arrangeHeader(header, dpEven(PARTY.width), dpEven(PARTY.height), dpEven(PARTY.gap), Get("group.stack") == "side")
end

-- ---------------------------------------------------------------------------
-- The block of a raid
-- ---------------------------------------------------------------------------

local function has(which, group)
	return which % 2 ^ group >= 2 ^ (group - 1)
end

-- How many are in the raid, how many groups have somebody in them, and which: a number with a bit for each.
-- Sorted by role, one header fills columns of five whatever the group, and those count as groups. Nothing
-- outside a raid. While the game hides it, what was known last of this raid.
local last = {}
local function roster()
	if not IsInRaid() then
		last.members, last.groups, last.which = nil, nil, nil
		return
	end
	local members, groups, which = GetNumGroupMembers(), 0, 0
	if issecretvalue(members) then
		return last.members, last.groups, last.which
	elseif HUD.RaidCards.byRole then
		groups = ceil(members / MEMBERS)
		which = 2 ^ groups - 1
		last.members, last.groups, last.which = members, groups, which
		return members, groups, which
	end
	for i = 1, members do
		local _, _, group = GetRaidRosterInfo(i)
		if issecretvalue(group) then
			return last.members, last.groups, last.which
		elseif group and not has(which, group) then
			groups, which = groups + 1, which + 2 ^ (group - 1)
		end
	end
	last.members, last.groups, last.which = members, groups, which
	return members, groups, which
end

-- Another order needs a reload, so what counts is how the raid was built.
local function numbered()
	return Get("raid.numbers") and not HUD.RaidCards.byRole
end

-- The size of so many columns or rows of cards, in pixels.
local function extent(size, count)
	local gap = dpEven(RAID.gap)
	local width, height = dpEven(size.width) + gap, dpEven(size.height) + gap
	if Get("raid.flow") == "rows" then
		return MEMBERS * width - gap, count * height - gap
	end
	return count * width - gap, MEMBERS * height - gap
end

-- Room for the numbers: left of the cards and above them, in pixels.
local function margins()
	if not numbered() then
		return 0, 0
	elseif Get("raid.flow") == "rows" then
		return dpEven(ROOM), 0
	end
	return 0, dpEven(ROOM)
end

-- The size of the player, while cards do not fit themselves to the raid.
local own = { groups = GROUPS }

-- The whole block takes the room of its largest form, so its place never depends on who is there.
local function measureRaid()
	local width, height = 0, 0
	local left, above = margins()
	if Get("raid.fit") then
		for _, size in ipairs(SIZES) do
			local wide, high = extent(size, size.groups)
			width, height = max(width, wide), max(height, high)
		end
	else
		own.width, own.height = Get("raid.width"), Get("raid.height")
		width, height = extent(own, GROUPS)
	end
	return width + left, height + above
end

-- How far below the upper edge of the block the cards begin, in pixels. Who moved the block to the middle
-- or the lower part of the screen has it grow from there.
local function begin(size)
	local _, above = margins()
	local _, whole = measureRaid()
	local _, high = extent(size, size.groups)
	local point = T.Settings.Position("raid")
	if not point or point:find("TOP") then
		return above
	elseif point:find("BOTTOM") then
		return whole - high
	end
	return above + floor((whole - above - high) / 2)
end

-- Whether cards of this size would come closer to the focus card or its castbar than to each other. The lines
-- for threat and debuffs reach past a card, so they count.
local function meetsFocus(size, groups)
	local fl, fb, fr, ft = HUD.FocusSpace()
	if not fl then
		return false
	end
	local left, bottom, _, height = HUD.Rect(HUD.RaidCards.mover)
	local beside = margins()
	local wide, high = extent(size, groups)
	local top = bottom + height - begin(size)
	left = left + beside
	local clear = dpEven(RAID.gap) + T.dp(HUD.PAST)
	return left - clear < fr and left + wide + clear > fl and top - high - clear < ft and top + clear > fb
end

-- The size for this raid: the largest that is meant for it and keeps clear of the focus card.
local function sizeFor(members, groups)
	if not Get("raid.fit") then
		own.width, own.height = Get("raid.width"), Get("raid.height")
		return own
	end
	for _, size in ipairs(SIZES) do
		if members and members <= size.members and groups <= size.groups and not meetsFocus(size, groups) then
			return size
		end
	end
	return SIZES[#SIZES]
end

-- Which place a group has. Those with members come first, so the block has no holes. The others follow,
-- because somebody may come into one of them in a fight.
local function placesOf(which, groups)
	local places, first, later = {}, 0, groups or 0
	for group = 1, GROUPS do
		if not which or not Get("raid.fit") then
			places[group] = group - 1
		elseif has(which, group) then
			places[group], first = first, first + 1
		else
			places[group], later = later, later + 1
		end
	end
	return places
end

-- The numbers are not protected, so they come and go in a fight too.
local function showNumbers(holder, which)
	local wanted = numbered()
	for group, label in ipairs(holder.numbers) do
		label:SetShown(wanted and which ~= nil and has(which, group))
	end
end

local function arrangeRaid(holder)
	local members, groups, which = roster()
	local size, places = sizeFor(members, groups), placesOf(which, groups)
	holder.size, holder.which = size, which
	local width, height, gap = dpEven(size.width), dpEven(size.height), dpEven(RAID.gap)
	local rows, beside, top = Get("raid.flow") == "rows", (margins()), begin(size)
	for i, header in ipairs(holder.headers) do
		local x = beside + (rows and 0 or places[i] * (width + gap))
		local y = -top - (rows and places[i] * (height + gap) or 0)
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", holder, "TOPLEFT", x, y)
		arrangeHeader(header, width, height, gap, rows)
		local label = holder.numbers[i]
		if label then
			Media.Text(label, "labelSmall", "OUTLINE")
			label:ClearAllPoints()
			if rows then
				label:SetPoint("CENTER", holder, "TOPLEFT", beside / 2, y - height / 2)
			else
				label:SetPoint("CENTER", holder, "TOPLEFT", x + width / 2, y + dpEven(ROOM) / 2)
			end
		end
	end
	showNumbers(holder, which)
end

-- Arranges the raid again when it needs another size or order. Not in combat.
local function look()
	local holder = HUD.RaidCards
	local members, groups, which = roster()
	-- Out of a raid nothing is seen, and the next one may be like the last.
	if IsInRaid() and (which ~= holder.which or sizeFor(members, groups) ~= holder.size) then
		holder.mover.update()
	end
end

-- For what changes the room: the focus card has moved.
function HUD.FitRaid()
	if HUD.RaidCards then
		look()
	end
end

local function paintNumber(label)
	label:SetTextColor(Theme.Color("onNight"))
end

local function addNumbers(holder)
	for group = 1, GROUPS do
		local label = holder:CreateFontString(nil, "OVERLAY")
		Media.Text(label, "labelSmall", "OUTLINE")
		label:SetText(group)
		label:Hide()
		Theme.Bind(label, paintNumber)
		holder.numbers[group] = label
	end
end

-- group: which raid group it shows, or nil for everyone. count: how many cards it needs.
local function newHeader(holder, name, show, group, count)
	local header = T.oUF:SpawnHeader(name, nil,
		show, true,
		"point", "TOP",
		"groupFilter", group,
		"sortMethod", "INDEX",
		"maxColumns", ceil(count / MEMBERS),
		"unitsPerColumn", MEMBERS,
		"columnAnchorPoint", "LEFT")
	header.count = count
	if show == "showRaid" and not group then
		header:SetAttribute("groupBy", "ASSIGNEDROLE")
		header:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
	end
	header:SetParent(holder)
	header:Show()
	-- The game makes a card when it is first needed, which can be in combat, where it could not
	-- be built. Starting before the first member makes all of them now.
	header:SetAttribute("startingIndex", 1 - count)
	header:SetAttribute("startingIndex", 1)
	return header
end

local function newHolder(mover)
	local holder = CreateFrame("Frame", nil, HUD.Root)
	holder.headers = {}
	mover.point = "LEFT"
	return holder
end

local function measureParty()
	local width, height, gap = dpEven(PARTY.width), dpEven(PARTY.height), dpEven(PARTY.gap)
	local columns, rows = across()
	return columns * (width + gap) - gap, rows * (height + gap) - gap
end

-- The raid frames are hidden with everything in them. The raid panel at the left edge stays, for
-- markers and ready checks.
local function hideBlizzardRaid()
	local frames = CompactRaidFrameContainer
	if frames then
		local nowhere = CreateFrame("Frame")
		nowhere:Hide()
		frames:UnregisterAllEvents()
		frames:SetParent(nowhere)
	end
end

HUD.Part(function()
	if not Get("group.party") then
		return
	end
	local mover = { id = "party", words = T.L["Party"], x = PARTY.x, radius = 16, measure = measureParty, inside = arrangeParty }
	local holder = newHolder(mover)
	-- A row of cards would cover the focus card, so it starts where the raid stands.
	mover.upwards = function()
		-- A column stands above the pet card, and rises with it.
		return Get("group.stack") == "side" and SIDE or PARTY.y + HUD.CardLift()
	end
	T.oUF:SetActiveStyle("TonalUIParty")
	local header = newHeader(holder, "TonalUIParty", "showParty", nil, MEMBERS)
	holder.headers[1] = header
	HUD.Movable(holder, mover)
	-- A raid counts as a party too for the game's header, which would show your own group twice.
	header:SetVisibility("party")
	HUD.PartyCards = holder
	-- oUF hides these, but they would go on following every change in the group.
	if CompactPartyFrame then
		CompactPartyFrame:UnregisterAllEvents()
	end
end)

HUD.Part(function()
	if not Get("group.raid") then
		return
	end
	local mover = { id = "raid", words = T.L["Raid"], x = RAID.x, radius = 8, measure = measureRaid, inside = arrangeRaid }
	local holder = newHolder(mover)
	mover.upwards = function()
		-- With a size of the player's own it is counted in dp, not in whole pixels. Then a raid of version
		-- 1.0.0 stands on the same pixel, with its middle at 248.
		if not Get("raid.fit") then
			local rows, _, above = Get("raid.flow") == "rows", margins()
			local count = rows and GROUPS or MEMBERS
			return RAID.top - (count * (Get("raid.height") + RAID.gap) - RAID.gap) / 2 - above / 2 / select(2, T.Size.Screen())
		end
		local _, height = measureRaid()
		return RAID.top - height / 2 / select(2, T.Size.Screen())
	end
	holder.numbers, holder.byRole = {}, Get("group.sort") == "role"
	T.oUF:SetActiveStyle("TonalUIRaid")
	if holder.byRole then
		holder.headers[1] = newHeader(holder, "TonalUIRaid1", "showRaid", nil, GROUPS * MEMBERS)
	else
		for group = 1, GROUPS do
			holder.headers[group] = newHeader(holder, "TonalUIRaid" .. group, "showRaid", tostring(group), MEMBERS)
		end
		addNumbers(holder)
	end
	HUD.RaidCards = holder
	HUD.Movable(holder, mover)
	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("GROUP_ROSTER_UPDATE")
	watcher:SetScript("OnEvent", function()
		local _, _, which = roster()
		showNumbers(holder, which)
		HUD.WhenSafe(look)
	end)
	hideBlizzardRaid()
end)
