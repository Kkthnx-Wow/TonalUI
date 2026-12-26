-- The game's inspect window in the look of the character window.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.saved = options.set and { version = 1, profiles = { Default = options.set } }
	local client = Fake.new(options)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, client.env
end

local function noErrors(client) equal(client.errors[1], nil, "errors") end

local function ring(button)
	for _, part in ipairs(button.children) do
		if part.kind == "Texture" and tostring(part.texture):find("Ring") then return part end
	end
end

local function glyph(frame)
	for _, part in ipairs(frame.children) do
		if part.kind == "FontString" and part.icon then return part end
	end
end

test("the window is dressed when the game loads it, the first time someone is inspected", function()
	local client, _, env = start()
	equal(env.InspectFrame, nil)
	local w = client:inspect(1, { guild = "Ironforge Guard" })
	equal(w.NineSlice.alpha, 0)
	equal(w.Bg.alpha, 0)
	equal(w.TopTileStreaks.alpha, 0)
	equal(w.Inset.Bg.alpha, 0)
	equal(w.Inset.NineSlice.alpha, 0)
	-- The panel: as far from the sides of the card as on the character window, and the slots as
	-- far inside it as the game puts the row of weapons.
	local panel
	for _, part in ipairs(w.children) do if part.role == "nightRaised" then panel = part end end
	near(panel:GetLeft() - w:GetLeft(), 8, 0.5)
	near(w:GetRight() - panel:GetRight(), 8, 0.5)
	near(panel:GetBottom() - w:GetBottom(), 8, 0.5)
	near(env.InspectHeadSlot:GetLeft() - panel:GetLeft(), 8, 0.5)
	near(panel:GetRight() - env.InspectHandsSlot:GetRight(), 8, 0.5)
	near(panel:GetTop() - env.InspectHeadSlot:GetTop(), 8, 0.5)
	near(env.InspectMainHandSlot:GetBottom() - panel:GetBottom(), 8, 0.5)
	-- Nothing of the game's inset shows on the guild page, where it ends higher.
	client:inspectPage(3)
	equal(w.Inset.Bg.alpha, 0)
	-- Title beside the portrait, the close button clear of it.
	local title = w.TitleContainer.TitleText
	equal(title.justify, "LEFT")
	equal(title:GetRight() <= w.CloseButton:GetLeft(), true)
	equal(glyph(w.CloseButton).icon, "close")
	noErrors(client)
end)

test("the pages stand on a rail with our icons, the guild only for a player in a guild", function()
	local client, _, env = start()
	local w = client:inspect(1, { guild = "Ironforge Guard" })
	local tabs = w.ModeTabs.Tabs
	for i, icon in ipairs({ "person", "swords", "shield" }) do
		equal(tabs[i].Background.alpha, 0)
		equal(tabs[i].Icon.alpha, 0)
		equal(glyph(tabs[i]).icon, icon)
	end
	equal(tabs[1].SelectedTexture:IsShown(), true)
	client:click(tabs[2])
	equal(env.InspectPVPFrame:IsShown(), true)
	equal(tabs[2].SelectedTexture:IsShown(), true)
	equal(tabs[1].SelectedTexture:IsShown(), false)
	-- Someone without a guild: the rail ends at the PvP tab.
	client:inspect(1, {})
	equal(tabs[3]:IsShown(), false)
	local rail
	for _, part in ipairs(w.ModeTabs.children) do
		if part.kind == "Frame" and part ~= tabs[1] and part ~= tabs[2] and part ~= tabs[3] then rail = part end
	end
	near(rail:GetBottom(), tabs[2]:GetBottom(), 0.5)
	client:inspect(1, { guild = "Ironforge Guard" })
	near(rail:GetBottom(), tabs[3]:GetBottom(), 0.5)
	noErrors(client)
end)

test("gear slots look like the character window's, after every fill", function()
	local client, _, env = start()
	client:inspect(1, { gear = { [1] = { "Icon1", 0.64, 0.21, 0.93 }, [5] = { "Icon2" } } })
	local head, chest, legs = env.InspectHeadSlot, env.InspectChestSlot, env.InspectLegsSlot
	equal(ring(head):IsShown(), true)
	near(ring(head).painted[1], 0.64, 0.01)
	equal(head.IconBorder.alpha, 0)
	equal(head:GetNormalTexture().alpha, 0)
	equal(head.BorderFrame.children[1].alpha, 0)
	equal(chest.icon.alpha, 1)
	equal(legs.icon.alpha < 1, true)
	-- Someone else, with other gear: the game fills the slots again.
	client:inspect(1, { gear = { [11] = { "Icon3", 0.12, 1, 0 } } })
	equal(ring(head):IsShown(), false)
	equal(head.icon.alpha < 1, true)
	equal(ring(legs):IsShown(), true)
	equal(legs:GetNormalTexture().alpha, 0)
	noErrors(client)
end)

test("the model stands on the panel, with round buttons, level and class below the name", function()
	local client, _, env = start()
	client:inspect(1)
	local model = env.InspectModelFrame
	equal(model.BackgroundTopLeft.alpha, 0)
	equal(model.BackgroundOverlay.texture, nil)
	local zoom = env.InspectModelFrameControlFrameZoomInButton
	equal(zoom.bg.alpha, 0)
	equal(zoom.icon.alpha, 0)
	equal(glyph(zoom).icon, "zoom_in")
	equal(glyph(env.InspectModelFrameControlFrameRotateResetButton).icon, "restart_alt")
	-- The level line starts where the name does.
	local level, title = env.InspectLevelText, env.InspectFrame.TitleContainer.TitleText
	near(level:GetLeft(), title:GetLeft(), 0.5)
	equal(level:GetTop() < title:GetBottom() + 2, true)
	noErrors(client)
end)

test("PvP and guild pages in our look, the tabard kept", function()
	local client, _, env = start()
	client:inspect(2, { guild = "Ironforge Guard" })
	local info = env.InspectPVPFrame.MainInfoFrame
	equal(info.Line.alpha, 0)
	equal(info.RankProgressBarDisplay.FactionBadge.alpha, 1)
	equal(info.RankProgressBarDisplay.Bar.alpha, 0)
	equal(info.RankProgressBarDisplay.swipe ~= nil, true)
	equal(info.RankProgressBarDisplay.NextRewardLevel.RingBorder.alpha, 0)
	client:inspectPage(3)
	equal(env.InspectGuildFrameBG.alpha, 0)
	equal(env.InspectGuildFrameBanner.alpha, 0)
	equal(env.InspectGuildFrameBannerBorder.alpha, 0)
	equal(env.InspectGuildFrameTabardLeftIcon.alpha ~= 0, true)
	equal(env.InspectGuildFrame.guildName.text, "Ironforge Guard")
	-- Without the level line the name stands in the middle beside the portrait.
	local title = env.InspectFrame.TitleContainer.TitleText
	local _, _, _, _, y = title:GetPoint(1)
	equal(y, -29)
	client:inspectPage(1)
	_, _, _, _, y = title:GetPoint(1)
	equal(y, -19)
	noErrors(client)
end)

test("with the option off the game's window stays as it is", function()
	local client, _, env = start({ set = { ["inspect.on"] = false } })
	local w = client:inspect(1, { gear = { [1] = { "Icon1", 0.64, 0.21, 0.93 } } })
	equal(w.NineSlice.alpha ~= 0, true)
	equal(env.InspectHeadSlot.IconBorder:IsShown(), true)
	for _, part in ipairs(w.children) do equal(part.role ~= "nightRaised", true) end
	noErrors(client)
end)

-- The room behind the model ----------------------------------------------------

local function room(model)
	for _, part in ipairs(model.children) do if part.kind == "Texture" and tostring(part.atlas or part.texture):find("transmog") then return part end end
end
local function shown(model) local picture = room(model); return picture and picture:IsShown() and tostring(picture.atlas or picture.texture):match("race%-(.+)$") or nil end

test("behind a model stands the picture of its race, on the floor and cut off at the top", function()
	local client, T, env = start()
	client:inspect(1)
	local model, own = env.InspectModelFrame, env.PaperDollFrame.CharacterModelScene
	equal(shown(model), "orc")
	client.races.target = "Scourge"
	client:inspect(1)
	equal(shown(model), "scourge")
	client:room()
	equal(shown(own), "nightelf")
	for _, frame in ipairs({ model, own }) do
		local l, b, r, t = room(frame):rect()
		local ml, mb, mr, mt = frame:rect()
		assert(l >= ml - 0.01 and r <= mr + 0.01, "wider than its place")
		near(l - ml, mr - r, 0.01); near(b, mb, 0.01)
		near((t - b) / (r - l), 494 / 294, 0.001)
		assert(t - b <= (mt - mb) * 1.151, "the sky is cut off")
	end
	noErrors(client)
end)

test("a hidden race, one without a picture and the switch leave the plain panel", function()
	local client, T, env = start()
	client:inspect(1)
	local model = env.InspectModelFrame
	client.races.target = Fake.hide("Orc")
	client:inspect(1)
	equal(shown(model), nil)
	client.races.target = "Murloc"
	client:inspect(1)
	equal(shown(model), nil)
	client.races.target = "Orc"
	client:inspect(1)
	equal(shown(model), "orc")
	T.Settings.Set("gear.room", false)
	client:settle()
	equal(shown(model), nil)
	T.Settings.Set("gear.room", true)
	client:settle()
	equal(shown(model), "orc")
	noErrors(client)
end)

test("the picture also comes with only one of the two windows in our look", function()
	local client, _, env = start({ set = { ["character.on"] = false } })
	client:inspect(1)
	client.races.target = "Tauren"
	client:inspect(1)
	equal(shown(env.InspectModelFrame), "tauren")
	noErrors(client)
end)

test("without a rank our emblem stands in the dial, and a rank keeps the game's badge", function()
	local client, _, env = start()
	client:inspect(2)
	local dial = env.InspectPVPFrame.MainInfoFrame.RankProgressBarDisplay
	for _ = 1, 2 do
		dial:UpdateFactionBadge(0)
		assert(dial.FactionBadge.texture:find("Factions\\Horde-", 1, true), dial.FactionBadge.texture)
		equal(dial.FactionBadge:GetWidth(), dial.FactionBadge:GetHeight())
		dial:UpdateFactionBadge(7)
		equal(dial.FactionBadge.texture, "UI-Character-Info-Honor-Icon-7")
	end
	local own = env.PVPRankFrame.MainInfoFrame.RankProgressBarDisplay
	own:UpdateFactionBadge(0)
	assert(own.FactionBadge.texture:find("Factions\\Horde-", 1, true), own.FactionBadge.texture)
	own.FactionBadge.GetAtlas = function() return Fake.hide("UI-Character-Info-Honor-Icon-Horde") end
	own:UpdateFactionBadge(3)
	equal(own.FactionBadge.texture, "UI-Character-Info-Honor-Icon-3")
	noErrors(client)
end)

test("a player too far away has our emblem in place of the model", function()
	local client, _, env = start()
	client:inspect(1, { far = true })
	equal(env.InspectFaction:IsShown(), true)
	assert(env.InspectFaction.texture:find("Factions\\Horde-", 1, true), env.InspectFaction.texture)
	client:inspect(1)
	equal(env.InspectFaction:IsShown(), false)
	noErrors(client)
end)
