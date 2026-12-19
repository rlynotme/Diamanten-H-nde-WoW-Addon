-- Affenfaust: großer Bestätigungsknopf
local _, DH = ...
local W = DH.W
local F = {}
DH.Faust = F

function F:Build()
	if F.frame then return end
	local holder = CreateFrame("Frame", "DiamantenHaendeFaustFrame", UIParent, "BackdropTemplate")
	F.frame = holder
	holder:SetSize(260, 150)
	holder:SetFrameStrata("HIGH")
	W.Backdrop(holder)
	holder:Hide()
	
	local b = CreateFrame("Button", nil, holder, "BackdropTemplate")
	F.button = b
	b:SetPoint("TOPLEFT", 4, -21)
	b:SetPoint("BOTTOMRIGHT", -4, 4)
	W.Backdrop(b, { 0, 0, 0, 1 }, { 0, 1, 0.59, 1 })
	
	F.label = W.Text(b, "GameFontNormal", "", "CENTER")
	F.label:SetPoint("CENTER")
	
	b:RegisterForClicks("AnyDown")
	b:SetScript("OnClick", function() DH.Buyer:Click() end)
	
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
		if not F.frame:IsShown() then F.frame:Show() end
		F:Refresh()
	elseif F.frame then
		F.frame:Hide()
	end
end

function F:Refresh()
	if not F.frame or not F.frame:IsShown() then return end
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
