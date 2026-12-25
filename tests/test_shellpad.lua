-- Status bar, quick settings, buffs, quest tracker and experience with a controller. The game's part of it is in tests/fake_shellpad.lua.
local Fake = require("fake")

local function start(options)
	options = options or {}
	options.gamepad = true
	options.saved = { version = 1, profiles = { Default = options.set or {} } }
	local client = Fake.new(options)
	if options.before then options.before(client.env, client) end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client:settle()
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client.ns, client, client.env
end
local function noErrors(client) equal(#client.errors, 0, tostring(client.errors[1])) end
local function apart(a, b, what)
	local l, b1, r, t = unpack(a)
	local l2, b2, r2, t2 = unpack(b)
	assert(r <= l2 or r2 <= l or t <= b2 or t2 <= b1, what .. " overlap")
end
-- Our ring on one of the game's buffs.
local function ring(button)
	for _, child in ipairs(button.children) do if child.ring then return child.ring end end
end
local SCREENS = {}
for _, height in ipairs({ 1080, 1440, 2160 }) do for _, scale in ipairs({ 1, 1.2, 1.4 }) do SCREENS[#SCREENS + 1] = { height, scale } end end
-- One unit of the game's interface in pixels.
local function unit(height) return math.max(0.64, 768 / height) * height / 768 end

test("with a controller status bar, quick settings, tracker and experience are on", function()
	local T, client, env = start()
	for _, part in ipairs({ "status", "map", "tracker", "experience" }) do equal(T.Shell.IsOn(part), true, part) end
	equal(env.TonalUIStatusBar:IsVisible(), true)
	equal(env.TonalUIExperience:IsVisible(), true)
	equal(T.Shell.Top(), T.dp(T.Shell.High))
	-- The game's own buffs stay in charge.
	equal(T.Shell.IsOn("buffs"), false)
	equal(env.TonalUIBuffs, nil)
	equal(env.BuffFrame:IsVisible(), true)
	noErrors(client)
end)

test("each part that is off stays the game's", function()
	local T, client, env = start({ set = { ["status.on"] = false, ["tracker.on"] = false, ["xp.on"] = false, ["buffs.on"] = false } })
	equal(env.TonalUIStatusBar, nil)
	equal(env.TonalUIExperience, nil)
	equal(T.Shell.Top(), 0)
	equal(env.ObjectiveTrackerFrame.Header.Background.texture, "stone")
	equal(env.StatusTrackingBarManager:GetParent(), env.UIParent)
	equal(env.MicroMenuContainer:GetParent(), env.UIParent)
	client.carried.harmful = { { icon = "Icon1", kind = "Magic" } }
	client:auras()
	local b = env.DebuffFrame.auraFrames[1]
	equal(b.DebuffBorder.alpha, 1)
	equal(b.Icon.mask, nil)
	noErrors(client)
end)

test("quick settings opens the game's windows and leaves out what a controller has no use for", function()
	local T, client, env = start()
	client:click(env.TonalUIQuickToggle)
	client:settle()
	equal(env.TonalUIQuick:IsVisible(), true)
	client:button(T.L["Move frames"])
	equal(pcall(client.button, client, T.L["Bind keys"]), false)
	-- The game hid its menu, and its buttons still work.
	equal(env.CharacterMicroButton:IsVisible(), false)
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and w:IsVisible() and w:GetAttribute("clickbutton1") == env.CharacterMicroButton and w.parent == env.TonalUIQuick then client:click(w) break end
	end
	equal(client.pressed[#client.pressed], "CharacterMicroButton")
	noErrors(client)
end)

test("the last button of quick settings stands inside the panel, in every language", function()
	for _, locale in ipairs({ "enUS", "deDE", "ruRU" }) do
		local T, client, env = start({ locale = locale, set = { ["size.scale"] = 1.4 } })
		client:click(env.TonalUIQuickToggle)
		client:settle()
		local l, b, r = client:button(T.L["Move frames"]):rect()
		local pl, pb, pr = env.TonalUIQuick:rect()
		near(l - pl, T.dp(16), 1, locale)
		near(pr - r, T.dp(16), 1, locale)
		near(b - pb, T.dp(20), 2, locale)
		noErrors(client)
	end
end)

test("the box with hints and the frame rate share the corner below the status bar", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] }, pad = { legend = true, scale = unit(screen[1]) } })
		local box, scale = env.GamepadPersistentInputLegend, unit(screen[1])
		local _, _, _, _, y = box:GetPoint(1)
		equal(-y * scale >= T.Shell.Top(), true, "below the bar")
		local widest = 0
		for _, list in pairs(box.groups) do widest = math.max(widest, list[1]:GetWidth()) end
		for _, frame in ipairs({ env.FramerateFrame, env.HelpOpenWebTicketButton }) do
			local _, rel, _, x = frame:GetPoint(1)
			equal(rel, env.TonalUIStatusBar)
			equal(x >= 5 + widest, true, "beside the hints")
		end
		noErrors(client)
	end
end)

test("the game's buffs get our icon, ring and text, and keep their places", function()
	local T, client, env = start()
	client.carried = { helpful = { { icon = "Icon1", left = 720 }, { icon = "Icon2", count = 3 }, { icon = "Icon3", enchant = true, left = 1500 } }, harmful = { { icon = "Icon4", kind = "Magic", left = 9 }, { icon = "Icon5" } } }
	client:auras()
	local buffs, debuffs = env.BuffFrame.auraFrames, env.DebuffFrame.auraFrames
	for _, b in ipairs({ buffs[1], buffs[2], buffs[3], debuffs[1], debuffs[2], buffs[32], debuffs[16], env.DeadlyDebuffFrame.Debuff, env.BuffFrame.ConsolidatedBuffs, env.BuffFrame.ConsolidatedBuffs.Tooltip.Auras.auraFrames[1] }) do
		assert(b.Icon.mask, "no shape")
		equal(table.concat({ b.Icon.mask:rect() }, " "), table.concat({ b.Icon:rect() }, " "), "the shape lies on the icon")
		assert(b.Duration.font:find("TonalUI") and b.Count.font:find("TonalUI"), "not our font")
		equal(b.TempEnchantBorder.alpha, 0)
	end
	equal(buffs[1].Icon.texture, "Icon1")
	near(buffs[1].Icon:GetTexCoord(), 0.08, 1e-6)
	-- That picture holds several, and the game chose its part.
	near(env.BuffFrame.ConsolidatedBuffs.Icon:GetTexCoord(), 0.109375, 1e-6)
	equal(ring(buffs[1]):IsShown(), false)
	equal(ring(buffs[3]):IsShown(), true)
	equal(ring(debuffs[1]):IsShown(), true)
	equal(table.concat(ring(debuffs[1]).painted, " "), "0.2 0.6 1")
	equal(table.concat(ring(debuffs[2]).painted, " "), "0.8 0 0")
	equal(debuffs[1].DebuffBorder.alpha, 0)
	-- A slot is used again for something else.
	client.carried = { helpful = {}, harmful = { { icon = "Icon5", kind = "Poison" } } }
	client:auras()
	equal(table.concat(ring(debuffs[1]).painted, " "), "0 0.6 0")
	client:aurasClean()
	noErrors(client)
end)

test("a debuff whose kind is hidden keeps the game's border, also in a fight", function()
	local _, client, env = start()
	client.combat = true
	client.carried.harmful = { { icon = "Icon4", kind = Fake.hide("Curse") }, { icon = "Icon5", kind = "Magic" } }
	client:auras()
	local first, second = env.DebuffFrame.auraFrames[1], env.DebuffFrame.auraFrames[2]
	equal(ring(first):IsShown(), false)
	equal(first.DebuffBorder.alpha, 1)
	equal(first.DebuffBorder.atlas, "ui-debuff-border-curse-noicon")
	equal(ring(second):IsShown(), true)
	-- And gives it back.
	client.carried.harmful = { { icon = "Icon4", kind = "Curse" } }
	client:auras()
	equal(ring(first):IsShown(), true)
	equal(first.DebuffBorder.alpha, 0)
	client:aurasClean()
	noErrors(client)
end)

test("buffs follow the size of Edit Mode, its examples and our size", function()
	local T, client, env = start()
	client.carried.helpful = { { icon = "Icon1", left = 720, count = 2 } }
	client:auras()
	local b = env.BuffFrame.auraFrames[1]
	b.GetEffectiveScale = function(self) return self.scale * T.HUD.Root:GetEffectiveScale() end
	near(b.Count.fontSize, T.dp(11), 0.01)
	client:auraScale(1.5)
	near(b.Count.fontSize * T.Bars.Scaled(b), T.dp(11), 0.01)
	local example = client:auraExample(true)
	equal(example.DebuffBorder.alpha, 0)
	equal(ring(example):IsShown(), true)
	client:auraExample(false)
	T.Settings.Set("size.scale", 1.4)
	client:settle()
	near(b.Count.fontSize * T.Bars.Scaled(b), T.dp(11), 0.01)
	-- Two times beside each other, a gap of 5 between their icons.
	client:auraScale(1)
	b.Duration:SetText("53 m")
	assert(b.Duration:GetStringWidth() * 1.06 < 35, "the times run into each other")
	client:aurasClean()
	noErrors(client)
end)

test("Buffs in the controller menu finds the game's buffs, and nothing of ours on them", function()
	local _, client, env = start()
	client.carried = { helpful = { { icon = "Icon1" } }, harmful = {} }
	client:auras()
	equal(client:auraFocus(), env.BuffFrame)
	equal(#client:navButtons(env.BuffFrame), 0)
	env.BuffFrame.auraFrames[1]:Click("RightButton")
	equal(client.cancelled.texture, "Icon1")
	client.carried = { helpful = {}, harmful = { { icon = "Icon2" } } }
	client:auras()
	equal(client:auraFocus(), env.DebuffFrame)
	equal(#client:navButtons(env.DebuffFrame), 0)
	noErrors(client)
end)

test("the game's buffs stand below the status bar and beside the map", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
		for _, frame in ipairs({ env.BuffFrame, env.DebuffFrame }) do
			local _, _, r, t = frame:rect()
			equal(t <= client.height - T.Shell.Top(), true)
			equal(r <= client.width - T.Shell.MapReach() + 15 * unit(screen[1]), true)
		end
		noErrors(client)
	end
end)

test("the icons of buffs and debuffs end in one line beside the map and begin at its upper edge", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
		client.carried = { helpful = { { icon = "Icon1" } }, harmful = { { icon = "Icon2" } } }
		client:auras()
		local buff, debuff = env.BuffFrame.auraFrames[1].Icon, env.DebuffFrame.auraFrames[1].Icon
		local left, _, _, top = env.TonalUIMinimap:rect()
		local function check(what)
			near(select(3, buff:rect()), left - T.dp(8), 1, what)
			near(select(3, debuff:rect()), left - T.dp(8), 1, what)
			near(select(4, buff:rect()), top, 1, what)
		end
		check("at first")
		-- Larger icons bring a wider button.
		client:auraScale(1.5); client:settle()
		check("larger icons")
		-- Icons that grow the other way leave its room at the left.
		env.BuffFrame:UpdateSystem({ addIconsToRight = true }); client:settle()
		near(select(3, env.BuffFrame:rect()), left - T.dp(8), 1)
		client:aurasClean()
		noErrors(client)
	end
end)

test("without our map in the corner buffs keep the game's distance to the side", function()
	local _, client, env = start({ set = { ["map.on"] = false } })
	local scale = unit(client.height)
	near(client.width - select(3, env.BuffFrame:rect()), 255 * scale, 1)
	near(client.width - select(3, env.DebuffFrame:rect()), 270 * scale, 1)
	noErrors(client)
end)

test("map, tracker and the box with hints keep the same distance to the edges", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] }, pad = { legend = true, scale = unit(screen[1]) } })
		client:quest({ "The Defias Brotherhood", { "0/1 Unsent Letter" }, item = true }); client:settle()
		local _, _, right, top = env.TonalUIMinimap:rect()
		near(select(3, env.ObjectiveTrackerFrame:rect()) + T.dp(T.Shell.Tracker.PAD), right, 0.6)
		local left, _, _, above = env.GamepadPersistentInputLegend:rect()
		-- The stand-in counts its place in units.
		local scale = unit(screen[1])
		near(left * scale, client.width - right, 0.6)
		-- One of the two rounds a sum.
		near((client.height - above) * scale, client.height - top, 1.01)
		noErrors(client)
	end
end)

test("headings and round buttons of the tracker never get higher than its rows", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] } })
		client:quest({ "The Defias Brotherhood", { "0/1 Unsent Letter" }, item = true }); client:settle()
		local header = env.QuestObjectiveTracker.Header
		for _, child in ipairs(header.children) do
			if child.isFrame and child.fit then
				local high = child:GetHeight()
				assert(high <= 29 * T.Bars.Scaled(header) + 0.01 and high <= 2 * T.dp(13) and high % 2 == 0, "pill " .. high)
			end
		end
		noErrors(client)
	end
end)

test("the quest tracker stands on our card, below the map, and has nothing for the d-pad", function()
	local _, client, env = start()
	client:quest({ "The Defias Brotherhood", { "0/1 Unsent Letter" }, item = true })
	client:settle()
	local tracker = env.ObjectiveTrackerFrame
	equal(tracker.Header.Background.texture, nil)
	equal(tracker.Header.MinimizeButton:IsShown(), false)
	equal(#client:navButtons(tracker), 0)
	local _, _, _, t = tracker:rect()
	local _, bottom = env.TonalUIMinimap:rect()
	equal(t < bottom, true)
	noErrors(client)
end)

test("a quest that comes in a fight is dressed when the fight is over", function()
	local _, client, env = start()
	client.combat = true
	local block = client:quest({ "Deadmines", { "0/1 Head" }, item = true, progress = 40 })
	local button, item, bar = block.poiButton, block.ItemButton, env.QuestObjectiveTracker.usedProgressBars[#client.blocks].Bar
	local had = { client:madeOn(button), client:madeOn(item), client:madeOn(bar) }
	client:layoutTracker()
	client:settle()
	equal(client:madeOn(button), had[1], "on the round button")
	equal(client:madeOn(item), had[2], "on the quest item")
	equal(client:madeOn(bar), had[3], "on the progress")
	equal(item.icon.mask, nil)
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	assert(client:madeOn(button) > had[1] and item.icon.mask and client:madeOn(bar) > had[3], "never dressed")
	noErrors(client)
end)

test("the experience card stands in the middle of the lower edge, clear of the buttons, the chat and the corner", function()
	for _, screen in ipairs(SCREENS) do
		local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] }, pad = { scale = unit(screen[1]) },
			shell = { faction = { name = "Stormwind", factionID = 72, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 16000 } } })
		local l, b, r, t = env.TonalUIExperience:rect()
		near((l + r) / 2, client.width / 2, 1)
		near(b, T.dp(4), 1)
		equal(r - l >= T.dp(240), true, "too narrow")
		for i, area in ipairs(T.Pad.Areas()) do apart({ l, b, r, t }, area, "card and area " .. i) end
		local cl, cb, cw, ch = T.HUD.Rect(env.TonalUIChat.mover)
		apart({ l, b, r, t }, { cl, cb, cl + cw, cb + ch }, "card and chat")
		equal(T.Bars.Floor(), math.floor(t + 0.5))
		-- The game's own bars are gone, also after what makes them come back.
		for _, event in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_LEVEL_CHANGED", "UPDATE_FACTION", "PLAYER_XP_UPDATE", "PLAYER_ENTERING_WORLD" }) do client:event(event, 21) end
		client:settle()
		equal(env.StatusTrackingBarManager:IsVisible(), false)
		noErrors(client)
	end
end)

test("experience follows what there is to show without our action bars", function()
	local T, client, env = start()
	local before = select(2, env.TonalUIExperience:GetSize())
	client.shell.faction = { name = "Stormwind", factionID = 72, reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 16000 }
	client:event("UPDATE_FACTION")
	client:settle()
	equal(select(2, env.TonalUIExperience:GetSize()) > before, true)
	client.shell.canLevel, client.shell.faction = false, nil
	client:event("UPDATE_FACTION")
	client:settle()
	equal(env.TonalUIExperience:IsVisible(), false)
	equal(T.Bars.Floor(), 0)
	noErrors(client)
end)

test("experience rises above buttons that the player moved to the lower edge", function()
	local T, client, env = start({ pad = { y = 0 } })
	local l, b, r, t = env.TonalUIExperience:rect()
	for i, area in ipairs(T.Pad.Areas()) do apart({ l, b, r, t }, area, "card and area " .. i) end
	noErrors(client)
end)

test("a login in a fight brings everything when it ends", function()
	local client = Fake.new({ gamepad = true })
	client:loadAll()
	client.combat = true
	client:event("PLAYER_LOGIN")
	client:settle()
	client:event("PLAYER_ENTERING_WORLD")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	equal(client.env.TonalUIStatusBar:IsVisible(), true)
	assert(client.env.BuffFrame.auraFrames[1].Icon.mask)
	noErrors(client)
end)

test("experience gets narrower beside a chat that was moved down to it", function()
	local T, client, env = start()
	local card, chat = env.TonalUIExperience, env.TonalUIChat
	local before = card:GetWidth()
	T.HUD.MoveTo(chat.mover, 400, 0)
	client:settle()
	local l, b, r, t = card:rect()
	equal(card:GetWidth() < before, true)
	apart({ l, b, r, t }, { chat:rect() }, "card and chat")
	T.HUD.ResetPlace(chat.mover)
	client:settle()
	equal(card:GetWidth(), before)
	noErrors(client)
end)

test("nothing is made below the quest tracker or the buffs in a fight once they had the focus", function()
	local T, client, env = start()
	client.carried.helpful[1] = { icon = "Icon1", left = 60 }
	client:auras()
	client:trackerFocus()
	client:auraFocus()
	client.combat = true
	local block = client:quest({ "The Defias Brotherhood", { "Unsent Letter: 0/1" }, item = true, progress = 40 })
	client.carried.harmful[1] = { icon = "Icon2", kind = "Magic", left = 9 }
	client:auras()
	client:settle()
	client.combat, client.restricted = false, true
	client:event("PLAYER_REGEN_ENABLED")
	client:settle()
	noErrors(client)
	client.restricted = false
	for _ = 1, 20 do client:update(0.1) end
	noErrors(client)
end)

test("loot rolls and swing timers stand above experience, the buttons and the castbar", function()
	for _, screen in ipairs(SCREENS) do
		for _, pad in ipairs({ {}, { y = 0 } }) do
			pad.scale = unit(screen[1])
			local T, client, env = start({ height = screen[1], set = { ["size.scale"] = screen[2] }, pad = pad })
			local frame = env.BottomManagedFrameContainer
			local function clear()
				local low = select(2, frame:rect())
				assert(low >= select(4, env.TonalUIExperience:rect()), "on the experience")
				for i, area in ipairs(T.Pad.Areas()) do assert(low >= area[4], "on area " .. i) end
				for _, mover in ipairs(T.HUD.Movers) do
					if mover.id == "castbar" then assert(low >= select(4, mover.frame:rect()), "on the castbar") end
				end
			end
			clear()
			client:managed()
			clear()
			noErrors(client)
		end
	end
end)

test("without our status bar and experience the game places its loot rolls itself", function()
	local _, client, env = start({ set = { ["status.on"] = false, ["xp.on"] = false } })
	client:managed()
	near(select(2, env.BottomManagedFrameContainer:rect()), 62, 1)
	noErrors(client)
end)

test("loot rolls stay low when the player moved the buttons to the top", function()
	local T, client, env = start({ pad = { y = 800 } })
	client:managed()
	local low = select(2, env.BottomManagedFrameContainer:rect())
	assert(low < client.height / 2, "it went up with the buttons")
	assert(low >= select(4, env.TonalUIExperience:rect()), "on the experience")
	-- In a fight the game may move it, and it goes back afterwards.
	client.combat = true
	client:managed()
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED")
	near(select(2, env.BottomManagedFrameContainer:rect()), low, 1)
	noErrors(client)
end)

test("the game's stack stays above everything with each of our parts alone, and after a level", function()
	for what, set in pairs({ ["status bar alone"] = { ["xp.on"] = false }, ["experience alone"] = { ["status.on"] = false }, ["the game's buttons"] = { ["pad.on"] = false } }) do
		local T, client, env = start({ set = set })
		local frame = env.BottomManagedFrameContainer
		local function clear()
			local low = select(2, frame:rect())
			assert(low >= T.Bars.Floor(), "on the experience: " .. what)
			for i, area in ipairs(T.Pad.Areas()) do assert(low >= area[4], "on area " .. i .. ": " .. what) end
		end
		clear()
		client:managed(); clear()
		client:event("PLAYER_LEVEL_UP", 21); client:event("PLAYER_LEVEL_CHANGED", 20, 21); client:managed(); client:settle()
		clear()
		noErrors(client)
	end
end)

test("the game's stack waits for the end of a fight, also when that began before the login", function()
	local client = Fake.new({ gamepad = true })
	local env = client.env
	local frame = env.BottomManagedFrameContainer
	-- What the player can click in it protects it.
	frame.IsProtected = function() return true end
	client:loadAll()
	client.combat = true
	client:event("PLAYER_LOGIN"); client:settle()
	client:event("PLAYER_ENTERING_WORLD"); client:managed(); client:settle()
	local low = select(2, frame:rect())
	assert(low < 100, "moved in a fight")
	client.combat = false
	client:event("PLAYER_REGEN_ENABLED"); client:settle()
	assert(select(2, frame:rect()) >= select(4, env.TonalUIExperience:rect()), "on the experience")
	noErrors(client)
end)

test("the game's box with hints stands below our bar without our look on the buttons, too", function()
	local T, client, env = start({ set = { ["pad.on"] = false }, pad = { legend = true } })
	assert(select(4, env.GamepadPersistentInputLegend:rect()) <= client.height - T.Shell.Top(), "under the bar")
	noErrors(client)
	_, client, env = start({ set = { ["pad.on"] = false, ["status.on"] = false }, pad = { legend = true } })
	near(select(4, env.GamepadPersistentInputLegend:rect()), client.height - 5, 1)
	noErrors(client)
end)

test("the times of the buffs have our font again after Edit Mode, and those put together the new size", function()
	local _, client, env = start()
	local b, together = env.BuffFrame.auraFrames[1], env.BuffFrame.ConsolidatedBuffs
	b.Duration:SetFont("the game's", 20, "")
	client:edit(true); client:edit(false); client:settle()
	assert(b.Duration.font:find("TonalUI"), "the game's font")
	-- They only get their size when they show, which can be later than that of the others.
	local before = together.Duration.fontSize
	together.GetEffectiveScale = function() return 2 * env.UIParent:GetEffectiveScale() end
	env.BuffFrame:UpdateGridLayout()
	assert(together.Duration.fontSize ~= before, "the old size")
	noErrors(client)
end)

test("a width that the game hides when Edit Mode closes leaves the buffs as they were", function()
	local _, client, env = start()
	local b = env.BuffFrame.auraFrames[1]
	local size = b.Duration.fontSize
	b.Icon.GetWidth = function() return Fake.hide(30) end
	b.Duration:SetFont("the game's", 20, "")
	client:edit(true); client:edit(false); client:settle()
	equal(b.Duration.fontSize, size)
	noErrors(client)
end)
