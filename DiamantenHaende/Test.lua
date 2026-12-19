-- DiamantenHände Test - absolut minimal
DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH TestAddon geladen!|r")

SLASH_DHTEST1 = "/dhtest"
SlashCmdList["DHTEST"] = function(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH Test:|r Befehl empfangen: " .. tostring(msg))
end
