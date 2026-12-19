-- DiamantenHände UI - Schritt 1: Nur ein einfaches Fenster
local _, DH = ...
local UI = {}
DH.UI = UI

local frame = nil

function UI:Build()
	if frame then return end
	
	frame = CreateFrame("Frame", "DHFrame", UIParent)
	frame:SetSize(300, 200)
	frame:SetPoint("CENTER")
	frame:Hide()
	
	local bg = frame:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.1, 0.1, 0.1, 0.9)
	
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	text:SetPoint("CENTER")
	text:SetText("DiamantenHände\nFunktioniert!")
	
	DH:Print("UI gebaut.")
end

function UI:Toggle()
	UI:Build()
	if frame:IsShown() then
		frame:Hide()
	else
		frame:Show()
	end
end

DH:Print("UI geladen.")
