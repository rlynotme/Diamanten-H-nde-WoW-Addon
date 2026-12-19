-- DiamantenHände Database - einfache Settings-Verwaltung
local _, DH = ...

DH.db = DH.db or {}
DH.settings = DH.settings or {}

-- Defaults anwenden
for k, v in pairs(DH.defaultSettings) do
	if DH.settings[k] == nil then DH.settings[k] = v end
end

-- DB-Struktur initialisieren
if not DH.db.vendor then DH.db.vendor = {} end
if not DH.db.vfix then DH.db.vfix = {} end
if not DH.db.market then
	DH.db.market = { items = {}, lastScan = 0, auctions = 0, itemCount = 0 }
end
if not DH.db.ledger then
	DH.db.ledger = { trades = {} }
end

-- Settings speichern
function DH:SaveSettings()
	DH.db.settings = DH.settings
end

-- Settings laden
function DH:LoadSettings()
	if DH.db.settings then
		for k, v in pairs(DH.db.settings) do
			DH.settings[k] = v
		end
	end
end

DH:LoadSettings()

-- Auto-Save bei Logout
DH:On("PLAYER_LOGOUT", function() DH:SaveSettings() end)

DH:Print("Database geladen.")
