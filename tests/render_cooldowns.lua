return function(open, client)
	function open.cooldowns() client:cooldowns("Essential", 6); client:cooldowns("Utility", 5); client:cooldowns("BuffIcon", 4); client:cooldowns("BuffBar", 3); client:countdown(42) end
	function open.cooldownsettings() client:cooldownSettings("spells") end
	function open.cooldownbars() client:cooldownSettings("auras") end
	function open.cooldownsearch() client:cooldownSettings("spells", "Renew") end
	function open.cooldowngroup() client:cooldownSettings("groupBuffs") end
	function open.cooldownalert() client:cooldownSettings("spells"); client.env.CooldownViewerSettingsEditAlert:Show() end
	function open.cooldownvisual() client.env.GroupBuffFilterEditVisualAlert:Show() end
	function open.cooldownname() client.env.CooldownViewerLayoutDialog:Show() end
	function open.cooldownimport() client.env.CooldownViewerImportLayoutDialog:Show() end
end
