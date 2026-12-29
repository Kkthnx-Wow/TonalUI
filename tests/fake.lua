-- A small stand-in for the game. Each Fake.new() is a fresh client.
-- Unknown globals and widget methods stay nil, so a typo fails here as it would in the game.
-- Anchors, sizes, text widths, visibility and focus work; tests/render.lua draws the result.
-- Everything is in pixels of the screen, the units of T.Size.Root.
local Fake = {}

-- Enable and Disable do what SetEnabled does now, also after an addon hooked it.
function Fake.switches(w)
	local use = w.SetEnabled
	function w:Enable() use(self, true) end
	function w:Disable() use(self, false) end
end

local widths = require("font_widths")

local function nothing() end

-- A hidden value: widgets can show it, but code that reads it fails as it would in the game.
-- What Lua cannot catch here: == with it, "if value" and using it as a table key.
local hidden = setmetatable({}, { __mode = "k" })
function Fake.hide(value)
	local secret = newproxy(true)
	local mt = getmetatable(secret)
	for _, name in ipairs({ "__lt", "__le", "__add", "__sub", "__mul", "__div", "__mod", "__unm", "__concat", "__len", "__index", "__call", "__tostring" }) do
		mt[name] = function() error("a hidden value was read", 2) end
	end
	hidden[secret] = value
	return secret
end
function Fake.isHidden(value) return type(value) == "userdata" and hidden[value] ~= nil end
local function reveal(value)
	if Fake.isHidden(value) then return hidden[value] end
	return value
end
Fake.reveal = reveal

local corners = setmetatable({}, { __mode = "k" })
local shared = { "SetAlphaGradient", "SetJustifyV", "SetDrawLayer", "SetNonSpaceWrap" }
local frameOnly = { "SetToplevel", "SetClampedToScreen", "SetMovable", "EnableMouse", "EnableMouseWheel", "EnableKeyboard", "RegisterForDrag",
	"StartMoving", "StopMovingOrSizing", "SetID", "SetUserPlaced", "SetIgnoreParentScale", "SetHitRectInsets", "RegisterForClicks", "Raise", "SetRolesets", "SetClampRectInsets", "SetHyperlinksEnabled", "SetMouseClickEnabled", "SetMouseMotionEnabled" }
local textureOnly = { "SetTextureSliceMode", "SetBlendMode", "SetSnapToPixelGrid", "SetTexelSnappingBias", "SetTexCoord" }

local POINTS = {
	TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
	BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}

-- ---------------------------------------------------------------------------
-- Text
-- ---------------------------------------------------------------------------

local function characters(text)
	return text:gmatch("[%z\1-\127\194-\244][\128-\191]*")
end

local function codePoint(c)
	local a, b, d, e = c:byte(1, 4)
	if a < 128 then return a end
	if a < 224 then return (a - 192) * 64 + b - 128 end
	if a < 240 then return (a - 224) * 4096 + (b - 128) * 64 + d - 128 end
	return (a - 240) * 262144 + (b - 128) * 4096 + (d - 128) * 64 + e - 128
end

local function textWidth(w, text)
	-- The signs of our icon fonts claim 90% of their size (narrow in Tools/make-media.py).
	if (w.font or ""):find("Icons") then
		return text == "" and 0 or 0.9 * (w.fontSize or 0)
	end
	local font = (w.font or ""):find("Medium") and widths.Medium or widths.Regular
	local total = 0
	-- The game's codes for links and colors take no room.
	-- That of a role is as wide as three letters.
	if text:find("|T.-Roles") then text = text:gsub("|T[^|]*Roles[^|]*|t", "mm") end
	if text:find("|", 1, true) then text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
	for c in characters(text) do
		-- Characters Roboto lacks, such as Chinese, are as wide as they are high.
		total = total + (font[codePoint(c)] or 1000)
	end
	-- Measured in the game: text runs up to 6% wider than the font says.
	return total / 1000 * (w.fontSize or 0) * 1.06
end

local function wrap(w, width)
	local lines, line = {}, ""
	if not width or w.noWrap then
		return { w.text or "" }
	end
	local function push(piece, space)
		local try = line == "" and piece or line .. space .. piece
		if textWidth(w, try) <= width + 0.01 then
			line = try
		elseif textWidth(w, piece) <= width then
			lines[#lines + 1], line = line, piece
		else
			for c in characters(piece) do
				if textWidth(w, line .. c) > width and line ~= "" then
					lines[#lines + 1], line = line, ""
				end
				line = line .. c
			end
		end
	end
	for word in (w.text or ""):gmatch("%S+") do
		push(word, " ")
	end
	lines[#lines + 1] = line
	return lines
end
Fake.wrap = wrap

-- ---------------------------------------------------------------------------
-- Widgets
-- ---------------------------------------------------------------------------

local function widget(client, kind, name, parent)
	local isFrame = kind ~= "Texture" and kind ~= "MaskTexture" and kind ~= "FontString" and kind ~= "Line"
	local w = { kind = kind, isFrame = isFrame, parent = parent, scripts = {}, points = {}, shown = true, scale = 1, alpha = 1, children = {}, enabled = true }
	if parent and parent.children then
		parent.children[#parent.children + 1] = w
	end
	w.level = isFrame and parent and (parent.level or 0) + 1 or 0
	w.strata = parent and parent.strata or "MEDIUM"
	for _, list in ipairs({ shared, isFrame and frameOnly or textureOnly }) do
		for _, method in ipairs(list) do
			w[method] = nothing
		end
	end

	local function touch()
		client.version = client.version + 1
	end

	function w:SetJustifyH(side) self.justify = side end

	-- Edges of the widget on the screen: left, bottom, right, top.
	function w:rect()
		if self.version == client.version then
			return self.l, self.b, self.r, self.t
		end
		assert(not self.measuring, "anchored to itself")
		self.measuring = true
		local l, b, r, t
		if self.fixed then
			l, b, r, t = 0, 0, client.width, client.height
		else
			-- A picture's scale counts for its size and offsets. That of frames is left out here.
			local by = kind == "Texture" and self.scale or 1
			local xs, ys = {}, {}
			for point, p in pairs(self.points) do
				local rl, rb, rr, rt = p.rel:rect()
				local to, from = POINTS[p.relPoint], POINTS[point]
				xs[from[1]] = rl + (rr - rl) * to[1] + p.x * by
				ys[from[2]] = rb + (rt - rb) * to[2] + p.y * by
			end
			local function span(at, size)
				if at[0] and at[1] then return at[0], at[1] end
				if at[0] and at[0.5] then return at[0], 2 * at[0.5] - at[0] end
				if at[0] then return at[0], at[0] + size end
				if at[1] then return at[1] - size, at[1] end
				if at[0.5] then return at[0.5] - size / 2, at[0.5] + size / 2 end
				return 0, size
			end
			local width, height = (self.width or 0) * by, (self.height or 0) * by
			if kind == "FontString" and width == 0 then width = textWidth(self, self.text or "") end
			l, r = span(xs, width)
			if kind == "FontString" and height == 0 then height = self:lineHeight() * #wrap(self, (self.width or 0) > 0 and self.width or (xs[0] and xs[1]) and r - l or nil) end
			b, t = span(ys, height)
			if self.scrollOwner then
				local ol, _, _, ot = self.scrollOwner:rect()
				l, t = ol - (self.scrollOwner.across or 0), ot + (self.scrollOwner.scroll or 0)
				r, b = l + (self.width or 0), t - (self.height or 0)
			end
		end
		self.measuring = false
		self.l, self.b, self.r, self.t, self.version = l, b, r, t, client.version
		return l, b, r, t
	end

	function w:SetPoint(point, a, b, c, d)
		assert(POINTS[point], "bad point")
		local rel, relPoint, x, y = self.parent, point, 0, 0
		if type(a) == "number" then
			assert(type(b) == "number" and c == nil)
			x, y = a, b
		elseif a ~= nil then
			assert(type(a) == "table" and a.rect, "bad relative frame")
			rel = a
			if type(b) == "number" then x, y = b, c else relPoint, x, y = b or point, c or 0, d or 0 end
		end
		assert(POINTS[relPoint] and x == x and y == y, "bad anchor")
		self.points[point] = { rel = rel, relPoint = relPoint, x = x, y = y }
		touch()
	end
	function w:GetPoint()
		for point, p in pairs(self.points) do return point, p.rel, p.relPoint, p.x, p.y end
	end
	function w:ClearAllPoints() self.points = {}; touch() end
	function w:SetAllPoints(rel)
		rel = rel or self.parent
		self.points = { TOPLEFT = { rel = rel, relPoint = "TOPLEFT", x = 0, y = 0 }, BOTTOMRIGHT = { rel = rel, relPoint = "BOTTOMRIGHT", x = 0, y = 0 } }
		touch()
	end
	local function resized(self, width, height)
		if width ~= self.width or height ~= self.height then
			assert(width >= 0 and height >= 0 and width < 1e5 and height < 1e5, "bad size")
			self.width, self.height = width, height
			touch()
			if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, width, height) end
		end
	end
	function w:SetSize(x, y) resized(self, x, y) end
	function w:SetWidth(x) resized(self, x, self.height or 0) end
	function w:SetHeight(y) resized(self, self.width or 0, y) end
	function w:GetWidth() local l, _, r = self:rect(); return r - l end
	function w:GetHeight() local _, b, _, t = self:rect(); return t - b end
	function w:GetLeft() return (self:rect()) end
	function w:GetRight() return (select(3, self:rect())) end
	function w:GetBottom() return (select(2, self:rect())) end
	function w:GetTop() return (select(4, self:rect())) end
	function w:SetScale(s) assert(s > 0); if s ~= self.scale then self.scale = s; touch() end end
	function w:GetScale() return self.scale end
	function w:SetIgnoreParentAlpha(on) self.ownAlpha = on end
	function w:GetAlpha() return self.alpha or 1 end
	function w:SetAlpha(a) a = reveal(a); assert(type(a) == "number" and a == a); self.alpha = a end
	function w:SetAlphaFromBoolean(value, yes, no) value = reveal(value); assert(type(value) == "boolean"); self:SetAlpha(value and yes or no) end
	function w:GetParent() return self.parent end
	function w:GetSize() return self:GetWidth(), self:GetHeight() end
	function w:IsObjectType(what) return kind == what end
	function w:IsShown() return self.shown end
	function w:IsVisible()
		local at = self
		while at do
			if not at.shown then return false end
			at = at.parent
		end
		return true
	end
	local function announce(self, script)
		if self.scripts[script] then self.scripts[script](self) end
		-- A copy: what a script does may move children to another parent.
		local children = {}
		for i = 1, #self.children do children[i] = self.children[i] end
		for _, child in ipairs(children) do
			if child.isFrame and child.shown and child.parent == self then announce(child, script) end
		end
	end
	function w:Show()
		if not self.shown then
			self.shown = true
			if isFrame and self:IsVisible() then announce(self, "OnShow") end
		end
	end
	function w:Hide()
		if self.shown then
			local visible = self:IsVisible()
			self.shown = false
			if isFrame and visible then announce(self, "OnHide") end
		end
	end
	function w:SetShown(shown) if shown then self:Show() else self:Hide() end end
	function w:SetParent(new)
		for i, child in ipairs(self.parent and self.parent.children or {}) do
			if child == self then table.remove(self.parent.children, i) break end
		end
		self.parent = new
		if new then new.children[#new.children + 1] = self end
		if isFrame and new then
			self:SetFrameLevel(new.level + 1)
			self:SetFrameStrata(new.strata)
			if self.protected then self:protect() end
		end
		touch()
	end

	if isFrame then
		-- As in the game, only buttons know clicks.
		local function known(script)
			if (script == "OnClick" or script == "OnDoubleClick") and kind ~= "Button" and kind ~= "CheckButton" and kind ~= "AuraButton" then
				error("Cannot assign script handler for '" .. script:lower() .. "' (script type not supported by this object)", 3)
			end
		end
		function w:SetScript(script, fn) known(script); self.scripts[script] = fn end
		function w:GetScript(script) return self.scripts[script] end
		function w:HookScript(script, fn)
			known(script)
			local old = self.scripts[script]
			self.scripts[script] = old and function(...) old(...); fn(...) end or fn
		end
		function w:RegisterEvent(event) client.events[event] = client.events[event] or {}; client.events[event][self] = true end
		function w:RegisterUnitEvent(event, a, b)
			assert(event:find("^UNIT_") or event:find("^PARTY_MEMBER_"), "not a unit event: " .. event)
			client.events[event] = client.events[event] or {}
			client.events[event][self] = { a, b }
		end
		function w:IsEventRegistered(event)
			local units = client.events[event] and client.events[event][self]
			if type(units) == "table" then return true, units[1], units[2] end
			return units or false
		end
		function w:UnregisterAllEvents() for _, frames in pairs(client.events) do frames[self] = nil end end
		function w:SetAttribute(key, value)
			self.attributes = self.attributes or {}
			self.attributes[key] = value
			if self.scripts.OnAttributeChanged then self.scripts.OnAttributeChanged(self, key, value) end
		end
		function w:GetAttribute(key) return self.attributes and self.attributes[key] end
		function w:GetChildren()
			local list = {}
			for _, child in ipairs(self.children) do if child.isFrame then list[#list + 1] = child end end
			return unpack(list)
		end
		function w:GetRegions()
			local list = {}
			for _, child in ipairs(self.children) do if not child.isFrame then list[#list + 1] = child end end
			return unpack(list)
		end
		function w:UnregisterEvent(event) if client.events[event] then client.events[event][self] = nil end end
		w.frameName = name
		function w:IsProtected() return self.protected or false, self.explicit or false end
		function w:IsForbidden() return false end
		function w:IsMouseOver()
			local l, b, r, t = self:rect()
			return client.cursorX >= l and client.cursorX <= r and client.cursorY >= b and client.cursorY <= t
		end
		function w:IsEnabled() return self.enabled end
		function w:GetCenter() local l, b, r, t = self:rect(); return (l + r) / 2, (b + t) / 2 end
		function w:GetFrameStrata() return self.strata end
		function w:Click(mouse) if self.enabled and self.scripts.OnClick then self.scripts.OnClick(self, mouse or "LeftButton") end end
		function w:GetName() return self.frameName end
		function w:GetEffectiveScale() return 1 end
		function w:SetFrameStrata(strata)
			self.strata = strata
			for _, child in ipairs(self.children) do if child.isFrame then child:SetFrameStrata(strata) end end
		end
		function w:GetFrameLevel() return self.level end
		function w:SetFrameLevel(level)
			local by = level - self.level
			self.level = level
			for _, child in ipairs(self.children) do if child.isFrame then child:SetFrameLevel(child.level + by) end end
		end
		function w:SetClipsChildren(clips) self.clips = clips end
		local function region(owner, what, layer, sub)
			local made = widget(client, what, nil, owner)
			made.layer, made.sub = layer or "ARTWORK", sub or 0
			return made
		end
		function w:CreateTexture(_, layer, _, sub) return region(self, "Texture", layer, sub) end
		function w:CreateMaskTexture() return region(self, "MaskTexture") end
		-- A line from one point to another. Both hang on the middle of a frame here.
		function w:CreateLine(_, layer, _, sub)
			local line = region(self, "Line", layer, sub)
			function line:SetStartPoint(point, on, x, y) assert(point == "CENTER" and on and x == x and y == y); self.from = { x, y } end
			function line:SetEndPoint(point, on, x, y) assert(point == "CENTER" and on and x == x and y == y); self.to = { x, y }; self.on = on end
			function line:SetThickness(thick) assert(thick > 0); self.thickness = thick end
			return line
		end
		function w:CreateFontString(_, layer, template)
			local made = region(self, "FontString", layer)
			if template then made.font, made.fontSize = "Fonts\\FRIZQT__.TTF", 12 end
			return made
		end
	else
		-- The opacity of a picture is the fourth part of its color. Three values leave it alone (measured 2026-12-24).
		function w:SetVertexColor(r, g, b, a) r, g, b = reveal(r), reveal(g), reveal(b); assert(r and g and b); self.painted = { r, g, b }; if a then self:SetAlpha(a) end end
		function w:GetAtlas() return self.atlas end
		function w:GetEffectiveScale() return self.scale or 1 end
		function w:GetDrawLayer() return self.layer, self.sub end
		function w:GetVertexColor() local p = self.painted or { 1, 1, 1 }; return p[1], p[2], p[3], self.alpha end
		function w:SetGradient(way, from, to) assert(way == "HORIZONTAL"); self.painted, self.gradient = from, to end
		function w:SetTexture(path) self.texture, self.atlas = path, nil; return true end
		function w:SetTextureSliceMargins(a, b, c, d) assert(a and b and c and d); self.slice = a end
		function w:ClearTextureSlice() self.slice = nil end
		function w:GetTexture() return self.texture end
		function w:SetColorTexture(r, g, b, a) self.texture, self.painted = "Color", { r, g, b, clear = a == 0 } end
		function w:SetAtlas(name) self.texture, self.atlas = name, name; self.painted = { 1, 1, 1 } end
		function w:SetRotation(turn) self.turn = turn end
		-- Kept apart: tests look for fields that were written into the game's pictures.
		function w:SetTexCoord(...) corners[self] = { ... } end
		function w:GetTexCoord() return unpack(corners[self] or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
		function w:SetDesaturated(on) self.gray = on end
		function w:SetDesaturation(share) self.gray = share > 0 end
		function w:SetVertexColorFromBoolean(value, yes, no) self.painted = reveal(value) and yes or no end
		function w:AddMaskTexture(mask) assert(mask.kind == "MaskTexture"); self.mask = mask end
		function w:RemoveMaskTexture(mask) assert(mask.kind == "MaskTexture"); if self.mask == mask then self.mask = nil end end
		function w:SetDrawLayer(layer, sub) self.layer, self.sub = layer, sub or 0 end
	end

	if kind == "FontString" or kind == "EditBox" then
		function w:SetShadowColor(r, g, b) assert(r and g and b) end
		local shadowX, shadowY = 0, 0
		function w:SetShadowOffset(x, y) assert(x and y); shadowX, shadowY = x, y end
		function w:GetShadowOffset() return shadowX, shadowY end
		function w:SetFont(path, size, flags)
			assert(type(size) == "number" and size > 0)
			-- The game lifts small sizes to 14. Its own texts have theirs from XML, where it does not.
			if path:find("TonalUI", 1, true) then size = math.max(size, 14) end
			self.font, self.fontSize, self.flags = path, size, flags
			touch()
			return true
		end
		if kind == "EditBox" then
			function w:SetFontObject(font)
				self.font, self.fontSize, self.flags = font:GetFont()
				self.painted = font.painted or { 1, 1, 1 }
				touch()
			end
		end
		if kind == "FontString" then function w:SetFontHeight(size) self.fontSize = size; touch() end end
		-- As for pictures. The color of an edit box is that of its words, not of the box.
		function w:SetTextColor(r, g, b, a) assert(r and g and b); self.painted = { r, g, b }; if a and kind == "FontString" then self:SetAlpha(a) end end
		function w:lineHeight() return (self.fontSize or 0) * 2400 / 2048 end
		function w:GetText() return self.text end
		function w:GetTextColor() return unpack(self.painted or { 1, 1, 1 }) end
		function w:GetFont() return self.font, self.fontSize, self.flags end
	end
	if kind == "FontString" then
		function w:SetText(text) assert(self.font, "Font not set"); self.text = tostring(reveal(text) or ""); touch() end
		function w:SetFormattedText(format, ...)
			local values = { ... }
			for i, value in ipairs(values) do values[i] = reveal(value) end
			self:SetText(format:format(unpack(values)))
		end
		function w:SetWordWrap(on) self.noWrap = not on; touch() end
		function w:SetMaxLines(n) self.most = n end
		function w:GetUnboundedStringWidth() local keep = self.width; self.width = nil; local width = self:GetStringWidth(); self.width = keep; return width end
		function w:GetStringWidth()
			-- A cold start: the font files are still being read.
			if client.coldFonts then return 0 end
			local widest = 0
			for _, line in ipairs(wrap(self, (self.width or 0) > 0 and self.width or nil)) do widest = math.max(widest, textWidth(self, line)) end
			return widest
		end
		function w:GetStringHeight() local l, b, r, t = self:rect(); return t - b end
	end
	if kind == "Button" or kind == "EditBox" or kind == "Slider" or kind == "CheckButton" then
		function w:SetEnabled(on) self.enabled = on end
		-- Three functions of the game: a hook on one does not see the others.
		Fake.switches(w)
	end
	if kind == "Button" then
		function w:SetText(text) self.text = text; if self.label then self.label:SetText(text) end end
		function w:GetText() return self.text end
		function w:SetFontString(words) self.label = words end
		function w:GetFontString() return self.label end
		local function useFont(self)
			local font = self.enabled == false and self.fonts.Disabled or self.fonts.Normal
			if self.label and font then self.label:SetFont(font.font, font.fontSize, ""); self.label:SetTextColor(unpack(font.painted)) end
		end
		for _, state in ipairs({ "Normal", "Highlight", "Disabled" }) do
			w["Set" .. state .. "FontObject"] = function(self, font) self.fonts = self.fonts or {}; self.fonts[state] = font; useFont(self) end
		end
		function w:SetPushedTextOffset(x, y) self.push = { x, y } end
	end
	if kind == "EditBox" then
		w.text = ""
		w.SetAutoFocus, w.HighlightText, w.SetCursorPosition = nothing, nothing, nothing
		w.insets = { 0, 0, 0, 0 }
		function w:SetMultiLine(on) self.multi = on end
		function w:SetTextInsets(...) assert(select("#", ...) == 4); self.insets = { ... } end
		function w:GetTextInsets() return unpack(self.insets) end
		function w:Insert(more) self:SetText(self:GetText() .. more) end
		function w:SetMaxLetters(n) self.letters = n end
		function w:GetMaxLetters() return self.letters end
		function w:SetMaxBytes(n) self.bytes = n end
		function w:SetText(text)
			if text ~= self.text then
				self.text = text
				if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
			end
		end
		function w:HasFocus() return client.focus == self end
		function w:ClearFocus()
			if client.focus == self then
				client.focus = nil
				if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
			end
		end
		function w:SetFocus()
			if client.focus ~= self then
				if client.focus then client.focus:ClearFocus() end
				client.focus = self
				if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
			end
		end
	end
	if kind == "Cooldown" then
		function w:SetSwipeTexture(path, r, g, b, a) assert(path and r and g and b and a); self.swipe, self.swipeColor = path, { r, g, b } end
		function w:SetReverse(on) self.reverse = on end
		function w:SetDrawEdge() end
		function w:SetDrawBling() end
		function w:SetHideCountdownNumbers() end
	end
	if kind == "ScrollFrame" then
		w.clips = true
		function w:SetScrollChild(child) self.scrollChild = child; child.scrollOwner = self; touch() end
		function w:GetScrollChild() return self.scrollChild end
		function w:SetVerticalScroll(offset) self.scroll = offset; touch() end
		function w:SetHorizontalScroll(offset) self.across = offset; touch() end
		function w:GetHorizontalScroll() return self.across or 0 end
	end
	if kind == "StatusBar" then
		function w:SetStatusBarColor(r, g, b) assert(r and g and b); self.fill.painted = { r, g, b } end
		w.value, w.least, w.most = 0, 0, 1
		function w:SetStatusBarTexture(path)
			if not self.fill then
				self.fill = self:CreateTexture()
				self.fill.rect = function()
					local l, b, r, t = self:rect()
					local share = self.most > self.least and (self.value - self.least) / (self.most - self.least) or 0
					return l, b, l + (r - l) * math.max(0, math.min(1, share)), t
				end
			end
			self.fill:SetTexture(path)
		end
		function w:GetOrientation() return "HORIZONTAL" end
		function w:GetStatusBarTexture() return self.fill end
		function w:SetMinMaxValues(a, b)
			self.least, self.most, self.timer = reveal(a), reveal(b), nil
			assert(type(self.least) == "number" and type(self.most) == "number", "bad range")
			touch()
		end
		function w:SetValue(value, how)
			self.value, self.how, self.timer = reveal(value), how, nil
			assert(type(self.value) == "number", "bad value")
			touch()
		end
		function w:SetTimerDuration(duration, how, way)
			assert(duration and how and way)
			self.timer, self.way = duration, way
			self:tick()
		end
		function w:tick()
			local d = self.timer
			self.least, self.most = 0, d.stop - d.start
			self.value = self.way == 1 and d.stop - client.time or client.time - d.start
			touch()
		end
	end
	if isFrame then
		for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight", "SetScale", "Show", "Hide", "SetShown", "SetParent" }) do
			local real = w[method]
			w[method] = function(self, ...)
				assert(not (client.combat and self.protected), "blocked in combat: " .. method)
				return real(self, ...)
			end
		end
		function w:protect()
			local at = self
			while at do
				at.protected = true
				at = at.parent
			end
		end
	end
	if client.special and client.special[kind] then client.special[kind](w) end
	if name then client.env[name] = w end
	client.widgets[#client.widgets + 1] = w
	return w
end

-- ---------------------------------------------------------------------------
-- Client
-- ---------------------------------------------------------------------------

local CLASS_COLORS = { WARRIOR = "C69B6D", PALADIN = "F48CBA", HUNTER = "AAD372", ROGUE = "FFF468", PRIEST = "FFFFFF", SHAMAN = "0070DD", MAGE = "3FC7EB", WARLOCK = "8788EE", DRUID = "FF7C0A" }

function Fake.new(options)
	options = options or {}
	local client = { events = {}, widgets = {}, errors = {}, ns = {}, timers = {}, version = 0, cursorX = 10, cursorY = 10, mouseDown = false,
		time = 1000, combat = false, units = {}, printed = {} }
	client.height = options.height or 1080
	client.width = options.width or math.floor(client.height * 16 / 9)
	local env = {}
	client.env = env
	for _, name in ipairs({ "assert", "error", "ipairs", "math", "next", "pairs", "select", "setmetatable", "getmetatable",
		"string", "table", "tonumber", "tostring", "type", "unpack", "xpcall", "pcall", "print", "rawget", "rawset" }) do
		env[name] = _G[name]
	end
	env._G = env
	env.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	env.geterrorhandler = function() return function(err) client.errors[#client.errors + 1] = err end end
	env.UIParent = widget(client, "Frame")
	env.UIParent.fixed = true
	env.CreateFrame = function(kind, name, parent, template)
		local w = widget(client, kind, name, parent)
		w.template = template
		if template and template:find("Secure") then
			w.explicit = true
			w:protect()
			local set = w.SetAttribute
			function w:SetAttribute(...)
				assert(not client.combat or client.secure, "blocked in combat: SetAttribute")
				return set(self, ...)
			end
		end
		if template and template:find("GroupHeader") then client:header(w) end
		return w
	end
	env.CreateColor = function(r, g, b) assert(r and g and b); return { r, g, b } end
	env.UISpecialFrames = {}
	env.SlashCmdList = {}
	env.GetLocale = function() return options.locale or "enUS" end
	env.GetPhysicalScreenSize = function() return client.width, client.height end
	-- As on Forever: first name, then surname. There is no realm.
	env.UnitName = function() return options.name or "Tester", options.surname or "Realm" end
	env.UnitClass = function() return "", options.class or "MAGE", 8 end
	env.RAID_CLASS_COLORS, env.LOCALIZED_CLASS_NAMES_MALE = {}, {}
	for class, hex in pairs(CLASS_COLORS) do
		env.RAID_CLASS_COLORS[class] = { r = tonumber(hex:sub(1, 2), 16) / 255, g = tonumber(hex:sub(3, 4), 16) / 255, b = tonumber(hex:sub(5, 6), 16) / 255 }
		env.LOCALIZED_CLASS_NAMES_MALE[class] = class
	end
	env.bit = require("bit")
	env.GetCursorPosition = function() return client.cursorX, client.cursorY end
	env.IsShiftKeyDown = function() return client.shift or false end
	env.IsControlKeyDown = env.IsControlKeyDown or function() return client.control or false end
	env.IsMouseButtonDown = function() return client.mouseDown end
	env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
	env.C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "0.1.0" or nil end }
	env.C_Timer = { NewTimer = function(seconds, fn)
		local timer = { left = seconds, fn = fn }
		function timer:Cancel() self.fn = nil end
		client.timers[#client.timers + 1] = timer
		-- The game documents a callback object, not a table, so nothing may be written on it.
		local object = newproxy(true)
		getmetatable(object).__index = { Cancel = function() timer:Cancel() end, IsCancelled = function() return timer.fn == nil end }
		return object
	end }
	env.C_Timer.After = function(seconds, fn) env.C_Timer.NewTimer(seconds, fn) end
	env.Settings = {
		RegisterCanvasLayoutCategory = function(panel, title) return { panel = panel, title = title } end,
		RegisterAddOnCategory = function(category) client.category = category end,
	}
	env.TonalUIDB, env.TonalUIChatDB = options.saved, options.savedChat
	-- Every character has been through the first-run setup, unless a test asks for a new one.
	if not options.firstRun then
		env.TonalUIDB = env.TonalUIDB or {}
		if type(env.TonalUIDB) == "table" and env.TonalUIDB.setup == nil then
			env.TonalUIDB.setup = setmetatable({}, { __index = function() return true end })
		end
	end
	require("fake_units")(Fake, client, env, options)
	require("fake_bars")(Fake, client, env, options)
	require("fake_shell")(Fake, client, env, options)
	require("fake_tips")(Fake, client, env, options)
	require("fake_chat")(Fake, client, env, options)
	require("fake_extras")(Fake, client, env, options)
	require("fake_quests")(client, env)
	require("fake_plates")(Fake, client, env, options)
	require("fake_windows")(Fake, client, env, options)
	require("fake_bags")(Fake, client, env, options)
	require("fake_bank")(Fake, client, env, options)
	require("fake_inspect")(Fake, client, env, options)
	require("fake_friends")(Fake, client, env, options)
	require("fake_guild")(Fake, client, env, options)
	require("fake_spells")(Fake, client, env, options)
	require("fake_professions")(Fake, client, env, options)
	require("fake_worldmap")(Fake, client, env, options)
	require("fake_talk")(Fake, client, env, options)
	require("fake_merchant")(Fake, client, env, options)
	require("fake_mail")(Fake, client, env, options)
	require("fake_finder")(Fake, client, env, options)
	require("fake_messages")(Fake, client, env, options)
	require("fake_menus")(Fake, client, env, options)
	require("fake_meter")(Fake, client, env, options)
	require("fake_loot")(Fake, client, env, options)
	require("fake_notices")(Fake, client, env, options)
	require("fake_trainer")(Fake, client, env, options)
	require("fake_auction")(Fake, client, env, options)
	require("fake_tools")(Fake, client, env, options)
	require("fake_dialogs")(Fake, client, env, options)
	require("fake_ready")(Fake, client, env, options)
	require("fake_forms")(Fake, client, env, options)
	require("fake_vault")(Fake, client, env, options)
	require("fake_legacy")(Fake, client, env, options)
	require("fake_collections")(Fake, client, env, options)
	require("fake_scoreboard")(Fake, client, env, options)
	require("fake_toasts")(Fake, client, env, options)
	require("fake_films")(Fake, client, env, options)
	require("fake_recruit")(Fake, client, env, options)
	require("fake_manager")(Fake, client, env, options)
	require("fake_chatsettings")(Fake, client, env, options)
	require("fake_cooldowns")(Fake, client, env, options)
	require("fake_help")(Fake, client, env, options)
	require("fake_editmode")(Fake, client, env, options)
	require("fake_gamesettings")(Fake, client, env, options)
	require("fake_binding")(Fake, client, env, options)
	require("fake_helpers")(Fake, client, env, options)
	require("fake_travel")(Fake, client, env, options)
	require("fake_remind")(Fake, client, env, options)
	if options.gamepad then require("fake_gamepad")(Fake, client, env, options) end
	if options.gamepad then require("fake_hints")(Fake, client, env, options) end
	if options.gamepad then require("fake_chatpad")(Fake, client, env, options) end
	if options.gamepad then require("fake_shellpad")(Fake, client, env, options) end
	if options.gamepad and options.wheels then require("fake_padwheel")(Fake, client, env, options) end

	function client:load(path)
		local chunk = assert(loadfile((path:gsub("\\", "/"))))
		setfenv(chunk, env)
		chunk("TonalUI", self.ns)
	end
	function client:loadAll()
		for line in io.lines("TonalUI.toc") do
			line = line:gsub("%s+$", "")
			if line ~= "" and line:sub(1, 1) ~= "#" then self:load(line) end
		end
		return self.ns
	end
	function client:event(event, ...)
		local unit, list = (...), {}
		for frame, units in pairs(self.events[event] or {}) do
			if units == true or units[1] == unit or units[2] == unit then list[#list + 1] = frame end
		end
		-- Sent to the cards of that unit, but the unit in it is hidden (SecretPayloads in UnitDocumentation.lua).
		local args = { ... }
		if event == "UNIT_IN_RANGE_UPDATE" or self.hideUnits then args[1] = Fake.hide(unit) end
		for _, frame in ipairs(list) do
			if frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, unpack(args, 1, select("#", ...))) end
		end
		-- For what the game may do with an event after the addons.
		if self.afterEvent then self.afterEvent(event) end
	end
	function client:update(seconds)
		self.time = self.time + seconds
		self:tickCasts()
		for i = 1, #self.widgets do
			local w = self.widgets[i]
			if w.scripts.OnUpdate and w:IsVisible() then w.scripts.OnUpdate(w, seconds) end
		end
		-- One set by a timer runs on the next frame, as in the game. Those that are done go.
		local due = {}
		for _, timer in ipairs(self.timers) do if timer.fn then due[#due + 1] = timer end end
		self.timers = {}
		for i, timer in ipairs(due) do self.timers[i] = timer end
		for _, timer in ipairs(due) do
			timer.left = timer.left - seconds
			if timer.tick and timer.fn and timer.left <= 0 then
				timer.left = timer.every
				timer.tick(timer)
			end
			if timer.fn and timer.left <= 0 then
				local fn = timer.fn
				timer.fn = nil
				fn(timer)
			end
		end
	end
	function client:settle()
		for _ = 1, 240 do self:update(1 / 60) end
	end
	local function run(w, script, ...)
		if w.scripts[script] then w.scripts[script](w, ...) end
	end
	-- A full click with the cursor in the middle of the widget.
	function client:click(w)
		assert(w:IsVisible(), "clicked something that is not visible")
		local l, b, r, t = w:rect()
		self.cursorX, self.cursorY = (l + r) / 2, (b + t) / 2
		if not w.enabled then return end
		run(w, "OnEnter")
		self.mouseDown = true
		run(w, "OnMouseDown", "LeftButton")
		self.mouseDown = false
		run(w, "OnMouseUp", "LeftButton")
		run(w, "OnClick", "LeftButton")
		run(w, "OnLeave")
	end
	-- Finds the visible button with this text on it.
	function client:button(words)
		for _, w in ipairs(self.widgets) do
			if w.kind == "Button" and w:IsVisible() then
				for _, part in ipairs(w.children) do
					if part.kind == "FontString" and part.text == words then return w end
				end
			end
		end
		error("no visible button says " .. words, 2)
	end
	return client
end

return Fake
