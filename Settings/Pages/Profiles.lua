--[[-----------------------------------------------------------------------------
	Profiles page: switch, create, copy, reset and delete.
-----------------------------------------------------------------------------]]

local _, T = ...

local CreateFrame = T.CreateFrame
local Controls, Layout, L, dp = T.Controls, T.Layout, T.L, T.dp
local Settings = T.Settings
local ipairs, format = ipairs, string.format

local function shownName(name)
	return name == "Default" and L["Default"] or name
end

local function askName(title, suggestion, copyFrom)
	Controls.OpenDialog({
		title = title,
		field = suggestion,
		yes = L["Create"],
		onConfirm = function(name)
			-- The game reads a | in shown text as a code.
			name = name:gsub("|", ""):match("^%s*(.-)%s*$")
			if name == "" then
				return L["Enter a name"]
			elseif name == L["Default"] or not Settings.Create(name, copyFrom) then
				return L["This name is already taken"]
			end
			Settings.Switch(name)
			Controls.Snack(format(L["Profile %s created"], name))
		end,
	})
end

local function askImport()
	Controls.OpenDialog({
		title = L["Import a profile"],
		text = L["Paste the text of a profile. It becomes a new profile, and yours stay as they are. Helpers stay off."],
		field = "",
		letters = 40000,
		label = L["Text of the profile"],
		yes = L["Import"],
		onConfirm = function(text)
			local name, n = L["Imported"], 1
			while text ~= "" and Settings.Has(name) do
				n = n + 1
				name = L["Imported"] .. " " .. n
			end
			if not Settings.Import(name, text) then
				return L["This is not the text of a profile"]
			end
			Settings.Switch(name)
			Controls.Snack(format(L["Profile %s created"], name))
		end,
	})
end

local function askReset()
	local name = shownName(Settings.Current())
	Controls.OpenDialog({
		title = L["Reset profile?"],
		text = format(L["All settings in %s go back to their defaults. This cannot be undone."], name),
		yes = L["Reset"],
		danger = true,
		onConfirm = function()
			Settings.Reset()
			Controls.Snack(format(L["Profile %s reset"], name))
		end,
	})
end

local function askDelete()
	local name = Settings.Current()
	Controls.OpenDialog({
		title = L["Delete profile?"],
		text = format(L["%s is removed, and characters that use it go back to Default. This cannot be undone."], name),
		yes = L["Delete"],
		danger = true,
		onConfirm = function()
			Settings.Delete(name)
			Controls.Snack(format(L["Profile %s deleted"], name))
		end,
	})
end

local function fitMark(self)
	self:SetSize(dp(24), dp(24))
end

local function profileRow(page, i)
	local row = page.profiles[i]
	if not row then
		local mark = CreateFrame("Frame", nil, page.card)
		T.Size.Bind(mark, fitMark)
		mark.check = Controls.Glyph(mark, "check", 24, "primary")
		mark.check:SetPoint("CENTER")
		row = Controls.ListItem(page.card, {
			title = "",
			height = 72,
			trailing = mark,
			onClick = function(self)
				Settings.Switch(self.profile)
			end,
		})
		mark:SetParent(row)
		mark:SetFrameLevel(row:GetFrameLevel() + 2)
		page.profiles[i] = page.card:Add(row)
	end
	return row
end

local function build(page, column)
	column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", L["A profile holds all settings. Each character remembers the one it uses."]))
	page.profiles = {}
	-- The buttons come first, so a long list cannot push them out of view.
	local buttons = column:Add(Layout.Flow(column), 16)
	buttons:Add(Controls.Button(buttons, "filled", L["New profile"], function()
		askName(L["New profile"], "")
	end, "add"))
	buttons:Add(Controls.Button(buttons, "tonal", L["Copy this profile"], function()
		local name = Settings.Current()
		askName(L["Copy this profile"], format(L["%s copy"], shownName(name)), name)
	end, "content_copy"))
	buttons:Add(Controls.Button(buttons, "outlined", L["Export"], function()
		T.Chat.CopyLine(shownName(Settings.Current()), Settings.Export())
	end, "arrow_upward"))
	buttons:Add(Controls.Button(buttons, "outlined", L["Import"], askImport, "arrow_downward"))
	buttons:Add(Controls.Button(buttons, "outlined", L["Reset"], askReset, "refresh"))
	page.delete = buttons:Add(Controls.Button(buttons, "outlined", L["Delete"], askDelete, "delete"))
	page.why = column:Add(Layout.Text(column, "bodyMedium", "onSurfaceVariant", L["The Default profile cannot be deleted."]), 8)
	page.card = column:Add(Layout.Card(column, 0, 4, 0), 16)
end

local function refresh(page)
	local names, current = Settings.List(), Settings.Current()
	for i, name in ipairs(names) do
		local row = profileRow(page, i)
		row.profile, row.off = name, false
		row:SetWords(shownName(name), name == current and L["In use"] or nil)
		row.trailing:SetShown(name == current)
	end
	for i = #names + 1, #page.profiles do
		page.profiles[i].off = true
	end
	page.delete:SetUsable(current ~= "Default")
	page.why.off = current ~= "Default"
end

T.Pages.Register({
	id = "profiles",
	order = 80,
	icon = "person",
	title = L["Profiles"],
	desc = function()
		return shownName(Settings.Current())
	end,
	build = build,
	refresh = refresh,
})
