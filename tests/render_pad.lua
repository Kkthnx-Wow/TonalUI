-- The picture sheet of the controller buttons (Bars/Pad.lua): luajit tests/render.lua out.html pad [key=value ...]
-- view=states shows every state as a row, view=signs the signs of the three kinds of controller, view=bars all clusters as they stand on the screen. Without it all three.
-- style=Letters, Reverse or Shapes, dark=true or false, scale=0.64, 0.71 or 1 (the game's UI scale at 1080p) choose one, otherwise each is drawn.
-- view=overview is one page to decide on: all clusters in their real size and the main states three times as large.
-- highlight=false draws the clusters with the game's option ShowHighlight off.
-- active=top, left, right or both is the cluster in use in view=bars. zoom=2 draws larger. icons=folder with Icon1.png and so on takes real pictures, otherwise they are painted.
-- view=colors is one page about the option for colored signs, off and on. colors=1 switches it on in the other views, seed=#FF7C0A is the color of the theme.
-- view=pointer is one page about the pointer in windows. It needs art=folder with Pointer-Whole-64.png and so on, our files as PNG, and game.png, the picture of the game.
-- view=parts is one page about what stands around the buttons: triggers, LB and RB, the class button, the pages and the hints. It needs art=folder with Flyout-128.png.
-- It has a drawing of its own beside that of render.lua, because these buttons have the size of the game's interface and our parts on them that of the screen.
return function(Fake, out, set)
	local zoom, icons = tonumber(set.zoom) or 1, set.icons
	local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }
	local html = {}
	local function put(...) html[#html + 1] = string.format(...) end

	-- -------------------------------------------------------------------
	-- A client with dressed buttons
	-- -------------------------------------------------------------------

	-- more: options for the stand-in. With them the addon dresses the bars by itself, as in the game.
	local function open(dark, scale, style, prompts, highlight, more)
		local profile = { ["theme.dark"] = dark, ["bars.names"] = true, ["pad.on"] = more ~= nil, ["pad.colors"] = set.colors ~= nil, ["theme.seed"] = set.seed and "custom" or nil, ["theme.color"] = set.seed }
		local options = { icons = style, prompts = prompts, highlight = highlight }
		for key, value in pairs(more or {}) do options[key] = value end
		local client = Fake.new({ gamepad = true, pad = options, saved = { version = 1, profiles = { Default = profile } } })
		local env, pixel, coords = client.env, {}, {}
		local main = env.GamepadMainActionBarFrame
		local T = client:loadAll()
		-- One unit of the game's interface in pixels at 1080p.
		local unit = scale / (768 / 1080)
		local known = {}
		local function per(w)
			if known[w] then return known[w] end
			local value = pixel[w] and 1 or (w == main or w == env.GamepadPersistentInputLegend) and unit or w.parent and per(w.parent) or 1
			known[w] = value
			return value
		end
		T.Bars.Scaled = per
		local layer = T.HUD.Layer
		T.HUD.Layer = function(parent)
			-- It is measured while it is made, so it has to be known before.
			local made = layer(parent)
			pixel[made], known[made] = true, nil
			return made
		end
		client:event("PLAYER_LOGIN")
		client:settle()
		client:event("PLAYER_ENTERING_WORLD")
		if more then return { client = client, T = T, per = per, coords = coords, unit = unit } end
		local list = {}
		for _, name in ipairs({ "topBar", "leftBar", "rightBar", "bottomBar" }) do
			for i, button in ipairs(client:padBar(name).actionButtons) do
				button.icon.SetTexCoord = function(self, l, r) coords[self] = { l, r } end
				T.Pad.Dress(button, i > 4 and "round" or nil, (i - 1) % 4 + 1)
				list[#list + 1] = button
			end
		end
		local view = { client = client, T = T, per = per, coords = coords, list = list, unit = unit }
		function view:fit()
			for _, button in ipairs(self.list) do
				T.Pad.Refresh(button)
				T.Pad.Fit(button, button:GetActionBarParent() == main.PageUnit:GetActiveBar())
			end
		end
		return view
	end

	-- -------------------------------------------------------------------
	-- Drawing
	-- -------------------------------------------------------------------

	local AT = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
	-- Like rect() of the stand-in, but with the scale of every frame.
	local function rect(view, w)
		if w.fixed then return 0, 0, view.client.width, view.client.height end
		local by = w.isFrame and view.per(w) or view.per(w.parent) * (w.kind ~= "FontString" and w.scale or 1)
		local xs, ys = {}, {}
		for point, p in pairs(w.points) do
			local l, b, r, t = rect(view, p.rel)
			local to, from = AT[p.relPoint], AT[point]
			xs[from[1]], ys[from[2]] = l + (r - l) * to[1] + p.x * by, b + (t - b) * to[2] + p.y * by
		end
		local width, height = (w.width or 0) * by, (w.height or 0) * by
		if w.kind == "FontString" then
			if width == 0 then width = w:GetStringWidth() * by end
			height = w:lineHeight() * by
		end
		local function span(at, size)
			if at[0] and at[1] then return at[0], at[1] end
			if at[0] then return at[0], at[0] + size end
			if at[1] then return at[1] - size, at[1] end
			return (at[0.5] or 0) - size / 2, (at[0.5] or 0) + size / 2
		end
		local l, r = span(xs, width)
		local b, t = span(ys, height)
		return l, b, r, t, by
	end

	local function radius(file, width)
		if file:find("Circle") then return width / 2 end
		return file:find("IconShape") and width * 9 / 64 or 0
	end

	-- The masks that cut a picture. The stand-in keeps one or a list of them.
	local function masks(w)
		local list = {}
		for _, m in ipairs(w.masks or { w.mask }) do
			if m.shown and m.texture then list[#list + 1] = m end
		end
		return list
	end

	local SPECIAL = { ["gamepad-ability-icon-jump"] = "jump", ["128-redbutton-exit"] = "exit", ["crosshair_inspect_32"] = "inspect", ["crosshair_unableinspect_32"] = "inspect", ["Interface\\Cursor\\Interact"] = "interact",
		["Interface\\Icons\\Ability_Druid_CatForm"] = "Icon2" }
	local OUTLINE = {}
	for x = -1, 1 do for y = -1, 1 do if x ~= 0 or y ~= 0 then OUTLINE[#OUTLINE + 1] = x .. "px " .. y .. "px 0 #000" end end end
	OUTLINE = "text-shadow:" .. table.concat(OUTLINE, ",") .. ";"

	-- Every visible part of these buttons, with the middle of the picture at x, y.
	-- shows: button -> { pushed, hover }, what only the client itself shows.
	local function draw(view, buttons, x, y, midX, midY, shows)
		local items = {}
		for order, w in ipairs(view.client.widgets) do
			local at, button = w, nil
			while at and not button do button, at = buttons[at] and at, at.parent end
			local state = button and (shows or {})[button] or {}
			local on, alpha = button and (not w.isFrame or w.kind == "Cooldown"), 1
			at = w
			while at and on do
				if at == button.Pushed then on = state.pushed elseif at == button.Highlight then on = state.hover else on = at.shown end
				alpha, at = alpha * at.alpha, at.parent
			end
			-- The two other cooldowns have no numbers (ActionButtonTemplate.xml:120, 130).
			if button and (w.parent == button.chargeCooldown or w.parent == button.lossOfControlCooldown) then on = false end
			if on and alpha > 0.002 and w.kind ~= "MaskTexture" then
				local owner = w.isFrame and w or w.parent
				local layer = w.kind == "Cooldown" and 2 or LAYER[w.layer] or 2
				items[#items + 1] = { w = w, alpha = alpha, order = order, z = owner.level * 1e6 + layer * 1e5 + (w.kind == "FontString" and 5e4 or 0) + ((w.sub or 0) + 8) * 1e3 }
			end
		end
		table.sort(items, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.order < b.order end)
		for _, item in ipairs(items) do
			local w = item.w
			local l, b, r, t, by = rect(view, w)
			local left, top, width, height = x + l - midX, y + midY - t, r - l, t - b
			local box = ("left:%.3fpx;top:%.3fpx;width:%.3fpx;height:%.3fpx;"):format(left, top, width, height)
			if w.kind == "Cooldown" then
				if w.running and w.swipe then
					local part = (view.client.time - w.running.start) / (w.running.stop - w.running.start)
					put("<div style='%sborder-radius:%.2fpx;background:conic-gradient(transparent %.1f%%,rgba(0,0,0,%.2f) 0);opacity:%.2f'></div>", box, radius(w.swipe, width), part * 100, w.swipeAlpha or 1, item.alpha)
				end
			elseif w.kind == "FontString" then
				if (w.text or "") ~= "" and w.font then
					w.text = tostring(w.text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
					-- The game counts in whole seconds.
					local words = w.parent.kind == "Cooldown" and tonumber(w.text) and math.ceil(w.text - 1e-6) or w.text
					local family = w.font:find("Icons%-Filled") and "F" or w.font:find("Icons") and "I" or "R"
					local c = w.painted or { 1, 1, 1 }
					local side = w.justify and w.justify:lower() or w.points.BOTTOMRIGHT and "right" or w.points.LEFT and "left" or "center"
					put("<div style='%sopacity:%.2f;color:rgb(%d,%d,%d);font:%d %.2fpx/%.2fpx %s,sans-serif;text-align:%s;%s'>%s%s%s</div>", box, item.alpha, c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5,
						w.font:find("Medium") and 500 or 400, w.fontSize * by, height, family, side, ((w.flags or ""):find("OUTLINE") and OUTLINE or "") .. (w.noWrap and "overflow:hidden;text-overflow:ellipsis;" or ""),
						w.noWrap and "" or "<span class=c style='justify-content:" .. ({ left = "start", right = "end", center = "center" })[side] .. "'>", words, w.noWrap and "" or "</span>")
				end
			elseif w.texture then
				local file = tostring(w.texture)
				local c, fill = w.painted or { 1, 1, 1 }, nil
				local rgb = ("rgb(%d,%d,%d)"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
				local style = ("%sopacity:%.3f;"):format(box, item.alpha)
				local picture = file:match("^Icon%d+$") or SPECIAL[file]
				if picture then
					-- The game multiplies the picture with its color. Uncut, an icon shows the bevel around it.
					local cut = view.coords[w] or { 0, 1 }
					local large = 100 / (cut[2] - cut[1])
					local n = tonumber(picture:match("%d+")) or 1
					local src = icons and ("url(%s/%s.png)"):format(icons, picture) or ("linear-gradient(135deg,hsl(%d,60%%,62%%),hsl(%d,60%%,30%%))"):format(n * 47 % 360, n * 47 % 360)
					fill = ("<div style='left:%.2f%%;top:%.2f%%;width:%.2f%%;height:%.2f%%;background:%s 0 0/100%% 100%%%s%s'></div>"):format(-cut[1] * large, -cut[1] * large, large, large, src,
						picture:find("Icon") and "," .. rgb .. ";background-blend-mode:multiply" or "", icons and "" or ";box-shadow:inset 0 0 0 2px #cdb98a,inset 0 0 0 3px #000")
					-- Every mask cuts, the smallest wins.
					for _, m in ipairs(masks(w)) do
						local ml, mb, mr, mt = rect(view, m)
						style = style .. ("clip-path:inset(%.2fpx %.2fpx %.2fpx %.2fpx round %.2fpx);"):format(t - mt, r - mr, mb - b, ml - l, radius(m.texture, mr - ml))
					end
					put("<div style='%soverflow:hidden'>%s</div>", style, fill)
				elseif file:find("Ring%d") then
					local drawn, line = file:match("Ring(%d+)%-(%d+)")
					local pixels = (w.slice + 1) * by
					-- Not as a border: the browser cuts those to whole pixels.
					put("<div style='%sbox-shadow:inset 0 0 0 %.3fpx %s;border-radius:%.2fpx'></div>", style, tonumber(line) * pixels / tonumber(drawn), rgb, pixels)
				elseif file == "Interface\\Buttons\\WHITE8X8" then
					put("<div style='%sbackground:%s'></div>", style, rgb)
				elseif file == "portrait" or file:find("RaidTargetingIcons") or file == "gamepad-targeting-shortcuts" then
					-- Pictures of the game that stay. Nobody has them as files, so they are only hinted at.
					put("<div style='%sbackground:%s;border-radius:50%%'></div>", style, file == "portrait" and "radial-gradient(circle at 50% 38%,#e0b48c 0 24%,#5b3a28 25% 45%,#35506b 46%)" or file:find("Raid") and "radial-gradient(circle,#f4e04d 0 30%,transparent 32%)" or "radial-gradient(circle,#d8a03a 0 22%,transparent 24%)")
				elseif file:find("Shadow") then
					local reach = view.T.dp(24 * (w.parent.size or 1))
					put("<div style='%s'><div style='inset:%dpx;background:%s;border-radius:%dpx;box-shadow:0 0 %dpx %s'></div></div>", style, reach, rgb, reach, reach, rgb)
				elseif file:find("Flyout") then
					put("<div style='%sbackground:%s;background-blend-mode:multiply;-webkit-mask:url(%s) 0 0/100%% 100%%'><img src='%s' style='position:absolute;width:100%%;height:100%%;mix-blend-mode:multiply'></div>", style, rgb,
						set.art and "file:///" .. set.art .. "/Flyout-128.png" or "", set.art and "file:///" .. set.art .. "/Flyout-128.png" or "")
				elseif file == "gamepad-targeting-friendly" or file == "gamepad-targeting-hostile" then
					-- The game's own sign, drawn after the player's pictures.
					put("<div style='%s'><svg viewBox='0 0 28 28' width='100%%' height='100%%' fill='none' stroke='%s' stroke-width='1.6'><circle cx='14' cy='14' r='7.5'/><path d='M14 3v6M14 19v6M3 14h6M19 14h6'/></svg></div>", style, file:find("friendly") and "#1fd11f" or "#e8191f")
				elseif file:find("TonalUI.*Round") then
					put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, (w.slice + 1) * by)
				elseif file:find("TonalUI") then
					put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, radius(file, width))
				elseif file ~= "Color" or not c.clear then
					-- Nothing of the game's art may be left. If it is, nobody can miss it.
					put("<div style='%sbackground:#f0f'></div>", style)
					io.stderr:write("GAME ART " .. file .. "\n")
				end
			end
		end
	end

	-- -------------------------------------------------------------------
	-- The page
	-- -------------------------------------------------------------------

	local GROUNDS = { { "Dark ground", "linear-gradient(160deg,#2c332a,#15181c)" }, { "Snow", "linear-gradient(160deg,#f4f7fb,#d3dde8)" } }
	local function text(x, y, size, words, color, more) put("<div style='left:%.1fpx;top:%.1fpx;font:500 %dpx R;color:%s;%s'>%s</div>", x, y, size, color or "#1b1c20", more or "", words) end

	local function icon(n, more)
		local action = { icon = "Icon" .. n, spell = n, range = true }
		for key, value in pairs(more or {}) do action[key] = value end
		return action
	end
	-- What a player sees, in words of a player. action is what lies in the slot, after what is done to the button once it was dressed again.
	local STATES = {
		{ "Empty" },
		{ "With a spell", action = icon(1) },
		{ "Pressed", action = icon(1), pushed = true },
		{ "Mouse on it", action = icon(1), hover = true },
		{ "Being used (chosen)", action = icon(12, { current = true }) },
		{ "Cooldown", action = icon(11, { cooldown = { start = 995, stop = 1012 } }) },
		{ "Cooldown, long time", action = icon(2, { cooldown = { start = 990, stop = 1012 } }), after = function(button) button.cooldown.numbers:SetText("59m") end },
		{ "Charges, one returning", action = icon(8, { count = 2, charging = { start = 994, stop = 1008 } }) },
		{ "Not enough mana", action = icon(3, { usable = false, noMana = true }), tint = "mana" },
		{ "Too far away", action = icon(14, { range = false }), tint = "range" },
		{ "Cannot be used now", action = icon(18, { usable = false }), tint = "unusable" },
		{ "Highlighted spell", action = icon(4), glow = true },
		{ "Waiting for a place", action = icon(2), after = function(button) button.TargetReticleAnimFrame:Show() end, before = function(button) button.TargetReticleAnimFrame:Hide() end },
		{ "Macro name", action = icon(10, { macro = "Heal" }) },
		{ "Name and cooldown", action = icon(10, { macro = "Heal", cooldown = { start = 995, stop = 1012 } }) },
		{ "Name that does not fit", action = icon(10, { macro = "Obliterate them all" }) },
		{ "Number of items", action = icon(6, { count = 20 }) },
		{ "Macro with an item", action = icon(6, { count = 20, macro = "Potion" }) },
		{ "Button sign", action = icon(13), sign = true },
		{ "Button sign, dimmed", action = icon(13, { range = false }), sign = true },
		{ "Sign, cooldown and number", action = icon(7, { count = 20, cooldown = { start = 995, stop = 1012 } }), sign = true },
		{ "Sign, 30 s and number", action = icon(7, { count = 20, cooldown = { start = 995, stop = 1030 } }), sign = true },
		{ "Sign, long time, number", action = icon(7, { count = 20, cooldown = { start = 995, stop = 1012 } }), sign = true, after = function(button) button.cooldown.numbers:SetText("59m") end },
		{ "The same, too far away", action = icon(7, { count = 20, range = false, cooldown = { start = 995, stop = 1012 } }), sign = true, tint = "range", after = function(button) button.cooldown.numbers:SetText("59m") end },
		{ "Sign and long time", action = icon(7, { cooldown = { start = 995, stop = 1012 } }), sign = true, after = function(button) button.cooldown.numbers:SetText("59m") end },
		{ "Used, on a bright icon", action = icon(3, { current = true }) },
		{ "Used and highlighted", action = icon(12, { current = true }), glow = true },
	}
	local KINDS = { { "leftBar", "Left", "d-pad" }, { "leftBar", "Right", "face" }, { "rightBar", "Left", "d-pad" }, { "rightBar", "Right", "face" } }
	local LABEL, CELL = 190, 72

	-- One button in one state, with its middle at x, y. active: whether it is one of the large ones.
	local function one(view, kind, state, active, x, y)
			local client, T = view.client, view.T
			local button = client:padBar(kind[1])[kind[2]]["ActionButton" .. (state.at or 1)]
			-- A small button has a sign only when clusters do not grow, so it is shown by hand.
			button.ButtonIcon:SetShown(state.sign or false)
			client:padAction(button, state.action)
			-- padAction makes the game choose its cluster again.
			button.ButtonIcon:SetShown(state.sign or false)
			T.Pad.Refresh(button)
			T.Pad.Fit(button, active)
			T.Pad.Tint(button, state.tint)
			T.Pad.Glow(button, state.glow or false)
			if state.after then state.after(button) end
			local l, b, r, t = rect(view, button)
			local pressed = state.pushed
			-- The game makes a small button 4 smaller while it is pressed.
			if pressed then client:padPress(button, true); T.Pad.Refresh(button); T.Pad.Fit(button) end
			draw(view, { [button] = true }, x, y, (l + r) / 2, (b + t) / 2, { [button] = { pushed = pressed, hover = state.hover } })
			if pressed then client:padPress(button, false) end
			if state.before then state.before(button) end
			T.Pad.Glow(button, false)
			T.Pad.Tint(button)
	end
	local function row(view, state, x, y, height)
		for i, kind in ipairs(KINDS) do one(view, kind, state, i > 2, x + (i - 0.5) * CELL, y + height / 2) end
	end

	local top = 0
	local function heading(words, more)
		text(16, top + 12, 18, words)
		text(16, top + 36, 12, more, "#5a5d66")
		top = top + 60
	end
	local function columns(x, scale)
		for i, kind in ipairs(KINDS) do text(x + (i - 1) * CELL, top + 16, 11, (i > 2 and "active<br>" or "small<br>") .. kind[3], "#5a5d66", "width:72px;text-align:center;") end
	end
	local widest = 0

	local themes = set.dark and { set.dark ~= "false" } or { true, false }
	local scales = set.scale and { tonumber(set.scale) } or { 0.64, 0.71, 1 }
	local styles = set.style and { set.style } or { "Letters", "Reverse", "Shapes" }
	local STYLE = { Letters = "letters", Generic = "letters", Reverse = "letters swapped", Shapes = "shapes" }
	local function theme(dark) return dark and "Dark theme" or "Light theme" end

	local function sheet(dark, scale, style, states, title)
		-- The right trigger is held, so the right cluster is the large one.
		local view = open(dark, scale, style, true, true)
		view.client:trigger("right")
		view:fit()
		heading(title, ("%s, UI scale %.2f, controller with %s"):format(theme(dark), scale, STYLE[style]))
		local height = math.floor(40 * view.unit + 18)
		for g, ground in ipairs(GROUNDS) do
			local x = LABEL + (g - 1) * (CELL * 4 + 12)
			text(x, top, 12, ground[1], nil, ("width:%dpx;text-align:center;"):format(CELL * 4))
			columns(x)
			put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px'></div>", x, top + 46, CELL * 4, height * #states, ground[2])
		end
		top = top + 46
		for i, state in ipairs(states) do
			text(16, top + (i - 1) * height + height / 2 - 8, 13, state[1])
			for g = 1, 2 do row(view, state, LABEL + (g - 1) * (CELL * 4 + 12), top + (i - 1) * height, height) end
		end
		top, widest = top + #states * height + 20, math.max(widest, LABEL + CELL * 8 + 28)
		for _, err in ipairs(view.client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end
	end

	local WHERE = { "Left", "Top", "Right", "Bottom" }
	local SIGNS = {}
	for i, where in ipairs(WHERE) do SIGNS[i] = { where .. ", empty", at = i } end
	for i, where in ipairs(WHERE) do SIGNS[i + 4] = { where .. ", with sign", at = i, sign = true, action = icon(i + 4) } end

	-- All clusters, filled like those of a player in the middle of a fight.
	local ACTIVE = { top = "none", left = "left", right = "right", both = "both" }
	local function clusters(dark, scale, style, ground, x, y, width, height)
		local view = open(dark, scale, style, set.prompts ~= nil, set.highlight ~= "false")
		local client, T = view.client, view.T
		local n = 0
		for b, name in ipairs({ "topBar", "leftBar", "rightBar", "bottomBar" }) do
			for i, button in ipairs(client:padBar(name).actionButtons) do
				if button:GetID() > 0 then
					n = n + 1
					if not (b == 4 and (i == 3 or i > 5) or b == 3 and i == 4) then
						local action = icon((n * 5 + b) % 18 + 1)
						if n == 6 or n == 15 then action.cooldown = { start = 995, stop = n == 6 and 1008 or 1034 } end
						if n == 8 then action.current = true end
						if n == 12 or n == 19 then action.count = n end
						if n == 10 then action.macro = "Kick" end
						client:padAction(button, action)
					end
				end
			end
		end
		local which = ACTIVE[set.active or "left"]
		client:trigger(which ~= "none" and which or nil)
		view:fit()
		T.Pad.Glow(client:padBar("leftBar").Right.ActionButton3, true)
		T.Pad.Tint(client:padBar("rightBar").Left.ActionButton2, "range")
		T.Pad.Tint(client:padBar("rightBar").Right.ActionButton4, "mana")
		local all = {}
		for _, button in ipairs(view.list) do all[button] = true end
		put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px'></div>", x, y, width, height, ground[2])
		local l, b, r, t = rect(view, client.env.GamepadMainActionBarFrame)
		draw(view, all, x + width / 2, y + height / 2, (l + r) / 2, (b + t) / 2)
		for _, err in ipairs(client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end
	end
	local function whole(dark, scale, style)
		heading("All controller bars", ("%s, UI scale %.2f, controller with %s, %s cluster active%s. Triggers, LB and RB get their look later."):format(theme(dark), scale, STYLE[style], set.active or "left", set.highlight == "false" and ", ShowHighlight off" or ""))
		for _, ground in ipairs(GROUNDS) do
			local width, height = math.floor(700 * scale / (768 / 1080)), math.floor(230 * scale / (768 / 1080))
			text(16, top, 12, ground[1])
			clusters(dark, scale, style, ground, 16, top + 20, width, height)
			top, widest = top + height + 40, math.max(widest, width + 32)
		end
	end

	-- One page to decide on. The dark theme stands on dark ground, the light one on snow.
	local MAIN = {
		{ "Empty" },
		{ "With a spell", action = icon(1) },
		{ "Active cluster", action = icon(1), active = true },
		{ "In use", action = icon(12, { current = true }) },
		{ "Highlighted", action = icon(4), glow = true },
		{ "Cooldown", action = icon(11, { cooldown = { start = 995, stop = 1012 } }) },
		{ "Out of range", action = icon(14, { range = false }), tint = "range" },
		{ "Not usable", action = icon(18, { usable = false }), tint = "unusable" },
		{ "Waiting for a place", action = icon(2), after = function(button) button.TargetReticleAnimFrame:Show() end, before = function(button) button.TargetReticleAnimFrame:Hide() end },
		{ "Sign, cooldown and number", action = icon(7, { count = 20, cooldown = { start = 995, stop = 1012 } }), sign = true, after = function(button) button.cooldown.numbers:SetText("59m") end },
		{ "Number of items", action = icon(6, { count = 20 }) },
		{ "Macro name", action = icon(10, { macro = "Heal" }), active = true },
	}
	local function overview(dark, scale, style)
		set.prompts = "1"
		heading("Controller bars", ("%s, UI scale %.2f. Left: all bars in their real size, the left cluster active. Right: single buttons three times as large. A drawing, not a picture of the game.\nTriggers, LB and RB get their look later. The buttons are the same in both themes."):format(theme(dark), scale))
		top = top + 16
		local ground, width = GROUNDS[dark and 1 or 2], math.floor(700 * scale / (768 / 1080))
		local across, down, x = 290, 160, 16 + width + 24
		local height = 4 * down + 8
		for i = 1, 2 do clusters(dark, scale, style, GROUNDS[i], 16, top + (i - 1) * (height / 2 + 4), width, height / 2 - 4) end
		put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px'></div>", x, top, across * 3, height, ground[2])
		local view = open(dark, scale, style, false, true)
		view.client:trigger("right")
		view:fit()
		for i, state in ipairs(MAIN) do
			local left, y = x + (i - 1) % 3 * across, top + math.floor((i - 1) / 3) * down
			text(left, y + 134, 13, state[1], dark and "#e3e3e3" or nil, ("width:%dpx;text-align:center;"):format(across))
			put("<div style='left:0;top:0;zoom:3'>")
			for side = 1, 2 do one(view, KINDS[side + (state.active and 2 or 0)], state, state.active or false, (left + across / 2 + (side * 2 - 3) * 66) / 3, (y + 72) / 3) end
			put("</div>")
		end
		top, widest = top + height + 16, x + across * 3 + 16
	end

	local SEEDS = { { "Blue theme", "#4285F4" }, { "Orange theme", "#FF7C0A" } }

	-- The four face buttons as they stand in a cluster, small or large, with the middle of the four at x, y.
	local PLACES = { [false] = { { -30, 0 }, { 0, 18 }, { 30, 0 }, { 0, -18 } }, [true] = { { -38, 0 }, { 0, 23 }, { 38, 0 }, { 0, -23 } } }
	local function four(view, large, x, y, times)
		put("<div style='left:0;top:0;zoom:%d'>", times)
		for at, place in ipairs(PLACES[large]) do
			one(view, KINDS[large and 4 or 2], { at = at }, large, x / times + place[1] * view.unit, y / times - place[2] * view.unit)
		end
		put("</div>")
	end
	local function colors()
		local wide, high = 800, 268
		text(16, 14, 22, "Colored button signs")
		text(16, 44, 13, "Empty slots of the face buttons, three times as large and in real size. A drawing, not a picture of the game.", "#5a5d66")
		top = 76
		for _, seed in ipairs(SEEDS) do
			text(16, top, 16, seed[1])
			for i, words in ipairs({ "Off", "On" }) do text(16 + (i - 1) * (wide + 12), top, 16, words, nil, ("width:%dpx;text-align:center;"):format(wide)) end
			top = top + 28
			for _, style in ipairs({ "Letters", "Shapes" }) do
				for i = 1, 2 do
					set.seed, set.colors = seed[2], i == 2 and "1" or nil
					local view, x = open(true, 0.71, style, true, true), 16 + (i - 1) * (wide + 12)
					view.client:trigger("right")
					view:fit()
					put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px'></div>", x, top, wide, high, GROUNDS[1][2])
					text(x + 14, top + 10, 13, style == "Letters" and "Xbox" or "PlayStation", "#c8c9ce")
					four(view, true, x + 188, top + high / 2, 3)
					four(view, false, x + 508, top + high / 2, 3)
					four(view, true, x + 722, top + 76, 1)
					four(view, false, x + 722, top + 194, 1)
				end
				top = top + high + 12
			end
			top = top + 12
		end
		widest = 2 * wide + 44
	end

	-- What the pointer looks like in the client now, with its middle at x, y. times: how much larger than real.
	local art = set.art and ("file:///" .. set.art .. "/") or ""
	local function chevron(T, client, x, y, times)
		T.Bars.Scaled = function() return times end
		T.Size.Again()
		local navigation = client.env.SmartNavigation
		for _, part in ipairs({ navigation.Pointer.Icon:GetRegions() }) do
			if part:IsShown() and part:GetAlpha() > 0 then
				local width, height, turned = part.width * part.scale * times, part.height * part.scale * times, part:GetTexCoord() == 1
				if turned then width, height = height, width end
				local c = part.painted
				-- The game multiplies the picture with the color, which leaves its dark edge dark.
				local name = ("tint%02x%02x%02x"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
				put("<svg width='0' height='0' style='position:absolute'><filter id='%s' color-interpolation-filters='sRGB'><feColorMatrix values='%.4f 0 0 0 0 0 %.4f 0 0 0 0 0 %.4f 0 0 0 0 0 1 0'/></filter></svg>", name, c[1], c[2], c[3])
				put("<img src='%s' style='position:absolute;opacity:%.2f;left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;filter:url(#%s);%s'>", art .. part.texture:match("(Pointer[^\\]+)%.tga") .. ".png",
					navigation:GetAlpha(), x - width / 2, y - height / 2, width, height, name, turned and "transform:rotate(-90deg)" or "")
			end
		end
	end
	local function old(x, y, times)
		put("<img src='%sgame.png' style='position:absolute;left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx'>", art, x - 16.8 * times, y - 28 * times, 33.6 * times, 56 * times)
	end
	local function pointers()
		local function client(seed, dark)
			local made = Fake.new({ gamepad = true, saved = { version = 1, profiles = { Default = { ["theme.dark"] = dark, ["theme.seed"] = "custom", ["theme.color"] = seed } } } })
			made:loadAll()
			made:event("PLAYER_LOGIN")
			made:settle()
			return made, made.ns
		end
		local places = { { "Dark window", "rgb(31,31,33)" }, { "Light window", "rgb(243,237,230)" }, { "Spell icon", icons and ("url(%s/Icon1.png) center/cover"):format(icons) or "#a33" }, { "Snow", GROUNDS[2][2] } }
		text(16, 14, 22, "Controller pointer")
		text(16, 44, 13, "Our pointer in place of the game's gold one. It points at what the controller has chosen. A drawing, not a picture of the game.", "#5a5d66")
		-- Large: the game's, ours, and ours for a spell.
		local wide, high = 224, 260
		top = 76
		text(16, top, 16, "Four times as large")
		top = top + 28
		local large = { { "The game's", places[1] }, { "Ours, dark window", places[1] }, { "Ours, light window", places[2] }, { "Ours, on a spell icon", places[3] }, { "Ours, on snow", places[4] }, { "Ours, spell waits for a target", places[1], true }, { "Ours, not active", places[2], dimmed = true } }
		local blue, T = client(SEEDS[1][2], true)
		for i, tile in ipairs(large) do
			local x = 16 + (i - 1) * (wide + 12)
			put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px;box-shadow:inset 0 0 0 1px rgba(0,0,0,.12)'></div>", x, top, wide, high, tile[2][2])
			blue:padSpellAim(tile[3] or false)
			blue:padPointerActive(not tile.dimmed)
			if i == 1 then old(x + wide / 2, top + high / 2, 4) else chevron(T, blue, x + wide / 2, top + high / 2, 4) end
			text(x, top + high + 6, 13, tile[1], nil, ("width:%dpx;text-align:center;"):format(wide))
		end
		top = top + high + 40
		text(16, top, 16, "Real size")
		local states = {
			{ "The game's", old = true }, { "Ours" }, { "Not active", dimmed = true }, { "Spell waits for a target", aim = true }, { "Below a button", up = true },
		}
		local label, cell, row = 190, 144, 76
		for s, seed in ipairs(SEEDS) do
			local x = label + (s - 1) * (4 * cell + 24)
			text(x, top, 14, seed[1], nil, ("width:%dpx;text-align:center;"):format(4 * cell))
			local one, ns = client(seed[2], true)
			for p, ground in ipairs(places) do
				local left = x + (p - 1) * cell
				text(left, top + 22, 12, ground[1], "#5a5d66", ("width:%dpx;text-align:center;"):format(cell))
				for i, state in ipairs(states) do
					local y = top + 44 + (i - 1) * row
					if s == 1 and p == 1 then text(16, y + row / 2 - 9, 13, state[1]) end
					put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px;box-shadow:inset 0 0 0 1px rgba(0,0,0,.12)'></div>", left + 3, y + 3, cell - 6, row - 6, ground[2])
					one:padPointerActive(not state.dimmed)
					one:padSpellAim(state.aim or false)
					one:padPoint(state.up or false)
					if state.old then old(left + cell / 2, y + row / 2, 1) else chevron(ns, one, left + cell / 2, y + row / 2, 1) end
				end
			end
		end
		top, widest = top + 44 + #states * row + 16, 16 + #large * (wide + 12) + 4
	end

	-- What stands around the buttons, in the real size of the player's interface and three times as large.
	local function parts()
		local wide, high = 740, 400
		local function panel(x, y, w, h, ground) put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px'></div>", x, y, w, h, ground or GROUNDS[1][2]) end
		-- How much of its icon a button shows, which was set before anyone looked.
		local function cut(view, button)
			local l, r = button.icon:GetTexCoord()
			if r then view.coords[button.icon] = { l, r } end
		end
		local function client(style, legend)
			local view = open(true, 0.71, style, false, true, { class = "Left", legend = legend })
			local unit = view.client.env.GamepadMainActionBarFrame.PageUnit
			cut(view, unit.LeftClassAction)
			cut(view, unit.RightClassAction)
			local n = 0
			for _, name in ipairs({ "topBar", "leftBar", "rightBar", "bottomBar" }) do
				for _, button in ipairs(view.client:padBar(name).actionButtons) do
					cut(view, button)
					n = n + 1
					if name ~= "topBar" and n % 3 > 0 then view.client:padAction(button, icon(n * 5 % 18 + 1)) end
				end
			end
			return view
		end
		local function check(view) for _, err in ipairs(view.client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end end
		local function unitOf(view) return view.client.env.GamepadMainActionBarFrame.PageUnit end
		-- Parts with the middle of the first at x, y.
		local function some(view, list, x, y, times)
			local roots, l, b, r, t = {}, rect(view, list[1])
			for _, root in ipairs(list) do roots[root] = true end
			put("<div style='left:0;top:0;zoom:%s'>", times)
			draw(view, roots, x / times, y / times, (l + r) / 2, (b + t) / 2)
			put("</div>")
		end
		text(16, 14, 22, "What stands around the controller buttons")
		text(16, 44, 13, "Dark ground, UI scale 0.71 at 1080p. A drawing, not a picture of the game.. Portraits and markers are only hinted at.", "#5a5d66")
		top = 76

		-- All bars in their real size.
		local views = {}
		for i, style in ipairs({ "Letters", "Shapes" }) do
			for n, hold in ipairs({ { "nothing held" }, { style == "Letters" and "LT held" or "L2 held", trigger = "left" }, { style == "Letters" and "LB held" or "L1 held", target = "friendly" } }) do
				local x = 16 + (n - 1) * (wide + 12)
				local view = client(style)
				views[style] = view
				local main = view.client.env.GamepadMainActionBarFrame
				if hold.trigger then view.client:trigger(hold.trigger) end
				if hold.target then view.client:padTarget(hold.target) end
				view.client:update(1)
				text(x, top, 14, (style == "Letters" and "Xbox, " or "PlayStation, ") .. hold[1] .. ", real size")
				panel(x, top + 24, wide, high)
				local roots = { [main] = true }
				view.T.Pad.Each(function(button) roots[button] = true end)
				local unit = unitOf(view)
				roots[unit.LeftClassAction], roots[unit.RightClassAction] = true, true
				local l, _, r = rect(view, main)
				local _, sb, _, st = rect(view, unit.LeftShoulderBackground)
				local _, cb = rect(view, unit.LeftInputPrompt)
				draw(view, roots, x + wide / 2, top + 24 + high / 2, (l + r) / 2, (st + cb) / 2)
				check(view)
			end
			top = top + high + 40
		end

		-- Single parts, three times as large.
		text(16, top, 16, "Three times as large")
		top = top + 30
		local cell, row, label = 226, 190, 60
		local function tile(column, y, words, view, list, times)
			some(view, list, label + (column - 0.5) * cell, y + (times or 84), 3)
			text(label + (column - 1) * cell, y + row - 32, 13, words, "#c8c9ce", ("width:%dpx;text-align:center;"):format(cell))
		end
		for _, style in ipairs({ "Letters", "Shapes" }) do
			local xbox = style == "Letters"
			local name = xbox and "Xbox" or "PlayStation"
			panel(16, top, 3 * wide + 24, 2 * row + 60)
			text(32, top + 12, 14, name, "#ffffff")
			local view = client(style)
			local unit, T, c = unitOf(view), view.T, view.client
			local words = xbox and { "LT", "LT and RT", "LB", "RB" } or { "L2", "L2 and R2", "L1", "R1" }
			local at = 1
			for _, one in ipairs({ { "left", words[1] }, { "both", words[2] } }) do
				tile(at, top, one[2], view, { T.Pad.Tag(one[1]) })
				c:trigger(one[1])
				tile(at + 1, top, one[2] .. ", held", view, { T.Pad.Tag(one[1]) })
				c:trigger(nil)
				at = at + 2
			end
			for _, side in ipairs({ "Left", "Right" }) do
				local list = { unit[side .. "ShoulderBackground"], unit[side .. "ShoulderIcon"], unit[side .. "ShoulderHighlight"] }
				for _, child in ipairs({ unit:GetChildren() }) do if child.back == list[1] then list[#list + 1] = child end end
				local called = side == "Left" and words[3] or words[4]
				tile(at, top, called, view, list)
				c:padTarget(side == "Left" and "friendly" or "hostile")
				tile(at + 1, top, called .. ", held", view, list)
				c:padTarget(nil)
				at = at + 2
			end
			local second = top + row + 52
			local button, prompt = unit.LeftClassAction, unit.LeftInputPrompt
			for n, state in ipairs({ { "Class button with a wheel", true }, { "Held", true, true }, { "Without a wheel", false } }) do
				c:padClass("Left", { flyout = state[2] })
				if state[3] then c:padPress(button, true); c:update(1) end
				tile(n, second, state[1], view, { prompt, button }, 112)
				if state[3] then c:padPress(button, false) end
			end
			c:padTarget("both")
			tile(4.7, second, "Pages, the first in use", view, { unit.PageTracker })
			c:padEmpty(3, true)
			c:padPage(2)
			tile(6.7, second, "Second in use, third empty", view, { unit.PageTracker })
			c:padPage(1); c:padTarget(nil)
			check(view)
			top = top + 2 * row + 72
		end

		-- The box with hints, in its real size.
		text(16, top, 16, "Hints, one and a half times as large")
		top = top + 30
		local tallest = 0
		for i, style in ipairs({ "Letters", "Shapes" }) do
			local view = client(style, true)
			local x = 16
			for _, called in ipairs({ "GAMEPLAY", "FRIENDLY_TARGETING", "MODIFIER" }) do
				view.client:padLegend(called)
				view.client:update(1)
				local box = view.client.env.GamepadPersistentInputLegend
				local back = box.groups[called][1]
				local l, b, r, t = rect(view, back)
				local w, h = (r - l) * 1.5, (t - b) * 1.5
				tallest = math.max(tallest, h)
				panel(x, top, w + 40, h + 40)
				local list = { back }
				for n = 2, #box.groups[called] do list[n] = box.groups[called][n] end
				some(view, list, x + 20 + w / 2, top + 20 + h / 2, 1.5)
				x = x + w + 52
			end
			check(view)
			widest = math.max(widest, x + 4)
			top = top + tallest + 56
		end
		widest = math.max(widest, 3 * wide + 56)
	end

	if set.view == "parts" then
		parts()
		themes = {}
	end
	if set.view == "colors" or set.view == "pointer" then
		(set.view == "colors" and colors or pointers)()
		themes = {}
	end
	if set.view == "overview" then
		overview(themes[1], scales[2] or scales[1], styles[1])
		themes = {}
	end
	for _, dark in ipairs(themes) do
		for _, scale in ipairs(scales) do
			for _, style in ipairs(styles) do
				if not set.view or set.view == "states" then sheet(dark, scale, style, STATES, "Every state of a controller button") end
				if not set.view or set.view == "signs" then sheet(dark, scale, style, SIGNS, "Signs of the controller") end
				if not set.view or set.view == "bars" then whole(dark, scale, style) end
			end
		end
	end

	local here = io.popen("cd"):read("*l"):gsub("\\", "/"):gsub(" ", "%%20")
	local fonts = "file:///" .. here .. "/Media/Fonts/"
	local file = assert(io.open(out, "wb"))
	file:write((([[<!doctype html><meta charset=utf-8><style>
@font-face{font-family:R;font-weight:400;src:url(FONTSRoboto-Regular.ttf)}@font-face{font-family:R;font-weight:500;src:url(FONTSRoboto-Medium.ttf)}
@font-face{font-family:I;src:url(FONTSIcons-Outlined.ttf)}@font-face{font-family:F;src:url(FONTSIcons-Filled.ttf)}
html{background:#fff}body{margin:0;zoom:ZOOM}div{position:absolute;box-sizing:border-box;white-space:pre}.c{display:flex;width:100%;height:100%}
</style><div style="left:0;top:0;width:WIDTHpx;height:TOPpx">]]):gsub("FONTS", function() return fonts end):gsub("ZOOM", tostring(zoom)):gsub("WIDTH", tostring(widest)):gsub("TOP", tostring(top))))
	file:write(table.concat(html, "\n"), "</div>")
	file:close()
	-- The size of the page, for a picture of all of it.
	print(math.ceil(widest * zoom) .. " " .. math.ceil(top * zoom))
end
