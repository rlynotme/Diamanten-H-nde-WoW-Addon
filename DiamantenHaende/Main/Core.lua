-- DiamantenHände Core - Hauptmodul
local addonName, DH = ...
DH.name = addonName
DH.version = "2.0.0"

DH.COLOR = {
	bg = { 0.05, 0.06, 0.08, 0.95 },
	border = { 0, 1, 0.59, 1 },
	green = { 0, 1, 0.59 },
	red = { 1, 0.27, 0.27 },
	gold = { 1, 0.82, 0 },
}

-- Event-System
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
			if not ok then DH:Print("Event-Fehler " .. event .. ": " .. tostring(err)) end
		end
	end
end
DH:Listen = DH.On

-- Print
function DH:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff00ff96DH:|r " .. tostring(msg))
end

-- Geld formatieren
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

function DH:ColorPct(pct)
	if not pct then return "|cff888888–|r" end
	local col = pct >= 0 and "ff00ff96" or "ffff4444"
	return string.format("|cff%s%.1f%%|r", col, pct)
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

-- Item-Infos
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

-- AH-Status
function DH:IsAHOpen()
	return AuctionHouseFrame and AuctionHouseFrame:IsShown()
end

DH:Print("Core geladen. Version " .. DH.version)
