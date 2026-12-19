-- Affen-Werkbank: Handwerksrechner (vereinfachte Version)
local _, DH = ...
local W = DH.W
local Wb = {}
DH.Werkbank = Wb

function Wb:Build()
	if Wb.frame then return end
	local f = CreateFrame("Frame", "DiamantenHaendeWerkbankFrame", UIParent, "BackdropTemplate")
	Wb.frame = f
	f:SetSize(500, 400)
	f:SetFrameStrata("DIALOG")
	W.Backdrop(f)
	f:Hide()
	
	local title = W.Text(f, "GameFontNormalLarge", "|cff00ff96Affen-Werkbank|r", "CENTER")
	title:SetPoint("TOP", 0, -10)
	
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	
	local info = W.Text(f, "GameFontHighlight", "", "CENTER")
	info:SetPoint("CENTER")
	Wb.info = info
	
	table.insert(UISpecialFrames, "DiamantenHaendeWerkbankFrame")
end

function Wb:Refresh()
	if not Wb.frame or not Wb.frame:IsShown() then return end
	local list = DH.Crafting:List("all", false, "profit")
	Wb.info:SetText(string.format("Rezepte: %d\nMit Gewinn: %d", #list, #list))
end

function Wb:Toggle()
	Wb:Build()
	if Wb.frame:IsShown() then
		Wb.frame:Hide()
	else
		Wb.frame:Show()
		Wb:Refresh()
	end
end

DH:Listen("CRAFT_UPDATED", function() Wb:Refresh() end)
DH:Listen("DEALS_UPDATED", function() Wb:Refresh() end)
