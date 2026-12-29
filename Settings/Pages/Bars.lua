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

-- With a controller the game's own buttons are there, so only what works on those.
local function buildPad(page, column)
	Layout.Options(page, column, L["Controller"], { "pad.on" })
	Layout.Options(page, column, nil, { "pad.colors", "bars.names", "bars.counts" }, "pad.on")
	Layout.Reload(page, column)
	-- Beside the bars of another addon it stays away, see Shell/Shell.lua.
	if not T.Bars.Other() then
		Layout.Options(page, column, L["Experience"], { "xp.on", "xp.text" })
	end
	-- The other option of the keys does nothing here: these buttons always cast on the press
	-- (Blizzard_GamepadActionBars/ActionBarButton.lua:1059).
	Layout.Options(page, column, L["Keys"], { "game.lockActionBars" })
end

local function buildMouse(page, column)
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
	Layout.Options(page, column, L["Buttons"], { "bars.keys", "bars.names", "bars.counts", "bars.empty", "bars.seconds", "bars.ranks" })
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
	Layout.Options(page, column, L["Controller"], { "pad.on" })
	-- The one at the top is out of sight from here.
	Layout.Reload(page, column, "padReload")
	Layout.Options(page, column, nil, { "pad.colors" }, "pad.on")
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
		page.note = column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", ""))
		local build = T.Pad.On() and buildPad or buildMouse
		build(page, column)
	end,
	reveal = function(page, key)
		local number = key:match("^bar(%d)%.")
		if number and page.picker then
			pick(page, tonumber(number))
		end
	end,
	refresh = function(page)
		local other, switched = T.Bars.Other(), T.Pad.Switched()
		local words = switched and L["Bars, bags and places change with /reload."]
			or T.Pad.On() and L["A controller is on, so the game's own buttons are used."]
			or other and L["TonalUI's action bars are off because %s is running."]:format(other)
		page.note.off = not words
		page.note.label:SetText(words or "")
		Layout.RefreshReload(page)
		if page.padReload then
			page.padReload.off = not T.HUD.NeedsReload("pad.on")
			page.reload.off = not T.HUD.NeedsReload(nil, "pad.on")
		end
		page.reload.off = page.reload.off and not switched
	end,
})
