local _, T = ...
local M = T.Messages
local E = {}
M.Emoji = E

local find, gsub, match, sub, char = string.find, string.gsub, string.match, string.sub, string.char

-- Noto Color Emoji pictures (Media/Emoji, made by Tools/make-emoji.py; license in
-- Media/Licenses). A chat line cannot carry a picture, so what is sent is the shortcut
-- as text, and the window draws it. A player without the addon reads ":)" as before.
-- Each entry: the code point(s) of the file, the shortcut the picker puts in, and
-- further shortcuts that are read too. Code points also read the emoji itself, as the
-- Battle.net app sends them.
E.LIST = {
	{ "1f60a", ":)" }, { "1f603", ":D" }, { "1f602", ":joy:", ":lol:" }, { "1f923", ":rofl:" },
	{ "1f609", ";)" }, { "1f61b", ":P", ":p" }, { "1f60d", ":heart_eyes:" }, { "1f60e", ":cool:" },
	{ "1f605", ":sweat:" }, { "1f62e", ":O", ":o" }, { "1f914", ":thinking:" }, { "1f634", ":zzz:" },
	{ "1f641", ":(" }, { "1f622", ":'(" }, { "1f62d", ":sob:" }, { "1f620", ">:(" },
	{ "1f973", ":party:" }, { "1f480", ":skull:" }, { "1f440", ":eyes:" }, { "1f4af", ":100:" },
	{ "1f44d", ":thumbsup:", "(y)" }, { "1f44e", ":thumbsdown:" }, { "1f44f", ":clap:" }, { "1f64f", ":pray:" },
	{ "1f4aa", ":muscle:" }, { "1f44b", ":wave:" }, { "2764", "<3", ":heart:" }, { "1f525", ":fire:" },
	{ "2b50", ":star:" }, { "2728", ":sparkles:" }, { "1f389", ":tada:" }, { "2705", ":check:" },
	{ "1f604", ":smile:" }, { "1f601", ":grin:" }, { "1f606", ":laughing:" }, { "1f607", ":innocent:" },
	{ "1f61c", ";P", ":crazy:" }, { "1f618", ":*", ":kiss:" }, { "1f970", ":love:" }, { "1f929", ":starstruck:" },
	{ "1f917", ":hug:" }, { "1f610", ":neutral:" }, { "1f611", ":expressionless:" }, { "1f60f", ":smirk:" },
	{ "1f644", ":rolleyes:" }, { "1f62c", ":grimace:" }, { "1f615", ":/", ":confused:" }, { "1f97a", ":pleading:" },
	{ "1f625", ":sad:" }, { "1f631", ":scream:" }, { "1f633", ":flushed:" }, { "1f62b", ":tired:" },
	{ "1f624", ":huff:" }, { "1f621", ":rage:" }, { "1f608", ">:)", ":devil:" }, { "1f922", ":sick:" },
	{ "1f92f", ":mindblown:" }, { "1f974", ":drunk:" }, { "1f971", ":yawn:" }, { "1f910", ":zip:" },
	{ "1f92b", ":shh:" }, { "1f913", ":nerd:" }, { "1f921", ":clown:" }, { "1f47b", ":ghost:" },
	{ "1f4a9", ":poop:" }, { "1f926", ":facepalm:" }, { "1f937", ":shrug:" }, { "1f44c", ":ok:" },
	{ "1f91d", ":deal:" }, { "1f91e", ":luck:" }, { "1f918", ":rock:" }, { "270c", ":peace:" },
	{ "1f44a", ":punch:" }, { "1f64c", ":hooray:" }, { "1f494", "</3", ":broken:" }, { "1f495", ":hearts:" },
	{ "2694", ":swords:" }, { "1f6e1", ":shield:" }, { "1f3f9", ":bow:" }, { "1f409", ":dragon:" },
	{ "1f43a", ":wolf:" }, { "1f451", ":crown:" }, { "1f3c6", ":trophy:" }, { "1f48e", ":gem:" },
	{ "1f4b0", ":gold:" }, { "1f37a", ":beer:" }, { "1f37b", ":cheers:" }, { "1f356", ":meat:" },
	{ "2615", ":coffee:" }, { "1f355", ":pizza:" }, { "1f381", ":gift:" }, { "1f382", ":cake:" },
	{ "1f3b2", ":dice:" }, { "274c", ":no:" }, { "2753", ":question:" }, { "26a1", ":zap:" },
}

E.PATH = "Interface\\AddOns\\TonalUI\\Media\\Emoji\\"

local function utf8(code)
	if code < 0x800 then
		return char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
	elseif code < 0x10000 then
		return char(0xE0 + math.floor(code / 0x1000), 0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
	end
	return char(0xF0 + math.floor(code / 0x40000), 0x80 + math.floor(code / 0x1000) % 0x40, 0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
end

-- Shortcut or emoji to picture. ":name:" shortcuts are read anywhere, the short ones
-- such as ":)" only as a word of their own, so "http://D" or "a:b" stay text.
local byWord, byName, byChar = {}, {}, {}
for _, entry in ipairs(E.LIST) do
	local picture = "|T" .. E.PATH .. entry[1] .. ".tga:0|t"
	entry.picture = picture
	for i = 2, #entry do
		local name = match(entry[i], "^:([%w_]+):$")
		if name then
			byName[name] = picture
		else
			byWord[entry[i]] = picture
		end
	end
	byChar[utf8(tonumber(entry[1], 16))] = picture
end

-- The emoji itself, four bytes or three, with the sign that asks for color after it.
local function fromChar(bytes)
	return byChar[bytes]
end

-- A stretch of plain text, without any "|", to the same with pictures. Nothing else changes.
function E.Run(run)
	if run == "" then
		return run
	end
	if find(run, "[\226\240]") then
		run = gsub(run, "(\240[\128-\191][\128-\191][\128-\191])\239\184\143", fromChar)
		run = gsub(run, "(\240[\128-\191][\128-\191][\128-\191])", fromChar)
		run = gsub(run, "(\226[\128-\191][\128-\191])\239\184\143", fromChar)
		run = gsub(run, "(\226[\128-\191][\128-\191])", fromChar)
	end
	if find(run, ":", 1, true) then
		run = gsub(run, ":([%w_]+):", byName)
	end
	if find(run, "[:;<(>]") then
		run = gsub(" " .. run .. " ", "(%s)(%S+)(%f[%s])", function(before, word)
			local picture = byWord[word]
			return picture and before .. picture or nil
		end)
		run = sub(run, 2, -2)
	end
	return run
end

-- One line without markup, as Links.Plain gives it, with the pictures: for previews.
function E.Preview(text)
	text = M.Links.Plain(text)
	return E.Maybe(text) and E.Run(text) or text
end

-- Whether Run could change anything in the text: a cheap look before the real work.
function E.Maybe(text)
	return find(text, "[:;<(\226\240]") ~= nil
end
