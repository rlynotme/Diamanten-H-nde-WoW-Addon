-- DiamantenHände Settings - Einstellungen-Verwaltung
local _, DH = ...

DH.db = DH.db or {}
DH.settings = DH.settings or {}

-- Defaults
DH.defaultSettings = {
	-- Deal-Filter
	usePercent = false,
	minPercent = 50,
	useCopper = true,
	minCopper = 10000,
	copperPer = "item",  -- "item" oder "stack"
	safety = 5,           -- Sicherheitsabzug %
	reserve = 100000,     -- Gold-Reserve in Kupfer
	
	-- Scanner
	autoScan = true,
	quickRepeat = false,
	quickInterval = 1,
	
	-- Optimierungen (Schnellscan)
	quickCacheEnabled = true,
	quickSortByProfit = true,
	quickShowSpeed = true,
	
	-- UI
	sortKey = "profit",
	sortDesc = true,
	faust = false,
}

-- Defaults anwenden
for k, v in pairs(DH.defaultSettings) do
	if DH.settings[k] == nil then DH.settings[k] = v end
end

-- DB-Struktur
if not DH.db.vendor then DH.db.vendor = {} end
if not DH.db.vfix then DH.db.vfix = {} end
if not DH.db.market then
	DH.db.market = { items = {}, lastScan = 0, auctions = 0, itemCount = 0 }
end
if not DH.db.ledger then
	DH.db.ledger = { trades = {}, lots = {} }
end
if not DH.db.verified then DH.db.verified = {} end
if not DH.db.noSell then DH.db.noSell = {} end
if not DH.db.unique then DH.db.unique = {} end
if not DH.db.kind then DH.db.kind = {} end

-- Funktionen
function DH:SaveSettings()
	DH.db.settings = DH.settings
end

function DH:LoadSettings()
	if DH.db.settings then
		for k, v in pairs(DH.db.settings) do
			DH.settings[k] = v
		end
	end
end

DH:LoadSettings()

-- Auto-Save bei Logout
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", function() DH:SaveSettings() end)

DH:Print("Settings geladen.")
