-- AffenBörse: Gewinn-Chart (vereinfachte Version)
local _, DH = ...
local W = DH.W
local Bo = {}
DH.Boerse = Bo

function Bo:Build()
	if Bo.frame then return end
	local f = CreateFrame("Frame", "DiamantenHaendeBoerseFrame", UIParent, "BackdropTemplate")
	Bo.frame = f
	f:SetSize(400, 300)
	f:SetFrameStrata("DIALOG")
	W.Backdrop(f)
	f:Hide()
	
	local title = W.Text(f, "GameFontNormalLarge", "|cff00ff96AffenBörse|r", "CENTER")
	title:SetPoint("TOP", 0, -10)
	
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 2, 2)
	
	local stats = W.Text(f, "GameFontHighlight", "", "CENTER")
	stats:SetPoint("CENTER")
	Bo.stats = stats
	
	table.insert(UISpecialFrames, "DiamantenHaendeBoerseFrame")
end

function Bo:Refresh()
	if not Bo.frame or not Bo.frame:IsShown() then return end
	local st = DH.Ledger:Stats(86400)
	Bo.stats:SetText(string.format("Gewinn 24h: %s\nROI: %s\nVerkäufe: %d",
		DH:ColorMoney(st.profit, true),
		st.roi and DH:ColorPct(st.roi) or "–",
		st.sells))
end

function Bo:Toggle()
	Bo:Build()
	if Bo.frame:IsShown() then
		Bo.frame:Hide()
	else
		Bo.frame:Show()
		Bo:Refresh()
	end
end

DH:Listen("LEDGER_UPDATED", function() Bo:Refresh() end)
