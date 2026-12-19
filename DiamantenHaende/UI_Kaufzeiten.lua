-- Kaufzeiten: Heatmap (robuste Version)
local _, DH = ...
local W = DH.W
local K = {}
DH.Kaufzeiten = K

function K:Build()
	if K.frame then return end
	
	local ok, f = pcall(CreateFrame, "Frame", "DiamantenHaendeKaufzeitenFrame", UIParent)
	if not ok or not f then return end
	
	K.frame = f
	f:SetSize(400, 300)
	f:SetFrameStrata("DIALOG")
	f:Hide()
	
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	
	local border = f:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	local title = W.Text(f, "GameFontNormalLarge", "|cff00ff96Kaufzeiten|r", "CENTER")
	if title then title:SetPoint("TOP", 0, -10) end
	
	local close = W.Button(f, "X", 30, 20, "danger")
	if close then
		close:SetPoint("TOPRIGHT", -4, -4)
		close:SetScript("OnClick", function() f:Hide() end)
	end
	
	local info = W.Text(f, "GameFontHighlight", "", "CENTER")
	if info then
		info:SetPoint("CENTER")
		K.info = info
	end
	
	table.insert(UISpecialFrames, "DiamantenHaendeKaufzeitenFrame")
end

function K:Refresh()
	if not K.frame or not K.frame:IsShown() then return end
	if not K.info then return end
	local n, cells, since = DH.TimeStats:Totals()
	K.info:SetText(string.format("Messpunkte: %d\nStunden mit Daten: %d/168", n, cells))
end

function K:Toggle()
	K:Build()
	if K.frame then
		if K.frame:IsShown() then
			K.frame:Hide()
		else
			K.frame:Show()
			K:Refresh()
		end
	end
end

DH:Listen("TIMES_UPDATED", function() K:Refresh() end)
