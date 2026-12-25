-- The stand-in client for Messages: whispers, the chat lock, sending.
-- client:whisper(name, text, { guid, gm, sent, line }) sends CHAT_MSG_WHISPER (or _INFORM).
-- client:bnWhisper(accountID, text, sent). client.battleTags[accountID] = "Name#1234".
-- client:lockChat(on) turns the game's chat lock on and off. client.lines[lineID] = { text, name, guid }
-- is what GetChatLineText and its siblings read back after a lock. client.said lists what was sent.
return function(Fake, client, env)
	env.Enum.AddOnRestrictionType = { Chat = 2 }
	env.Enum.AddOnRestrictionState = { Inactive = 0, Activating = 1, Active = 2 }
	env.Constants = env.Constants or {}
	env.Constants.CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " }
	client.chatLock, client.lines, client.said, client.flashed, client.battleTags = false, {}, {}, 0, {}
	client.serverTime = 1766300000
	env.GetServerTime = function() return client.serverTime end
	env.C_RestrictedActions = { GetAddOnRestrictionState = function() return client.chatLock and 2 or 0 end }
	env.C_ChatInfo = env.C_ChatInfo or {}
	env.C_ChatInfo.InChatMessagingLockdown = function() return client.chatLock end
	env.C_ChatInfo.GetChatLineText = function(id) return client.lines[id] and client.lines[id].text end
	env.C_ChatInfo.GetChatLineSenderName = function(id) return client.lines[id] and client.lines[id].name end
	env.C_ChatInfo.GetChatLineSenderGUID = function(id) return client.lines[id] and client.lines[id].guid end
	env.C_ChatInfo.SendChatMessage = function(text, kind, _, target)
		client.said[#client.said + 1] = { text = text, kind = kind, target = target }
	end
	env.FlashClientIcon = function() client.flashed = client.flashed + 1 end
	-- client.fullNames[guid]: the first name and surname of that character.
	client.fullNames = {}
	env.GetPlayerInfoByGUID = function(guid) return nil, guid and guid:match("^Player%-(%u+)"), nil, nil, nil, client.fullNames[guid] end
	-- client.group: how many of party1 to party4 there are, set as units.
	env.IsInRaid = env.IsInRaid or function() return false end
	env.GetNumSubgroupMembers = env.GetNumSubgroupMembers or function() return type(client.group) == "number" and client.group or client.group == "party" and env.GetNumGroupMembers() - 1 or 0 end
	env.GetNumGroupMembers = env.GetNumGroupMembers or function() return client.group and client.group + 1 or 0 end
	env.GetUnitName = env.GetUnitName or function(unit) return (env.UnitName(unit)) end
	env.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
	env.ChatFrameConstants = env.ChatFrameConstants or { WhisperSoundAlertCooldown = 300 }
	env.SOUNDKIT = env.SOUNDKIT or {}
	env.SOUNDKIT.TELL_MESSAGE = 3081
	env.SOUNDKIT.UI_BNET_TOAST = 18019
	client.rings = {}
	env.PlaySound = env.PlaySound or function(kit) client.rings[#client.rings + 1] = kit end
	env.PlaySoundFile = function(file) client.rings[#client.rings + 1] = file; return true end
	-- The game has Lua's time and date.
	env.time, env.date = env.time or os.time, env.date or os.date
	env.FormatShortDate = env.FormatShortDate or function(d, m, y) return ("%d/%d/%02d"):format(d, m, y) end
	env.GameTime_GetFormattedTime = env.GameTime_GetFormattedTime or function(h, m) return ("%02d:%02d"):format(h, m) end
	env.ItemRefTooltip = env.ItemRefTooltip or env.GameTooltip
	env.UnitGUID = env.UnitGUID or function() return "Player-MAGE-0001" end

	local nextLine = 100
	function client:whisper(name, text, extra)
		extra = extra or {}
		nextLine = nextLine + 1
		local line = extra.line or nextLine
		local guid = extra.guid or ("Player-WARRIOR-" .. line)
		self.lines[line] = { text = Fake.reveal and Fake.reveal(text) or text, name = name, guid = guid }
		self:event(extra.sent and "CHAT_MSG_WHISPER_INFORM" or "CHAT_MSG_WHISPER", text, name, "", "", name, extra.gm and "GM" or "", 0, 0, "", 0, line, guid, 0)
	end
	function client:bnWhisper(account, text, sent)
		nextLine = nextLine + 1
		self:event(sent and "CHAT_MSG_BN_WHISPER_INFORM" or "CHAT_MSG_BN_WHISPER", text, "|Kq1|k", "", "", "", "", 0, 0, "", 0, nextLine, "", account)
	end
	function client:lockChat(on)
		self.chatLock = on
		self:event("ADDON_RESTRICTION_STATE_CHANGED", 2, on and 2 or 0)
		self:settle()
	end
	env.C_BattleNet.GetAccountInfoByID = function(id)
		local tag = client.battleTags[id]
		return tag and { battleTag = tag, bnetAccountID = id, accountName = "|Kq" .. id .. "|k" }
	end
	env.C_BattleNet.SendWhisper = function(id, text)
		client.said[#client.said + 1] = { text = text, kind = "BN", target = id }
		return true
	end
end
