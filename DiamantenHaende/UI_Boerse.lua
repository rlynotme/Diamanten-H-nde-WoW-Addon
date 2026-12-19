-- AffenBörse: Gewinn-Chart (robuste Version)
local _, DH = ...
local W = DH.W
local Bo = {}
DH.Boerse = Bo

function Bo:Build()
	if Bo.frame then return end
	
	local ok, f = pcall(CreateFrame, "Frame", "DiamantenHaendeBoerseFrame", UIParent)
	if not ok or not f then return end
	
	Bo.frame = f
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
	
	local title = W.Text(f, "GameFontNormalLarge", "|cff00ff96AffenBörse|r", "CENTER")
	if title then title:SetPoint("TOP", 0, -10) end
	
	local close = W.Button(f, "X", 30, 20, "danger")
	if close then
		close:SetPoint("TOPRIGHT", -4, -4)
		close:SetScript("OnClick", function() f:Hide() end)
	end
	
	local stats = W.Text(f, "GameFontHighlight", "", "CENTER")
	if stats then
		stats:SetPoint("CENTER")
		Bo.stats = stats
	end
	
	table.insert(UISpecialFrames, "DiamantenHaendeBoerseFrame")
end

function Bo:Refresh()
	if not Bo.frame or not Bo.frame:IsShown() then return end
	if not Bo.stats then return end
	local st = DH.Ledger:Stats(86400)
	Bo.stats:SetText(string.format("Gewinn 24h: %s\nROI: %s\nVerkäufe: %d",
		DH:ColorMoney(st.profit, true),
		st.roi and DH:ColorPct(st.roi) or "–",
		st.sells))
end

function Bo:Toggle()
	Bo:Build()
	if Bo.frame then
		if Bo.frame:IsShown() then
			Bo.frame:Hide()
		else
			Bo.frame:Show()
			Bo:Refresh()
		end
	end
end

DH:Listen("LEDGER_UPDATED", function() Bo:Refresh() end)
