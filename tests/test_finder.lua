-- The game's window to look for a group: listing, browsing and the who list in our look.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	if options.early then client:finder(1) end
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function glyph(frame)
	for _, part in ipairs(frame.children) do
		if part.kind == "FontString" and part.icon then return part end
	end
end

local function shape(frame, role)
	for _, part in ipairs(frame.children) do
		if part.kind == "Texture" and part.role == role then return part end
	end
end

local function sameColor(text, color, what)
	for i = 1, 3 do near(text.painted[i], color[i], 0.01, what) end
end

local MAGE, PRIEST = { 0.25, 0.78, 0.92 }, { 1, 1, 1 }

for _, early in ipairs({ false, true }) do
	test("the window is dressed when the game loads it " .. (early and "before us" or "later"), function()
		local client, _, env = start({ early = early })
		local w = client:finder(1)
		for _, name in ipairs({ "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
			local page = env[name]
			equal(page.NineSlice.alpha, 0)
			equal(page.Bg.alpha, 0)
			equal(page.TopTileStreaks.alpha, 0)
			local title = page.TitleContainer.TitleText
			equal(title.justify, "LEFT")
			equal(title:GetLeft() >= w:GetLeft() + 48, true)
			equal(title:GetRight() <= env.LFGParentFrameCloseButton:GetLeft(), true)
		end
		equal(env.LFGListingFrame.Inset.children[1].alpha, 0)
		equal(env.LFGListingFrame.DividerFrame.children[1].alpha, 0)
		equal(glyph(env.LFGParentFrameCloseButton).icon, "close")
		-- The eye of the game stays, only smaller.
		equal(env.LFGParentFramePortrait.texture.alpha, 1)
		noErrors(client)
	end)
end

test("the pages stand on a rail with our icons", function()
	local client, _, env = start()
	local w = client:finder(1)
	local tabs = { w.ListingTab, w.BrowsingTab, w.WhoListingTab }
	for i, icon in ipairs({ "assignment", "search", "groups" }) do
		equal(tabs[i].Background.alpha, 0)
		equal(tabs[i].Icon.alpha, 0)
		equal(glyph(tabs[i]).icon, icon)
	end
	equal(w.ListingTab.SelectedTexture:IsShown(), true)
	client:click(w.WhoListingTab)
	equal(env.LFGWhoListFrame:IsShown(), true)
	equal(w.WhoListingTab.SelectedTexture:IsShown(), true)
	equal(w.ListingTab.SelectedTexture:IsShown(), false)
	noErrors(client)
end)

test("roles keep their icons, and their boxes have a ground on the picture", function()
	local client, T, env = start()
	client:finder(1)
	local p = env.LFGListingFrame
	for _, key in ipairs({ "Tank", "Healer", "DPS" }) do
		local b = p.SoloRoleButtons[key]
		equal(b.Background.alpha, 0)
		equal(b:GetNormalTexture().alpha, 1)
		equal(shape(b.CheckButton, "night") ~= nil, true)
		equal(b.CheckButton:GetCheckedTexture().texture, T.Media.MenuTicked)
	end
	equal(p.GroupRoleButtons.RolePollButton.Left.alpha, 0)
	equal(p.PostButton:GetBottom(), p.BackButton:GetBottom())
	noErrors(client)
end)

test("roles, classes and newcomers have our icons, again after every fill", function()
	local client, T, env = start()
	client:finder(1)
	local function file(texture) return (texture.texture:match("Media\\(.+)%-%d+%.tga$")) end
	local page = env.LFGListingFrame
	equal(file(page.SoloRoleButtons.Tank:GetNormalTexture()), "Roles\\TANK")
	equal(file(page.SoloRoleButtons.Healer:GetNormalTexture()), "Roles\\HEALER")
	equal(file(page.SoloRoleButtons.DPS:GetNormalTexture()), "Roles\\DAMAGER")
	equal(file(page.NewPlayerFriendlyButton:GetNormalTexture()), "Roles\\NEWCOMER")
	equal(page.NewPlayerFriendlyButton.newcomer.alpha, 0)
	local row = client:listings({ { name = "Kess", class = MAGE, healer = true, damage = true, kinds = { "groupfinder-icon-role-large-tank", "groupfinder-icon-class-druid" } } })[1]
	local data = row.DataDisplay
	for _ = 1, 2 do
		equal(file(row.ClassIcon), "Classes\\MAGE-BOLD")
		equal(file(row.NewPlayerFriendlyIcon), "Roles\\NEWCOMER")
		equal(file(data.RoleCount.DamagerIcon), "Roles\\DAMAGER")
		equal(file(data.Solo.Roles[1]), "Roles\\HEALER"); equal(file(data.Solo.Roles[2]), "Roles\\DAMAGER")
		equal(file(data.Enumerate.Icons[1]), "Roles\\TANK"); equal(file(data.Enumerate.Icons[2]), "Classes\\DRUID-BOLD")
		equal(data.Enumerate.Icons[3].texture, "groupfinder-icon-emptyslot", "an empty place stays")
		env.LFGBrowseSearchEntry_Update(row)
	end
	noErrors(client)
end)

test("kinds of groups are plain cards, and nothing of ours lies in the game's buttons", function()
	local client, _, env = start()
	client:finder(1)
	local before = #client:kinds({ { 2, "Dungeons" } })[1].children
	local buttons = client:kinds({ { 2, "Dungeons" }, { 116, "Quests & Zones" }, { 118, "Battlegrounds" }, { 120, "Custom" } })
	equal(#buttons[1].children, before)
	local cards = {}
	for _, part in ipairs(env.LFGListingFrame.CategoryView.children) do if part.light then cards[#cards + 1] = part end end
	equal(#cards, 4)
	for i, icon in ipairs({ "skull", "assignment", "swords", "edit" }) do
		equal(buttons[i].Icon.alpha, 0)
		equal(buttons[i].Cover.alpha, 0)
		equal(glyph(cards[i]).icon, icon)
		equal(cards[i]:GetLeft() >= buttons[i]:GetLeft() and cards[i]:GetBottom() >= buttons[i]:GetBottom(), true)
	end
	-- The light follows the pointer.
	buttons[2].scripts.OnEnter(buttons[2])
	equal(cards[2].light:IsShown(), true)
	buttons[2].scripts.OnLeave(buttons[2])
	equal(cards[2].light:IsShown(), false)
	-- Fewer kinds: the cards of the others go with their buttons.
	client:kinds({ { 118, "Battlegrounds" } })
	equal(cards[2]:IsShown(), false)
	equal(glyph(cards[1]).icon, "swords")
	noErrors(client)
end)

test("activities: folded, ticked, partly ticked, and again after every fill", function()
	local client, T, env = start()
	client:finder(1)
	local rows = client:activities({ { name = "Classic Dungeons", ticked = "some" }, { name = "Deadmines", level = "17-26", ticked = "all" }, { name = "Zul'Farrak", level = "44-54", color = { 1, 0.5, 0.25 } } })
	local function dash(row) return glyph(row.CheckButton) end
	equal(glyph(rows[1].ExpandOrCollapseButton).icon, "keyboard_arrow_down")
	equal(rows[1].ExpandOrCollapseButton:GetNormalTexture().alpha, 0)
	equal(dash(rows[1]):IsShown(), true)
	equal(dash(rows[2]):IsShown(), false)
	equal(rows[2].CheckButton:GetCheckedTexture().texture, T.Media.MenuTicked)
	sameColor(rows[3].NameButton.Name, { 1, 0.5, 0.25 }, "too hard")
	sameColor(rows[2].NameButton.Name, { T.Theme.Color("onNightVariant") }, "fits")
	-- A row gets another activity.
	client:activities({ { name = "Classic Dungeons", ticked = "all", closed = true }, { name = "Zul'Farrak", level = "44-54", color = { 1, 0.5, 0.25 } } })
	equal(glyph(rows[1].ExpandOrCollapseButton).icon, "chevron_right")
	equal(dash(rows[1]):IsShown(), false)
	equal(rows[1].CheckButton:GetCheckedTexture().texture, T.Media.MenuTicked)
	equal(rows[1].CheckButton:GetCheckedTexture().slice, nil)
	near(rows[1].CheckButton:GetCheckedTexture():GetWidth(), 20, 0.1)
	sameColor(rows[2].NameButton.Name, { 1, 0.5, 0.25 }, "too hard")
	near(rows[2].NameButton:GetWidth(), rows[2].NameButton.Name:GetWidth(), 0.1)
	noErrors(client)
end)

test("the comment is a field we never write in, and there is no card for a kind without activities", function()
	local client, _, env = start()
	client:finder(1)
	client:activities({ { name = "Deadmines", level = "17-26" } })
	local view = env.LFGListingFrame.ActivityView
	local card
	for _, part in ipairs(view.children) do if part.kind == "Frame" and shape(part, "nightRaised") then card = card or part end end
	equal(card:IsShown(), true)
	equal(shape(view.Comment, "nightRaised") ~= nil, true)
	-- The game guards this box, so its scripts stay as they were.
	equal(view.Comment.EditBox.scripts.OnEditFocusGained, nil)
	equal(view.Comment.EditBox.scripts.OnEditFocusLost, nil)
	equal(view.Comment.TopLeftTex.alpha, 0)
	client:activities({}, true)
	equal(card:IsShown(), false)
	noErrors(client)
end)

test("a member of a group reads what is listed", function()
	local client, T, env = start()
	client:finder(1)
	local view = client:locked({ "Deadmines", "Shadowfang Keep" })
	for line in view.framePool:EnumerateActive() do
		equal(line.Text.font, T.Media.Regular)
		near(line:GetWidth(), line.Text:GetWidth(), 0.1)
	end
	noErrors(client)
end)

test("listings are cards: class colors stay, what is gone is faint, headings fold", function()
	local client, T, env = start()
	client:finder(2)
	local rows = client:listings({ { heading = true }, { name = "Kess", class = MAGE, own = true }, { name = "Ilo", class = PRIEST }, { name = "Zed", class = MAGE, gone = true } })
	equal(rows[2].ResultBG.alpha, 0)
	equal(shape(rows[2], "nightRaised") ~= nil, true)
	sameColor(rows[2].Name, MAGE, "mage")
	sameColor(rows[3].Name, PRIEST, "priest")
	sameColor(rows[4].Name, { T.Theme.Color("nightFaint") }, "gone")
	sameColor(rows[2].ActivityName, { T.Theme.Color("onNightVariant") }, "activity")
	equal(glyph(rows[2].DataDisplay.DelistButton).icon, "close")
	equal(glyph(rows[1]).icon, "keyboard_arrow_up")
	client:click(rows[1])
	equal(glyph(rows[1]).icon, "keyboard_arrow_down")
	client:click(rows[1])
	equal(glyph(rows[1]).icon, "keyboard_arrow_up")
	-- The same row for someone else, and an update without a fill.
	rows[4].info = { name = "Amy", class = MAGE, matches = { 0, 0.67, 1 } }
	env.LFGBrowseSearchEntry_Update(rows[4])
	sameColor(rows[4].Name, MAGE, "back")
	sameColor(rows[4].ActivityName, { 0, 0.67, 1 }, "matches")
	noErrors(client)
end)

test("the buttons of the search, and the wheel while it runs", function()
	local client, _, env = start()
	client:finder(2)
	local p = env.LFGBrowseFrame
	equal(glyph(p.RefreshButton).icon, "refresh")
	equal(p.RefreshButton.Icon.alpha, 0)
	p.OptionsButton.scripts.OnEnter(p.OptionsButton)
	equal(p.OptionsButton.Icon.texture, nil)
	equal(p.OptionsButton:GetRight() <= p:GetRight() - 8, true)
	equal(p.SearchingSpinner.BackgroundFrame.Framing.alpha, 0)
	equal(p.SearchingSpinner.AnimFrame.Circle.gray, true)
	equal(p.GroupInviteButton.Left.alpha, 0)
	noErrors(client)
end)

test("the tooltip of a listing lies on our card and holds our wider text", function()
	local client, T, env = start()
	client:finder(2)
	local tip = env.LFGBrowseSearchEntryTooltip
	equal(tip.NineSlice.alpha, 0)
	env.LFGBrowseSearchEntryTooltip_UpdateAndShow(tip)
	equal(client.tipLine.font, T.Media.Regular)
	equal(tip:GetWidth() >= client.tipLine:GetUnboundedStringWidth() + 21, true)
	equal(client.tipMate.Name.font, T.Media.Regular)
	sameColor(client.tipMate.Name, { 0.78, 0.61, 0.43 }, "class")
	noErrors(client)
end)

test("the who list: cards with the class in its color, hidden names, and its own search", function()
	local client, T, env = start()
	client:finder(3)
	local rows = client:who({ { name = Fake.hide("Kess"), class = MAGE }, { name = "Ilo", class = PRIEST, chosen = true } })
	equal(rows[1].Background.alpha, 0)
	sameColor(rows[1].Class, MAGE, "mage")
	sameColor(rows[2].Class, PRIEST, "priest")
	equal(rows[2].Selected:IsShown(), true)
	equal(rows[2].Selected.alpha, 1)
	equal(rows[1].InviteButton.Icon.alpha, 1)
	local p = env.LFGWhoListFrame
	equal(glyph(p.WhoSearch).icon, "arrow_forward")
	equal(glyph(p.EditBox).icon, "search")
	equal(p.WhoSearch:GetLeft() >= p.EditBox:GetRight(), true)
	client:who({ { name = "Zed", class = PRIEST } })
	sameColor(rows[1].Class, PRIEST, "again")
	noErrors(client)
end)

test("a page the game closes to addons is left alone, the others are dressed", function()
	local client, _, env = start({ early = true, set = { ["finder.on"] = false } })
	equal(env.LFGBrowseFrame.NineSlice.alpha, 1)
	local other = Fake.new({})
	other:loadAll()
	other:finder(1)
	function other.env.LFGBrowseFrame:IsForbidden() return true end
	other:event("PLAYER_LOGIN")
	other:event("PLAYER_ENTERING_WORLD")
	other:settle()
	equal(other.env.LFGBrowseFrame.NineSlice.alpha, 1)
	equal(other.env.LFGWhoListFrame.NineSlice.alpha, 0)
	noErrors(other)
	noErrors(client)
end)

test("nothing is written into the game's frames, and with the option off nothing changes", function()
	local function fields(on)
		local client, _, env = start({ set = { ["finder.on"] = on } })
		client:finder(1)
		client:kinds({ { 2, "Dungeons" } })
		client:activities({ { name = "Deadmines", level = "17-26" } })
		client:listings({ { heading = true }, { name = "Kess", class = MAGE } })
		client:who({ { name = "Ilo", class = PRIEST } })
		noErrors(client)
		local list = {}
		for _, name in ipairs({ "LFGParentFrame", "LFGListingFrame", "LFGBrowseFrame", "LFGWhoListFrame" }) do
			local function walk(frame, path)
				for key, value in pairs(frame) do
					if type(key) == "string" then list[path .. "." .. key] = true end
					if type(key) == "string" and type(value) == "table" and value.isFrame and value.parent == frame then walk(value, path .. "." .. key) end
				end
			end
			walk(env[name], name)
		end
		return list, env
	end
	local without, env = fields(false)
	equal(env.LFGListingFrame.NineSlice.alpha, 1)
	equal(env.LFGWhoListFrame.ScrollBox.rows[1].Background.alpha, 1)
	-- What the stand-in keeps for itself when a method is called.
	local own = { version = true, measuring = true, l = true, b = true, r = true, t = true, ownAlpha = true, justify = true, noWrap = true, painted = true, insets = true,
		flags = true, width = true, height = true, font = true, fontSize = true, NormalFont = true, HighlightFont = true, DisabledFont = true, checked = true }
	for path in pairs((fields(true))) do
		local key = path:match("[^.]+$")
		if not without[path] and not own[key] then error("written into the game's frame: " .. path) end
	end
end)

test("hidden widths and colors, as in a dungeon, do no harm", function()
	local client, T, env = start()
	client:finder(1)
	local line
	for each in client:locked({ "Deadmines" }).framePool:EnumerateActive() do line = each end
	-- The game reads the width once for its own size, which it may, and then we do.
	local asked = 0
	line.Text.GetWidth = function() asked = asked + 1; return asked > 1 and Fake.hide(50) or 50 end
	env.LFGListingLockedView_SetLineContent(env.LFGListingFrame.LockedView, line)
	client:finder(2)
	local row = client:listings({ { name = "Kess", class = MAGE, healer = true } })[1]
	row.ClassIcon.GetWidth = function() return Fake.hide(20) end
	row.Name.GetTextColor = function() return Fake.hide(1), Fake.hide(1), Fake.hide(1) end
	env.LFGBrowseSearchEntry_Update(row)
	equal(row.ClassIcon.texture:match("Classes\\MAGE") ~= nil, true)
	local tip = env.LFGBrowseSearchEntryTooltip
	env.LFGBrowseSearchEntryTooltip_UpdateAndShow(tip)
	client.tipLine.GetUnboundedStringWidth = function() return Fake.hide(80) end
	env.LFGBrowseSearchEntryTooltip_UpdateAndShow(tip)
	noErrors(client)
end)
