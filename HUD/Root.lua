--[[-----------------------------------------------------------------------------
	The frame that everything on the player's screen hangs on, apart from windows.
	Unit frames are protected, and that can lock the frames around them in combat.
	So this root is separate from T.Size.Root, and it only changes out of combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local ipairs, pairs, InCombatLockdown = ipairs, pairs, InCombatLockdown

local HUD = {}
T.HUD = HUD

local root = CreateFrame("Frame", "TonalUIHUD", UIParent)
root:SetAllPoints(UIParent)
root:SetIgnoreParentScale(true)
root:SetFrameStrata("LOW")
HUD.Root = root
-- In dp: how wide the cards of player and target are, and those of the party. Their castbars and
-- rows of auras end where they do.
HUD.CARD, HUD.PARTY = 264, 200
-- These come many times a second in a fight and change no color: class, side, who tapped a creature and
-- threat have events of their own.
HUD.ONLY_HEALTH = { UNIT_HEALTH = true, UNIT_HEAL_PREDICTION = true, UNIT_ABSORB_AMOUNT_CHANGED = true, UNIT_HEAL_ABSORB_AMOUNT_CHANGED = true }

-- ---------------------------------------------------------------------------
-- Waiting for combat to end
-- ---------------------------------------------------------------------------

local waiting = {}

-- Whether the game lets an addon move, size or show a frame right now.
function HUD.MayMove(frame)
	return not InCombatLockdown() or not frame:IsProtected()
end

-- The first of these addons that runs, or nil.
function HUD.Running(names)
	for _, name in ipairs(names) do
		if C_AddOns.IsAddOnLoaded(name) then
			return name
		end
	end
end

-- Runs fn now, or once when combat ends. The same function waits only once.
function HUD.WhenSafe(fn)
	if not InCombatLockdown() then
		return fn()
	end
	for _, other in ipairs(waiting) do
		if other == fn then
			return
		end
	end
	waiting[#waiting + 1] = fn
	root:RegisterEvent("PLAYER_REGEN_ENABLED")
end

root:SetScript("OnEvent", function(self, event)
	self:UnregisterEvent(event)
	local now = waiting
	waiting = {}
	for _, fn in ipairs(now) do
		T.SafeCall(fn)
	end
end)

-- ---------------------------------------------------------------------------
-- Sizes
-- ---------------------------------------------------------------------------

-- HUD.Bind(object, fn): like T.Size.Bind, for sizes and places of protected frames.
local bind, relayout = T.NewBinder()
HUD.Bind = bind

local function resize()
	root:SetScale(768 / T.Size.Screen())
	relayout()
end

T.Listen("SizeChanged", function()
	HUD.WhenSafe(resize)
end)

-- ---------------------------------------------------------------------------
-- Starting
-- ---------------------------------------------------------------------------

local parts, started = {}, false
local build

-- What the options that need a reload were when the HUD was built.
local built = {}

-- only: ask for this option alone. except: for all but this one.
function HUD.NeedsReload(only, except)
	for key, value in pairs(built) do
		if key ~= except and (not only or key == only) and T.Settings.Get(key) ~= value then
			return true
		end
	end
	return false
end

-- Adds a function that builds one part of the HUD.
function HUD.Part(fn)
	parts[#parts + 1] = fn
end

function HUD.IsOn()
	return started
end

-- The game's group headers only make their cards while they can be seen, so this waits while
-- the interface is hidden.
function build()
	if not root:IsVisible() then
		root:SetScript("OnShow", function(self)
			self:SetScript("OnShow", nil)
			HUD.WhenSafe(build)
		end)
		return
	end
	for _, def in ipairs(T.Options.List()) do
		if def.reload then
			built[def.key] = T.Settings.Get(def.key)
		end
	end
	resize()
	for _, fn in ipairs(parts) do
		T.SafeCall(fn)
	end
end

function HUD.Start()
	if not started then
		started = true
		HUD.WhenSafe(build)
	end
end

-- ---------------------------------------------------------------------------
-- The background all cards share
-- ---------------------------------------------------------------------------

local backs = {}

-- Gives a texture the opacity that the player chose for cards.
function HUD.Veil(shape)
	shape:SetAlpha(T.Settings.Get("hud.opacity"))
	backs[#backs + 1] = shape
end

-- level: how high it lies, 2 unless given, see T.Controls.Elevate. role: the color, if not that of cards.
function HUD.Backdrop(frame, radius, level, role)
	HUD.Veil(T.Controls.Shape(frame, role or "surfaceContainer", radius))
	return T.Controls.Elevate(frame, level or 2, radius)
end

-- ---------------------------------------------------------------------------
-- On the game's own frames
-- ---------------------------------------------------------------------------

local function fitLayer(self)
	self:SetScale(768 / T.Size.Screen())
	if self.fit then
		self:fit()
	end
end

-- A frame of ours on one of the game's, measured in pixels. Its fit(), set once its parts are
-- made, runs when the size of the screen changes.
function HUD.Layer(parent)
	local layer = CreateFrame("Frame", nil, parent)
	layer:SetIgnoreParentScale(true)
	T.Size.Bind(layer, fitLayer)
	return layer
end

-- Takes the pictures off one of the game's frames. They may come back as shown, but empty.
function HUD.Strip(frame, keep)
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:IsObjectType("Texture") and region ~= keep then
			region:SetTexture(nil)
		end
	end
end

local function updateOpacity()
	for _, shape in ipairs(backs) do
		shape:SetAlpha(T.Settings.Get("hud.opacity"))
	end
end

T.Listen("SettingChanged", function(key)
	if key == "hud.opacity" then
		updateOpacity()
	end
end)
T.Listen("ProfileChanged", updateOpacity)

-- ---------------------------------------------------------------------------
-- Changed options
-- ---------------------------------------------------------------------------

local function redraw()
	relayout()
	T.Fire("HudChanged")
end

T.Listen("SettingChanged", function(key)
	if started and T.Options.Get(key).hud then
		if InCombatLockdown() and T.Window.IsOpen() and not T.Options.Get(key).live then
			T.Controls.Snack(T.L["Applies when combat ends"])
		end
		HUD.WhenSafe(redraw)
	end
end)
T.Listen("ProfileChanged", function()
	if started then
		HUD.WhenSafe(redraw)
	end
end)
