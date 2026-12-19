-- Datenbank und Settings-Verwaltung
local _, DH = ...

DH.db = DH.db or {}
DH.settings = DH.settings or {}

-- Defaults setzen
local defaults = DH:DefaultSettings()
for k, v in pairs(defaults) do
	if DH.settings[k] == nil then DH.settings[k] = v end
end

-- DB-Struktur initialisieren
if not DH.db.unique then DH.db.unique = {} end
if not DH.db.noSell then DH.db.noSell = {} end
if not DH.db.verified then DH.db.verified = {} end
if not DH.db.vendor then DH.db.vendor = {} end
if not DH.db.vfix then DH.db.vfix = {} end
if not DH.db.kind then DH.db.kind = {} end
if not DH.db.chars then DH.db.chars = {} end
if not DH.db.ledger then
	DH.db.ledger = { lots = {}, trades = {}, stats = {} }
end
if not DH.db.vlog then DH.db.vlog = {} end
if not DH.db.times then
	DH.db.times = { b = {}, since = 0 }
end
if not DH.db.market then
	DH.db.market = { items = {}, hist = {}, lastScan = 0, auctions = 0, itemCount = 0 }
end
if not DH.db.lastReplicate then DH.db.lastReplicate = 0 end

-- Gespeicherte Einstellungen laden (Per-Character oder Account)
local currentProfile = nil

local function SaveSettings()
	if not DH.settings then return end
	-- Settings in der DB speichern
	DH.db.settings = DH.settings
end

local function LoadSettings()
	if DH.db.settings then
		for k, v in pairs(DH.db.settings) do
			DH.settings[k] = v
		end
	end
end

LoadSettings()

-- Auto-Save alle 30 Sekunden
local saveFrame = CreateFrame("Frame")
local saveTimer = 0
saveFrame:SetScript("OnUpdate", function(_, elapsed)
	saveTimer = saveTimer + elapsed
	if saveTimer >= 30 then
		saveTimer = 0
		SaveSettings()
	end
end)

-- Bei Spielende speichern
DH:On("PLAYER_LOGOUT", SaveSettings)
DH:On("PLAYER_LOGIN", function() LoadSettings() end)

--Settings öffentlich zum Speichern
DH.SaveSettings = SaveSettings
DH.LoadSettings = LoadSettings
