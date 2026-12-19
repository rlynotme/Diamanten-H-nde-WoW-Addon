-- DiamantenHände Core - Schritt 1: Nur das Notwendigste
local addonName, DH = ...
DH.name = addonName

-- Einfaches Print
DH:Print = function(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r " .. tostring(msg))
end

-- Event-System ganz einfach
DH._handlers = {}
function DH:On(event, func)
	DH._handlers[event] = DH._handlers[event] or {}
	table.insert(DH._handlers[event], func)
end
function DH:Fire(event, ...)
	if DH._handlers[event] then
		for _, f in ipairs(DH._handlers[event]) do
			f(...)
		end
	end
end

-- Slash-Command
SLASH_DH1 = "/dh"
SlashCmdList["DH"] = function(msg)
	DH:Print("Befehl: /dh " .. tostring(msg))
	if DH.UI and DH.UI.Toggle then
		DH.UI:Toggle()
	end
end

DH:Print("Core geladen.")
