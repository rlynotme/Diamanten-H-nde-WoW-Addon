-- DiamantenHände - Funktionierende Basis + Panel neben AH
DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r Version 2.1 geladen")

local panel = nil

local function EnsurePanel()
	if panel then return panel end
	if not AuctionHouseFrame then return nil end
	
	panel = CreateFrame("Frame", "DHPanel", UIParent)
	panel:SetSize(180, 140)
	panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 10, -50)
	
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0.4, 0.2, 0.95)
	
	local border = panel:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOP", 0, -6)
	title:SetText("|cff00ff96Diamanten|r|cff66ccffHände|r")
	
	local status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("TOP", 0, -28)
	status:SetText("AH aktiv")
	panel._status = status
	
	-- Vollscan Button
	local btnFull = CreateFrame("Button", nil, panel)
	btnFull:SetSize(160, 26)
	btnFull:SetPoint("TOP", 0, -45)
	local bg2 = btnFull:CreateTexture(nil, "BACKGROUND")
	bg2:SetAllPoints()
	bg2:SetColorTexture(0.1, 0.13, 0.18, 1)
	local lbl = btnFull:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	lbl:SetPoint("CENTER")
	lbl:SetText("Vollscan")
	btnFull:SetScript("OnClick", function()
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r Vollscan gestartet...")
		if C_AuctionHouse and C_AuctionHouse.ReplicateItems then
			C_AuctionHouse.ReplicateItems()
		end
	end)
	
	-- Schnellscan Button
	local btnQuick = CreateFrame("Button", nil, panel)
	btnQuick:SetSize(160, 26)
	btnQuick:SetPoint("TOP", btnFull, "BOTTOM", 0, -5)
	local bg3 = btnQuick:CreateTexture(nil, "BACKGROUND")
	bg3:SetAllPoints()
	bg3:SetColorTexture(0.1, 0.13, 0.18, 1)
	local lbl2 = btnQuick:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	lbl2:SetPoint("CENTER")
	lbl2:SetText("Schnellscan")
	btnQuick:SetScript("OnClick", function()
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r Schnellscan gestartet...")
	end)
	
	return panel
end

-- Update-Loop: Panel anzeigen wenn AH offen
local f = CreateFrame("Frame")
f:SetScript("OnUpdate", function()
	if not AuctionHouseFrame then
		if panel then panel:Hide() end
		return
	end
	if AuctionHouseFrame:IsShown() then
		local p = EnsurePanel()
		if p then p:Show() end
	else
		if panel then panel:Hide() end
	end
end)

DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r Panel bereit. Öffne AH.")
