-- Kleine UI-Bausteine im AffenClub-Look (robuste Version ohne BackdropTemplate)
local _, DH = ...
local W = {}
DH.W = W

local WHITE = "Interface\\Buttons\\WHITE8X8"

-- Sichere Textur-Erstellung
function W.SafeTexture(parent, layer)
	local ok, t = pcall(parent.CreateTexture, parent, nil, layer)
	return ok and t or nil
end

function W.Backdrop(f, bg, border)
	-- Einfacher Texture-basierter Backdrop (kein BackdropTemplate nötig)
	bg = bg or DH.COLOR.bg
	border = border or DH.COLOR.border
	
	-- Hintergrund
	local bgTex = f:CreateTexture(nil, "BACKGROUND")
	bgTex:SetAllPoints()
	bgTex:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 1)
	f._bgTex = bgTex
	
	-- Rand (4 dünne Texturen)
	local t = 1 -- Dicke
	local edges = {
		{ "TOPLEFT", "TOPRIGHT", 0, 0, 0, t },     -- oben
		{ "BOTTOMLEFT", "BOTTOMRIGHT", 0, 0, 0, t }, -- unten
		{ "TOPLEFT", "BOTTOMLEFT", 0, 0, t, 0 },   -- links
		{ "TOPRIGHT", "BOTTOMRIGHT", 0, 0, t, 0 }, -- rechts
	}
	f._edgeTexs = {}
	for _, e in ipairs(edges) do
		local tex = f:CreateTexture(nil, "BORDER")
		tex:SetPoint(e[1], f, e[1], e[3], e[4])
		tex:SetPoint(e[2], f, e[2], e[5], e[6])
		tex:SetColorTexture(border[1], border[2], border[3], border[4] or 1)
		table.insert(f._edgeTexs, tex)
	end
end

function W.Text(parent, font, text, justify)
	local ok, fs = pcall(parent.CreateFontString, parent, nil, "OVERLAY", font or "GameFontHighlight")
	if not ok then
		ok, fs = pcall(parent.CreateFontString, parent, nil, "OVERLAY")
	end
	if not ok or not fs then return nil end
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	if text then fs:SetText(text) end
	return fs
end

function W.Tooltip(frame, title, ...)
	local lines = { ... }
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(title, 0, 1, 0.59)
		for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Flacher Knopf ohne BackdropTemplate
function W.Button(parent, text, w, h, style)
	local ok, b = pcall(CreateFrame, "Button", nil, parent)
	if not ok or not b then return nil end
	
	b:SetSize(w or 100, h or 22)
	b.style = style or "normal"
	
	-- Hintergrund als Texture
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	b._bg = bg
	
	-- Rand
	local border = b:CreateTexture(nil, "BORDER")
	border:SetPoint("TOPLEFT", 0, 0)
	border:SetPoint("BOTTOMRIGHT", 0, 0)
	b._border = border
	
	b.label = W.Text(b, (h and h >= 30) and "GameFontNormalLarge" or "GameFontNormal", text, "CENTER")
	if b.label then
		b.label:SetPoint("LEFT", 6, 0)
		b.label:SetPoint("RIGHT", -6, 0)
		b:SetFontString(b.label)
	end
	
	function b:ApplyStyle()
		local enabled = self:IsEnabled()
		local st = self.style
		local bgColor, borderColor, textColor
		
		if not enabled then
			bgColor = { 0.07, 0.08, 0.10, 1 }
			borderColor = { 0.18, 0.20, 0.24, 1 }
			textColor = { 0.45, 0.45, 0.45 }
		elseif st == "primary" or (st == "toggle" and self.active) then
			bgColor = { 0.00, 0.35, 0.21, 1 }
			borderColor = { 0.00, 1.00, 0.59, 1 }
			textColor = { 1, 1, 1 }
		elseif st == "confirm" then
			bgColor = { 0.45, 0.32, 0.00, 1 }
			borderColor = { 1.00, 0.82, 0.00, 1 }
			textColor = { 1, 1, 1 }
		elseif st == "danger" then
			bgColor = { 0.35, 0.05, 0.05, 1 }
			borderColor = { 1.00, 0.27, 0.27, 1 }
			textColor = { 1, 1, 1 }
		else
			bgColor = { 0.10, 0.13, 0.18, 1 }
			borderColor = { 0.25, 0.30, 0.38, 1 }
			textColor = { 1, 0.82, 0 }
		end
		
		if self._bg then self._bg:SetColorTexture(bgColor[1], bgColor[2], bgColor[3], bgColor[4]) end
		if self._border then self._border:SetColorTexture(borderColor[1], borderColor[2], borderColor[3], borderColor[4]) end
		if self.label then self.label:SetTextColor(textColor[1], textColor[2], textColor[3]) end
	end
	
	function b:SetStyle(s) self.style = s; self:ApplyStyle() end
	function b:SetActive(a) self.active = a; self:ApplyStyle() end
	function b:SetLabel(t) if self.label then self.label:SetText(t) end end
	
	b:SetScript("OnEnter", function(self)
		if self:IsEnabled() and self._border then self._border:SetColorTexture(0.4, 1, 0.75, 1) end
	end)
	b:SetScript("OnLeave", function(self) self:ApplyStyle() end)
	b:SetScript("OnEnable", function(self) self:ApplyStyle() end)
	b:SetScript("OnDisable", function(self) self:ApplyStyle() end)
	b:ApplyStyle()
	return b
end

function W.Edit(parent, w, onChange)
	local ok, e = pcall(CreateFrame, "EditBox", nil, parent, "InputBoxTemplate")
	if not ok then
		ok, e = pcall(CreateFrame, "EditBox", nil, parent)
	end
	if not ok or not e then return nil end
	
	e:SetSize(w or 50, 20)
	e:SetAutoFocus(false)
	e:SetJustifyH("RIGHT")
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEditFocusLost", function(self) if onChange then onChange(self) end end)
	
	function e:SetValue(v)
		self:SetText(tostring(v or ""))
		self:SetCursorPosition(0)
	end
	return e
end

function W.Check(parent, label, onClick)
	local ok, c = pcall(CreateFrame, "CheckButton", nil, parent, "UICheckButtonTemplate")
	if not ok then
		ok, c = pcall(CreateFrame, "CheckButton", nil, parent)
	end
	if not ok or not c then return nil end
	
	c:SetSize(22, 22)
	
	-- Eigenes Label erstellen
	local fs = W.Text(c, "GameFontHighlightSmall", label)
	if fs then
		fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
		c.Text = fs
	end
	
	c:SetScript("OnClick", function(self) if onClick then onClick(self, self:GetChecked()) end end)
	return c
end

function W.Line(parent, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	if not t then return nil end
	t:SetColorTexture(DH.COLOR.border[1], DH.COLOR.border[2], DH.COLOR.border[3], 0.35)
	t:SetHeight(1)
	return t
end

-- Fenster per Maus verschiebbar machen
function W.Draggable(f, handle, onStop)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	handle = handle or f
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	handle:SetScript("OnDragStart", function() f:StartMoving() end)
	handle:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		if onStop then
			local p, _, rp, x, y = f:GetPoint(1)
			onStop({ p, rp, x, y })
		end
	end)
end

----------------------------------------------------------------------
-- Skalierungs-Funktionen (vereinfacht)
----------------------------------------------------------------------
W.MIN_SCALE, W.MAX_SCALE = 0.6, 2.0

function W.SavedScale(key)
	local s = DH.settings.scales and DH.settings.scales[key]
	return s and math.max(W.MIN_SCALE, math.min(W.MAX_SCALE, s)) or 1
end

function W.ScaleGrip(parent, key, getTarget, keepTopLeft, onMoved)
	-- Vereinfachter ScaleGrip ohne komplexe Logik
	local ok, g = pcall(CreateFrame, "Button", nil, parent)
	if not ok or not g then return nil end
	
	g:SetSize(18, 18)
	g:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -1, 1)
	
	local tex = g:CreateTexture(nil, "ARTWORK")
	tex:SetAllPoints()
	tex:SetColorTexture(0, 1, 0.59, 0.5)
	
	g:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:AddLine("Fenstergröße", 0, 1, 0.59)
		GameTooltip:Show()
	end)
	g:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return g
end
