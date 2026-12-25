--[[-----------------------------------------------------------------------------
	The look of the game's own buffs and debuffs, for play with a controller. "Buffs" in the
	controller menu steers these, so ours do not take their place. The game makes all of their
	buttons at login, fills them, and moves and sizes them. Here only pictures and texts change.
-----------------------------------------------------------------------------]]

local _, T = ...

local HUD, Bars, Media, Theme, dp = T.HUD, T.Bars, T.Media, T.Theme, T.dp
local ipairs, pairs, max, hooksecurefunc, issecretvalue = ipairs, pairs, math.max, hooksecurefunc, issecretvalue

-- As in HUD/Auras.lua. LINE in dp.
local LINE, CUT = 2, 0.08
-- The icons keep the game's size and stand close, so with a large size of ours the times would run into each
-- other. No text is higher than this part of an icon.
local SHARE = 0.4
-- As wide as the game makes every icon (BuffFrameTemplates.xml:9), until it says so itself.
local WIDTH = 30

-- Button of the game -> our frame on its icon, with the ring.
local skins = {}

local function isDebuff(kind)
	return kind == "Debuff" or kind == "DeadlyDebuff"
end

local function paint(skin, r, g, b)
	skin.ring:SetVertexColor(r, g, b)
	skin.ring:Show()
end

-- Runs before the game knows more about a debuff, and is all that its examples in Edit Mode get.
local function onType(button, kind)
	local skin = skins[button]
	button.DebuffBorder:SetAlpha(0)
	if isDebuff(kind) then
		paint(skin, AuraUtil.GetAuraBorderColor(nil):GetRGB())
	elseif kind == "TempEnchant" then
		-- The game marks what lies on a weapon, too.
		paint(skin, Theme.Color("nightPrimary"))
	else
		skin.ring:Hide()
	end
end

-- The game hides the kind of some debuffs from addons, but not from its own border. So that shows then.
local function onUpdate(button, info)
	if button.isExample or not isDebuff(info.auraType) then
		return
	end
	local skin, kind = skins[button], info.debuffType
	if issecretvalue(kind) then
		skin.ring:Hide()
		button.DebuffBorder:SetAlpha(1)
	else
		paint(skin, AuraUtil.GetAuraBorderColor(kind):GetRGB())
	end
end

-- For what our size or the size in Edit Mode changes.
local function fit(skin)
	local button = skin.button
	local scaled = Bars.Scaled(button)
	-- The game can hide the width while it holds secret auras (seen when Edit Mode closed, 2026-12-25).
	local width = button.Icon:GetWidth()
	if not issecretvalue(width) and width > 0 then
		skin.width = width
	end
	local size = (skin.width or WIDTH) * scaled
	skin.scaled = scaled
	-- As round as the corners that Media.ClipIcon cuts.
	Media.Ring(skin.ring, size / 7, dp(LINE))
	-- 11 is the size of labelSmall.
	local by = max(scaled, scaled * dp(11) / (size * SHARE))
	Media.Text(button.Duration, "labelSmall", "OUTLINE", by)
	Media.Text(button.Count, "labelSmall", "OUTLINE", by)
	Media.Text(button.Symbol, "labelSmall", "OUTLINE", by)
end

-- whole: the icon is a part of a larger picture, which the game chose.
local function dress(button, whole)
	local skin = HUD.Layer(button)
	skin.button = button
	skin:SetAllPoints(button.Icon)
	skin.ring = skin:CreateTexture(nil, "OVERLAY")
	skin.ring:SetAllPoints(skin)
	skins[button] = skin
	if not whole then
		button.Icon:SetTexCoord(CUT, 1 - CUT, CUT, 1 - CUT)
	end
	-- The button is larger than its icon, so the mask has to lie on that.
	local mask = Media.ClipIcon(button.Icon, button)
	if mask then
		mask:SetAllPoints(button.Icon)
	end
	button.TempEnchantBorder:SetAlpha(0)
	skin.fit = fit
	fit(skin)
	onType(button, button.auraType)
	if button.buttonInfo then
		onUpdate(button, button.buttonInfo)
	end
	hooksecurefunc(button, "UpdateAuraType", onType)
	hooksecurefunc(button, "Update", onUpdate)
end

-- more: another skin that this frame lays out.
local function dressAll(frame, more)
	local list = {}
	for _, button in ipairs(frame.auraFrames) do
		-- The others are places in which the game itself draws what it hides.
		if not button.isAuraAnchor then
			T.SafeCall(dress, button)
			list[#list + 1] = skins[button]
		end
	end
	-- Debuffs are laid out with every change, so this only looks whether the size is a new one.
	hooksecurefunc(frame.AuraContainer, "UpdateGridLayout", function()
		if list[1] and list[1].scaled ~= Bars.Scaled(list[1].button) then
			for _, skin in ipairs(list) do
				fit(skin)
			end
		end
		-- It only gets its size once it shows.
		if more and more.scaled ~= Bars.Scaled(more.button) then
			fit(more)
		end
	end)
end

-- The examples in Edit Mode set the game's font for the times (BuffFrame.lua:429). In zhTW the game does so
-- in every frame (1275-1285), and there it stays the game's.
local function fitAll()
	for _, skin in pairs(skins) do
		fit(skin)
	end
end

local function start()
	local buffs, debuffs, deadly = _G.BuffFrame, _G.DebuffFrame, _G.DeadlyDebuffFrame
	local together = buffs.ConsolidatedBuffs
	if together then
		T.SafeCall(dress, together, true)
	end
	T.SafeCall(dressAll, buffs, skins[together])
	T.SafeCall(dressAll, debuffs)
	if together then
		T.SafeCall(dressAll, together.Tooltip.Auras)
	end
	if deadly then
		T.SafeCall(dress, deadly.Debuff)
	end
	EventRegistry:RegisterCallback("EditMode.Exit", fitAll, skins)
	T.Listen("ThemeChanged", function()
		for button, skin in pairs(skins) do
			if button.auraType == "TempEnchant" then
				skin.ring:SetVertexColor(Theme.Color("nightPrimary"))
			end
		end
	end)
end

HUD.Part(function()
	if T.Pad.On() and T.Settings.Get("buffs.on") and _G.BuffFrame then
		T.Pad.WhenMayMake(start)
	end
end)
