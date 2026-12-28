local _, DarkMode = ...
local DMColorModes = {"Dark", "More Dark", "Darker", "More Darker", "Black", "ClassColor", "Custom", "Off"}
local DMColorModeIDs = {}
for i, v in ipairs(DMColorModes) do
	DMColorModeIDs[v] = i
end

local DMDROPDOWNWIDTH = 148
local DMSWATCHSIZE = 22
local DMDEFAULTWIDTH = 760
local DMMINWIDTH = 620
local dmChoices = {}
local dmSwatches = {}
local dmLinked = {}
local dmSyncControls = {}
local dmSettings = nil
local dmMatrix = nil
local dmDesignCards = nil
local DMVALIDDESIGNS = {
	["modern"] = true,
	["materialdark"] = true,
	["materiallight"] = true,
	["forever"] = true,
}

for i, v in ipairs(DMColorModes) do
	tinsert(dmChoices, {
		["value"] = i,
		["label"] = "LID_" .. v,
	})
end

local dmQuestChoices = {{["value"] = 0, ["label"] = "LID_QUESTBACKGROUNDWINDOWCOLOR"}}
for _, choice in ipairs(dmChoices) do
	tinsert(dmQuestChoices, choice)
end

local dmDragonChoices = {
	{["value"] = 1, ["label"] = "LID_Off"},
	{["value"] = 2, ["label"] = "LID_PLAYERDRAGONELITE"},
	{["value"] = 3, ["label"] = "LID_PLAYERDRAGONRARE"},
	{["value"] = 4, ["label"] = "LID_PLAYERDRAGONRAREELITE"},
}

local dmDarkenChoices = {
	{["value"] = 0, ["label"] = "LID_Off"},
	{["value"] = 1, ["label"] = "LID_DARKENSPELLS_PERMANENT"},
	{["value"] = 2, ["label"] = "LID_DARKENSPELLS_AUTOMATIC"},
}

local DMDesignOptions = {
	{["value"] = "modern", ["label"] = "LID_DESIGNMODERN", ["desc"] = "LID_DESIGNMODERN_DESC"},
	{["value"] = "materialdark", ["label"] = "LID_DESIGNMATERIALDARK", ["desc"] = "LID_DESIGNMATERIALDARK_DESC"},
	{["value"] = "materiallight", ["label"] = "LID_DESIGNMATERIALLIGHT", ["desc"] = "LID_DESIGNMATERIALLIGHT_DESC"},
	{["value"] = "forever", ["label"] = "LID_DESIGNFOREVER", ["desc"] = "LID_DESIGNFOREVER_DESC"},
}

DarkMode.LANGUAGES = {{"English", "enUS"}, {"Deutsch", "deDE"}, {"Español (España)", "esES"}, {"Español (México)", "esMX"}, {"Français", "frFR"}, {"Italiano", "itIT"}, {"한국어", "koKR"}, {"Português (Brasil)", "ptBR"}, {"Русский", "ruRU"}, {"简体中文", "zhCN"}, {"繁體中文", "zhTW"}}
DarkMode.LanguageNames = {}
for _, info in ipairs(DarkMode.LANGUAGES) do
	DarkMode.LanguageNames[info[2]] = info[1]
end

function DarkMode:GetDesign()
	local value = type(DMTAB) == "table" and DMTAB["DESIGN"] or nil
	if type(value) ~= "string" or not DMVALIDDESIGNS[value] then value = "modern" end
	return value
end

function DarkMode:SetDesign(value, fromShared)
	if type(value) ~= "string" or not DMVALIDDESIGNS[value] then value = "modern" end
	DMTAB = DMTAB or {}
	DMTAB["DESIGN"] = value
	if DarkMode.SetUIDesign ~= nil then DarkMode:SetUIDesign(value) end
	if dmSettings ~= nil and dmSettings.SetDesign ~= nil then dmSettings:SetDesign(value) end
	if dmDesignCards ~= nil and dmDesignCards.SetValue ~= nil and dmDesignCards.value ~= value then dmDesignCards:SetValue(value) end
	if not fromShared and DarkMode.SetSharedSetting ~= nil then DarkMode:SetSharedSetting("DESIGN", value) end
end

if DarkMode.RegisterSharedSettings ~= nil then
	DarkMode:RegisterSharedSettings({
		["rawKeys"] = {"DESIGN"},
		["getDB"] = function() return DMTAB end,
		["get"] = function(key)
			if key == "DESIGN" then return DarkMode:GetDesign() end
			return nil
		end,
		["set"] = function(key, value)
			DMTAB = DMTAB or {}
			DMTAB[key] = value
		end,
		["onChange"] = function(key, value)
			if key == "DESIGN" then DarkMode:SetDesign(value, true) end
		end,
	})
end

function DarkMode:GetLanguage()
	local lang = type(DMTAB) == "table" and DMTAB["LANGUAGE"] or nil
	if lang ~= nil and DarkMode.LanguageNames[lang] ~= nil then return lang end
	if DarkMode.LanguageNames[GetLocale()] ~= nil then return GetLocale() end
	return "enUS"
end

function DarkMode:GetLanguageName(lang)
	lang = lang or DarkMode:GetLanguage()
	return DarkMode.LanguageNames[lang] or lang
end

DarkMode.LibTrans = DarkMode.Trans
function DarkMode:Trans(key, lang, ...)
	return DarkMode.LibTrans(self, key, lang or DarkMode:GetLanguage(), ...)
end

function DarkMode:SetLanguage(lang)
	if DarkMode.LanguageNames[lang] == nil or lang == DarkMode:GetLanguage() then return end
	DMTAB = DMTAB or {}
	if lang == GetLocale() then
		DMTAB["LANGUAGE"] = nil
	else
		DMTAB["LANGUAGE"] = lang
	end

	DarkMode:RefreshLanguage()
end

local function DMSetSolidColor(texture, r, g, b, a)
	if texture == nil then return end
	if texture.SetColorTexture then
		texture:SetColorTexture(r, g, b, a)
	else
		texture:SetTexture(r, g, b, a)
	end
end

local function DMAddBorder(frame, thickness)
	local t = thickness or 1
	local edges = {}
	edges.top = frame:CreateTexture(nil, "OVERLAY")
	edges.top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	edges.top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	edges.top:SetHeight(t)
	edges.bottom = frame:CreateTexture(nil, "OVERLAY")
	edges.bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	edges.bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	edges.bottom:SetHeight(t)
	edges.left = frame:CreateTexture(nil, "OVERLAY")
	edges.left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -t)
	edges.left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, t)
	edges.left:SetWidth(t)
	edges.right = frame:CreateTexture(nil, "OVERLAY")
	edges.right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -t)
	edges.right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, t)
	edges.right:SetWidth(t)
	function edges:SetColor(r, g, b, a)
		DMSetSolidColor(self.top, r, g, b, a)
		DMSetSolidColor(self.bottom, r, g, b, a)
		DMSetSolidColor(self.left, r, g, b, a)
		DMSetSolidColor(self.right, r, g, b, a)
	end

	function edges:SetShown(shown)
		self.top:SetShown(shown)
		self.bottom:SetShown(shown)
		self.left:SetShown(shown)
		self.right:SetShown(shown)
	end

	return edges
end

local function DMApplySurface(frame, p, bgColor, borderColor, radius)
	local UI = DarkMode.UI
	local modern = p.native ~= true
	if frame.dmRoundBorder == nil and UI ~= nil and UI.CreateRoundShape ~= nil then
		local r = radius or UI.RADIUS.panel
		frame.dmRoundBorder = UI:CreateRoundShape(frame, "BACKGROUND", -8, r, frame, 0)
		frame.dmRoundBg = UI:CreateRoundShape(frame, "BACKGROUND", -7, math.max(1, r - 1), frame, 1)
	end

	if modern and frame.dmRoundBorder ~= nil then
		if frame.dmBg then frame.dmBg:Hide() end
		if frame.dmBorder then frame.dmBorder:SetShown(false) end
		frame.dmRoundBorder:SetShown(true)
		frame.dmRoundBg:SetShown(true)
		frame.dmRoundBorder:Paint(borderColor)
		frame.dmRoundBg:Paint(bgColor)
	else
		if frame.dmRoundBorder then frame.dmRoundBorder:SetShown(false) end
		if frame.dmRoundBg then frame.dmRoundBg:SetShown(false) end
		if frame.dmBg then
			frame.dmBg:Show()
			DMSetSolidColor(frame.dmBg, unpack(bgColor))
		end

		if frame.dmBorder then
			frame.dmBorder:SetShown(true)
			frame.dmBorder:SetColor(unpack(borderColor))
		end
	end
end

local function DMCreatePopupMenu(win, width)
	local UI = DarkMode.UI
	local list = CreateFrame("Frame", nil, UIParent)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetToplevel(true)
	if list.SetClampedToScreen then list:SetClampedToScreen(true) end
	list:SetWidth(width)
	list:Hide()
	list.dmBg = list:CreateTexture(nil, "BACKGROUND")
	list.dmBg:SetAllPoints(list)
	list.dmBorder = DMAddBorder(list, 1)
	list.buttons = {}
	list.activeChoices = {}
	list.activeValue = nil
	list.onPick = nil

	function list:ApplyTheme(p)
		p = p or (UI and UI:GetPalette(win))
		if p == nil then return end
		DMApplySurface(self, p, p.cardBg or p.windowBg, p.cardBorder or p.windowBorder, UI and UI.RADIUS.panel or 6)
		for i = 1, #self.activeChoices do
			local btn = self.buttons[i]
			if btn then
				local isSel = self.activeChoices[i].value == self.activeValue
				DMSetSolidColor(btn.hl, unpack(p.rowHover))
				DMSetSolidColor(btn.selBg, unpack(p.accentSoft))
				btn.selBg:SetShown(isSel)
				btn.label:SetTextColor(unpack(isSel and p.textActive or p.text))
			end
		end
	end

	function list:OpenFor(anchor, choices, currentValue, onPick, menuWidth)
		if UI ~= nil and UI.openList == self and UI.openListOwner == anchor then
			UI:CloseDropdowns()
			return
		end

		local itemH = 22
		local w = menuWidth or width
		self:SetWidth(w)
		self.activeChoices = choices or {}
		self.activeValue = currentValue
		self.onPick = onPick
		for i = 1, #self.activeChoices do
			local choice = self.activeChoices[i]
			local btn = self.buttons[i]
			if btn == nil then
				btn = CreateFrame("Button", nil, self)
				btn:SetHeight(itemH)
				btn.selBg = btn:CreateTexture(nil, "BACKGROUND")
				btn.selBg:SetAllPoints(btn)
				btn.selBg:Hide()
				btn.hl = btn:CreateTexture(nil, "HIGHLIGHT")
				btn.hl:SetAllPoints(btn)
				btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
				btn.label:SetPoint("LEFT", btn, "LEFT", 8, 0)
				btn.label:SetPoint("RIGHT", btn, "RIGHT", -8, 0)
				btn.label:SetJustifyH("LEFT")
				btn.label:SetWordWrap(false)
				btn:SetScript("OnClick", function(sel)
					local cb = list.onPick
					local val = sel.choiceValue
					if UI and UI.CloseDropdowns then
						UI:CloseDropdowns()
					else
						list:Hide()
					end

					if cb then cb(val) end
				end)
				self.buttons[i] = btn
			end

			btn.choiceValue = choice.value
			btn:ClearAllPoints()
			btn:SetPoint("TOPLEFT", self, "TOPLEFT", 2, -(2 + (i - 1) * itemH))
			btn:SetPoint("TOPRIGHT", self, "TOPRIGHT", -2, -(2 + (i - 1) * itemH))
			btn.label:SetText(choice.rawLabel or DarkMode:Trans(choice.label))
			btn:Show()
		end

		for i = #self.activeChoices + 1, #self.buttons do
			self.buttons[i]:Hide()
		end

		self:SetHeight(#self.activeChoices * itemH + 4)
		self:ClearAllPoints()
		self:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
		self:ApplyTheme()
		if UI and UI.OpenDropdown then
			UI:OpenDropdown(self, anchor)
		else
			self:Show()
		end
	end

	return list
end

function DarkMode:AddLanguageButton(win)
	local parent = win.titleBar or win
	local button = DarkMode:CreateButton(nil, parent)
	button:SetSize(126, 20)
	button:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -4)
	if win.SkinButton then win:SkinButton(button) end
	local popup = DMCreatePopupMenu(win, 178)
	local choices = {}
	for _, info in ipairs(DarkMode.LANGUAGES) do
		tinsert(choices, {
			["value"] = info[2],
			["rawLabel"] = format("%s (%s)", info[1], info[2]),
		})
	end

	button:SetScript("OnClick", function(sel)
		popup:OpenFor(sel, choices, DarkMode:GetLanguage(), function(lang)
			DarkMode:SetLanguage(lang)
		end, 178)
	end)

	button:SetScript("OnEnter", function(sel)
		GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
		GameTooltip:SetText(DarkMode:Trans("LID_LANGUAGE"))
		GameTooltip:Show()
	end)

	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local function RefreshButton()
		button:SetText(DarkMode:GetLanguageName())
	end

	RefreshButton()
	win.Language = button
	win.LanguagePopup = popup
	return RefreshButton
end

function DarkMode:GetColorModes()
	return DMColorModes
end

function DarkMode:GetColorModeID(name)
	return DMColorModeIDs[name] or 1
end

local function DMEnableSave()
	if dmSettings == nil then return end
	if dmSettings.DMSave == nil then return end
	local save = dmSettings.DMSave
	if save:IsEnabled() then return end
	if InCombatLockdown() then
		save.dmEnableAfterCombat:RegisterEvent("PLAYER_REGEN_ENABLED")
		return
	end

	save:Enable()
end

local function DMUpdateShowErrors()
	if dmSettings == nil then return end
	if dmSettings.DMShowErrors == nil then return end
	if GetCVar("ScriptErrors") == "0" then
		dmSettings.DMShowErrors:Show()
	else
		dmSettings.DMShowErrors:Hide()
	end
end

local function DMUpdateSwatches()
	local custom = DarkMode:GetColorModeID("Custom")
	for i = 1, #dmSwatches do
		local btn = dmSwatches[i]
		if btn.dmalways or DarkMode:DMGV(btn.dmkey, 1) == custom then
			local r, g, b, a = DarkMode:GetCustomColor(btn.dmcolorkey)
			DMSetSolidColor(btn.dmfill, r, g, b, a)
			btn:Show()
		else
			btn:Hide()
		end
	end
end

local function DMSyncAllControls()
	for i = 1, #dmSyncControls do
		dmSyncControls[i]()
	end

	if dmMatrix and dmMatrix.Refresh then dmMatrix:Refresh() end
	DMUpdateSwatches()
	if dmSettings and dmSettings.UpdateDependencies then dmSettings:UpdateDependencies() end
	if DarkMode.UpdateTargetAuraPreview then DarkMode:UpdateTargetAuraPreview() end
end

local function DMGetCollapsed(key)
	if key == nil then return nil end
	if type(DMTAB) ~= "table" then return nil end
	if type(DMTAB["COLLAPSED"]) ~= "table" then return nil end
	return DMTAB["COLLAPSED"][key]
end

local function DMSetCollapsed(key, collapsed)
	if key == nil then return end
	if type(DMTAB) ~= "table" then return end
	if type(DMTAB["COLLAPSED"]) ~= "table" then DMTAB["COLLAPSED"] = {} end
	DMTAB["COLLAPSED"][key] = collapsed == true
end

function DarkMode:ShowColorPicker(r, g, b, a, changedCallback)
	if ColorPickerFrame.SetupColorPickerAndShow then
		local info = {}
		info.r = r
		info.g = g
		info.b = b
		info.swatchFunc = changedCallback
		info.hasOpacity = a ~= nil
		info.opacityFunc = changedCallback
		info.opacity = a
		self.previousValues = {
			r = info.r,
			g = info.g,
			b = info.b,
			a = info.opacity,
		}

		info.cancelFunc = nil
		info.extraInfo = "TEST"
		ColorPickerFrame:SetupColorPickerAndShow(info)
	else
		ColorPickerFrame.func = changedCallback
		ColorPickerFrame.opacityFunc = changedCallback
		ColorPickerFrame.swatchFunc = changedCallback
		ColorPickerFrame.hasOpacity, ColorPickerFrame.opacity = a ~= nil, 1 - a
		ColorPickerFrame.previousValues = {r, g, b, a}
		if ColorPickerFrame.SetColorRGB then
			ColorPickerFrame:SetColorRGB(r, g, b)
		elseif ColorPickerFrame.Content.ColorSwatchCurrent.SetColorTexture then
			ColorPickerFrame.Content.ColorSwatchCurrent:SetColorTexture(r, g, b)
		else
			DarkMode:MSG("Failed ColorPicker #1")
		end

		ColorPickerFrame.hasOpacity, ColorPickerFrame.opacity = a ~= nil, 1 - a
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
end

local function DMOpenCustomColorPicker(colorKey, onChanged)
	local r, g, b, a = DarkMode:GetCustomColor(colorKey)
	DarkMode:ShowColorPicker(r, g, b, a, function(restore)
		local newR, newG, newB, newA
		if restore then
			newR, newG, newB, newA = unpack(restore)
		else
			local OpacitySliderFrame = getglobal("OpacitySliderFrame")
			if OpacitySliderFrame then
				newA, newR, newG, newB = 1 - OpacitySliderFrame:GetValue(), ColorPickerFrame:GetColorRGB()
			elseif ColorPickerFrame.Content.ColorPicker.GetColorAlpha then
				newA, newR, newG, newB = ColorPickerFrame.Content.ColorPicker:GetColorAlpha(), ColorPickerFrame:GetColorRGB()
			else
				DarkMode:MSG("Failed ColorPicker #2")
			end
		end

		DarkMode:SetCustomColor(colorKey, newR, newG, newB, newA)
		DMSyncAllControls()
		if DarkMode.UpdateTargetAuraGlows then DarkMode:UpdateTargetAuraGlows() end
		if onChanged then onChanged() end
	end)
end

local function DMAddColorSwatch(holder, key, colorKey, always, cb)
	local btn = DarkMode:CreateButton("DMSettingsSwatch" .. key, holder, true)
	btn.dmalways = always
	btn:SetFrameLevel(holder:GetFrameLevel() + 5)
	btn:SetSize(DMSWATCHSIZE, DMSWATCHSIZE)
	btn:SetPoint("RIGHT", holder, "RIGHT", 0, 0)
	if cb then
		local function UpdateHitRect()
			cb:SetHitRectInsets(0, cb:GetWidth() - math.max(cb:GetWidth(), holder:GetWidth() - DMSWATCHSIZE - 4), 0, 0)
		end

		UpdateHitRect()
		holder:HookScript("OnSizeChanged", UpdateHitRect)
	end

	btn.dmborder = btn:CreateTexture(nil, "BACKGROUND")
	btn.dmborder:SetAllPoints(btn)
	DMSetSolidColor(btn.dmborder, 0.6, 0.6, 0.6, 1)
	btn.dmfill = btn:CreateTexture(nil, "ARTWORK")
	btn.dmfill:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
	btn.dmfill:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
	btn.dmhighlight = btn:CreateTexture(nil, "HIGHLIGHT")
	btn.dmhighlight:SetAllPoints(btn)
	DMSetSolidColor(btn.dmhighlight, 1, 1, 1, 0.25)
	btn.dmkey = key
	btn.dmcolorkey = colorKey
	btn:SetScript("OnEnter", function(sel)
		GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
		GameTooltip:SetText(DarkMode:Trans("LID_COLOR"))
		GameTooltip:Show()
	end)

	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	btn:SetScript("OnClick", function()
		DMOpenCustomColorPicker(colorKey, function()
			if btn.dmalways then DMEnableSave() end
		end)
	end)

	tinsert(dmSwatches, btn)
	return btn
end

local function DMAttachTooltip(frame, tooltipKey)
	if frame == nil or tooltipKey == nil then return end
	local function ShowTooltip(sel)
		GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
		GameTooltip:SetText(DarkMode:Trans(tooltipKey), 1, 1, 1, 1, true)
		GameTooltip:Show()
	end

	local function HideTooltip(sel)
		if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
	end

	frame:HookScript("OnEnter", ShowTooltip)
	frame:HookScript("OnLeave", HideTooltip)
	frame:HookScript("OnHide", HideTooltip)
end

local function DMAddCheckbox(key, default, func, added, tooltip)
	local cb = dmSettings:AddCheckbox({
		["label"] = "LID_" .. key,
		["search"] = key,
		["added"] = added,
		["tooltip"] = tooltip,
		["whatsNew"] = tooltip,
		["value"] = DarkMode:IsEnabled(key, default),
		["func"] = function(value)
			DarkMode:SetEnabled(key, value)
			if func then
				func(value)
			else
				DMEnableSave()
			end

			DMSyncAllControls()
		end,
	})

	if cb then
		tinsert(dmSyncControls, function()
			if cb.SetChecked then cb:SetChecked(DarkMode:IsEnabled(key, default)) end
		end)
	end

	return cb
end

local function DMSetColorModeValue(key, value)
	DarkMode:DMSV(key, value)
	DarkMode:UpdateColors()
	DMSyncAllControls()
	if key ~= "COLORMODEABTNS" then DMEnableSave() end
end

local function DMApplyGeneralColorMode(value)
	DarkMode:DMSV("COLORMODEG", value)
	for i = 1, #dmLinked do
		DarkMode:DMSV(dmLinked[i], value)
	end

	DarkMode:UpdateColors()
	DMSyncAllControls()
	DMEnableSave()
end

local function DMCreatePillButton(parent, text, onClick, win)
	local UI = DarkMode.UI
	local btn = CreateFrame("Button", nil, parent)
	btn:SetHeight(22)
	btn.dmBg = btn:CreateTexture(nil, "BACKGROUND")
	btn.dmBg:SetAllPoints(btn)
	btn.dmBorder = DMAddBorder(btn, 1)
	btn.hl = btn:CreateTexture(nil, "HIGHLIGHT")
	btn.hl:SetAllPoints(btn)
	btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	btn.label:SetPoint("CENTER", btn, "CENTER", 0, 0)
	btn.label:SetText(text or "")
	btn:SetWidth(math.max(54, (btn.label:GetStringWidth() or 40) + 16))
	btn:SetScript("OnClick", onClick)
	function btn:ApplyTheme(p)
		p = p or UI:GetPalette(win)
		DMApplySurface(self, p, p.pillBg, p.pillBorder, UI.RADIUS.control)
		DMSetSolidColor(self.hl, unpack(p.rowHover))
		self.label:SetTextColor(unpack(p.pillText))
	end

	function btn:SetLabelText(newText)
		self.label:SetText(newText or "")
		self:SetWidth(math.max(54, (self.label:GetStringWidth() or 40) + 16))
	end

	btn:ApplyTheme(UI:GetPalette(win))
	return btn
end

local function DMSetIcon(tex, path)
	if tex == nil or type(path) ~= "string" or path == "" then return false end
	tex:SetTexture(path)
	if string.find(string.lower(path), "interface\\icons\\", 1, true) then
		tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		tex:SetTexCoord(0, 1, 0, 1)
	end

	return true
end

local function DMChoiceLabel(choices, value)
	for i = 1, #choices do
		if choices[i].value == value then return DarkMode:Trans(choices[i].label) end
	end

	return tostring(value or "")
end

local function DMStepChoice(choices, value, delta)
	local idx = 1
	for i = 1, #choices do
		if choices[i].value == value then
			idx = i
			break
		end
	end

	idx = ((idx - 1 + delta) % #choices) + 1
	return choices[idx].value
end

local function DMCreateMatrixExtraRow(parent, win, extra, refreshAll)
	local UI = DarkMode.UI
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(24)
	row.extra = extra
	if extra.kind == "checkbox" then
		local cb = DarkMode:CreateCheckButton(UI:NextName(win, "DMMatExCB"), row)
		cb:SetSize(18, 18)
		cb:SetPoint("LEFT", row, "LEFT", 6, 0)
		local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		lbl:SetPoint("LEFT", cb, "RIGHT", 5, 0)
		lbl:SetPoint("RIGHT", row, "RIGHT", -6, 0)
		lbl:SetJustifyH("LEFT")
		lbl:SetWordWrap(false)
		lbl:SetText(DarkMode:Trans(extra.label))
		cb:SetScript("OnClick", function(sel)
			local v = sel:GetChecked() and true or false
			if extra.set then extra.set(v) end
			refreshAll()
		end)
		if win.SkinCheckButton then win:SkinCheckButton(cb) end
		row.cb = cb
		row.lbl = lbl
		function row:Refresh()
			local v = extra.get and extra.get() == true or false
			cb:SetChecked(v)
			local en = extra.isEnabled == nil or extra.isEnabled() == true
			if en then
				cb:Enable()
			else
				cb:Disable()
			end

			row:SetAlpha(en and 1 or 0.5)
		end

		function row:UpdateLabel()
			lbl:SetText(DarkMode:Trans(extra.label))
		end
	elseif extra.kind == "cycle" then
		local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		lbl:SetPoint("LEFT", row, "LEFT", 8, 0)
		lbl:SetJustifyH("LEFT")
		lbl:SetText(DarkMode:Trans(extra.label))
		local pill = DMCreatePillButton(row, "", function()
			local choices = extra.choices or {}
			if #choices == 0 then return end
			local cur = extra.get and extra.get() or choices[1].value
			local nextVal = DMStepChoice(choices, cur, 1)
			if extra.set then extra.set(nextVal) end
			refreshAll()
		end, win)
		pill:SetPoint("RIGHT", row, "RIGHT", -6, 0)
		lbl:SetPoint("RIGHT", pill, "LEFT", -8, 0)
		row.lbl = lbl
		row.pill = pill
		function row:Refresh()
			local cur = extra.get and extra.get() or nil
			pill:SetLabelText(DMChoiceLabel(extra.choices or {}, cur))
			local en = extra.isEnabled == nil or extra.isEnabled() == true
			pill:EnableMouse(en)
			row:SetAlpha(en and 1 or 0.5)
		end

		function row:UpdateLabel()
			lbl:SetText(DarkMode:Trans(extra.label))
			self:Refresh()
		end
	end

	if extra.desc then
		row:EnableMouse(true)
		row:SetScript("OnEnter", function(sel)
			GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
			GameTooltip:SetText(DarkMode:Trans(extra.label), 1, 1, 1)
			GameTooltip:AddLine(DarkMode:Trans(extra.desc), nil, nil, nil, true)
			GameTooltip:Show()
		end)
		row:SetScript("OnLeave", function(sel)
			if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
		end)
	end

	function row:ApplyTheme(p)
		if self.lbl then self.lbl:SetTextColor(unpack(p.text)) end
		if self.pill then self.pill:ApplyTheme(p) end
	end

	return row
end

local function DMBuildColorModesMatrix(win, groups)
	local UI = DarkMode.UI
	local offID = DarkMode:GetColorModeID("Off")
	local customID = DarkMode:GetColorModeID("Custom")
	local HEAD_H = 30
	local GEN_H = 34
	local COLHEAD_H = 20
	local ROW_H = 30
	local EXTRA_H = 24
	local GROUP_GAP = 10
	local COL_ACT = 46
	local COL_COLOR = 36
	local COL_MODE = 152
	local holder = CreateFrame("Frame", UI:NextName(win, "DMColorMatrix"), win.content)
	holder.groups = {}
	holder.filterText = ""
	holder.hasFilterMatch = true
	local popup = DMCreatePopupMenu(win, 134)
	holder.popup = popup
	local keywords = "colormode colormodeg general color modes " .. DarkMode:Trans("LID_COLORMODEG")

	local tb = CreateFrame("Frame", nil, holder)
	tb:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	tb:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
	tb:SetHeight(26)
	local summaryText = tb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	summaryText:SetPoint("LEFT", tb, "LEFT", 2, 0)

	local allOffBtn = DMCreatePillButton(tb, DarkMode:Trans("LID_COLORMODE_ALLOFF"), function()
		for _, gDef in ipairs(groups) do
			for _, rDef in ipairs(gDef.rows) do
				DarkMode:DMSV(rDef.key, offID)
			end
		end

		DarkMode:DMSV("COLORMODEG", offID)
		DarkMode:UpdateColors()
		DMSyncAllControls()
		DMEnableSave()
	end, win)
	allOffBtn:SetPoint("RIGHT", tb, "RIGHT", 0, 0)

	local applyGenBtn = DMCreatePillButton(tb, DarkMode:Trans("LID_COLORMODE_APPLYGENERAL"), function()
		DMApplyGeneralColorMode(DarkMode:DMGV("COLORMODEG", 1))
	end, win)
	applyGenBtn:SetPoint("RIGHT", allOffBtn, "LEFT", -6, 0)

	local genCard = CreateFrame("Frame", nil, holder)
	genCard:SetHeight(GEN_H)
	genCard.dmBg = genCard:CreateTexture(nil, "BACKGROUND")
	genCard.dmBg:SetAllPoints(genCard)
	genCard.dmBorder = DMAddBorder(genCard, 1)
	genCard.linkDot = genCard:CreateTexture(nil, "OVERLAY")
	genCard.linkDot:SetSize(5, 5)
	genCard.linkDot:SetPoint("LEFT", genCard, "LEFT", 4, 0)
	genCard.icon = genCard:CreateTexture(nil, "OVERLAY")
	genCard.icon:SetSize(18, 18)
	genCard.icon:SetPoint("LEFT", genCard, "LEFT", 11, 0)
	DMSetIcon(genCard.icon, "Interface\\Icons\\INV_Misc_Gem_01")
	genCard.title = genCard:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	genCard.title:SetPoint("LEFT", genCard, "LEFT", 35, 0)
	genCard.title:SetPoint("RIGHT", genCard, "RIGHT", -(COL_ACT + COL_COLOR + COL_MODE + 9), 0)
	genCard.title:SetJustifyH("LEFT")
	genCard.title:SetWordWrap(false)
	genCard.title:SetText(DarkMode:Trans("LID_COLORMODEG"))
	genCard:EnableMouse(true)
	genCard:SetScript("OnEnter", function(sel)
		GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
		GameTooltip:SetText(DarkMode:Trans("LID_COLORMODEG"), 1, 1, 1)
		GameTooltip:AddLine(DarkMode:Trans("LID_COLORMODE_LINKED_TIP"), 0.55, 0.82, 1, true)
		GameTooltip:Show()
	end)
	genCard:SetScript("OnLeave", function(sel)
		if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
	end)

	local genModeBox = CreateFrame("Frame", nil, genCard)
	genModeBox:SetSize(COL_MODE - 8, 22)
	genModeBox:SetPoint("CENTER", genCard, "RIGHT", -(COL_ACT + COL_COLOR + COL_MODE * 0.5 + 1), 0)

	local genPrevBtn = CreateFrame("Button", nil, genModeBox)
	genPrevBtn:SetSize(20, 22)
	genPrevBtn:SetPoint("LEFT", genModeBox, "LEFT", 0, 0)
	genPrevBtn.dmBg = genPrevBtn:CreateTexture(nil, "BACKGROUND")
	genPrevBtn.dmBg:SetAllPoints(genPrevBtn)
	genPrevBtn.dmBorder = DMAddBorder(genPrevBtn, 1)
	genPrevBtn.hl = genPrevBtn:CreateTexture(nil, "HIGHLIGHT")
	genPrevBtn.hl:SetAllPoints(genPrevBtn)
	genPrevBtn.txt = genPrevBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	genPrevBtn.txt:SetPoint("CENTER", genPrevBtn, "CENTER", 0, 0)
	genPrevBtn.txt:SetText("<")
	genPrevBtn:SetScript("OnClick", function()
		local cur = DarkMode:DMGV("COLORMODEG", 1)
		DMApplyGeneralColorMode(DMStepChoice(dmChoices, cur, -1))
	end)

	local genNextBtn = CreateFrame("Button", nil, genModeBox)
	genNextBtn:SetSize(20, 22)
	genNextBtn:SetPoint("RIGHT", genModeBox, "RIGHT", 0, 0)
	genNextBtn.dmBg = genNextBtn:CreateTexture(nil, "BACKGROUND")
	genNextBtn.dmBg:SetAllPoints(genNextBtn)
	genNextBtn.dmBorder = DMAddBorder(genNextBtn, 1)
	genNextBtn.hl = genNextBtn:CreateTexture(nil, "HIGHLIGHT")
	genNextBtn.hl:SetAllPoints(genNextBtn)
	genNextBtn.txt = genNextBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	genNextBtn.txt:SetPoint("CENTER", genNextBtn, "CENTER", 0, 0)
	genNextBtn.txt:SetText(">")
	genNextBtn:SetScript("OnClick", function()
		local cur = DarkMode:DMGV("COLORMODEG", 1)
		DMApplyGeneralColorMode(DMStepChoice(dmChoices, cur, 1))
	end)

	local genMidBtn = CreateFrame("Button", nil, genModeBox)
	genMidBtn:SetPoint("TOPLEFT", genPrevBtn, "TOPRIGHT", 2, 0)
	genMidBtn:SetPoint("BOTTOMRIGHT", genNextBtn, "BOTTOMLEFT", -2, 0)
	genMidBtn.dmBg = genMidBtn:CreateTexture(nil, "BACKGROUND")
	genMidBtn.dmBg:SetAllPoints(genMidBtn)
	genMidBtn.dmBorder = DMAddBorder(genMidBtn, 1)
	genMidBtn.hl = genMidBtn:CreateTexture(nil, "HIGHLIGHT")
	genMidBtn.hl:SetAllPoints(genMidBtn)
	genMidBtn.txt = genMidBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	genMidBtn.txt:SetPoint("LEFT", genMidBtn, "LEFT", 4, 0)
	genMidBtn.txt:SetPoint("RIGHT", genMidBtn, "RIGHT", -4, 0)
	genMidBtn.txt:SetJustifyH("CENTER")
	genMidBtn.txt:SetWordWrap(false)
	genMidBtn:SetScript("OnClick", function(sel)
		local cur = DarkMode:DMGV("COLORMODEG", 1)
		popup:OpenFor(sel, dmChoices, cur, function(val)
			DMApplyGeneralColorMode(val)
		end, math.max(126, genModeBox:GetWidth()))
	end)

	genCard.prevBtn = genPrevBtn
	genCard.nextBtn = genNextBtn
	genCard.midBtn = genMidBtn
	genCard.matched = true
	genCard.searchText = string.lower(DarkMode:Trans("LID_COLORMODEG") .. " colormodeg general")
	holder.generalCard = genCard

	local gearAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestLog-icon-setting") ~= nil
	local navAtlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("common-icon-forwardarrow") ~= nil

	for gIdx, gDef in ipairs(groups) do
		local gCard = CreateFrame("Frame", nil, holder)
		gCard.def = gDef
		gCard.collapsed = DMGetCollapsed("MAT_" .. gDef.key) == true
		gCard.dmBg = gCard:CreateTexture(nil, "BACKGROUND")
		gCard.dmBg:SetAllPoints(gCard)
		gCard.dmBorder = DMAddBorder(gCard, 1)

		local head = CreateFrame("Button", nil, gCard)
		head:SetPoint("TOPLEFT", gCard, "TOPLEFT", 1, -1)
		head:SetPoint("TOPRIGHT", gCard, "TOPRIGHT", -1, -1)
		head:SetHeight(HEAD_H)
		head.bg = head:CreateTexture(nil, "BACKGROUND")
		head.bg:SetAllPoints(head)
		head.hl = head:CreateTexture(nil, "HIGHLIGHT")
		head.hl:SetAllPoints(head)
		head.chev = head:CreateTexture(nil, "OVERLAY")
		head.chev:SetSize(14, 14)
		head.chev:SetPoint("LEFT", head, "LEFT", 7, 0)

		head.check = DarkMode:CreateCheckButton(UI:NextName(win, "DMMatGrpCB"), head)
		head.check:SetSize(20, 20)
		head.check:SetPoint("LEFT", head.chev, "RIGHT", 4, 0)
		if win.SkinCheckButton then win:SkinCheckButton(head.check) end
		head.check:SetScript("OnClick", function()
			local state = gCard:GetGroupState()
			local enableGroup = state ~= "all"
			local targetMode = DarkMode:DMGV("COLORMODEG", 1)
			if targetMode == offID then targetMode = 1 end
			for _, rWrap in ipairs(gCard.rows) do
				local r = rWrap.def
				if enableGroup then
					DarkMode:DMSV(r.key, r.enableValue ~= nil and r.enableValue or targetMode)
				else
					DarkMode:DMSV(r.key, offID)
				end
			end

			DarkMode:UpdateColors()
			DMSyncAllControls()
			DMEnableSave()
		end)

		local titleLeft = 52
		if gDef.icon then
			head.icon = head:CreateTexture(nil, "OVERLAY")
			head.icon:SetSize(16, 16)
			head.icon:SetPoint("LEFT", head.check, "RIGHT", 5, 0)
			DMSetIcon(head.icon, gDef.icon)
			titleLeft = 74
		end

		head.title = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		head.title:SetPoint("LEFT", head, "LEFT", titleLeft, 0)
		head.title:SetText(DarkMode:Trans(gDef.label))
		head.count = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		head.count:SetPoint("LEFT", head.title, "RIGHT", 8, 0)
		head:SetScript("OnClick", function()
			gCard.collapsed = not gCard.collapsed
			DMSetCollapsed("MAT_" .. gDef.key, gCard.collapsed)
			win:Layout()
		end)

		local colHead = CreateFrame("Frame", nil, gCard)
		colHead:SetPoint("TOPLEFT", gCard, "TOPLEFT", 1, -(1 + HEAD_H))
		colHead:SetPoint("TOPRIGHT", gCard, "TOPRIGHT", -1, -(1 + HEAD_H))
		colHead:SetHeight(COLHEAD_H)
		colHead.bg = colHead:CreateTexture(nil, "BACKGROUND")
		colHead.bg:SetAllPoints(colHead)
		colHead.sep = colHead:CreateTexture(nil, "ARTWORK")
		colHead.sep:SetPoint("BOTTOMLEFT", colHead, "BOTTOMLEFT", 0, 0)
		colHead.sep:SetPoint("BOTTOMRIGHT", colHead, "BOTTOMRIGHT", 0, 0)
		colHead.sep:SetHeight(1)

		colHead.nameLbl = colHead:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		colHead.nameLbl:SetPoint("LEFT", colHead, "LEFT", 10, 0)
		colHead.nameLbl:SetPoint("RIGHT", colHead, "RIGHT", -(COL_ACT + COL_COLOR + COL_MODE + 8), 0)
		colHead.nameLbl:SetJustifyH("LEFT")
		colHead.nameLbl:SetWordWrap(false)
		colHead.nameLbl:SetText(DarkMode:Trans("LID_COLORMODE_COL_ELEMENT"))

		colHead.colorLbl = colHead:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		colHead.colorLbl:SetWidth(COL_COLOR)
		colHead.colorLbl:SetPoint("RIGHT", colHead, "RIGHT", -COL_ACT, 0)
		colHead.colorLbl:SetJustifyH("CENTER")
		colHead.colorLbl:SetText(DarkMode:Trans("LID_COLORMODE_COL_COLOR"))

		colHead.modeLbl = colHead:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		colHead.modeLbl:SetWidth(COL_MODE)
		colHead.modeLbl:SetPoint("RIGHT", colHead, "RIGHT", -(COL_ACT + COL_COLOR), 0)
		colHead.modeLbl:SetJustifyH("CENTER")
		colHead.modeLbl:SetText(DarkMode:Trans("LID_COLORMODE_COL_MODE"))

		gCard.head = head
		gCard.colHead = colHead
		gCard.rows = {}
		keywords = keywords .. " " .. DarkMode:Trans(gDef.label)

		for rIdx, rDef in ipairs(gDef.rows) do
			if rDef.linked then tinsert(dmLinked, rDef.key) end
			local rWrap = CreateFrame("Frame", nil, gCard)
			rWrap.def = rDef
			rWrap.expanded = false
			rWrap.matched = true

			local rFrame = CreateFrame("Button", nil, rWrap)
			rFrame:SetPoint("TOPLEFT", rWrap, "TOPLEFT", 0, 0)
			rFrame:SetPoint("TOPRIGHT", rWrap, "TOPRIGHT", 0, 0)
			rFrame:SetHeight(ROW_H)
			rFrame.rowIndex = rIdx
			rFrame.bg = rFrame:CreateTexture(nil, "BACKGROUND")
			rFrame.bg:SetAllPoints(rFrame)
			rFrame.hl = rFrame:CreateTexture(nil, "HIGHLIGHT")
			rFrame.hl:SetAllPoints(rFrame)

			local leftOff = 10
			if rDef.icon then
				rFrame.icon = rFrame:CreateTexture(nil, "OVERLAY")
				rFrame.icon:SetSize(18, 18)
				rFrame.icon:SetPoint("LEFT", rFrame, "LEFT", leftOff, 0)
				DMSetIcon(rFrame.icon, rDef.icon)
				leftOff = leftOff + 24
			end

			local controlsW = COL_ACT + COL_COLOR + COL_MODE + 8
			rFrame.title = rFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
			rFrame.title:SetPoint("LEFT", rFrame, "LEFT", leftOff, 0)
			rFrame.title:SetPoint("RIGHT", rFrame, "RIGHT", -controlsW, 0)
			rFrame.title:SetJustifyH("LEFT")
			rFrame.title:SetWordWrap(false)
			rFrame.title:SetText(DarkMode:Trans(rDef.label))

			if rDef.linked then
				rFrame.linkDot = rFrame:CreateTexture(nil, "OVERLAY")
				rFrame.linkDot:SetSize(5, 5)
				rFrame.linkDot:SetPoint("LEFT", rFrame, "LEFT", 3, 0)
			end

			rFrame:SetScript("OnClick", function()
				if rDef.extras and #rDef.extras > 0 then
					rWrap.expanded = not rWrap.expanded
					holder:Refresh()
					win:Layout()
				elseif rDef.pageKey then
					win:SelectPage(rDef.pageKey)
				end
			end)
			rFrame:SetScript("OnEnter", function(sel)
				GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
				GameTooltip:SetText(DarkMode:Trans(rDef.legacyLabel or rDef.label), 1, 1, 1)
				if rDef.linked then GameTooltip:AddLine(DarkMode:Trans("LID_COLORMODE_LINKED_TIP"), 0.55, 0.82, 1, true) end
				GameTooltip:Show()
			end)
			rFrame:SetScript("OnLeave", function(sel)
				if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
			end)

			if rDef.pageKey then
				local navBtn = CreateFrame("Button", nil, rFrame)
				navBtn:SetSize(18, 18)
				navBtn:SetPoint("RIGHT", rFrame, "RIGHT", -4, 0)
				navBtn.tex = navBtn:CreateTexture(nil, "ARTWORK")
				navBtn.tex:SetPoint("CENTER", navBtn, "CENTER", 0, 0)
				navBtn.tex:SetSize(14, 14)
				navBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
				navBtn:SetScript("OnClick", function() win:SelectPage(rDef.pageKey) end)
				navBtn:SetScript("OnEnter", function(sel)
					sel.hovered = true
					local pal = UI:GetPalette(win)
					if pal.native ~= true and UI.MEDIA ~= nil then sel.tex:SetVertexColor(pal.accent[1], pal.accent[2], pal.accent[3], 1) end
					GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
					GameTooltip:SetText(DarkMode:Trans("LID_OPENPAGE"), 1, 1, 1)
					if rDef.pageLabel then GameTooltip:AddLine(DarkMode:Trans(rDef.pageLabel), 0.78, 0.86, 0.96, true) end
					GameTooltip:Show()
				end)
				navBtn:SetScript("OnLeave", function(sel)
					sel.hovered = false
					local pal = UI:GetPalette(win)
					if pal.native ~= true and UI.MEDIA ~= nil then sel.tex:SetVertexColor(pal.muted[1], pal.muted[2], pal.muted[3], 1) end
					if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
				end)
				rFrame.navBtn = navBtn
			end

			if rDef.extras and #rDef.extras > 0 then
				local cfgBtn = CreateFrame("Button", nil, rFrame)
				cfgBtn:SetSize(18, 18)
				cfgBtn:SetPoint("RIGHT", rFrame, "RIGHT", -24, 0)
				cfgBtn.tex = cfgBtn:CreateTexture(nil, "ARTWORK")
				cfgBtn.tex:SetAllPoints(cfgBtn)
				if gearAtlas and cfgBtn.tex.SetAtlas then
					cfgBtn.tex:SetAtlas("QuestLog-icon-setting")
				else
					cfgBtn.tex:SetTexture("Interface\\Buttons\\UI-OptionsButton")
				end

				cfgBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
				cfgBtn:SetScript("OnClick", function()
					rWrap.expanded = not rWrap.expanded
					holder:Refresh()
					win:Layout()
				end)
				cfgBtn:SetScript("OnEnter", function(sel)
					GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
					GameTooltip:SetText(DarkMode:Trans("LID_CONFIGURE"), 1, 1, 1)
					GameTooltip:Show()
				end)
				cfgBtn:SetScript("OnLeave", function(sel)
					if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
				end)
				rFrame.cfgBtn = cfgBtn
			end

			local swatch = CreateFrame("Button", nil, rFrame)
			swatch:SetSize(20, 20)
			swatch:SetPoint("CENTER", rFrame, "RIGHT", -(COL_ACT + COL_COLOR * 0.5), 0)
			swatch.dmborder = swatch:CreateTexture(nil, "BACKGROUND")
			swatch.dmborder:SetAllPoints(swatch)
			swatch.dmfill = swatch:CreateTexture(nil, "ARTWORK")
			swatch.dmfill:SetPoint("TOPLEFT", swatch, "TOPLEFT", 1, -1)
			swatch.dmfill:SetPoint("BOTTOMRIGHT", swatch, "BOTTOMRIGHT", -1, 1)
			swatch.hl = swatch:CreateTexture(nil, "HIGHLIGHT")
			swatch.hl:SetAllPoints(swatch)
			DMSetSolidColor(swatch.hl, 1, 1, 1, 0.25)
			swatch:SetScript("OnEnter", function(sel)
				GameTooltip:SetOwner(sel, "ANCHOR_RIGHT")
				GameTooltip:SetText(DarkMode:Trans("LID_COLOR"))
				GameTooltip:Show()
			end)
			swatch:SetScript("OnLeave", function(sel)
				if GameTooltip:GetOwner() == sel then GameTooltip:Hide() end
			end)
			swatch:SetScript("OnClick", function()
				DMOpenCustomColorPicker(rDef.colorKey)
			end)
			rFrame.swatch = swatch

			local swatchDash = rFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			swatchDash:SetPoint("CENTER", rFrame, "RIGHT", -(COL_ACT + COL_COLOR * 0.5), 0)
			swatchDash:SetText("-")
			rFrame.swatchDash = swatchDash

			local modeChoices = rDef.choices or dmChoices
			local modeBox = CreateFrame("Frame", nil, rFrame)
			modeBox:SetSize(COL_MODE - 8, 22)
			modeBox:SetPoint("CENTER", rFrame, "RIGHT", -(COL_ACT + COL_COLOR + COL_MODE * 0.5), 0)

			local prevBtn = CreateFrame("Button", nil, modeBox)
			prevBtn:SetSize(20, 22)
			prevBtn:SetPoint("LEFT", modeBox, "LEFT", 0, 0)
			prevBtn.dmBg = prevBtn:CreateTexture(nil, "BACKGROUND")
			prevBtn.dmBg:SetAllPoints(prevBtn)
			prevBtn.dmBorder = DMAddBorder(prevBtn, 1)
			prevBtn.hl = prevBtn:CreateTexture(nil, "HIGHLIGHT")
			prevBtn.hl:SetAllPoints(prevBtn)
			prevBtn.txt = prevBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			prevBtn.txt:SetPoint("CENTER", prevBtn, "CENTER", 0, 0)
			prevBtn.txt:SetText("<")
			prevBtn:SetScript("OnClick", function()
				local cur = DarkMode:DMGV(rDef.key, rDef.default)
				DMSetColorModeValue(rDef.key, DMStepChoice(modeChoices, cur, -1))
			end)

			local nextBtn = CreateFrame("Button", nil, modeBox)
			nextBtn:SetSize(20, 22)
			nextBtn:SetPoint("RIGHT", modeBox, "RIGHT", 0, 0)
			nextBtn.dmBg = nextBtn:CreateTexture(nil, "BACKGROUND")
			nextBtn.dmBg:SetAllPoints(nextBtn)
			nextBtn.dmBorder = DMAddBorder(nextBtn, 1)
			nextBtn.hl = nextBtn:CreateTexture(nil, "HIGHLIGHT")
			nextBtn.hl:SetAllPoints(nextBtn)
			nextBtn.txt = nextBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			nextBtn.txt:SetPoint("CENTER", nextBtn, "CENTER", 0, 0)
			nextBtn.txt:SetText(">")
			nextBtn:SetScript("OnClick", function()
				local cur = DarkMode:DMGV(rDef.key, rDef.default)
				DMSetColorModeValue(rDef.key, DMStepChoice(modeChoices, cur, 1))
			end)

			local midBtn = CreateFrame("Button", nil, modeBox)
			midBtn:SetPoint("TOPLEFT", prevBtn, "TOPRIGHT", 2, 0)
			midBtn:SetPoint("BOTTOMRIGHT", nextBtn, "BOTTOMLEFT", -2, 0)
			midBtn.dmBg = midBtn:CreateTexture(nil, "BACKGROUND")
			midBtn.dmBg:SetAllPoints(midBtn)
			midBtn.dmBorder = DMAddBorder(midBtn, 1)
			midBtn.hl = midBtn:CreateTexture(nil, "HIGHLIGHT")
			midBtn.hl:SetAllPoints(midBtn)
			midBtn.txt = midBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
			midBtn.txt:SetPoint("LEFT", midBtn, "LEFT", 4, 0)
			midBtn.txt:SetPoint("RIGHT", midBtn, "RIGHT", -4, 0)
			midBtn.txt:SetJustifyH("CENTER")
			midBtn.txt:SetWordWrap(false)
			midBtn:SetScript("OnClick", function(sel)
				local cur = DarkMode:DMGV(rDef.key, rDef.default)
				popup:OpenFor(sel, modeChoices, cur, function(val)
					DMSetColorModeValue(rDef.key, val)
				end, math.max(126, modeBox:GetWidth()))
			end)

			rFrame.modeBox = modeBox
			rFrame.prevBtn = prevBtn
			rFrame.nextBtn = nextBtn
			rFrame.midBtn = midBtn
			rFrame.modeChoices = modeChoices

			rWrap.rowFrame = rFrame
			rWrap.extraRows = {}
			if rDef.extras and #rDef.extras > 0 then
				local drawer = CreateFrame("Frame", nil, rWrap)
				drawer:SetPoint("TOPLEFT", rWrap, "TOPLEFT", 18, -ROW_H)
				drawer:SetPoint("TOPRIGHT", rWrap, "TOPRIGHT", -6, -ROW_H)
				drawer.bg = drawer:CreateTexture(nil, "BACKGROUND")
				drawer.bg:SetAllPoints(drawer)
				drawer.bar = drawer:CreateTexture(nil, "ARTWORK")
				drawer.bar:SetPoint("TOPLEFT", drawer, "TOPLEFT", 0, 0)
				drawer.bar:SetPoint("BOTTOMLEFT", drawer, "BOTTOMLEFT", 0, 0)
				drawer.bar:SetWidth(2)
				for eIdx, ex in ipairs(rDef.extras) do
					local er = DMCreateMatrixExtraRow(drawer, win, ex, DMSyncAllControls)
					er:SetPoint("TOPLEFT", drawer, "TOPLEFT", 4, -(2 + (eIdx - 1) * EXTRA_H))
					er:SetPoint("TOPRIGHT", drawer, "TOPRIGHT", -2, -(2 + (eIdx - 1) * EXTRA_H))
					rWrap.extraRows[eIdx] = er
					keywords = keywords .. " " .. DarkMode:Trans(ex.label) .. " " .. (ex.search or "")
				end

				drawer:SetHeight(#rDef.extras * EXTRA_H + 4)
				drawer:Hide()
				rWrap.drawer = drawer
			end

			local legacyText = rDef.legacyLabel and DarkMode:Trans(rDef.legacyLabel) or ""
			local rowKw = string.lower(DarkMode:Trans(rDef.label) .. " " .. legacyText .. " " .. rDef.key .. " " .. (rDef.search or "") .. " " .. DarkMode:Trans(gDef.label))
			for _, ex in ipairs(rDef.extras or {}) do
				rowKw = rowKw .. " " .. string.lower(DarkMode:Trans(ex.label) .. " " .. (ex.search or ""))
			end

			rWrap.searchText = rowKw
			keywords = keywords .. " " .. DarkMode:Trans(rDef.label) .. " " .. legacyText .. " " .. rDef.key
			gCard.rows[rIdx] = rWrap
		end

		function gCard:GetGroupState()
			local total, active = #self.rows, 0
			for _, rWrap in ipairs(self.rows) do
				if DarkMode:DMGV(rWrap.def.key, rWrap.def.default) ~= offID then active = active + 1 end
			end

			if total == 0 or active == 0 then return "none", 0, total end
			if active == total then return "all", active, total end
			return "some", active, total
		end

		holder.groups[gIdx] = gCard
	end

	function holder:ApplyTheme(p)
		p = p or UI:GetPalette(win)
		summaryText:SetTextColor(unpack(p.muted))
		applyGenBtn:ApplyTheme(p)
		allOffBtn:ApplyTheme(p)
		popup:ApplyTheme(p)
		local genCur = DarkMode:DMGV("COLORMODEG", 1)
		local genActive = genCur ~= offID
		DMApplySurface(genCard, p, p.cardHead, p.cardBorder, UI.RADIUS.panel)
		DMSetSolidColor(genCard.linkDot, p.accent[1], p.accent[2], p.accent[3], genActive and 0.95 or 0.35)
		genCard.title:SetTextColor(unpack(p.labelText or p.textActive))
		for _, b in ipairs({genCard.prevBtn, genCard.nextBtn, genCard.midBtn}) do
			DMApplySurface(b, p, p.pillBg, p.pillBorder, UI.RADIUS.control)
			DMSetSolidColor(b.hl, unpack(p.rowHover))
		end

		genCard.prevBtn.txt:SetTextColor(unpack(p.muted))
		genCard.nextBtn.txt:SetTextColor(unpack(p.muted))
		genCard.midBtn.txt:SetTextColor(unpack(genActive and p.pillText or p.disabled))
		local modern = p.native ~= true
		for _, gCard in ipairs(self.groups) do
			DMApplySurface(gCard, p, p.cardBg, p.cardBorder, UI.RADIUS.panel)
			if gCard.head.roundBg == nil and UI.CreateRoundShape ~= nil then
				gCard.head.roundBg = UI:CreateRoundShape(gCard.head, "BACKGROUND", -6, UI.RADIUS.panel - 1, gCard.head, 0)
			end

			if modern and gCard.head.roundBg ~= nil then
				gCard.head.bg:Hide()
				gCard.head.roundBg:SetShown(true)
				gCard.head.roundBg:Paint(p.cardHead)
			else
				if gCard.head.roundBg then gCard.head.roundBg:SetShown(false) end
				gCard.head.bg:Show()
				DMSetSolidColor(gCard.head.bg, unpack(p.cardHead))
			end

			DMSetSolidColor(gCard.head.hl, unpack(p.rowHover))
			gCard.head.title:SetTextColor(unpack(p.labelText or p.textActive))
			gCard.head.count:SetTextColor(unpack(p.accent))
			local open = self.filterText ~= "" or not gCard.collapsed
			if modern and UI.MEDIA ~= nil then
				gCard.head.chev:SetTexture(UI.MEDIA .. "chevron")
				gCard.head.chev:SetVertexColor(p.muted[1], p.muted[2], p.muted[3], 1)
				pcall(gCard.head.chev.SetRotation, gCard.head.chev, open and 0 or (math.pi / 2))
			else
				gCard.head.chev:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
				gCard.head.chev:SetVertexColor(1, 1, 1, 1)
				pcall(gCard.head.chev.SetRotation, gCard.head.chev, 0)
			end

			DMSetSolidColor(gCard.colHead.bg, unpack(p.cardSubHead))
			DMSetSolidColor(gCard.colHead.sep, unpack(p.cardBorder))
			gCard.colHead.nameLbl:SetTextColor(unpack(p.muted))
			gCard.colHead.modeLbl:SetTextColor(unpack(p.muted))
			gCard.colHead.colorLbl:SetTextColor(unpack(p.muted))

			for _, rWrap in ipairs(gCard.rows) do
				local rf = rWrap.rowFrame
				local curVal = DarkMode:DMGV(rWrap.def.key, rWrap.def.default)
				local active = curVal ~= offID
				DMSetSolidColor(rf.bg, unpack((rf.rowIndex or 1) % 2 == 0 and p.rowEven or p.rowOdd))
				DMSetSolidColor(rf.hl, unpack(p.rowHover))
				rf.title:SetTextColor(unpack(active and p.text or p.disabled))
				if rf.linkDot then DMSetSolidColor(rf.linkDot, p.accent[1], p.accent[2], p.accent[3], active and 0.85 or 0.3) end
				for _, b in ipairs({rf.prevBtn, rf.nextBtn, rf.midBtn}) do
					DMApplySurface(b, p, p.pillBg, p.pillBorder, UI.RADIUS.control)
					DMSetSolidColor(b.hl, unpack(p.rowHover))
				end

				rf.prevBtn.txt:SetTextColor(unpack(p.muted))
				rf.nextBtn.txt:SetTextColor(unpack(p.muted))
				rf.midBtn.txt:SetTextColor(unpack(active and p.pillText or p.disabled))
				DMSetSolidColor(rf.swatch.dmborder, unpack(p.cardBorder))
				rf.swatchDash:SetTextColor(unpack(p.disabled))
				if rf.cfgBtn then rf.cfgBtn.tex:SetVertexColor(unpack(rWrap.expanded and p.accent or {1, 1, 1, 1})) end
				if rf.navBtn then
					if modern and UI.MEDIA ~= nil then
						rf.navBtn.tex:SetSize(14, 14)
						rf.navBtn.tex:SetTexture(UI.MEDIA .. "chevron")
						pcall(rf.navBtn.tex.SetRotation, rf.navBtn.tex, math.pi / 2)
						local nc = rf.navBtn.hovered and p.accent or p.muted
						rf.navBtn.tex:SetVertexColor(nc[1], nc[2], nc[3], 1)
					else
						rf.navBtn.tex:SetSize(16, 16)
						if navAtlas and rf.navBtn.tex.SetAtlas then
							rf.navBtn.tex:SetAtlas("common-icon-forwardarrow")
						else
							rf.navBtn.tex:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
						end

						pcall(rf.navBtn.tex.SetRotation, rf.navBtn.tex, 0)
						rf.navBtn.tex:SetVertexColor(1, 1, 1, 1)
					end
				end

				if rWrap.drawer then
					DMSetSolidColor(rWrap.drawer.bg, unpack(p.drawerBg))
					DMSetSolidColor(rWrap.drawer.bar, unpack(p.accent))
				end

				for _, er in ipairs(rWrap.extraRows) do
					if er.ApplyTheme then er:ApplyTheme(p) end
				end
			end
		end
	end

	function holder:Refresh()
		local p = UI:GetPalette(win)
		self:ApplyTheme(p)
		local genCur = DarkMode:DMGV("COLORMODEG", 1)
		local genActive = genCur ~= offID
		genCard.icon:SetDesaturated(not genActive)
		genCard.icon:SetAlpha(genActive and 1 or 0.5)
		genCard.midBtn.txt:SetText(DMChoiceLabel(dmChoices, genCur))
		genCard.midBtn.txt:SetTextColor(unpack(genActive and p.pillText or p.disabled))
		local totalRows, activeRows = 0, 0
		for _, gCard in ipairs(self.groups) do
			local state, active, total = gCard:GetGroupState()
			totalRows = totalRows + total
			activeRows = activeRows + active
			gCard.head.check.d4Partial = state == "some"
			gCard.head.check:SetChecked(state ~= "none")
			if p.native then
				local ct = gCard.head.check.GetCheckedTexture and gCard.head.check:GetCheckedTexture()
				if ct then
					ct:SetDesaturated(state == "some")
					ct:SetAlpha(state == "some" and 0.55 or 1)
				end
			elseif gCard.head.check.d4RefreshSkin then
				gCard.head.check.d4RefreshSkin()
			end

			gCard.head.count:SetText(format("%d/%d", active, total))
			for _, rWrap in ipairs(gCard.rows) do
				local rDef = rWrap.def
				local rf = rWrap.rowFrame
				local curVal = DarkMode:DMGV(rDef.key, rDef.default)
				local activeRow = curVal ~= offID
				if rf.icon then
					rf.icon:SetDesaturated(not activeRow)
					rf.icon:SetAlpha(activeRow and 1 or 0.45)
				end

				rf.title:SetTextColor(unpack(activeRow and p.text or p.disabled))
				rf.midBtn.txt:SetText(DMChoiceLabel(rf.modeChoices, curVal))
				rf.midBtn.txt:SetTextColor(unpack(activeRow and p.pillText or p.disabled))
				if curVal == customID then
					local cr, cg, cb, ca = DarkMode:GetCustomColor(rDef.colorKey)
					DMSetSolidColor(rf.swatch.dmfill, cr, cg, cb, ca)
					rf.swatch:Show()
					rf.swatchDash:Hide()
				else
					rf.swatch:Hide()
					rf.swatchDash:Show()
				end

				if rf.cfgBtn then rf.cfgBtn.tex:SetVertexColor(unpack(rWrap.expanded and p.accent or {1, 1, 1, 1})) end
				for _, er in ipairs(rWrap.extraRows) do
					if er.Refresh then er:Refresh() end
				end
			end
		end

		summaryText:SetText(format(DarkMode:Trans("LID_COLORMODES_SUMMARY"), activeRows, totalRows))
	end

	function holder:OnFilter(query)
		self.filterText = string.lower(query or "")
		local anyMatch = self.filterText == ""
		genCard.matched = self.filterText == "" or string.find(genCard.searchText, self.filterText, 1, true) ~= nil
		if genCard.matched then anyMatch = true end
		for _, gCard in ipairs(self.groups) do
			local grpMatch = self.filterText == "" or string.find(string.lower(DarkMode:Trans(gCard.def.label)), self.filterText, 1, true) ~= nil
			local gAny = false
			for _, rWrap in ipairs(gCard.rows) do
				rWrap.matched = grpMatch or string.find(rWrap.searchText, self.filterText, 1, true) ~= nil
				if rWrap.matched then
					gAny = true
					anyMatch = true
				end
			end

			gCard.matched = gAny
		end

		self.hasFilterMatch = anyMatch
	end

	function holder:HasFilterMatch()
		return self.hasFilterMatch == true
	end

	function holder:OnLayout(availWidth)
		local w = math.max(340, availWidth or self:GetWidth())
		self:SetWidth(w)
		local y = 32
		local searching = self.filterText ~= ""
		if searching and not genCard.matched then
			genCard:Hide()
		else
			genCard:ClearAllPoints()
			genCard:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
			genCard:SetWidth(w)
			genCard:Show()
			y = y + GEN_H + GROUP_GAP
		end

		local p = UI:GetPalette(win)
		local modern = p.native ~= true
		for _, gCard in ipairs(self.groups) do
			if searching and not gCard.matched then
				gCard:Hide()
			else
				gCard:ClearAllPoints()
				gCard:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -y)
				gCard:SetWidth(w)
				local open = searching or not gCard.collapsed
				if modern and UI.MEDIA ~= nil then
					gCard.head.chev:SetTexture(UI.MEDIA .. "chevron")
					gCard.head.chev:SetVertexColor(p.muted[1], p.muted[2], p.muted[3], 1)
					pcall(gCard.head.chev.SetRotation, gCard.head.chev, open and 0 or (math.pi / 2))
				else
					gCard.head.chev:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
					gCard.head.chev:SetVertexColor(1, 1, 1, 1)
					pcall(gCard.head.chev.SetRotation, gCard.head.chev, 0)
				end

				local gy = 1 + HEAD_H
				if not open then
					gCard.colHead:Hide()
					for _, rWrap in ipairs(gCard.rows) do
						rWrap:Hide()
					end

					gCard:SetHeight(gy + 1)
					gCard:Show()
					y = y + gy + 1 + GROUP_GAP
				else
					gCard.colHead:Show()
					gy = gy + COLHEAD_H
					for _, rWrap in ipairs(gCard.rows) do
						if searching and not rWrap.matched then
							rWrap:Hide()
						else
							local rh = ROW_H
							if rWrap.drawer then
								local showDrawer = rWrap.expanded or (searching and rWrap.matched)
								rWrap.drawer:SetShown(showDrawer)
								if showDrawer then rh = rh + rWrap.drawer:GetHeight() + 3 end
							end

							rWrap:ClearAllPoints()
							rWrap:SetPoint("TOPLEFT", gCard, "TOPLEFT", 1, -gy)
							rWrap:SetPoint("TOPRIGHT", gCard, "TOPRIGHT", -1, -gy)
							rWrap:SetHeight(rh)
							rWrap:Show()
							gy = gy + rh
						end
					end

					gy = gy + 2
					gCard:SetHeight(gy)
					gCard:Show()
					y = y + gy + GROUP_GAP
				end
			end
		end

		local totalH = math.max(24, y)
		self:SetHeight(totalH)
		return totalH
	end

	function holder:UpdateLabel()
		applyGenBtn:SetLabelText(DarkMode:Trans("LID_COLORMODE_APPLYGENERAL"))
		allOffBtn:SetLabelText(DarkMode:Trans("LID_COLORMODE_ALLOFF"))
		genCard.title:SetText(DarkMode:Trans("LID_COLORMODEG"))
		genCard.searchText = string.lower(DarkMode:Trans("LID_COLORMODEG") .. " colormodeg general")
		for _, gCard in ipairs(self.groups) do
			gCard.head.title:SetText(DarkMode:Trans(gCard.def.label))
			gCard.colHead.nameLbl:SetText(DarkMode:Trans("LID_COLORMODE_COL_ELEMENT"))
			gCard.colHead.modeLbl:SetText(DarkMode:Trans("LID_COLORMODE_COL_MODE"))
			gCard.colHead.colorLbl:SetText(DarkMode:Trans("LID_COLORMODE_COL_COLOR"))
			for _, rWrap in ipairs(gCard.rows) do
				rWrap.rowFrame.title:SetText(DarkMode:Trans(rWrap.def.label))
				local legacyText = rWrap.def.legacyLabel and DarkMode:Trans(rWrap.def.legacyLabel) or ""
				local rowKw = string.lower(DarkMode:Trans(rWrap.def.label) .. " " .. legacyText .. " " .. rWrap.def.key .. " " .. (rWrap.def.search or "") .. " " .. DarkMode:Trans(gCard.def.label))
				for _, er in ipairs(rWrap.extraRows) do
					if er.UpdateLabel then er:UpdateLabel() end
					rowKw = rowKw .. " " .. string.lower(DarkMode:Trans(er.extra.label) .. " " .. (er.extra.search or ""))
				end

				rWrap.searchText = rowKw
			end
		end

		self:Refresh()
	end

	holder:Refresh()
	local totalH = holder:OnLayout(math.max(340, win.contentWidth - 8))
	UI:Add(win, holder, totalH, DarkMode:Trans("LID_COLORMODES"), true, keywords)
	return holder
end

local function DMBuildFooter()
	local footer = dmSettings:AddFooter({
		["height"] = 24,
		["showVersion"] = true,
	})

	dmSettings.DMSave = DarkMode:CreateReloadButton("DMSettingsSave", footer)
	dmSettings.DMSave:SetSize(100, 24)
	dmSettings.DMSave:SetPoint("LEFT", footer, "LEFT", 0, 0)
	dmSettings.DMSave:SetText(SAVE)
	dmSettings.DMSave:Disable()
	if dmSettings.SkinButton then dmSettings:SkinButton(dmSettings.DMSave) end
	local enableAfterCombat = CreateFrame("Frame")
	enableAfterCombat:SetScript("OnEvent", function(frame)
		frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
		DMEnableSave()
	end)
	dmSettings.DMSave.dmEnableAfterCombat = enableAfterCombat

	dmSettings.DMReload = DarkMode:CreateReloadButton("DMSettingsReload", footer)
	dmSettings.DMReload:SetSize(100, 24)
	dmSettings.DMReload:SetPoint("LEFT", dmSettings.DMSave, "RIGHT", 4, 0)
	dmSettings.DMReload:SetText(RELOADUI or "RELOADUI")
	if dmSettings.SkinButton then dmSettings:SkinButton(dmSettings.DMReload) end

	dmSettings.DMShowErrors = DarkMode:CreateButton("DMSettingsShowErrors", footer)
	dmSettings.DMShowErrors:SetSize(110, 24)
	dmSettings.DMShowErrors:SetPoint("LEFT", dmSettings.DMReload, "RIGHT", 4, 0)
	dmSettings.DMShowErrors:SetText("Show Errors")
	if dmSettings.SkinButton then dmSettings:SkinButton(dmSettings.DMShowErrors) end
	dmSettings.DMShowErrors:SetScript("OnClick", function()
		if GetCVar("ScriptErrors") == "0" then SetCVar("ScriptErrors", 1) end
		DMUpdateShowErrors()
	end)
end

local function DMAddPage(key, label, desc, navIcon, navSection)
	return dmSettings:AddCategory({
		["level"] = 1,
		["key"] = key,
		["label"] = label,
		["desc"] = desc,
		["search"] = key,
		["navIcon"] = navIcon,
		["navSection"] = navSection,
	})
end

local function DMAddSubCategory(key, label)
	return dmSettings:AddCategory({
		["level"] = 2,
		["key"] = key,
		["label"] = label,
		["search"] = key,
	})
end

local function DMAddDragonDropdown(key)
	local dd = dmSettings:AddDropdown({
		["label"] = "LID_" .. key,
		["search"] = key,
		["added"] = key ~= "PLAYERDRAGON" and "2026-12-01" or nil,
		["value"] = DarkMode:DMGV(key, 1),
		["width"] = DMDROPDOWNWIDTH,
		["choices"] = dmDragonChoices,
		["func"] = function(value)
			DarkMode:DMSV(key, value)
			DarkMode:UpdatePlayerDragon()
			DarkMode:UpdateTargetDragon()
			DMSyncAllControls()
		end,
	})

	if dd then
		tinsert(dmSyncControls, function()
			local cur = DarkMode:DMGV(key, 1)
			if dd.SetValue and dd.value ~= cur then dd:SetValue(cur) end
		end)
	end

	return dd
end

local function DMBuildMatrixGroups(masque, off)
	local actionExtras = {
		{
			["kind"] = "checkbox",
			["label"] = "LID_GRYPHONS",
			["search"] = "GRYPHONS",
			["get"] = function() return DarkMode:IsEnabled("GRYPHONS", true) end,
			["set"] = function(v)
				DarkMode:SetEnabled("GRYPHONS", v)
				DMEnableSave()
			end,
		},
	}
	if not masque then
		tinsert(actionExtras, {
			["kind"] = "checkbox",
			["label"] = "LID_MASKACTIONBUTTONS",
			["desc"] = "LID_MASKACTIONBUTTONS_TOOLTIP",
			["search"] = "MASKACTIONBUTTONS",
			["get"] = function() return DarkMode:IsEnabled("MASKACTIONBUTTONS", true) end,
			["set"] = function(v)
				DarkMode:SetEnabled("MASKACTIONBUTTONS", v)
				DMEnableSave()
			end,
		})
		tinsert(actionExtras, {
			["kind"] = "checkbox",
			["label"] = "LID_SHADOWACTIONBARS",
			["desc"] = "LID_SHADOWACTIONBARS_TOOLTIP",
			["search"] = "SHADOWACTIONBARS",
			["get"] = function() return DarkMode:IsEnabled("SHADOWACTIONBARS", false) end,
			["set"] = function(v)
				DarkMode:SetEnabled("SHADOWACTIONBARS", v)
				DMEnableSave()
			end,
		})
	end

	local buffExtras = nil
	if not masque then
		buffExtras = {
			{
				["kind"] = "checkbox",
				["label"] = "LID_MASKBUFFSANDDEBUFFS",
				["desc"] = "LID_MASKBUFFSANDDEBUFFS_TOOLTIP",
				["search"] = "MASKBUFFSANDDEBUFFS",
				["get"] = function() return DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true) end,
				["set"] = function(v)
					DarkMode:SetEnabled("MASKBUFFSANDDEBUFFS", v)
					if DarkMode.UpdateBuffFrameBorders then DarkMode:UpdateBuffFrameBorders() end
					if DarkMode.UpdateTargetAuraBorders then DarkMode:UpdateTargetAuraBorders() end
					DMEnableSave()
				end,
			},
			{
				["kind"] = "checkbox",
				["label"] = "LID_MASKTEMPENCHANTS",
				["desc"] = "LID_MASKTEMPENCHANTS_TOOLTIP",
				["search"] = "MASKTEMPENCHANTS",
				["isEnabled"] = function() return DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true) end,
				["get"] = function() return DarkMode:IsEnabled("MASKTEMPENCHANTS", true) end,
				["set"] = function(v)
					DarkMode:SetEnabled("MASKTEMPENCHANTS", v)
					if DarkMode.UpdateBuffFrameBorders then DarkMode:UpdateBuffFrameBorders() end
				end,
			},
		}
	end

	return {
		{
			["key"] = "INTERFACE",
			["label"] = "LID_INTERFACE",
			["icon"] = "Interface\\Icons\\INV_Misc_Gear_01",
			["rows"] = {
				{
					["key"] = "COLORMODE",
					["default"] = 1,
					["colorKey"] = "CUSTOMUIC",
					["linked"] = true,
					["label"] = "LID_ELEMENT_UIHUD",
					["legacyLabel"] = "LID_COLORMODE",
					["icon"] = "Interface\\Icons\\INV_Misc_Spyglass_03",
					["extras"] = {
						{
							["kind"] = "checkbox",
							["label"] = "LID_MASKMINIMAPBUTTONS",
							["desc"] = "LID_MASKMINIMAPBUTTONS_TOOLTIP",
							["search"] = "MASKMINIMAPBUTTONS",
							["get"] = function() return DarkMode:IsEnabled("MASKMINIMAPBUTTONS", true) end,
							["set"] = function(v)
								DarkMode:SetEnabled("MASKMINIMAPBUTTONS", v)
								DMEnableSave()
							end,
						},
					},
				},
				{
					["key"] = "COLORMODEMI",
					["default"] = 1,
					["colorKey"] = "CUSTOMMIC",
					["linked"] = true,
					["label"] = "LID_ELEMENT_MICROMENU",
					["legacyLabel"] = "LID_COLORMODEMI",
					["icon"] = "Interface\\Icons\\INV_Misc_Book_09",
				},
				{
					["key"] = "COLORMODEBA",
					["default"] = 1,
					["colorKey"] = "CUSTOMBAC",
					["linked"] = true,
					["label"] = "LID_ELEMENT_BAGS",
					["legacyLabel"] = "LID_COLORMODEBA",
					["icon"] = "Interface\\Icons\\INV_Misc_Bag_08",
				},
				{
					["key"] = "COLORMODEABTNS",
					["default"] = off,
					["colorKey"] = "CUSTOMBTNS",
					["linked"] = false,
					["label"] = "LID_ELEMENT_BUTTONS",
					["legacyLabel"] = "LID_COLORMODEABTNS",
					["icon"] = "Interface\\Icons\\INV_Misc_Coin_01",
				},
			},
		},
		{
			["key"] = "WINDOWS",
			["label"] = "LID_WINDOWS",
			["icon"] = "Interface\\Icons\\INV_Scroll_03",
			["rows"] = {
				{
					["key"] = "COLORMODEF",
					["default"] = 1,
					["colorKey"] = "CUSTOMFRC",
					["linked"] = true,
					["label"] = "LID_WINDOWS",
					["legacyLabel"] = "LID_COLORMODEF",
					["icon"] = "Interface\\Icons\\INV_Misc_Note_01",
				},
				{
					["key"] = "COLORMODEFA",
					["default"] = 1,
					["colorKey"] = "CUSTOMFRAC",
					["linked"] = true,
					["label"] = "LID_ADDONS",
					["legacyLabel"] = "LID_COLORMODEFA",
					["icon"] = "Interface\\Icons\\Trade_Engineering",
				},
				{
					["key"] = "COLORMODEQUESTBACKGROUND",
					["default"] = 0,
					["enableValue"] = 0,
					["colorKey"] = "CUSTOMQUESTBACKGROUNDC",
					["linked"] = false,
					["choices"] = dmQuestChoices,
					["label"] = "LID_ELEMENT_QUESTBG",
					["legacyLabel"] = "LID_COLORMODEQUESTBACKGROUND",
					["icon"] = "Interface\\Icons\\INV_Misc_Book_07",
				},
			},
		},
		{
			["key"] = "UNITFRAMES",
			["label"] = "LID_UNITFRAMES",
			["icon"] = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
			["rows"] = {
				{
					["key"] = "COLORMODEUNFR",
					["default"] = 1,
					["colorKey"] = "CUSTOMUFC",
					["linked"] = true,
					["label"] = "LID_UNITFRAMES",
					["legacyLabel"] = "LID_COLORMODEUNFR",
					["icon"] = "Interface\\Icons\\INV_Helmet_03",
					["pageKey"] = "UNITFRAMES",
					["pageLabel"] = "LID_UNITFRAMES",
					["extras"] = {
						{
							["kind"] = "checkbox",
							["label"] = "LID_HIDENAMEBACKGROUND",
							["search"] = "HIDENAMEBACKGROUND",
							["get"] = function() return DarkMode:IsEnabled("HIDENAMEBACKGROUND", false) end,
							["set"] = function(v)
								DarkMode:SetEnabled("HIDENAMEBACKGROUND", v)
								DarkMode:UpdateNameBackgrounds()
							end,
						},
					},
				},
				{
					["key"] = "COLORMODEAUNFRHPA",
					["default"] = off,
					["colorKey"] = "CUSTOMUFHPC",
					["linked"] = false,
					["label"] = "LID_ELEMENT_HEALTHBAR",
					["legacyLabel"] = "LID_COLORMODEAUNFRHPA",
					["icon"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
				},
				{
					["key"] = "COLORMODEAUNFRPORA",
					["default"] = off,
					["colorKey"] = "CUSTOMUFPORC",
					["linked"] = false,
					["label"] = "LID_ELEMENT_PORTRAIT",
					["legacyLabel"] = "LID_COLORMODEAUNFRPORA",
					["icon"] = "Interface\\Icons\\Ability_EyeOfTheOwl",
				},
				{
					["key"] = "COLORMODEAUNFRREPA",
					["default"] = off,
					["colorKey"] = "CUSTOMUFREC",
					["linked"] = false,
					["label"] = "LID_ELEMENT_REPUTATION",
					["legacyLabel"] = "LID_COLORMODEAUNFRREPA",
					["icon"] = "Interface\\Icons\\INV_Banner_02",
				},
				{
					["key"] = "COLORMODEAUNFRDRA",
					["default"] = off,
					["colorKey"] = "CUSTOMUFDRC",
					["linked"] = false,
					["label"] = "LID_UNITFRAMESDRAGON",
					["legacyLabel"] = "LID_COLORMODEAUNFRDRA",
					["icon"] = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
					["pageKey"] = "UNITFRAMES",
					["pageLabel"] = "LID_UNITFRAMES",
					["extras"] = {
						{
							["kind"] = "cycle",
							["label"] = "LID_TARGETDRAGONFRIENDLY",
							["search"] = "TARGETDRAGONFRIENDLY",
							["choices"] = dmDragonChoices,
							["get"] = function() return DarkMode:DMGV("TARGETDRAGONFRIENDLY", 1) end,
							["set"] = function(v)
								DarkMode:DMSV("TARGETDRAGONFRIENDLY", v)
								DarkMode:UpdatePlayerDragon()
								DarkMode:UpdateTargetDragon()
							end,
						},
						{
							["kind"] = "cycle",
							["label"] = "LID_TARGETDRAGONENEMY",
							["search"] = "TARGETDRAGONENEMY",
							["choices"] = dmDragonChoices,
							["get"] = function() return DarkMode:DMGV("TARGETDRAGONENEMY", 1) end,
							["set"] = function(v)
								DarkMode:DMSV("TARGETDRAGONENEMY", v)
								DarkMode:UpdatePlayerDragon()
								DarkMode:UpdateTargetDragon()
							end,
						},
					},
				},
				{
					["key"] = "COLORMODEAUNFRDRAP",
					["default"] = off,
					["colorKey"] = "CUSTOMUFDRPC",
					["linked"] = false,
					["label"] = "LID_PLAYERDRAGON",
					["legacyLabel"] = "LID_COLORMODEAUNFRDRAP",
					["icon"] = "Interface\\Icons\\INV_Misc_Head_Dragon_Blue",
					["pageKey"] = "UNITFRAMES",
					["pageLabel"] = "LID_UNITFRAMES",
					["extras"] = {
						{
							["kind"] = "cycle",
							["label"] = "LID_PLAYERDRAGON",
							["search"] = "PLAYERDRAGON",
							["choices"] = dmDragonChoices,
							["get"] = function() return DarkMode:DMGV("PLAYERDRAGON", 1) end,
							["set"] = function(v)
								DarkMode:DMSV("PLAYERDRAGON", v)
								DarkMode:UpdatePlayerDragon()
								DarkMode:UpdateTargetDragon()
							end,
						},
					},
				},
			},
		},
		{
			["key"] = "WORLD",
			["label"] = "LID_GROUP_WORLD",
			["icon"] = "Interface\\Icons\\Ability_Warrior_Rampage",
			["rows"] = {
				{
					["key"] = "COLORMODEAB",
					["default"] = 1,
					["colorKey"] = "CUSTOMABC",
					["linked"] = true,
					["label"] = "LID_ACTIONBUTTONS",
					["legacyLabel"] = "LID_COLORMODEAB",
					["icon"] = "Interface\\Icons\\Ability_Warrior_Rampage",
					["pageKey"] = "ACTIONBARS",
					["pageLabel"] = "LID_ACTIONBARS",
					["extras"] = actionExtras,
				},
				{
					["key"] = "COLORMODEBAD",
					["default"] = 1,
					["colorKey"] = "CUSTOMBADC",
					["linked"] = true,
					["label"] = "LID_BUFFSANDDEBUFFS",
					["legacyLabel"] = "LID_COLORMODEBAD",
					["icon"] = "Interface\\Icons\\Spell_Holy_WordFortitude",
					["pageKey"] = not masque and "BUFFSANDDEBUFFS" or nil,
					["pageLabel"] = not masque and "LID_BUFFSANDDEBUFFS" or nil,
					["extras"] = buffExtras,
				},
				{
					["key"] = "COLORMODENP",
					["default"] = 1,
					["colorKey"] = "CUSTOMNPC",
					["linked"] = true,
					["label"] = "LID_NAMEPLATES",
					["legacyLabel"] = "LID_COLORMODENP",
					["icon"] = "Interface\\Icons\\Ability_Hunter_SniperShot",
				},
				{
					["key"] = "COLORMODETT",
					["default"] = 1,
					["colorKey"] = "CUSTOMTTC",
					["linked"] = true,
					["label"] = "LID_Tooltips",
					["legacyLabel"] = "LID_COLORMODETT",
					["icon"] = "Interface\\Icons\\INV_Misc_Note_02",
				},
			},
		},
	}
end

local function DMBuildElementList()
	dmSettings:SuspendLayout()
	wipe(dmSwatches)
	wipe(dmLinked)
	wipe(dmSyncControls)
	local masque = getglobal("MSQ") ~= nil
	local off = DarkMode:GetColorModeID("Off")

	DMAddPage("COLORMODES", "LID_COLORMODES", "LID_COLORMODES_DESC", "Interface\\Icons\\INV_Misc_Gem_01", "LID_NAV_COLORS")
	DMAddCheckbox("DESATURATE", true, function(value) DarkMode:UpdateGrayscale(value) end, nil, "LID_DESATURATE_TOOLTIP")
	if not masque then
		DMAddCheckbox("THINBORDERS", false, function()
			if DarkMode.UpdateBuffFrameBorders then DarkMode:UpdateBuffFrameBorders() end
			if DarkMode.UpdateTargetAuraBorders then DarkMode:UpdateTargetAuraBorders() end
			if DarkMode.UpdateTargetAuraPreview then DarkMode:UpdateTargetAuraPreview() end
			if DarkMode.UpdateTrufiGCDBorders then DarkMode:UpdateTrufiGCDBorders() end
			DMEnableSave()
		end, nil, "LID_THINBORDERS_TOOLTIP")
	end

	dmMatrix = DMBuildColorModesMatrix(dmSettings, DMBuildMatrixGroups(masque, off))

	DMAddPage("ACTIONBARS", "LID_ACTIONBARS", "LID_ACTIONBARS_DESC", "Interface\\Icons\\Ability_Warrior_Rampage", "LID_NAV_FEATURES")
	DMAddSubCategory("ACTIONBARS_BUTTONS", "LID_ACTIONBUTTONS")
	DMAddCheckbox("GRYPHONS", true)
	if not masque then
		DMAddCheckbox("MASKACTIONBUTTONS", true, nil, nil, "LID_MASKACTIONBUTTONS_TOOLTIP")
		DMAddCheckbox("SHADOWACTIONBARS", false, nil, nil, "LID_SHADOWACTIONBARS_TOOLTIP")
	end

	DMAddSubCategory("ACTIONBARS_DARKEN", "LID_DARKENSPELLS")
	local darkenDropdown = dmSettings:AddDropdown({
		["label"] = "LID_DARKENSPELLS",
		["search"] = "DARKENSPELLS",
		["added"] = "2026-12-18",
		["whatsNew"] = "LID_DARKENSPELLS_TOOLTIP",
		["value"] = DarkMode.GetDarkenSpellsMode and DarkMode:GetDarkenSpellsMode() or DarkMode:DMGV("DARKENSPELLS", 0),
		["width"] = DMDROPDOWNWIDTH,
		["choices"] = dmDarkenChoices,
		["func"] = function(value)
			DarkMode:DMSV("DARKENSPELLS", value)
			dmSettings:UpdateDependencies()
			if DarkMode.UpdateSpellDarkening then DarkMode:UpdateSpellDarkening(true) end
		end,
	})
	DMAttachTooltip(darkenDropdown, "LID_DARKENSPELLS_TOOLTIP")
	DMAttachTooltip(darkenDropdown and darkenDropdown.control, "LID_DARKENSPELLS_TOOLTIP")
	local function IsDarkenSpellsEnabled()
		return (DarkMode.GetDarkenSpellsMode and DarkMode:GetDarkenSpellsMode() or 0) ~= 0
	end

	local function IsDarkenSpellsAuto()
		return (DarkMode.GetDarkenSpellsMode and DarkMode:GetDarkenSpellsMode() or 0) == 2
	end

	local darkenSlider = dmSettings:AddDependency(dmSettings:AddSlider({
		["label"] = "LID_DARKENSPELLSAMOUNT",
		["search"] = "DARKENSPELLSAMOUNT",
		["added"] = "2026-12-18",
		["whatsNew"] = "LID_DARKENSPELLSAMOUNT_TOOLTIP",
		["min"] = 5,
		["max"] = 75,
		["step"] = 5,
		["decimals"] = 0,
		["value"] = DarkMode.GetDarkenSpellsAmount and DarkMode:GetDarkenSpellsAmount() or 40,
		["func"] = function(value)
			DarkMode:DMSV("DARKENSPELLSAMOUNT", value)
			if DarkMode.UpdateSpellDarkening then DarkMode:UpdateSpellDarkening(true) end
		end,
	}), IsDarkenSpellsEnabled)
	dmSettings:AddRequirement(darkenSlider, darkenDropdown)
	DMAttachTooltip(darkenSlider, "LID_DARKENSPELLSAMOUNT_TOOLTIP")
	DMAttachTooltip(darkenSlider and darkenSlider.slider, "LID_DARKENSPELLSAMOUNT_TOOLTIP")
	for _, key in ipairs({"DARKENSPELLSREALLIFE", "DARKENSPELLSINGAME", "DARKENSPELLSINDOORS", "DARKENSPELLSDARKZONES"}) do
		local cb = dmSettings:AddDependency(DMAddCheckbox(key, true, function()
			if DarkMode.UpdateSpellDarkening then DarkMode:UpdateSpellDarkening(true) end
		end, "2026-12-18", "LID_" .. key .. "_TOOLTIP"), IsDarkenSpellsAuto)
		dmSettings:AddRequirement(cb, darkenDropdown)
	end

	if not masque then
		DMAddPage("BUFFSANDDEBUFFS", "LID_BUFFSANDDEBUFFS", "LID_BUFFSANDDEBUFFS_DESC", "Interface\\Icons\\Spell_Holy_WordFortitude", "LID_NAV_FEATURES")
		DMAddSubCategory("BUFFS_BORDERS", "LID_SUBCAT_BORDERS")
		local maskBuffs = DMAddCheckbox("MASKBUFFSANDDEBUFFS", true, function()
			dmSettings:UpdateDependencies()
			if DarkMode.UpdateBuffFrameBorders then DarkMode:UpdateBuffFrameBorders() end
			if DarkMode.UpdateTargetAuraBorders then DarkMode:UpdateTargetAuraBorders() end
			if DarkMode.UpdateTargetAuraPreview then DarkMode:UpdateTargetAuraPreview() end
			DMEnableSave()
		end, nil, "LID_MASKBUFFSANDDEBUFFS_TOOLTIP")
		local function IsMaskBuffsEnabled()
			return DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true)
		end

		local maskTempEnchants = dmSettings:AddDependency(DMAddCheckbox("MASKTEMPENCHANTS", true, function()
			if DarkMode.UpdateBuffFrameBorders then DarkMode:UpdateBuffFrameBorders() end
		end, "2026-12-13", "LID_MASKTEMPENCHANTS_TOOLTIP"), IsMaskBuffsEnabled)
		dmSettings:AddRequirement(maskTempEnchants, maskBuffs)

		if DarkMode.CanReplaceTargetAuras and DarkMode:CanReplaceTargetAuras() then
			DMAddSubCategory("BUFFS_TARGETAURAS", "LID_REPLACETARGETAURAS")
			if DarkMode:IsBBFHandlingTargetAuras() then
				local cb = dmSettings:AddCheckbox({
					["label"] = "LID_REPLACETARGETAURAS",
					["search"] = "REPLACETARGETAURAS",
					["tooltip"] = "LID_REPLACETARGETAURAS_BBF_TOOLTIP",
					["value"] = false,
					["textFunc"] = function() return DarkMode:Trans("LID_REPLACETARGETAURAS") .. " (" .. DarkMode:Trans("LID_HANDLEDBYBBF") .. ")" end,
				})

				cb:SetEnabled(false)
			else
				local replace = DMAddCheckbox("REPLACETARGETAURAS", false, function()
					dmSettings:UpdateDependencies()
					DMEnableSave()
				end, "2026-11-20", "LID_REPLACETARGETAURAS_TOOLTIP")

				local function IsReplaceEnabled()
					return DarkMode:IsEnabled("REPLACETARGETAURAS", false)
				end

				local function IsAnyGlowEnabled()
					return IsReplaceEnabled() and (DarkMode:IsEnabled("TARGETAURAPURGEGLOW", false) or DarkMode:IsEnabled("TARGETAURADISPELGLOW", false))
				end

				local minScale, maxScale = DarkMode:GetTargetAuraScaleRange()
				local scaleSlider = dmSettings:AddDependency(dmSettings:AddSlider({
					["label"] = "LID_TARGETAURASCALE",
					["search"] = "TARGETAURASCALE",
					["added"] = "2026-12-10",
					["whatsNew"] = "LID_TARGETAURASCALE_TOOLTIP",
					["min"] = minScale,
					["max"] = maxScale,
					["step"] = 5,
					["decimals"] = 0,
					["value"] = DarkMode:GetTargetAuraScale(),
					["func"] = function(value)
						DarkMode:DMSV("TARGETAURASCALE", value)
						if DarkMode.UpdateTargetAuraSizes then DarkMode:UpdateTargetAuraSizes() end
					end,
				}), IsReplaceEnabled)
				dmSettings:AddRequirement(scaleSlider, replace)
				DMAttachTooltip(scaleSlider, "LID_TARGETAURASCALE_TOOLTIP")
				DMAttachTooltip(scaleSlider and scaleSlider.slider, "LID_TARGETAURASCALE_TOOLTIP")

				DarkMode:EnsureTargetAuraGlowColors()
				for _, key in ipairs({"TARGETAURAPURGEGLOW", "TARGETAURADISPELGLOW"}) do
					local cb = dmSettings:AddDependency(DMAddCheckbox(key, false, function()
						dmSettings:UpdateDependencies()
						DarkMode:UpdateTargetAuraGlows()
						DarkMode:UpdateTargetAuraPreview()
						DMEnableSave()
					end, "2026-11-22", "LID_" .. key .. "_TOOLTIP"), IsReplaceEnabled)
					dmSettings:AddRequirement(cb, replace)
					if cb and cb.holder then dmSettings:AddDependency(DMAddColorSwatch(cb.holder, key, DarkMode:GetTargetAuraGlowColorKey(key), true, cb), IsReplaceEnabled, 0) end
				end

				local animated = dmSettings:AddDependency(DMAddCheckbox("TARGETAURAGLOWANIMATED", true, function()
					DarkMode:UpdateTargetAuraGlows()
					DarkMode:UpdateTargetAuraPreview()
					DMEnableSave()
				end, "2026-11-24", "LID_TARGETAURAGLOWANIMATED_TOOLTIP"), IsAnyGlowEnabled)
				dmSettings:AddRequirement(animated, replace)
				DarkMode:AddTargetAuraPreview(replace, IsReplaceEnabled)
			end
		end
	end

	DMAddPage("UNITFRAMES", "LID_UNITFRAMES", "LID_UNITFRAMES_DESC", "Interface\\Icons\\INV_Misc_Head_Dragon_01", "LID_NAV_FEATURES")
	DMAddSubCategory("UNITFRAMES_DRAGONS", "LID_SUBCAT_DRAGONS")
	for _, key in ipairs({"PLAYERDRAGON", "TARGETDRAGONFRIENDLY", "TARGETDRAGONENEMY"}) do
		DMAddDragonDropdown(key)
	end

	DMAddSubCategory("UNITFRAMES_DISPLAY", "LID_SUBCAT_DISPLAY")
	DMAddCheckbox("HIDENAMEBACKGROUND", false, function() DarkMode:UpdateNameBackgrounds() end, "2026-11-19")

	DMAddPage("GENERAL", "LID_GENERAL", "LID_GENERAL_DESC", "Interface\\Icons\\Trade_Engineering", "LID_NAV_ADDON")
	if dmSettings.AddChoiceCards then
		dmDesignCards = dmSettings:AddChoiceCards({
			["label"] = "LID_DESIGN",
			["search"] = "DESIGN theme modern material forever",
			["added"] = "2026-12-28",
			["columns"] = 4,
			["cardHeight"] = 56,
			["value"] = DarkMode:GetDesign(),
			["choices"] = DMDesignOptions,
			["func"] = function(value) DarkMode:SetDesign(value) end,
		})
	end

	DMAddCheckbox("MMBTN", true, function()
		if DarkMode:IsEnabled("MMBTN", DarkMode:GetWoWBuild() ~= "RETAIL") then
			DarkMode:ShowMMBtn("DarkMode")
		else
			DarkMode:HideMMBtn("DarkMode")
		end
	end)

	if DarkMode.WhatsNew then DarkMode.WhatsNew:AddSettingsCheckbox(dmSettings, "2026-11-20") end

	dmSettings:UpdateDependencies()
	if dmSettings.ApplyDesign then dmSettings:ApplyDesign() end
	dmSettings:ResumeLayout()
	dmSettings:SelectPage("COLORMODES")
	DMUpdateSwatches()
	DarkMode:UpdateTargetAuraPreview()
end

function DarkMode:ToggleSettings()
	if dmSettings == nil then return end
	if InCombatLockdown() and dmSettings:IsProtected() then
		if dmSettings.combatToggle == nil then
			dmSettings.combatToggle = CreateFrame("Frame")
			dmSettings.combatToggle:SetScript("OnEvent", function(sel)
				sel:UnregisterEvent("PLAYER_REGEN_ENABLED")
				DarkMode:ToggleSettings()
			end)
		end

		dmSettings.combatToggle:RegisterEvent("PLAYER_REGEN_ENABLED")
		if dmSettings:IsShown() then
			DarkMode:INFO(DarkMode:Trans("LID_SETTINGSCLOSEAFTERCOMBAT"))
		else
			DarkMode:INFO(DarkMode:Trans("LID_SETTINGSOPENAFTERCOMBAT"))
		end

		return
	end

	local show = not dmSettings:IsShown()
	DarkMode:SetEnabled("SETTINGS", show)
	if show then
		dmSettings:Show()
	else
		dmSettings:Hide()
	end

	DMUpdateShowErrors()
end

function DarkMode:GetSettingsTitle()
	return format("|T%s:16:16:0:0|t DarkMode v%s", DarkMode:GetAddonIcon(), DarkMode:GetVersion())
end

function DarkMode:AddTargetAuraPreview(replace, isReplaceEnabled)
	if dmSettings == nil or not DarkMode.UI or not DarkMode.GetTargetAuraGlowStyle then return end
	local UI = DarkMode.UI
	local staticStyle = DarkMode:GetTargetAuraGlowStyle(false)
	local animStyle = DarkMode:GetTargetAuraGlowStyle(true)
	local size = 26
	local holder = CreateFrame("Frame", nil, dmSettings.content)
	holder:SetSize(math.max(1, dmSettings.contentWidth - 8), 52)
	function holder:SetEnabled() end
	holder.dmBg = holder:CreateTexture(nil, "BACKGROUND")
	holder.dmBg:SetAllPoints(holder)
	holder.dmBorder = DMAddBorder(holder, 1)
	local label = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	label:SetPoint("LEFT", holder, "LEFT", 10, 0)
	label:SetText(DarkMode:Trans("LID_PREVIEW"))

	local function MakeGlow(box, style)
		local glow = box:CreateTexture(nil, "BACKGROUND", nil, -2)
		glow:SetSize(size * style.scale, size * style.scale)
		glow:SetPoint("CENTER", box, "CENTER", 0, 0)
		if style.isAtlas then
			glow:SetAtlas(style.asset, false)
		else
			glow:SetTexture(style.asset)
			if style.texCoords then glow:SetTexCoord(style.texCoords.left, style.texCoords.right, style.texCoords.top, style.texCoords.bottom) end
		end

		if style.desaturate then glow:SetDesaturated(true) end
		glow:SetBlendMode("ADD")
		glow:Hide()
		return glow
	end

	local function MakeSlot(xOffset, iconTexture, isDebuff, labelKey)
		local box = CreateFrame("Frame", nil, holder)
		box:SetSize(size, size)
		box:SetPoint("LEFT", holder, "LEFT", xOffset, 0)
		local staticGlow = MakeGlow(box, staticStyle)
		local animGlow = nil
		local anim = nil
		if animStyle.isFlipbook then
			animGlow = MakeGlow(box, animStyle)
			anim = DarkMode.AttachTargetAuraGlowAnimation and DarkMode:AttachTargetAuraGlowAnimation(box, animGlow, animStyle)
			if anim then
				box:HookScript("OnShow", function()
					if animGlow:IsShown() and not anim:IsPlaying() then anim:Play() end
				end)
			end
		end

		local icon = box:CreateTexture(nil, "BACKGROUND", nil, 0)
		icon:SetAllPoints(box)
		icon:SetTexture(iconTexture)
		local border = nil
		local stealable = nil
		if isDebuff then
			border = box:CreateTexture(nil, "OVERLAY", nil, 0)
			border:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
			border:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
			border:SetPoint("TOPLEFT", box, "TOPLEFT", -1, 1)
			border:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 1, -1)
			border:SetVertexColor(0.2, 0.6, 1, 1)
		else
			border = box:CreateTexture(nil, "OVERLAY", nil, 1)
			border:SetAllPoints(box)
			stealable = box:CreateTexture(nil, "OVERLAY", nil, 2)
			stealable:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Stealable")
			stealable:SetSize(size * 1.4, size * 1.4)
			stealable:SetPoint("CENTER", box, "CENTER", 0, 0)
			stealable:SetBlendMode("ADD")
		end

		local text = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		text:SetPoint("LEFT", box, "RIGHT", 10, 0)
		text:SetText(DarkMode:Trans(labelKey))
		return {
			["staticGlow"] = staticGlow,
			["animGlow"] = animGlow,
			["anim"] = anim,
			["border"] = border,
			["stealable"] = stealable,
			["text"] = text,
			["labelKey"] = labelKey,
		}
	end

	local preview = {
		["holder"] = holder,
		["label"] = label,
		["staticStyle"] = staticStyle,
		["animStyle"] = animStyle,
		["buff"] = MakeSlot(96, "Interface\\Icons\\Spell_Holy_WordFortitude", false, "LID_BUFF"),
		["debuff"] = MakeSlot(196, "Interface\\Icons\\Spell_Shadow_ShadowWordPain", true, "LID_DEBUFF"),
	}

	function holder:ApplyTheme(p)
		p = p or UI:GetPalette(dmSettings)
		DMApplySurface(self, p, p.cardBg, p.cardBorder, UI.RADIUS.panel)
		label:SetTextColor(unpack(p.labelText or p.textActive))
		preview.buff.text:SetTextColor(unpack(p.text))
		preview.debuff.text:SetTextColor(unpack(p.text))
	end

	holder:ApplyTheme(UI:GetPalette(dmSettings))
	dmSettings.dmAuraPreview = preview
	UI:Add(dmSettings, holder, 52, DarkMode:Trans("LID_PREVIEW"), true, "TARGETAURAPURGEGLOW TARGETAURADISPELGLOW TARGETAURAGLOWANIMATED PREVIEW")
	dmSettings:AddDependency(holder, isReplaceEnabled)
	dmSettings:AddRequirement(holder, replace)
end

function DarkMode:UpdateTargetAuraPreview()
	if dmSettings == nil or dmSettings.dmAuraPreview == nil then return end
	local preview = dmSettings.dmAuraPreview
	local animated = DarkMode.IsTargetAuraGlowAnimated and DarkMode:IsTargetAuraGlowAnimated() or false
	preview.label:SetText(DarkMode:Trans("LID_PREVIEW"))
	preview.buff.text:SetText(DarkMode:Trans(preview.buff.labelKey))
	preview.debuff.text:SetText(DarkMode:Trans(preview.debuff.labelKey))
	local function ApplySlotGlow(slot, key, on)
		local r, g, b, a = DarkMode:GetCustomColor(DarkMode:GetTargetAuraGlowColorKey(key))
		local useAnim = animated and slot.animGlow ~= nil
		local sm = (a or 1) * (preview.staticStyle.strength or 1)
		slot.staticGlow:SetVertexColor(r * sm, g * sm, b * sm, 1)
		slot.staticGlow:SetShown(on and not useAnim)
		if slot.animGlow then
			local am = (a or 1) * (preview.animStyle.strength or 1)
			slot.animGlow:SetVertexColor(r * am, g * am, b * am, 1)
			slot.animGlow:SetShown(on and useAnim)
			if slot.anim then
				if on and useAnim then
					if not slot.anim:IsPlaying() then slot.anim:Play() end
				elseif slot.anim:IsPlaying() then
					slot.anim:Stop()
				end
			end
		end
	end

	local purgeOn = DarkMode:IsEnabled("TARGETAURAPURGEGLOW", false) and true or false
	ApplySlotGlow(preview.buff, "TARGETAURAPURGEGLOW", purgeOn)
	if preview.buff.stealable then preview.buff.stealable:SetShown(not purgeOn) end
	local showBorder = DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true) and true or false
	local thin = DarkMode:IsEnabled("THINBORDERS", false)
	preview.buff.border:SetTexture("Interface\\AddOns\\DarkMode\\media\\" .. (thin and "border_thin" or "defaultbuff2"))
	local br, bg, bb = DarkMode:GetTypeColor("buffsanddebuffs")
	if br and bg and bb then
		preview.buff.border:SetVertexColor(br, bg, bb, 1)
	else
		preview.buff.border:SetVertexColor(1, 1, 1, 1)
	end

	preview.buff.border:SetShown(showBorder)
	local dispelOn = DarkMode:IsEnabled("TARGETAURADISPELGLOW", false) and true or false
	ApplySlotGlow(preview.debuff, "TARGETAURADISPELGLOW", dispelOn)
end

function DarkMode:RefreshLanguage()
	if dmSettings ~= nil then
		dmSettings:RefreshLanguage()
		if dmSettings.dmRefreshLanguageButton then dmSettings.dmRefreshLanguageButton() end
		DarkMode:UpdateTargetAuraPreview()
	end

	if DarkMode.WhatsNew then DarkMode.WhatsNew:RefreshLanguage() end
end

function DarkMode:InitDMSettings()
	DarkMode:SetVersion()
	DMTAB = DMTAB or {}
	DMTAB["WHATSNEW"] = DMTAB["WHATSNEW"] or {}
	DarkMode.WhatsNew = DarkMode:CreateUIWhatsNew({
		["name"] = "DMWhatsNew",
		["title"] = DarkMode:GetSettingsTitle(),
		["db"] = DMTAB["WHATSNEW"],
		["since"] = "2026-11-19",
		["getSettings"] = function() return dmSettings end,
		["addLanguageButton"] = function(win) return DarkMode:AddLanguageButton(win) end,
	})

	DarkMode:BuildDMSettings()
	if DarkMode:IsEnabled("SETTINGS", false) then
		if InCombatLockdown() and dmSettings:IsProtected() then
			DarkMode:SafeExec(dmSettings, function()
				if DarkMode:IsEnabled("SETTINGS", false) then dmSettings:Show() end
			end, "DMSettings:InitShow")
		else
			dmSettings:Show()
		end
	elseif not (InCombatLockdown() and dmSettings:IsProtected()) then
		dmSettings:Hide()
	end

	C_Timer.After(2, function() DarkMode.WhatsNew:ShowIfNew() end)
end

function DarkMode:BuildDMSettings()
	dmSettings = DarkMode:CreateUIWindow({
		["name"] = "DMSettings",
		["pTab"] = {"CENTER"},
		["width"] = math.max(DMMINWIDTH, DarkMode:DMGV("SETTINGSWIDTH", DMDEFAULTWIDTH)),
		["height"] = DarkMode:DMGV("SETTINGSHEIGHT", DarkMode:MClamp(640, 200, GetScreenHeight())),
		["minWidth"] = DMMINWIDTH,
		["minHeight"] = 300,
		["title"] = DarkMode:GetSettingsTitle(),
		["navigation"] = "pages",
		["navWidth"] = 192,
		["design"] = DarkMode:GetDesign(),
		["onResize"] = function(width, height)
			DarkMode:DMSV("SETTINGSWIDTH", width)
			DarkMode:DMSV("SETTINGSHEIGHT", height)
		end,
		["onMove"] = function(p1, p3, p4, p5) DarkMode:SetElePoint("DMSettings", p1, nil, p3, p4, p5) end,
		["onClose"] = function() DarkMode:ToggleSettings() end,
		["getCollapsed"] = function(key) return DMGetCollapsed(key) end,
		["setCollapsed"] = function(key, collapsed) DMSetCollapsed(key, collapsed) end,
	})

	dmSettings:SetFrameLevel(99)
	dmSettings.dmRefreshLanguageButton = DarkMode:AddLanguageButton(dmSettings)
	dmSettings:AddSearch()
	DMBuildFooter()
	DMBuildElementList()
	local dbp1, _, dbp3, dbp4, dbp5 = DarkMode:GetElePoint("DMSettings")
	if dbp1 and dbp3 then
		if InCombatLockdown() and dmSettings:IsProtected() then
			DarkMode:SafeExec(dmSettings, function()
				local an, _, re, px, py = DarkMode:GetElePoint("DMSettings")
				if an and re then
					dmSettings:ClearAllPoints()
					dmSettings:SetPoint(an, UIParent, re, px, py)
				end
			end, "DMSettings:InitPoint")
		else
			dmSettings:ClearAllPoints()
			dmSettings:SetPoint(dbp1, UIParent, dbp3, dbp4, dbp5)
		end
	end

	DMUpdateShowErrors()
end
