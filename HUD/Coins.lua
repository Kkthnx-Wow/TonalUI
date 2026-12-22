--[[-----------------------------------------------------------------------------
	Gold, silver and copper as flat coins in place of the game's pictures, in our own texts and
	in the game's fields for money. The colors are those of the metals, not roles.
-----------------------------------------------------------------------------]]

local _, T = ...

local floor, type, pairs, hooksecurefunc = math.floor, type, pairs, hooksecurefunc
local GetMoneyString, BreakUpLargeNumbers, GetCVarBool = GetMoneyString, BreakUpLargeNumbers, GetCVarBool

local FILE = "Interface\\AddOns\\TonalUI\\Media\\Shapes\\Coin-%s.tga"
local GOLD, SILVER, COPPER = FILE:format("Gold"), FILE:format("Silver"), FILE:format("Copper")

local Coins = {}
T.Coins = Coins

-- As high as the text, a little away from the number.
local function with(amount, file)
	return amount .. "|T" .. file .. ":0:0:2:0|t"
end

-- An amount of copper as text. Players who asked the game for letters keep them.
function Coins.Text(copper)
	if GetCVarBool("colorblindMode") then
		return GetMoneyString(copper, true)
	end
	local gold, silver, rest = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
	local text
	if gold > 0 then
		text = with(BreakUpLargeNumbers(gold), GOLD)
	end
	if silver > 0 then
		text = (text and text .. " " or "") .. with(silver, SILVER)
	end
	if rest > 0 or not text then
		text = (text and text .. " " or "") .. with(rest, COPPER)
	end
	return text
end

-- A texture of the game that shows a coin.
function Coins.Set(texture, which)
	texture:SetTexture(which == "gold" and GOLD or which == "silver" and SILVER or COPPER)
	texture:SetTexCoord(0, 1, 0, 1)
end

local KEYS = { gold = "GoldButton", silver = "SilverButton", copper = "CopperButton" }

-- The game sets its picture again whenever the size of the text changes, and takes it away for
-- players who see letters.
local function dress(money)
	if type(money) == "string" then
		money = _G[money]
	end
	if not money or money:IsForbidden() then
		return
	end
	for which, key in pairs(KEYS) do
		local texture = money[key] and money[key]:GetNormalTexture()
		if texture then
			Coins.Set(texture, which)
		end
	end
end

T.HUD.Part(function()
	hooksecurefunc("MoneyFrame_Update", dress)
end)
