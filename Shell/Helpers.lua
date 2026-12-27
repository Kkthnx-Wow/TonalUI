--[[-----------------------------------------------------------------------------
	What TonalUI does by itself when the player turned it on: repairs, selling gray items,
	accepting invitations, summons and resurrections, and keeping errors off the screen in combat.
-----------------------------------------------------------------------------]]

local _, T = ...

local L = T.L
local Get = T.Settings.Get
local issecretvalue, print, pairs, ipairs = issecretvalue, print, pairs, ipairs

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
-- True when the question is gone or answered.
local function press(which)
	local popup = StaticPopup_FindVisible(which)
	local button = popup and popup:GetButton1()
	if button and not button:IsEnabled() then
		return false
	elseif button then
		button:Click()
	end
	return true
end

local function accept()
	press("PARTY_INVITE")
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
-- Summons and resurrections
-- ---------------------------------------------------------------------------

-- Seconds in which the player can still say no to a summons.
local THINK = 5
-- The questions about a resurrection (Blizzard_Game/Mainline/EventImplementation.lua:743). The third one,
-- RESURRECT, warns of the sickness that comes with it, so it stays with the player.
local REVIVE = { "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER" }

-- One timer for each, that tries again every second while its question is open.
local summons, revival

local function stop(timer)
	if timer then
		timer:Cancel()
	end
end

-- The game keeps the button off in combat and where the player may not teleport.
local function trySummon()
	if not Get("auto.summon") or press("CONFIRM_SUMMON") then
		stop(summons)
		summons = nil
	end
end

local function onSummon()
	stop(summons)
	summons = nil
	if not Get("auto.summon") then
		return
	end
	say(L["Accepting the summons in %d seconds"]:format(THINK))
	summons = C_Timer.NewTimer(THINK, function()
		summons = C_Timer.NewTicker(1, function()
			T.SafeCall(trySummon)
		end)
		T.SafeCall(trySummon)
	end)
end

local function isOurs(name)
	local party, raid = UnitInParty(name), UnitInRaid(name)
	return not issecretvalue(party) and not issecretvalue(raid) and (party or raid)
end

-- In a fight the right moment to stand up is the player's to choose.
local function isCalm(name)
	if not isOurs(name) then
		return false
	end
	local fighting = UnitAffectingCombat(name)
	return not issecretvalue(fighting) and not fighting
end

local function tryRevive(name)
	local open
	for _, which in ipairs(REVIVE) do
		open = open or StaticPopup_FindVisible(which) and which
	end
	if not open or not Get("auto.revive") or isCalm(name) and press(open) then
		stop(revival)
		revival = nil
	end
end

local function onRevive(name)
	stop(revival)
	revival = nil
	if Get("auto.revive") and not issecretvalue(name) and isOurs(name) then
		revival = C_Timer.NewTicker(1, function()
			T.SafeCall(tryRevive, name)
		end)
	end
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
	CONFIRM_SUMMON = onSummon,
	CANCEL_SUMMON = function()
		stop(summons)
		summons = nil
	end,
	RESURRECT_REQUEST = onRevive,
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
