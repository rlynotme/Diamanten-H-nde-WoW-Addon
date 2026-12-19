-- DiamantenHände Panel - Wird neben dem Auktionshaus angezeigt
local _, DH = ...
local W = DH.W

local panel = nil

local function EnsurePanel()
	if panel then return panel end
	
	if not AuctionHouseFrame then return nil end
	
	panel = W.Panel(UIParent, 180, 140)
	if not panel then return nil end
	
	panel:SetName("DHPanel")
	panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 10, -50)
	
	-- Titel
	local title = W.Text(panel, "GameFontNormalLarge", "|cff00ff96Diamanten|r|cff66ccffHände|r", "CENTER")
	if title then title:SetPoint("TOP", 0, -6) end
	
	-- Status
	local status = W.Text(panel, "GameFontHighlightSmall", "AH aktiv", "CENTER")
	if status then 
		status:SetPoint("TOP", 0, -28)
		panel._status = status
	end
	
	-- Vollscan-Button
	local btnFull = W.Button(panel, "Vollscan", 160, 26, function()
		DH.Scanner:StartFull()
	end)
	if btnFull then btnFull:SetPoint("TOP", 0, -45) end
	
	-- Schnellscan-Button
	local btnQuick = W.Button(panel, "Schnellscan", 160, 26, function()
		DH.Scanner:StartQuick()
	end)
	if btnQuick then btnQuick:SetPoint("TOP", btnFull, "BOTTOM", 0, -5) end
	
	-- Deals öffnen-Button
	local btnDeals = W.Button(panel, "Deals anzeigen", 160, 26, function()
		DH.UI:Toggle()
	end)
	if btnDeals then btnDeals:SetPoint("TOP", btnQuick, "BOTTOM", 0, -5) end
	
	return panel
end

-- Haupt-Update: Zeigt Panel an wenn AH offen ist
local f = CreateFrame("Frame")
f:SetScript("OnUpdate", function()
	if not AuctionHouseFrame then 
		if panel then panel:Hide() end
		return 
	end
	
	if AuctionHouseFrame:IsShown() then
		local p = EnsurePanel()
		if p then 
			p:Show()
			if p._status then
				local n = DH.Deals and #DH.Deals.list or 0
				p._status:SetText(string.format("%d Deals gefunden", n))
			end
		end
	else
		if panel then panel:Hide() end
	end
end)

DH:Print("Panel geladen.")
