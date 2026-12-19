-- Affenfaust: großer Bestätigungsknopf (robuste Version)
local _, DH = ...
local W = DH.W
local F = {}
DH.Faust = F

function F:Build()
	if F.frame then return end
	
	local ok, holder = pcall(CreateFrame, "Frame", "DiamantenHaendeFaustFrame", UIParent)
	if not ok or not holder then return end
	
	F.frame = holder
	holder:SetSize(260, 150)
	holder:SetFrameStrata("HIGH")
	holder:Hide()
	
	-- Hintergrund
	local bg = holder:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	
	local border = holder:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	local b = W.Button(holder, "", 250, 140, "primary")
	if b then
		F.button = b
		b:SetPoint("CENTER")
		
		F.label = W.Text(b, "GameFontNormal", "", "CENTER")
		if F.label then
			F.label:SetPoint("CENTER")
		end
		
		b:RegisterForClicks("AnyDown")
		b:SetScript("OnClick", function() DH.Buyer:Click() end)
	end
	
	F:Place()
end

function F:Place()
	local f = F.frame
	if not f then return end
	f:ClearAllPoints()
	f:SetPoint("CENTER", 0, -200)
end

function F:Update()
	local want = DH.settings.faust and DH.ahOpen
	if want then
		F:Build()
		if F.frame and not F.frame:IsShown() then F.frame:Show() end
		F:Refresh()
	elseif F.frame then
		F.frame:Hide()
	end
end

function F:Refresh()
	if not F.frame or not F.frame:IsShown() then return end
	if not F.label then return end
	local text, enabled = DH.Buyer:ActionText()
	F.label:SetText(text or "")
	if enabled then
		F.label:SetTextColor(0.4, 1, 0.7)
	else
		F.label:SetTextColor(0.7, 0.7, 0.7)
	end
end

DH:Listen("AH_OPEN", function() F:Update() end)
DH:Listen("AH_CLOSE", function() F:Update() end)
DH:Listen("REFRESH", function() F:Refresh() end)
