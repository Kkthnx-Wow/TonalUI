-- The game's small windows in our look.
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

local function noErrors(client)
	equal(client.errors[1], nil, "errors")
	equal(client:stray()[1], nil, "written into the game's frames")
end

local function role(T, part, name, label)
	local r, g, b = T.Theme.Color(name)
	near(part.painted[1], r, 0.01, label); near(part.painted[2], g, 0.01, label); near(part.painted[3], b, 0.01, label)
end

local function shape(frame, name)
	for _, part in ipairs(frame.children) do if part.role == name then return part end end
end

-- a ends before b begins, and both lie inside the frame.
local function beside(frame, a, b, label)
	local l, _, r = frame:rect()
	local al, _, ar = a:rect()
	local bl, _, br = b:rect()
	assert(al >= l and br <= r + 0.01 and ar <= bl + 0.01, label or "side by side")
	return bl - ar
end

test("splitting a stack keeps its places when the game moves them", function()
	local client, T, env = start()
	local w = client:split(1)
	equal(w.SingleItemSplitBackground.alpha, 0)
	role(T, w.StackSplitText, "onNight")
	near(beside(w, w.OkayButton, w.CancelButton), 8, 0.01)
	local l, _, r = w:rect()
	near(w.OkayButton:GetLeft() - l, r - w.CancelButton:GetRight(), 0.01, "as far from both sides")
	near(w.LeftButton:GetLeft(), w.OkayButton:GetLeft(), 0.01)
	near(w.RightButton:GetRight(), w.CancelButton:GetRight(), 0.01)
	client:split(5)
	local _, bottom = w.StackItemCountText:rect()
	assert(bottom >= w.OkayButton:GetTop(), "the count stands above the buttons")
	near(w.LeftButton:GetLeft(), w.OkayButton:GetLeft(), 0.01)
	near(beside(w, w.OkayButton, w.CancelButton), 8, 0.01)
	noErrors(client)
end)

test("a ready check begins its words beside the portrait", function()
	local client, T, env = start()
	local w = client:readyCheck("Seriane Vale")
	local text = w.Text
	near(text:GetLeft(), w.TitleContainer.TitleText:GetLeft(), 0.01)
	near(w.YesButton:GetLeft(), text:GetLeft(), 0.01)
	near(beside(w, w.YesButton, w.NoButton), 8, 0.01)
	assert(w.PortraitContainer.Portrait:GetRight() < text:GetLeft())
	role(T, text, "onNightVariant")
	-- Neither answer looks like the better one.
	equal(shape(w.YesButton, "nightRaised") ~= nil, true); equal(shape(w.NoButton, "nightRaised") ~= nil, true)
	noErrors(client)
end)

test("the role check stays ours after the game sets its pictures", function()
	local client, T, env = start()
	for _ = 1, 2 do
		client:rolePoll({ Tank = true, DPS = "weak" }, "Tank")
		local tank, healer, damage = env.RolePollPopupRoleButtonTank, env.RolePollPopupRoleButtonHealer, env.RolePollPopupRoleButtonDPS
		assert(tank:GetNormalTexture().texture:find("TANK"), "our picture")
		assert(damage:GetNormalTexture().texture:find("DAMAGER"), "our picture")
		equal(tank:GetNormalTexture().alpha, 1)
		near(healer:GetNormalTexture().alpha, 0.38, 0.001)
		near(damage:GetNormalTexture().alpha, 0.38, 0.001)
		assert(tank.checkButton:GetNormalTexture().texture:find("Ring"), "one of them")
		near(tank:GetLeft() - env.RolePollPopup:GetLeft(), env.RolePollPopup:GetRight() - damage:GetRight(), 0.01, "centered")
	end
	noErrors(client)
end)

test("an invitation shows rings for one role and boxes for several", function()
	local client, T, env = start()
	client:groupInvite("Torvald Marr", { Healer = true })
	local healer, tank = env.LFGInvitePopupRoleButtonHealer, env.LFGInvitePopupRoleButtonTank
	assert(healer.checkButton:GetNormalTexture().texture:find("Menu%-Ring")); assert(healer.checkButton:GetCheckedTexture().texture:find("Menu%-Dot"))
	near(tank:GetDisabledTexture().alpha, 0.38, 0.001)
	client:groupInvite("Torvald Marr", { Tank = true, DPS = true }, true, "Accepting will remove you from all queues.")
	assert(healer.checkButton:GetNormalTexture().texture:find("Menu%-Box")); assert(tank.checkButton:GetCheckedTexture().texture:find("Menu%-Ticked"))
	near(beside(env.LFGInvitePopup, env.LFGInvitePopupAcceptButton, env.LFGInvitePopupDeclineButton), 8, 0.01)
	noErrors(client)
end)

test("the buttons of a petition share the foot of the window", function()
	local client, T, env = start()
	local w = client:petition({ title = "Guild Charter", name = "The Lamplighters", master = "Wren Holt", mine = true })
	equal(w.Paper.alpha, 0, "no parchment")
	near(beside(w, env.PetitionFrameRequestButton, env.PetitionFrameRenameButton), 4, 0.01)
	near(beside(w, env.PetitionFrameRenameButton, env.PetitionFrameCancelButton), 4, 0.01)
	role(T, env.PetitionFrameMemberName9, "onNightVariant")
	role(T, env.PetitionFrameCharterTitle, "onNight")
	noErrors(client)
end)

test("both pages of the guild registrar are readable", function()
	local client, T, env = start()
	local w = client:registrar("Aldwin Laughlin")
	role(T, env.GuildRegistrarButton1:GetFontString(), "onNight")
	role(T, env.GuildRegistrarFrameNpcNameText, "onNight")
	client:registrar("Aldwin Laughlin", true)
	local box = env.GuildRegistrarFrameEditBox
	assert(shape(box, "nightLine"), "a ground of its own")
	assert(box:GetTop() <= env.GuildRegistrarCostLabel:GetBottom())
	beside(w, env.GuildRegistrarFramePurchaseButton, env.GuildRegistrarFrameCancelButton)
	noErrors(client)
end)

test("the tabard keeps its emblem and gets rows that line up", function()
	local client, T, env = start()
	local w = client:tabard(false)
	near(env.TabardFrameEmblemTopLeft.alpha, 0.4, 0.001, "the design stays")
	equal(env.TabardFrameOuterFrameTop.alpha, 0)
	for i = 1, 5 do
		local name = "TabardFrameCustomization" .. i
		beside(w, env[name .. "LeftButton"], env[name .. "Text"]); beside(w, env[name .. "Text"], env[name .. "RightButton"])
	end
	beside(w, env.TabardFrameMoneyFrame, env.TabardFrameAcceptButton)
	near(beside(w, env.TabardFrameAcceptButton, env.TabardFrameCancelButton), 4, 0.01)
	near(shape(env.TabardFrameAcceptButton, "onNight").alpha, 0.12, 0.001, "a faint ground while it cannot be used")
	noErrors(client)
end)

test("the way back from being a ghost is still the game's own click, in combat too", function()
	local client, T, env = start()
	client.combat = true
	local button = client:ghost()
	client:click(button)
	equal(client.released, 1)
	equal(env.GhostFrameLeft.alpha, 0)
	role(T, env.GhostFrameContentsFrameText, "onNight")
	noErrors(client)
end)

test("the death recap waits for its addon and keeps its rows readable", function()
	for _, loaded in ipairs({ false, true }) do
		local client, T, env = start({ recapLoaded = loaded })
		local w = client:recap({ { 1240, "Mortal Strike", "Blackrock Warlord", "Icon1" }, { 380, "Melee", "Blackrock Grunt", "Icon3" } })
		local row = w.ScrollBox.rows[1]
		role(T, row.DamageInfo.AmountLarge, "nightDanger"); role(T, row.SpellInfo.Name, "onNight")
		equal(row.SpellInfo.IconBorder.alpha, 0)
		local count = #client.widgets
		client:recap({ { 5, "Falling", "", "Icon2" }, { 9, "Melee", "Wolf", "Icon3" } })
		equal(#client.widgets, count, "nothing new for rows that are used again")
		noErrors(client)
	end
end)

test("switched off, the small windows stay as they are", function()
	local client, T, env = start({ set = { ["dialogs.on"] = false } })
	client:split(1); client:readyCheck("Seriane Vale"); client:rolePoll({ Tank = true }, "Tank"); client:ghost(); client:tabard(true)
	client:recap({ { 1240, "Mortal Strike", "Blackrock Warlord", "Icon1" } })
	equal(env.StackSplitFrame.SingleItemSplitBackground.alpha, 1)
	equal(env.ReadyCheckFrameYesButton.Left.alpha, 1)
	equal(env.RolePollPopupRoleButtonTank:GetNormalTexture().atlas, "UI-LFG-RoleIcon-Tank")
	equal(env.GhostFrameLeft.alpha, 1)
	equal(env.DeathRecapFrame.Background.alpha, 1)
	noErrors(client)
end)
