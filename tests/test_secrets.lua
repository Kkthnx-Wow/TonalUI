-- Reads our own source for answers of the game that can be secret and are used before anybody asked.
-- The stand-in cannot catch "if value" or "value == other" (see fake.lua), so a green run proves nothing there.
-- The names come from Blizzard's documents: python Tools/secret-names.py, again after every patch.
local Scan, names = require("secret_scan"), require("secret_names")

-- Looked at and right, or known and still open. Key: file and function, with how many places.
local KNOWN = {
	["Controls/TextField.lua HasFocus"] = { 1, "our own field, which nobody gives a secret or forbids to ask" },
	["Controls/ColorPicker.lua HasFocus"] = { 1, "our own field" },
	["Windows/Look.lua GetScript"] = { 2, "no secret answer; only forbidden widgets refuse it, and HookScript refuses those too" },
}

-- What the game says about the player is never secret: these hide "when the unit isn't player-controlled or in
-- the party/raid" (SecretPredicatesDocumentation.lua, SecretWhenUnitIdentityRestricted).
local OWN = { UnitName = true, UnitClass = true, UnitGUID = true, UnitGroupRolesAssigned = true }

-- The kinds "widget" and "anchor" are left out: such an answer is only secret on a widget that was given a
-- secret value, or hangs on an aura row. That makes hundreds of places with frames of ours, and none can be
-- told from the source.
local function counts(hit)
	return (hit.kind == "secret" or hit.kind == "focus") and not (hit.own and OWN[hit.name])
end

local function find(source)
	local list = {}
	for _, hit in ipairs(Scan.Find(source, names)) do
		if counts(hit) then list[#list + 1] = hit end
	end
	return list
end

local function hits(source) return #find(source) end

test("the scan finds the ways an answer is read unasked", function()
	-- The error of 2026-12-24 (Chat/Input.lua), 155 times in one evening.
	local list = find("local function show(over)\n\tlocal focus = box:HasFocus()\n\tlocal seen = focus or over == true\nend")
	equal(#list, 1)
	equal(list[1].name, "HasFocus"); equal(list[1].kept, "focus"); equal(list[1].line, 3)
	for _, source in ipairs({
		"if UnitIsUnit(unit, 'target') then return end",
		"local same = not UnitIsUnit(unit, 'target')",
		"if on and self.box:HasFocus() then return end",
		"local more = UnitPower(unit) + 1",
		"local more = -UnitPower(unit)",
		"local color = COLORS[UnitClassBase(unit)]",
		"local mine = UnitGUID(unit) == guid",
		"if (UnitHealth(unit)) > 3 then return end",
		"local _, class = UnitClass(unit) local color = COLORS[class]",
		"local color = COLORS[select(2, UnitClass(unit))]",
		"local ask = UnitIsUnit if ask(a, b) then return end",
		"local from = select(4, (channel and UnitChannelInfo or UnitCastingInfo)('player')) if not from or issecretvalue(from) then return end",
		"local a, b = 1, UnitIsUnit(x, y) if b then return end",
		"local is = known(id) and UnitIsUnit(id, 'pet') is = is and not issecretvalue(is)",
	}) do
		equal(hits(source), 1, source)
	end
end)

test("the scan leaves alone what is asked first or only handed on", function()
	for _, source in ipairs({
		"local focus = box:HasFocus() focus = not issecretvalue(focus) and focus if focus then return end",
		"local threat = UnitThreatSituation(unit) if issecretvalue(threat) then return end if threat > 2 then return end",
		"label:SetText(UnitName(unit))",
		"line:SetAlphaFromBoolean(UnitIsUnit(unit, 'target'), 1, 0)",
		"return known(UnitIsPVP(unit))",
		"local text = '<' .. UnitName(unit) .. '>'",
		-- Measured in the game, 2026-12-25: no error with a hidden text.
		"local name = UnitName(unit) if name then return end",
		"local name = UnitName(unit) if name == nil then return end",
		-- The id of a cast is marked as never secret.
		"local channel = select(11, UnitChannelInfo(unit)) ~= nil",
		"local function UnitIsUnit(a, b) return a end",
		"-- if UnitIsUnit(a, b) then\n--[[ if UnitIsUnit(a, b) then ]] local text = 'if UnitIsUnit(a, b) then'",
		"local mask = looks[button] cast:HookScript('OnHide', fn) if mask then return end",
		"local own = UnitGUID('player') if own == guid then return end",
		"do local is = UnitIsUnit(a, b) use(is) end if is then return end",
	}) do
		equal(hits(source), 0, source)
	end
end)

test("no answer that can be secret is read in our source before it was asked", function()
	local found, scanned = {}, 0
	for line in io.lines("TonalUI.toc") do
		local file = line:gsub("[\r\n]", ""):gsub("\\", "/")
		if file:find("%.lua$") and not file:find("^#") and not file:find("^Libraries/") then
			local handle = assert(io.open(file, "rb"))
			local source = handle:read("*a")
			handle:close()
			scanned = scanned + 1
			for _, hit in ipairs(find(source)) do
				local key = file .. " " .. hit.name
				found[key] = found[key] or {}
				table.insert(found[key], hit.line)
			end
		end
	end
	assert(scanned > 100, "the list of files was not read")
	local wrong = {}
	for key, lines in pairs(found) do
		if #lines > (KNOWN[key] and KNOWN[key][1] or 0) then wrong[#wrong + 1] = key .. ", line " .. table.concat(lines, ", ") end
	end
	for key, reason in pairs(KNOWN) do
		if not reason.open and #(found[key] or {}) < reason[1] then wrong[#wrong + 1] = key .. " is in the list and no longer there" end
	end
	table.sort(wrong)
	equal(#wrong, 0, table.concat(wrong, "\n") .. "\nask issecretvalue first, or write the reason into KNOWN")
end)

-- Measured 2026-12-25: a hidden text may be compared with nil and stand in a condition, a hidden boolean may
-- not, and for numbers nobody knows. So a value is tested first only where it can be nothing but a text.
-- File, and how many places.
local TEXTS = { ["Shell/Helpers.lua"] = 1, ["Shell/Items.lua"] = 2, ["Shell/Notify.lua"] = 1 }

test("a value is asked for being hidden before it is tested", function()
	local wrong = {}
	for line in io.lines("TonalUI.toc") do
		local file = line:gsub("\\", "/"):match("^([%w/%-]+%.lua)")
		if file and (file:find("^Shell/") or file:find("^Chat/") or file:find("^Tooltip/") or file:find("^HUD/")) then
			local handle, count, number = assert(io.open(file, "rb")), 0, 0
			for source in handle:lines() do
				number = number + 1
				-- "a and not issecretvalue(a)", "not a or issecretvalue(a)", "a == nil or issecretvalue(a)"
				for value in source:gmatch("[%a_]*secret[%a]*%(([%w_%.]+)%)") do
					local name, before = value:gsub("%.", "%%."), source:match("^(.-)secretvalue%(" .. value:gsub("%.", "%%.") .. "%)")
					if before and (before:find("[^%w_%.]" .. name .. " and not is$") or before:find("[^%w_%.]" .. name .. " [~=]= nil %a+ .*is$") or before:find("not " .. name .. " or is$")) then
						count = count + 1
						if count > (TEXTS[file] or 0) then wrong[#wrong + 1] = file .. ":" .. number end
					end
				end
			end
			handle:close()
		end
	end
	equal(table.concat(wrong, ", "), "")
end)
