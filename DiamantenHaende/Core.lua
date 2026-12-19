-- DiamantenHände Core - robuste Version
local addonName, DH = ...
DH.name = addonName
DH.version = "1.2.0"

DH.COLOR = {
	bg = { 0.05, 0.06, 0.08, 0.95 },
	border = { 0, 1, 0.59, 1 },
	green = { 0, 1, 0.59 },
	red = { 1, 0.27, 0.27 },
}

-- Sicheres Print
local function SafePrint(msg)
	if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
		DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DiamantenHände:|r " .. tostring(msg))
	end
end
DH:Print = SafePrint

-- Einfaches Event-System
function DH:On(event, handler)
	DH._events = DH._events or {}
	DH._events[event] = DH._events[event] or {}
	table.insert(DH._events[event], handler)
end

function DH:Fire(event, ...)
	DH._events = DH._events or {}
	local handlers = DH._events[event]
	if handlers then
		for _, h in ipairs(handlers) do
			local ok, err = pcall(h, ...)
			if not ok then SafePrint("Event-Fehler " .. event .. ": " .. tostring(err)) end
		end
	end
end
DH:Listen = DH.On

-- Geld formatieren (sicher)
function DH:Money(copper)
	if not copper then return "–" end
	copper = math.abs(copper)
	local g = math.floor(copper / 10000)
	local s = math.floor((copper % 10000) / 100)
	local c = copper % 100
	local out = ""
	if g > 0 then out = out .. g .. "g " end
	if s > 0 then out = out .. s .. "s " end
	if c > 0 or out == "" then out = out .. c .. "c" end
	return out
end

function DH:ColorMoney(copper)
	if not copper then return "|cff888888–|r" end
	local col = copper >= 0 and "ff00ff96" or "ffff4444"
	return string.format("|cff%s%s|r", col, DH:Money(copper))
end

function DH:Num(n)
	if not n then return "0" end
	return tostring(n)
end

function DH:TimeAgo(ts)
	if not ts or ts == 0 then return "niemals" end
	local diff = time() - ts
	if diff < 60 then return "gerade" end
	if diff < 3600 then return math.floor(diff / 60) .. " Min" end
	if diff < 86400 then return math.floor(diff / 3600) .. " Std" end
	return math.floor(diff / 86400) .. " Tage"
end

-- Item-Infos (sicher)
function DH:ItemName(itemID)
	if C_Item and C_Item.GetItemNameByID then
		local name = C_Item.GetItemNameByID(itemID)
		if name then return name end
	end
	return "Item #" .. tostring(itemID)
end

function DH:ItemInfo(itemID)
	if C_Item and C_Item.GetItemInfo then
		return { C_Item.GetItemInfo(itemID) }
	end
	return { GetItemInfo(itemID) }
end

function DH:StackSize(itemID)
	if C_Item and C_Item.GetItemInfo then
		local info = { C_Item.GetItemInfo(itemID) }
		return info[8] or 1
	end
	local info = { GetItemInfo(itemID) }
	return info[8] or 1
end

function DH:QualityColor(quality)
	quality = quality or 1
	local colors = {
		[1] = { 0.62, 0.62, 0.62 },
		[2] = { 1, 1, 1 },
		[3] = { 0.12, 0.44, 0.87 },
		[4] = { 0.64, 0.21, 0.93 },
		[5] = { 1, 0.5, 0 },
	}
	local c = colors[quality] or colors[1]
	return c[1], c[2], c[3]
end

-- Market/DB Zugang
function DH:Market()
	return DH.db and DH.db.market or { items = {}, lastScan = 0, auctions = 0 }
end

function DH:VendorPrice(itemID)
	if DH.db and DH.db.vendor then
		return DH.db.vfix and DH.db.vfix[itemID] or DH.db.vendor[itemID]
	end
	return nil
end

-- Defaults
DH.defaultSettings = {
	usePercent = false,
	minPercent = 50,
	useCopper = true,
	minCopper = 10000,
	reserve = 100000,
	quickRepeat = false,
	quickInterval = 1,
	faust = false,
	sortKey = "profit",
	sortDesc = true,
}

--AH-Status
DH.ahOpen = false

-- Event-Frame (robust)
local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:RegisterEvent("AUCTION_HOUSE_CLOSED")

frame:SetScript("OnEvent", function(_, event, ...)
	if event == "PLAYER_LOGIN" then
		SafePrint("Addon geladen. Version " .. DH.version)
		SafePrint("Tippe /dh um das Fenster zu öffnen.")
	elseif event == "AUCTION_HOUSE_SHOW" then
		DH.ahOpen = true
		DH:Fire("AH_OPEN")
	elseif event == "AUCTION_HOUSE_CLOSED" then
		DH.ahOpen = false
		DH:Fire("AH_CLOSE")
	end
end)

-- Fallback: AH-Status per OnUpdate prüfen
local checkFrame = CreateFrame("Frame")
local timer = 0
checkFrame:SetScript("OnUpdate", function(self, elapsed)
	timer = timer + elapsed
	if timer < 2 then return end
	timer = 0
	local open = false
	if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
		open = true
	end
	if open and not DH.ahOpen then
		DH.ahOpen = true
		DH:Fire("AH_OPEN")
	elseif not open and DH.ahOpen then
		DH.ahOpen = false
		DH:Fire("AH_CLOSE")
	end
end)

-- Slash-Command (robust)
SLASH_DIAMANTENHAENDE1 = "/dh"
SLASH_DIAMANTENHAENDE2 = "/diamantenhaende"
SlashCmdList["DIAMANTENHAENDE"] = function(msg)
	SafePrint("Befehl empfangen: /dh " .. tostring(msg))
	if msg == "show" or msg == "" then
		if DH.UI and DH.UI.Show then
			DH.UI:Show()
		else
			SafePrint("UI noch nicht geladen.")
		end
	elseif msg == "hide" then
		if DH.UI and DH.UI.Hide then DH.UI:Hide() end
	elseif msg == "debug" then
		SafePrint("AH offen: " .. tostring(DH.ahOpen))
		SafePrint("UI existiert: " .. tostring(DH.UI ~= nil))
		SafePrint("AuctionHouseFrame: " .. tostring(AuctionHouseFrame ~= nil))
	else
		if DH.UI and DH.UI.Toggle then DH.UI:Toggle() end
	end
end

SafePrint("Core geladen.")
