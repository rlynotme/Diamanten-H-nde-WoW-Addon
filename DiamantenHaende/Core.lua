-- DiamantenHände: Hauptmodul
local addonName, DH = ...
DH.name = addonName
DH.version = "1.1.0"
DH.media = "Interface\\Addons\\" .. addonName .. "\\Media\\"

DH.COLOR = {
	bg = { 0.05, 0.06, 0.08, 0.95 },
	border = { 0, 1, 0.59, 1 },
	panel = { 0.02, 0.03, 0.05, 0.95 },
	gold = { 1, 0.82, 0 },
	green = { 0, 1, 0.59 },
	red = { 1, 0.27, 0.27 },
}

-- Event-System
DH._events = {}
DH._listeners = {}

function DH:On(event, handler)
	DH._events[event] = DH._events[event] or {}
	table.insert(DH._events[event], handler)
end

function DH:Fire(event, ...)
	local handlers = DH._events[event]
	if handlers then
		for _, h in ipairs(handlers) do
			h(...)
		end
	end
	DH:RequestRefresh()
end

function DH:Listen(event, handler)
	DH:On(event, handler)
end

-- Refresh-Threadsafe
function DH:RequestRefresh()
	if DH._refreshPending then return end
	DH._refreshPending = true
	C_Timer.After(0.05, function()
		DH._refreshPending = false
		DH:Fire("REFRESH")
	end)
end

-- Printing
function DH:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r " .. msg)
end

-- Geld formatieren
function DH:Money(copper, short, noIcon)
	if not copper then return "|cff888888–|r" end
	local sign = copper < 0 and "-" or ""
	copper = math.abs(copper)
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	if short then
		if g > 0 then return string.format("%s%d|g%d|s", sign, g, s) end
		if s > 0 then return string.format("%s%d|s", sign, s) end
		return string.format("%s%d|c", sign, c)
	end
	local out = sign
	if g > 0 then out = out .. g .. "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t" end
	if s > 0 then out = out .. s .. "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12|t" end
	if c > 0 or (g == 0 and s == 0) then out = out .. c .. "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12|t" end
	return out
end

function DH:ColorMoney(copper, short)
	if not copper then return "|cff888888–|r" end
	local c = copper >= 0 and DH.COLOR.green or DH.COLOR.red
	return string.format("|cff%02x%02x%02x%s|r",
		c[1] * 255, c[2] * 255, c[3] * 255, DH:Money(copper, short))
end

function DH:ColorPct(pct)
	if not pct then return "|cff888888–|r" end
	local c = pct >= 0 and DH.COLOR.green or DH.COLOR.red
	return string.format("|cff%02x%02x%02x%.1f%%|r", c[1] * 255, c[2] * 255, c[3] * 255, pct)
end

function DH:Num(n)
	if not n then return "0" end
	return tostring(n):reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
end

function DH:TimeAgo(ts)
	if not ts or ts == 0 then return "|cff888888niemals|r" end
	local diff = time() - ts
	if diff < 60 then return "gerade eben" end
	if diff < 3600 then return math.floor(diff / 60) .. " Min. her" end
	if diff < 86400 then return math.floor(diff / 3600) .. " Std. her" end
	return math.floor(diff / 86400) .. " Tage her"
end

function DH:Clock(sec)
	sec = math.max(0, sec or 0)
	local m = math.floor(sec / 60)
	local s = sec % 60
	return string.format("%d:%02d", m, s)
end

-- Item-Informationen
function DH:ItemInfo(itemID)
	if C_Item and C_Item.GetItemInfo then
		return C_Item.GetItemInfo(itemID)
	end
	return GetItemInfo(itemID)
end

function DH:ItemName(itemID)
	local name = DH:ItemInfo(itemID)
	return name or ("Item #" .. itemID)
end

function DH:ItemLink(itemID)
	local _, link = DH:ItemInfo(itemID)
	return link
end

function DH:StackSize(itemID)
	if C_Item and C_Item.GetItemInfo then
		local _, _, _, _, _, _, _, stackCount = C_Item.GetItemInfo(itemID)
		return stackCount or 1
	end
	local _, _, _, _, _, _, _, stackCount = GetItemInfo(itemID)
	return stackCount or 1
end

function DH:QualityColor(quality)
	quality = quality or 1
	local colors = {
		[1] = { 0.62, 0.62, 0.62 }, --.common
		[2] = { 1, 1, 1 },          -- uncommon
		[3] = { 0.12, 0.44, 0.87 }, -- rare
		[4] = { 0.64, 0.21, 0.93 }, -- epic
		[5] = { 1, 0.5, 0 },        -- legendary
		[6] = { 0, 1, 0.59 },       -- artifact
		[7] = { 0.5, 0.5, 0.5 },    -- heirloom
	}
	return unpack(colors[quality] or colors[1])
end

-- Händlerpreis
function DH:VendorPrice(itemID, noCache)
	if noCache then return DH.db.vfix[itemID] or DH.db.vendor[itemID] end
	return DH.db.vfix[itemID] or DH.db.vendor[itemID]
end

-- Marktdaten
function DH:Market()
	return DH.db.market
end

-- Settings-Defaults
function DH:DefaultSettings()
	return {
		usePercent = false,
		minPercent = 50,
		useCopper = true,
		minCopper = 10000,
		copperPer = "item",
		safety = 5,
		reserve = 100000,
		includeGear = false,
		autoNext = true,
		autoScan = true,
		testBuy = true,
		testGold = 10000,
		sound = true,
		quickRepeat = false,
		quickInterval = 1,
		faust = false,
		dock = "tab",
		tabOpen = true,
		sortKey = "profit",
		sortDesc = true,
		boerseRange = "7T",
		heatMetric = "profit",
		werkSort = "profit",
		-- Scanner-Optimierungen (neu in 1.1.0)
		quickCacheEnabled = true,
		quickSortByProfit = true,
		quickLiveBuyout = true,
		quickPruneDays = 7,
		quickShowSpeed = true,
	}
end

-- Events abfangen
local frame = CreateFrame("Frame")
-- Alte und neue Event-Namen registrieren (Kompatibilität)
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")
frame:RegisterEvent("AUCTION_HOUSE_OPENED")
frame:RegisterEvent("PLAYER_MONEY")
frame:RegisterEvent("MERCHANT_SHOW")
frame:RegisterEvent("MERCHANT_CLOSED")
frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
frame:RegisterEvent("REPLICATE_ITEM_LIST_UPDATE")
frame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
frame:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
frame:RegisterEvent("ITEM_SEARCH_RESULTS_UPDATED")
frame:RegisterEvent("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
frame:RegisterEvent("UI_ERROR_MESSAGE")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
frame:RegisterEvent("CHAT_MSG_SYSTEM")
-- Zusätzlich: AufUpdate prüfen ob AH geöffnet ist (Fallback)
frame:SetScript("OnUpdate", function(self, elapsed)
	self._timer = (self._timer or 0) + elapsed
	if self._timer >= 1 then
		self._timer = 0
		local ahOpen = false
		if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
			ahOpen = true
		elseif C_AuctionHouse and C_AuctionHouse.IsAuctionHouseOpen and C_AuctionHouse:IsAuctionHouseOpen() then
			ahOpen = true
		end
		if ahOpen and not DH.ahOpen then
			DH.ahOpen = true
			DH:Print("Auktionshaus erkannt (Fallback).")
			DH:Fire("AH_OPEN")
		elseif not ahOpen and DH.ahOpen then
			DH.ahOpen = false
			DH:Fire("AH_CLOSE")
		end
	end
end)

DH.ahOpen = false

frame:SetScript("OnEvent", function(_, event, ...)
	if event == "AUCTION_HOUSE_SHOW" or event == "AUCTION_HOUSE_OPENED" then
		DH.ahOpen = true
		DH:Print("Auktionshaus geöffnet (Event: " .. event .. ")")
		DH:Fire("AH_OPEN")
	elseif event == "AUCTION_HOUSE_CLOSED" then
		DH.ahOpen = false
		DH:Print("Auktionshaus geschlossen.")
		DH:Fire("AH_CLOSE")
	elseif event == "PLAYER_MONEY" then
		DH:Fire("PLAYER_MONEY")
	elseif event == "MERCHANT_SHOW" then
		DH.atMerchant = true
		DH:Fire("MERCHANT_SHOW")
	elseif event == "MERCHANT_CLOSED" then
		DH.atMerchant = false
		DH:Fire("MERCHANT_CLOSED")
	else
		DH:Fire(event, ...)
	end
end)

-- Slash-Command
SLASH_DIAMANTENHAENDE1 = "/dh"
SLASH_DIAMANTENHAENDE2 = "/diamantenhaende"
SlashCmdList["DIAMANTENHAENDE"] = function(msg)
	if msg == "faust" then
		DH.settings.faust = not DH.settings.faust
		DH.Faust:Update()
		DH:Print("Affenfaust: " .. (DH.settings.faust and "an" or "aus"))
	elseif msg == "reset" then
		DH.db = nil
		DH:Print("Daten zurückgesetzt. Lade neu.")
	elseif msg == "debug" then
		DH:Print("AH offen: " .. tostring(DH.ahOpen))
		DH:Print("UI Frame existiert: " .. tostring(DH.UI and DH.UI.frame ~= nil))
		DH:Print("AuctionHouseFrame existiert: " .. tostring(AuctionHouseFrame ~= nil))
		if AuctionHouseFrame then
			DH:Print("AH sichtbar: " .. tostring(AuctionHouseFrame:IsShown()))
		end
	elseif msg == "show" or msg == "" then
		DH.UI:Build()
		DH.UI.frame:Show()
		DH.UI:Refresh()
		DH:Print("DiamantenHände-Fenster geöffnet.")
	else
		DH.UI:Toggle()
	end
end
