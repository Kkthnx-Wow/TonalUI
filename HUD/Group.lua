--[[-----------------------------------------------------------------------------
	Party and raid. The game's own group headers hand out the cards, in combat too,
	so who stands where is never decided here. Sorted by group, each raid group has a
	header of its own and keeps its column.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, dpEven = T.HUD, T.dpEven
local ipairs, ceil = ipairs, math.ceil
local Get = T.Settings.Get

local MEMBERS, GROUPS = 5, 8

-- In dp. y is from the middle of the screen. x and y are for the whole block.
local PARTY = { width = T.HUD.PARTY, height = 52, gap = 8, x = 32, y = 16 }
local RAID = { width = 92, height = 40, gap = 4, x = 32, y = 248 }

local function across(form)
	if form == RAID then
		return GROUPS, MEMBERS
	end
	local count = Get("group.self") and MEMBERS or MEMBERS - 1
	if Get("group.stack") == "side" then
		return count, 1
	end
	return 1, count
end

-- The game puts a header's cards in place again for every attribute that changes, so it is told
-- to ignore all but the last.
local function arrange(holder)
	local form = holder.form
	local width, height = dpEven(form.width), dpEven(form.height)
	for i, header in ipairs(holder.headers) do
		header:ClearAllPoints()
		header:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) * (width + dpEven(form.gap)), 0)
		header:SetAttribute("_ignore", "attributeChanges")
		for n = 1, header.count do
			local card = header:GetAttribute("child" .. n)
			-- The game only adds points, and another layout uses others.
			card:ClearAllPoints()
			card:SetSize(width, height)
			card:arrange()
		end
		header:SetAttribute("columnSpacing", dpEven(form.gap))
		if form == PARTY then
			header:SetAttribute("showPlayer", Get("group.self"))
			header:SetAttribute("point", Get("group.stack") == "side" and "LEFT" or "TOP")
			header:SetAttribute("xOffset", dpEven(form.gap))
		end
		header:SetAttribute("_ignore", nil)
		header:SetAttribute("yOffset", -dpEven(form.gap))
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

local function newHolder(form, mover)
	local holder = CreateFrame("Frame", nil, HUD.Root)
	holder.form, holder.headers = form, {}
	mover.point, mover.x, mover.y = "LEFT", form.x, form.y
	mover.inside = arrange
	mover.measure = function()
		local width, height, gap = dpEven(form.width), dpEven(form.height), dpEven(form.gap)
		local columns, rows = across(form)
		return columns * (width + gap) - gap, rows * (height + gap) - gap
	end
	return holder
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
	local mover = { id = "party", words = T.L["Party"], radius = 16 }
	local holder = newHolder(PARTY, mover)
	-- A row of cards would cover the focus card, so it starts where the raid stands.
	mover.upwards = function()
		-- A column stands above the pet card, and rises with it.
		return Get("group.stack") == "side" and RAID.y or PARTY.y + HUD.CardLift()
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
	local mover = { id = "raid", words = T.L["Raid"], radius = 8 }
	local holder = newHolder(RAID, mover)
	T.oUF:SetActiveStyle("TonalUIRaid")
	if Get("group.sort") == "role" then
		holder.headers[1] = newHeader(holder, "TonalUIRaid1", "showRaid", nil, GROUPS * MEMBERS)
	else
		for group = 1, GROUPS do
			holder.headers[group] = newHeader(holder, "TonalUIRaid" .. group, "showRaid", tostring(group), MEMBERS)
		end
	end
	HUD.Movable(holder, mover)
	HUD.RaidCards = holder
	hideBlizzardRaid()
end)
