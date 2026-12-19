-- Hauptfenster: Deals-Liste mit Scan-Kontrollen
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
local function Changed() DH:Fire("SETTINGS_CHANGED") end
local function IsTab() return S().dock ~= "side" end

function UI:Build()
	if UI.frame then return end
	local f = CreateFrame("Frame", "DiamantenHaendeMainFrame", UIParent, "BackdropTemplate")
	UI.frame = f
	f:SetSize(SIDE_W, 600)
	f:SetFrameStrata("HIGH")
	W.Backdrop(f)
	f:EnableMouse(true)
	f:Hide()
	
	-- Kopf
	local header = CreateFrame("Frame", nil, f)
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
	
	UI.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	UI.close:SetPoint("TOPRIGHT", 2, 2)
	UI.close:SetScript("OnClick", function() f:Hide() end)
	
	W.Draggable(f, header, function(point)
		if not IsTab() then S().panelPoint = point end
	end)
	
	-- Werkzeugleiste
	local y = -64
	UI.btnFull = W.Button(f, "Vollscan", 104, 24, "primary")
	UI.btnFull:SetPoint("TOPLEFT", 8, y)
	UI.btnFull:SetScript("OnClick", function() DH.Scanner:StartFull() end)
	W.Tooltip(UI.btnFull, "Vollscan", "Liest das komplette Auktionshaus in wenigen Sekunden.",
		"Blizzard erlaubt das nur alle 15 Minuten (pro Account).")
	
	UI.btnQuick = W.Button(f, "Schnellscan", 150, 24)
	UI.btnQuick:SetPoint("LEFT", UI.btnFull, "RIGHT", 5, 0)
	UI.btnQuick:SetScript("OnClick", function() DH.Scanner:StartQuick() end)
	W.Tooltip(UI.btnQuick, "Schnellscan",
		"Prüft Items die zuletzt Deals waren. Mit Cache-Optimierung und Gewinn-Sortierung.")
	
	UI.chkRepeat = W.Check(f, "Wdh. 1s", function(_, v) DH.Scanner:SetRepeat(v) end)
	UI.chkRepeat:SetPoint("LEFT", UI.btnQuick, "RIGHT", 4, 0)
	W.Tooltip(UI.chkRepeat, "Schnellscan wiederholen",
		"Lässt den Schnellscan automatisch wiederholen.")
	
	UI.btnBoerse = W.Button(f, "AffenBörse", 92, 24)
	UI.btnBoerse:SetPoint("LEFT", UI.chkRepeat, "RIGHT", 10, 0)
	UI.btnBoerse:SetScript("OnClick", function() DH.Boerse:Toggle() end)
	
	UI.btnKauf = W.Button(f, "Kaufzeiten", 92, 24)
	UI.btnKauf:SetPoint("LEFT", UI.btnBoerse, "RIGHT", 5, 0)
	UI.btnKauf:SetScript("OnClick", function() DH.Kaufzeiten:Toggle() end)
	
	UI.btnWerk = W.Button(f, "Werkbank", 92, 24)
	UI.btnWerk:SetPoint("LEFT", UI.btnKauf, "RIGHT", 5, 0)
	UI.btnWerk:SetScript("OnClick", function() DH.Werkbank:Toggle() end)
	
	-- Tempo-Anzeige (Optimierung 5)
	UI.speedText = W.Text(f, "GameFontDisableSmall", "", "LEFT")
	UI.speedText:SetPoint("TOPRIGHT", -12, y - 6)
	
	-- Einstellungen-Box
	local box = CreateFrame("Frame", nil, f, "BackdropTemplate")
	W.Backdrop(box, DH.COLOR.panel, { 0.2, 0.25, 0.3, 1 })
	box:SetPoint("TOPLEFT", 6, y - 30)
	box:SetPoint("TOPRIGHT", -6, y - 30)
	box:SetHeight(84)
	UI.box = box
	
	UI.chkPct = W.Check(box, "Min. Gewinn %", function(_, v) S().usePercent = v and true or false; Changed() end)
	UI.chkPct:SetPoint("TOPLEFT", 6, -4)
	UI.edPct = W.Edit(box, 40, function(e)
		local v = tonumber((e:GetText():gsub(",", "."))) or 0
		S().minPercent = math.max(0, v); UI:LoadSettings(); Changed()
	end)
	UI.edPct:SetPoint("LEFT", UI.chkPct, "LEFT", 112, 0)
	
	UI.chkCopper = W.Check(box, "Min. Gewinn", function(_, v) S().useCopper = v and true or false; Changed() end)
	UI.chkCopper:SetPoint("TOPLEFT", 186, -4)
	
	UI.edG = W.Edit(box, 40, function() end)
	UI.edG:SetPoint("LEFT", UI.chkCopper, "LEFT", 100, 0)
	local lg = W.Text(box, "GameFontHighlightSmall", "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t")
	lg:SetPoint("LEFT", UI.edG, "RIGHT", 2, 0)
	UI.edS = W.Edit(box, 26, function() end)
	UI.edS:SetPoint("LEFT", UI.edG, "RIGHT", 20, 0)
	local ls = W.Text(box, "GameFontHighlightSmall", "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12|t")
	ls:SetPoint("LEFT", UI.edS, "RIGHT", 2, 0)
	UI.edC = W.Edit(box, 26, function() end)
	UI.edC:SetPoint("LEFT", UI.edS, "RIGHT", 20, 0)
	local lc = W.Text(box, "GameFontHighlightSmall", "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12|t")
	lc:SetPoint("LEFT", UI.edC, "RIGHT", 2, 0)
	
	-- Neue Optimierungs-Optionen
	UI.chkCache = W.Check(box, "Cache", function(_, v) S().quickCacheEnabled = v and true or false; Changed() end)
	UI.chkCache:SetPoint("TOPLEFT", 6, -58)
	W.Tooltip(UI.chkCache, "Detailabfragen sparen",
		"Verwendet zwischengespeicherte Preise wenn sich nichts geändert hat.")
	
	UI.chkSortProfit = W.Check(box, "Nach Gewinn sortieren", function(_, v) S().quickSortByProfit = v and true or false; Changed() end)
	UI.chkSortProfit:SetPoint("LEFT", UI.chkCache, "RIGHT", 10, 0)
	W.Tooltip(UI.chkSortProfit, "Beste Deals zuerst",
		"Sortiert Detailabfragen nach erwartetem Gewinn.")
	
	UI.chkSpeed = W.Check(box, "Tempo-Anzeige", function(_, v) S().quickShowSpeed = v and true or false; Changed() end)
	UI.chkSpeed:SetPoint("LEFT", UI.chkSortProfit, "RIGHT", 10, 0)
	W.Tooltip(UI.chkSpeed, "Tempo-Anzeige",
		"Zeigt Scan-Dauer und geprüfte Items an.")
	
	-- Liste
	local list = CreateFrame("Frame", nil, f, "BackdropTemplate")
	W.Backdrop(list, { 0.02, 0.03, 0.05, 0.9 }, { 0.2, 0.25, 0.3, 1 })
	list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -6)
	list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 88)
	UI.list = list
	
	UI.headers = {}
	for _, col in ipairs(COLUMNS) do
		local h = CreateFrame("Button", nil, list)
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
	
	local sep = W.Line(list)
	sep:SetPoint("TOPLEFT", 4, -22)
	sep:SetPoint("TOPRIGHT", -4, -22)
	
	UI.rows = {}
	for i = 1, MAX_ROWS do
		local r = CreateFrame("Button", nil, list)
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
	
	-- Unten: Aktions-Button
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
	
	table.insert(UISpecialFrames, "DiamantenHaendeMainFrame")
	UI:LoadSettings()
	UI:Layout()
end

function UI:Layout()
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
	UI.chkPct:SetChecked(s.usePercent)
	UI.edPct:SetValue(tostring(s.minPercent))
	UI.chkCopper:SetChecked(s.useCopper)
	UI.edG:SetValue(math.floor((s.minCopper or 0) / 10000))
	UI.edS:SetValue(math.floor(((s.minCopper or 0) % 10000) / 100))
	UI.edC:SetValue((s.minCopper or 0) % 100)
	UI.chkCache:SetChecked(s.quickCacheEnabled)
	UI.chkSortProfit:SetChecked(s.quickSortByProfit)
	UI.chkSpeed:SetChecked(s.quickShowSpeed)
end

function UI:RefreshRows()
	local list = DH.Deals.list
	local target = DH.Buyer.target
	for i, r in ipairs(UI.rows) do
		local d = (i <= visibleRows) and list[offset + i] or nil
		r.deal = d
		if d then
			local name, _, quality, icon = DH:ItemInfo(d.id)
			name = name or ("Item #" .. d.id)
			local cr, cg, cb = DH:QualityColor(quality)
			r.icon:SetTexture(icon or 134400)
			r.cells[1]:SetText(name)
			r.cells[1]:SetTextColor(cr, cg, cb)
			r.cells[2]:SetText(DH:Num(d.qty))
			r.cells[3]:SetText(DH:Money(d.avg))
			r.cells[4]:SetText(DH:Money(d.vendor))
			r.cells[5]:SetText(DH:ColorMoney(d.perUnit))
			r.cells[6]:SetText(DH:ColorMoney(d.profit, true))
			r.cells[7]:SetText(DH:ColorPct(d.pct))
			r.cells[8]:SetText(d.stack > 1 and DH:ColorMoney(d.perStack, true) or "|cff888888–|r")
			r.sel:SetShown(target and target.id == d.id)
			r:Show()
		else
			r:Hide()
		end
	end
end

function UI:RefreshBars()
	if not UI.frame or not UI.frame:IsShown() then return end
	local sc = DH.Scanner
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
	UI.btnQuick:SetLabel(sc:QuickText() or "Schnellscan")
	
	-- Tempo-Anzeige aktualisieren
	local speedMsg = sc:SpeedText()
	if speedMsg then
		UI.speedText:SetText(speedMsg)
	else
		UI.speedText:SetText("")
	end
	
	local m = DH:Market()
	UI.market:SetText(string.format("Markt: %s · Letzter Scan: %s · %s Auktionen",
		"AffenClub", DH:TimeAgo(m.lastScan), DH:Num(m.auctions or 0)))
	
	local text, enabled, mode = DH.Buyer:ActionText()
	UI.action:SetLabel(text)
	UI.action:SetEnabled(enabled and true or false)
	UI.action:SetStyle(mode == "confirm" and "confirm" or "primary")
end

function UI:Refresh()
	if not UI.frame or not UI.frame:IsShown() then return end
	UI:RefreshRows()
	UI:RefreshBars()
	
	local n, qty, cost, profit = DH.Deals:Totals()
	if n == 0 then
		UI.empty:SetText("Noch keine Deals.\nKlick auf |cff00ff96Vollscan|r oder |cff00ff96Schnellscan|r.")
		UI.empty:Show()
		UI.summary:SetText("")
	else
		UI.empty:Hide()
		UI.summary:SetText(string.format("%d Deals · %s Stück · Einsatz %s · möglicher Gewinn %s",
			n, DH:Num(qty), DH:Money(cost, nil, true), DH:ColorMoney(profit, true)))
	end
end

function UI:Toggle()
	UI:Build()
	if UI.frame:IsShown() then
		UI.frame:Hide()
	else
		UI.frame:Show()
		UI:Refresh()
	end
end

DH:Listen("AH_OPEN", function()
	UI:Build()
	UI.frame:Show()
	DH.Deals:Compute()
	UI:Refresh()
end)

DH:Listen("AH_CLOSE", function()
	if UI.frame then UI.frame:Hide() end
end)

DH:Listen("REFRESH", function() UI:Refresh() end)
DH:Listen("DEALS_UPDATED", function() UI:Refresh() end)
