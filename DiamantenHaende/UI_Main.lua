-- Hauptfenster: Deals-Liste mit Scan-Kontrollen (robuste Version)
local _, DH = ...
local W = DH.W
local UI = {}
DH.UI = UI

local SIDE_W = 760
local ROW_H = 22
local MAX_ROWS = 30
local offset = 0
local visibleRows = 10

local COLUMNS = {
	{ key = "name",   label = "Item",          width = 0,  justify = "LEFT" },
	{ key = "qty",    label = "Menge",         width = 48, justify = "RIGHT" },
	{ key = "avg",    label = "Ø AH/Stk",      width = 78, justify = "RIGHT" },
	{ key = "vendor", label = "Händler/Stk",   width = 78, justify = "RIGHT" },
	{ key = "unit",   label = "Gewinn/Stk",    width = 80, justify = "RIGHT" },
	{ key = "profit", label = "Gewinn gesamt", width = 92, justify = "RIGHT" },
	{ key = "pct",    label = "%",             width = 52, justify = "RIGHT" },
	{ key = "stack",  label = "Gewinn/Stack",  width = 86, justify = "RIGHT" },
}
local GAP = 4

local function S() return DH.settings end

-- Sichere Frame-Erstellung (ohne BackdropTemplate)
local function SafeFrame(name, parent, template)
	local ok, f = pcall(CreateFrame, "Frame", name, parent, template)
	if not ok then
		-- Fallback ohne Template
		ok, f = pcall(CreateFrame, "Frame", name, parent)
	end
	return f
end

local function SafeButton(name, parent, template)
	local ok, b = pcall(CreateFrame, "Button", name, parent, template)
	if not ok then
		ok, b = pcall(CreateFrame, "Button", name, parent)
	end
	return b
end

function UI:Build()
	if UI.frame then return end
	DH:Print("UI:Build wird aufgerufen...")
	
	local f = SafeFrame("DiamantenHaendeMainFrame", UIParent)
	if not f then 
		DH:Print("FEHLER: Frame konnte nicht erstellt werden!")
		return 
	end
	UI.frame = f
	f:SetSize(SIDE_W, 600)
	f:SetFrameStrata("HIGH")
	f:EnableMouse(true)
	f:Hide()
	
	-- Einfacher Hintergrund ohne BackdropTemplate
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.06, 0.08, 0.95)
	
	local border = f:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	border:SetColorTexture(0, 1, 0.59, 1)
	
	-- Kopf
	local header = SafeFrame(nil, f)
	header:SetPoint("TOPLEFT", 1, -1)
	header:SetPoint("TOPRIGHT", -1, -1)
	header:SetHeight(58)
	UI.header = header
	
	local banner = header:CreateTexture(nil, "BACKGROUND")
	banner:SetAllPoints()
	banner:SetColorTexture(0, 0.25, 0.15, 0.6)
	
	local title = W.Text(header, "GameFontNormalLarge", "|cff00ff96Diamanten|r|cff66ccffHände|r  |cffbbbbbbAffenClub|r")
	title:SetPoint("LEFT", 8, 0)
	
	UI.market = W.Text(header, "GameFontHighlightSmall", "")
	UI.market:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	UI.market:SetTextColor(0.8, 0.85, 0.85)
	
	-- Schließen-Button
	local close = SafeButton(nil, f, "UIPanelCloseButton")
	if close then
		close:SetPoint("TOPRIGHT", 2, 2)
		close:SetScript("OnClick", function() f:Hide() end)
		UI.close = close
	end
	
	-- Werkzeugleiste
	local y = -64
	UI.btnFull = W.Button(f, "Vollscan", 104, 24, "primary")
	UI.btnFull:SetPoint("TOPLEFT", 8, y)
	UI.btnFull:SetScript("OnClick", function() DH.Scanner:StartFull() end)
	
	UI.btnQuick = W.Button(f, "Schnellscan", 150, 24)
	UI.btnQuick:SetPoint("LEFT", UI.btnFull, "RIGHT", 5, 0)
	UI.btnQuick:SetScript("OnClick", function() DH.Scanner:StartQuick() end)
	
	UI.chkRepeat = W.Check(f, "Wdh. 1s", function(_, v) DH.Scanner:SetRepeat(v) end)
	UI.chkRepeat:SetPoint("LEFT", UI.btnQuick, "RIGHT", 4, 0)
	
	UI.btnBoerse = W.Button(f, "AffenBörse", 92, 24)
	UI.btnBoerse:SetPoint("LEFT", UI.chkRepeat, "RIGHT", 10, 0)
	UI.btnBoerse:SetScript("OnClick", function() if DH.Boerse then DH.Boerse:Toggle() end end)
	
	UI.btnKauf = W.Button(f, "Kaufzeiten", 92, 24)
	UI.btnKauf:SetPoint("LEFT", UI.btnBoerse, "RIGHT", 5, 0)
	UI.btnKauf:SetScript("OnClick", function() if DH.Kaufzeiten then DH.Kaufzeiten:Toggle() end end)
	
	UI.btnWerk = W.Button(f, "Werkbank", 92, 24)
	UI.btnWerk:SetPoint("LEFT", UI.btnKauf, "RIGHT", 5, 0)
	UI.btnWerk:SetScript("OnClick", function() if DH.Werkbank then DH.Werkbank:Toggle() end end)
	
	-- Tempo-Anzeige
	UI.speedText = W.Text(f, "GameFontDisableSmall", "", "LEFT")
	UI.speedText:SetPoint("TOPRIGHT", -12, y - 6)
	
	-- Liste
	local list = SafeFrame(nil, f)
	list:SetPoint("TOPLEFT", 6, y - 30)
	list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 88)
	
	local listBg = list:CreateTexture(nil, "BACKGROUND")
	listBg:SetAllPoints()
	listBg:SetColorTexture(0.02, 0.03, 0.05, 0.9)
	UI.list = list
	
	-- Spalten-Header
	UI.headers = {}
	for _, col in ipairs(COLUMNS) do
		local h = SafeButton(nil, list)
		h:SetHeight(20)
		h.text = W.Text(h, "GameFontNormalSmall", col.label, col.justify)
		h.text:SetAllPoints()
		h:SetScript("OnClick", function()
			if S().sortKey == col.key then S().sortDesc = not S().sortDesc
			else S().sortKey = col.key; S().sortDesc = (col.key ~= "name" and col.key ~= "avg") end
			DH.Deals:Sort(); UI:Refresh()
		end)
		h.col = col
		UI.headers[#UI.headers + 1] = h
	end
	
	-- Zeilen
	UI.rows = {}
	for i = 1, MAX_ROWS do
		local r = SafeButton(nil, list)
		r:SetHeight(ROW_H)
		r:SetPoint("TOPLEFT", 4, -24 - (i - 1) * ROW_H)
		r:SetPoint("TOPRIGHT", -16, -24 - (i - 1) * ROW_H)
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		
		local bg = r:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
		
		r.sel = r:CreateTexture(nil, "BORDER")
		r.sel:SetAllPoints()
		r.sel:SetColorTexture(0, 1, 0.59, 0.18)
		r.sel:Hide()
		
		r.icon = r:CreateTexture(nil, "ARTWORK")
		r.icon:SetSize(18, 18)
		r.icon:SetPoint("LEFT", 2, 0)
		
		r.cells = {}
		for c, col in ipairs(COLUMNS) do
			r.cells[c] = W.Text(r, c == 1 and "GameFontHighlight" or "GameFontHighlightSmall", "", col.justify)
		end
		
		r:SetScript("OnClick", function(self, button)
			local d = self.deal
			if not d then return end
			if button == "RightButton" then
				DH.Buyer.skipped[d.id] = true
				DH.Deals:Compute()
				return
			end
			DH.Buyer:Select(d.id)
		end)
		
		r:SetScript("OnEnter", function(self)
			local d = self.deal
			if not d then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(d.id)
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine("Gewinn pro Stück", DH:ColorMoney(d.perUnit), 1, 1, 1, 1, 1, 1)
			GameTooltip:AddDoubleLine("Gewinn gesamt", DH:ColorMoney(d.profit) .. "  " .. DH:ColorPct(d.pct), 1, 1, 1, 1, 1, 1)
			GameTooltip:Show()
		end)
		r:SetScript("OnLeave", function() GameTooltip:Hide() end)
		UI.rows[i] = r
	end
	
	-- Unten: Buttons
	UI.action = W.Button(f, "BESTEN DEAL WÄHLEN", 100, 36, "primary")
	UI.action:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 26)
	UI.action:SetScript("OnClick", function() DH.Buyer:Click() end)
	
	UI.skip = W.Button(f, "Überspringen", 130, 36, "danger")
	UI.skip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 26)
	UI.skip:SetScript("OnClick", function() DH.Buyer:SkipDeal() end)
	
	UI.summary = W.Text(f, "GameFontHighlight", "")
	UI.summary:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 68)
	UI.summary:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 68)
	
	UI.empty = W.Text(list, "GameFontDisable", "", "CENTER")
	UI.empty:SetPoint("CENTER", 0, -10)
	UI.empty:SetWidth(500)
	UI.empty:SetWordWrap(true)
	
	-- Layout
	UI:Layout()
	UI:LoadSettings()
	
	DH:Print("UI:Build erfolgreich abgeschlossen.")
end

function UI:Layout()
	if not UI.list then return end
	local list = UI.list
	local w = (list:GetWidth() or 700) - 8 - 16
	local fixed = 0
	for i = 2, #COLUMNS do fixed = fixed + COLUMNS[i].width + GAP end
	local nameW = math.max(120, w - fixed)
	local x = 6
	for i, h in ipairs(UI.headers) do
		local cw = (i == 1) and nameW or COLUMNS[i].width
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", list, "TOPLEFT", x, -2)
		h:SetWidth(cw)
		x = x + cw + GAP
	end
	for _, r in ipairs(UI.rows) do
		local cx = 2
		for c, fs in ipairs(r.cells) do
			local cw = (c == 1) and nameW or COLUMNS[c].width
			fs:ClearAllPoints()
			if c == 1 then
				fs:SetPoint("LEFT", r, "LEFT", cx + 22, 0)
				fs:SetWidth(cw - 22)
			else
				fs:SetPoint("LEFT", r, "LEFT", cx, 0)
				fs:SetWidth(cw)
			end
			cx = cx + cw + GAP
		end
	end
	local h = (list:GetHeight() or 300) - 28
	visibleRows = math.max(3, math.min(MAX_ROWS, math.floor(h / ROW_H)))
end

function UI:LoadSettings()
	if not UI.frame then return end
	local s = S()
	if UI.chkRepeat then UI.chkRepeat:SetChecked(s.quickRepeat) end
end

function UI:RefreshRows()
	if not UI.rows then return end
	local list = DH.Deals.list
	local target = DH.Buyer.target
	for i, r in ipairs(UI.rows) do
		local d = (i <= visibleRows) and list[offset + i] or nil
		r.deal = d
		if d then
			local name, _, quality, icon = DH:ItemInfo(d.id)
			name = name or ("Item #" .. d.id)
			local cr, cg, cb = DH:QualityColor(quality)
			if r.icon then r.icon:SetTexture(icon or 134400) end
			if r.cells[1] then
				r.cells[1]:SetText(name)
				r.cells[1]:SetTextColor(cr, cg, cb)
			end
			if r.cells[2] then r.cells[2]:SetText(DH:Num(d.qty)) end
			if r.cells[3] then r.cells[3]:SetText(DH:Money(d.avg)) end
			if r.cells[4] then r.cells[4]:SetText(DH:Money(d.vendor)) end
			if r.cells[5] then r.cells[5]:SetText(DH:ColorMoney(d.perUnit)) end
			if r.cells[6] then r.cells[6]:SetText(DH:ColorMoney(d.profit, true)) end
			if r.cells[7] then r.cells[7]:SetText(DH:ColorPct(d.pct)) end
			if r.cells[8] then r.cells[8]:SetText(d.stack > 1 and DH:ColorMoney(d.perStack, true) or "|cff888888–|r") end
			if r.sel then r.sel:SetShown(target and target.id == d.id) end
			r:Show()
		else
			r:Hide()
		end
	end
end

function UI:RefreshBars()
	if not UI.frame or not UI.frame:IsShown() then return end
	local sc = DH.Scanner
	if not sc then return end
	
	local left = sc:CooldownLeft()
	if sc:IsBusy() then
		UI.btnFull:SetLabel("Scanne …")
		UI.btnFull:Disable()
	elseif left > 0 then
		UI.btnFull:SetLabel("Vollscan in " .. DH:Clock(left))
		UI.btnFull:Disable()
	else
		UI.btnFull:SetLabel("Vollscan")
		UI.btnFull:SetEnabled(DH.ahOpen)
	end
	
	if UI.btnQuick then
		UI.btnQuick:SetLabel(sc:QuickText() or "Schnellscan")
	end
	
	local speedMsg = sc:SpeedText and sc:SpeedText() or nil
	if speedMsg and UI.speedText then
		UI.speedText:SetText(speedMsg)
	elseif UI.speedText then
		UI.speedText:SetText("")
	end
	
	local m = DH:Market()
	if UI.market then
		UI.market:SetText(string.format("Letzter Scan: %s · %s Auktionen",
			DH:TimeAgo(m.lastScan), DH:Num(m.auctions or 0)))
	end
	
	if DH.Buyer and UI.action then
		local text, enabled = DH.Buyer:ActionText()
		UI.action:SetLabel(text)
		UI.action:SetEnabled(enabled and true or false)
	end
end

function UI:Refresh()
	if not UI.frame or not UI.frame:IsShown() then return end
	UI:RefreshRows()
	UI:RefreshBars()
	
	local n, qty, cost, profit = DH.Deals:Totals()
	if n == 0 then
		if UI.empty then
			UI.empty:SetText("Noch keine Deals.\nKlick auf |cff00ff96Vollscan|r oder |cff00ff96Schnellscan|r.")
			UI.empty:Show()
		end
		if UI.summary then UI.summary:SetText("") end
	else
		if UI.empty then UI.empty:Hide() end
		if UI.summary then
			UI.summary:SetText(string.format("%d Deals · %s Stück · Einsatz %s · möglicher Gewinn %s",
				n, DH:Num(qty), DH:Money(cost, nil, true), DH:ColorMoney(profit, true)))
		end
	end
end

function UI:Toggle()
	UI:Build()
	if UI.frame then
		if UI.frame:IsShown() then
			UI.frame:Hide()
		else
			UI.frame:Show()
			UI:Refresh()
		end
	end
end

-- Event-Handler mit Fehlerbehandlung
DH:Listen("AH_OPEN", function()
	DH:Print("AH_OPEN Event empfangen.")
	local ok, err = pcall(function()
		UI:Build()
		if UI.frame then
			UI.frame:Show()
			DH.Deals:Compute()
			UI:Refresh()
		end
	end)
	if not ok then
		DH:Print("FEHLER beim UI-Aufbau: " .. tostring(err))
	end
end)

DH:Listen("AH_CLOSE", function()
	if UI.frame then UI.frame:Hide() end
end)

DH:Listen("REFRESH", function() UI:Refresh() end)
DH:Listen("DEALS_UPDATED", function() UI:Refresh() end)
