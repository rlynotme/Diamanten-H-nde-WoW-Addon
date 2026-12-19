-- DiamantenHände Diagnostik
DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH Diagnostik:|r Starte...")

-- Prüfe verfügbare AH-Events und Frames
local function Check()
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r === Diagnostik ===")
	
	-- Prüfe AuctionHouseFrame
	if AuctionHouseFrame then
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r AuctionHouseFrame EXISTS! Sichtbar: " .. tostring(AuctionHouseFrame:IsShown()))
	else
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ffffDH:|r AuctionHouseFrame existiert NICHT")
	end
	
	-- Prüfe C_AuctionHouse
	if C_AuctionHouse then
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r C_AuctionHouse EXISTS!")
		if C_AuctionHouse.IsAuctionHouseOpen then
			local ok, result = pcall(C_AuctionHouse.IsAuctionHouseOpen)
			DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r IsAuctionHouseOpen: " .. tostring(result))
		else
			DEFAULT_CHAT_FRAME:AddMessage("|cff00ffffDH:|r IsAuctionHouseOpen Funktion fehlt")
		end
	else
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ffffDH:|r C_AuctionHouse existiert NICHT")
	end
	
	-- Prüfe bekannte Frame-Namen
	local names = {"AuctionHouseFrame", "AuctionFrame", "AHFrame", "AuctionHouse"}
	for _, n in ipairs(names) do
		if _G[n] then
			DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r Frame '" .. n .. "' existiert!")
		end
	end
	
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r === Ende Diagnostik ===")
end

-- Einmal beim Laden ausführen
Check()

-- Und alle 5 Sekunden wiederholen
local f = CreateFrame("Frame")
local t = 0
f:SetScript("OnUpdate", function(self, elapsed)
	t = t + elapsed
	if t >= 5 then
		t = 0
		Check()
	end
end)

-- Registriere alle möglichen AH-Events
local events = {
	"AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
	"AUCTION_HOUSE_OPENED", "AUCTION_HOUSE_CLOSED",
	"AUCTION_HOUSE_DISPLAY_MODE_CHANGED",
	"PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
}
local ef = CreateFrame("Frame")
for _, e in ipairs(events) do
	ef:RegisterEvent(e)
end
ef:SetScript("OnEvent", function(_, event)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH Event:|r " .. event)
	if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_OPENED" then
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r AH geöffnet! (Event: " .. event .. ")")
	end
end)

DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH Diagnostik:|r Fertig. Öffne das Auktionshaus und beobachte den Chat.")
