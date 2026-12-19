-- Kaufzeiten: Heatmap (vereinfachte Version)
local _, DH = ...
local W = DH.W
local K = {}
DH.Kaufzeiten = K

function K:Build()
	if K.frame then return end
	local f = CreateFrame("Frame", "DiamantenHaendeKaufzeitenFrame", UIParent, "BackdropTemplate")
	K.frame = f
	f:SetSize(400, 300)
	f:SetFrameStrata("DIALOG")
	W.Backdrop(f)
	f:Hide()
	
	local title = W.Text(f, "GameFontNormalLarge", "|cff00ff96Kaufzeiten|r", "CENTER")
	title:SetPoint("TOP", 0, -10)
	
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	
	local info = W.Text(f, "GameFontHighlight", "", "CENTER")
	info:SetPoint("CENTER")
	K.info = info
	
	table.insert(UISpecialFrames, "DiamantenHaendeKaufzeitenFrame")
end

function K:Refresh()
	if not K.frame or not K.frame:IsShown() then return end
	local n, cells, since = DH.TimeStats:Totals()
	K.info:SetText(string.format("Messpunkte: %d\nStunden mit Daten: %d/168", n, cells))
end

function K:Toggle()
	K:Build()
	if K.frame:IsShown() then
		K.frame:Hide()
	else
		K.frame:Show()
		K:Refresh()
	end
end

DH:Listen("TIMES_UPDATED", function() K:Refresh() end)
