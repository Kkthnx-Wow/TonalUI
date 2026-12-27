--[[-----------------------------------------------------------------------------
	What TonalUI does by itself when the player turned it on: repairs, selling gray items,
	accepting an invitation, and keeping errors off the screen in combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local L = T.L
local Get = T.Settings.Get
local issecretvalue, print, pairs = issecretvalue, print, pairs

local function say(words)
	print("TonalUI: " .. words)
end

-- ---------------------------------------------------------------------------
-- At a merchant
-- ---------------------------------------------------------------------------

-- Seconds for the money of a sale to arrive.
local PAID = 2

local warned
-- The timer while a repair waits for the money of the sale just made.
local waiting

local function stopWaiting()
	if waiting then
		waiting:Cancel()
		waiting = nil
	end
end

-- sold: gray items were just sold, and the server has yet to pay for them.
local function repair(sold)
	if not (Get("auto.repair") and CanMerchantRepair()) then
		return
	end
	local cost, needed = GetRepairAllCost()
	if not needed or issecretvalue(cost) or cost <= 0 then
		return
	elseif cost > GetMoney() then
		if sold then
			waiting = waiting or C_Timer.NewTimer(PAID, function()
				waiting = nil
				T.SafeCall(repair)
			end)
			return
		end
		-- Once, not at every merchant on the way.
		if not warned then
			warned = true
			say(L["Not enough money to repair everything"])
		end
		return
	end
	stopWaiting()
	RepairAllItems()
	say(L["Repaired for %s"]:format(C_CurrencyInfo.GetCoinTextureString(cost)))
end

-- Whether the player keeps the gray items of a bag, in its menu (ContainerFrame.lua:690-697).
local function keepsJunk(bag)
	if bag == 0 then
		return C_Container.GetBackpackSellJunkDisabled()
	end
	return C_Container.GetBagSlotFlag(bag, Enum.BagSlotFlags.ExcludeJunkSell)
end

-- The game sells every gray item or none, so one with our star keeps them all.
local function favoriteJunk()
	local Store, Rules = T.Inventory.Store, T.Inventory.Rules
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, keepsJunk(bag) and 0 or C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.quality == Enum.ItemQuality.Poor and Rules.Mark({ key = Store.Key(info.hyperlink) }) == "favorite" then
				return true
			end
		end
	end
	return false
end

-- The game's own "sell all junk", which also keeps what its bag filters protect. True when it sold.
local function sellJunk()
	if not Get("auto.junk") or not C_MerchantFrame.IsSellAllJunkEnabled() then
		return
	end
	local count = C_MerchantFrame.GetNumJunkItems()
	if count > 0 and favoriteJunk() then
		say(L["Gray items not sold: one of them is a favorite"])
	elseif count > 0 then
		C_MerchantFrame.SellAllJunkItems()
		say(L["Gray items sold: %d"]:format(count))
		return true
	end
end

-- ---------------------------------------------------------------------------
-- Invitations
-- ---------------------------------------------------------------------------

local lastInviter

local function isKnown(guid)
	-- The game may know an account that is not a friend.
	local account = C_BattleNet.GetAccountInfoByGUID(guid)
	return C_FriendList.IsFriend(guid) or account and account.isFriend or IsGuildMember(guid)
end

-- Through the button of the game's question: when that closes in another way, it declines.
local function accept()
	local popup = StaticPopup_FindVisible("PARTY_INVITE")
	local button = popup and popup:GetButton1()
	if button and button:IsEnabled() then
		button:Click()
	end
end

-- An invitation that asks for a role is the player's to answer. Someone who invites again after
-- the player left or declined has to wait for an answer too.
local function onInvite(_, tank, healer, damage, _, _, guid)
	if not Get("auto.invite") or not guid or issecretvalue(guid) or tank or healer or damage then
		return
	end
	local queue = _G.QueueStatusButton
	if IsInGroup() or queue and queue:IsShown() or guid == lastInviter or not isKnown(guid) then
		return
	end
	lastInviter = guid
	-- The question opens on the same event.
	C_Timer.After(0, accept)
end

-- ---------------------------------------------------------------------------
-- Errors in combat
-- ---------------------------------------------------------------------------

local quiet = false

local function setQuiet(wanted)
	if wanted ~= quiet then
		quiet = wanted
		if wanted then
			UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
		else
			UIErrorsFrame:RegisterEvent("UI_ERROR_MESSAGE")
		end
	end
end

-- ---------------------------------------------------------------------------

local on = {
	MERCHANT_SHOW = function()
		if not IsShiftKeyDown() then
			local sold
			T.SafeCall(function() sold = sellJunk() end)
			T.SafeCall(repair, sold)
		end
	end,
	MERCHANT_CLOSED = stopWaiting,
	PLAYER_MONEY = function()
		if waiting then
			T.SafeCall(repair, true)
		end
	end,
	PARTY_INVITE_REQUEST = onInvite,
	PLAYER_REGEN_DISABLED = function()
		setQuiet(Get("auto.quiet"))
	end,
	PLAYER_REGEN_ENABLED = function()
		setQuiet(false)
	end,
}

T.Listen("Ready", function()
	local frame = CreateFrame("Frame")
	for event in pairs(on) do
		frame:RegisterEvent(event)
	end
	frame:SetScript("OnEvent", function(_, event, ...)
		on[event](...)
	end)
	-- After a reload in a fight the event for its beginning is already over.
	setQuiet(Get("auto.quiet") and InCombatLockdown())
end)

T.Listen("SettingChanged", function(key)
	if key == "auto.quiet" then
		setQuiet(Get(key) and InCombatLockdown())
	end
end)
