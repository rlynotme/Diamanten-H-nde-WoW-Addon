-- Kleine UI-Bausteine im AffenClub-Look
local _, DH = ...
local W = {}
DH.W = W

local WHITE = "Interface\\Buttons\\WHITE8X8"

function W.Backdrop(f, bg, border)
	if not f.SetBackdrop then Mixin(f, BackdropTemplateMixin) end
	f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
	bg = bg or DH.COLOR.bg
	border = border or DH.COLOR.border
	f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
	f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

function W.Text(parent, font, text, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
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

-- Flacher Knopf. style: "normal" | "primary" | "danger" | "toggle"
function W.Button(parent, text, w, h, style)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(w or 100, h or 22)
	b.style = style or "normal"
	W.Backdrop(b, { 0.10, 0.13, 0.18, 1 }, { 0.25, 0.30, 0.38, 1 })
	b.label = W.Text(b, (h and h >= 30) and "GameFontNormalLarge" or "GameFontNormal", text, "CENTER")
	b.label:SetPoint("LEFT", 6, 0)
	b.label:SetPoint("RIGHT", -6, 0)
	b:SetFontString(b.label)

	function b:ApplyStyle()
		local enabled = self:IsEnabled()
		local st = self.style
		if not enabled then
			self:SetBackdropColor(0.07, 0.08, 0.10, 1)
			self:SetBackdropBorderColor(0.18, 0.20, 0.24, 1)
			self.label:SetTextColor(0.45, 0.45, 0.45)
		elseif st == "primary" or (st == "toggle" and self.active) then
			self:SetBackdropColor(0.00, 0.35, 0.21, 1)
			self:SetBackdropBorderColor(0.00, 1.00, 0.59, 1)
			self.label:SetTextColor(1, 1, 1)
		elseif st == "confirm" then
			self:SetBackdropColor(0.45, 0.32, 0.00, 1)
			self:SetBackdropBorderColor(1.00, 0.82, 0.00, 1)
			self.label:SetTextColor(1, 1, 1)
		elseif st == "danger" then
			self:SetBackdropColor(0.35, 0.05, 0.05, 1)
			self:SetBackdropBorderColor(1.00, 0.27, 0.27, 1)
			self.label:SetTextColor(1, 1, 1)
		else
			self:SetBackdropColor(0.10, 0.13, 0.18, 1)
			self:SetBackdropBorderColor(0.25, 0.30, 0.38, 1)
			self.label:SetTextColor(1, 0.82, 0)
		end
	end
	function b:SetStyle(s) self.style = s; self:ApplyStyle() end
	function b:SetActive(a) self.active = a; self:ApplyStyle() end
	function b:SetLabel(t) self.label:SetText(t) end

	b:SetScript("OnEnter", function(self)
		if self:IsEnabled() then self:SetBackdropBorderColor(0.4, 1, 0.75, 1) end
	end)
	b:SetScript("OnLeave", function(self) self:ApplyStyle() end)
	b:SetScript("OnEnable", function(self) self:ApplyStyle() end)
	b:SetScript("OnDisable", function(self) self:ApplyStyle() end)
	b:ApplyStyle()
	return b
end

function W.Edit(parent, w, onChange)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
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
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(22, 22)
	local text = c.Text or c.text
	if text then
		text:SetText(label)
		text:SetFontObject("GameFontHighlightSmall")
	else
		local fs = W.Text(c, "GameFontHighlightSmall", label)
		fs:SetPoint("LEFT", c, "RIGHT", 2, 0)
		c.Text = fs
	end
	c:SetScript("OnClick", function(self) if onClick then onClick(self, self:GetChecked()) end end)
	return c
end

function W.Line(parent, layer)
	local t = parent:CreateTexture(nil, layer or "ARTWORK")
	t:SetColorTexture(DH.COLOR.border[1], DH.COLOR.border[2], DH.COLOR.border[3], 0.35)
	t:SetHeight(1)
	return t
end

-- Fenster per Maus verschiebbar machen; onStop(point) speichert die Position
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
-- Ziehgriff unten rechts: Fenster größer/kleiner ziehen.
----------------------------------------------------------------------
W.MIN_SCALE, W.MAX_SCALE = 0.6, 2.0

function W.SavedScale(key)
	local s = DH.settings.scales and DH.settings.scales[key]
	return s and math.max(W.MIN_SCALE, math.min(W.MAX_SCALE, s)) or 1
end

function W.SetScaleKeep(target, scale, keepTopLeft, onMoved)
	scale = math.max(W.MIN_SCALE, math.min(W.MAX_SCALE, scale))
	if not keepTopLeft or not target:GetLeft() then
		pcall(target.SetScale, target, scale)
		return
	end
	local eff = target:GetEffectiveScale()
	local L, T = target:GetLeft() * eff, target:GetTop() * eff
	target:SetScale(scale)
	local ne = target:GetEffectiveScale()
	target:ClearAllPoints()
	target:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", L / ne, T / ne)
	if onMoved then onMoved({ "TOPLEFT", "BOTTOMLEFT", L / ne, T / ne }) end
end

function W.ScaleGrip(parent, key, getTarget, keepTopLeft, onMoved)
	local g = CreateFrame("Button", nil, parent)
	g:SetSize(18, 18)
	g:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -1, 1)
	g:SetFrameLevel((parent:GetFrameLevel() or 1) + 50)
	g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	g:RegisterForClicks("RightButtonUp")
	local function Target()
		return (type(getTarget) == "function" and getTarget()) or getTarget or parent
	end
	local function Key() return type(key) == "function" and key() or key end
	local function Keep() if type(keepTopLeft) == "function" then return keepTopLeft() end return keepTopLeft end
	local function Save(scale)
		DH.settings.scales = DH.settings.scales or {}
		DH.settings.scales[Key()] = scale
	end
	g:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then return end
		local t = Target()
		if not t then return end
		local cx, cy = GetCursorPosition()
		self.drag = { x = cx, y = cy, s = t:GetScale(), w = math.max(100, t:GetWidth() * t:GetEffectiveScale()) }
		self:SetScript("OnUpdate", function()
			local d = self.drag
			if not d then return end
			local nx, ny = GetCursorPosition()
			local delta = ((nx - d.x) + (d.y - ny)) / 2
			local ns = d.s * (d.w + delta) / d.w
			ns = math.floor(ns * 100 + 0.5) / 100
			ns = math.max(W.MIN_SCALE, math.min(W.MAX_SCALE, ns))
			if math.abs(ns - t:GetScale()) >= 0.01 then
				W.SetScaleKeep(t, ns, Keep(), onMoved)
				Save(ns)
			end
		end)
	end)
	g:SetScript("OnMouseUp", function(self)
		self.drag = nil
		self:SetScript("OnUpdate", nil)
		DH:RequestRefresh()
	end)
	g:SetScript("OnClick", function()
		local t = Target()
		if not t then return end
		W.SetScaleKeep(t, 1, Keep(), onMoved)
		Save(nil)
		DH:RequestRefresh()
	end)
	g:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
		GameTooltip:AddLine("Fenstergröße", 0, 1, 0.59)
		GameTooltip:AddLine("Ziehen: größer / kleiner", 1, 1, 1)
		GameTooltip:AddLine("Rechtsklick: Standardgröße", 1, 1, 1)
		GameTooltip:Show()
	end)
	g:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return g
end
