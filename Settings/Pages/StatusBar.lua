--[[-----------------------------------------------------------------------------
	Status bar page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, Controls, L = T.Layout, T.Controls, T.L
local ipairs, pairs, wipe = ipairs, pairs, wipe

local TITLES = { left = L["On the left"], middle = L["In the middle"], right = L["On the right"] }
local TO = { left = L["Move to the left side"], middle = L["Move to the middle"], right = L["Move to the right side"] }

local function openMenu(button, id)
	local items = {}
	for zone, ids in pairs(T.Shell.Order()) do
		for i, other in ipairs(ids) do
			if other == id then
				if i > 1 then
					items[#items + 1] = { -1, L["Move up"] }
				end
				if i < #ids then
					items[#items + 1] = { 1, L["Move down"] }
				end
				for _, place in ipairs(T.Shell.Zones) do
					if place ~= zone then
						items[#items + 1] = { place, TO[place] }
					end
				end
			end
		end
	end
	Controls.OpenMenu(button, items, nil, function(to)
		T.Shell.MoveItem(id, to)
	end)
end

local function buildZones(page, column)
	page.zones = {}
	for _, zone in ipairs(T.Shell.Zones) do
		page.zones[zone] = {
			head = column:Add(Layout.Header(column, TITLES[zone]), 16),
			card = column:Add(Layout.Card(column, 0, 4, 0)),
			-- By place, so the first is never used.
			lines = {},
		}
	end
	for _, def in ipairs(T.Shell.Items) do
		local key, id = "status." .. def.id, def.id
		local more = Controls.IconButton(column, "more_vert", function(self)
			openMenu(self, id)
		end, L["Move"])
		page.rows[key] = Layout.Toggle(column, T.Options.Get(key), more)
	end
end

-- Every row goes to the card of the side where its item stands.
local function fillZones(page)
	local order = T.Shell.Order()
	for zone, part in pairs(page.zones) do
		local card, ids = part.card, order[zone]
		wipe(card.items)
		for _, line in pairs(part.lines) do
			line:Hide()
		end
		for i, id in ipairs(ids) do
			if i > 1 then
				part.lines[i] = part.lines[i] or Layout.Divider(card)
				card:Add(part.lines[i])
			end
			local row = page.rows["status." .. id]
			row:SetParent(card)
			card:Add(row)
		end
		part.head.off, part.card.off = #ids == 0, #ids == 0
	end
end

T.Pages.Register({
	id = "status",
	order = 63,
	icon = "toolbar",
	title = L["Status bar"],
	desc = L["Time, place, money and quick settings"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		Layout.Options(page, column, L["Show"], { "status.on" })
		Layout.Reload(page, column)
		buildZones(page, column)
		Layout.Options(page, column, L["Clock"], { "game.timeMgrUseMilitaryTime", "game.timeMgrUseLocalTime" })
	end,
	refresh = function(page)
		Layout.RefreshReload(page)
		fillZones(page)
	end,
})
