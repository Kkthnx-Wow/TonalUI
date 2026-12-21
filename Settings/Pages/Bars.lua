--[[-----------------------------------------------------------------------------
	Action bars page.
-----------------------------------------------------------------------------]]

local _, T = ...

local Layout, L = T.Layout, T.L
local ipairs, pairs, tonumber, tostring = ipairs, pairs, tonumber, tostring

local function bar(number)
	return "bar" .. number
end

-- Only the card of the picked bar shows. It is made when it is first picked.
local function pick(page, number)
	for _, card in pairs(page.cards) do
		card.off = true
	end
	local card = page.cards[number]
	if not card then
		card = page.column:Add(Layout.Card(page.column, 0, 4, 0))
		page.cards[number] = card
		for _, key in ipairs({ ".on", ".count", ".columns", ".size", ".show" }) do
			if number > 1 or key ~= ".on" then
				Layout.Option(page, card, bar(number) .. key)
			end
		end
	end
	card.off = false
	page.picker:Set(number)
end

T.Pages.Register({
	id = "bars",
	order = 60,
	icon = "apps",
	title = L["Action bars"],
	desc = L["Your spells and their keys"],
	shown = function()
		return T.HUD.IsOn()
	end,
	build = function(page, column)
		page.other = column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", ""))
		Layout.Options(page, column, L["Show"], { "bars.on" })
		Layout.Reload(page, column)
		column:Add(Layout.Header(column, L["Bars"]), 16)
		local bars = {}
		for number = 1, 8 do
			bars[number] = { number, tostring(number) }
		end
		page.cards = {}
		page.picker = column:Add(T.Controls.Choice(column, bars, function(number)
			pick(page, number)
			T.Window.Rearrange()
		end))
		pick(page, 1)
		Layout.Options(page, column, L["Buttons"], { "bars.keys", "bars.names", "bars.counts", "bars.empty", "bars.seconds" })
		Layout.Options(page, column, L["Experience"], { "xp.on", "xp.text" })
		Layout.Options(page, column, L["Bags"], { "bags.show" })
		Layout.Options(page, column, L["Keys"], { "game.ActionButtonUseKeyDown", "game.lockActionBars" })
		local keys = column:Add(Layout.Flow(column), 16)
		keys:Add(T.Controls.Button(keys, "filled", L["Bind keys"], function()
			local answer = T.Bars.BindMode()
			if answer then
				T.Controls.Snack(answer)
			end
		end))
	end,
	reveal = function(page, key)
		local number = key:match("^bar(%d)%.")
		if number then
			pick(page, tonumber(number))
		end
	end,
	refresh = function(page)
		local other = T.Bars.Other()
		page.other.off = not other
		page.other.label:SetText(other and L["TonalUI's action bars are off because %s is running."]:format(other) or "")
		Layout.RefreshReload(page)
	end,
})
