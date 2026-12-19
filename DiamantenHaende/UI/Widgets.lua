-- DiamantenHände UI Widgets - einfache Bausteine
local _, DH = ...
local W = {}
DH.W = W

function W.Text(parent, font, text, justify)
	local ok, fs = pcall(parent.CreateFontString, parent, nil, "OVERLAY", font or "GameFontHighlight")
	if not ok or not fs then return nil end
	fs:SetJustifyH(justify or "LEFT")
	if text then fs:SetText(text) end
	return fs
end

function W.Button(parent, text, w, h, onClick)
	local ok, btn = pcall(CreateFrame, "Button", nil, parent)
	if not ok or not btn then return nil end
	
	btn:SetSize(w or 100, h or 24)
	
	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.13, 0.18, 1)
	btn._bg = bg
	
	local border = btn:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	btn._border = border
	
	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	if label then
		label:SetPoint("CENTER")
		label:SetText(text)
		btn._label = label
	end
	
	function btn:SetLabel(t) if self._label then self._label:SetText(t) end end
	function btn:SetEnabled(e)
		btn:SetEnabled(e)
		if self._bg then
			if e then self._bg:SetColorTexture(0.1, 0.13, 0.18, 1)
			else self._bg:SetColorTexture(0.05, 0.05, 0.05, 1) end
		end
	end
	
	if onClick then btn:SetScript("OnClick", onClick) end
	return btn
end

function W.Panel(parent, w, h)
	local ok, f = pcall(CreateFrame, "Frame", nil, parent)
	if not ok or not f then return nil end
	
	f:SetSize(w or 200, h or 100)
	
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	f._bg = bg
	
	local border = f:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	return f
end

DH:Print("Widgets geladen.")
