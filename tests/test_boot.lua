local Fake = require("fake")

local function inside(w, frame)
	while w and w ~= frame do w = w:GetParent() end
	return w == frame
end

test("the test page opens, and everything on it can be pressed", function()
	for _, height in ipairs({ 1080, 2160 }) do
		local client = Fake.new({ height = height })
		local T = client:loadAll()
		client:event("PLAYER_LOGIN")
		client.env.SlashCmdList.TONALUI("test")
		equal(client.env.TonalUIDrawTest:IsShown(), true)
		local pressed = 0
		for i = 1, #client.widgets do
			local w = client.widgets[i]
			if w.kind == "Button" and w:IsVisible() and inside(w, client.env.TonalUIDrawTest) then
				for _, script in ipairs({ "OnMouseDown", "OnMouseUp", "OnClick" }) do
					if w.scripts[script] then w.scripts[script](w, "LeftButton") end
				end
				client:update(0.02)
				pressed = pressed + 1
			end
		end
		equal(pressed, 9)
		for _ = 1, 200 do client:update(1 / 60) end
		equal(T.Tween.Active(), 0)
		client.env.SlashCmdList.TONALUI("test")
		equal(client.env.TonalUIDrawTest:IsShown(), false)
		equal(client.errors[1], nil)
	end
end)

test("loading adds only the agreed global names", function()
	local client = Fake.new()
	local before = {}
	for name in pairs(client.env) do before[name] = true end
	client:loadAll()
	client:event("PLAYER_LOGIN")
	client.env.SlashCmdList.TONALUI("test")
	local allowed = { TonalUI = true, TonalUIDB = true, SLASH_TONALUI1 = true, SLASH_TONALUI2 = true, TonalUIDrawTest = true, TonalUIHUD = true, TonalUIPlayer = true, TonalUITarget = true,
		TonalUICastbar = true, TonalUIFlight = true, TonalUITargetTarget = true, TonalUIPet = true, TonalUIFocus = true, TonalUIExperience = true, TonalUIStatusBar = true, TonalUIQuick = true, TonalUIQuickToggle = true, TonalUIShade = true, TonalUINotifications = true, TonalUIMinimap = true, TonalUIQuests = true, TonalUITray = true, TonalUIBuffs = true, TonalUIDebuffs = true, TonalUITooltip = true, TonalUIChat = true, TonalUIChatCopy = true, TonalUIMessagesButton = true, TonalUI_NamePlateDriver = true, BINDING_HEADER_TONALUI = true, BINDING_NAME_TONALUI_MESSAGES = true, BINDING_NAME_TONALUI_ITEMS = true, BINDING_NAME_TONALUI_REPLY = true, TonalUI_Reply = true, TonalUI_ToggleItems = true,
		GetMinimapShape = true, ClickCastFrames = true, TonalUI_OnCompartmentClick = true, LibStub = true, LibActionButtonKitFlyout = true }
	for name in pairs(client.env) do
		assert(before[name] or allowed[name] or name:find("^TonalUIo?n?[nN]ight%a*%d+$") or name:find("^TonalUISmall%d+$") or name:find("^TonalUIParty") or name:find("^TonalUIBoss%d$") or name:find("^TonalUIRaid%d") or name:find("^TonalUIBar%d"), "unexpected global: " .. name)
	end
end)
