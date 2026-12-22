-- Small letters, also for those that string.lower does not know.

local _, T = ...

local find, gsub, lower, char, byte = string.find, string.gsub, string.lower, string.char, string.byte

-- string.lower leaves two-byte capitals alone: Latin-1, Latin Extended-A, Cyrillic and Ukrainian Ghe with upturn are folded here.
function T.Lower(text)
	text = lower(text)
	if not find(text, "[\195\196\197\208\210]") then
		return text
	end
	-- À-Ö and Ø-Þ move up 32; × (215) and ÷ stay.
	text = gsub(text, "\195([\128-\150\152-\158])", function(c)
		return "\195" .. char(byte(c) + 32)
	end)
	-- Latin Extended-A: pairs, capital first, except where the order flips; İ stays.
	text = gsub(text, "([\196\197])([\128-\191])", function(a, b)
		local cp = (byte(a) - 192) * 64 + byte(b) - 128
		local lowered
		if cp == 0x130 or cp == 0x138 or cp == 0x149 or cp == 0x17F then
			return
		elseif cp == 0x178 then
			lowered = 0xFF
		elseif (cp >= 0x139 and cp <= 0x148) or (cp >= 0x179 and cp <= 0x17E) then
			lowered = cp % 2 == 1 and cp + 1 or cp
		elseif cp % 2 == 0 and cp <= 0x177 then
			lowered = cp + 1
		else
			return
		end
		return char(192 + math.floor(lowered / 64), 128 + lowered % 64)
	end)
	text = gsub(text, "\210\144", "\210\145")
	-- Ѐ-Џ become \209\144-\159, А-П become а-п, Р-Я become р-я.
	text = gsub(text, "\208([\128-\175])", function(c)
		local b = byte(c)
		if b < 144 then
			return "\209" .. char(b + 16)
		elseif b < 160 then
			return "\208" .. char(b + 32)
		end
		return "\209" .. char(b - 32)
	end)
	return text
end
