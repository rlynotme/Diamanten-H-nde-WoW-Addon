-- Affen-Werkbank: Handwerksrechner (robuste Version)
local _, DH = ...
local W = DH.W
local Wb = {}
DH.Werkbank = Wb

function Wb:Build()
	if Wb.frame then return end
	
	local ok, f = pcall(CreateFrame, "Frame", "DiamantenHaendeWerkbankFrame", UIParent)
	if not ok or not f then return end
	
	Wb.frame = f
	f:SetSize(500, 400)
	f:SetFrameStrata("DIALOG")
	f:Hide()
	
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	
	local border = f:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	local title = W.Text(f, "GameFontNormalLarge", "|cff00ff96Affen-Werkbank|r", "CENTER")
	if title then title:SetPoint("TOP", 0, -10) end
	
	local close = W.Button(f, "X", 30, 20, "danger")
	if close then
		close:SetPoint("TOPRIGHT", -4, -4)
		close:SetScript("OnClick", function() f:Hide() end)
	end
	
	local info = W.Text(f, "GameFontHighlight", "", "CENTER")
	if info then
		info:SetPoint("CENTER")
		Wb.info = info
	end
	
	table.insert(UISpecialFrames, "DiamantenHaendeWerkbankFrame")
end

function Wb:Refresh()
	if not Wb.frame or not Wb.frame:IsShown() then return end
	if not Wb.info then return end
	local list = DH.Crafting:List("all", false, "profit")
	Wb.info:SetText(string.format("Rezepte: %d", #list))
end

function Wb:Toggle()
	Wb:Build()
	if Wb.frame then
		if Wb.frame:IsShown() then
			Wb.frame:Hide()
		else
			Wb.frame:Show()
			Wb:Refresh()
		end
	end
end

DH:Listen("CRAFT_UPDATED", function() Wb:Refresh() end)
DH:Listen("DEALS_UPDATED", function() Wb:Refresh() end)
