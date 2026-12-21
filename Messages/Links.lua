local _, T = ...
local M = T.Messages
local K = {}
M.Links = K

local find, sub, lower, match, gsub, concat = string.find, string.sub, string.lower, string.match, string.gsub, table.concat

K.COLOR = "ff4db8ff"
local PREFIX = "addon:TonalUI:msg:"

-- What follows |c, |T, |K and |A is skipped up to its closer, so nothing inside is read as text.
local CLOSER = { c = "|r", T = "|t", K = "|k", A = "|a" }

local function isAddress(text)
	local low = lower(text)
	return match(low, "^https?://[%w\128-\255]") ~= nil or match(low, "^www%.[%w\128-\255]") ~= nil
end

local MAX_ADDRESS = 2048
local OURS = "addon:tonalui:msg:"
local DROP = { [46] = true, [44] = true, [33] = true, [63] = true, [59] = true, [58] = true, [39] = true, [34] = true }
local CLOSING = { [41] = "(", [93] = "[", [125] = "{" }

-- An address with the marks that are not part of it taken off the end, or nil.
local function trim(text, from, to)
	local open, close = {}, {}
	for char in string.gmatch(sub(text, from, to), "[%(%)%[%]{}]") do
		local counts = (char == "(" or char == "[" or char == "{") and open or close
		counts[char] = (counts[char] or 0) + 1
	end
	while to >= from do
		local byte = string.byte(text, to)
		local opener = CLOSING[byte]
		if DROP[byte] then
			to = to - 1
		elseif opener and (open[opener] or 0) < (close[string.char(byte)] or 0) then
			close[string.char(byte)] = close[string.char(byte)] - 1
			to = to - 1
		else
			break
		end
	end
	return to
end

local function wrap(address, color)
	return "|c" .. color .. "|H" .. PREFIX .. address .. "|h[" .. address .. "]|h|r"
end

-- A run holds no "|", so an address in it ends at a space or the run's end.
-- Each prefix is searched for once: a position that found nothing is not searched again.
-- Plain text gets its emoji pictures here, so a link or an address never does.
local function plain(text)
	return M.Emoji and M.Emoji.Run(text) or text
end

local function decorateRun(run, out, color)
	local low = lower(run)
	local from, searchAt = 1, 1
	local web, www, tokenEnd = 0, 0, 0
	while true do
		if web and web < searchAt then
			web = find(low, "https?://", searchAt)
		end
		if www and www < searchAt then
			www = find(low, "www%.", searchAt)
		end
		local at = web and www and math.min(web, www) or web or www
		if not at then
			break
		end
		searchAt = at + 1
		if at > tokenEnd then
			tokenEnd = (find(run, "[%c%s]", at) or #run + 1) - 1
		end
		if tokenEnd - at >= MAX_ADDRESS then
			searchAt = tokenEnd + 1
		elseif at == 1 or not find(sub(low, at - 1, at - 1), "[%w\128-\255]") then
			local last = trim(run, at, tokenEnd)
			local address = sub(run, at, last)
			if isAddress(address) then
				out[#out + 1] = plain(sub(run, from, at - 1))
				out[#out + 1] = wrap(address, color)
				from = last + 1
				searchAt = from
			end
		end
	end
	out[#out + 1] = plain(sub(run, from))
end

-- A coloured link, with the look's colour where it gives one. Its data and label are
-- not touched, and a colour around anything but a link stays.
local function recolour(piece, tone)
	local code = match(piece, "^|c(%x%x%x%x%x%x%x%x)|H") or match(piece, "^|c(n[^:|]*):|H")
	local new = code and tone(code)
	if type(new) == "string" and match(new, "^%x%x%x%x%x%x%x%x$") then
		return "|c" .. new .. sub(piece, (find(piece, "|H", 3, true)))
	end
	return piece
end

-- Call once, on the saved text. Our own links are made here and only here, so
-- text that already holds one was typed by someone else. Every bar in it is
-- doubled, none of it is markup, and nothing is cut out because cutting can join
-- the text around it into a new link. A second call would find the links of the
-- first, take them for forged and break them. `color` is eight hex digits, ffrrggbb.
-- `tone` gets the colour the game gave a link, eight hex digits or n and a name such as
-- nIQ4, and answers with eight digits to draw it in, or nil.
function K.Decorate(text, color, tone)
	if type(text) ~= "string" or issecretvalue(text) then
		return text
	end
	local low = lower(text)
	if find(low, OURS, 1, true) then
		text = gsub(text, "|", "||")
		low = lower(text)
	end
	local hasAddress = find(low, "http", 1, true) or find(low, "www.", 1, true)
	if not hasAddress and not (tone and find(text, "|c", 1, true)) and not (M.Emoji and M.Emoji.Maybe(text)) then
		return text
	end
	local out, len, pos = {}, #text, 1
	while pos <= len do
		local bar = find(text, "|", pos, true)
		if bar ~= pos then
			decorateRun(sub(text, pos, (bar or len + 1) - 1), out, color or K.COLOR)
		end
		if not bar then
			break
		end
		local kind, stop = sub(text, bar + 1, bar + 1)
		if kind == "H" then
			local data = find(text, "|h", bar + 2, true)
			local close = data and find(text, "|h", data + 2, true)
			stop = close and close + 1 or len
		elseif CLOSER[kind] then
			local close = find(text, CLOSER[kind], bar + 2, true)
			stop = close and close + 1 or len
		else
			stop = math.min(bar + 1, len)
		end
		local piece = sub(text, bar, stop)
		out[#out + 1] = tone and kind == "c" and sub(piece, -2) == "|r" and recolour(piece, tone) or piece
		pos = stop + 1
	end
	return concat(out)
end

-- The text on one line and without markup: links as their label, no colours or
-- pictures, and every bar left over doubled so that it draws as one.
function K.Plain(text)
	if type(text) ~= "string" or issecretvalue(text) then
		return ""
	end
	text = gsub(text, "%c", " ")
	text = gsub(text, "||", "\1")
	text = gsub(text, "|H[^|]*|h([^|]*)|h", "%1")
	text = gsub(text, "|c%x%x%x%x%x%x%x%x", "")
	text = gsub(text, "|cn[^:|]*:", "")
	text = gsub(text, "|T[^|]*|t", "")
	text = gsub(text, "|A[^|]*|a", "")
	text = gsub(text, "|K[^|]*|k", "")
	text = gsub(gsub(text, "|r", ""), "|n", " ")
	text = gsub(text, "|", "||")
	return (gsub(text, "\1", "||"))
end

-- Only our own web link gives anything back; a stranger can type any link.
function K.URL(link)
	if type(link) ~= "string" or issecretvalue(link) then
		return nil
	end
	local address = match(link, "^" .. PREFIX .. "(.+)$")
	if address and not find(address, "[%c%s|]") and isAddress(address) then
		return address
	end
end
