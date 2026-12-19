-- DiamantenHände UI - einfache, robuste Version
local _, DH = ...
local UI = {}
DH.UI = UI

local frame = nil
local statusText = nil
local listFrame = nil

local function CreateLabel(parent, text, point, relativeTo, relativePoint, offsetX, offsetY)
	local ok, fs = pcall(parent.CreateFontString, parent, nil, "OVERLAY", "GameFontHighlight")
	if not ok or not fs then return nil end
	if text then fs:SetText(text) end
	if point and relativeTo then
		fs:SetPoint(point, relativeTo, relativePoint, offsetX or 0, offsetY or 0)
	else
		fs:SetPoint("CENTER")
	end
	return fs
end

local function CreateButton(parent, text, width, height, point, relativeTo, relativePoint, offsetX, offsetY, onClick)
	local ok, btn = pcall(CreateFrame, "Button", nil, parent)
	if not ok or not btn then return nil end
	
	btn:SetSize(width or 100, height or 24)
	if point and relativeTo then
		btn:SetPoint(point, relativeTo, relativePoint, offsetX or 0, offsetY or 0)
	end
	
	-- Hintergrund
	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.13, 0.18, 1)
	
	-- Rand
	local border = btn:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	-- Label
	local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	if label then
		label:SetPoint("CENTER")
		label:SetText(text)
	end
	
	if onClick then
		btn:SetScript("OnClick", onClick)
	end
	
	return btn, label, bg, border
end

function UI:Build()
	if frame then return end
	
	DH:Print("UI:Build wird aufgerufen...")
	
	local ok, f = pcall(CreateFrame, "Frame", "DiamantenHaendeFrame", UIParent)
	if not ok or not f then
		DH:Print("FEHLER: Frame konnte nicht erstellt werden!")
		return
	end
	
	frame = f
	f:SetSize(400, 300)
	f:SetFrameStrata("HIGH")
	f:SetPoint("CENTER")
	f:EnableMouse(true)
	f:SetMovable(true)
	f:Hide()
	
	-- Titel-Leiste zum Verschieben
	local titleBg = f:CreateTexture(nil, "BACKGROUND")
	titleBg:SetPoint("TOPLEFT", 0, 0)
	titleBg:SetPoint("TOPRIGHT", 0, 0)
	titleBg:SetHeight(30)
	titleBg:SetColorTexture(0, 0.25, 0.15, 0.8)
	
	local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("LEFT", 8, 0)
	title:SetPoint("TOP", titleBg, "TOP", 0, -4)
	title:SetText("|cff00ff96Diamanten|r|cff66ccffHände|r")
	
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	
	-- Haupt-Hintergrund
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("TOPLEFT", 0, -30)
	bg:SetPoint("BOTTOMRIGHT", 0, 0)
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	
	-- Rand
	local border = f:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	-- Schließen-Button
	local closeBtn, _, _, _ = CreateButton(f, "X", 24, 24, "TOPRIGHT", f, "TOPRIGHT", -4, -4, function()
		f:Hide()
	end)
	
	-- Status-Text
	statusText = CreateLabel(f, "Bereit. Öffne das Auktionshaus.", "TOP", f, "TOP", 0, -40)
	
	-- Vollscan-Button
	local btnFull, lblFull = CreateButton(f, "Vollscan", 100, 28, "TOPLEFT", f, "TOPLEFT", 10, -70, function()
		DH:Print("Vollscan gestartet (Demo).")
		if statusText then statusText:SetText("Vollscan läuft...") end
	end)
	
	-- Schnellscan-Button
	local btnQuick, lblQuick = CreateButton(f, "Schnellscan", 100, 28, "LEFT", btnFull, "RIGHT", 10, 0, function()
		DH:Print("Schnellscan gestartet (Demo).")
		if statusText then statusText:SetText("Schnellscan läuft...") end
	end)
	
	-- Info-Text
	local infoText = CreateLabel(f,
		"DiamantenHände v" .. DH.version .. "\n\n" ..
		"Kaufe im AH unter Händlerpreis\n" ..
		"und verkaufe beim Händler mit Gain.\n\n" ..
		"/dh show = Fenster öffnen\n" ..
		"/dh hide = Fenster schließen\n" ..
		"/dh debug = Diagnose",
		"TOP", f, "TOP", 0, -120)
	if infoText then
		infoText:SetJustifyH("CENTER")
		infoText:SetWidth(360)
	end
	
	-- Liste (leer)
	listFrame = CreateFrame("Frame", nil, f)
	listFrame:SetPoint("TOPLEFT", 10, -200)
	listFrame:SetPoint("BOTTOMRIGHT", -10, 10)
	
	local listBg = listFrame:CreateTexture(nil, "BACKGROUND")
	listBg:SetAllPoints()
	listBg:SetColorTexture(0.02, 0.03, 0.05, 0.9)
	
	local emptyText = listFrame:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	emptyText:SetPoint("CENTER")
	emptyText:SetText("Keine Deals vorhanden.\nStarte einen Scan.")
	
	DH:Print("UI:Build erfolgreich abgeschlossen.")
end

function UI:Show()
	UI:Build()
	if frame then
		frame:Show()
		DH:Print("Fenster geöffnet.")
	end
end

function UI:Hide()
	if frame then
		frame:Hide()
		DH:Print("Fenster geschlossen.")
	end
end

function UI:Toggle()
	UI:Build()
	if frame then
		if frame:IsShown() then
			frame:Hide()
		else
			frame:Show()
		end
	end
end

function UI:Refresh()
	if not frame or not frame:IsShown() then return end
	if statusText then
		statusText:SetText("AH offen: " .. tostring(DH.ahOpen) .. " | Deals: 0")
	end
end

-- Event-Handler
DH:Listen("AH_OPEN", function()
	DH:Print("AH geöffnet.")
	UI:Build()
	if frame then frame:Show() end
end)

DH:Listen("AH_CLOSE", function()
	if frame then frame:Hide() end
end)

DH:Listen("REFRESH", function() UI:Refresh() end)

DH:Print("UI geladen.")
