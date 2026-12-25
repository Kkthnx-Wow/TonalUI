--[[-----------------------------------------------------------------------------
	About page: version, where to find and support TonalUI, commands and licenses.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Layout, L = T.Layout, T.L
local format, ipairs = string.format, ipairs

local LINKS = {
	{ "Discord", "https://discord.gg/Rc9wcK9cAB" },
	{ "GitHub", "https://github.com/Kkthnx-Wow/TonalUI" },
	{ "CurseForge", "https://www.curseforge.com/wow/addons/tonalui" },
}
local SUPPORT = {
	{ "Ko-fi", "https://ko-fi.com/kkthnx" },
	{ "Buy Me a Coffee", "https://buymeacoffee.com/kkthnx" },
	{ "PayPal", "https://www.paypal.com/paypalme/kkthnxtv" },
}

local function block(column, title, ...)
	column:Add(Layout.Header(column, title), 16)
	local card = column:Add(Layout.Card(column, 8, 16, 16))
	for i = 1, select("#", ...) do
		card:Add(Layout.Text(card, "bodyMedium", "onSurface", (select(i, ...))))
	end
end

local function fitMark(self)
	self:SetSize(T.dp(24), T.dp(24))
end

-- The game cannot open a page, so a click shows the address to copy.
local function links(column, title, list)
	column:Add(Layout.Header(column, title), 16)
	local card = column:Add(Layout.Card(column, 0, 4, 0))
	for _, link in ipairs(list) do
		local mark = CreateFrame("Frame", nil, card)
		T.Size.Bind(mark, fitMark)
		T.Controls.Glyph(mark, "content_copy", 24, "onSurfaceVariant"):SetPoint("CENTER")
		local row = card:Add(T.Controls.ListItem(card, {
			title = link[1],
			desc = link[2]:gsub("^https://", ""):gsub("^www%.", ""),
			height = 72,
			trailing = mark,
			onClick = function()
				T.Chat.CopyLine(link[1], link[2])
			end,
		}))
		mark:SetParent(row)
		mark:SetFrameLevel(row:GetFrameLevel() + 2)
	end
end

local function arrangeVersion()
	return T.dp(56)
end

-- A list item of one line. Three quick clicks on it open a surprise.
local function newVersion(parent)
	local row = CreateFrame("Button", nil, parent)
	T.Controls.Shape(row, "surfaceContainerHigh", 12)
	T.Controls.Interactive(row, 12, "onSurface")
	local version = C_AddOns.GetAddOnMetadata("TonalUI", "Version")
	local label = T.Controls.Label(row, "bodyLarge", "onSurface", format(L["Version %s"], version or "?"))
	T.Size.Bind(label, function(self)
		T.Media.Text(self, "bodyLarge")
		self:SetPoint("LEFT", T.dp(16), 0)
	end)
	row:SetScript("OnClick", T.Egg.Tapper())
	row.Arrange = arrangeVersion
	return row
end

local function build(_, column)
	column:Add(newVersion(column))
	links(column, L["Find TonalUI"], LINKS)
	links(column, L["Support TonalUI"], SUPPORT)
	block(column, L["Commands"], "/tonal   " .. L["Open or close this window"], "/tonal move   " .. L["Move parts of the screen"], "/tonal bind   " .. L["Set keys by pointing at buttons"],
		"/tonal items   " .. L["Look through all items"], "/tonal messages   " .. L["Conversations window"], "/tonal setup   " .. L["Run this setup again"])
	local flow = column:Add(Layout.Flow(column), 16)
	flow:Add(T.Controls.Button(flow, "tonal", L["Run setup again"], function()
		T.Setup.Start()
	end, "restart_alt"))
	block(
		column,
		L["Licenses"],
		"TonalUI: © 2026 Josh \"Kkthnx\" Russell. All Rights Reserved.",
		"oUF: Trond A Ekseth, Val Voronov, Adrian L Lange, Rainrider, MIT License",
		"LibStub, CallbackHandler: Ace3",
		"Roboto: The Roboto Project Authors, SIL Open Font License 1.1",
		"Material Symbols: Google LLC, Apache License 2.0",
		"material-color-utilities: Google LLC, Apache License 2.0",
		"Noto Color Emoji: Google LLC, SIL Open Font License 1.1",
		L["The full texts are in the folder TonalUI/Media/Licenses."]
	)
end

T.Pages.Register({
	id = "about",
	order = 100,
	icon = "info",
	title = L["About"],
	desc = L["Version, links and licenses"],
	build = build,
})
