-- The picture sheets of the controller's wheels and of the screen for assigning spells (Bars/PadWheel.lua): luajit tests/render.lua out.html padwheel [key=value ...]
-- view=wheels (without it too) shows the wheels of spells and pets and the menu wheel, view=assign the screen for assigning spells.
-- icons=folder with Icon1.png and so on, art=folder with our Pointer and Flyout files as PNG. style=Shapes for another controller, dark=false for the light theme, scale=0.71 the game's UI scale at 1080p.
-- It draws every frame in its own scale, as render_pad.lua does, but wraps texts and turns the arrow of a wheel. Art of the game that is left over is pink, and its name goes to the error output.
return function(Fake, out, set)
	local icons, art = set.icons, set.art and "file:///" .. set.art .. "/" or ""
	local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }
	local html = {}
	local function put(...) html[#html + 1] = string.format(...) end

	local function open(style, wheels)
		local client = Fake.new({ gamepad = true, wheels = wheels, class = "HUNTER", pad = { icons = style }, saved = { version = 1, profiles = { Default = { ["theme.dark"] = set.dark ~= "false", ["pad.colors"] = true } } } })
		local env = client.env
		local T = client:loadAll()
		local unit = (tonumber(set.scale) or 0.71) / (768 / 1080)
		local scaled = { [env.GamepadMainActionBarFrame] = true, [env.GamepadRadial] = true, [env.GamepadPersistentInputLegend or 0] = true }
		if env.GamepadActionBarEditFrame then scaled[env.GamepadActionBarEditFrame] = true end
		for _, kind in ipairs({ "spells", "pet", "petspells" }) do scaled[client:padWheelOf(kind)] = true end
		local pixel = {}
		local function per(w)
			while w do
				if pixel[w] then return 1 elseif scaled[w] then return unit end
				w = w.parent
			end
			return 1
		end
		T.Bars.Scaled = per
		local layer = T.HUD.Layer
		T.HUD.Layer = function(parent)
			local made = layer(parent)
			pixel[made] = true
			return made
		end
		client:event("PLAYER_LOGIN")
		client:settle()
		client:event("PLAYER_ENTERING_WORLD")
		return { client = client, T = T, per = per, unit = unit, env = env }
	end
	local function check(view) for _, err in ipairs(view.client.errors) do io.stderr:write("ERROR " .. tostring(err) .. "\n") end end

	-- -------------------------------------------------------------------
	-- Drawing
	-- -------------------------------------------------------------------

	local AT = { TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 } }
	local function rect(view, w)
		if w.fixed then return 0, 0, view.client.width, view.client.height, 1, { "" } end
		local by = w.isFrame and view.per(w) or view.per(w.parent) * (w.kind ~= "FontString" and w.scale or 1)
		local xs, ys = {}, {}
		for point, p in pairs(w.points) do
			local l, b, r, t = rect(view, p.rel)
			local to, from = AT[p.relPoint], AT[point]
			xs[from[1]], ys[from[2]] = l + (r - l) * to[1] + p.x * by, b + (t - b) * to[2] + p.y * by
		end
		local width, height, lines = (w.width or 0) * by, (w.height or 0) * by, nil
		local fromTop = false
		if w.kind == "FontString" then
			lines = Fake.wrap(w, (w.width or 0) > 0 and w.width or nil)
			if width == 0 then width = w:GetStringWidth() * by end
			-- Those with a box of their own begin at its upper edge.
			fromTop = height > 0 and w.points.TOP ~= nil
			if height == 0 or fromTop then height = w:lineHeight() * by * #lines end
		end
		local function span(at, size)
			if at[0] and at[1] then return at[0], at[1] end
			if at[0] then return at[0], at[0] + size end
			if at[1] then return at[1] - size, at[1] end
			return (at[0.5] or 0) - size / 2, (at[0.5] or 0) + size / 2
		end
		local l, r = span(xs, width)
		local b, t = span(ys, height)
		return l, b, r, t, by, lines
	end
	local function radius(file, width)
		if file:find("Circle") then return width / 2 end
		return file:find("IconShape") and width * 9 / 64 or 0
	end
	local function masks(w)
		local list = {}
		for _, m in ipairs(w.masks or { w.mask }) do if m.shown and m.texture then list[#list + 1] = m end end
		return list
	end
	local SPECIAL = { ["gamepad-ability-icon-jump"] = "jump", ["128-redbutton-exit"] = "exit", ["crosshair_inspect_32"] = "inspect", ["Interface\\Cursor\\Interact"] = "interact" }
	local OUTLINE = {}
	for x = -1, 1 do for y = -1, 1 do if x ~= 0 or y ~= 0 then OUTLINE[#OUTLINE + 1] = x .. "px " .. y .. "px 0 #000" end end end
	OUTLINE = "text-shadow:" .. table.concat(OUTLINE, ",") .. ";"

	-- Every visible part of these frames, with the middle of the picture at x, y. skip: frames that are left out.
	local function draw(view, roots, x, y, midX, midY, skip)
		local items = {}
		for order, w in ipairs(view.client.widgets) do
			local at, inside = w, false
			while at and not inside do
				if skip and skip[at] then break end
				inside, at = roots[at] or false, at.parent
			end
			local on, alpha = inside and (not w.isFrame or w.kind == "Cooldown"), 1
			at = w
			while at and on do
				-- What only shows while a button is held.
				if at.parent and at.parent.Pushed == at then on = false else on = at.shown end
				alpha, at = alpha * (at.alpha or 1), at.parent
			end
			if on and w.parent.kind ~= "Cooldown" and (w == w.parent.chargeCooldown or w == w.parent.lossOfControlCooldown) and not w.running then on = false end
			if on and w.parent.kind == "Cooldown" and w.parent ~= w.parent.parent.cooldown then on = false end
			if on and alpha > 0.002 and w.kind ~= "MaskTexture" then
				local owner = w.isFrame and w or w.parent
				local layer = w.kind == "Cooldown" and 2 or LAYER[w.layer] or 2
				items[#items + 1] = { w = w, alpha = alpha, order = order, z = owner.level * 1e6 + layer * 1e5 + (w.kind == "FontString" and 5e4 or 0) + ((w.sub or 0) + 8) * 1e3 }
			end
		end
		table.sort(items, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.order < b.order end)
		for _, item in ipairs(items) do
			local w = item.w
			local l, b, r, t, by, lines = rect(view, w)
			local left, top, width, height = x + l - midX, y + midY - t, r - l, t - b
			local box = ("left:%.3fpx;top:%.3fpx;width:%.3fpx;height:%.3fpx;"):format(left, top, width, height)
			if w.kind == "Cooldown" then
				if w.running and w.swipe then
					local part = (view.client.time - w.running.start) / (w.running.stop - w.running.start)
					put("<div style='%sborder-radius:%.2fpx;background:conic-gradient(transparent %.1f%%,rgba(0,0,0,%.2f) 0);opacity:%.2f'></div>", box, radius(w.swipe, width), part * 100, w.swipeAlpha or 1, item.alpha)
				end
			elseif w.kind == "FontString" then
				if (w.text or "") ~= "" and w.font then
					local said = w.parent.kind == "Cooldown" and tonumber(w.text) and tostring(math.ceil(w.text - 1e-6)) or table.concat(lines, "\n")
					said = said:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
					local family = w.font:find("Icons%-Filled") and "F" or w.font:find("Icons") and "I" or "R"
					local c = w.painted or { 1, 1, 1 }
					-- One line that is too long ends with dots.
					local cut = w.noWrap and (w.width or 0) > 0 and w:GetUnboundedStringWidth() > w.width
					-- Lines lie close together in the middle of a box that is higher.
					local rest = #lines > 1 and height - w:lineHeight() * by * #lines or 0
					if rest > 1 then box = ("left:%.3fpx;top:%.3fpx;width:%.3fpx;height:%.3fpx;"):format(left, top + rest / 2, width, height - rest) end
					if cut then box = box .. "overflow:hidden;" end
					put("<div style='%sopacity:%.2f;color:rgb(%d,%d,%d);font:%d %.2fpx/%.2fpx %s,sans-serif;text-align:%s;%s'><span " .. (cut and "style='display:block;overflow:hidden;text-overflow:ellipsis'" or "class=c style='justify-content:center'") .. ">%s</span></div>", box, item.alpha, c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5,
						w.font:find("Medium") and 500 or 400, w.fontSize * by, #lines > 1 and w:lineHeight() * by or height, family, "center", (w.flags or ""):find("OUTLINE") and OUTLINE or "", said)
				end
			elseif w.texture then
				local file = tostring(w.texture)
				local c = w.painted or { 1, 1, 1 }
				local rgb = ("rgb(%d,%d,%d)"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
				local style = ("%sopacity:%.3f;%s"):format(box, item.alpha, w.turned and ("transform:rotate(%.2fdeg);"):format(-math.deg(w.turned)) or "")
				local picture = file:match("^Icon%d+$") or SPECIAL[file]
				if picture then
					local large = picture:find("Icon") and 100 / 0.84 or 100
					local shift = picture:find("Icon") and -8 / 0.84 or 0
					local src = icons and ("url(%s/%s.png)"):format(icons, picture) or "#777"
					for _, m in ipairs(masks(w)) do
						local ml, mb, mr, mt = rect(view, m)
						style = style .. ("clip-path:inset(%.2fpx %.2fpx %.2fpx %.2fpx round %.2fpx);"):format(t - mt, r - mr, mb - b, ml - l, radius(m.texture, mr - ml))
					end
					put("<div style='%soverflow:hidden;%s'><div style='left:%.2f%%;top:%.2f%%;width:%.2f%%;height:%.2f%%;background:%s 0 0/100%% 100%%%s'></div></div>", style, w.gray and "filter:grayscale(1);" or "", shift, shift, large, large, src,
						picture:find("Icon") and "," .. rgb .. ";background-blend-mode:multiply" or "")
				elseif file:find("Ring%d") then
					local drawn, line = file:match("Ring(%d+)%-(%d+)")
					local pixels = (w.slice + 1) * by
					put("<div style='%sbox-shadow:inset 0 0 0 %.3fpx %s;border-radius:%.2fpx'></div>", style, tonumber(line) * pixels / tonumber(drawn), rgb, pixels)
				elseif file:find("Pointer") then
					-- The color tints the picture, whose edge is dark already.
					local src = ("url(%s%s.png) 0 0/100%% 100%%"):format(art, file:match("(Pointer[^\\]+)%.tga"))
					put("<div style='%sbackground:%s,%s;background-blend-mode:multiply;-webkit-mask:%s'></div>", style, src, rgb, src)
				elseif file:find("Flyout%-") then
					put("<div style='%sbackground:%s;-webkit-mask:url(%sFlyout-128.png) 0 0/100%% 100%%'></div>", style, rgb, art)
				elseif file:find("petautocast") then
					-- The game's own marks for what a pet casts by itself, only hinted at.
					put("<div style='%sborder:%dpx dashed %s;border-radius:50%%'></div>", style, 2, rgb)
				elseif file:find("Shadow") then
					local reach = view.T.dp(24 * (w.parent.size or 1))
					put("<div style='%s'><div style='inset:%dpx;background:%s;border-radius:%dpx;box-shadow:0 0 %dpx %s'></div></div>", style, reach, rgb, reach, reach, rgb)
				elseif file:find("TonalUI.*Round") then
					put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, (w.slice + 1) * by)
				elseif file:find("TonalUI") then
					put("<div style='%sbackground:%s;border-radius:%.2fpx'></div>", style, rgb, radius(file, width))
				elseif file ~= "Color" then
					put("<div style='%sbackground:#f0f'></div>", style)
					io.stderr:write("GAME ART " .. file .. "\n")
				end
			end
		end
	end

	-- -------------------------------------------------------------------
	-- The pages
	-- -------------------------------------------------------------------

	local DARK, SNOW = "linear-gradient(160deg,#3d4a38,#20262b)", "linear-gradient(160deg,#f4f7fb,#d3dde8)"
	local function text(x, y, size, words, color, more) put("<div style='left:%.1fpx;top:%.1fpx;font:500 %dpx R;color:%s;%s'>%s</div>", x, y, size, color or "#1b1c20", more or "", words) end
	local function under(x, y, width, words, light) text(x, y, 14, words, light and "#1b1c20" or "#e3e3e3", ("width:%dpx;text-align:center;"):format(width)) end
	local function panel(x, y, w, h, ground) put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:%s;border-radius:8px;overflow:hidden'></div>", x, y, w, h, ground or DARK) end
	-- frame, and what else belongs to it, with the middle of the first at x, y.
	local function some(view, list, x, y, times, skip)
		local roots, l, b, r, t = {}, rect(view, list[1])
		for _, root in ipairs(list) do roots[root] = true end
		put("<div style='left:0;top:0;zoom:%s'>", times)
		draw(view, roots, x / times, y / times, (l + r) / 2, (b + t) / 2, skip)
		put("</div>")
	end
	local top, widest = 0, 0
	local style = set.style or "Letters"
	local SPELLS = {
		{ icon = "Icon1" }, { icon = "Icon2", active = true }, { icon = "Icon11", cooldown = { start = 995, stop = 1012 } }, { icon = "Icon4", usable = false, mana = false },
		{ icon = "Icon12", active = true }, { icon = "Icon6" }, { icon = "Icon18", usable = false },
	}
	local PET = { { icon = "Icon8", active = true }, { icon = "Icon9" }, { icon = "Icon10" }, { icon = "Icon13" }, { icon = "Icon14" }, { icon = "Icon15", active = true } }

	local function wheels()
		local function spell(side, place)
			local view = open(style, { edit = false })
			local button = view.client:padBar("leftBar")[side].ActionButton1
			view.client:padAction(button, { icon = "Icon1", spell = 1 })
			view.client:padSpells(button, SPELLS)
			view.client:padChoose(place)
			return view, view.client:padWheelOf("spells"), button
		end
		local function pet()
			local view = open(style, { edit = false })
			local button = view.client:padBar("leftBar").Right.ActionButton1
			view.client:padAction(button, { icon = "Icon9", spell = 9 })
			view.client:padPetWheel(button, PET)
			view.client:padChoose(2)
			return view, view.client:padWheelOf("pet"), button
		end
		text(16, 14, 22, "Controller wheels")
		text(16, 44, 13, "UI scale 0.71 at 1080p. A drawing, not a picture of the game. The chosen spell has the colored ring and the arrow. A grey ring is a spell in use.", "#5a5d66")
		top = 76
		local cell, high = 560, 580
		local list = { { "From a square button, first spell chosen", spell, "Left", 1 }, { "From a round button, second spell chosen", spell, "Right", 2 }, { "Pet, second command chosen", pet } }
		for i, one in ipairs(list) do
			local x = 16 + (i - 1) * (cell + 12)
			local view, wheel, button = one[2](one[3], one[4])
			local alone = { [button] = true }
			panel(x, top, cell, high)
			some(view, { wheel }, x + cell / 2, top + 280, 3, alone)
			some(view, { button }, x + cell / 2, top + 280, 3)
			under(x, top + high - 28, cell, one[1])
			for n, ground in ipairs({ DARK, SNOW }) do
				panel(x + (n - 1) * (cell / 2 + 3), top + high + 12, cell / 2 - 3, 220, ground)
				some(view, { wheel }, x + (n - 1) * (cell / 2 + 3) + cell / 4, top + high + 12 + 100, 1, alone)
				some(view, { button }, x + (n - 1) * (cell / 2 + 3) + cell / 4, top + high + 12 + 100, 1)
				under(x + (n - 1) * (cell / 2 + 3), top + high + 12 + 194, cell / 2, "Real size", n == 2)
			end
			check(view)
		end
		top = top + high + 12 + 220 + 24
		widest = 3 * cell + 24 + 32

		text(16, top, 18, "Menu wheel")
		top = top + 30
		local function menu(page, place, more)
			local view = open(style, { edit = false })
			local client = view.client
			client:padMenuPart("talents", "pulse", true)
			client:padMenuPart("legacy", "off", true)
			if more then client:padMenuQueue(true) end
			client:padMenu(true)
			client:padMenuPage(page)
			client:padMenuChoose(place)
			return view, view.env.GamepadRadial
		end
		local large, tall = 850, 1232
		local view, radial = menu(2, 3)
		panel(16, top, large, tall)
		-- The middle of the frame lies 10 below that of the wheel.
		some(view, { radial }, 16 + large / 2, top + 440, 1.8)
		under(16, top + tall - 30, large, "Character chosen, news for Talents. 1.8 times as large")
		check(view)
		local x, w, h = 16 + large + 12, 418, 610
		for i, one in ipairs({ { 1, 1, true, "Group Finder in a search, Legacy off" }, { 1, 2, false, "Legacy cannot be used, chosen" }, { 3, 2, false, "Third page" }, { "emotes", 7, false, "Emotes" } }) do
			local left, y = x + (i - 1) % 2 * (w + 12), top + math.floor((i - 1) / 2) * (h + 12)
			local v, frame = menu(one[1], one[2], one[3])
			panel(left, y, w, h)
			some(v, { frame }, left + w / 2, y + 236, 0.94)
			under(left, y + h - 26, w, one[4])
			check(v)
		end
		top = top + tall + 24

		-- The game's own, from its GlobalStrings.
		text(16, top, 18, "Long names")
		top = top + 30
		local names = {
			{ "German", { groupfinder = "Dungeonbrowser", collections = "Sammlungen", minimapsettings = "Minikarte (Einstellungen)", viewbuffs = "St\195\164rkungseffekte ansehen", social = "Social", communities = "Communitys", shop = "Shop", legacy = "Klassisch" } },
			{ "Russian", { groupfinder = "\208\159\208\190\208\184\209\129\208\186 \208\179\209\128\209\131\208\191\208\191\209\139", collections = "\208\154\208\190\208\187\208\187\208\181\208\186\209\134\208\184\208\184", minimapsettings = "\208\157\208\176\209\129\209\130\209\128\208\190\208\185\208\186\208\184 \208\188\208\184\208\189\208\184-\208\186\208\176\209\128\209\130\209\139", viewbuffs = "\208\159\208\190\208\187\208\190\208\182\208\184\209\130\208\181\208\187\209\140\208\189\209\139\208\181 \209\141\209\132\209\132\208\181\208\186\209\130\209\139", social = "\208\158\208\177\209\137\208\181\208\189\208\184\208\181", communities = "\208\161\208\190\208\190\208\177\209\137\208\181\209\129\209\130\208\178\208\176", shop = "\208\156\208\176\208\179\208\176\208\183\208\184\208\189", legacy = "\208\154\208\187\208\176\209\129\209\129\208\184\209\135\208\181\209\129\208\186\208\184\208\181" } },
		}
		for i, one in ipairs(names) do
			local v, frame = menu(1, i == 1 and 7 or 6)
			for name, label in pairs(one[2]) do v.client:padMenuName(name, label) end
			if i == 2 then
				frame.ContextActionSelector.IndicatorBottom.Label:SetText("\208\158\209\130\208\186\209\128\209\139\209\130\209\140 \208\186\208\190\208\189\209\130\208\181\208\186\209\129\209\130\208\189\208\190\208\181 \208\188\208\181\208\189\209\142")
				v.client:padMenuPress("IndicatorBottom", true)
			end
			local left = 16 + (i - 1) * (large + 12)
			panel(left, top, large, 1120)
			some(v, { frame }, left + large / 2, top + 440, 1.8)
			under(left, top + 1090, large, one[1] .. ", 1.8 times as large")
			check(v)
		end
		top = top + 1120 + 16
	end

	local function assign()
		local function screen(mode, trigger, page, controller)
			local view = open(controller or style, {})
			local client = view.client
			local n = 0
			for _, name in ipairs({ "leftBar", "rightBar", "bottomBar" }) do
				for _, button in ipairs(client:padBar(name).actionButtons) do
					n = n + 1
					if n % 4 > 0 then client:padAction(button, { icon = "Icon" .. (n * 5 % 18 + 1), spell = n }) end
				end
			end
			client:padEdit(mode, { name = "Fireball", icon = "Icon5" })
			if page then client:padEditPage(page) end
			client:padEditTrigger(trigger)
			client:update(1)
			return view, view.env.GamepadActionBarEditFrame
		end
		text(16, 14, 22, "Screen for assigning spells")
		text(16, 44, 13, "UI scale 0.71 at 1080p. A drawing, not a picture of the game. Fixed actions have a lock.", "#5a5d66")
		top = 76
		local w, h = 800, 740
		for i, one in ipairs({ { "bind", "left", nil, "A new spell, LT held. Real size" }, { "move", nil, 2, "Moving spells, second page. Real size" } }) do
			local x = 16 + (i - 1) * (w + 12)
			local view, edit = screen(one[1], one[2], one[3])
			panel(x, top, w, h)
			put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:rgba(0,0,0,.75);border-radius:8px'></div>", x, top, w, h)
			some(view, { edit.EditActionBarsInfoFrame, edit }, x + w / 2, top + 100, 1, { [edit.Background] = true })
			under(x, top + h - 26, w, one[4])
			check(view)
		end
		top = top + h + 12

		local view, edit = screen("move", "left")
		local unit = edit.PageUnit
		local function tile(x, y, width, height, list, words, times, shift)
			panel(x, y, width, height)
			put("<div style='left:%dpx;top:%dpx;width:%dpx;height:%dpx;background:rgba(0,0,0,.75);border-radius:8px'></div>", x, y, width, height)
			some(view, list, x + width / 2 + (shift or 0), y + height / 2 - 12, times)
			under(x, y + height - 28, width, words)
		end
		local bars = unit.actionBars
		tile(16, top, 500, 330, { bars.topBar.Right.ActionButton1, bars.topBar.Right }, "Fixed actions, three times as large", 3, -90)
		tile(528, top, 600, 330, { bars.leftBar }, "Chosen cluster, twice as large", 2)
		tile(1140, top, 488, 159, { unit.PageTracker }, "Pages, 1.5 times as large", 1.5, 80)
		view = screen("move", "both", nil, "Shapes")
		unit = view.env.GamepadActionBarEditFrame.PageUnit
		tile(1140, top + 171, 488, 159, { unit.PageTracker }, "Pages, PlayStation controller", 1.5, 80)
		check(view)
		top, widest = top + 330 + 16, 2 * w + 44
	end

	if set.view == "assign" then assign() else wheels() end

	local here = io.popen("cd"):read("*l"):gsub("\\", "/"):gsub(" ", "%%20")
	local fonts = "file:///" .. here .. "/Media/Fonts/"
	local file = assert(io.open(out, "wb"))
	file:write((([[<!doctype html><meta charset=utf-8><style>
@font-face{font-family:R;font-weight:400;src:url(FONTSRoboto-Regular.ttf)}@font-face{font-family:R;font-weight:500;src:url(FONTSRoboto-Medium.ttf)}
@font-face{font-family:I;src:url(FONTSIcons-Outlined.ttf)}@font-face{font-family:F;src:url(FONTSIcons-Filled.ttf)}
html{background:#fff}body{margin:0}div{position:absolute;box-sizing:border-box;white-space:pre}.c{display:flex;width:100%;height:100%}
</style><div style="left:0;top:0;width:WIDTHpx;height:TOPpx">]]):gsub("FONTS", function() return fonts end):gsub("WIDTH", tostring(widest)):gsub("TOP", tostring(top))))
	file:write(table.concat(html, "\n"), "</div>")
	file:close()
	-- The size of the page, for a picture of all of it.
	print(math.ceil(widest) .. " " .. math.ceil(top))
end
