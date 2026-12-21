-- The throwaway probe for the inventory plan (Dev/Probe.lua).
local Fake = require("fake")

local SIZES = { [0] = 16, 8, 10, 12, 14, 0, 28, 16 }

-- What the probe needs of the game that the stand-in client does not have yet.
local function prepare(client)
	local env = client.env
	local make = env.CreateFrame
	env.CreateFrame = function(kind, name, parent, template)
		local w = make(kind == "ItemButton" and "Button" or kind, name, parent, template)
		function w:SetID(id) self.id = id end
		function w:GetID() return self.id or 0 end
		if kind == "EditBox" then
			function w:SetFontObject(font) self.fontObject = font end
		end
		if kind == "ScrollFrame" then
			function w:GetVerticalScrollRange() return 0 end
		end
		if template == "ContainerFrameItemButtonTemplate" then
			w.icon, w.IconBorder = w:CreateTexture(), w:CreateTexture()
			w.Count = w:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
			w.Cooldown = make("Cooldown", nil, w)
			-- As in ContainerFrame.lua:1838-1847.
			function w:SetBagID(id) self.bagID = id end
			function w:GetBagID() return self.bagID or self:GetParent():GetID() end
			function w:UpdateCooldown() end
		end
		return w
	end
	local C = env.C_Container
	C.GetContainerNumSlots = function(bag) return SIZES[bag] or 0 end
	C.GetContainerItemInfo = function(bag, slot)
		if bag == 0 and slot == 1 then return { iconFileID = 134400, stackCount = 5, quality = 3, isLocked = false } end
	end
	C.GetContainerItemCooldown = function() return 0, 0, 1 end
	env.CooldownFrame_Set = function(cooldown) cooldown.set = true end
	env.ITEM_QUALITY_COLORS[3] = env.ITEM_QUALITY_COLORS[3] or { r = 0, g = 0.44, b = 0.87 }
	env.NUM_CONTAINER_FRAMES = 1
	rawset(env.Enum, "PlayerInteractionType", { Merchant = 5, Banker = 8 })
	rawset(env.Enum, "BankType", { Character = 0, Guild = 1, Account = 2 })
	env.Constants = { InventoryConstants = { NumReagentBagSlots = 1 } }
	env.GetCVar = function() return "1" end
	env.C_NewItems = { RemoveNewItem = function() end }
	env.CursorHasItem = function() return false end
	env.ChatFontSmall = {}
	env.IsAnyBagOpen = function() return env.ContainerFrame1:IsShown() end
	env.ToggleBackpack = function() env.ContainerFrame1:SetShown(not env.ContainerFrame1:IsShown()) end
	for _, fn in ipairs({ "ToggleBag", "ToggleAllBags", "OpenAllBags", "CloseAllBags", "OpenBag", "CloseBag", "OpenBackpack", "CloseBackpack" }) do
		env[fn] = function() end
	end
	return env
end

local function start(set)
	local client = Fake.new({ saved = set and { version = 1, profiles = { Default = set } } })
	local env = prepare(client)
	local T = client:loadAll()
	client:event("PLAYER_LOGIN")
	client:event("PLAYER_ENTERING_WORLD")
	client:settle()
	return client, T, env
end

local function probeButtons(client, env)
	local list = {}
	for _, w in ipairs(client.widgets) do
		if w.template == "ContainerFrameItemButtonTemplate" and w:IsVisible() then
			local p = w
			while p and p ~= env.TonalUIProbe do p = p:GetParent() end
			if p then list[#list + 1] = w end
		end
	end
	return list
end

test("nothing of the probe runs until it is opened", function()
	local client, _, env = start()
	equal(env.TonalUIProbe, nil)
	equal(client.errors[1], nil)
end)

test("the probe shows every slot as the game's item button, and writes no bag into it", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	equal(env.TonalUIProbe:IsShown(), true)
	local list = probeButtons(client, env)
	equal(#list, 16 + 8 + 10 + 12 + 14)
	local first
	for _, b in ipairs(list) do
		equal(b.bagID, nil)
		if b:GetBagID() == 0 and b:GetID() == 1 then first = b end
	end
	equal(first.icon.texture, 134400)
	equal(tostring(first.Count.text), "5")
	equal(first.IconBorder:IsShown(), true)
	equal(first.Cooldown.set, true)
	env.SlashCmdList.TONALUI("probe")
	equal(env.TonalUIProbe:IsShown(), false)
	equal(client.errors[1], nil)
end)

test("the report answers even where the game has no such function", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and w.text == "Report" then w.scripts.OnClick(w, "LeftButton") end
	end
	client:update(0.1)
	equal(client.errors[1], nil)
end)

test("parked bags still count as open, and the probe follows them", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	env.SlashCmdList.TONALUI("probe")
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and tostring(w.text):find("^Bags:") then w.scripts.OnClick(w, "LeftButton") end
	end
	local home = env.ContainerFrame1:GetParent()
	equal(home ~= env.UIParent and not home:IsShown(), true)
	env.ToggleBackpack()
	equal(env.ContainerFrame1:IsShown(), true)
	equal(env.ContainerFrame1:IsVisible(), false)
	equal(env.TonalUIProbe:IsShown(), true)
	env.ToggleBackpack()
	equal(env.TonalUIProbe:IsShown(), false)
	for _, w in ipairs(client.widgets) do
		if w.kind == "Button" and tostring(w.text):find("^Bags:") then w.scripts.OnClick(w, "LeftButton") end
	end
	equal(env.ContainerFrame1:GetParent() ~= home, true)
	equal(client.errors[1], nil)
end)

test("a bank mode left on parks the bank window at login", function()
	local client, _, env = start({ ["dev.probeBank"] = "hidden" })
	equal(env.BankFrame:GetParent():IsShown(), false)
	equal(client.errors[1], nil)
	client, _, env = start({ ["dev.probeBank"] = "tiny" })
	equal(env.BankFrame:GetParent():IsShown(), true)
	equal(client.errors[1], nil)
end)

test("bank bags stand in a second column while the bank is open", function()
	local client, _, env = start()
	env.SlashCmdList.TONALUI("probe")
	local narrow = env.TonalUIProbe:GetWidth()
	client:event("BANKFRAME_OPENED")
	equal(#probeButtons(client, env), 16 + 8 + 10 + 12 + 14 + 28 + 16)
	equal(env.TonalUIProbe:GetWidth() > narrow * 1.9, true)
	client:event("BANKFRAME_CLOSED")
	equal(#probeButtons(client, env), 16 + 8 + 10 + 12 + 14)
	client:update(0.5)
	equal(client.errors[1], nil)
end)
