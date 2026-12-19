-- DiamantenHände MainUI - Hauptfenster mit Deals-Liste
local _, DH = ...
local W = DH.W
local UI = {}
DH.UI = UI

local frame = nil
local listFrame = nil
local rows = {}
local statusText = nil
local summaryText = nil

local MAX_ROWS = 15
local ROW_H = 20

function UI:Build()
	if frame then return end
	
	frame = W.Panel(UIParent, 500, 400)
	if not frame then 
		DH:Print("FEHLER: Hauptfenster konnte nicht erstellt werden!")
		return 
	end
	frame:SetName("DHMainFrame")
	frame:SetPoint("CENTER")
	frame:Hide()
	
	-- Titel
	local title = W.Text(frame, "GameFontNormalLarge", "|cff00ff96Diamanten|r|cff66ccffHände|r", "CENTER")
	if title then title:SetPoint("TOP", 0, -8) end
	
	-- Status
	statusText = W.Text(frame, "GameFontHighlightSmall", "", "CENTER")
	if statusText then statusText:SetPoint("TOP", 0, -30) end
	
	-- Buttons
	local btnFull = W.Button(frame, "Vollscan", 90, 26, function() DH.Scanner:StartFull() end)
	if btnFull then btnFull:SetPoint("TOPLEFT", 10, -50) end
	
	local btnQuick = W.Button(frame, "Schnellscan", 90, 26, function() DH.Scanner:StartQuick() end)
	if btnQuick then btnQuick:SetPoint("LEFT", btnFull, "RIGHT", 5, 0) end
	
	-- Liste
	listFrame = W.Panel(frame, 480, 250)
	if listFrame then
		listFrame:SetPoint("TOP", 0, -85)
		
		for i = 1, MAX_ROWS do
			local row = W.Panel(listFrame, 470, ROW_H)
			if row then
				row:SetPoint("TOP", 0, -(i - 1) * ROW_H - 5)
				
				local nameText = W.Text(row, "GameFontHighlightSmall", "", "LEFT")
				if nameText then nameText:SetPoint("LEFT", 5, 0); nameText:SetWidth(200) end
				
				local profitText = W.Text(row, "GameFontHighlightSmall", "", "RIGHT")
				if profitText then profitText:SetPoint("RIGHT", -5, 0); profitText:SetWidth(100) end
				
				rows[i] = { frame = row, name = nameText, profit = profitText }
			end
		end
	end
	
	-- Summary
	summaryText = W.Text(frame, "GameFontHighlight", "", "CENTER")
	if summaryText then summaryText:SetPoint("BOTTOM", 0, 10) end
	
	DH:Print("MainUI gebaut.")
end

function UI:Refresh()
	if not frame or not frame:IsShown() then return end
	
	-- Status
	if statusText then
		local speed = DH.Scanner:SpeedText()
		statusText:SetText(speed or ("AH offen: " .. tostring(DH:IsAHOpen())))
	end
	
	-- Deals-Liste
	if DH.Deals and DH.Deals.list then
		for i, r in ipairs(rows) do
			local d = DH.Deals.list[i]
			if d and r.frame then
				r.frame:Show()
				if r.name then 
					r.name:SetText(DH:ItemName(d.id) .. " x" .. d.qty)
				end
				if r.profit then
					r.profit:SetText(DH:ColorMoney(d.profit))
				end
			else
				if r.frame then r.frame:Hide() end
			end
		end
	end
	
	-- Summary
	if summaryText and DH.Deals then
		local n, qty, cost, profit = DH.Deals:Totals()
		if n > 0 then
			summaryText:SetText(string.format("%d Deals · Gewinn: %s", n, DH:ColorMoney(profit)))
		else
			summaryText:SetText("Keine Deals gefunden.")
		end
	end
end

function UI:Toggle()
	UI:Build()
	if frame then
		if frame:IsShown() then frame:Hide()
		else frame:Show(); UI:Refresh() end
	end
end

function UI:Show()
	UI:Build()
	if frame then frame:Show(); UI:Refresh() end
end

function UI:Hide()
	if frame then frame:Hide() end
end

-- Events
DH:Listen("DEALS_UPDATED", function() UI:Refresh() end)
DH:Listen("SCAN_DONE", function() UI:Refresh() end)

DH:Print("MainUI geladen.")
