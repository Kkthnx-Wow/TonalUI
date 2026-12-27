return function(open, client)
	local w = client.weaver
	local function start(set)
		w.state.layers = { { "A", "The Barrens" }, { "B", "The Barrens", 0 }, { "C", "The Barrens", 4 }, { "D", "Durotar", 12 } }
		for key, value in pairs(set or {}) do w.state[key] = value end
		w.lw.miniBarInit(); w.lw.minimapInit()
		w.panel()
		client.env.LayerWeaverPanel:ClearAllPoints(); client.env.LayerWeaverPanel:SetPoint("CENTER", -40, 40)
		w.refresh()
	end
	function open.layerweaver() start() end
	function open.layerweaverasking() start({ role = "stop", left = 2, host = "paused", why = "in combat", notice = "Asking for another layer. 3 hosts heard." }) end
	-- Without the window: the small bar in one of its states, and the minimap button.
	function open.layerweaverbar() start({ role = "leave", left = 0, resetIn = 1500 }); client.env.LayerWeaverPanel:Hide(); w.refresh() end
	-- More layers than fit, as long texts as there are.
	function open.layerweavermany()
		start({ notice = "Asking for another layer.\nTwo hosts answered, one of them is full and the other is far away." })
		local list = {}
		for i = 1, 9 do list[i] = { ("ABCDEFGHI"):sub(i, i), i > 6 and "Stranglethorn Vale" or "The Barrens", i * 3 } end
		w.state.layers = list; w.refresh()
		for _, c in ipairs(client.env.LayerWeaverPanel._layers.children) do if c.Track then c:Show() end end
	end
	function open.layerweaveroptions() start(); client:click(client.env.LayerWeaverPanel._tabOptions) end
end
