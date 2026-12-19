-- DiamantenHände - Funktioniert mit AuctionHouseFrame:IsShown()
DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r Laden...")

local panel = nil

local function EnsurePanel()
	if panel then return panel end
	
	panel = CreateFrame("Frame", "DHPanel", UIParent)
	panel:SetSize(220, 120)
	panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 10, -50)
	
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0.4, 0.2, 0.95)
	
	local border = panel:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -8)
	title:SetText("|cff00ff96Diamanten|r|cff66ccffHände|r")
	
	local info = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	info:SetPoint("CENTER", 0, -10)
	info:SetText("AH-Flipping aktiv\nVollscan bereit")
	
	return panel
end

-- Haupt-Update: Prüft ob AH offen ist
local f = CreateFrame("Frame")
f:SetScript("OnUpdate", function()
	if not AuctionHouseFrame then return end
	
	if AuctionHouseFrame:IsShown() then
		EnsurePanel():Show()
	else
		if panel then panel:Hide() end
	end
end)

DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r Geladen! Öffne das Auktionshaus.")
