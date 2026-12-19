-- DiamantenHände - Einfache Version für Auktionshaus
-- Zeigt ein Fenster an wenn das Auktionshaus geöffnet wird

DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r Addon geladen!")

local frame = nil

local function ShowPanel()
	if frame then
		frame:Show()
		return
	end
	
	frame = CreateFrame("Frame", "DHPanel", UIParent)
	frame:SetSize(200, 100)
	frame:SetPoint("CENTER")
	
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0.5, 0.3, 0.9)
	
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	text:SetPoint("CENTER")
	text:SetText("DiamantenHände\nAH Modus aktiv")
	
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r Fenster angezeigt!")
end

local function HidePanel()
	if frame then frame:Hide() end
end

-- AH öffnen/schließen über Events
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("AUCTION_HOUSE_SHOW")
eventFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
eventFrame:SetScript("OnEvent", function(_, event)
	if event == "AUCTION_HOUSE_SHOW" then
		ShowPanel()
	elseif event == "AUCTION_HOUSE_CLOSED" then
		HidePanel()
	end
end)

-- Fallback: Prüfe alle 2 Sekunden ob AH offen ist
local checkFrame = CreateFrame("Frame")
local timer = 0
checkFrame:SetScript("OnUpdate", function(self, elapsed)
	timer = timer + elapsed
	if timer < 2 then return end
	timer = 0
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
		ShowPanel()
	else
		HidePanel()
	end
end)
