local _, DarkMode = ...
local bShow = false
local MSQ = nil
DMHIDDEN = CreateFrame("FRAME", "DMHIDDEN")
DMHIDDEN:Hide()
local debugDisabled = true
local debug = 0
function DarkMode:Debug(num, msg, ...)
	if debugDisabled then return end
	if debug > 0 and debug == num or debug == 11 then DarkMode:DEB("[" .. debug .. "]", msg, ...) end
end

local dmIsSecretValue = type(_G["issecretvalue"]) == "function" and _G["issecretvalue"] or nil
local function DMCallIsForbidden(obj)
	if type(obj.IsForbidden) == "function" then
		local forbidden = obj:IsForbidden()
		if (dmIsSecretValue and dmIsSecretValue(forbidden)) or forbidden == true then return true end
	end

	if type(obj.IsObjectType) == "function" then
		local res = obj:IsObjectType("Frame")
		if dmIsSecretValue and dmIsSecretValue(res) then return true end
	end

	return false
end

local function DMIsObjectType(obj, objType)
	if not obj or type(obj.IsObjectType) ~= "function" then return false end
	local ok, res = pcall(obj.IsObjectType, obj, objType)
	if not ok or (dmIsSecretValue and dmIsSecretValue(res)) then return false end
	return res == true
end

function DarkMode:IsForbidden(obj)
	if obj == nil then return false end
	local kind = type(obj)
	if kind ~= "table" and kind ~= "userdata" then return false end
	local ok, forbidden = pcall(DMCallIsForbidden, obj)
	if not ok or (dmIsSecretValue and dmIsSecretValue(forbidden)) then return true end
	return forbidden == true
end

function DarkMode:SetVertexColor(texture, r, g, b, a, from, skipForbidden)
	if not texture then
		DarkMode:MSG("Texture invalid", texture, from)
		return false
	end

	if not skipForbidden and DarkMode:IsForbidden(texture) then return false end
	if r and g and b then
		local bbfHooked = texture.bbfHooked
		local bbfChanging = texture.changing
		local bbfBronze = texture.bbfBronzeHooked
		local bbfBronzeChanging = texture.bbfBronzeChanging
		if bbfHooked then texture.changing = true end
		if bbfBronze then texture.bbfBronzeChanging = true end
		if a then
			texture:SetVertexColor(r, g, b, a)
		else
			texture:SetVertexColor(r, g, b)
		end

		if bbfHooked then texture.changing = bbfChanging end
		if bbfBronze then texture.bbfBronzeChanging = bbfBronzeChanging end
		return true
	end
	return false
end

function DarkMode:IsValidTexture(obj)
	if obj == nil then return false end
	if DarkMode:IsForbidden(obj) then return false end
	if obj.GetTexture then
		local ok, tex = pcall(obj.GetTexture, obj)
		if ok and tex ~= nil then return true end
	end
	if obj.GetTextureFilePath then
		local ok, path = pcall(obj.GetTextureFilePath, obj)
		if ok and path ~= nil then return true end
	end
	if obj.GetAtlas then
		local ok, atlas = pcall(obj.GetAtlas, obj)
		if ok and atlas ~= nil and (DarkMode:IsSecret(atlas) or atlas ~= "") then return true end
	end
	if type(obj) == "userdata" then return true end
	return false
end

local DMTextures = {}
for _, colorType in ipairs(DarkMode:GetColorTypes()) do
	DMTextures[colorType["name"]] = {}
end

local MMBTNSETUP = {}
local function DMUpdateActionBarDividerPool(pool, typ)
	if not pool or not pool.EnumerateActive then return end
	for divider in pool:EnumerateActive() do
		DarkMode:FindTextures(divider, typ or "actionbuttons")
	end
end

local function DMUpdateMainActionBarDividers(bar, typ)
	if not bar then return end
	DMUpdateActionBarDividerPool(bar.HorizontalDividersPool, typ)
	DMUpdateActionBarDividerPool(bar.VerticalDividersPool, typ)
end

local dmStatusBarDividersHooked = setmetatable({}, {__mode = "k"})

local function DMColorStatusTrackingBarContainer(container, seen)
	if not container or seen[container] or DarkMode:IsForbidden(container) then return end
	seen[container] = true
	if not dmStatusBarDividersHooked[container] and type(container.UpdateDividers) == "function" then
		dmStatusBarDividersHooked[container] = true
		hooksecurefunc(container, "UpdateDividers", function(bar) DMUpdateMainActionBarDividers(bar, "ui") end)
	end

	DMUpdateMainActionBarDividers(container, "ui")
end

function DarkMode:UpdateStatusTrackingBarDividers()
	local seen = {}
	if StatusTrackingBarManager and type(StatusTrackingBarManager.barContainers) == "table" then
		for _, container in ipairs(StatusTrackingBarManager.barContainers) do
			DMColorStatusTrackingBarContainer(container, seen)
		end
	end

	DMColorStatusTrackingBarContainer(MainStatusTrackingBarContainer, seen)
	DMColorStatusTrackingBarContainer(SecondaryStatusTrackingBarContainer, seen)
end

function DarkMode:LockColorType(texture, typ)
	if not DarkMode:IsValidTexture(texture) or texture.dmLockType == typ then return end
	texture.dmLockType = typ
	for _, list in pairs(DMTextures) do
		list[texture] = nil
	end

	if not DarkMode:UpdateColor(texture, typ) and not texture.dm_lock_alpha_hook and texture.SetAlpha then
		texture.dm_lock_alpha_hook = true
		hooksecurefunc(texture, "SetAlpha", function(sel, alpha)
			if not DarkMode:IsSecret(alpha) and alpha and alpha > 0 and not DMTextures[sel.dmLockType][sel] then DarkMode:UpdateColor(sel, sel.dmLockType) end
		end)
	end
end

function DarkMode:UpdateColor(texture, typ, from, skipIgnore)
	if not DarkMode:IsValidTexture(texture) then return false end
	if ProfessionsFrame and texture.GetParent then
		local tab = texture:GetParent()
		if tab and (texture == tab.SelectedTexture or texture == tab.HighlightTexture or texture == tab.TabGlow) and DarkMode:IsForever() then
			local tabName = tab:GetName()
			if tabName and (tabName == "TrainerSpellsProfessionsTab" or tabName:match("^TrainerSpellsProfessionsViewTab%d+$")) then return false end
			if tab == ProfessionsFrame.ProfessionsOverviewTab then return false end
			for index = 1, 7 do
				if tab == ProfessionsFrame["Professions" .. index .. "Tab"] then return false end
			end
		end
	end
	if texture.dmLockType then typ = texture.dmLockType end
	if texture == nil then
		DarkMode:MSG("[UpdateColor] INVALID TEXTURE OBJECT")
		return false
	end

	if debug == 10 then
		local name = DarkMode:GetName(texture)
		if name then
			DarkMode:Debug(10, "UpdateColor", "name:", name, "typ:", typ)
		else
			DarkMode:Debug(10, "UpdateColor", "texture:", texture, "typ:", typ)
		end
	end

	local textureId = nil
	local hasTexture = false
	if texture.GetTexture ~= nil then
		local ok, id = pcall(texture.GetTexture, texture)
		if ok and id ~= nil then
			hasTexture = true
			if not DarkMode:IsSecret(id) then textureId = id end
		end
	end

	local hasAtlas = false
	local atlasName = nil
	if texture.GetAtlas ~= nil then
		local ok, atlas = pcall(texture.GetAtlas, texture)
		if ok and atlas ~= nil and (DarkMode:IsSecret(atlas) or atlas ~= "") then
			hasAtlas = true
			if type(atlas) == "string" and not DarkMode:IsSecret(atlas) then atlasName = atlas end
		end
	end

	local blockTable = DarkMode:GetTextureBlockTable()
	if textureId and type(blockTable) == "table" and blockTable[textureId] and skipIgnore == nil then return false end
	if atlasName and skipIgnore == nil then
		local atlasBlockTable = DarkMode:GetAtlasBlockTable()
		if type(atlasBlockTable) == "table" and atlasBlockTable[atlasName:lower()] then return false end
	end
	local alpha = texture:GetAlpha()
	local readableAlpha = not DarkMode:IsSecret(alpha)
	if readableAlpha and alpha == 0 then return false end
	if not hasTexture and not hasAtlas and texture.SetColorTexture then
		if DarkMode:IsColorType(typ) then
			local r, g, b, a = DarkMode:GetTypeColor(typ, texture)
			if r ~= nil and g ~= nil and b ~= nil then
				if readableAlpha and alpha < 1 then a = alpha end
				texture:SetColorTexture(r, g, b, a)
			end
		else
			DarkMode:INFO("[UpdateColor] #1 Missing type", typ)
		end
		return true
	elseif (hasTexture or hasAtlas) and texture.SetVertexColor then
		if texture.SetText then return false end
		if texture.dm_setup_texture == nil then
			texture.dm_setup_texture = true
			hooksecurefunc(texture, "SetVertexColor", function(sel, olr, olg, olb, ola)
				if type(sel) == "table" and rawget(sel, "dm_setvertexcolor") then return end
				if DarkMode:IsForbidden(sel) then return end
				local hookTyp = sel.dmLockType or typ
				if not DarkMode:IsColorType(hookTyp) then
					DarkMode:INFO("[UpdateColor] #2 Missing type", typ)
					return
				end

				sel.dm_setvertexcolor = true
				local r, g, b, a = DarkMode:GetTypeColor(hookTyp, sel, true)
				if r ~= nil and g ~= nil and b ~= nil then
					if ola ~= nil and not (dmIsSecretValue and dmIsSecretValue(ola)) and ola < 1 then a = ola end
					DarkMode:SetVertexColor(sel, r, g, b, a, hookTyp, true)
				end

				sel.dm_setvertexcolor = false
			end)
		end

		local r, g, b, a = DarkMode:GetTypeColor(DarkMode:IsColorType(typ) and typ or "frames", texture)
		if readableAlpha and alpha < 1 then a = alpha end
		local inHook = texture.dm_setvertexcolor
		texture.dm_setvertexcolor = true
		DarkMode:SetVertexColor(texture, r, g, b, a, typ)
		texture.dm_setvertexcolor = inHook
		if DarkMode:IsColorType(typ) then
			DMTextures[typ][texture] = true
		else
			DarkMode:MSG("[UpdateColor] Missing Type:", typ)
		end
		return true
	end
	return false
end

function DarkMode:AddActionButtonBorder(parent, btn, name, sizew, sizeh, px, py, typ, texture, actionbuttons)
	if name ~= "StanceButton" and name ~= "PetActionButton" and DarkMode:IsAddOnLoaded("DragonflightUi") then return end
	local icon = _G[name .. "Icon"]
	if icon then
		local br = 0.075
		if string.find(name, "PetActionButton", 1, true) then
			br = 0.052
		elseif string.find(name, "StanceButton", 1, true) then
			br = 0.075
		end

		icon:SetTexCoord(br, 1 - br, br, 1 - br)
	end

	if parent.dmborder ~= nil then return end
	px = px or 0
	py = py or 0
	if DarkMode:IsEnabled("SHADOWACTIONBARS", false) then
		texture = texture or "Interface\\AddOns\\DarkMode\\media\\defaultEER3"
	else
		texture = texture or "Interface\\AddOns\\DarkMode\\media\\default"
	end

	parent.dmborder = parent:CreateTexture(name .. ".DMBorder", "OVERLAY")
	local border = parent.dmborder
	border:SetDrawLayer("OVERLAY", 3)
	border:SetSize(sizew, sizeh)
	if string.find(name, "PetActionButton", 1, true) and DarkMode:IsEnabled("THINBORDERS", false) then border:SetScale(0.88) end
	if actionbuttons then
		if DarkMode:IsEnabled("THINBORDERS", false) then
			border:SetTexture("Interface\\AddOns\\DarkMode\\media\\border_thin")
		else
			border:SetTexture(texture)
		end
	else
		border:SetTexture(texture)
	end

	border:SetPoint("CENTER", btn, "CENTER", px, py)
	DarkMode:UpdateColor(border, typ)
	return border
end

local addonsDelay = 0
local addonsRetry = false
local retryScheduled = false
local foundMinimapTracking = false
local talentFrameFound = false
function DarkMode:UpdateSpellBook()
	DarkMode:FindTexts(PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.View1, "sb")
	DarkMode:FindTexts(PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.View2, "sb")
	DarkMode:FindTexts(PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.PagingControls, "sb")
end

do
	local dmCharacterBordersHooked = setmetatable({}, {__mode = "k"})

	function DarkMode:ColorCharacterBorders(frame, depth)
		depth = depth or 0
		if frame == nil or depth > 10 or DarkMode:IsForbidden(frame) then return end
		DarkMode:ForeachRegions(frame, function(region)
			if DarkMode:IsForbidden(region) or not region.GetAtlas then return end
			local atlas = region:GetAtlas()
			if type(atlas) == "string" and not DarkMode:IsSecret(atlas) and DarkMode.CharacterBorderAtlases[atlas] then DarkMode:UpdateColor(region, "frames") end
		end, "CharacterBorders")
		DarkMode:ForeachChildren(frame, function(child) DarkMode:ColorCharacterBorders(child, depth + 1) end, "CharacterBorders")
	end

	function DarkMode:HookCharacterBorders(frame)
		if frame == nil or not DarkMode:IsForever() or DarkMode:IsForbidden(frame) or dmCharacterBordersHooked[frame] then return end
		dmCharacterBordersHooked[frame] = true
		frame:HookScript("OnShow", function(sel) DarkMode:ColorCharacterBorders(sel) end)
		if frame:IsVisible() then DarkMode:ColorCharacterBorders(frame) end
	end
end

function DarkMode:CheckLateFrames()
	DarkMode:UpdateWindowButtons()
	if ProfessionsFrame and DarkMode:IsForever() and not ProfessionsFrame.dmTabBordersHooked then
		ProfessionsFrame.dmTabBordersHooked = true
		for index = 0, 7 do
			local tab = index == 0 and ProfessionsFrame.ProfessionsOverviewTab or ProfessionsFrame["Professions" .. index .. "Tab"]
			if tab then
				DarkMode:LockColorType(tab.Background, "frames")
			end
		end
	end
	for _, name in ipairs({"TrainerSpellsFrame", "TrainerSpellsProfessionFrame"}) do
		local tsFrame = _G[name]
		if tsFrame and not tsFrame.dmPageHooked then
			tsFrame.dmPageHooked = true
			tsFrame:HookScript("OnShow", function(frame) DarkMode:FindTextures(frame, "ui") end)
			DarkMode:FindTextures(tsFrame, "ui")
		end
	end

	local tsProfessionScrollBox = _G["TrainerSpellsProfessionScrollBox"]
	if tsProfessionScrollBox and tsProfessionScrollBox.tsLightBackground then tsProfessionScrollBox.tsLightBackground = false end

	for index = 0, 8 do
		local tab = _G[index == 0 and "TrainerSpellsProfessionsTab" or ("TrainerSpellsProfessionsViewTab" .. index)]
		if tab and not tab.dmTabBordersHooked then
			tab.dmTabBordersHooked = true
			DarkMode:LockColorType(tab.Background, "frames")
		end
	end

	DarkMode:HookCharacterBorders(CharacterFrame)
	DarkMode:HookCharacterBorders(InspectFrame)
	local MiniMapTrackingBorder = getglobal("MiniMapTrackingBorder")
	if not foundMinimapTracking and MiniMapTrackingBorder then
		foundMinimapTracking = true
		DarkMode:UpdateColor(MiniMapTrackingBorder, "addons")
	end

	if not talentFrameFound and PlayerSpellsFrame then
		talentFrameFound = true
		if PlayerSpellsFrame.TabSystem then DarkMode:ForeachChildren(PlayerSpellsFrame.TabSystem, function(child, x) DarkMode:FindTextures(child, "frames") end) end
		if PlayerSpellsFrame.SpellBookFrame then
			if PlayerSpellsFrame.SpellBookFrame.CategoryTabSystem and not DarkMode:IsForever() then DarkMode:ForeachChildren(PlayerSpellsFrame.SpellBookFrame.CategoryTabSystem, function(child, x) DarkMode:FindTextures(child, "frames") end) end
			if PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame and PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.View1 and PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame.PagingControls then
				hooksecurefunc(PlayerSpellsFrame.SpellBookFrame.PagedSpellsFrame, "ApplyLayout", function() DarkMode:After(0.15, function() DarkMode:UpdateSpellBook() end, "ApplyLoadout") end)
				DarkMode:UpdateSpellBook()
			end
		end
	end
end

function DarkMode:ScheduleRetryAddonsSearch()
	if retryScheduled then return end
	retryScheduled = true
	DarkMode:After(0.12, function()
		DarkMode:Debug(7, "RetryAddonsSearch")
		DarkMode:RetryAddonsSearch()
	end, "RetryAddonsSearch addonsRetry")
end

function DarkMode:RetryAddonsSearch()
	retryScheduled = false
	DarkMode:CheckLateFrames()
	if addonsRetry then
		if GetTime() > addonsDelay then
			DarkMode:AddonsSearch("RETRY")
		else
			DarkMode:ScheduleRetryAddonsSearch()
		end
	end
end

local foundTrinket = false
function DarkMode:TriggerTrinketMenu()
	local TrinketMenu_MenuFrame = getglobal("TrinketMenu_MenuFrame")
	if TrinketMenu_MenuFrame then
		DarkMode:ForeachChildren(TrinketMenu_MenuFrame, function(child, c)
			DarkMode:ForeachRegions(child, function(region, r)
				local name = DarkMode:GetName(region)
				if name and string.find(name, "NormalTexture", 1, true) then DarkMode:UpdateColor(region, "addons") end
			end)
		end)
	end
end

function DarkMode:AddonsSearch(from)
	if GetTime() < addonsDelay then
		addonsRetry = true
		addonsDelay = GetTime() + 0.11
		DarkMode:ScheduleRetryAddonsSearch()
		return
	end

	if not debugDisabled then DarkMode:DEB("AddonsSearch", from) end
	addonsDelay = GetTime() + 0.11
	addonsRetry = false
	DarkMode:CheckLateFrames()
	local TrinketMenu_MenuFrame = getglobal("TrinketMenu_MenuFrame")
	if foundTrinket == false and TrinketMenu_MenuFrame then
		foundTrinket = true
		TrinketMenu_MenuFrame:HookScript("OnShow", function() DarkMode:TriggerTrinketMenu() end)
		TrinketMenu_MenuFrame:HookScript("OnEnter", function() DarkMode:TriggerTrinketMenu() end)
	end

	DarkMode:After(0.13, function()
		DarkMode:Debug(5, "AddonsSearch")
		DarkMode:SearchAddons(from)
		local PlayerTalentFrame = getglobal("PlayerTalentFrame")
		if PlayerTalentFrame then
			for i, v in pairs({"PlayerSpecTab1", "PlayerSpecTab2", "PlayerSpecTab3", "PlayerSpecTab4"}) do
				local tab = _G[v]
				if tab then DarkMode:ForeachRegions(tab, function(region, x) if x == 1 then DarkMode:UpdateColor(region, "frames") end end, "AddonsSearch") end
			end
		end

		local ClassTalentFrame = getglobal("ClassTalentFrame")
		if ClassTalentFrame and ClassTalentFrame.dm_setup_talent == nil then
			ClassTalentFrame.dm_setup_talent = true
			function ClassTalentFrame:UpdateColors()
				if ClassTalentFrame.TabSystem then DarkMode:ForeachChildren(ClassTalentFrame.TabSystem, function(child) DarkMode:ForeachRegions(child, function(region) DarkMode:UpdateColor(region, "frames") end, "ClassTalentFrame.TabSystem regions") end, "ClassTalentFrame.TabSystem childs") end
			end

			ClassTalentFrame:HookScript("OnShow", function(sel) ClassTalentFrame:UpdateColors() end)
			ClassTalentFrame:UpdateColors()
		end
	end, "AddonsSearch1")
end

local function RGBToHexC(r, g, b)
	r = r <= 1 and r >= 0 and r or 0
	g = g <= 1 and g >= 0 and g or 0
	b = b <= 1 and b >= 0 and b or 0
	return "|cFF" .. string.format("%02x%02x%02x", r * 255, g * 255, b * 255)
end

local function RemoveColorCodes(text)
	if text == nil or DarkMode:IsSecret(text) or type(text) ~= "string" then return nil end
	return text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

local function DMApplyTextHook(sel)
	if DarkMode:IsForbidden(sel) or sel.dm_settextcolor then return end
	sel.dm_settextcolor = true
	local r, g, b, a = DarkMode:GetTypeColor("frames")
	if r ~= nil and g ~= nil and b ~= nil then
		if a == nil then a = 1 end
		local cr, cg, cb, ca = DarkMode:GetTextColor(r, g, b, a)
		if cr ~= nil and cg ~= nil and cb ~= nil then
			sel:SetTextColor(cr, cg, cb, ca)
			if sel.GetText and sel.SetText then
				local okText, curText = pcall(sel.GetText, sel)
				local stripped = okText and RemoveColorCodes(curText) or nil
				if stripped ~= nil then sel:SetText(RGBToHexC(cr, cg, cb) .. stripped) end
			end
		end
	end

	sel.dm_settextcolor = false
end

local DMFS = {}
function DarkMode:UpdateText(text, name, layer)
	if not text or DarkMode:IsForbidden(text) or not text.SetTextColor then return false end
	if text.dm_setup_text == nil then
		text.dm_setup_text = true
		hooksecurefunc(text, "SetTextColor", DMApplyTextHook)
	end

	local r, g, b, a = DarkMode:GetTypeColor("frames")
	if r ~= nil and g ~= nil and b ~= nil then
		if a == nil then a = 1 end
		text:SetTextColor(DarkMode:GetTextColor(r, g, b, a))
	end

	DMFS[text] = true
	return true
end

function DarkMode:FindTexts(frame, name, iter)
	iter = iter or 0
	if frame == nil or DarkMode:IsForbidden(frame) or DMIsObjectType(frame, "Cooldown") then return end
	if frame.SetTextColor then
		DarkMode:UpdateText(frame, name, 1)
		return
	end

	if frame.GetRegions then
		DarkMode:ForeachRegions(frame, function(region)
			if DarkMode:IsForbidden(region) then return end
			if region.SetTextColor then DarkMode:UpdateText(region, name, 2) end
			if type(region) == "table" then DarkMode:FindTexts(region, name) end
		end, "FindTexts")
	end

	if frame.GetChildren then
		DarkMode:ForeachChildren(frame, function(child)
			if DarkMode:IsForbidden(child) or DMIsObjectType(child, "Cooldown") then return end
			if child.SetTextColor then DarkMode:UpdateText(child, name, 3) end
			if type(child) == "table" then DarkMode:FindTexts(child, name, iter + 1) end
		end, "FindTexts")
	end
end

function DarkMode:FindTextsByName(name)
	local frame = DarkMode:GetFrameByName(name)
	if frame and DarkMode:DMGV("COLORMODEF", 1) ~= DarkMode:GetColorModeID("Off") then DarkMode:FindTexts(frame, name) end
end

local function DMRefreshColors(textures, typ)
	for v in pairs(textures) do
		local r, g, b, a = DarkMode:GetTypeColor(typ, v)
		local alpha = v:GetAlpha()
		if not DarkMode:IsSecret(alpha) and alpha and alpha < 1 then a = alpha end
		DarkMode:SetVertexColor(v, r, g, b, a)
	end
end

do
	local dmUnitHealthBars = setmetatable({}, {__mode = "k"})
	local dmUnitHealthBarBusy = setmetatable({}, {__mode = "k"})
	local dmTargetClassPending = false

	function DarkMode:RegisterUnitHealthBar(hp, hpBar, unit)
		if not hp or not hpBar or DarkMode:IsForbidden(hp) or DarkMode:IsForbidden(hpBar) then return end
		if unit then DarkMode:SetTextureUnit(hpBar, unit) end
		if dmUnitHealthBars[hp] then return end
		dmUnitHealthBars[hp] = {["bar"] = hpBar, ["unit"] = unit}
		hooksecurefunc(hp, "SetStatusBarColor", function(sel)
			if dmUnitHealthBarBusy[sel] then return end
			dmUnitHealthBarBusy[sel] = true
			local r, g, b, a = DarkMode:GetTypeColor("ufhp", hpBar)
			if r and g and b and a then sel:SetStatusBarColor(r, g, b, a) end
			dmUnitHealthBarBusy[sel] = nil
		end)

		local r, g, b, a = DarkMode:GetTypeColor("ufhp", hpBar)
		if r and g and b and a then
			dmUnitHealthBarBusy[hp] = true
			hp:SetStatusBarColor(r, g, b, a)
			dmUnitHealthBarBusy[hp] = nil
		end
	end

	function DarkMode:RefreshUnitHealthBars()
		for hp, info in pairs(dmUnitHealthBars) do
			if not DarkMode:IsForbidden(hp) and info.bar and not DarkMode:IsForbidden(info.bar) then
				local r, g, b, a = DarkMode:GetTypeColor("ufhp", info.bar)
				if r and g and b and a then
					dmUnitHealthBarBusy[hp] = true
					hp:SetStatusBarColor(r, g, b, a)
					dmUnitHealthBarBusy[hp] = nil
				end
			end
		end
	end

	function DarkMode:RefreshTargetClassColors()
		if not DarkMode:HasTargetClassColorMode() then return end
		local types = DarkMode:GetTargetClassColorTypes()
		for i = 1, #types do
			local typ = types[i]
			if DarkMode:IsTargetClassColorType(typ) and DMTextures[typ] then
				DMRefreshColors(DMTextures[typ], typ)
				if typ == "ufhp" then DarkMode:RefreshUnitHealthBars() end
			end
		end
	end

	local function ScheduleTargetClassRefresh()
		if dmTargetClassPending then return end
		dmTargetClassPending = true
		local run = function()
			dmTargetClassPending = false
			DarkMode:RefreshTargetClassColors()
		end

		if C_Timer and C_Timer.After then
			C_Timer.After(0, run)
		else
			run()
		end
	end

	local targetClassFrame = CreateFrame("Frame")
	targetClassFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
	targetClassFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
	targetClassFrame:RegisterEvent("UNIT_TARGET")
	targetClassFrame:RegisterEvent("UNIT_FACTION")
	targetClassFrame:RegisterEvent("UNIT_FLAGS")
	targetClassFrame:RegisterEvent("UNIT_CLASSIFICATION_CHANGED")
	targetClassFrame:SetScript("OnEvent", function(_, event, unit)
		if not DarkMode:HasTargetClassColorMode() then return end
		if event == "UNIT_TARGET" then
			if unit ~= "target" and unit ~= "focus" then return end
		elseif event ~= "PLAYER_TARGET_CHANGED" and event ~= "PLAYER_FOCUS_CHANGED" then
			if unit ~= "target" and unit ~= "focus" and unit ~= "targettarget" and unit ~= "focustarget" then return end
		end

		DarkMode:RefreshTargetClassColors()
		if event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" or event == "UNIT_TARGET" then ScheduleTargetClassRefresh() end
	end)
end

function DarkMode:UpdateButtonSurfaceColors(textures, r, g, b, a)
	local desaturate = DarkMode:IsEnabled("DESATURATE", true)
	for _, texture in pairs(textures) do
		if r ~= nil then
			if not texture.dmOriginalButtonColor then
				texture.dmOriginalButtonColor = {texture:GetVertexColor()}
			end
			DarkMode:SetTextureDesaturation(texture, "button", desaturate)
			texture:SetVertexColor(r, g, b, a)
		elseif texture.dmOriginalButtonColor then
			DarkMode:SetTextureDesaturation(texture, "button", false)
			texture:SetVertexColor(unpack(texture.dmOriginalButtonColor))
			texture.dmOriginalButtonColor = nil
		end
	end
end

local dmBrighterControls = {
	["hookedButtons"] = setmetatable({}, {__mode = "k"}),
	["hookedTextures"] = setmetatable({}, {__mode = "k"}),
	["hookedTexts"] = setmetatable({}, {__mode = "k"}),
	["originalTextColors"] = setmetatable({}, {__mode = "k"}),
	["updating"] = setmetatable({}, {__mode = "k"}),
}
local dmSpellDim = {
	["overlays"] = setmetatable({}, {__mode = "k"}),
	["actionButtons"] = setmetatable({}, {__mode = "k"}),
	["icons"] = setmetatable({}, {__mode = "k"}),
	["overlayMasks"] = setmetatable({}, {__mode = "k"}),
	["maskChecked"] = setmetatable({}, {__mode = "k"}),
	["overlayShown"] = setmetatable({}, {__mode = "k"}),
	["overlayAlpha"] = setmetatable({}, {__mode = "k"}),
	["alwaysShow"] = setmetatable({}, {__mode = "k"}),
	["hookedIcons"] = setmetatable({}, {__mode = "k"}),
	["dimTextures"] = setmetatable({}, {__mode = "k"}),
	["texBaseColors"] = setmetatable({}, {__mode = "k"}),
	["hookedDimTex"] = setmetatable({}, {__mode = "k"}),
	["updatingTex"] = setmetatable({}, {__mode = "k"}),
	["hookedButtons"] = setmetatable({}, {__mode = "k"}),
	["hookedFrames"] = setmetatable({}, {__mode = "k"}),
	["pendingContainers"] = setmetatable({}, {__mode = "k"}),
	["hookedGlobals"] = {},
	["flyoutHooked"] = false,
	["pendingAfterCombat"] = false,
	["actionSyncPending"] = false,
	["eventsFrame"] = nil,
	["eventsRegistered"] = false,
	["ticker"] = nil,
	["currentAlpha"] = 0,
	["targetAlpha"] = 0,
	["fadeSpeed"] = 0.6,
	["bagButtons"] = {"MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "DominosKeyRingButton", "KeyRingButton", "CharacterReagentBag0Slot", "BagBarExpandToggle"},
	["extraMicroButtons"] = {"CharacterMicroButton", "ProfessionMicroButton", "PlayerSpellsMicroButton", "SpellbookMicroButton", "TalentMicroButton", "AchievementMicroButton", "QuestLogMicroButton", "HousingMicroButton", "GuildMicroButton", "SocialsMicroButton", "WorldMapMicroButton", "PVPMicroButton", "LFDMicroButton", "LFGMicroButton", "CollectionsMicroButton", "EJMicroButton", "StoreMicroButton", "ShopMicroButton", "HelpMicroButton", "MainMenuMicroButton"},
}

local function DMColorBrighterTexture(tex, typ)
	if not tex or DarkMode:IsForbidden(tex) or not tex.SetVertexColor then return end
	if not DarkMode:IsValidTexture(tex) then return end
	DarkMode:AddBrighterTexture(tex)
	if dmBrighterControls.hookedTextures[tex] == nil then
		dmBrighterControls.hookedTextures[tex] = typ
		hooksecurefunc(tex, "SetVertexColor", function(sel, olr, olg, olb, ola)
			if DarkMode:IsForbidden(sel) or dmBrighterControls.updating[sel] then return end
			local hookTyp = dmBrighterControls.hookedTextures[sel]
			if not hookTyp then return end
			local r, g, b, a = DarkMode:GetTypeColor(hookTyp, sel)
			if r ~= nil and g ~= nil and b ~= nil then
				if not DarkMode:IsSecret(ola) and ola and ola < 1 then a = ola end
				dmBrighterControls.updating[sel] = true
				DarkMode:SetVertexColor(sel, r, g, b, a, hookTyp)
				dmBrighterControls.updating[sel] = nil
			end
		end)
		if type(tex.SetAtlas) == "function" then
			hooksecurefunc(tex, "SetAtlas", function(sel)
				if DarkMode:IsForbidden(sel) or dmBrighterControls.updating[sel] then return end
				local hookTyp = dmBrighterControls.hookedTextures[sel]
				if hookTyp then DMColorBrighterTexture(sel, hookTyp) end
			end)
		end
	else
		dmBrighterControls.hookedTextures[tex] = typ
	end

	local r, g, b, a = DarkMode:GetTypeColor(typ, tex)
	local alpha = tex.GetAlpha and tex:GetAlpha() or nil
	local readableAlpha = alpha ~= nil and not DarkMode:IsSecret(alpha)
	dmBrighterControls.updating[tex] = true
	if r ~= nil and g ~= nil and b ~= nil then
		if readableAlpha and alpha < 1 then a = alpha end
		DarkMode:SetVertexColor(tex, r, g, b, a, typ)
	else
		DarkMode:SetTextureDesaturation(tex, "grayscale", false)
		DarkMode:SetVertexColor(tex, 1, 1, 1, readableAlpha and alpha or 1, typ)
	end
	dmBrighterControls.updating[tex] = nil
end

local function DMColorBrighterButton(btn, typ, includeChecked)
	if not btn or DarkMode:IsForbidden(btn) then return end
	if btn.GetNormalTexture then DMColorBrighterTexture(btn:GetNormalTexture(), typ) end
	if btn.GetPushedTexture then DMColorBrighterTexture(btn:GetPushedTexture(), typ) end
	if btn.GetDisabledTexture then DMColorBrighterTexture(btn:GetDisabledTexture(), typ) end
	if includeChecked and btn.GetCheckedTexture then DMColorBrighterTexture(btn:GetCheckedTexture(), typ) end
	if btn.Icon then DMColorBrighterTexture(btn.Icon, typ) end
	if btn.Texture then DMColorBrighterTexture(btn.Texture, typ) end
	if dmBrighterControls.hookedButtons[btn] == nil then
		dmBrighterControls.hookedButtons[btn] = {typ, includeChecked}
		local function OnButtonTextureChange(sel)
			local info = dmBrighterControls.hookedButtons[sel]
			if info then DMColorBrighterButton(sel, info[1], info[2]) end
		end

		for _, method in ipairs({"SetNormalAtlas", "SetNormalTexture", "SetPushedAtlas", "SetPushedTexture", "SetDisabledAtlas", "SetDisabledTexture"}) do
			if type(btn[method]) == "function" then hooksecurefunc(btn, method, OnButtonTextureChange) end
		end

		if includeChecked then
			for _, method in ipairs({"SetCheckedAtlas", "SetCheckedTexture", "UpdateOrientation"}) do
				if type(btn[method]) == "function" then hooksecurefunc(btn, method, OnButtonTextureChange) end
			end
		end
	else
		dmBrighterControls.hookedButtons[btn][1] = typ
		dmBrighterControls.hookedButtons[btn][2] = includeChecked
	end
end

local function DMColorBrighterText(fs, typ)
	if not fs or DarkMode:IsForbidden(fs) or not fs.SetTextColor then return end
	if dmBrighterControls.originalTextColors[fs] == nil then
		local orr, org, orb, ora = 1, 0.82, 0, 1
		if fs.GetTextColor then
			local cr, cg, cb, ca = fs:GetTextColor()
			if cr ~= nil and cg ~= nil and cb ~= nil and not DarkMode:IsSecret(cr) then
				orr, org, orb, ora = cr, cg, cb, ca or 1
			end
		end
		dmBrighterControls.originalTextColors[fs] = {orr, org, orb, ora}
	end

	DarkMode:AddBrighterTexture(fs)
	if dmBrighterControls.hookedTexts[fs] == nil then
		dmBrighterControls.hookedTexts[fs] = typ
		hooksecurefunc(fs, "SetTextColor", function(sel, cr, cg, cb, ca)
			if DarkMode:IsForbidden(sel) or dmBrighterControls.updating[sel] then return end
			local hookTyp = dmBrighterControls.hookedTexts[sel]
			if not hookTyp then return end
			if cr ~= nil and cg ~= nil and cb ~= nil and not DarkMode:IsSecret(cr) then
				dmBrighterControls.originalTextColors[sel] = {cr, cg, cb, ca or 1}
			end

			local r, g, b, a = DarkMode:GetTypeColor(hookTyp, sel)
			if r ~= nil and g ~= nil and b ~= nil then
				dmBrighterControls.updating[sel] = true
				sel:SetTextColor(r, g, b, a or 1)
				dmBrighterControls.updating[sel] = nil
			end
		end)
	else
		dmBrighterControls.hookedTexts[fs] = typ
	end

	local r, g, b, a = DarkMode:GetTypeColor(typ, fs)
	dmBrighterControls.updating[fs] = true
	if r ~= nil and g ~= nil and b ~= nil then
		fs:SetTextColor(r, g, b, a or 1)
	else
		local orig = dmBrighterControls.originalTextColors[fs]
		fs:SetTextColor(orig[1], orig[2], orig[3], orig[4])
	end
	dmBrighterControls.updating[fs] = nil
end

function DarkMode:UpdateActionBarPageSwitcher()
	for _, bar in ipairs({MainActionBar, MainMenuBar}) do
		local pager = bar and not DarkMode:IsForbidden(bar) and bar.ActionBarPageNumber or nil
		if pager and not DarkMode:IsForbidden(pager) then
			DMColorBrighterButton(pager.UpButton, "actionbuttons", false)
			DMColorBrighterButton(pager.DownButton, "actionbuttons", false)
			DMColorBrighterText(pager.Text, "actionbuttons")
		end
	end

	DMColorBrighterButton(_G["ActionBarUpButton"], "actionbuttons", false)
	DMColorBrighterButton(_G["ActionBarDownButton"], "actionbuttons", false)
	DMColorBrighterText(_G["MainMenuBarPageNumber"], "actionbuttons")
end

function DarkMode:UpdateBuffCollapseButton()
	if BuffFrame and not DarkMode:IsForbidden(BuffFrame) and BuffFrame.CollapseAndExpandButton then
		DMColorBrighterButton(BuffFrame.CollapseAndExpandButton, "buffsanddebuffs", true)
	end
end

function DarkMode:GetDarkenSpellsMode()
	local mode = tonumber(DarkMode:DMGV("DARKENSPELLS", 0)) or 0
	if mode ~= 0 and mode ~= 1 and mode ~= 2 then return 0 end
	return mode
end

function DarkMode:GetDarkenSpellsAmount()
	local amount = tonumber(DarkMode:DMGV("DARKENSPELLSAMOUNT", 40)) or 40
	return DarkMode:MClamp(amount, 5, 75)
end

function DarkMode:EvalTimeDarkness(hourFrac, duskStart, duskEnd, dawnStart, dawnEnd)
	if type(hourFrac) ~= "number" then return 0 end
	hourFrac = hourFrac % 24
	if hourFrac >= duskEnd or hourFrac <= dawnStart then return 1 end
	if hourFrac > duskStart and hourFrac < duskEnd then
		local t = (hourFrac - duskStart) / (duskEnd - duskStart)
		return t * t * (3 - 2 * t)
	end

	if hourFrac > dawnStart and hourFrac < dawnEnd then
		local t = 1 - (hourFrac - dawnStart) / (dawnEnd - dawnStart)
		return t * t * (3 - 2 * t)
	end

	return 0
end

function DarkMode:IsInDarkZone()
	if not (C_Map and C_Map.GetBestMapForUnit) then return false end
	local mapID = C_Map.GetBestMapForUnit("player")
	for _ = 1, 4 do
		if mapID == nil then break end
		if DarkMode:IsDarkZoneMap(mapID) then return true end
		if not C_Map.GetMapInfo then break end
		local info = C_Map.GetMapInfo(mapID)
		mapID = info and info.parentMapID or nil
	end

	return false
end

function DarkMode:GetAutoSpellDarknessFactor()
	local factor = 0
	if DarkMode:IsEnabled("DARKENSPELLSREALLIFE", true) and date then
		local now = date("*t")
		if now and now.hour and now.min then
			local f = DarkMode:EvalTimeDarkness(now.hour + now.min / 60, 18, 21, 5.5, 8)
			if f > factor then factor = f end
		end
	end

	if factor < 1 and DarkMode:IsEnabled("DARKENSPELLSINGAME", true) and GetGameTime then
		local gh, gm = GetGameTime()
		if gh and gm then
			local f = DarkMode:EvalTimeDarkness(gh + gm / 60, 19, 21.5, 5.5, 7.5)
			if f > factor then factor = f end
		end
	end

	if factor < 1 and DarkMode:IsEnabled("DARKENSPELLSINDOORS", true) and ((IsIndoors and IsIndoors()) or (IsInInstance and IsInInstance())) then factor = 1 end
	if factor < 1 and DarkMode:IsEnabled("DARKENSPELLSDARKZONES", true) and DarkMode:IsInDarkZone() then factor = 1 end

	return factor
end

function DarkMode:GetTargetSpellDarkenAlpha()
	local mode = DarkMode:GetDarkenSpellsMode()
	if mode == 0 then return 0 end
	local maxAlpha = DarkMode:GetDarkenSpellsAmount() / 100
	if mode == 1 then return maxAlpha end
	return DarkMode:MClamp(maxAlpha * DarkMode:GetAutoSpellDarknessFactor(), 0, 0.75)
end

local function DMHasVisibleSpellIcon(icon, skipForbidden)
	if not icon or (not skipForbidden and DarkMode:IsForbidden(icon)) then return false end
	if icon.IsShown then
		local ok, shown = pcall(icon.IsShown, icon)
		if ok and not (dmIsSecretValue and dmIsSecretValue(shown)) and not shown then return false end
	end

	if icon.GetTexture then
		local ok, tex = pcall(icon.GetTexture, icon)
		if ok and tex ~= nil then return true end
	end

	if icon.GetAtlas then
		local ok, atlas = pcall(icon.GetAtlas, icon)
		if ok and atlas ~= nil and ((dmIsSecretValue and dmIsSecretValue(atlas)) or atlas ~= "") then return true end
	end

	return false
end

dmSpellDim.IsManagedTexture = function(tex)
	for _, tab in pairs(DMTextures) do
		if tab[tex] then return true end
	end

	return false
end

dmSpellDim.SyncOverlayMask = function(btn, icon, overlay, skipForbidden)
	if not overlay or (not skipForbidden and DarkMode:IsForbidden(overlay)) or not overlay.AddMaskTexture then return end
	local wantMask = btn and (skipForbidden or not DarkMode:IsForbidden(btn)) and btn.IconMask or nil
	if wantMask ~= nil and ((dmIsSecretValue and dmIsSecretValue(wantMask)) or DarkMode:IsForbidden(wantMask)) then wantMask = nil end
	if wantMask == nil and icon and icon ~= btn and (skipForbidden or not DarkMode:IsForbidden(icon)) and icon.GetNumMaskTextures and icon.GetMaskTexture then
		local ok, count = pcall(icon.GetNumMaskTextures, icon)
		if ok and type(count) == "number" and not (dmIsSecretValue and dmIsSecretValue(count)) and count > 0 then
			local okm, mask = pcall(icon.GetMaskTexture, icon, 1)
			if okm and mask ~= nil and not (dmIsSecretValue and dmIsSecretValue(mask)) and not DarkMode:IsForbidden(mask) then wantMask = mask end
		end
	end

	local curMask = dmSpellDim.overlayMasks[overlay]
	if curMask ~= wantMask then
		if curMask and not DarkMode:IsForbidden(curMask) and overlay.RemoveMaskTexture then pcall(overlay.RemoveMaskTexture, overlay, curMask) end
		if wantMask then pcall(overlay.AddMaskTexture, overlay, wantMask) end
		dmSpellDim.overlayMasks[overlay] = wantMask
	end

	dmSpellDim.maskChecked[overlay] = true
end

dmSpellDim.GetOverlayLayer = function(icon, isAura)
	if icon and not DarkMode:IsForbidden(icon) and icon.GetDrawLayer then
		local ok, iconLayer, iconSub = pcall(icon.GetDrawLayer, icon)
		if ok and iconLayer ~= nil and not DarkMode:IsSecret(iconLayer) and type(iconLayer) == "string" then
			local sub = (iconSub ~= nil and not DarkMode:IsSecret(iconSub) and type(iconSub) == "number") and iconSub or 0
			if isAura then
				if sub < 7 then return iconLayer, sub + 1 end
				if iconLayer == "BACKGROUND" then return "BORDER", -8 end
				if iconLayer == "BORDER" then return "ARTWORK", -8 end
				if iconLayer == "ARTWORK" then return "OVERLAY", -8 end
				return "OVERLAY", 7
			end

			if iconLayer == "BACKGROUND" or iconLayer == "BORDER" then return "ARTWORK", 0 end
			return iconLayer, math.min(sub + 1, 7)
		end
	end

	return "ARTWORK", 1
end

dmSpellDim.FindAuraIcon = function(btn, btnName)
	local icon = btn.Icon or btn.icon or (btnName and _G[btnName .. "Icon"])
	if icon and not DarkMode:IsForbidden(icon) then return icon end
	if btn.GetRegions then
		local ok, regions = pcall(function() return {btn:GetRegions()} end)
		if ok and regions then
			local dmBorder = btn.dmAuraBorder
			local dimOverlay = dmSpellDim.overlays[btn]
			for _, region in ipairs(regions) do
				if region and not DarkMode:IsForbidden(region) and region ~= dmBorder and region ~= dimOverlay and DMIsObjectType(region, "Texture") and not DMIsObjectType(region, "MaskTexture") then
					local okL, layer = pcall(region.GetDrawLayer, region)
					if okL and layer ~= nil and not DarkMode:IsSecret(layer) and (layer == "BACKGROUND" or layer == "ARTWORK") then return region end
				end
			end
		end
	end

	return nil
end

dmSpellDim.SyncDimTexture = function(tex)
	if not tex or DarkMode:IsForbidden(tex) then return end
	if dmSpellDim.IsManagedTexture(tex) then return end
	local base = dmSpellDim.texBaseColors[tex]
	if not base then return end
	local alpha = dmSpellDim.currentAlpha
	local mul = 1 - alpha
	dmSpellDim.updatingTex[tex] = true
	if alpha > 0.001 then
		pcall(tex.SetVertexColor, tex, base[1] * mul, base[2] * mul, base[3] * mul, base[4])
	else
		pcall(tex.SetVertexColor, tex, base[1], base[2], base[3], base[4])
	end

	dmSpellDim.updatingTex[tex] = nil
end

dmSpellDim.RegisterDimTexture = function(tex)
	if not tex or DarkMode:IsForbidden(tex) or not tex.SetVertexColor then return end
	if type(tex.IsObjectType) == "function" and (not DMIsObjectType(tex, "Texture") or DMIsObjectType(tex, "MaskTexture")) then return end
	if dmSpellDim.IsManagedTexture(tex) then return end
	if tex.GetDrawLayer then
		local okL, layer = pcall(tex.GetDrawLayer, tex)
		if okL and layer ~= nil and not DarkMode:IsSecret(layer) and layer == "HIGHLIGHT" then return end
	end

	if dmSpellDim.texBaseColors[tex] == nil then
		local br, bg, bb, ba = 1, 1, 1, 1
		if tex.GetVertexColor then
			local ok, cr, cg, cb, ca = pcall(tex.GetVertexColor, tex)
			if ok and cr ~= nil and cg ~= nil and cb ~= nil and not DarkMode:IsSecret(cr) and not DarkMode:IsSecret(cg) and not DarkMode:IsSecret(cb) then
				br, bg, bb = cr, cg, cb
				if ca ~= nil and not DarkMode:IsSecret(ca) then ba = ca end
			end
		end

		dmSpellDim.texBaseColors[tex] = {br, bg, bb, ba}
	end

	dmSpellDim.dimTextures[tex] = true
	if dmSpellDim.hookedDimTex[tex] == nil then
		dmSpellDim.hookedDimTex[tex] = true
		hooksecurefunc(tex, "SetVertexColor", function(sel, cr, cg, cb, ca)
			if DarkMode:IsForbidden(sel) or dmSpellDim.updatingTex[sel] then return end
			if not dmSpellDim.dimTextures[sel] or dmSpellDim.IsManagedTexture(sel) then return end
			if cr ~= nil and cg ~= nil and cb ~= nil and not DarkMode:IsSecret(cr) and not DarkMode:IsSecret(cg) and not DarkMode:IsSecret(cb) then
				local alpha = (ca ~= nil and not DarkMode:IsSecret(ca)) and ca or 1
				dmSpellDim.texBaseColors[sel] = {cr, cg, cb, alpha}
			end

			if dmSpellDim.currentAlpha > 0.001 then dmSpellDim.SyncDimTexture(sel) end
		end)
	end

	dmSpellDim.SyncDimTexture(tex)
end

local function DMSyncSpellDimOverlay(btn, checkMask)
	if not btn then return end
	if DarkMode:IsForbidden(btn) then
		if InCombatLockdown and InCombatLockdown() then dmSpellDim.pendingAfterCombat = true end
		return
	end

	local overlay = dmSpellDim.overlays[btn]
	if not overlay then return end
	if DarkMode:IsForbidden(overlay) then
		if InCombatLockdown and InCombatLockdown() then dmSpellDim.pendingAfterCombat = true end
		return
	end

	local icon = dmSpellDim.icons[btn]
	local alpha = dmSpellDim.currentAlpha
	if alpha > 0.001 and icon and not DarkMode:IsForbidden(icon) and (dmSpellDim.alwaysShow[btn] or DMHasVisibleSpellIcon(icon, true)) then
		if checkMask or not dmSpellDim.maskChecked[overlay] then dmSpellDim.SyncOverlayMask(btn, icon, overlay, true) end
		local okA = true
		if dmSpellDim.overlayAlpha[overlay] ~= alpha then
			okA = pcall(overlay.SetAlpha, overlay, alpha)
			if okA then dmSpellDim.overlayAlpha[overlay] = alpha end
		end

		local okS = true
		if dmSpellDim.overlayShown[overlay] ~= true then
			okS = pcall(overlay.Show, overlay)
			if okS then dmSpellDim.overlayShown[overlay] = true end
		end

		if (not okA or not okS) and InCombatLockdown and InCombatLockdown() then dmSpellDim.pendingAfterCombat = true end
	elseif dmSpellDim.overlayShown[overlay] ~= false then
		local okH = pcall(overlay.Hide, overlay)
		if okH then
			dmSpellDim.overlayShown[overlay] = false
		elseif InCombatLockdown and InCombatLockdown() then
			dmSpellDim.pendingAfterCombat = true
		end
	end
end

function DarkMode:SyncSpellDimOverlay(btn)
	if not btn then return end
	DMSyncSpellDimOverlay(btn, true)
end

local function DMSyncAllSpellDimOverlays()
	for btn in pairs(dmSpellDim.overlays) do
		DMSyncSpellDimOverlay(btn)
	end

	for tex in pairs(dmSpellDim.dimTextures) do
		if not DarkMode:IsForbidden(tex) then dmSpellDim.SyncDimTexture(tex) end
	end
end

dmSpellDim.SyncActionButtons = function()
	dmSpellDim.actionSyncPending = false
	if DarkMode:GetDarkenSpellsMode() == 0 then return end
	for btn in pairs(dmSpellDim.actionButtons) do
		DMSyncSpellDimOverlay(btn)
	end
end

dmSpellDim.QueueActionSync = function()
	if dmSpellDim.actionSyncPending then return end
	dmSpellDim.actionSyncPending = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0, dmSpellDim.SyncActionButtons)
	else
		dmSpellDim.SyncActionButtons()
	end
end

local function DMEnsureSpellDimOverlay(btn, btnName, isAura, explicitIcon, alwaysShow)
	if not btn or DarkMode:IsForbidden(btn) then return end
	local icon = explicitIcon or btn.icon or btn.Icon or (btnName and _G[btnName .. "Icon"])
	if not icon or DarkMode:IsForbidden(icon) then return end
	dmSpellDim.icons[btn] = icon
	if not isAura then dmSpellDim.actionButtons[btn] = true end
	if alwaysShow then dmSpellDim.alwaysShow[btn] = true end
	local overlay = dmSpellDim.overlays[btn]
	if overlay == nil then
		if not btn.CreateTexture then return end
		local layer, sublevel = dmSpellDim.GetOverlayLayer(icon ~= btn and icon or nil, isAura)
		local okCreate, created = pcall(btn.CreateTexture, btn, nil, layer, nil, sublevel)
		if not okCreate or not created or DarkMode:IsForbidden(created) then return end
		overlay = created
		pcall(overlay.SetAllPoints, overlay, icon)
		if overlay.SetColorTexture then
			pcall(overlay.SetColorTexture, overlay, 0, 0, 0, 1)
		else
			pcall(overlay.SetTexture, overlay, "Interface\\Buttons\\WHITE8X8")
			pcall(overlay.SetVertexColor, overlay, 0, 0, 0, 1)
		end

		dmSpellDim.SyncOverlayMask(btn, icon, overlay, true)
		pcall(overlay.Hide, overlay)
		dmSpellDim.overlayShown[overlay] = false
		dmSpellDim.overlays[btn] = overlay
	elseif not DarkMode:IsForbidden(overlay) then
		dmSpellDim.SyncOverlayMask(btn, icon, overlay, true)
	end

	if not alwaysShow and icon ~= btn and dmSpellDim.hookedIcons[icon] == nil then
		dmSpellDim.hookedIcons[icon] = btn
		local function OnIconChanged(sel)
			if dmSpellDim.currentAlpha <= 0.001 then return end
			local owner = dmSpellDim.hookedIcons[sel]
			if owner then DMSyncSpellDimOverlay(owner) end
		end

		for _, method in ipairs({"Show", "Hide", "SetTexture", "SetAtlas"}) do
			if type(icon[method]) == "function" then hooksecurefunc(icon, method, OnIconChanged) end
		end
	end
end

dmSpellDim.RegisterMicroButton = function(btn, btnName)
	if not btn or DarkMode:IsForbidden(btn) then return end
	btnName = btnName or DarkMode:GetName(btn)
	local skip = {}
	if btnName and _G[btnName .. ".DMBorder"] then skip[_G[btnName .. ".DMBorder"]] = true end
	if btn.GetHighlightTexture then
		local hl = btn:GetHighlightTexture()
		if hl then skip[hl] = true end
	end

	for _, key in ipairs({"FlashBorder", "FlashContent", "NotificationOverlay", "NewFeature"}) do
		if btn[key] then skip[btn[key]] = true end
	end

	local function TryDim(tex)
		if tex and not skip[tex] then dmSpellDim.RegisterDimTexture(tex) end
	end

	if btn.GetNormalTexture then TryDim(btn:GetNormalTexture()) end
	if btn.GetPushedTexture then TryDim(btn:GetPushedTexture()) end
	if btn.GetDisabledTexture then TryDim(btn:GetDisabledTexture()) end
	for _, key in ipairs({"Background", "PushedBackground", "Portrait", "Icon", "icon", "Texture", "Emblem", "MainMenuBarPerformanceBar"}) do
		TryDim(btn[key])
	end

	if btn.GetRegions then
		for _, region in ipairs({btn:GetRegions()}) do
			TryDim(region)
		end
	end

	if btnName == "CharacterMicroButton" then TryDim(_G["MicroButtonPortrait"]) end
	if btnName == "MainMenuMicroButton" then TryDim(_G["MainMenuBarPerformanceBar"]) end
	if btnName == "GuildMicroButton" then
		local tabard = btn.Tabard or _G["GuildMicroButtonTabard"]
		if tabard and not DarkMode:IsForbidden(tabard) then
			for _, key in ipairs({"background", "emblem", "Background", "Emblem"}) do
				TryDim(tabard[key])
			end

			if tabard.GetRegions then
				for _, region in ipairs({tabard:GetRegions()}) do
					TryDim(region)
				end
			end
		end
	end

	if dmSpellDim.hookedButtons[btn] == nil then
		dmSpellDim.hookedButtons[btn] = "micro"
		local function OnMicroTextureChange(sel)
			if DarkMode:GetDarkenSpellsMode() ~= 0 then dmSpellDim.RegisterMicroButton(sel) end
		end

		for _, method in ipairs({"SetNormalAtlas", "SetNormalTexture", "SetPushedAtlas", "SetPushedTexture", "SetDisabledAtlas", "SetDisabledTexture"}) do
			if type(btn[method]) == "function" then hooksecurefunc(btn, method, OnMicroTextureChange) end
		end
	end
end

dmSpellDim.ScanMicroMenu = function()
	local seen = {}
	local function Visit(btn, btnName)
		if not btn or seen[btn] or DarkMode:IsForbidden(btn) then return end
		seen[btn] = true
		dmSpellDim.RegisterMicroButton(btn, btnName)
	end

	local microButtons = DarkMode:GetMicroMenuButtons()
	if microButtons then
		for _, name in pairs(microButtons) do
			if type(name) == "string" then Visit(_G[name], name) end
		end
	end

	for _, name in ipairs(dmSpellDim.extraMicroButtons) do
		Visit(_G[name], name)
	end

	for _, holderName in ipairs({"MicroMenu", "ForeverClassicUIMicroGroup"}) do
		local holder = _G[holderName]
		if holder and not DarkMode:IsForbidden(holder) and holder.GetChildren then
			for _, child in ipairs({holder:GetChildren()}) do
				if child and not DarkMode:IsForbidden(child) and DMIsObjectType(child, "Button") then Visit(child) end
			end
		end
	end
end

dmSpellDim.RegisterBagButton = function(btn, btnName)
	if not btn or DarkMode:IsForbidden(btn) then return end
	btnName = btnName or DarkMode:GetName(btn)
	local icon = btn.icon or btn.Icon or (btnName and _G[btnName .. "IconTexture"])
	if icon and not DarkMode:IsForbidden(icon) then
		dmSpellDim.RegisterDimTexture(icon)
		return
	end

	if btn.GetNormalTexture then dmSpellDim.RegisterDimTexture(btn:GetNormalTexture()) end
	if btn.GetPushedTexture then dmSpellDim.RegisterDimTexture(btn:GetPushedTexture()) end
	if btn.GetDisabledTexture then dmSpellDim.RegisterDimTexture(btn:GetDisabledTexture()) end
	if dmSpellDim.hookedButtons[btn] == nil then
		dmSpellDim.hookedButtons[btn] = "bag"
		local function OnBagTextureChange(sel)
			if DarkMode:GetDarkenSpellsMode() ~= 0 then dmSpellDim.RegisterBagButton(sel) end
		end

		for _, method in ipairs({"SetNormalAtlas", "SetNormalTexture", "SetPushedAtlas", "SetPushedTexture", "SetDisabledAtlas", "SetDisabledTexture"}) do
			if type(btn[method]) == "function" then hooksecurefunc(btn, method, OnBagTextureChange) end
		end
	end
end

dmSpellDim.ScanBags = function()
	local seen = {}
	local function Visit(btn, btnName)
		if not btn or seen[btn] or DarkMode:IsForbidden(btn) then return end
		seen[btn] = true
		dmSpellDim.RegisterBagButton(btn, btnName)
	end

	for _, name in ipairs(dmSpellDim.bagButtons) do
		Visit(_G[name], name)
	end

	for _, holderName in ipairs({"BagsBar", "ForeverClassicUIBagsExtra"}) do
		local holder = _G[holderName]
		if holder and not DarkMode:IsForbidden(holder) and holder.GetChildren then
			for _, child in ipairs({holder:GetChildren()}) do
				if child and not DarkMode:IsForbidden(child) and DMIsObjectType(child, "Button") then Visit(child) end
			end
		end
	end
end

dmSpellDim.RegisterAuraButton = function(btn, btnName, forceAlwaysShow)
	if not btn then return end
	if DarkMode:IsForbidden(btn) then
		if InCombatLockdown and InCombatLockdown() then dmSpellDim.pendingAfterCombat = true end
		return
	end

	if btn.isAuraAnchor then return end
	if BuffFrame and btn == BuffFrame.CollapseAndExpandButton then return end
	local isAuraObj = DMIsObjectType(btn, "AuraButton")
	local alwaysShow = forceAlwaysShow or isAuraObj
	local icon = dmSpellDim.FindAuraIcon(btn, btnName)
	if not icon and alwaysShow then icon = btn end
	if not icon then return end
	if isAuraObj or forceAlwaysShow then
		pcall(DMEnsureSpellDimOverlay, btn, btnName, true, icon, alwaysShow)
	else
		DMEnsureSpellDimOverlay(btn, btnName, true, icon, alwaysShow)
	end

	if dmSpellDim.currentAlpha > 0.001 then DMSyncSpellDimOverlay(btn) end
end

function DarkMode:RegisterSpellDimAuraButton(btn, forceAlwaysShow)
	if DarkMode:GetDarkenSpellsMode() == 0 then return end
	dmSpellDim.RegisterAuraButton(btn, nil, forceAlwaysShow)
end

dmSpellDim.ScanAuraList = function(list)
	if type(list) ~= "table" then return end
	for _, btn in pairs(list) do
		dmSpellDim.RegisterAuraButton(btn)
	end
end

dmSpellDim.ScanAuraContainerChildren = function(parent)
	if not parent or DarkMode:IsForbidden(parent) or not parent.GetChildren then return end
	local children = {pcall(parent.GetChildren, parent)}
	if not children[1] then return end
	for index = 2, #children do
		local child = children[index]
		if child and not DarkMode:IsForbidden(child) then
			if DMIsObjectType(child, "AuraButton") then
				pcall(dmSpellDim.RegisterAuraButton, child, nil, true)
			else
				dmSpellDim.ScanAuraContainerChildren(child)
			end
		end
	end
end

dmSpellDim.ScanUnitAuraFrame = function(frame)
	if not frame or DarkMode:IsForbidden(frame) then return end
	if frame.GetAuraContainer then
		local ok, container = pcall(frame.GetAuraContainer, frame)
		if ok and container and not DarkMode:IsForbidden(container) then dmSpellDim.ScanAuraContainerChildren(container) end
	end

	if frame.auraPools then
		if type(frame.auraPools.EnumerateActive) == "function" then
			for btn in frame.auraPools:EnumerateActive() do
				dmSpellDim.RegisterAuraButton(btn)
			end
		elseif type(frame.auraPools.GetPool) == "function" then
			for _, tpl in ipairs({"TargetBuffFrameTemplate", "TargetDebuffFrameTemplate"}) do
				local pool = frame.auraPools:GetPool(tpl)
				if pool and type(pool.EnumerateActive) == "function" then
					for btn in pool:EnumerateActive() do
						dmSpellDim.RegisterAuraButton(btn)
					end
				end
			end
		end
	end

	if frame.auraPool and type(frame.auraPool.EnumerateActive) == "function" then
		for btn in frame.auraPool:EnumerateActive() do
			dmSpellDim.RegisterAuraButton(btn)
		end
	end

	if frame.buffFrames then dmSpellDim.ScanAuraList(frame.buffFrames) end
	if frame.debuffFrames then dmSpellDim.ScanAuraList(frame.debuffFrames) end
	if dmSpellDim.hookedFrames[frame] == nil then
		dmSpellDim.hookedFrames[frame] = true
		local function OnUnitAuras(sel)
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			dmSpellDim.ScanUnitAuraFrame(sel)
			if sel.GetAuraContainer and C_Timer and C_Timer.After and not dmSpellDim.pendingContainers[sel] then
				dmSpellDim.pendingContainers[sel] = true
				C_Timer.After(0, function()
					dmSpellDim.pendingContainers[sel] = nil
					if DarkMode:GetDarkenSpellsMode() ~= 0 then dmSpellDim.ScanUnitAuraFrame(sel) end
				end)
			end
		end

		for _, method in ipairs({"UpdateAuras", "UpdateAuraFrames"}) do
			if type(frame[method]) == "function" then hooksecurefunc(frame, method, OnUnitAuras) end
		end
	end
end

dmSpellDim.ScanClassicPrefix = function(prefix, maxCount)
	for i = 1, maxCount do
		local btnName = prefix .. i
		local btn = _G[btnName]
		if btn then dmSpellDim.RegisterAuraButton(btn, btnName) end
	end
end

dmSpellDim.ScanNameplateAuras = function(plate)
	if not plate or DarkMode:IsForbidden(plate) then return end
	local uf = plate.UnitFrame
	if not uf or DarkMode:IsForbidden(uf) then return end
	if uf.buffFrames then dmSpellDim.ScanAuraList(uf.buffFrames) end
	if uf.debuffFrames then dmSpellDim.ScanAuraList(uf.debuffFrames) end
	local bf = uf.BuffFrame
	if not bf or DarkMode:IsForbidden(bf) then return end
	if bf.auraPool and type(bf.auraPool.EnumerateActive) == "function" then
		for btn in bf.auraPool:EnumerateActive() do
			dmSpellDim.RegisterAuraButton(btn)
		end
	end

	if type(bf.buffList) == "table" then dmSpellDim.ScanAuraList(bf.buffList) end
	if bf.GetChildren then
		local children = {pcall(bf.GetChildren, bf)}
		if children[1] then
			for i = 2, #children do
				local child = children[i]
				if child and not DarkMode:IsForbidden(child) and (DMIsObjectType(child, "AuraButton") or child.Icon or child.icon) then dmSpellDim.RegisterAuraButton(child) end
			end
		end
	end

	if dmSpellDim.hookedFrames[bf] == nil and type(bf.UpdateBuffs) == "function" then
		dmSpellDim.hookedFrames[bf] = true
		hooksecurefunc(bf, "UpdateBuffs", function()
			if DarkMode:GetDarkenSpellsMode() ~= 0 then dmSpellDim.ScanNameplateAuras(plate) end
		end)
	end
end

dmSpellDim.ScanCompactFrames = function()
	for m = 1, 5 do
		dmSpellDim.ScanUnitAuraFrame(_G["CompactPartyFrameMember" .. m])
		dmSpellDim.ScanUnitAuraFrame(_G["CompactArenaFrameMember" .. m])
	end

	for i = 1, 40 do
		dmSpellDim.ScanUnitAuraFrame(_G["CompactRaidFrame" .. i])
	end

	for g = 1, 8 do
		for m = 1, 5 do
			dmSpellDim.ScanUnitAuraFrame(_G["CompactRaidGroup" .. g .. "Member" .. m])
		end
	end
end

dmSpellDim.ScanPartyFrames = function()
	if PartyFrame and not DarkMode:IsForbidden(PartyFrame) then
		for i = 1, 4 do
			local member = PartyFrame["MemberFrame" .. i]
			if member then
				dmSpellDim.ScanUnitAuraFrame(member)
				if member.PetFrame then dmSpellDim.ScanUnitAuraFrame(member.PetFrame) end
			end
		end
	end

	for i = 1, 4 do
		dmSpellDim.ScanClassicPrefix("PartyMemberFrame" .. i .. "Debuff", 4)
		dmSpellDim.ScanClassicPrefix("PartyMemberFrame" .. i .. "PetFrameDebuff", 4)
	end

	dmSpellDim.ScanClassicPrefix("PartyMemberBuffTooltipBuff", 16)
	dmSpellDim.ScanClassicPrefix("PartyMemberBuffTooltipDebuff", 8)
end

dmSpellDim.EnsureGlobalAuraHooks = function()
	if AuraFrameMixin and type(AuraFrameMixin.Update) == "function" and not dmSpellDim.hookedGlobals["AuraFrameMixin.Update"] then
		dmSpellDim.hookedGlobals["AuraFrameMixin.Update"] = true
		hooksecurefunc(AuraFrameMixin, "Update", function(sel)
			if DarkMode:GetDarkenSpellsMode() ~= 0 and sel and not DarkMode:IsForbidden(sel) and sel.auraFrames then dmSpellDim.ScanAuraList(sel.auraFrames) end
		end)
	end

	if type(CompactUnitFrame_UpdateAuras) == "function" and not dmSpellDim.hookedGlobals["CompactUnitFrame_UpdateAuras"] then
		dmSpellDim.hookedGlobals["CompactUnitFrame_UpdateAuras"] = true
		hooksecurefunc("CompactUnitFrame_UpdateAuras", function(frame)
			if DarkMode:GetDarkenSpellsMode() == 0 or not frame or DarkMode:IsForbidden(frame) then return end
			if frame.buffFrames then dmSpellDim.ScanAuraList(frame.buffFrames) end
			if frame.debuffFrames then dmSpellDim.ScanAuraList(frame.debuffFrames) end
		end)
	end

	if type(_G["BuffFrame_UpdateAllBuffAnchors"]) == "function" and not dmSpellDim.hookedGlobals["BuffFrame_UpdateAllBuffAnchors"] then
		dmSpellDim.hookedGlobals["BuffFrame_UpdateAllBuffAnchors"] = true
		hooksecurefunc("BuffFrame_UpdateAllBuffAnchors", function()
			if DarkMode:GetDarkenSpellsMode() ~= 0 then dmSpellDim.ScanClassicPrefix("BuffButton", 32) end
		end)
	end

	if type(_G["DebuffButton_UpdateAnchors"]) == "function" and not dmSpellDim.hookedGlobals["DebuffButton_UpdateAnchors"] then
		dmSpellDim.hookedGlobals["DebuffButton_UpdateAnchors"] = true
		hooksecurefunc("DebuffButton_UpdateAnchors", function(buttonName, index)
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			if type(buttonName) == "string" and index then
				local btnName = buttonName .. index
				dmSpellDim.RegisterAuraButton(_G[btnName], btnName)
			else
				dmSpellDim.ScanClassicPrefix("DebuffButton", 16)
			end
		end)
	end

	if type(_G["BuffFrame_Update"]) == "function" and not dmSpellDim.hookedGlobals["BuffFrame_Update"] then
		dmSpellDim.hookedGlobals["BuffFrame_Update"] = true
		hooksecurefunc("BuffFrame_Update", function()
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			dmSpellDim.ScanClassicPrefix("BuffButton", 32)
			dmSpellDim.ScanClassicPrefix("DebuffButton", 16)
			dmSpellDim.ScanClassicPrefix("TempEnchant", 3)
		end)
	end

	if type(_G["TemporaryEnchantFrame_Update"]) == "function" and not dmSpellDim.hookedGlobals["TemporaryEnchantFrame_Update"] then
		dmSpellDim.hookedGlobals["TemporaryEnchantFrame_Update"] = true
		hooksecurefunc("TemporaryEnchantFrame_Update", function()
			if DarkMode:GetDarkenSpellsMode() ~= 0 then dmSpellDim.ScanClassicPrefix("TempEnchant", 3) end
		end)
	end

	if type(_G["TargetFrame_UpdateAuras"]) == "function" and not dmSpellDim.hookedGlobals["TargetFrame_UpdateAuras"] then
		dmSpellDim.hookedGlobals["TargetFrame_UpdateAuras"] = true
		hooksecurefunc("TargetFrame_UpdateAuras", function(frame)
			if DarkMode:GetDarkenSpellsMode() == 0 or not frame or DarkMode:IsForbidden(frame) then return end
			local name = DarkMode:GetName(frame)
			if name then
				dmSpellDim.ScanClassicPrefix(name .. "Buff", 32)
				dmSpellDim.ScanClassicPrefix(name .. "Debuff", 16)
			end
		end)
	end

	if type(_G["TargetFrame_UpdateBuffAnchor"]) == "function" and not dmSpellDim.hookedGlobals["TargetFrame_UpdateBuffAnchor"] then
		dmSpellDim.hookedGlobals["TargetFrame_UpdateBuffAnchor"] = true
		hooksecurefunc("TargetFrame_UpdateBuffAnchor", function(_, button, index)
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			local btnName = type(button) == "string" and index and (button .. index) or nil
			local btn = btnName and _G[btnName] or button
			dmSpellDim.RegisterAuraButton(btn, btnName)
		end)
	end

	if type(_G["TargetFrame_UpdateDebuffAnchor"]) == "function" and not dmSpellDim.hookedGlobals["TargetFrame_UpdateDebuffAnchor"] then
		dmSpellDim.hookedGlobals["TargetFrame_UpdateDebuffAnchor"] = true
		hooksecurefunc("TargetFrame_UpdateDebuffAnchor", function(_, button, index)
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			local btnName = type(button) == "string" and index and (button .. index) or nil
			local btn = btnName and _G[btnName] or button
			dmSpellDim.RegisterAuraButton(btn, btnName)
		end)
	end

	if type(_G["RefreshDebuffs"]) == "function" and not dmSpellDim.hookedGlobals["RefreshDebuffs"] then
		dmSpellDim.hookedGlobals["RefreshDebuffs"] = true
		hooksecurefunc("RefreshDebuffs", function(frame)
			if DarkMode:GetDarkenSpellsMode() == 0 or not frame or DarkMode:IsForbidden(frame) then return end
			local name = DarkMode:GetName(frame)
			if name then
				dmSpellDim.ScanClassicPrefix(name .. "Debuff", 4)
				dmSpellDim.ScanClassicPrefix(name .. "Buff", 4)
			end
		end)
	end

	if type(_G["PartyMemberBuffTooltip_Update"]) == "function" and not dmSpellDim.hookedGlobals["PartyMemberBuffTooltip_Update"] then
		dmSpellDim.hookedGlobals["PartyMemberBuffTooltip_Update"] = true
		hooksecurefunc("PartyMemberBuffTooltip_Update", function()
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			dmSpellDim.ScanClassicPrefix("PartyMemberBuffTooltipBuff", 16)
			dmSpellDim.ScanClassicPrefix("PartyMemberBuffTooltipDebuff", 8)
		end)
	end
end

dmSpellDim.ScanAllAuras = function()
	for _, frameName in ipairs({"BuffFrame", "DebuffFrame", "ExternalDefensivesFrame"}) do
		local auraFrame = _G[frameName]
		if auraFrame and not DarkMode:IsForbidden(auraFrame) then
			if auraFrame.auraFrames then dmSpellDim.ScanAuraList(auraFrame.auraFrames) end
			if dmSpellDim.hookedFrames[auraFrame] == nil and type(auraFrame.UpdateAuras) == "function" then
				dmSpellDim.hookedFrames[auraFrame] = true
				hooksecurefunc(auraFrame, "UpdateAuras", function(sel)
					if DarkMode:GetDarkenSpellsMode() ~= 0 and sel and not DarkMode:IsForbidden(sel) and sel.auraFrames then dmSpellDim.ScanAuraList(sel.auraFrames) end
				end)
			end
		end
	end

	dmSpellDim.ScanClassicPrefix("BuffButton", 32)
	dmSpellDim.ScanClassicPrefix("DebuffButton", 16)
	dmSpellDim.ScanClassicPrefix("TempEnchant", 3)
	if DarkMode.ScanCustomTargetAuraDimButtons then DarkMode:ScanCustomTargetAuraDimButtons() end
	for _, frameName in ipairs({"TargetFrame", "FocusFrame", "TargetFrameToT", "FocusFrameToT", "PetFrame"}) do
		dmSpellDim.ScanUnitAuraFrame(_G[frameName])
	end

	for i = 1, 5 do
		local boss = _G["Boss" .. i .. "TargetFrame"]
		if boss then dmSpellDim.ScanUnitAuraFrame(boss) end
		dmSpellDim.ScanClassicPrefix("Boss" .. i .. "TargetFrameBuff", 32)
		dmSpellDim.ScanClassicPrefix("Boss" .. i .. "TargetFrameDebuff", 16)
	end

	dmSpellDim.ScanClassicPrefix("TargetFrameBuff", 32)
	dmSpellDim.ScanClassicPrefix("TargetFrameDebuff", 16)
	dmSpellDim.ScanClassicPrefix("FocusFrameBuff", 32)
	dmSpellDim.ScanClassicPrefix("FocusFrameDebuff", 16)
	dmSpellDim.ScanClassicPrefix("TargetFrameToTDebuff", 4)
	dmSpellDim.ScanClassicPrefix("FocusFrameToTDebuff", 4)
	dmSpellDim.ScanClassicPrefix("PetFrameDebuff", 4)
	dmSpellDim.ScanClassicPrefix("PetFrameBuff", 4)
	dmSpellDim.ScanPartyFrames()
	dmSpellDim.ScanCompactFrames()
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
			dmSpellDim.ScanNameplateAuras(plate)
		end
	end

	dmSpellDim.EnsureGlobalAuraHooks()
end

local function DMScanSpellDimButtons()
	local uiTab = DarkMode:GetUiTable()
	local abList = uiTab and uiTab["ActionButtons"] or nil
	if abList then
		for _, name in pairs(abList) do
			local maxButtons = (name == "BT4Button" or name == "DominosActionButton") and 200 or 12
			for x = 1, maxButtons do
				local btnName = name .. x
				local btn = _G[btnName]
				if btn then DMEnsureSpellDimOverlay(btn, btnName) end
			end
		end
	end

	for x = 1, 12 do
		local btnName = "SpellFlyoutButton" .. x
		local btn = _G[btnName]
		if btn then DMEnsureSpellDimOverlay(btn, btnName) end
	end

	for x = 1, 6 do
		local btnName = "OverrideActionBarButton" .. x
		local btn = _G[btnName]
		if btn then DMEnsureSpellDimOverlay(btn, btnName) end
	end

	if ExtraActionButton1 then DMEnsureSpellDimOverlay(ExtraActionButton1, "ExtraActionButton1") end
	if SpellFlyout and not dmSpellDim.flyoutHooked and not DarkMode:IsForbidden(SpellFlyout) then
		dmSpellDim.flyoutHooked = true
		SpellFlyout:HookScript("OnShow", function()
			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			for x = 1, 12 do
				local btnName = "SpellFlyoutButton" .. x
				local btn = _G[btnName]
				if btn then
					DMEnsureSpellDimOverlay(btn, btnName)
					DMSyncSpellDimOverlay(btn)
				end
			end
		end)
	end

	dmSpellDim.ScanMicroMenu()
	dmSpellDim.ScanBags()
	dmSpellDim.ScanAllAuras()
end

local function DMOnSpellDimUpdate(sel, elapsed)
	local target = dmSpellDim.targetAlpha
	local current = dmSpellDim.currentAlpha
	local step = (elapsed or 0.016) * dmSpellDim.fadeSpeed
	if math.abs(target - current) <= step then
		dmSpellDim.currentAlpha = target
		sel:SetScript("OnUpdate", nil)
	elseif target > current then
		dmSpellDim.currentAlpha = current + step
	else
		dmSpellDim.currentAlpha = current - step
	end

	DMSyncAllSpellDimOverlays()
end

dmSpellDim.OnCombatEnd = function()
	if not dmSpellDim.pendingAfterCombat then return end
	dmSpellDim.pendingAfterCombat = false
	if DarkMode:GetDarkenSpellsMode() == 0 then
		DMSyncAllSpellDimOverlays()
		if not dmSpellDim.pendingAfterCombat and dmSpellDim.eventsRegistered and dmSpellDim.eventsFrame then
			dmSpellDim.eventsFrame:UnregisterAllEvents()
			dmSpellDim.eventsRegistered = false
		end
	else
		DMScanSpellDimButtons()
		DMSyncAllSpellDimOverlays()
	end
end

local function DMEnsureSpellDimEvents()
	if dmSpellDim.eventsFrame == nil then
		dmSpellDim.eventsFrame = CreateFrame("Frame")
		dmSpellDim.eventsFrame:SetScript("OnEvent", function(_, event, arg1)
			if event == "PLAYER_REGEN_ENABLED" then
				dmSpellDim.OnCombatEnd()
				return
			end

			if DarkMode:GetDarkenSpellsMode() == 0 then return end
			if event == "PLAYER_ENTERING_WORLD" then
				DarkMode:UpdateSpellDarkening(true)
			elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
				DarkMode:UpdateSpellDarkening(false)
			elseif event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
				dmSpellDim.ScanBags()
			elseif event == "PLAYER_TARGET_CHANGED" then
				dmSpellDim.ScanUnitAuraFrame(TargetFrame)
				dmSpellDim.ScanUnitAuraFrame(TargetFrameToT)
				dmSpellDim.ScanClassicPrefix("TargetFrameBuff", 32)
				dmSpellDim.ScanClassicPrefix("TargetFrameDebuff", 16)
				dmSpellDim.ScanClassicPrefix("TargetFrameToTDebuff", 4)
			elseif event == "PLAYER_FOCUS_CHANGED" then
				dmSpellDim.ScanUnitAuraFrame(FocusFrame)
				dmSpellDim.ScanUnitAuraFrame(FocusFrameToT)
				dmSpellDim.ScanClassicPrefix("FocusFrameBuff", 32)
				dmSpellDim.ScanClassicPrefix("FocusFrameDebuff", 16)
				dmSpellDim.ScanClassicPrefix("FocusFrameToTDebuff", 4)
			elseif event == "GROUP_ROSTER_UPDATE" then
				dmSpellDim.ScanPartyFrames()
				dmSpellDim.ScanCompactFrames()
			elseif event == "NAME_PLATE_UNIT_ADDED" then
				if arg1 and C_NamePlate and C_NamePlate.GetNamePlateForUnit then dmSpellDim.ScanNameplateAuras(C_NamePlate.GetNamePlateForUnit(arg1)) end
			elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR" or event == "PET_BAR_UPDATE" or event == "UPDATE_SHAPESHIFT_FORMS" then
				dmSpellDim.QueueActionSync()
			else
				DMSyncAllSpellDimOverlays()
			end
		end)
	end

	if not dmSpellDim.eventsRegistered then
		dmSpellDim.eventsRegistered = true
		for _, ev in ipairs({"ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "PET_BAR_UPDATE", "UPDATE_SHAPESHIFT_FORMS", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE", "NAME_PLATE_UNIT_ADDED", "PLAYER_REGEN_ENABLED"}) do
			pcall(dmSpellDim.eventsFrame.RegisterEvent, dmSpellDim.eventsFrame, ev)
		end
	end
end

function DarkMode:UpdateSpellDarkening(immediate)
	local mode = DarkMode:GetDarkenSpellsMode()
	if mode == 0 then
		dmSpellDim.targetAlpha = 0
		dmSpellDim.currentAlpha = 0
		if dmSpellDim.ticker then
			dmSpellDim.ticker:Cancel()
			dmSpellDim.ticker = nil
		end

		if dmSpellDim.eventsFrame then
			dmSpellDim.eventsFrame:SetScript("OnUpdate", nil)
			if dmSpellDim.eventsRegistered then
				dmSpellDim.eventsFrame:UnregisterAllEvents()
				dmSpellDim.eventsRegistered = false
			end
		end

		dmSpellDim.pendingAfterCombat = false
		DMSyncAllSpellDimOverlays()
		if dmSpellDim.pendingAfterCombat and dmSpellDim.eventsFrame then
			pcall(dmSpellDim.eventsFrame.RegisterEvent, dmSpellDim.eventsFrame, "PLAYER_REGEN_ENABLED")
			dmSpellDim.eventsRegistered = true
		end

		return
	end

	DMEnsureSpellDimEvents()
	if mode == 2 then
		if dmSpellDim.ticker == nil and C_Timer and C_Timer.NewTicker then
			dmSpellDim.ticker = C_Timer.NewTicker(2, function() DarkMode:UpdateSpellDarkening(false) end)
		end
	elseif dmSpellDim.ticker then
		dmSpellDim.ticker:Cancel()
		dmSpellDim.ticker = nil
	end

	local target = DarkMode:GetTargetSpellDarkenAlpha()
	dmSpellDim.targetAlpha = target
	if target > 0 or dmSpellDim.currentAlpha > 0 then DMScanSpellDimButtons() end
	if immediate then
		dmSpellDim.currentAlpha = target
		if dmSpellDim.eventsFrame then dmSpellDim.eventsFrame:SetScript("OnUpdate", nil) end
		DMSyncAllSpellDimOverlays()
	elseif math.abs(dmSpellDim.currentAlpha - target) > 0.001 then
		if dmSpellDim.eventsFrame then dmSpellDim.eventsFrame:SetScript("OnUpdate", DMOnSpellDimUpdate) end
	else
		dmSpellDim.currentAlpha = target
		if dmSpellDim.eventsFrame then dmSpellDim.eventsFrame:SetScript("OnUpdate", nil) end
		DMSyncAllSpellDimOverlays()
	end
end

local dmCollapseBorders = setmetatable({}, {__mode = "k"})
local dmQueueStatusBorders = setmetatable({}, {__mode = "k"})
local dmGameMenuBorders = {
	["buttons"] = setmetatable({}, {__mode = "k"}),
	["slices"] = {
		{"left", 0 / 128, 28 / 128, 0, 1},
		{"middle", 52 / 128, 76 / 128, 0, 1},
		{"right", 100 / 128, 128 / 128, 0, 1},
	},
}
local dmBagContainers = {
	["containers"] = setmetatable({}, {__mode = "k"}),
	["hookedButtons"] = setmetatable({}, {__mode = "k"}),
	["emptySlotIcons"] = setmetatable({}, {__mode = "k"}),
	["emptyBagIcons"] = setmetatable({}, {__mode = "k"}),
}
local dmDamageMeter = {
	["windows"] = setmetatable({}, {__mode = "k"}),
	["scrollBoxes"] = setmetatable({}, {__mode = "k"}),
	["dropdowns"] = setmetatable({}, {__mode = "k"}),
	["overlays"] = setmetatable({}, {__mode = "k"}),
	["minimizeButtons"] = setmetatable({}, {__mode = "k"}),
	["threatFrames"] = setmetatable({}, {__mode = "k"}),
	["threatChildCount"] = setmetatable({}, {__mode = "k"}),
	["hooked"] = setmetatable({}, {__mode = "k"}),
	["menuHooked"] = false,
	["threatEventsHooked"] = false,
	["scrollBoxOwner"] = {},
	["menuOwner"] = {},
	["editModeOwner"] = {},
}

function DarkMode:UpdateCollapseButton(button, storeOnButton)
	if not button or DarkMode:IsForbidden(button) or not button.GetNormalTexture then return end
	local normal = button:GetNormalTexture()
	if not normal then return end

	DarkMode:UpdateButtonSurfaceColors({normal, button:GetPushedTexture()}, DarkMode:GetTypeColor("btns"))

	local r, g, b, a = DarkMode:GetTypeColor("ui")
	local enabled = r ~= nil and g ~= nil and b ~= nil
	local border = storeOnButton and button.DMBorder or dmCollapseBorders[button]
	if enabled and not border then
		border = button:CreateTexture(nil, "OVERLAY", nil, 7)
		border:SetTexture("Interface\\AddOns\\DarkMode\\ObjectiveTrackerButtonBorder.blp")
		border:SetPoint("TOPLEFT", normal, "TOPLEFT", -1, 1.75)
		border:SetPoint("BOTTOMRIGHT", normal, "BOTTOMRIGHT", 1.75, -1)
		if storeOnButton then
			button.DMBorder = border
		else
			dmCollapseBorders[button] = border
		end
	end

	if border then
		border:SetShown(enabled)
		if enabled then border:SetVertexColor(r, g, b, a) end
	end
end

function DarkMode:UpdateObjectiveTrackerButton()
	local header = ObjectiveTrackerFrame and ObjectiveTrackerFrame.Header
	DarkMode:UpdateCollapseButton(header and header.MinimizeButton, true)
end

function DarkMode:UpdateQueueStatusButton(btn)
	btn = btn or getglobal("QueueStatusButton")
	if not btn or DarkMode:IsForbidden(btn) then return end
	local r, g, b = DarkMode:GetTypeColor("ui")
	local enabled = r ~= nil and g ~= nil and b ~= nil
	local entry = dmQueueStatusBorders[btn]
	if enabled and not entry then
		local holder = CreateFrame("Frame", nil, btn)
		holder:SetAllPoints(btn)
		local borderOuter = holder:CreateTexture(nil, "OVERLAY", nil, 6)
		borderOuter:SetTexture("Interface\\AddOns\\DarkMode\\media\\eyeborder")
		borderOuter:SetPoint("CENTER", holder, "CENTER", 0, 0)
		local border = holder:CreateTexture(nil, "OVERLAY", nil, 7)
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\eyeborder")
		border:SetPoint("CENTER", holder, "CENTER", 0, 0)
		entry = {["holder"] = holder, ["border"] = border, ["borderOuter"] = borderOuter}
		dmQueueStatusBorders[btn] = entry
		if btn.HookScript then btn:HookScript("OnShow", function(sel) DarkMode:UpdateQueueStatusButton(sel) end) end
	end

	if entry then
		local w, h = btn:GetSize()
		if DarkMode:IsSecret(w) or type(w) ~= "number" or w <= 0 then w = 45 end
		if DarkMode:IsSecret(h) or type(h) ~= "number" or h <= 0 then h = 45 end
		local yOff = h * 0.01
		entry.borderOuter:ClearAllPoints()
		entry.borderOuter:SetPoint("CENTER", entry.holder, "CENTER", 0, yOff)
		entry.borderOuter:SetSize(w, h)
		entry.border:ClearAllPoints()
		entry.border:SetPoint("CENTER", entry.holder, "CENTER", 0, yOff)
		entry.border:SetSize(w * 0.89, h * 0.89)
		if btn.GetFrameLevel and entry.holder.SetFrameLevel then
			local level = btn:GetFrameLevel()
			if not DarkMode:IsSecret(level) and level then entry.holder:SetFrameLevel(level + 2) end
		end

		entry.holder:SetShown(enabled)
		if enabled then
			for _, tex in ipairs({entry.borderOuter, entry.border}) do
				local cr, cg, cb, ca = DarkMode:GetTypeColor("ui", tex)
				DarkMode:SetVertexColor(tex, cr, cg, cb, ca, "ui")
			end
		end
	end
end

function DarkMode:UpdateGameMenuButtons(menu)
	if not menu or DarkMode:IsForbidden(menu) then return end
	local r, g, b, a = DarkMode:GetTypeColor("frames")
	local enabled = r ~= nil and g ~= nil and b ~= nil
	local buttonR, buttonG, buttonB, buttonA = DarkMode:GetTypeColor("btns")
	local slices = dmGameMenuBorders.slices
	DarkMode:ForeachChildren(menu, function(button)
		if DarkMode:IsForbidden(button) or not DMIsObjectType(button, "Button") then return end
		local textures = {button.Left, button.Middle, button.Center, button.Right, button:GetNormalTexture(), button:GetPushedTexture(), button:GetDisabledTexture()}
		DarkMode:UpdateButtonSurfaceColors(textures, buttonR, buttonG, buttonB, buttonA)

		local entry = dmGameMenuBorders.buttons[button]
		if enabled and not entry and button.CreateTexture then
			entry = {}
			for i = 1, #slices do
				local slice = slices[i]
				local tex = button:CreateTexture(nil, "OVERLAY", nil, 7)
				tex:SetTexture("Interface\\AddOns\\DarkMode\\GameMenuButtonBorder.blp")
				tex:SetTexCoord(slice[2], slice[3], slice[4], slice[5])
				if tex.SetTexelSnappingBias then tex:SetTexelSnappingBias(0) end
				entry[slice[1]] = tex
			end

			entry.left:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
			entry.left:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 2)
			entry.right:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
			entry.right:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
			entry.middle:SetPoint("TOPLEFT", entry.left, "TOPRIGHT", 0, 0)
			entry.middle:SetPoint("BOTTOMRIGHT", entry.right, "BOTTOMLEFT", 0, 0)
			dmGameMenuBorders.buttons[button] = entry
		end

		if entry then
			local w, h = button:GetSize()
			if DarkMode:IsSecret(w) or type(w) ~= "number" or w <= 0 then w = 200 end
			if DarkMode:IsSecret(h) or type(h) ~= "number" or h <= 0 then h = 36 end
			local innerW = math.max(w - 4, 8)
			local innerH = math.max(h - 4, 8)
			local capW = math.min(innerH * (28 / 64), innerW * 0.45)
			entry.left:SetWidth(capW)
			entry.right:SetWidth(capW)
			for i = 1, #slices do
				local tex = entry[slices[i][1]]
				tex:SetShown(enabled)
				if enabled then tex:SetVertexColor(r, g, b, a) end
			end
		end
	end)
end

function DarkMode:UpdateWindowButtons()
	local r, g, b, a = DarkMode:GetTypeColor("btns")
	local function updateButton(button, includeArtwork)
		if not button or not button.GetNormalTexture or DarkMode:IsForbidden(button) then return end
		local textures = {button.Left, button.Middle, button.Center, button.Right, button:GetNormalTexture(), button:GetPushedTexture(), button:GetDisabledTexture()}
		DarkMode:UpdateButtonSurfaceColors(textures, r, g, b, a)
		if includeArtwork then
			for _, region in ipairs({button:GetRegions()}) do
				if region:IsObjectType("Texture") and region:GetDrawLayer() == "ARTWORK" then DarkMode:UpdateButtonSurfaceColors({region}, r, g, b, a) end
			end
		end
	end

	for _, button in pairs({QuestFrameAcceptButton, QuestFrameDeclineButton, QuestFrameCompleteButton, QuestFrameGoodbyeButton, QuestFrameCompleteQuestButton, QuestFrameGreetingGoodbyeButton}) do
		updateButton(button)
	end

	for _, name in ipairs({"QuestFrame", "CharacterFrame", "PlayerSpellsFrame", "SpellBookFrame", "ClassTalentFrame", "PlayerTalentFrame", "ProfessionsBookFrame", "ProfessionsFrame", "TradeSkillFrame", "WorldMapFrame", "LFGParentFrame", "PVEFrame", "CollectionsJournal", "WardrobeFrame", "CommunitiesFrame"}) do
		local frame = _G[name]
		if frame then updateButton(frame.CloseButton or _G[name .. "CloseButton"]) end
	end

	local mapBorder = WorldMapFrame and WorldMapFrame.BorderFrame
	if mapBorder then updateButton(mapBorder.CloseButton) end
	local mapResize = mapBorder and mapBorder.MaximizeMinimizeFrame
	local spellBookResize = PlayerSpellsFrame and PlayerSpellsFrame.MaximizeMinimizeButton
	local guildResize = CommunitiesFrame and CommunitiesFrame.MaximizeMinimizeFrame
	for _, controls in pairs({mapResize, spellBookResize, guildResize}) do
		updateButton(controls.MaximizeButton)
		updateButton(controls.MinimizeButton)
	end
	if mapResize then updateButton(mapResize.MapUtilsFullscreenButton, true) end
	for i = 1, 4 do
		local popup = _G["StaticPopup" .. i]
		if popup then
			updateButton(popup.CloseButton or _G["StaticPopup" .. i .. "CloseButton"])
			updateButton(popup.ExtraButton or popup.extraButton or _G["StaticPopup" .. i .. "ExtraButton"])
			local container = popup.ButtonContainer
			for j = 1, 4 do
				updateButton((container and container["Button" .. j]) or popup["button" .. j] or _G["StaticPopup" .. i .. "Button" .. j])
			end
		end
	end

	local destroyFrame = DarkMode.dmLeatrixDestroyFrame
	if destroyFrame then
		updateButton(destroyFrame.yes)
		updateButton(destroyFrame.no)
	end

	for window in pairs(dmDamageMeter.windows) do
		if not DarkMode:IsForbidden(window) then
			local container = window.MinimizeContainer
			local sourceWindow = container and container.SourceWindow
			if sourceWindow and not DarkMode:IsForbidden(sourceWindow) then updateButton(sourceWindow.CloseButton) end
		end
	end

	local fdjFrame = getglobal("ForeverDungeonJournalFrame")
	if fdjFrame and not DarkMode:IsForbidden(fdjFrame) then
		for _, key in ipairs({"closeButton", "backButton", "bossesTab", "questsTab", "mapTab", "dungeonRouteButton", "routeBackButton", "routeMapButton", "questMapButton", "questChainButton", "questStartLinkButton", "questLeadsToButton"}) do
			updateButton(fdjFrame[key])
		end

		if fdjFrame.bugReportWindow then updateButton(fdjFrame.bugReportWindow.close) end
	end

	local fdjLootFilter = getglobal("ForeverDungeonJournalLootFilter")
	if fdjLootFilter and not DarkMode:IsForbidden(fdjLootFilter) then
		for _, key in ipairs({"armor", "weapon", "resist", "toggle", "show", "ok", "clear"}) do
			updateButton(fdjLootFilter[key])
		end

		if fdjLootFilter.GetChildren then
			for _, child in ipairs({fdjLootFilter:GetChildren()}) do
				if child and not DarkMode:IsForbidden(child) and child.GetNormalTexture and child.GetObjectType and child:GetObjectType() == "Button" then
					local norm = child:GetNormalTexture()
					local tex = norm and norm.GetTexture and norm:GetTexture()
					if type(tex) == "string" and tex:find("MinimizeButton", 1, true) then updateButton(child) end
				end
			end
		end
	end

	local fdjRunTracker = getglobal("ForeverDungeonJournalRunTracker")
	if fdjRunTracker and not DarkMode:IsForbidden(fdjRunTracker) then updateButton(fdjRunTracker.close) end

	local fdjRunLog = getglobal("ForeverDungeonJournalRunLog")
	if fdjRunLog and not DarkMode:IsForbidden(fdjRunLog) then
		local runLogClose = fdjRunLog.CloseButton or fdjRunLog.closeButton or (fdjRunLog.TitleContainer and fdjRunLog.TitleContainer.CloseButton) or (fdjRunLog.BorderBox and fdjRunLog.BorderBox.CloseButton)
		updateButton(runLogClose)
		updateButton(fdjRunLog.bestButton)
		updateButton(fdjRunLog.statsButton)
	end

	local socialUI = getglobal("SocialUIFrame")
	if socialUI and not DarkMode:IsForbidden(socialUI) then
		updateButton(socialUI.CloseButton)
		local raidInfo = socialUI.RaidInfoFrame
		if raidInfo and not DarkMode:IsForbidden(raidInfo) then
			updateButton(raidInfo.CloseButton)
			updateButton(raidInfo.ExtendButton)
		end
	end

	local addFriend = getglobal("AddFriendFrame")
	if addFriend and not DarkMode:IsForbidden(addFriend) then
		updateButton(addFriend.CloseButton)
		if addFriend.InfoFrame then updateButton(addFriend.InfoFrame.OkayButton) end
		local editContainer = addFriend.EntryFrame and addFriend.EntryFrame.EditBoxContainer
		if editContainer then
			updateButton(editContainer.AcceptButton)
			updateButton(editContainer.CancelButton)
		end
	end

	local bnetInvite = getglobal("BattleNetInviteFrame")
	if bnetInvite and not DarkMode:IsForbidden(bnetInvite) then
		updateButton(bnetInvite.SendButton)
		updateButton(bnetInvite.CancelButton)
	end
end

function DarkMode:UpdateColors()
	DarkMode:InvalidateColorCache()
	for _, colorType in ipairs(DarkMode:GetColorTypes()) do
		DMRefreshColors(DMTextures[colorType["name"]], colorType["name"])
	end

	DarkMode:RefreshUnitHealthBars()

	for text in pairs(DMFS) do
		if not DarkMode:IsForbidden(text) then DarkMode:UpdateText(text) end
	end
	DarkMode:UpdateObjectiveTrackerButton()
	DarkMode:UpdateQueueStatusButton()
	DarkMode:UpdateActionBarPageSwitcher()
	DarkMode:UpdateBuffCollapseButton()
	DarkMode:SetupUIWidgetContainers()
	DarkMode:SetupTimerTracker()
	DarkMode:UpdateDamageMeter()
	DarkMode:SetupImproveAnySkillBars()
	DarkMode:UpdateForeverDungeonJournal()
	DarkMode:UpdateTrufiGCDBorders()
	DarkMode:UpdateBagContainers()
	DarkMode:ColorTradeFrame()
	DarkMode:UpdateWindowButtons()
	if GameMenuFrame and GameMenuFrame:IsShown() then DarkMode:UpdateGameMenuButtons(GameMenuFrame) end
	DarkMode:UpdateBBFCastbarBorders()
	DarkMode:UpdateMirrorTimerBorders()
	DarkMode:UpdateStatusTrackingBarDividers()
	DarkMode:UpdatePetHappinessBorders()
	DarkMode:FixTargetLevelCircleLayers()
	DarkMode:ColorNameplates()
	DarkMode:UpdateAuraButtonTooltip()
	if DarkMode.UpdateTargetAuraBorders then DarkMode:UpdateTargetAuraBorders() end
	if DarkMode.UpdateTargetAuraPreview then DarkMode:UpdateTargetAuraPreview() end
end

function DarkMode:UpdateAuraButtonTooltip()
	local inbound = AuraContainerInbound
	if inbound == nil or type(inbound.SetTooltipNineSlice) ~= "function" or CreateColor == nil then return end
	local r, g, b = DarkMode:GetTypeColor("tt")
	if r == nil or g == nil or b == nil then
		if DarkMode.dmAuraTooltipStyled and type(inbound.ResetTooltipStyle) == "function" then
			DarkMode.dmAuraTooltipStyled = nil
			pcall(inbound.ResetTooltipStyle)
		end

		return
	end

	DarkMode.dmAuraTooltipStyled = true
	pcall(
		inbound.SetTooltipNineSlice,
		{
			layoutName = "TooltipDefaultLayout",
			borderColor = CreateColor(r, g, b, 1),
			centerColor = TOOLTIP_DEFAULT_BACKGROUND_COLOR or CreateColor(0.09, 0.09, 0.19, 1)
		}
	)
end

function DarkMode:ColorBBFCastbarBorder(frame)
	if frame == nil or type(frame.borders) ~= "table" or type(frame.SetBorderColor) ~= "function" then return end
	if not frame.dmBBFBorderHooked then
		frame.dmBBFBorderHooked = true
		hooksecurefunc(frame, "SetBorderColor", function(sel)
			if sel.dmBBFBorderSetting then return end
			DarkMode:ColorBBFCastbarBorder(sel)
		end)
	end

	local r, g, b = DarkMode:GetTypeColor("ui", frame)
	if r == nil or g == nil or b == nil then return end
	frame.dmBBFBorderSetting = true
	frame:SetBorderColor(r, g, b, 1)
	frame.dmBBFBorderSetting = false
end

function DarkMode:GetNameBackgroundNames()
	return {"TargetFrameNameBackground", "FocusFrameNameBackground", "TargetFrame.TargetFrameContent.TargetFrameContentMain.ReputationColor", "FocusFrame.TargetFrameContent.TargetFrameContentMain.ReputationColor"}
end

function DarkMode:HideNameBackground(bg)
	if bg.dmNameBgSetting or not bg.dmNameBgHidden or not DarkMode:IsEnabled("HIDENAMEBACKGROUND", false) then return end
	bg.dmNameBgSetting = true
	bg:SetAlpha(0)
	bg.dmNameBgSetting = false
end

function DarkMode:UpdateNameBackgrounds()
	local hide = DarkMode:IsEnabled("HIDENAMEBACKGROUND", false)
	for _, name in ipairs(DarkMode:GetNameBackgroundNames()) do
		local bg = DarkMode:GetFrameByName(name)
		if bg and bg.SetAlpha and not DarkMode:IsForbidden(bg) then
			if hide and not bg.dmNameBgHooked then
				bg.dmNameBgHooked = true
				hooksecurefunc(bg, "SetAlpha", function(sel, alpha)
					if sel.dmNameBgSetting then return end
					if not DarkMode:IsSecret(alpha) and alpha and alpha > 0 then sel.dmNameBgOriginalAlpha = alpha end
					DarkMode:HideNameBackground(sel)
				end)

				for _, func in ipairs({"SetVertexColor", "Show", "SetShown", "SetAtlas", "SetTexture"}) do
					if bg[func] then hooksecurefunc(bg, func, function(sel) DarkMode:HideNameBackground(sel) end) end
				end
			end

			if hide then
				if bg.dmNameBgOriginalAlpha == nil then
					local alpha = bg:GetAlpha()
					if not DarkMode:IsSecret(alpha) and alpha and alpha > 0 then bg.dmNameBgOriginalAlpha = alpha end
				end
				bg.dmNameBgHidden = true
				DarkMode:HideNameBackground(bg)
			elseif bg.dmNameBgHidden then
				bg.dmNameBgHidden = nil
				bg:SetAlpha(bg.dmNameBgOriginalAlpha or 1)
				bg.dmNameBgOriginalAlpha = nil
				DarkMode:UpdateColor(bg, "ufrep", nil, true)
			end
		end
	end
end

function DarkMode:UpdateTotemPoolBorders()
	if TotemFrame == nil or TotemFrame.GetChildren == nil then return end
	for _, child in ipairs({TotemFrame:GetChildren()}) do
		if child and child.Border and child.Border.SetVertexColor then DarkMode:UpdateColor(child.Border, "ui") end
	end
end

function DarkMode:UpdateBBFCastbarBorders()
	if BBF == nil or type(BBF.SetupBorderOnFrame) ~= "function" then return end
	if not DarkMode.dmBBFSetupHooked then
		DarkMode.dmBBFSetupHooked = true
		hooksecurefunc(BBF, "SetupBorderOnFrame", function(frame) DarkMode:ColorBBFCastbarBorder(frame) end)
	end

	for _, name in ipairs({"PlayerCastingBarFrame", "CastingBarFrame", "TargetFrameSpellBar", "FocusFrameSpellBar", "Boss1TargetFrameSpellBar", "Boss2TargetFrameSpellBar", "Boss3TargetFrameSpellBar", "Boss4TargetFrameSpellBar", "Boss5TargetFrameSpellBar"}) do
		DarkMode:ColorBBFCastbarBorder(_G[name])
	end

	DarkMode:UpdateBBFCustomCastbars()
end

function DarkMode:UpdateBBFCustomCastbars()
	if BBF == nil then return end
	if not DarkMode.dmBBFCustomHooked then
		DarkMode.dmBBFCustomHooked = true
		for _, func in ipairs({"CreateCastbars", "UpdateCastbars", "UpdatePetCastbar", "ClassicCastbar", "ClassicMirrorTimers", "ChangeCastbarSizes", "UpdateBronzeTint", "DarkModeCastbars"}) do
			if type(BBF[func]) == "function" then hooksecurefunc(BBF, func, function() DarkMode:UpdateBBFCustomCastbars() end) end
		end
	end

	for _, name in ipairs({"Party1SpellBar", "Party2SpellBar", "Party3SpellBar", "Party4SpellBar", "Party5SpellBar", "PetSpellBar"}) do
		local bar = _G[name]
		if bar then
			DarkMode:ColorBBFCastbarBorder(bar)
			for _, key in ipairs({"Border", "TextBorder", "BorderShield", "Background"}) do
				if bar[key] then DarkMode:UpdateColor(bar[key], "ui") end
			end
		end
	end

	for _, name in ipairs({"PlayerCastingBarFrame", "PetCastingBarFrame", "TargetFrameSpellBar", "FocusFrameSpellBar", "Boss1TargetFrameSpellBar", "Boss2TargetFrameSpellBar", "Boss3TargetFrameSpellBar", "Boss4TargetFrameSpellBar", "Boss5TargetFrameSpellBar"}) do
		local bar = _G[name]
		if bar then
			for _, key in ipairs({"Border", "TextBorder", "BorderShield"}) do
				if bar[key] then DarkMode:LockColorType(bar[key], "ui") end
			end
		end
	end

	DarkMode:UpdateMirrorTimerBorders()
end

local dmMirrorTimerHooked = setmetatable({}, {__mode = "k"})
local dmPetHappiness = setmetatable({}, {__mode = "k"})

local function ColorMirrorTimerFrame(timerFrame)
	if not timerFrame or DarkMode:IsForbidden(timerFrame) then return end
	DarkMode:ColorBBFCastbarBorder(timerFrame)
	for _, key in ipairs({"Border", "TextBorder"}) do
		if timerFrame[key] then DarkMode:LockColorType(timerFrame[key], "ui") end
	end

	if not timerFrame.GetRegions then return end
	for _, region in ipairs({timerFrame:GetRegions()}) do
		if region and not DarkMode:IsForbidden(region) and region.GetAtlas then
			local ok, atlas = pcall(region.GetAtlas, region)
			if ok and not DarkMode:IsSecret(atlas) and atlas == "ui-castingbar-background" then DarkMode:LockColorType(region, "ui") end
		end
	end
end

function DarkMode:UpdateMirrorTimerBorders()
	local container = MirrorTimerContainer
	if container == nil or DarkMode:IsForbidden(container) then return end
	if not dmMirrorTimerHooked[container] and type(container.SetupTimer) == "function" then
		dmMirrorTimerHooked[container] = true
		hooksecurefunc(container, "SetupTimer", function() DarkMode:UpdateMirrorTimerBorders() end)
	end

	if type(container.mirrorTimers) ~= "table" then return end
	for _, timerFrame in ipairs(container.mirrorTimers) do
		ColorMirrorTimerFrame(timerFrame)
	end
end

function DarkMode:UpdatePetHappinessBorder(frame, colorType)
	if not frame or DarkMode:IsForbidden(frame) then return end
	local tex = frame.Texture
	if tex == nil and frame.GetName then
		local name = frame:GetName()
		if name then tex = _G[name .. "Texture"] end
	end

	if not tex or DarkMode:IsForbidden(tex) then return end
	local typ = colorType or "uf"
	local r, g, b = DarkMode:GetTypeColor(typ)
	local enabled = r ~= nil and g ~= nil and b ~= nil
	local border = dmPetHappiness[frame]
	if enabled and not border and frame.CreateTexture then
		border = frame:CreateTexture(nil, "OVERLAY", nil, 7)
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\pethappiness_border")
		dmPetHappiness[frame] = border
	end

	if border and not DarkMode:IsForbidden(border) then
		if enabled then
			border:ClearAllPoints()
			border:SetAllPoints(tex)
			border:Show()
			local cr, cg, cb, ca = DarkMode:GetTypeColor(typ, border)
			DarkMode:SetVertexColor(border, cr, cg, cb, ca, typ)
		else
			border:Hide()
			DarkMode:SetTextureDesaturation(border, "grayscale", false)
		end
	end
end

function DarkMode:UpdatePetHappinessBorders()
	if PetFrameHappiness then DarkMode:UpdatePetHappinessBorder(PetFrameHappiness, "uf") end
	if PetStableFrame and PetStableFrame.diet then DarkMode:UpdatePetHappinessBorder(PetStableFrame.diet, "frames") end
end

function DarkMode:FindTextures(frame, typ, findName, show)
	if frame == nil then return end
	if findName == nil and type(frame) == "table" and not DarkMode:IsForbidden(frame) and frame.TopSection and frame.BottomEdge and frame.BottomLeft and frame.BottomRight then return end
	local ignoreId1 = nil
	local ignoreId2 = nil
	local ignoreId3 = nil
	local name = DarkMode:GetName(frame)
	if frame and frame ~= StoreFrame and name then
		if string.find(name, "SkillLineTab") then
			ignoreId1 = 2
			ignoreId2 = 3
			ignoreId3 = 4
		elseif string.find(name, "XX") then
			ignoreId1 = 2
		end
	end

	if frame and frame ~= StoreFrame and name and DarkMode:GetIgnoreFrames(name) then return end
	local ignoreKey = name and DarkMode:GetIgnoreTextureKey(name)
	local ignoreRegion = ignoreKey and frame[ignoreKey]
	if frame.SetVertexColor then
		if findName == nil then
			DarkMode:UpdateColor(frame, typ)
		else
			if findName == DarkMode:GetName(frame) then return frame end
		end

		if show then DarkMode:INFO("#1", "[" .. DarkMode:GetName(frame, true) .. "]") end
	end

	if frame.GetRegions then
		local ret = DarkMode:ForeachRegions(frame, function(region, x)
			local regionName = DarkMode:GetName(region)
			if (ignoreId1 == nil or ignoreId1 ~= x) and (ignoreId2 == nil or ignoreId2 ~= x) and (ignoreId3 == nil or ignoreId3 ~= x) and ((regionName or not DarkMode:GetIgnoreFrames(regionName)) or (not regionName and region.SetVertexColor)) then
				if bShow and region.GetTexture then DarkMode:MSG(">>", regionName, region:GetTextureFilePath(), region:GetTexture(), "Size:", region:GetSize()) end
				if region ~= ignoreRegion and not DarkMode:GetIgnoreTextureName(regionName) then
					if findName == nil then
						DarkMode:UpdateColor(region, typ)
					else
						if findName == regionName then return region end
					end

					if show then DarkMode:INFO("#2", "[" .. DarkMode:GetName(region, true) .. "]") end
				end
			end
		end, "FindTextures")

		if ret then return ret end
	end

	if frame.GetChildren then
		local ret = DarkMode:ForeachChildren(frame, function(child, i)
			local childName = DarkMode:GetName(child)
			if (ignoreId1 == nil or ignoreId1 ~= i) and (ignoreId2 == nil or ignoreId2 ~= i) and (ignoreId3 == nil or ignoreId3 ~= i) and ((C_Widget.IsWidget(child) and not DarkMode:GetIgnoreFrames(childName)) or (not C_Widget.IsWidget(child) and child.SetVertexColor)) then
				if bShow and child.GetTexture then DarkMode:MSG(">>>", name, childName, child:GetTextureFilePath(), child:GetTexture(), "Size:", child:GetSize()) end
				if not childName or (childName and not DarkMode:GetIgnoreTextureName(childName)) then
					if findName == nil then
						DarkMode:UpdateColor(child, typ)
					else
						if findName == DarkMode:GetName(child) then return child end
					end

					if show then DarkMode:INFO("#3", "[" .. DarkMode:GetName(child, true) .. "]") end
				end
			end
		end, "FindTextures")

		if ret then return ret end
	end
end

function DarkMode:FindTexturesByName(name, typ)
	DarkMode:Debug(10, "FindTexturesByName", name)
	local frame = DarkMode:GetFrameByName(name)
	if frame then DarkMode:FindTextures(frame, typ) end
end

function DarkMode:FindRepeatingTextures(baseName, baseFrame, typ, isLootFrame)
	if baseFrame == nil then baseFrame = DarkMode:GetFrameByName(baseName) end
	if baseFrame == nil then return end
	local paths = DarkMode:GetDMRepeatingPaths()
	for i = 1, #paths do
		local entry = paths[i]
		if not (isLootFrame and entry["skipOnLoot"]) then
			local frame = nil
			local path = entry["path"]
			if path then
				frame = baseFrame
				for p = 1, #path do
					if type(frame) ~= "table" then
						frame = nil
						break
					end

					frame = frame[path[p]]
				end

				if type(frame) ~= "table" then frame = nil end
			elseif entry["suffix"] == "" then
				frame = baseFrame
			else
				frame = DarkMode:GetFrameByName(baseName .. entry["suffix"])
			end

			if frame then DarkMode:FindTextures(frame, typ) end
		end
	end
end

local questDelay = 0.2
function DarkMode:InitGreetingPanel()
	local frame = DarkMode:GetFrameByName("GossipFrame.GreetingPanel.ScrollBox.ScrollTarget")
	local frameTab = {"GossipFrame", "GossipFrame.GreetingPanel", "GossipFrame.GreetingPanel.ScrollBox", "GossipFrame.GreetingPanel.ScrollBar.Background",}
	function DarkMode:UpdateGossipFrame()
		if frame == GossipFrame then
			DarkMode:FindTextsByName("GossipFrame")
		else
			DarkMode:FindTextsByName("GossipFrame.GreetingPanel.ScrollBox.ScrollTarget")
		end

		for index, name in pairs(frameTab) do
			DarkMode:FindRepeatingTextures(name, nil, "frames")
		end
	end

	if frame == nil then frame = DarkMode:GetFrameByName("GossipFrame") end
	if frame then
		if GossipFrame.GreetingPanel then hooksecurefunc(GossipFrame.GreetingPanel.ScrollBox, "FullUpdate", function() DarkMode:UpdateGossipFrame() end) end
		frame:HookScript("OnShow", function(sel, ...)
			DarkMode:After(questDelay, function()
				DarkMode:Debug(5, "InitGreetingPanel 1")
				DarkMode:UpdateGossipFrame()
			end, "InitGreetingPanel1")
		end)

		if GossipFrame.OnEvent then
			hooksecurefunc(GossipFrame, "OnEvent", function()
				DarkMode:After(questDelay, function()
					DarkMode:Debug(5, "InitGreetingPanel 2")
					DarkMode:UpdateGossipFrame()
				end, "InitGreetingPanel2")
			end)
		end
	end
end

function DarkMode:SearchForTexts(from)
	if from == nil then
		DarkMode:INFO("[SearchForTexts] Missing From")
		return
	end

	local c = 0
	for index, name in pairs(DarkMode:GetFrameTextTable()) do
		if DarkMode:GetFrameByName(name) then
			c = c + 1
			if c >= 20 then
				DarkMode:After(0.21, function() DarkMode:SearchForTexts("RETRY" .. from) end, "Retry Texts")
				return
			end

			DarkMode:FindTextsByName(name)
			DarkMode:GetFrameTextTable()[name] = nil
		end
	end
end

function DarkMode:InitQuestLogFrame()
	local frame = DarkMode:GetFrameByName("QuestLogFrame")
	function DarkMode:UpdateQuestLogFrame()
		DarkMode:SearchForTexts("UpdateQuestLogFrame")
	end

	if frame then
		frame:HookScript("OnShow", function(sel)
			DarkMode:After(questDelay, function()
				DarkMode:Debug(5, "InitQuestLogFrame 1")
				DarkMode:UpdateQuestLogFrame()
			end, "InitQuestLogFrame1")
		end)

		if frame.OnEvent then
			hooksecurefunc(frame, "OnEvent", function()
				DarkMode:After(questDelay, function()
					DarkMode:Debug(5, "InitQuestLogFrame 2")
					DarkMode:UpdateQuestLogFrame()
				end, "InitQuestLogFrame2")
			end)
		end
	end

	local QuestLogFrame = getglobal("QuestLogFrame")
	if WorldMapFrame or QuestLogFrame then
		local findNames = false
		local questMapScanning = false
		function DarkMode:UpdateQuestMapFrame()
			questMapScanning = false
			if not findNames then return end
			local tab = DarkMode:GetMapFrameTextTable()
			if next(tab) == nil then return end
			for index, name in pairs(tab) do
				if _G[name] then
					DarkMode:FindTextsByName(name)
					tab[name] = nil
				end
			end

			if next(tab) == nil then return end
			questMapScanning = true
			DarkMode:After(0.1, function() DarkMode:UpdateQuestMapFrame() end, "UpdateQuestMapFrame 1")
		end

		local function StartQuestMapScan()
			findNames = true
			if questMapScanning then return end
			if next(DarkMode:GetMapFrameTextTable()) == nil then return end
			questMapScanning = true
			DarkMode:After(0.1, function() DarkMode:UpdateQuestMapFrame() end, "UpdateQuestMapFrame 1")
		end

		if QuestFrame then
			QuestFrame:HookScript("OnShow", function(sel) StartQuestMapScan() end)
			QuestFrame:HookScript("OnHide", function(sel) findNames = false end)
		end

		if QuestLogFrame then
			QuestLogFrame:HookScript("OnShow", function(sel) StartQuestMapScan() end)
			QuestLogFrame:HookScript("OnHide", function(sel) findNames = false end)
		end

		if WorldMapFrame then
			WorldMapFrame:HookScript("OnShow", function(sel) StartQuestMapScan() end)
			WorldMapFrame:HookScript("OnHide", function(sel) findNames = false end)
		end
	end
end

local DMFramesSpecial = {}
for _, slotName in ipairs({"CharacterMainHandSlot", "CharacterRangedSlot"}) do
	local slot = getglobal(slotName)
	if slot then
		DarkMode:ForeachRegions(slot, function(region, x)
			if x == 14 then
				tinsert(DMFramesSpecial, region) -- CATA
			end
		end, slotName)
	end
end

function DarkMode:GetFrameTableSpecial()
	return DMFramesSpecial
end

function DarkMode:SearchFrames()
	local started = debugprofilestop()
	local c = 0
	for index, frame in pairs(DarkMode:GetFrameTableSpecial()) do
		if frame ~= nil then
			c = c + 1
			if c >= 30 then
				DarkMode:After(0.21, function() DarkMode:SearchFrames() end, "Reached Limit Special")
				return
			end

			DarkMode:UpdateColor(frame, "frames")
			frame = nil
		end
	end

	for index, name in pairs(DarkMode:GetFrameTable()) do
		local baseFrame = DarkMode:GetFrameByName(name)
		if baseFrame then
			c = c + 1
			if c >= 30 or (c > 1 and debugprofilestop() - started > 6) then
				DarkMode:After(0.05, function() DarkMode:SearchFrames() end, "Reached Limit")
				return
			end

			DarkMode:FindRepeatingTextures(name, baseFrame, "frames", name == "LootFrame")
			DarkMode:GetFrameTable()[name] = nil
		end
	end
end

local foundLTPBorder = 0
function DarkMode:InitLeatrixDruidBar()
	if foundLTPBorder >= 3 then return end
	local children = {PlayerFrame:GetChildren()}
	for _, child in pairs(children) do
		if child.DefaultBorder then
			DarkMode:UpdateColor(child.DefaultBorder, "uf")
			foundLTPBorder = foundLTPBorder + 1
		end

		if child.DefaultBorderRight then
			DarkMode:UpdateColor(child.DefaultBorderRight, "uf")
			foundLTPBorder = foundLTPBorder + 1
		end

		if child.DefaultBorderLeft then
			DarkMode:UpdateColor(child.DefaultBorderLeft, "uf")
			foundLTPBorder = foundLTPBorder + 1
		end
	end
end

local foundOutfitterFrame = false
local setupOutfitterFrame = false
function DarkMode:InitOutfitterFrame()
	if foundOutfitterFrame then return end
	if OutfitterFrame then
		hooksecurefunc(OutfitterFrame, "Show", function()
			if setupOutfitterFrame then return end
			setupOutfitterFrame = true
			local children = {OutfitterFrame:GetRegions()}
			for i, child in pairs(children) do
				if i ~= 1 then DarkMode:UpdateColor(child, "addons") end
			end
		end)

		foundOutfitterFrame = true
	end
end

local foundAuctionator = false
local foundExpansion = false
local lastAddonsSearch = 0
local searchAddonsDelay = 0.1
local RANKERBUTTONS = {"RankerToggleButton", "RankerWhatIfButton"}
function DarkMode:ColorPersonalResourceBorders(frame)
	if not frame then return end
	local childCount = frame:GetNumChildren()
	if frame.dmPersonalResourceChildCount == childCount then return end
	frame.dmPersonalResourceChildCount = childCount

	for _, child in ipairs({frame:GetChildren()}) do
		if child.PersonalResourceBorder then
			DarkMode:UpdateColor(child.PersonalResourceBorder, frame == PersonalResourceDisplayFrame and "ui" or "addons")
		end
		DarkMode:ForeachRegions(child, function(region)
			if region.GetAtlas and region:GetAtlas() == "ui-hud-nameplates-deselected-overlay" and region:GetDrawLayer() == "ARTWORK" then
				DarkMode:UpdateColor(region, "addons")
			end
		end, "PersonalResource")
	end
end

function DarkMode:ColorPersonalResourceComboPoints()
	local frame = PersonalResourceComboFrame
	if not frame then return end
	local count = frame:GetNumChildren()
	if frame.dmPersonalResourceComboCount == count then return end
	frame.dmPersonalResourceComboCount = count
	local native = frame:GetParent() == PersonalResourceDisplayFrame
	for _, point in ipairs({frame:GetChildren()}) do
		DarkMode:ForeachRegions(point, function(region, index)
			if native and (index == 1 or index == 2 or index == 3 or index == 4 or index == 5 or index == 7 or index == 9) then
				DarkMode:UpdateColor(region, "ui")
			elseif not native and region.GetDrawLayer and region:GetDrawLayer() == "BORDER" then
				DarkMode:UpdateColor(region, "ui")
			end
		end, "PersonalResource")
	end
end

function DarkMode:SetupPersonalResourceBorders()
	if not DarkMode:IsAddOnLoaded("PersonalResource") then return end
	DarkMode:ColorPersonalResourceBorders(PersonalResourceFrame)
	DarkMode:ColorPersonalResourceBorders(PersonalResourcePetFrame)

	local _, class = UnitClass("player")
	if class ~= "DRUID" then return end
	DarkMode:ColorPersonalResourceBorders(PersonalResourceDisplayFrame)
	if not DarkMode.dmPersonalResourceTicker then
		DarkMode.dmPersonalResourceTicker = C_Timer.NewTicker(0.5, function()
			DarkMode:ColorPersonalResourceBorders(PersonalResourceFrame or PersonalResourceDisplayFrame)
			DarkMode:ColorPersonalResourceComboPoints()
		end)
	end
end

function DarkMode:SearchAddons(from)
	if from == nil then
		DarkMode:INFO("[SearchAddons] NO FROM")
		return
	end

	if lastAddonsSearch > GetTime() then
		DarkMode:After(searchAddonsDelay + 0.02, function() DarkMode:SearchAddons("TOFAST" .. from) end, "Retry Addons")
		return
	end

	lastAddonsSearch = GetTime() + searchAddonsDelay
	local started = debugprofilestop()
	local c = 0
	local AuctionatorAHTabsContainer = getglobal("AuctionatorAHTabsContainer")
	local AuctionatorShoppingFrame = getglobal("AuctionatorShoppingFrame")
	local AuctionatorBuyFrame = getglobal("AuctionatorBuyFrame")
	local AuctionatorSellingFrame = getglobal("AuctionatorSellingFrame")
	local AuctionatorCancellingFrame = getglobal("AuctionatorCancellingFrame")
	if AuctionatorAHTabsContainer ~= nil and AuctionatorAHTabsContainer.Tabs ~= nil and foundAuctionator == false then
		foundAuctionator = true
		for x, v in pairs(AuctionatorAHTabsContainer.Tabs) do
			DarkMode:FindTextures(v, "addons")
		end
	end

	if AuctionatorShoppingFrame then
		if AuctionatorShoppingFrame.ListsContainer and AuctionatorShoppingFrame.ListsContainer.ScrollBar and AuctionatorShoppingFrame.ListsContainer.ScrollBar.Background then DarkMode:FindTextures(AuctionatorShoppingFrame.ListsContainer.ScrollBar.Background, "addons") end
		if AuctionatorShoppingFrame.ResultsListing and AuctionatorShoppingFrame.ResultsListing.ScrollArea and AuctionatorShoppingFrame.ResultsListing.ScrollArea.ScrollBar and AuctionatorShoppingFrame.ResultsListing.ScrollArea.ScrollBar.Background then DarkMode:FindTextures(AuctionatorShoppingFrame.ResultsListing.ScrollArea.ScrollBar.Background, "addons") end
	end

	if AuctionatorBuyFrame and AuctionatorBuyFrame.CurrentPrices and AuctionatorBuyFrame.CurrentPrices.SearchResultsListing and AuctionatorBuyFrame.CurrentPrices.SearchResultsListing.ScrollArea and AuctionatorBuyFrame.CurrentPrices.SearchResultsListing.ScrollArea.ScrollBar and AuctionatorBuyFrame.CurrentPrices.SearchResultsListing.ScrollArea.ScrollBar.Background then DarkMode:FindTextures(AuctionatorBuyFrame.CurrentPrices.SearchResultsListing.ScrollArea.ScrollBar.Background, "addons") end
	if AuctionatorSellingFrame then
		if AuctionatorSellingFrame.BagListing and AuctionatorSellingFrame.BagListing.View and AuctionatorSellingFrame.BagListing.View.ScrollBar and AuctionatorSellingFrame.BagListing.View.ScrollBar.Background then DarkMode:FindTextures(AuctionatorSellingFrame.BagListing.View.ScrollBar.Background, "addons") end
		if AuctionatorSellingFrame.BuyFrame and AuctionatorSellingFrame.BuyFrame.CurrentPrices and AuctionatorSellingFrame.BuyFrame.CurrentPrices.SearchResultsListing and AuctionatorSellingFrame.BuyFrame.CurrentPrices.SearchResultsListing.ScrollArea and AuctionatorSellingFrame.BuyFrame.CurrentPrices.SearchResultsListing.ScrollArea.ScrollBar and AuctionatorSellingFrame.BuyFrame.CurrentPrices.SearchResultsListing.ScrollArea.ScrollBar.Background then DarkMode:FindTextures(AuctionatorSellingFrame.BuyFrame.CurrentPrices.SearchResultsListing.ScrollArea.ScrollBar.Background, "addons") end
	end

	if AuctionatorCancellingFrame and AuctionatorCancellingFrame.ResultsListing and AuctionatorCancellingFrame.ResultsListing.ScrollArea and AuctionatorCancellingFrame.ResultsListing.ScrollArea.ScrollBar and AuctionatorCancellingFrame.ResultsListing.ScrollArea.ScrollBar.Background then DarkMode:FindTextures(AuctionatorCancellingFrame.ResultsListing.ScrollArea.ScrollBar.Background, "addons") end
	DarkMode:InitLeatrixDruidBar()
	DarkMode:InitOutfitterFrame()
	DarkMode:SetupPersonalResourceBorders()
	for index, name in pairs(DarkMode:GetFrameAddonsTable()) do
		local baseFrame = DarkMode:GetFrameByName(name)
		if baseFrame then
			c = c + 1
			if c >= 30 or (c > 1 and debugprofilestop() - started > 6) then
				DarkMode:After(searchAddonsDelay + 0.02, function() DarkMode:SearchAddons("RETRY1") end, "Reached Limit Addon")
				return
			end

			if baseFrame.Background and baseFrame.Icon and baseFrame.Mask then
				for _, key in ipairs({"Background", "SelectedTexture", "HighlightTexture", "TabGlow"}) do
					if baseFrame[key] then DarkMode:UpdateColor(baseFrame[key], "addons") end
				end
			else
				DarkMode:FindRepeatingTextures(name, baseFrame, "addons")
			end

			DarkMode:GetFrameAddonsTable()[name] = nil
		end
	end

	for index, name in pairs(RANKERBUTTONS) do
		DarkMode:FindRepeatingTextures(name, nil, "btns")
	end

	if not foundExpansion and ExpansionLandingPage and ExpansionLandingPage.Overlay then
		DarkMode:ForeachChildren(ExpansionLandingPage.Overlay, function(child)
			foundExpansion = true
			DarkMode:FindTextures(child.NineSlice, "ui")
		end, "SearchAddons")
	end

	for index, name in pairs(DarkMode:GetUiAddonsTable()) do
		if DarkMode:GetFrameByName(name) then
			c = c + 1
			if c >= 30 or (c > 1 and debugprofilestop() - started > 6) then
				DarkMode:After(searchAddonsDelay + 0.02, function() DarkMode:SearchAddons("RETRY2") end, "Reached Limit UiAddon")
				return
			end

			DarkMode:FindTexturesByName(name, "ui")
			DarkMode:GetUiAddonsTable()[name] = nil
		end
	end
end

function DarkMode:AddMinimapHeaderIcon(btn)
	if btn == nil or btn.dmIconOverlay or btn.StateTexture == nil or btn.StateTexture.GetAtlas == nil then return end
	local state = btn.StateTexture
	local atlas = state:GetAtlas()
	if atlas == nil then return end
	local icon = btn:CreateTexture(nil, "ARTWORK", nil, 1)
	icon:SetAtlas(atlas)
	icon:SetAllPoints(state)
	local inset = state:GetWidth() * 0.22
	local mask = btn:CreateMaskTexture()
	mask:SetTexture("Interface\\BUTTONS\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetPoint("TOPLEFT", state, "TOPLEFT", inset, -inset)
	mask:SetPoint("BOTTOMRIGHT", state, "BOTTOMRIGHT", -inset, inset)
	icon:AddMaskTexture(mask)
	btn.dmIconOverlay = icon
	hooksecurefunc(state, "SetAtlas", function(_, newAtlas) icon:SetAtlas(newAtlas) end)
end

function DarkMode:SearchUi(from)
	if not debugDisabled then DarkMode:DEB("SearchUi", from) end
	local raidOnly = from == "raid"
	if MainActionBar and MainActionBar.UpdateDividers then
		if not MainActionBar.dmDividersHooked then
			MainActionBar.dmDividersHooked = true
			hooksecurefunc(MainActionBar, "UpdateDividers", DMUpdateMainActionBarDividers)
		end
		DMUpdateMainActionBarDividers(MainActionBar)
	end
	if BagsBar and BagsBar.UpdateDividers then
		if not BagsBar.dmDividersHooked then
			BagsBar.dmDividersHooked = true
			hooksecurefunc(BagsBar, "UpdateDividers", function(bar) DMUpdateMainActionBarDividers(bar, "bags") end)
		end
		DMUpdateMainActionBarDividers(BagsBar, "bags")
	end
	DarkMode:UpdateStatusTrackingBarDividers()
	if MinimapCluster and MinimapCluster.DielFrame then DarkMode:ForeachRegions(MinimapCluster.DielFrame, function(region) if region.IsObjectType and region:IsObjectType("Texture") and region:GetDrawLayer() == "OVERLAY" then DarkMode:UpdateColor(region, "ui") end end, "DielFrame") end
	if TotemFrame then
		for i = 1, 4 do
			local totem = _G["TotemFrameTotem" .. i]
			if totem then DarkMode:ForeachChildren(totem, function(child, c) if child and DarkMode:GetName(child) == nil then DarkMode:ForeachRegions(child, function(region, r) if region and r == 1 then DarkMode:UpdateColor(region, "ui") end end) end end) end
		end

		DarkMode:UpdateTotemPoolBorders()
		if TotemFrame.Update and not TotemFrame.dmTotemUpdateHooked then
			TotemFrame.dmTotemUpdateHooked = true
			hooksecurefunc(TotemFrame, "Update", function() DarkMode:UpdateTotemPoolBorders() end)
		end
	end

	if DruidComboPointBarFrame then DarkMode:ForeachChildren(DruidComboPointBarFrame, function(child, c) if child then DarkMode:ForeachRegions(child, function(region, r) if region and (r == 1 or r == 2 or r == 3 or r == 4 or r == 5 or r == 7 or r == 9) then DarkMode:UpdateColor(region, "uf") end end) end end) end
	if PersonalResourceDisplayFrame then
		if PersonalResourceDisplayFrame.ClassFrameContainer then DarkMode:ForeachChildren(PersonalResourceDisplayFrame.ClassFrameContainer, function(child, c) if child then DarkMode:ForeachChildren(child, function(cchild, cc) if cchild then DarkMode:ForeachRegions(cchild, function(region, r) if region and (r == 1 or r == 2 or r == 3 or r == 4 or r == 5 or r == 7 or r == 9) then DarkMode:UpdateColor(region, "ui") end end) end end) end end) end
		if PersonalResourceDisplayFrame.HealthBarsContainer and PersonalResourceDisplayFrame.HealthBarsContainer.healthBar then DarkMode:ForeachRegions(PersonalResourceDisplayFrame.HealthBarsContainer.healthBar, function(region, r) if r == 1 then DarkMode:UpdateColor(region, "ui") end end) end
		if PersonalResourceDisplayFrame.PowerBar then DarkMode:ForeachRegions(PersonalResourceDisplayFrame.PowerBar, function(region, r) if r == 1 then DarkMode:UpdateColor(region, "ui") end end) end
		if PersonalResourceDisplayFrame.AlternatePowerBar then DarkMode:ForeachRegions(PersonalResourceDisplayFrame.AlternatePowerBar, function(region, r) if r == 1 then DarkMode:UpdateColor(region, "ui") end end) end
	end

	local function DMSearchUiGroup(index, tab)
		if raidOnly and index == "UnitFrames" then
			for x, v in pairs(tab) do
				DarkMode:FindTexturesByName(v, "uf")
			end
		else
			if index == "ActionButtons" then
				DarkMode:After(0, function()
					for i, name in pairs(tab) do
						for x = 1, 12 do
							local btn = getglobal(name .. x)
							if btn then
								local nt = btn["DragonflightUINormalTexture2Replacement"]
								DarkMode:ForeachRegions(btn, function(child, n) if DarkMode:GetName(child) == "DragonflightUINormalTexture2Replacement" then DarkMode:UpdateColor(child, "actionbuttons") end end)
								if nt then DarkMode:UpdateColor(nt, "actionbuttons") end
							end
						end
					end
				end, "ActionButtons DragonflightUI")

				for i, name in pairs(tab) do
					local max = 12
					if name == "BT4Button" or name == "DominosActionButton" then max = 200 end
					for x = 1, max do
						local btn = _G[name .. x]
						local btnTextureNormalTexture = _G[name .. x .. "NormalTexture"]
						if btnTextureNormalTexture == nil and btn and btn.GetNormalTexture and DarkMode:IsClassicUIForever() then btnTextureNormalTexture = btn:GetNormalTexture() end
						local btnTextureFloatingBG = _G[name .. x .. "FloatingBG"]
						if btn and btnTextureFloatingBG then btn:HookScript("OnLeave", function() btnTextureNormalTexture:SetAlpha(0.5) end) end
						if name == "BT4StanceButton" and btn and _G[name .. x .. "BorderFix"] == nil and (DarkMode:IsEnabled("MASKACTIONBUTTONS", true) or name == "PetActionButton" or name == "StanceButton") and DarkMode:DMGV("COLORMODEAB", 1) ~= "Off" then
							local sw, sh = btn:GetSize()
							sw = DarkMode:MathR(sw)
							sh = DarkMode:MathR(sh)
							local scale = 1.1
							DarkMode:AddActionButtonBorder(btn, btn, name .. x, sw * scale, sh * scale, 0, 0, "actionbuttons", nil, true)
						elseif btnTextureNormalTexture then
							DarkMode:UpdateColor(btnTextureNormalTexture, "actionbuttons")
						end

						if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
						if btn and btn["SlotArt"] then DarkMode:UpdateColor(btn["SlotArt"], "actionbuttons") end
						if btn and btn["SlotBackground"] then DarkMode:UpdateColor(btn["SlotBackground"], "actionbuttons") end
						if btn and btn["RightDivider"] then
							DarkMode:UpdateColor(btn["RightDivider"]["TopEdge"], "actionbuttons")
							DarkMode:UpdateColor(btn["RightDivider"]["Center"], "actionbuttons")
							DarkMode:UpdateColor(btn["RightDivider"]["BottomEdge"], "actionbuttons")
						end
						if MSQ then
							if btn then
								if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
								if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
								if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
							end
						else
							if btnTextureFloatingBG then DarkMode:UpdateColor(btnTextureFloatingBG, "actionbuttons") end
						end

						if not MSQ then
							if DarkMode:IsEnabled("THINBORDERS", false) then
								if name == "PetActionButton" then
									local border = _G[name .. x .. "NormalTexture2"]
									if border then
										hooksecurefunc(border, "SetAlpha", function(sel, ...)
											if sel.dm_setalpha then return end
											sel.dm_setalpha = true
											sel:SetAlpha(0)
											sel.dm_setalpha = false
										end)

										border:SetAlpha(0)
									end
								elseif name == "StanceButton" then
									local border = _G[name .. x .. "NormalTexture2"]
									if border then
										hooksecurefunc(border, "SetAlpha", function(sel, ...)
											if sel.dm_setalpha then return end
											sel.dm_setalpha = true
											sel:SetAlpha(0)
											sel.dm_setalpha = false
										end)

										border:SetAlpha(0)
									end
								end

								if btnTextureNormalTexture then
									if not btnTextureNormalTexture.dm_thin_setvc_hook then
										btnTextureNormalTexture.dm_thin_setvc_hook = true
										hooksecurefunc(btnTextureNormalTexture, "SetVertexColor", function(sel, ...)
											if sel.dm_setvertexcolor or sel.dm_setalpha then return end
											sel.dm_setalpha = true
											sel:SetAlpha(0)
											sel.dm_setalpha = false
										end)
									end

									btnTextureNormalTexture:SetAlpha(0)
								end

								if btnTextureFloatingBG then
									if not btnTextureFloatingBG.dm_thin_setvc_hook then
										btnTextureFloatingBG.dm_thin_setvc_hook = true
										hooksecurefunc(btnTextureFloatingBG, "SetVertexColor", function(sel, ...)
											if sel.dm_setvertexcolor or sel.dm_setalpha then return end
											sel.dm_setalpha = true
											sel:SetAlpha(0.5)
											sel.dm_setalpha = false
										end)
									end

									btnTextureFloatingBG:SetAlpha(0.5)
									if not btnTextureFloatingBG.dm_thin_setscale_hook then
										btnTextureFloatingBG.dm_thin_setscale_hook = true
										hooksecurefunc(btnTextureFloatingBG, "SetScale", function(sel)
											if sel.dm_setscale then return end
											sel.dm_setscale = true
											sel:SetScale(0.9)
											sel.dm_setscale = false
										end)
									end

									btnTextureFloatingBG:SetScale(0.9)
									btnTextureFloatingBG:ClearAllPoints()
									btnTextureFloatingBG:SetPoint("CENTER", btn, "CENTER", 0, 0)
								end

								if btn and btn.dmborder == nil then
									local sw, sh = btn:GetSize()
									sw = DarkMode:MathR(sw)
									sh = DarkMode:MathR(sh)
									local scale = 1
									if name == "PetActionButton" then scale = 1.2 end
									if DarkMode:IsEnabled("SHADOWACTIONBARS", false) then
										DarkMode:AddActionButtonBorder(btn, btn, name .. x, sw * scale, sh * scale, 0, 0, "actionbuttons", "Interface\\AddOns\\DarkMode\\media\\defaultEER3", true)
									else
										DarkMode:AddActionButtonBorder(btn, btn, name .. x, sw * scale, sh * scale, 0, 0, "actionbuttons", "Interface\\AddOns\\DarkMode\\media\\defaultEER", true)
									end
								end
							elseif (DarkMode:GetWoWBuild() ~= "RETAIL" or DarkMode:IsClassicUIForever()) and (DarkMode:IsEnabled("MASKACTIONBUTTONS", true) or name == "PetActionButton" or name == "StanceButton") and DarkMode:DMGV("COLORMODEAB", 1) ~= "Off" then
								local icon = _G[name .. x .. "Icon"]
								if icon then
									local br = 0.012
									icon:SetTexCoord(br, 1 - br, br, 1 - br)
								end

								if btn and _G[name .. x .. ".DMBorder"] == nil then
									local sw, sh = btn:GetSize()
									sw = DarkMode:MathR(sw)
									sh = DarkMode:MathR(sh)
									local scale = 1.1
									if DarkMode:IsEnabled("SHADOWACTIONBARS", false) then
										DarkMode:AddActionButtonBorder(btn, btn, name, sw * scale, sh * scale, 0, 0, "actionbuttons", "Interface\\AddOns\\DarkMode\\media\\defaultEER3", true)
									else
										DarkMode:AddActionButtonBorder(btn, btn, name, sw * scale, sh * scale, 0, 0, "actionbuttons", "Interface\\AddOns\\DarkMode\\media\\defaultEER", true)
									end
								end
							end
						end
					end
				end
			elseif index == "Minimap" or index == "Artworks" or index == "Chat" or index == "Castbar" or index == "ObjectiveTracker" then
				for ind, name in pairs(tab) do
					if index == "Artworks" and name == "BT4BarBlizzardArt.nineSliceParent" then
						local frame = DarkMode:GetFrameByName(name)
						if frame then
							DarkMode:ForeachChildren(frame, function(child, x)
								if x == 1 then
									DarkMode:FindTextures(child, "ui") -- Bartender Border in BlizzardArt
								end
							end, "Artworks")
						end
					end

					if index == "Artworks" and _G[name] and _G[name].dividers and strfind(name, "^BT4StatusTrackingBarContainer") then
						for _, divider in ipairs(_G[name].dividers) do
							DarkMode:FindTextures(divider, "ui")
						end
					end

					if name ~= "MainMenuBarBackpackButtonNormalTexture" or DarkMode:GetWoWBuild() ~= "RETAIL" then DarkMode:FindTexturesByName(name, "ui") end
				end
			elseif index == "Gryphons" then
				if DarkMode:IsEnabled("GRYPHONS", true) then
					for i, name in pairs(tab) do
						DarkMode:FindTexturesByName(name, "ui")
					end
				end
			elseif index == "Tooltips" then
				for i, name in pairs(tab) do
					DarkMode:FindTexturesByName(name, "tt")
				end
			elseif type(tab) == "string" then
				DarkMode:FindTexturesByName(tab, "ui")
			elseif index == "UnitFrames" then
				for i, name in pairs(tab) do
					DarkMode:FindTexturesByName(name, "uf")
				end
			else
				DarkMode:MSG("[SearchUi] Missing Ui index:", index, tab)
			end
		end
	end

	local queue = {}
	for index, tab in pairs(DarkMode:GetUiTable()) do
		if raidOnly or type(tab) ~= "table" then
			queue[#queue + 1] = {index, tab}
		else
			for _, name in pairs(tab) do
				queue[#queue + 1] = {index, {name}}
			end
		end
	end

	local pos = 1
	local function DMSearchUiStep()
		local started = debugprofilestop()
		while queue[pos] do
			local entry = queue[pos]
			pos = pos + 1
			DMSearchUiGroup(entry[1], entry[2])
			if queue[pos] and not raidOnly and debugprofilestop() - started > 6 then
				DarkMode:After(0.02, DMSearchUiStep, "SearchUiGroups")
				return
			end
		end
	end

	DMSearchUiStep()

	local mode = DarkMode:DMGV("COLORMODEMI", 1)
	if mode ~= 7 and mode ~= 9 then
		local microButtons = DarkMode:GetMicroMenuButtons()
		tinsert(microButtons, "SocialsMicroButton")
		for i, name in pairs(microButtons) do
			if name then
				local mbtn = _G[name]
				if mbtn and _G[name .. ".DMBorder"] == nil then
					if mbtn.Background and MMBTNSETUP[mbtn.Background] == nil then
						MMBTNSETUP[mbtn.Background] = true
						local border = mbtn:CreateTexture(name .. ".DMBorder", "OVERLAY")
						border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mbtn_border")
						border:SetSize(32, 64)
						border:SetPoint("CENTER", mbtn.Background, "CENTER", 0, 10)
						DarkMode:UpdateColor(border, "micromenu")
					else
						if DarkMode:GetWoWBuild() == "CLASSIC" or DarkMode:GetWoWBuild() == "TBC" or DarkMode:GetWoWBuild() == "MISTS" then
							local border = mbtn:CreateTexture(name .. ".DMBorder", "OVERLAY")
							border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mbtn_border")
							border:SetPoint("TOPLEFT", mbtn, "TOPLEFT", 0, 19)
							border:SetPoint("BOTTOMRIGHT", mbtn, "BOTTOMRIGHT", 0, 0)
							DarkMode:UpdateColor(border, "micromenu")
						else
							local border = mbtn:CreateTexture(name .. ".DMBorder", "OVERLAY")
							border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mbtn_border")
							border:SetAllPoints(mbtn)
							DarkMode:UpdateColor(border, "micromenu")
						end
					end
				end
			end
		end
	end

	local MinimapZoomIn = getglobal("MinimapZoomIn") or (DarkMode:IsClassicUIForever() and Minimap and Minimap.ZoomIn)
	local MinimapZoomOut = getglobal("MinimapZoomOut") or (DarkMode:IsClassicUIForever() and Minimap and Minimap.ZoomOut)
	if MinimapZoomIn and MinimapZoomOut and _G["MinimapZoomIn" .. ".DMBorder"] == nil and not DarkMode:IsAddOnLoaded("DragonflightUI") then
		local border = MinimapZoomIn:CreateTexture("MinimapZoomIn" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\zoom_border")
		border:SetAllPoints(MinimapZoomIn)
		border:SetDrawLayer("OVERLAY", 3)
		DarkMode:UpdateColor(border, "ui")
		local border2 = MinimapZoomOut:CreateTexture("MinimapZoomOut" .. ".DMBorder", "OVERLAY")
		border2:SetTexture("Interface\\AddOns\\DarkMode\\media\\zoom_border")
		border2:SetAllPoints(MinimapZoomOut)
		border2:SetDrawLayer("OVERLAY", 3)
		DarkMode:UpdateColor(border2, "ui")
	end

	DarkMode:AddMinimapHeaderIcon(MinimapCluster and MinimapCluster.Tracking and MinimapCluster.Tracking.Button)
	DarkMode:AddMinimapHeaderIcon(getglobal("GameTimeFrame"))

	local MiniMapTrackingFrame = getglobal("MiniMapTrackingFrame")
	if MiniMapTrackingFrame and _G["MiniMapTrackingFrame" .. ".DMBorder"] == nil then
		-- Classic Era
		local border = MiniMapTrackingFrame:CreateTexture("MiniMapTrackingFrame" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mmicon_border")
		border:SetPoint("TOPLEFT")
		border:SetDrawLayer("OVERLAY", 3)
		DarkMode:UpdateColor(border, "ui")
	end

	local MiniMapTrackingButton = getglobal("MiniMapTrackingButton")
	if MiniMapTrackingButton and _G["MiniMapTrackingButton" .. ".DMBorder"] == nil and not DarkMode:IsAddOnLoaded("DragonflightUI") then
		-- Wrath
		local border = MiniMapTrackingButton:CreateTexture("MiniMapTrackingButton" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mmicon_border")
		border:SetPoint("TOPLEFT", 0, 1)
		border:SetDrawLayer("OVERLAY", 3)
		if border.SetScale then border:SetScale(0.86) end
		DarkMode:UpdateColor(border, "ui")
	end

	local MiniMapWorldMapButton = getglobal("MiniMapWorldMapButton")
	if MiniMapWorldMapButton and _G["MiniMapWorldMapButton" .. ".DMBorder"] == nil and DarkMode:GetWoWBuild() == "WRATH" then
		local border = MiniMapWorldMapButton:CreateTexture("MiniMapWorldMapButton" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mmicon_border")
		border:SetPoint("TOPLEFT", 0, 1)
		border:SetDrawLayer("OVERLAY", 3)
		if border.SetScale then border:SetScale(0.8) end
		DarkMode:UpdateColor(border, "ui")
	end

	local MiniMapMailFrame = getglobal("MiniMapMailFrame")
	if MiniMapMailFrame and _G["MiniMapMailFrame" .. ".DMBorder"] == nil and not DarkMode:IsAddOnLoaded("DragonflightUI") then
		local border = MiniMapMailFrame:CreateTexture("MiniMapMailFrame" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mmicon_border")
		border:SetPoint("TOPLEFT", 0, 1)
		border:SetDrawLayer("OVERLAY", 3)
		if border.SetScale then border:SetScale(0.8) end
		DarkMode:UpdateColor(border, "ui")
	end

	if GameTimeFrame and DarkMode:GetWoWBuild() ~= "RETAIL" and _G["GameTimeFrame" .. ".DMBorder"] == nil then
		local border = GameTimeFrame:CreateTexture("GameTimeFrame" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\gt_border")
		if DarkMode:GetWoWBuild() == "TBC" then
			border:SetPoint("TOPLEFT", 0, 0)
			if border.SetScale then border:SetScale(1) end
		elseif DarkMode:GetWoWBuild() ~= "CLASSIC" then
			border:SetPoint("TOPLEFT", -1, 1)
			if border.SetScale then border:SetScale(0.82) end
		else
			border:SetPoint("TOPLEFT")
		end

		border:SetDrawLayer("OVERLAY", 3)
		DarkMode:UpdateColor(border, "ui")
	end

	DarkMode:After(2.1, function()
		DarkMode:Debug(5, "SearchUi")
		local MiniMapLFGFrame = getglobal("MiniMapLFGFrame")
		if MiniMapLFGFrame then DarkMode:FindTextures(MiniMapLFGFrame, "ui") end
		local Lib_GPI_Minimap_LFGBulletinBoard = getglobal("Lib_GPI_Minimap_LFGBulletinBoard")
		if Lib_GPI_Minimap_LFGBulletinBoard then DarkMode:ForeachRegions(Lib_GPI_Minimap_LFGBulletinBoard, function(region, x) if x == 2 then DarkMode:UpdateColor(region, "ui") end end, "Lib_GPI_Minimap_LFGBulletinBoard") end
		local PeggledMinimapIcon = getglobal("PeggledMinimapIcon")
		if PeggledMinimapIcon and PeggledMinimapIcon.border then DarkMode:UpdateColor(PeggledMinimapIcon.border, "ui") end
		local MBB_MinimapButtonFrame = getglobal("MBB_MinimapButtonFrame")
		if MBB_MinimapButtonFrame then DarkMode:ForeachRegions(MBB_MinimapButtonFrame, function(region) if region.IsObjectType and region:IsObjectType("Texture") and region:GetDrawLayer() == "OVERLAY" then DarkMode:UpdateColor(region, "ui") end end, "MBB_MinimapButtonFrame") end
		local MinimapButtonButtonButton = getglobal("MinimapButtonButtonButton")
		if MinimapButtonButtonButton and MinimapButtonButtonButton.GetChildren then
			for _, child in ipairs({MinimapButtonButtonButton:GetChildren()}) do
				if child.TopEdge then
					for _, part in ipairs(DarkMode:GetDMRepeatingFrames2()) do
						if child[part] then DarkMode:UpdateColor(child[part], "ui") end
					end
				end
			end
		end
	end, "SearchUi")

	local btwQ = _G["BtWQuestsMinimapButton"]
	if btwQ and _G["BtWQuestsMinimapButton" .. ".DMBorder"] == nil then
		local border = btwQ:CreateTexture("BtWQuestsMinimapButton" .. ".DMBorder", "OVERLAY")
		border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mmicon_border")
		border:SetPoint("TOPLEFT", 0, 1)
		border:SetParent(btwQ)
		if border.SetScale then border:SetScale(0.9) end
		border:SetDrawLayer("OVERLAY", 3)
		DarkMode:UpdateColor(border, "ui")
	end
end

function DarkMode:AddMinimapButtonRing(btn)
	if btn == nil or type(btn) ~= "table" or btn.CreateTexture == nil or btn.dmborder ~= nil then return end
	if btn.d4border ~= nil and btn.d4border ~= true then return end
	if not DarkMode:IsEnabled("MASKMINIMAPBUTTONS", true) then return end
	local name = DarkMode:GetName(btn)
	if name == nil or _G[name .. ".DMBorder"] ~= nil then return end
	btn.dmborder = btn:CreateTexture(name .. ".DMBorder", "OVERLAY")
	local border = btn.dmborder
	border:SetTexture("Interface\\AddOns\\DarkMode\\media\\mmicon_border")
	border:SetPoint("TOPLEFT", 0, 1)
	border:SetParent(btn)
	if border.SetScale then border:SetScale(0.84) end
	border:SetDrawLayer("OVERLAY", 3)
	DarkMode:UpdateColor(border, "ui")
end

function DarkMode:RingMinimapButtons()
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.GetButtonList then
		for _, name in ipairs(lib:GetButtonList()) do
			DarkMode:AddMinimapButtonRing(lib.GetMinimapButton and lib:GetMinimapButton(name) or _G["LibDBIcon10_" .. name])
		end
	end

	DarkMode:RingMinimapButtonsIn(Minimap, 1, false)
	for _, holderName in ipairs({"LeaPlusGlobalMinimapCombinedButtonFrame", "MAMinimapButtonMenu", "MinimapButtonButtonButton", "MBB_MinimapButtonFrame", "MinimapButtonFrame", "SquareMinimapButtonBar", "WTMinimapButtonBar"}) do
		local holder = _G[holderName]
		if holder then
			DarkMode:RingMinimapButtonsIn(holder, 3, true)
			DarkMode:HookMinimapButtonCollector(holder)
		end
	end

	DarkMode:AddMinimapButtonRing(_G["LFGMinimapFrame"])
end

function DarkMode:GetMinimapTrackingBorder(btn)
	if btn == nil or btn.GetRegions == nil then return nil end
	for _, region in ipairs({btn:GetRegions()}) do
		if region.IsObjectType and region:IsObjectType("Texture") then
			local fileId = region.GetTextureFileID and region:GetTextureFileID()
			if fileId == 136430 then return region end
			local tex = region:GetTexture()
			if tex == 136430 or (type(tex) == "string" and strfind(strlower(tex), "trackingborder", 1, true)) then return region end
		end
	end

	return nil
end

function DarkMode:IsAddonMinimapButtonName(name)
	if name == nil or name == "MinimapButton" then return false end
	if strfind(name, "LibDBIcon10_", 1, true) == 1 or strfind(name, "MinimapButton_D4Lib_", 1, true) == 1 then return true end
	if name == "GarrisonLandingPageMinimapButton" or name == "ExpansionLandingPageMinimapButton" or name == "QueueStatusMinimapButton" then return false end
	return strsub(name, -13) == "MinimapButton"
end

function DarkMode:RingMinimapButtonsIn(holder, depth, byBorder)
	if holder == nil or holder.GetChildren == nil then return end
	for _, child in ipairs({holder:GetChildren()}) do
		local border = byBorder and DarkMode:GetMinimapTrackingBorder(child)
		if border or DarkMode:IsAddonMinimapButtonName(DarkMode:GetName(child)) then
			DarkMode:AddMinimapButtonRing(child)
		elseif depth > 1 then
			DarkMode:RingMinimapButtonsIn(child, depth - 1, byBorder)
		end
	end
end

function DarkMode:HookMinimapButtonCollector(holder)
	if holder.dmRingHooked or holder.HookScript == nil then return end
	holder.dmRingHooked = true
	holder:HookScript("OnShow", function() DarkMode:RingMinimapButtons() end)
	if holder.GetChildren then
		for _, child in ipairs({holder:GetChildren()}) do
			if child.HookScript then child:HookScript("OnShow", function() DarkMode:RingMinimapButtons() end) end
		end
	end
end

function DarkMode:WatchMinimapButtonRings()
	if DarkMode.dmMinimapRingsWatched then return end
	DarkMode.dmMinimapRingsWatched = true
	local lib = LibStub and LibStub("LibDBIcon-1.0", true)
	if lib and lib.RegisterCallback then lib.RegisterCallback(DarkMode, "LibDBIcon_IconCreated", function(_, btn) DarkMode:AddMinimapButtonRing(btn) end) end
	DarkMode:RingMinimapButtons()
	for _, delay in ipairs({0.5, 2, 5, 10, 20, 40, 90}) do
		DarkMode:After(delay, function() DarkMode:RingMinimapButtons() end, "MinimapButtonRings")
	end
end

local compactframes = {"CompactPartyFrameBorderFrame", "CompactRaidFrameContainerBorderFrame", "CompactRaidGroup1BorderFrame", "CompactRaidGroup2BorderFrame", "CompactRaidGroup3BorderFrame", "CompactRaidGroup4BorderFrame", "CompactRaidGroup5BorderFrame", "CompactRaidGroup6BorderFrame", "CompactRaidGroup7BorderFrame", "CompactRaidGroup8BorderFrame"}
for i = 1, 40 do
	table.insert(compactframes, "CompactRaidFrame" .. i .. "HorizDivider")
	table.insert(compactframes, "CompactRaidFrame" .. i .. "HorizTopBorder")
	table.insert(compactframes, "CompactRaidFrame" .. i .. "HorizBottomBorder")
	table.insert(compactframes, "CompactRaidFrame" .. i .. "VertLeftBorder")
	table.insert(compactframes, "CompactRaidFrame" .. i .. "VertRightBorder")
end

local compactBorderKeys = {"horizDivider", "horizTopBorder", "horizBottomBorder", "vertLeftBorder", "vertRightBorder"}
local compactMembers = {}
for i = 1, 40 do
	table.insert(compactMembers, "CompactRaidFrame" .. i)
end

for g = 1, 8 do
	for m = 1, 5 do
		table.insert(compactMembers, "CompactRaidGroup" .. g .. "Member" .. m)
	end
end

for m = 1, 5 do
	table.insert(compactMembers, "CompactPartyFrameMember" .. m)
end

for _, member in ipairs(compactMembers) do
	for _, key in ipairs(compactBorderKeys) do
		table.insert(compactframes, member .. "." .. key)
	end
end

function DarkMode:CheckCompactFrames()
	local newTab = {}
	for i, v in pairs(compactframes) do
		if DarkMode:GetFrameByName(v) then
			DarkMode:FindTexturesByName(v, "uf")
		else
			table.insert(newTab, v)
		end
	end

	compactframes = newTab
end

local rf = CreateFrame("FRAME")
rf:RegisterEvent("GROUP_ROSTER_UPDATE")
rf:SetScript("OnEvent", function(self, event, name, ...)
	DarkMode:After(0.15, function()
		DarkMode:Debug(5, "GROUP_ROSTER_UPDATE")
		DarkMode:CheckCompactFrames()
	end, "GROUP_ROSTER_UPDATE")
end)

DarkMode:After(2, function()
	DarkMode:Debug(5, "CheckCompactFrames")
	DarkMode:CheckCompactFrames()
end, "CheckCompactFrames")

local tf = CreateFrame("FRAME")
DarkMode:RegisterEvent(tf, "PLAYER_TARGET_CHANGED")
DarkMode:RegisterEvent(tf, "PLAYER_FOCUS_CHANGED")
tf:SetScript("OnEvent", function()
	local tab = DarkMode:GetUiTable()["UnitFrames"]
	for i, name in pairs(tab) do
		DarkMode:FindTexturesByName(name, "uf")
	end

	DarkMode:UpdateNameBackgrounds()
end)

local dmAuraTypeHooked = setmetatable({}, {__mode = "k"})
local dmAuraMasks = setmetatable({}, {__mode = "k"})

local function SyncAuraIconMask(btn, icon, shouldMask)
	if not btn or not icon or DarkMode:IsForbidden(btn) or DarkMode:IsForbidden(icon) then return end
	local entry = dmAuraMasks[icon]
	if shouldMask then
		if not entry and btn.CreateMaskTexture and icon.AddMaskTexture then
			local mask = btn:CreateMaskTexture()
			mask:SetTexture("Interface\\AddOns\\DarkMode\\media\\defaultbuff2_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			mask:SetAllPoints(icon)
			entry = {
				["mask"] = mask,
				["applied"] = false
			}
			dmAuraMasks[icon] = entry
		end

		if entry and not entry.applied and icon.AddMaskTexture then
			entry.mask:ClearAllPoints()
			entry.mask:SetAllPoints(icon)
			icon:AddMaskTexture(entry.mask)
			entry.applied = true
		end
	elseif entry and entry.applied and icon.RemoveMaskTexture then
		icon:RemoveMaskTexture(entry.mask)
		entry.applied = false
	end

	local dimOverlay = dmSpellDim.overlays[btn]
	if dimOverlay then dmSpellDim.SyncOverlayMask(btn, icon, dimOverlay) end
end

local function IsTempEnchantAuraButton(btn)
	if not btn or DarkMode:IsForbidden(btn) then return false end
	if btn.auraType == "TempEnchant" then return true end
	if btn.buttonInfo and btn.buttonInfo.auraType == "TempEnchant" then return true end
	local teBorder = btn.TempEnchantBorder
	if teBorder and not DarkMode:IsForbidden(teBorder) and teBorder.IsShown then
		local shown = teBorder:IsShown()
		if not DarkMode:IsSecret(shown) and shown then return true end
	end

	return false
end

function DarkMode:SyncAuraButtonBorder(btn, keepIconCoords)
	if not btn or DarkMode:IsForbidden(btn) or btn.isAuraAnchor then return end
	if not dmAuraTypeHooked[btn] and type(btn.UpdateAuraType) == "function" then
		dmAuraTypeHooked[btn] = true
		hooksecurefunc(btn, "UpdateAuraType", function(sel)
			DarkMode:SyncAuraButtonBorder(sel, keepIconCoords)
		end)
	end

	local maskAll = DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true)
	local isTempEnchant = IsTempEnchantAuraButton(btn)
	local shouldShow = maskAll and (not isTempEnchant or DarkMode:IsEnabled("MASKTEMPENCHANTS", true))
	local icon = btn.Icon or btn.icon or btn
	if shouldShow then
		local thin = DarkMode:IsEnabled("THINBORDERS", false)
		if not btn.dmAuraBorder then
			DarkMode:ColorAuraButton(btn, keepIconCoords)
		else
			local texture = thin and "border_thin" or "defaultbuff2"
			btn.dmAuraBorder:SetTexture("Interface\\AddOns\\DarkMode\\media\\" .. texture)
			btn.dmAuraBorder:Show()
			if not keepIconCoords and icon.SetTexCoord then
				if thin then
					local inset = 0.075
					icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
				else
					icon:SetTexCoord(0, 1, 0, 1)
				end
			end
			SyncAuraIconMask(btn, icon, not thin)
		end
	elseif btn.dmAuraBorder then
		btn.dmAuraBorder:Hide()
		SyncAuraIconMask(btn, icon, false)
		if not keepIconCoords and icon.SetTexCoord then icon:SetTexCoord(0, 1, 0, 1) end
	end
end

function DarkMode:UpdateBuffFrameBorders()
	if BuffFrame and BuffFrame.auraFrames then
		for _, btn in pairs(BuffFrame.auraFrames) do
			if btn and not DarkMode:IsForbidden(btn) and not (btn.__MSQ_Mask or btn.__MSQ_Normal or btn.__MSQ_NewNormal) then DarkMode:SyncAuraButtonBorder(btn) end
		end
	end

	DarkMode:UpdateBuffCollapseButton()
end

function DarkMode:ColorAuraButton(btn, keepIconCoords)
	if not btn or DarkMode:IsForbidden(btn) or btn.isAuraAnchor or btn.dmAuraBorder or not DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true) then return end
	if IsTempEnchantAuraButton(btn) and not DarkMode:IsEnabled("MASKTEMPENCHANTS", true) then return end
	local icon = btn.Icon or btn.icon or btn
	local thin = DarkMode:IsEnabled("THINBORDERS", false)
	if thin and not keepIconCoords and icon.SetTexCoord then
		local inset = 0.075
		icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
	end

	local border = btn:CreateTexture(nil, "OVERLAY", nil, 7)
	btn.dmAuraBorder = border
	local texture = thin and "border_thin" or "defaultbuff2"
	border:SetTexture("Interface\\AddOns\\DarkMode\\media\\" .. texture)
	border:SetAllPoints(icon)
	SyncAuraIconMask(btn, icon, not thin)
	DarkMode:UpdateColor(border, "buffsanddebuffs")
end

function DarkMode:ColorTargetAuraChildren(parent)
	if DarkMode:IsForbidden(parent) or not parent.GetChildren then return end
	local children = {pcall(parent.GetChildren, parent)}
	if not children[1] then return end
	for index = 2, #children do
		local child = children[index]
		if not DarkMode:IsForbidden(child) then
			if DMIsObjectType(child, "AuraButton") then
				pcall(DarkMode.ColorAuraButton, DarkMode, child, true)
			else
				DarkMode:ColorTargetAuraChildren(child)
			end
		end
	end
end

function DarkMode:HookTargetAuraContainer(frame, unit)
	if not frame or not frame.GetAuraContainer then return end
	local container = frame:GetAuraContainer()
	if not container or DarkMode:IsForbidden(container) then return end
	local pending = false
	local function QueueBorders()
		if pending then return end
		pending = true
		C_Timer.After(0, function()
			pending = false
			DarkMode:ColorTargetAuraChildren(container)
		end)
	end

	local events = CreateFrame("Frame")
	events:RegisterUnitEvent("UNIT_AURA", unit)
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:SetScript("OnEvent", QueueBorders)
	if frame.UpdateAuras then hooksecurefunc(frame, "UpdateAuras", QueueBorders) end
	QueueBorders()
end

function DarkMode:HookTargetBuffPool(frame)
	if not frame or not frame.UpdateAuraFrames or not frame.auraPools then return end
	local function UpdateBuffPool(owner)
		local pool = owner.auraPools:GetPool("TargetBuffFrameTemplate")
		if not pool then return end
		for btn in pool:EnumerateActive() do
			if not DarkMode:IsForbidden(btn) and not (btn.__MSQ_Mask or btn.__MSQ_Normal or btn.__MSQ_NewNormal) then
				DarkMode:ColorAuraButton(btn)
			end
		end
	end

	hooksecurefunc(frame, "UpdateAuraFrames", UpdateBuffPool)
	UpdateBuffPool(frame)
end

function DarkMode:SetupUnitFrameBuffBorders()
	if not CompactUnitFrame_UpdateAuras or DarkMode.dmCompactAuraHooked then return end
	DarkMode.dmCompactAuraHooked = true
	hooksecurefunc("CompactUnitFrame_UpdateAuras", function(frame)
		if DarkMode:IsForbidden(frame) or not frame.buffFrames then return end
		for _, btn in ipairs(frame.buffFrames) do
			if not DarkMode:IsForbidden(btn) and btn:IsShown() then DarkMode:ColorAuraButton(btn) end
		end
	end)
end

function DarkMode:ColorUnitMenu(menu)
	if not menu or DarkMode:IsForbidden(menu) then return end
	for _, region in ipairs({menu:GetRegions()}) do
		if not DarkMode:IsForbidden(region) and region.GetAtlas and region:GetAtlas() == "common-dropdown-bg" then
			local r, g, b = DarkMode:GetTypeColor("frames", region)
			DarkMode:SetVertexColor(region, r, g, b)
		end
	end
end

function DarkMode:SetupUnitMenuBorder()
	if not UnitPopup_OpenMenu or not Menu or not Menu.GetManager then return end
	hooksecurefunc("UnitPopup_OpenMenu", function()
		local menu = Menu.GetManager():GetOpenMenu()
		DarkMode.dmUnitMenu = menu
		DarkMode:ColorUnitMenu(menu)
	end)

	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("MenuProxy.OnShow", function(_, menu)
			local root = DarkMode.dmUnitMenu
			if not root or menu == root or DarkMode:IsForbidden(root) or not root:IsShown() then return end
			DarkMode:ColorUnitMenu(menu)
		end, DarkMode)
	end
end

function DarkMode:ColorCooldownViewerBar(itemFrame)
	local bar = itemFrame and itemFrame.Bar
	if not bar or not bar.BarBG or DarkMode:IsForbidden(bar) then return end
	DarkMode:UpdateColor(bar.BarBG, "ui")
end

function DarkMode:SetupCooldownViewerBars()
	local viewer = getglobal("BuffBarCooldownViewer")
	if not viewer or viewer.dmBarsHooked or type(viewer.OnAcquireItemFrame) ~= "function" then return end
	viewer.dmBarsHooked = true
	hooksecurefunc(viewer, "OnAcquireItemFrame", function(_, itemFrame) DarkMode:ColorCooldownViewerBar(itemFrame) end)
	if type(viewer.GetItemFrames) == "function" then
		for _, itemFrame in ipairs(viewer:GetItemFrames()) do
			DarkMode:ColorCooldownViewerBar(itemFrame)
		end
	end
end

local dmUIWidget = {
	["containers"] = setmetatable({}, {__mode = "k"}),
	["mixins"] = setmetatable({}, {__mode = "k"}),
	["managerHooked"] = false,
	["containerNames"] = {"UIWidgetTopCenterContainerFrame", "UIWidgetBelowMinimapContainerFrame", "UIWidgetCenterScreenContainerFrame"},
	["mixinNames"] = {"UIWidgetTemplateDoubleStatusBarMixin", "UIWidgetTemplateStatusBarMixin"},
	["borderKeys"] = {"BorderLeft", "BorderCenter", "BorderRight"},
}

local function HasUIWidgetTexture(tex)
	if not tex or DarkMode:IsForbidden(tex) then return false end
	if tex.GetTexture then
		local ok, id = pcall(tex.GetTexture, tex)
		if ok and id ~= nil and (DarkMode:IsSecret(id) or id ~= 0) then return true end
	end
	if tex.GetAtlas then
		local ok, atlas = pcall(tex.GetAtlas, tex)
		if ok and atlas ~= nil and (DarkMode:IsSecret(atlas) or atlas ~= "") then return true end
	end
	return false
end

local function ColorUIWidgetStatusBarBorders(bar)
	if not bar or DarkMode:IsForbidden(bar) then return end
	if not bar.IsObjectType or not bar:IsObjectType("StatusBar") then return end
	for _, key in ipairs(dmUIWidget.borderKeys) do
		local tex = bar[key]
		if HasUIWidgetTexture(tex) then DarkMode:UpdateColor(tex, "ui") end
	end
end

function DarkMode:ColorUIWidgetFrame(widgetFrame)
	if not widgetFrame or DarkMode:IsForbidden(widgetFrame) then return end
	ColorUIWidgetStatusBarBorders(widgetFrame.LeftBar)
	ColorUIWidgetStatusBarBorders(widgetFrame.RightBar)
	ColorUIWidgetStatusBarBorders(widgetFrame.Bar)
end

local function ColorUIWidgetChildren(frame, depth)
	if not frame or DarkMode:IsForbidden(frame) or depth > 2 then return end
	DarkMode:ColorUIWidgetFrame(frame)
	if frame.GetChildren then
		local ok, children = pcall(function() return {frame:GetChildren()} end)
		if ok and type(children) == "table" then
			for _, child in ipairs(children) do
				ColorUIWidgetChildren(child, depth + 1)
			end
		end
	end
end

local function ColorUIWidgetContainer(container)
	if not container or DarkMode:IsForbidden(container) then return end
	if type(container.widgetFrames) == "table" then
		pcall(function()
			for _, widgetFrame in pairs(container.widgetFrames) do
				DarkMode:ColorUIWidgetFrame(widgetFrame)
			end
		end)
	end
	ColorUIWidgetChildren(container, 0)
end

local function HookUIWidgetContainer(container)
	if not container or DarkMode:IsForbidden(container) then return end
	if not dmUIWidget.containers[container] then
		dmUIWidget.containers[container] = true
		if type(container.ProcessWidget) == "function" then
			hooksecurefunc(container, "ProcessWidget", function(sel, widgetID)
				if not sel or DarkMode:IsForbidden(sel) then return end
				local widgetFrame = nil
				if widgetID ~= nil and not DarkMode:IsSecret(widgetID) and type(sel.widgetFrames) == "table" then
					local ok, found = pcall(function() return sel.widgetFrames[widgetID] end)
					if ok then widgetFrame = found end
				end
				if widgetFrame then
					DarkMode:ColorUIWidgetFrame(widgetFrame)
				else
					ColorUIWidgetContainer(sel)
				end
			end)
		end
		if type(container.UpdateWidgetLayout) == "function" then
			hooksecurefunc(container, "UpdateWidgetLayout", function(sel) ColorUIWidgetContainer(sel) end)
		end
	end
	ColorUIWidgetContainer(container)
end

function DarkMode:SetupUIWidgetContainers()
	for _, mixinName in ipairs(dmUIWidget.mixinNames) do
		local mixin = _G[mixinName]
		if type(mixin) == "table" and not dmUIWidget.mixins[mixin] and type(mixin.Setup) == "function" then
			dmUIWidget.mixins[mixin] = true
			hooksecurefunc(mixin, "Setup", function(widgetFrame) DarkMode:ColorUIWidgetFrame(widgetFrame) end)
		end
	end

	for _, name in ipairs(dmUIWidget.containerNames) do
		HookUIWidgetContainer(_G[name])
	end

	local manager = _G["UIWidgetManager"]
	if type(manager) == "table" then
		if not dmUIWidget.managerHooked and type(manager.OnWidgetContainerRegistered) == "function" then
			dmUIWidget.managerHooked = true
			hooksecurefunc(manager, "OnWidgetContainerRegistered", function(_, container) HookUIWidgetContainer(container) end)
		end
		if type(manager.registeredWidgetContainers) == "table" then
			pcall(function()
				for container in pairs(manager.registeredWidgetContainers) do
					HookUIWidgetContainer(container)
				end
			end)
		end
	end
end

local dmTimerTracker = {
	["frames"] = setmetatable({}, {__mode = "k"}),
	["startHooked"] = false,
}

local function ColorTimerTrackerTimer(timer)
	if not timer or DarkMode:IsForbidden(timer) then return end
	local bar = timer.bar
	local timerName = timer.GetName and timer:GetName()
	if not bar and type(timerName) == "string" then bar = _G[timerName .. "StatusBar"] end
	if not bar or DarkMode:IsForbidden(bar) then return end

	local barName = bar.GetName and bar:GetName()
	local border = (type(barName) == "string" and _G[barName .. "Border"]) or (type(timerName) == "string" and _G[timerName .. "StatusBarBorder"])
	if border and not DarkMode:IsForbidden(border) then
		DarkMode:UpdateColor(border, "ui")
		return
	end

	if bar.GetRegions then
		local fillTex = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
		local ok, regions = pcall(function() return {bar:GetRegions()} end)
		if ok and type(regions) == "table" then
			for _, region in ipairs(regions) do
				if region and region ~= fillTex and not DarkMode:IsForbidden(region) and not region.SetText and HasUIWidgetTexture(region) then
					DarkMode:UpdateColor(region, "ui")
				end
			end
		end
	end
end

function DarkMode:UpdateTimerTrackerBorders(tracker)
	tracker = tracker or _G["TimerTracker"]
	if tracker and not DarkMode:IsForbidden(tracker) and type(tracker.timerList) == "table" then
		for _, timer in pairs(tracker.timerList) do
			ColorTimerTrackerTimer(timer)
		end
	end

	for i = 1, 5 do
		local timer = _G["TimerTrackerTimer" .. i]
		if timer then
			ColorTimerTrackerTimer(timer)
		else
			local border = _G["TimerTrackerTimer" .. i .. "StatusBarBorder"]
			if border and not DarkMode:IsForbidden(border) then DarkMode:UpdateColor(border, "ui") end
		end
	end
end

function DarkMode:SetupTimerTracker()
	if not dmTimerTracker.startHooked and type(_G["TimerTracker_StartTimerOfType"]) == "function" then
		dmTimerTracker.startHooked = true
		hooksecurefunc("TimerTracker_StartTimerOfType", function(sel) DarkMode:UpdateTimerTrackerBorders(sel) end)
	end

	local tracker = _G["TimerTracker"]
	if tracker and not DarkMode:IsForbidden(tracker) and not dmTimerTracker.frames[tracker] and tracker.HookScript then
		dmTimerTracker.frames[tracker] = true
		tracker:HookScript("OnEvent", function(sel, event)
			if event == "START_TIMER" or event == "START_PLAYER_COUNTDOWN" then DarkMode:UpdateTimerTrackerBorders(sel) end
		end)
	end

	DarkMode:UpdateTimerTrackerBorders(tracker)
end

local function AddDamageMeterButtonIconOverlay(btn, tex, leftInset, rightInset, topInset, bottomInset, circular)
	if not btn or not tex or DarkMode:IsForbidden(btn) or DarkMode:IsForbidden(tex) then return nil end
	local existing = dmDamageMeter.overlays[tex]
	if existing then return existing end
	if not btn.CreateTexture or not btn.CreateMaskTexture or not tex.GetAtlas then return nil end
	local atlas = tex:GetAtlas()
	if DarkMode:IsSecret(atlas) or not atlas then return nil end

	local layer, subLevel = tex:GetDrawLayer()
	local icon = btn:CreateTexture(nil, layer or "ARTWORK", nil, (subLevel or 0) + 1)
	icon:SetAtlas(atlas)
	icon:SetAllPoints(tex)

	local lRatio = leftInset or 0.21
	local rRatio = rightInset or lRatio
	local tRatio = topInset or lRatio
	local bRatio = bottomInset or tRatio
	local mask = btn:CreateMaskTexture()
	if circular then
		mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	else
		mask:SetTexture("Interface\\BUTTONS\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	end

	local lastW, lastH = nil, nil
	local function updateMask()
		local w = tex:GetWidth()
		if DarkMode:IsSecret(w) or type(w) ~= "number" or w <= 0 then w = btn:GetWidth() end
		if DarkMode:IsSecret(w) or type(w) ~= "number" or w <= 0 then w = lastW or 25 end
		local h = tex:GetHeight()
		if DarkMode:IsSecret(h) or type(h) ~= "number" or h <= 0 then h = btn:GetHeight() end
		if DarkMode:IsSecret(h) or type(h) ~= "number" or h <= 0 then h = lastH or w end
		lastW, lastH = w, h
		mask:ClearAllPoints()
		mask:SetPoint("TOPLEFT", tex, "TOPLEFT", w * lRatio, -h * tRatio)
		mask:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", -w * rRatio, h * bRatio)
	end

	updateMask()
	icon:AddMaskTexture(mask)
	icon:SetShown(DarkMode:GetTypeColor("ui") ~= nil)
	dmDamageMeter.overlays[tex] = icon

	hooksecurefunc(tex, "SetAtlas", function(_, newAtlas)
		if not DarkMode:IsSecret(newAtlas) and newAtlas then
			icon:SetAtlas(newAtlas)
			updateMask()
		end
	end)

	if btn.GetNormalTexture and btn:GetNormalTexture() == tex and type(btn.SetNormalAtlas) == "function" and not dmDamageMeter.hooked[btn] then
		dmDamageMeter.hooked[btn] = true
		hooksecurefunc(btn, "SetNormalAtlas", function(sel, newAtlas)
			local curNorm = sel.GetNormalTexture and sel:GetNormalTexture()
			if curNorm and not DarkMode:IsForbidden(curNorm) then DarkMode:UpdateColor(curNorm, "ui") end
			if not DarkMode:IsSecret(newAtlas) and newAtlas then
				icon:SetAtlas(newAtlas)
				updateMask()
			end
		end)
	end

	return icon
end

local function ColorDamageMeterBackground(bg)
	if not bg or DarkMode:IsForbidden(bg) then return end
	if not DarkMode:UpdateColor(bg, "ui") and not dmDamageMeter.hooked[bg] and bg.SetAlpha then
		dmDamageMeter.hooked[bg] = true
		hooksecurefunc(bg, "SetAlpha", function(sel, alpha)
			if not DarkMode:IsForbidden(sel) and not DarkMode:IsSecret(alpha) and alpha and alpha > 0 and not DMTextures["ui"][sel] then
				DarkMode:UpdateColor(sel, "ui")
			end
		end)
	end
end

local function ColorDamageMeterMinimizeButton(button)
	if not button or DarkMode:IsForbidden(button) or not button.GetNormalTexture then return end
	local normal = button:GetNormalTexture()
	if not normal or DarkMode:IsForbidden(normal) then return end
	DarkMode:UpdateColor(normal, "ui")
	local pushed = button.GetPushedTexture and button:GetPushedTexture()
	if pushed and not DarkMode:IsForbidden(pushed) then DarkMode:UpdateColor(pushed, "ui") end

	local icon = dmDamageMeter.minimizeButtons[button]
	if not icon then
		icon = AddDamageMeterButtonIconOverlay(button, normal, 0.19, 0.19, 0.18, 0.18, false)
		if icon then dmDamageMeter.minimizeButtons[button] = icon end
	end

	if icon then
		local uiR = DarkMode:GetTypeColor("ui")
		local btnR, btnG, btnB, btnA = DarkMode:GetTypeColor("btns")
		icon:SetShown(uiR ~= nil or btnR ~= nil)
		DarkMode:UpdateButtonSurfaceColors({icon}, btnR, btnG, btnB, btnA)
	end
end

local function KeepDamageMeterScrollDesaturated(btn, textures)
	if not btn or DarkMode:IsForbidden(btn) or dmDamageMeter.hooked[btn] or not btn.HookScript then return end
	dmDamageMeter.hooked[btn] = true
	btn:HookScript("OnEnable", function()
		if not DarkMode:IsEnabled("DESATURATE", true) then return end
		local r = DarkMode:GetTypeColor("ui")
		if r == nil then return end
		for i = 1, #textures do
			local tex = textures[i]
			if tex and not DarkMode:IsForbidden(tex) then DarkMode:SetTextureDesaturation(tex, "grayscale", true) end
		end
	end)
end

local function ColorDamageMeterScrollBar(scrollBar)
	if not scrollBar or DarkMode:IsForbidden(scrollBar) then return end
	local track = scrollBar.Track
	if track and not DarkMode:IsForbidden(track) then
		for _, key in ipairs({"Begin", "Middle", "End"}) do
			if track[key] then DarkMode:UpdateColor(track[key], "ui") end
		end

		local thumb = track.Thumb
		if thumb and not DarkMode:IsForbidden(thumb) then
			local thumbTextures = {}
			for _, key in ipairs({"Begin", "Middle", "End"}) do
				local tex = thumb[key]
				if tex then
					DarkMode:UpdateColor(tex, "ui")
					tinsert(thumbTextures, tex)
				end
			end

			KeepDamageMeterScrollDesaturated(thumb, thumbTextures)
		end
	end

	for _, key in ipairs({"Back", "Forward"}) do
		local stepper = scrollBar[key]
		if stepper and not DarkMode:IsForbidden(stepper) and stepper.Texture then
			DarkMode:UpdateColor(stepper.Texture, "ui")
			KeepDamageMeterScrollDesaturated(stepper, {stepper.Texture})
		end
	end
end

local function ColorDamageMeterResizeButton(button)
	if not button or DarkMode:IsForbidden(button) then return end
	if button.GetNormalTexture then
		local normal = button:GetNormalTexture()
		if normal then DarkMode:UpdateColor(normal, "ui") end
	end

	if button.GetPushedTexture then
		local pushed = button:GetPushedTexture()
		if pushed then DarkMode:UpdateColor(pushed, "ui") end
	end
end

function DarkMode:ColorDamageMeterEntry(entry)
	if not entry or DarkMode:IsForbidden(entry) then return end
	local statusBar = entry.StatusBar
	if not statusBar or DarkMode:IsForbidden(statusBar) then return end
	if statusBar.Background then DarkMode:UpdateColor(statusBar.Background, "ui") end
	if statusBar.BackgroundEdge then DarkMode:UpdateColor(statusBar.BackgroundEdge, "ui") end
end

local function HookDamageMeterScrollBox(scrollBox)
	if not scrollBox or DarkMode:IsForbidden(scrollBox) then return end
	if not dmDamageMeter.scrollBoxes[scrollBox] then
		dmDamageMeter.scrollBoxes[scrollBox] = true
		if scrollBox.RegisterCallback and ScrollBoxListMixin and ScrollBoxListMixin.Event and ScrollBoxListMixin.Event.OnAcquiredFrame then
			scrollBox:RegisterCallback(ScrollBoxListMixin.Event.OnAcquiredFrame, function(_, frame)
				DarkMode:ColorDamageMeterEntry(frame)
			end, dmDamageMeter.scrollBoxOwner)
		elseif ScrollUtil and ScrollUtil.AddAcquiredFrameCallback then
			ScrollUtil.AddAcquiredFrameCallback(scrollBox, function(_, frame)
				DarkMode:ColorDamageMeterEntry(frame)
			end, dmDamageMeter.scrollBoxOwner)
		end
	end

	if scrollBox.ForEachFrame then
		scrollBox:ForEachFrame(function(frame)
			DarkMode:ColorDamageMeterEntry(frame)
		end)
	end
end

local function IsDamageMeterMenu(menu)
	if not menu or DarkMode:IsForbidden(menu) then return false end
	local owner = menu.GetOwnerRegion and menu:GetOwnerRegion()
	if owner and dmDamageMeter.dropdowns[owner] then return true end
	if Menu and Menu.GetManager then
		local manager = Menu.GetManager()
		local root = manager and manager.GetOpenMenu and manager:GetOpenMenu()
		if root and root ~= menu and not DarkMode:IsForbidden(root) and root:IsShown() then
			local rootOwner = root.GetOwnerRegion and root:GetOwnerRegion()
			if rootOwner and dmDamageMeter.dropdowns[rootOwner] then return true end
		end
	end

	return false
end

function DarkMode:ColorDamageMeterMenu(menu)
	if not menu or DarkMode:IsForbidden(menu) then return end
	for _, region in ipairs({menu:GetRegions()}) do
		if not DarkMode:IsForbidden(region) and region.GetAtlas then
			local atlas = region:GetAtlas()
			local atlasLower = not DarkMode:IsSecret(atlas) and type(atlas) == "string" and atlas:lower() or ""
			if atlasLower == "common-dropdown-bg" or atlasLower == "common-dropdown-c-bg" then
				local r, g, b = DarkMode:GetTypeColor("ui", region)
				if r ~= nil and g ~= nil and b ~= nil then DarkMode:SetVertexColor(region, r, g, b) end
			end
		end
	end
end

local function EnsureDamageMeterMenuHook()
	if not dmDamageMeter.menuHooked and EventRegistry and EventRegistry.RegisterCallback then
		dmDamageMeter.menuHooked = true
		EventRegistry:RegisterCallback("MenuProxy.OnShow", function(_, menu)
			if IsDamageMeterMenu(menu) then DarkMode:ColorDamageMeterMenu(menu) end
		end, dmDamageMeter.menuOwner)
	end
end

local function ColorThreatMeterMenuFrame(menu)
	if not menu or DarkMode:IsForbidden(menu) then return end
	if menu.HookScript and not dmDamageMeter.hooked[menu] then
		dmDamageMeter.hooked[menu] = true
		menu:HookScript("OnShow", function(sel) ColorThreatMeterMenuFrame(sel) end)
	end

	local r, g, b, a = DarkMode:GetTypeColor("ui", menu)
	if menu.SetBackdropBorderColor then
		if r ~= nil and g ~= nil and b ~= nil then
			menu:SetBackdropBorderColor(r, g, b, a or 1)
		else
			menu:SetBackdropBorderColor(0.78, 0.55, 0.08, 1)
		end
	end

	for _, region in ipairs({menu:GetRegions()}) do
		if not DarkMode:IsForbidden(region) and not region.SetText and region.GetAtlas and region:GetAtlas() then
			DarkMode:UpdateColor(region, "ui")
		end
	end
end

local function ColorThreatMeterHeader(header)
	local hasButtons = false
	for _, btn in ipairs({header:GetChildren()}) do
		if not DarkMode:IsForbidden(btn) and btn.IsObjectType and btn:IsObjectType("Button") then
			hasButtons = true
			local normal = btn.GetNormalTexture and btn:GetNormalTexture()
			local pushed = btn.GetPushedTexture and btn:GetPushedTexture()
			local atlas = normal and normal.GetAtlas and normal:GetAtlas()
			local atlasLower = type(atlas) == "string" and atlas:lower() or ""
			local texPath = normal and normal.GetTexture and normal:GetTexture()
			local texLower = type(texPath) == "string" and texPath:lower() or ""
			if atlasLower:find("^common%-dropdown%-a%-button%-settings") or texLower:find("ui%-optionsbutton") then
				dmDamageMeter.dropdowns[btn] = true
				if normal then
					DarkMode:UpdateColor(normal, "ui")
					AddDamageMeterButtonIconOverlay(btn, normal, 0.21, 0.21, 0.13, 0.31, true)
				end

				if pushed and not DarkMode:IsForbidden(pushed) then DarkMode:UpdateColor(pushed, "ui") end
			elseif atlasLower:find("^ui%-questtrackerbutton%-") or texLower:find("ui%-minusbutton") or texLower:find("ui%-plusbutton") then
				ColorDamageMeterMinimizeButton(btn)
			end
		end
	end

	if not hasButtons then return end
	for _, region in ipairs({header:GetRegions()}) do
		if not DarkMode:IsForbidden(region) and not region.SetText then
			DarkMode:UpdateColor(region, "ui")
		end
	end
end

local function ColorThreatMeterRow(row)
	if not row or DarkMode:IsForbidden(row) then return end
	for _, child in ipairs({row:GetChildren()}) do
		if not DarkMode:IsForbidden(child) and child.IsObjectType and child:IsObjectType("StatusBar") then
			local barTex = child.GetStatusBarTexture and child:GetStatusBarTexture()
			for _, region in ipairs({child:GetRegions()}) do
				if not DarkMode:IsForbidden(region) and region ~= barTex and not region.SetText then
					DarkMode:UpdateColor(region, "ui")
				end
			end
		end
	end
end

function DarkMode:ColorThreatMeterRows(tmFrame)
	if not tmFrame or DarkMode:IsForbidden(tmFrame) then return end
	local count = tmFrame.GetNumChildren and tmFrame:GetNumChildren() or 0
	if dmDamageMeter.threatChildCount[tmFrame] == count then return end
	dmDamageMeter.threatChildCount[tmFrame] = count
	for _, child in ipairs({tmFrame:GetChildren()}) do
		if not DarkMode:IsForbidden(child) and child.IsObjectType and child:IsObjectType("Button") then
			ColorThreatMeterRow(child)
		end
	end
end

function DarkMode:ColorThreatMeterWindow(tmFrame)
	if not tmFrame or DarkMode:IsForbidden(tmFrame) then return end
	dmDamageMeter.threatFrames[tmFrame] = true
	EnsureDamageMeterMenuHook()

	for _, region in ipairs({tmFrame:GetRegions()}) do
		if not DarkMode:IsForbidden(region) and not region.SetText then
			ColorDamageMeterBackground(region)
		end
	end

	for _, child in ipairs({tmFrame:GetChildren()}) do
		if not DarkMode:IsForbidden(child) then
			if child.IsObjectType and child:IsObjectType("Button") then
				local normal = child.GetNormalTexture and child:GetNormalTexture()
				local atlas = normal and normal.GetAtlas and normal:GetAtlas()
				local atlasLower = type(atlas) == "string" and atlas:lower() or ""
				local texPath = normal and normal.GetTexture and normal:GetTexture()
				local texLower = type(texPath) == "string" and texPath:lower() or ""
				if atlasLower:find("^damagemeters%-scalehandle") or texLower:find("sizegrabber") then
					ColorDamageMeterResizeButton(child)
				else
					ColorThreatMeterRow(child)
				end
			elseif child.IsObjectType and child:IsObjectType("Frame") then
				ColorThreatMeterHeader(child)
			end
		end
	end

	dmDamageMeter.threatChildCount[tmFrame] = tmFrame.GetNumChildren and tmFrame:GetNumChildren() or 0

	if not dmDamageMeter.hooked[tmFrame] and tmFrame.HookScript then
		dmDamageMeter.hooked[tmFrame] = true
		tmFrame:HookScript("OnShow", function(sel) DarkMode:ColorThreatMeterRows(sel) end)
	end

	if not dmDamageMeter.threatEventsHooked then
		dmDamageMeter.threatEventsHooked = true
		local ef = CreateFrame("Frame")
		ef:RegisterEvent("PLAYER_TARGET_CHANGED")
		ef:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
		ef:RegisterEvent("PLAYER_REGEN_DISABLED")
		ef:SetScript("OnEvent", function()
			for frame in pairs(dmDamageMeter.threatFrames) do
				DarkMode:ColorThreatMeterRows(frame)
			end
		end)

		if EventRegistry and EventRegistry.RegisterCallback then
			EventRegistry:RegisterCallback("EditMode.Enter", function()
				for frame in pairs(dmDamageMeter.threatFrames) do
					DarkMode:ColorThreatMeterRows(frame)
				end

				local editOptions = getglobal("ThreatMeterEditModeOptions")
				if editOptions and editOptions.Border then DarkMode:FindTextures(editOptions.Border, "frames") end
			end, dmDamageMeter.editModeOwner)
		end
	end

	local menu = getglobal("ThreatMeterDamageMeterMenu")
	if menu then ColorThreatMeterMenuFrame(menu) end
end

function DarkMode:SetupThreatMeter()
	local tmFrame = getglobal("TMFrame")
	if tmFrame and not DarkMode:IsForbidden(tmFrame) then DarkMode:ColorThreatMeterWindow(tmFrame) end
end

function DarkMode:SetupImproveAnySkillBars()
	local iaSkills = getglobal("IASkills")
	if not iaSkills or DarkMode:IsForbidden(iaSkills) or type(iaSkills.bars) ~= "table" then return end
	for _, bar in pairs(iaSkills.bars) do
		if bar and not DarkMode:IsForbidden(bar) and bar.GetRegions then
			for _, region in ipairs({bar:GetRegions()}) do
				local atlas = not DarkMode:IsForbidden(region) and region.GetAtlas and region:GetAtlas()
				if not DarkMode:IsForbidden(region) and region ~= bar.Fill and region ~= bar.Mask and not region.SetText and type(atlas) == "string" and atlas:lower() == "common-stat-bar-bg" then
					DarkMode:UpdateColor(region, "ui")
				end
			end
		end
	end
end

do
	local state = {
		hooked = setmetatable({}, {__mode = "k"}),
		originals = setmetatable({}, {__mode = "k"}),
		origBackdrops = setmetatable({}, {__mode = "k"}),
		origThumbColors = setmetatable({}, {__mode = "k"}),
		origInk = setmetatable({}, {__mode = "k"}),
		inkHooked = setmetatable({}, {__mode = "k"}),
		inkBusy = setmetatable({}, {__mode = "k"}),
		inkPending = false,
		applied = false,
		retheming = false
	}

	local THEME_KEYS = {"frame", "content", "header", "left", "right", "row", "lootRow", "rowSelected", "border"}
	local BORDER_EDGES = {"TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge", "LeftEdge", "RightEdge"}
	local PARCHMENT_KEYS = {"contentParchment", "headerParchment", "leftParchment", "rightParchment", "questLeftParchment", "questRightParchment"}
	local CONTROL_KEYS = {"searchEditBox", "searchResultsFrame", "languageMenu", "bugReportWindow"}
	local BUTTON_CONTROL_KEYS = {
		"languageSelectorButton",
		"exportButton",
		"bugReportButton",
		"favouritesButton",
		"lootFilterButton",
		"lootFilterPageButton",
		"hideDungeonsButton",
		"homeShowAllButton",
		"rpgModeButton",
		"runLogButton",
		"lootCompactButton"
	}
	local SUBFRAME_NAMES = {
		"ForeverDungeonJournalRunTracker",
		"ForeverDungeonJournalRunLog",
		"ForeverDungeonJournalRunLogMenu",
		"ForeverDungeonJournalTrackerMenu",
		"ForeverDungeonJournalResetAsk",
		"ForeverDungeonJournalTrackerClosedNotice",
		"ForeverDungeonJournalSettings",
		"FDJExportFrame",
		"ForeverDungeonJournalQuestRowMenu",
		"ForeverDungeonJournalFavouriteContextMenu",
		"ForeverDungeonJournalCrateContents",
		"ForeverDungeonJournalTierMenu",
		"ForeverDungeonJournalTierSourceTip"
	}
	local SCROLL_NAMES = {
		"ForeverDungeonJournalHomeScroll",
		"ForeverDungeonJournalBossListScroll",
		"ForeverDungeonJournalLootScroll",
		"ForeverDungeonJournalQuestListScroll",
		"ForeverDungeonJournalQuestDetailScroll",
		"ForeverDungeonJournalLootFilterResultsScroll",
		"ForeverDungeonJournalPvPRewardsScroll",
		"ForeverDungeonJournalTierScroll",
		"ForeverDungeonJournalRealsScroll",
		"ForeverDungeonJournalFunnyScroll",
		"ForeverDungeonJournalLegendScroll",
		"ForeverDungeonJournalCopyScroll"
	}
	local INK_CODES = {
		["|cff6e5c40"] = "|cffa69e8c",
		["|cffc41414"] = "|cffff4a3a"
	}

	local function IsDBReady()
		if DMTAB == nil or DMTAB["PROFILES"] == nil then return false end
		return DMTAB["PROFILES"][DMTAB["CURRENTPROFILE"] or "DEFAULT"] ~= nil
	end

	local function Shade(r, g, b, mult, base)
		return DarkMode:MClamp(r * mult + base, 0, 1), DarkMode:MClamp(g * mult + base, 0, 1), DarkMode:MClamp(b * mult + base, 0, 1)
	end

	local function CloneColor(c)
		if type(c) ~= "table" then return c end
		return {c[1], c[2], c[3], c[4]}
	end

	local function Lum(r, g, b)
		return 0.299 * r + 0.587 * g + 0.114 * b
	end

	local function SnapshotThemes(fdj)
		if type(fdj.THEMES) ~= "table" then return end
		if fdj.IsDarkMode and fdj.IsDarkMode() and getglobal("ForeverDungeonJournalFrame") then return end
		for _, theme in pairs(fdj.THEMES) do
			if type(theme) == "table" and not state.originals[theme] then
				local copy = {}
				for _, key in ipairs(THEME_KEYS) do
					if type(theme[key]) == "table" then copy[key] = CloneColor(theme[key]) end
				end

				state.originals[theme] = copy
			end
		end
	end

	local function RestoreThemes(fdj)
		if type(fdj.THEMES) ~= "table" then return end
		local seen = {}
		for _, theme in pairs(fdj.THEMES) do
			local orig = type(theme) == "table" and not seen[theme] and state.originals[theme] or nil
			if orig then
				seen[theme] = true
				for _, key in ipairs(THEME_KEYS) do
					if orig[key] then theme[key] = CloneColor(orig[key]) end
				end
			end
		end
	end

	local function ApplyThemes(fdj, r, g, b)
		if type(fdj.THEMES) ~= "table" then return end
		SnapshotThemes(fdj)
		local fr, fg, fb = Shade(r, g, b, 0.10, 0.015)
		local cr, cg, cb = Shade(r, g, b, 0.16, 0.025)
		local hr, hg, hb = Shade(r, g, b, 0.22, 0.040)
		local lr, lg, lb = Shade(r, g, b, 0.14, 0.020)
		local wr, wg, wb = Shade(r, g, b, 0.18, 0.035)
		local ir, ig, ib = Shade(r, g, b, 0.20, 0.040)
		local sr, sg, sb = Shade(r, g, b, 0.32, 0.110)
		local br, bg, bb = Shade(r, g, b, 0.55, 0.160)
		local map = {
			frame = {fr, fg, fb, 0.99},
			content = {cr, cg, cb, 0.94},
			header = {hr, hg, hb, 0.95},
			left = {lr, lg, lb, 0.95},
			right = {lr, lg, lb, 0.95},
			row = {wr, wg, wb, 0.94},
			lootRow = {ir, ig, ib, 0.95},
			rowSelected = {sr, sg, sb, 0.96},
			border = {br, bg, bb, 1}
		}

		local seen = {}
		for _, theme in pairs(fdj.THEMES) do
			if type(theme) == "table" and not seen[theme] then
				seen[theme] = true
				for _, key in ipairs(THEME_KEYS) do
					local target = map[key]
					local own = theme[key]
					if target then
						local a = (type(own) == "table" and own[4]) or target[4]
						theme[key] = {target[1], target[2], target[3], a}
					end
				end
			end
		end
	end

	local function ColorBackdrop(widget, bgR, bgG, bgB, bgA, br, bg, bb, ba)
		if not widget or DarkMode:IsForbidden(widget) or not widget.SetBackdropColor then return end
		local orig = state.origBackdrops[widget]
		if not orig then
			orig = {}
			if widget.GetBackdropColor then
				local ok, or1, og1, ob1, oa1 = pcall(widget.GetBackdropColor, widget)
				if ok and or1 then orig.bg = {or1, og1, ob1, oa1 or 1} end
			end

			if widget.TopEdge and widget.GetBackdropBorderColor then
				local ok, or2, og2, ob2, oa2 = pcall(widget.GetBackdropBorderColor, widget)
				if ok and or2 then orig.border = {or2, og2, ob2, oa2 or 1} end
			end

			state.origBackdrops[widget] = orig
		end

		if bgR ~= nil then
			local a = bgA or (orig.bg and orig.bg[4]) or 0.98
			pcall(widget.SetBackdropColor, widget, bgR, bgG, bgB, a)
			if widget.TopEdge and widget.SetBackdropBorderColor and br ~= nil then
				pcall(widget.SetBackdropBorderColor, widget, br, bg, bb, ba or 1)
			end
		else
			if orig.bg then pcall(widget.SetBackdropColor, widget, orig.bg[1], orig.bg[2], orig.bg[3], orig.bg[4]) end
			if orig.border and widget.TopEdge and widget.SetBackdropBorderColor then
				pcall(widget.SetBackdropBorderColor, widget, orig.border[1], orig.border[2], orig.border[3], orig.border[4])
			end
		end
	end

	local function SetOuterBorder(frame, enabled, r, g, b)
		if not frame or DarkMode:IsForbidden(frame) then return end
		local desat = enabled and DarkMode:IsEnabled("DESATURATE", true) or false
		for _, edgeKey in ipairs(BORDER_EDGES) do
			local tex = frame[edgeKey]
			if tex and not DarkMode:IsForbidden(tex) then DarkMode:SetTextureDesaturation(tex, "grayscale", desat) end
		end

		if frame.SetBackdropBorderColor then
			if enabled then
				pcall(frame.SetBackdropBorderColor, frame, r, g, b, 1)
			else
				pcall(frame.SetBackdropBorderColor, frame, 1, 1, 1, 1)
			end
		end
	end

	local function FixQuestInkColor(fs, r, g, b, a, fromHook)
		if not fs or not r or Lum(r, g, b) >= 0.30 then
			if fromHook and fs then state.origInk[fs] = nil end
			return
		end

		state.origInk[fs] = {r, g, b, a}
		state.inkBusy[fs] = true
		local lr, lg, lb
		if b > r + 0.2 and b > g + 0.2 then
			lr, lg, lb = 0.52, 0.64, 1.00
		else
			local k = 0.90 - Lum(r, g, b) * 0.55
			lr, lg, lb = k, k * 0.96, k * 0.90
		end

		pcall(fs.SetTextColor, fs, lr, lg, lb, a or 1)
		state.inkBusy[fs] = nil
	end

	local function FixQuestInkText(fs, text)
		if type(text) ~= "string" or DarkMode:IsSecret(text) or not text:find("|c", 1, true) then return end
		local swapped = text
		for from, to in pairs(INK_CODES) do
			if swapped:find(from, 1, true) then swapped = swapped:gsub(from:gsub("|", "%%|"), to) end
		end

		if swapped == text then return end
		state.inkBusy[fs] = true
		pcall(fs.SetText, fs, swapped)
		state.inkBusy[fs] = nil
	end

	local function ShouldFixQuestInk(fdj)
		if not state.applied then return false end
		if fdj and fdj.IsDarkMode and fdj.IsDarkMode() then return false end
		return true
	end

	local function FollowQuestInk(fdj, fs)
		if state.inkHooked[fs] then return end
		state.inkHooked[fs] = true
		hooksecurefunc(fs, "SetTextColor", function(sel, r, g, b, a)
			if state.inkBusy[sel] then return end
			if ShouldFixQuestInk(fdj) then
				FixQuestInkColor(sel, r, g, b, a, true)
			else
				state.origInk[sel] = nil
			end
		end)
		hooksecurefunc(fs, "SetText", function(sel, text)
			if state.inkBusy[sel] or not ShouldFixQuestInk(fdj) then return end
			FixQuestInkText(sel, text)
		end)
	end

	local SweepQuestInk
	SweepQuestInk = function(fdj, root)
		if not root or DarkMode:IsForbidden(root) or not root.GetRegions then return end
		for _, region in ipairs({root:GetRegions()}) do
			if region and not DarkMode:IsForbidden(region) and region.GetObjectType and region:GetObjectType() == "FontString" then
				FollowQuestInk(fdj, region)
				if ShouldFixQuestInk(fdj) then
					local okC, r, g, b, a = pcall(region.GetTextColor, region)
					if okC then FixQuestInkColor(region, r, g, b, a, false) end
					local okT, text = pcall(region.GetText, region)
					if okT then FixQuestInkText(region, text) end
				end
			end
		end

		if root.GetChildren then
			for _, child in ipairs({root:GetChildren()}) do
				SweepQuestInk(fdj, child)
			end
		end
	end

	local function SweepQuestInkSoon(fdj, frame)
		if state.inkPending then return end
		state.inkPending = true
		local run = function()
			state.inkPending = false
			if frame and frame.questTextInset and ShouldFixQuestInk(fdj) then SweepQuestInk(fdj, frame.questTextInset) end
		end

		if C_Timer and C_Timer.After then
			C_Timer.After(0, run)
		else
			run()
		end
	end

	local function RestoreQuestInk()
		for fs, ink in pairs(state.origInk) do
			state.origInk[fs] = nil
			if fs and not DarkMode:IsForbidden(fs) and fs.SetTextColor then
				state.inkBusy[fs] = true
				pcall(fs.SetTextColor, fs, ink[1], ink[2], ink[3], ink[4] or 1)
				state.inkBusy[fs] = nil
			end
		end
	end

	local function ColorScrollThumbTexture(tex, enabled, r, g, b)
		if not tex or DarkMode:IsForbidden(tex) or not tex.SetVertexColor then return end
		local orig = state.origThumbColors[tex]
		if not orig then
			orig = {1, 1, 1, 1}
			if tex.GetVertexColor then
				local ok, vr, vg, vb, va = pcall(tex.GetVertexColor, tex)
				if ok and vr and vg and vb then orig = {vr, vg, vb, va or 1} end
			end

			state.origThumbColors[tex] = orig
		end

		if enabled then
			local desat = DarkMode:IsEnabled("DESATURATE", true)
			DarkMode:SetTextureDesaturation(tex, "grayscale", desat)
			local tr, tg, tb = Shade(r, g, b, 0.35, 0.65)
			pcall(tex.SetVertexColor, tex, tr, tg, tb, orig[4] or 1)
		else
			DarkMode:SetTextureDesaturation(tex, "grayscale", false)
			pcall(tex.SetVertexColor, tex, orig[1], orig[2], orig[3], orig[4] or 1)
		end
	end

	local function CollectScrollThumbs(sb)
		local thumbs = {}
		local thumbSet = {}
		local function addThumb(tex)
			if tex and not DarkMode:IsForbidden(tex) and tex.SetVertexColor and not thumbSet[tex] then
				thumbSet[tex] = true
				tinsert(thumbs, tex)
			end
		end

		addThumb(sb.ThumbTexture)
		if sb.GetThumbTexture then
			local ok, tex = pcall(sb.GetThumbTexture, sb)
			if ok then addThumb(tex) end
		end

		local sbName = sb.GetName and sb:GetName()
		if type(sbName) == "string" and sbName ~= "" then addThumb(getglobal(sbName .. "ThumbTexture")) end
		local track = sb.Track
		local thumb = track and not DarkMode:IsForbidden(track) and track.Thumb
		if thumb and not DarkMode:IsForbidden(thumb) then
			for _, key in ipairs({"Begin", "Middle", "End"}) do
				addThumb(thumb[key])
			end
		end

		return thumbs, thumbSet
	end

	local function ApplyScrollBar(scrollFrame, enabled, r, g, b)
		if not scrollFrame or DarkMode:IsForbidden(scrollFrame) then return end
		local sb = scrollFrame.ScrollBar or scrollFrame.scrollBar or (scrollFrame.GetName and scrollFrame:GetName() and getglobal(scrollFrame:GetName() .. "ScrollBar"))
		if not sb or DarkMode:IsForbidden(sb) then return end
		local thumbs, thumbSet = CollectScrollThumbs(sb)
		if enabled and not state.hooked[sb] then
			state.hooked[sb] = true
			if sb.GetRegions then
				for _, region in ipairs({sb:GetRegions()}) do
					if region and not DarkMode:IsForbidden(region) and not thumbSet[region] and region.SetVertexColor then
						DarkMode:UpdateColor(region, "addons")
					end
				end
			end

			local track = sb.Track
			if track and not DarkMode:IsForbidden(track) then
				for _, key in ipairs({"Begin", "Middle", "End"}) do
					if track[key] and not DarkMode:IsForbidden(track[key]) then DarkMode:UpdateColor(track[key], "addons") end
				end
			end
		end

		for i = 1, #thumbs do
			ColorScrollThumbTexture(thumbs[i], enabled, r, g, b)
		end
	end

	local function ApplyQuestShareButton(fdj, btn, enabled, btnR, btnG, btnB, bbr, bbg, bbb)
		if not btn or DarkMode:IsForbidden(btn) then return end
		if enabled then
			if btn._fdjShareableQuest then
				if btn.TopEdge and btn.SetBackdropBorderColor then
					pcall(btn.SetBackdropBorderColor, btn, bbr, bbg, bbb, 1)
				end
			else
				ColorBackdrop(btn, btnR, btnG, btnB, nil, bbr, bbg, bbb, 1)
			end
		elseif fdj and type(fdj.SetQuestShareButtonVisual) == "function" then
			pcall(fdj.SetQuestShareButtonVisual, btn, btn._fdjShareableQuest, btn._fdjShareEnabled)
		else
			ColorBackdrop(btn)
		end
	end

	local function ApplyFDJButtonControls(fdj, frame, enabled, r, g, b)
		if not frame or DarkMode:IsForbidden(frame) then return end
		local btnR, btnG, btnB, bbr, bbg, bbb
		if enabled then
			btnR, btnG, btnB = Shade(r, g, b, 0.24, 0.105)
			bbr, bbg, bbb = Shade(r, g, b, 0.55, 0.240)
		end

		for _, key in ipairs(BUTTON_CONTROL_KEYS) do
			if frame[key] then ColorBackdrop(frame[key], btnR, btnG, btnB, nil, bbr, bbg, bbb, 1) end
		end

		ApplyQuestShareButton(fdj, frame.questShareButton, enabled, btnR, btnG, btnB, bbr, bbg, bbb)
	end

	local function ApplyFDJHome(fdj, frame, r, g, b)
		if not frame or DarkMode:IsForbidden(frame) then return end
		if r == nil then r, g, b = DarkMode:GetTypeColor("addons") end
		local enabled = r ~= nil and g ~= nil and b ~= nil
		if enabled then
			local cr, cg, cb = Shade(r, g, b, 0.16, 0.025)
			local br, bg, bb = Shade(r, g, b, 0.55, 0.160)
			if frame.homePanel and not (fdj.IsForeverOnly and fdj.IsForeverOnly()) then
				frame.homePanel:SetBackdropColor(cr, cg, cb, 0.97)
				frame.homePanel:SetBackdropBorderColor(br, bg, bb, 1)
				if frame.homeParchment then frame.homeParchment:SetAlpha(0.03) end
			end

			if frame.homeLine then frame.homeLine:SetColorTexture(br, bg, bb, 0.65) end
		else
			if frame.homeLine then frame.homeLine:SetColorTexture(0.48, 0.34, 0.16, 0.75) end
		end
	end

	local function HookQuestInkSources(fdj, frame)
		if state.hooked[frame.questTextInset] then return end
		state.hooked[frame.questTextInset] = true
		for _, fsKey in ipairs({"questDetailText", "noQuestMessage", "selectedQuestName"}) do
			local fs = frame[fsKey]
			if fs then
				hooksecurefunc(fs, "SetText", function()
					if ShouldFixQuestInk(fdj) then SweepQuestInkSoon(fdj, frame) end
				end)
			end
		end
	end

	local function ColorLootFilterMenu(menu, pr, pg, pb, br, bg, bb)
		if not menu then return end
		ColorBackdrop(menu, pr, pg, pb, nil, br, bg, bb, 1)
		if not menu.GetChildren then return end
		for _, child in ipairs({menu:GetChildren()}) do
			if child and child.SetBackdropColor and child.TopEdge then ColorBackdrop(child, pr, pg, pb, nil, br, bg, bb, 1) end
		end
	end

	local function ApplyFDJMainFrame(fdj, frame)
		if not frame or DarkMode:IsForbidden(frame) then return end
		local r, g, b = DarkMode:GetTypeColor("addons")
		local enabled = r ~= nil and g ~= nil and b ~= nil
		SetOuterBorder(frame, enabled, r, g, b)
		if enabled then
			local tr, tg, tb = Shade(r, g, b, 0.12, 0.020)
			local cr, cg, cb = Shade(r, g, b, 0.16, 0.025)
			local lr, lg, lb = Shade(r, g, b, 0.14, 0.020)
			local pr, pg, pb = Shade(r, g, b, 0.16, 0.030)
			local qr, qg, qb = Shade(r, g, b, 0.16, 0.035)
			local br, bg, bb = Shade(r, g, b, 0.55, 0.160)
			if frame.topStrip then frame.topStrip:SetColorTexture(tr, tg, tb, 0.96) end
			if frame.topStripLine then frame.topStripLine:SetColorTexture(br, bg, bb, 0.65) end
			if frame.topStripBottomLine then frame.topStripBottomLine:SetColorTexture(br, bg, bb, 0.45) end
			if frame.headerPanel and frame.headerPanel.SetBackdropBorderColor then frame.headerPanel:SetBackdropBorderColor(br, bg, bb, 1) end
			if frame.leftPanel and frame.leftPanel.SetBackdropBorderColor then frame.leftPanel:SetBackdropBorderColor(br, bg, bb, 1) end
			if frame.rightPanel and frame.rightPanel.SetBackdropBorderColor then frame.rightPanel:SetBackdropBorderColor(br, bg, bb, 1) end
			ApplyFDJHome(fdj, frame, r, g, b)
			for _, key in ipairs(PARCHMENT_KEYS) do
				if frame[key] then frame[key]:SetAlpha(0.03) end
			end

			if frame.atmosphere then frame.atmosphere:SetColorTexture(0, 0, 0, 0) end
			if frame.dungeonBackgroundArt then frame.dungeonBackgroundArt:SetAlpha(0.08) end
			if frame.questTextInset then
				frame.questTextInset:SetBackdropColor(qr, qg, qb, 1)
				frame.questTextInset:SetBackdropBorderColor(br, bg, bb, 1)
				HookQuestInkSources(fdj, frame)
				if ShouldFixQuestInk(fdj) then SweepQuestInk(fdj, frame.questTextInset) end
			end

			if frame.questParchment then
				if frame.questParchment.SetDesaturated then frame.questParchment:SetDesaturated(true) end
				frame.questParchment:SetVertexColor(qr, qg, qb, 1)
				frame.questParchment:SetAlpha(0.30)
			end

			for _, edge in ipairs(frame.questInsetEdges or {}) do
				edge:SetColorTexture(br, bg, bb, 0.95)
			end

			if frame.dungeonMapPanel then ColorBackdrop(frame.dungeonMapPanel, lr, lg, lb, 0.98, br, bg, bb, 1) end
			if frame.routePanel then ColorBackdrop(frame.routePanel, cr, cg, cb, 0.98, br, bg, bb, 1) end
			for _, key in ipairs(CONTROL_KEYS) do
				if frame[key] then ColorBackdrop(frame[key], pr, pg, pb, nil, br, bg, bb, 1) end
			end

			ApplyFDJButtonControls(fdj, frame, true, r, g, b)
		else
			if frame.topStrip then frame.topStrip:SetColorTexture(0.14, 0.10, 0.055, 0.96) end
			if frame.topStripLine then frame.topStripLine:SetColorTexture(0.68, 0.52, 0.20, 0.65) end
			if frame.topStripBottomLine then frame.topStripBottomLine:SetColorTexture(0.68, 0.52, 0.20, 0.45) end
			if frame.headerPanel and frame.headerPanel.SetBackdropBorderColor then frame.headerPanel:SetBackdropBorderColor(0.52, 0.33, 0.11, 1) end
			if frame.leftPanel and frame.leftPanel.SetBackdropBorderColor then frame.leftPanel:SetBackdropBorderColor(0.39, 0.24, 0.08, 1) end
			if frame.rightPanel and frame.rightPanel.SetBackdropBorderColor then frame.rightPanel:SetBackdropBorderColor(0.42, 0.27, 0.10, 1) end
			ApplyFDJHome(fdj, frame, nil, nil, nil)
			if not (fdj.IsDarkMode and fdj.IsDarkMode()) then
				RestoreQuestInk()
				if frame.questParchment and frame.questParchment.SetDesaturated then frame.questParchment:SetDesaturated(false) end
			end

			if frame.dungeonMapPanel then ColorBackdrop(frame.dungeonMapPanel) end
			if frame.routePanel then ColorBackdrop(frame.routePanel) end
			for _, key in ipairs(CONTROL_KEYS) do
				if frame[key] then ColorBackdrop(frame[key]) end
			end

			ApplyFDJButtonControls(fdj, frame, false)
		end

		for _, name in ipairs(SCROLL_NAMES) do
			ApplyScrollBar(getglobal(name), enabled, r, g, b)
		end

		ApplyScrollBar(frame.routeStepScroll, enabled, r, g, b)
		if frame.favouritesWindow and frame.favouritesWindow.fdjScroll then
			ApplyScrollBar(frame.favouritesWindow.fdjScroll, enabled, r, g, b)
		end
	end

	local function ApplyFDJSubFrames()
		local r, g, b = DarkMode:GetTypeColor("addons")
		local enabled = r ~= nil and g ~= nil and b ~= nil
		local pr, pg, pb, br, bg, bb
		if enabled then
			pr, pg, pb = Shade(r, g, b, 0.16, 0.030)
			br, bg, bb = Shade(r, g, b, 0.55, 0.160)
		end

		local lf = getglobal("ForeverDungeonJournalLootFilter")
		if lf and not DarkMode:IsForbidden(lf) then
			ColorBackdrop(lf, pr, pg, pb, nil, br, bg, bb, 1)
			for _, holderKey in ipairs({"armor", "weapon", "resist", "schoolArrow", "wskillArrow"}) do
				local holder = lf[holderKey]
				if holder then ColorLootFilterMenu(holder.menu, pr, pg, pb, br, bg, bb) end
			end

			for _, boxName in ipairs({"ForeverDungeonJournalLootFilterMinLevel", "ForeverDungeonJournalLootFilterMaxLevel"}) do
				local box = getglobal(boxName)
				if box and not DarkMode:IsForbidden(box) and not state.hooked[box] then
					state.hooked[box] = true
					DarkMode:FindTextures(box, "addons")
				end
			end
		end

		local mainFrame = getglobal("ForeverDungeonJournalFrame")
		if mainFrame and not DarkMode:IsForbidden(mainFrame) and mainFrame.bugReportWindow then
			ColorBackdrop(mainFrame.bugReportWindow, pr, pg, pb, nil, br, bg, bb, 1)
		end

		for _, name in ipairs(SUBFRAME_NAMES) do
			local sub = getglobal(name)
			if sub and not DarkMode:IsForbidden(sub) then
				ColorBackdrop(sub, pr, pg, pb, nil, br, bg, bb, 1)
				if sub.fdjNine and not DarkMode:IsForbidden(sub.fdjNine) and not state.hooked[sub.fdjNine] then
					state.hooked[sub.fdjNine] = true
					DarkMode:FindTextures(sub.fdjNine, "addons")
				end
			end
		end

		local notice = getglobal("ForeverDungeonJournalNotice")
		if notice and not DarkMode:IsForbidden(notice) then
			SetOuterBorder(notice, enabled, r, g, b)
		end

		for _, name in ipairs(SCROLL_NAMES) do
			ApplyScrollBar(getglobal(name), enabled, r, g, b)
		end

		if mainFrame and not DarkMode:IsForbidden(mainFrame) and mainFrame.favouritesWindow and mainFrame.favouritesWindow.fdjScroll then
			ApplyScrollBar(mainFrame.favouritesWindow.fdjScroll, enabled, r, g, b)
		end
	end

	local function InstallFDJHooks(fdj)
		if state.hooked[fdj] then return end
		state.hooked[fdj] = true
		SnapshotThemes(fdj)
		if type(fdj.SetDarkMode) == "function" then
			local origSetDarkMode = fdj.SetDarkMode
			fdj.SetDarkMode = function(...)
				if state.applied and not (fdj.IsDarkMode and fdj.IsDarkMode()) then RestoreThemes(fdj) end
				origSetDarkMode(...)
				if not (fdj.IsDarkMode and fdj.IsDarkMode()) then SnapshotThemes(fdj) end
			end
		end

		if type(fdj.DarkModeThemes) == "function" then
			hooksecurefunc(fdj, "DarkModeThemes", function()
				if state.retheming or not IsDBReady() then return end
				local r, g, b = DarkMode:GetTypeColor("addons")
				if r ~= nil and g ~= nil and b ~= nil then ApplyThemes(fdj, r, g, b) end
			end)
		end

		if type(fdj.ApplyDarkMode) == "function" then
			hooksecurefunc(fdj, "ApplyDarkMode", function(frame)
				if state.retheming or not IsDBReady() then return end
				if state.applied or DarkMode:GetTypeColor("addons") ~= nil then ApplyFDJMainFrame(fdj, frame) end
			end)
		end

		if type(fdj.ApplyDarkHome) == "function" then
			hooksecurefunc(fdj, "ApplyDarkHome", function(frame)
				if state.retheming or not IsDBReady() then return end
				if state.applied or DarkMode:GetTypeColor("addons") ~= nil then ApplyFDJHome(fdj, frame) end
			end)
		end

		for _, fnName in ipairs({"ToggleLootFilterWindow", "ShowLootFilterResults", "ToggleFavouritesWindow", "ToggleBugReportWindow", "ToggleRunLog", "RefreshRunLog", "ToggleSettingsPanel", "ShowExportDialog", "ShowUpdateNotice"}) do
			if type(fdj[fnName]) == "function" then
				hooksecurefunc(fdj, fnName, function()
					if not IsDBReady() then return end
					ApplyFDJSubFrames()
					DarkMode:UpdateWindowButtons()
				end)
			end
		end

		if type(fdj.UpdateEditModeButton) == "function" then
			hooksecurefunc(fdj, "UpdateEditModeButton", function()
				if not IsDBReady() then return end
				local r, g, b = DarkMode:GetTypeColor("addons")
				local frame = getglobal("ForeverDungeonJournalFrame")
				if r ~= nil and g ~= nil and b ~= nil and frame and frame.hideDungeonsButton then
					local btnR, btnG, btnB = Shade(r, g, b, 0.24, 0.105)
					local bbr, bbg, bbb = Shade(r, g, b, 0.55, 0.240)
					ColorBackdrop(frame.hideDungeonsButton, btnR, btnG, btnB, nil, bbr, bbg, bbb, 1)
				end
			end)
		end

		if type(fdj.UpdateRPGHeader) == "function" then
			hooksecurefunc(fdj, "UpdateRPGHeader", function(frame)
				if not IsDBReady() then return end
				local r, g, b = DarkMode:GetTypeColor("addons")
				local target = frame or getglobal("ForeverDungeonJournalFrame")
				if r ~= nil and g ~= nil and b ~= nil and target and target.rpgModeButton then
					local btnR, btnG, btnB = Shade(r, g, b, 0.24, 0.105)
					local bbr, bbg, bbb = Shade(r, g, b, 0.55, 0.240)
					ColorBackdrop(target.rpgModeButton, btnR, btnG, btnB, nil, bbr, bbg, bbb, 1)
				end
			end)
		end

		if type(fdj.SetQuestShareButtonVisual) == "function" then
			hooksecurefunc(fdj, "SetQuestShareButtonVisual", function(btn)
				if not IsDBReady() then return end
				local r, g, b = DarkMode:GetTypeColor("addons")
				if r ~= nil and g ~= nil and b ~= nil and btn then
					local btnR, btnG, btnB = Shade(r, g, b, 0.24, 0.105)
					local bbr, bbg, bbb = Shade(r, g, b, 0.55, 0.240)
					ApplyQuestShareButton(fdj, btn, true, btnR, btnG, btnB, bbr, bbg, bbb)
				end
			end)
		end

		if type(fdj.UpdateRunTracker) == "function" then
			hooksecurefunc(fdj, "UpdateRunTracker", function()
				if not IsDBReady() then return end
				local tracker = getglobal("ForeverDungeonJournalRunTracker")
				if tracker and not state.origBackdrops[tracker] then
					ApplyFDJSubFrames()
					DarkMode:UpdateWindowButtons()
				end
			end)
		end
	end

	function DarkMode:UpdateForeverDungeonJournal()
		local fdj = getglobal("ForeverDungeonJournal_NS")
		if type(fdj) ~= "table" then return end
		InstallFDJHooks(fdj)
		if not IsDBReady() then return end
		local r, g, b = DarkMode:GetTypeColor("addons")
		local frame = getglobal("ForeverDungeonJournalFrame")
		if r ~= nil and g ~= nil and b ~= nil then
			state.applied = true
			ApplyThemes(fdj, r, g, b)
			state.retheming = true
			if type(fdj.RefreshLook) == "function" then pcall(fdj.RefreshLook) end
			state.retheming = false
			if frame then ApplyFDJMainFrame(fdj, frame) end
			ApplyFDJSubFrames()
		elseif state.applied then
			state.applied = false
			state.retheming = true
			if fdj.IsDarkMode and fdj.IsDarkMode() then
				if type(fdj.DarkModeRetheme) == "function" then pcall(fdj.DarkModeRetheme) end
			else
				RestoreThemes(fdj)
				if type(fdj.RefreshLook) == "function" then pcall(fdj.RefreshLook) end
			end

			state.retheming = false
			if frame then ApplyFDJMainFrame(fdj, frame) end
			ApplyFDJSubFrames()
		end
	end

	function DarkMode:SetupForeverDungeonJournal()
		DarkMode:UpdateForeverDungeonJournal()
	end
end

function DarkMode:ColorDamageMeterWindow(window)
	if not window or DarkMode:IsForbidden(window) then return end
	dmDamageMeter.windows[window] = true
	if window.Header then DarkMode:UpdateColor(window.Header, "ui") end

	local typeDropdown = window.DamageMeterTypeDropdown
	if typeDropdown and not DarkMode:IsForbidden(typeDropdown) then
		dmDamageMeter.dropdowns[typeDropdown] = true
		if typeDropdown.Arrow then
			DarkMode:UpdateColor(typeDropdown.Arrow, "ui")
			AddDamageMeterButtonIconOverlay(typeDropdown, typeDropdown.Arrow, 0.27, 0.27, 0.31, 0.39, false)
		end
	end

	local sessionDropdown = window.SessionDropdown
	if sessionDropdown and not DarkMode:IsForbidden(sessionDropdown) then
		dmDamageMeter.dropdowns[sessionDropdown] = true
		if sessionDropdown.Background then DarkMode:UpdateColor(sessionDropdown.Background, "ui") end
	end

	local settingsDropdown = window.SettingsDropdown
	if settingsDropdown and not DarkMode:IsForbidden(settingsDropdown) then
		dmDamageMeter.dropdowns[settingsDropdown] = true
		if settingsDropdown.Icon then
			DarkMode:UpdateColor(settingsDropdown.Icon, "ui")
			AddDamageMeterButtonIconOverlay(settingsDropdown, settingsDropdown.Icon, 0.21, 0.21, 0.13, 0.31, true)
		end
	end

	if window.MinimizeButton then ColorDamageMeterMinimizeButton(window.MinimizeButton) end

	local container = window.MinimizeContainer
	if container and not DarkMode:IsForbidden(container) then
		if container.Background then ColorDamageMeterBackground(container.Background) end
		if container.LocalPlayerEntry then DarkMode:ColorDamageMeterEntry(container.LocalPlayerEntry) end
		if container.ScrollBox then HookDamageMeterScrollBox(container.ScrollBox) end
		if container.ScrollBar then ColorDamageMeterScrollBar(container.ScrollBar) end
		if container.ResizeButton then ColorDamageMeterResizeButton(container.ResizeButton) end

		local sourceWindow = container.SourceWindow
		if sourceWindow and not DarkMode:IsForbidden(sourceWindow) then
			if sourceWindow.Background then ColorDamageMeterBackground(sourceWindow.Background) end
			if sourceWindow.ScrollBox then HookDamageMeterScrollBox(sourceWindow.ScrollBox) end
			if sourceWindow.ScrollBar then ColorDamageMeterScrollBar(sourceWindow.ScrollBar) end
			if sourceWindow.ResizeButton then ColorDamageMeterResizeButton(sourceWindow.ResizeButton) end
			if sourceWindow.CloseButton and sourceWindow.CloseButton.Border then DarkMode:UpdateColor(sourceWindow.CloseButton.Border, "ui") end
		end
	end
end

function DarkMode:UpdateDamageMeter()
	local uiEnabled = DarkMode:GetTypeColor("ui") ~= nil
	for _, icon in pairs(dmDamageMeter.overlays) do
		if not DarkMode:IsForbidden(icon) and icon.SetShown then icon:SetShown(uiEnabled) end
	end

	for button in pairs(dmDamageMeter.minimizeButtons) do
		ColorDamageMeterMinimizeButton(button)
	end

	for window in pairs(dmDamageMeter.windows) do
		if not DarkMode:IsForbidden(window) then
			if window.MinimizeButton then ColorDamageMeterMinimizeButton(window.MinimizeButton) end
			local container = window.MinimizeContainer
			if container and not DarkMode:IsForbidden(container) then
				if container.Background then ColorDamageMeterBackground(container.Background) end
				if container.LocalPlayerEntry then DarkMode:ColorDamageMeterEntry(container.LocalPlayerEntry) end
				if container.ScrollBox and container.ScrollBox.ForEachFrame then
					container.ScrollBox:ForEachFrame(function(frame) DarkMode:ColorDamageMeterEntry(frame) end)
				end

				local sourceWindow = container.SourceWindow
				if sourceWindow and not DarkMode:IsForbidden(sourceWindow) and sourceWindow.ScrollBox and sourceWindow.ScrollBox.ForEachFrame then
					sourceWindow.ScrollBox:ForEachFrame(function(frame) DarkMode:ColorDamageMeterEntry(frame) end)
				end
			end
		end
	end

	local tmFrame = getglobal("TMFrame")
	if tmFrame and not DarkMode:IsForbidden(tmFrame) then
		if not dmDamageMeter.threatFrames[tmFrame] then
			DarkMode:ColorThreatMeterWindow(tmFrame)
		else
			DarkMode:ColorThreatMeterRows(tmFrame)
			local menu = getglobal("ThreatMeterDamageMeterMenu")
			if menu then ColorThreatMeterMenuFrame(menu) end
		end
	end

	if Menu and Menu.GetManager then
		local manager = Menu.GetManager()
		local openMenu = manager and manager.GetOpenMenu and manager:GetOpenMenu()
		if openMenu and IsDamageMeterMenu(openMenu) then DarkMode:ColorDamageMeterMenu(openMenu) end
	end
end

function DarkMode:SetupDamageMeter()
	local dm = getglobal("DamageMeter")
	local found = dm ~= nil and not DarkMode:IsForbidden(dm)
	if found then
		if not dmDamageMeter.hooked[dm] and type(dm.SetupSessionWindow) == "function" then
			dmDamageMeter.hooked[dm] = true
			hooksecurefunc(dm, "SetupSessionWindow", function(owner, windowDataIndex)
				local window = (owner.GetSessionWindow and owner:GetSessionWindow(windowDataIndex)) or getglobal("DamageMeterSessionWindow" .. tostring(windowDataIndex))
				if window then DarkMode:ColorDamageMeterWindow(window) end
			end)
		end

		if type(dm.ForEachSessionWindow) == "function" then
			dm:ForEachSessionWindow(function(window)
				DarkMode:ColorDamageMeterWindow(window)
			end)
		end
	end

	for i = 1, 10 do
		local window = getglobal("DamageMeterSessionWindow" .. i)
		if window then
			found = true
			DarkMode:ColorDamageMeterWindow(window)
		end
	end

	if found then EnsureDamageMeterMenuHook() end
	DarkMode:SetupThreatMeter()
end

local function ColorBagThreeSliceBorder(border)
	if not border or DarkMode:IsForbidden(border) then return end
	for _, key in ipairs({"Left", "Middle", "Right"}) do
		local tex = border[key]
		if tex and not DarkMode:IsForbidden(tex) and not DMTextures["frames"][tex] then DarkMode:UpdateColor(tex, "frames") end
	end
end

function DarkMode:ColorBagItemButton(itemButton)
	if not itemButton or DarkMode:IsForbidden(itemButton) then return end
	if not dmBagContainers.hookedButtons[itemButton] then
		dmBagContainers.hookedButtons[itemButton] = true
		if type(itemButton.SyncAppearanceWithHasItem) == "function" then
			hooksecurefunc(itemButton, "SyncAppearanceWithHasItem", function(sel)
				DarkMode:ColorBagItemButton(sel)
			end)
		end
	end

	local normal = itemButton.NormalTexture or (itemButton.GetNormalTexture and itemButton:GetNormalTexture())
	if normal and not DarkMode:IsForbidden(normal) and not DMTextures["frames"][normal] then DarkMode:UpdateColor(normal, "frames") end

	if type(itemButton.HasItem) ~= "function" then return end
	local icon = itemButton.icon or itemButton.Icon
	local emptyIcon = itemButton.EmptyBagIcon
	if not itemButton:HasItem() then
		local r, g, b = DarkMode:GetTypeColor("frames")
		if r ~= nil and g ~= nil and b ~= nil then
			if icon and not DarkMode:IsForbidden(icon) then
				dmBagContainers.emptySlotIcons[icon] = true
				DarkMode:SetTextureDesaturation(icon, "grayscale", DarkMode:IsEnabled("DESATURATE", true))
				DarkMode:SetVertexColor(icon, DarkMode:MClamp(r + 0.3, 0, 1), DarkMode:MClamp(g + 0.3, 0, 1), DarkMode:MClamp(b + 0.3, 0, 1))
			end

			if emptyIcon and not DarkMode:IsForbidden(emptyIcon) then
				local _, _, _, ea = emptyIcon:GetVertexColor()
				dmBagContainers.emptyBagIcons[emptyIcon] = true
				DarkMode:SetVertexColor(emptyIcon, r, g, b, ea)
			end
		else
			if icon and dmBagContainers.emptySlotIcons[icon] and not DarkMode:IsForbidden(icon) then
				dmBagContainers.emptySlotIcons[icon] = nil
				DarkMode:SetTextureDesaturation(icon, "grayscale", false)
				DarkMode:SetVertexColor(icon, 1, 1, 1)
			end

			if emptyIcon and dmBagContainers.emptyBagIcons[emptyIcon] and not DarkMode:IsForbidden(emptyIcon) then
				dmBagContainers.emptyBagIcons[emptyIcon] = nil
				if EMPTY_BAG_SLOT_EFFECT_COLOR and EMPTY_BAG_SLOT_EFFECT_COLOR.GetRGBA then
					DarkMode:SetVertexColor(emptyIcon, EMPTY_BAG_SLOT_EFFECT_COLOR:GetRGBA())
				else
					local _, _, _, ea = emptyIcon:GetVertexColor()
					DarkMode:SetVertexColor(emptyIcon, 1, 1, 1, ea)
				end
			end
		end
	else
		if icon and dmBagContainers.emptySlotIcons[icon] and not DarkMode:IsForbidden(icon) then
			dmBagContainers.emptySlotIcons[icon] = nil
			DarkMode:SetTextureDesaturation(icon, "grayscale", false)
			DarkMode:SetVertexColor(icon, 1, 1, 1)
		end

		if emptyIcon and dmBagContainers.emptyBagIcons[emptyIcon] and not DarkMode:IsForbidden(emptyIcon) then
			dmBagContainers.emptyBagIcons[emptyIcon] = nil
			local _, _, _, ea = emptyIcon:GetVertexColor()
			DarkMode:SetVertexColor(emptyIcon, 1, 1, 1, ea)
		end
	end
end

function DarkMode:ColorBagContainerItems(container)
	if not container or DarkMode:IsForbidden(container) then return end
	if type(container.EnumerateValidItems) == "function" then
		for _, itemButton in container:EnumerateValidItems() do
			DarkMode:ColorBagItemButton(itemButton)
		end
	elseif type(container.Items) == "table" then
		for i = 1, #container.Items do
			DarkMode:ColorBagItemButton(container.Items[i])
		end
	end
end

function DarkMode:ColorBagContainer(container)
	if not container or DarkMode:IsForbidden(container) then return end
	if not dmBagContainers.containers[container] then
		dmBagContainers.containers[container] = true
		for _, fnName in ipairs({"UpdateItemSlots", "UpdateItems", "UpdateCooldowns"}) do
			if type(container[fnName]) == "function" then
				hooksecurefunc(container, fnName, function(sel)
					DarkMode:ColorBagContainerItems(sel)
				end)
			end
		end
	end

	DarkMode:ColorBagContainerItems(container)
end

function DarkMode:UpdateBagContainers()
	for container in pairs(dmBagContainers.containers) do
		if not DarkMode:IsForbidden(container) then DarkMode:ColorBagContainerItems(container) end
	end

	local searchBox = getglobal("BagItemSearchBox")
	if searchBox then ColorBagThreeSliceBorder(searchBox) end
end

function DarkMode:SetupBagContainers()
	local combined = getglobal("ContainerFrameCombinedBags")
	if combined then DarkMode:ColorBagContainer(combined) end
	for i = 1, 13 do
		local container = getglobal("ContainerFrame" .. i)
		if container then DarkMode:ColorBagContainer(container) end
	end

	local searchBox = getglobal("BagItemSearchBox")
	if searchBox then ColorBagThreeSliceBorder(searchBox) end
end

local function SetTradeInsetBgAlpha(frameName, alpha)
	local inset = getglobal(frameName)
	local bg = inset and not DarkMode:IsForbidden(inset) and inset.Bg
	if bg and not DarkMode:IsForbidden(bg) and bg.SetAlpha then bg:SetAlpha(alpha) end
end

function DarkMode:ColorTradeFrame()
	local tradeFrame = getglobal("TradeFrame")
	if not tradeFrame or DarkMode:IsForbidden(tradeFrame) then return end
	local r, g, b = DarkMode:GetTypeColor("frames")
	local enabled = r ~= nil and g ~= nil and b ~= nil
	local recipientBg = getglobal("TradeRecipientBG")
	if recipientBg and not DarkMode:IsForbidden(recipientBg) and recipientBg.SetShown then recipientBg:SetShown(not enabled) end
	SetTradeInsetBgAlpha("TradeRecipientItemsInset", enabled and 1 or 0.1)
	SetTradeInsetBgAlpha("TradeRecipientMoneyInset", enabled and 1 or 0)
	SetTradeInsetBgAlpha("TradeRecipientEnchantInset", enabled and 1 or 0.1)
end

function DarkMode:SetupTradeFrame()
	local tradeFrame = getglobal("TradeFrame")
	if not tradeFrame or DarkMode:IsForbidden(tradeFrame) then return end
	if not DarkMode.dmTradeFrameHooked then
		DarkMode.dmTradeFrameHooked = true
		if tradeFrame.HookScript then
			tradeFrame:HookScript("OnShow", function()
				DarkMode:ColorTradeFrame()
			end)
		end
	end

	DarkMode:ColorTradeFrame()
end

function DarkMode:SetupLossOfControlBorder()
	local frame = getglobal("LossOfControlFrame")
	if not frame or not frame.Icon then return end
	DarkMode:ColorAuraButton(frame)
end

if TargetFrame_UpdateBuffAnchor then
	hooksecurefunc("TargetFrame_UpdateBuffAnchor", function(self, button, index)
		if type(button) == "string" then button = _G[button .. index] end
		DarkMode:ColorAuraButton(button)
	end)
end

local coloredNameplates = setmetatable({}, {__mode = "k"})
local dmBBPHooked = setmetatable({}, {__mode = "k"})

local function ColorBBPTriBorder(border)
	if not border or DarkMode:IsForbidden(border) then return end
	for _, key in ipairs({"left", "center", "right"}) do
		local tex = border[key]
		if tex and not DarkMode:IsForbidden(tex) and not DMTextures["np"][tex] then DarkMode:UpdateColor(tex, "np") end
	end
end

local function ColorBBPBorderParts(parts)
	if type(parts) ~= "table" then return end
	for i = 1, #parts do
		local tex = parts[i]
		if tex and not DarkMode:IsForbidden(tex) and not DMTextures["np"][tex] then DarkMode:UpdateColor(tex, "np") end
	end
end

function DarkMode:ColorBBPNameplateBorders(unitFrame)
	if not unitFrame or DarkMode:IsForbidden(unitFrame) then return end
	local bbpData = unitFrame.BetterBlizzPlates
	if bbpData and bbpData.bbpBorder then ColorBBPTriBorder(bbpData.bbpBorder) end

	local hbc = unitFrame.HealthBarsContainer
	local healthBar = (hbc and hbc.healthBar) or unitFrame.healthBar
	if healthBar and not DarkMode:IsForbidden(healthBar) and type(healthBar.bbpBorderSlices) == "table" then
		for i = 1, #healthBar.bbpBorderSlices do
			local slice = healthBar.bbpBorderSlices[i]
			if slice and slice.key == "bgTexture" then ColorBBPBorderParts(slice.parts) end
		end
	end

	local castBar = unitFrame.castBar or (unitFrame.CastBarsContainer and unitFrame.CastBarsContainer.castBar)
	if castBar and not DarkMode:IsForbidden(castBar) then
		if castBar.bbpBorderSlice then ColorBBPBorderParts(castBar.bbpBorderSlice.parts) end
		if castBar.bbpCastBorder then ColorBBPTriBorder(castBar.bbpCastBorder) end
		if castBar.bbpCastUninterruptibleBorder then ColorBBPTriBorder(castBar.bbpCastUninterruptibleBorder) end
	end
end

function DarkMode:SetupBBPNameplateHooks()
	local bbp = getglobal("BBP")
	if not bbp or type(bbp) ~= "table" or dmBBPHooked[bbp] then return end
	dmBBPHooked[bbp] = true
	local function onBBPFrame(frame)
		if DarkMode:DMGV("COLORMODENP", 1) == DarkMode:GetColorModeID("Off") then return end
		DarkMode:ColorBBPNameplateBorders(frame)
	end

	for _, fnName in ipairs({"UpdateBlizzardLevelFrame", "FitMidnightBorder", "UpdateCastbarBorder", "CreateBetterClassicCastbarBorders", "ColorNameplateBorder"}) do
		if type(bbp[fnName]) == "function" then hooksecurefunc(bbp, fnName, onBBPFrame) end
	end

	DarkMode:ColorNameplates()
end

local npf = CreateFrame("FRAME")
npf:RegisterEvent("NAME_PLATE_UNIT_ADDED")
function DarkMode:ColorNameplate(plateOrUnit)
	if plateOrUnit == nil or DarkMode:IsSecret(plateOrUnit) then return false end
	local plate = nil
	if type(plateOrUnit) == "table" or type(plateOrUnit) == "userdata" then
		plate = plateOrUnit
	elseif type(plateOrUnit) == "string" then
		if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
			plate = C_NamePlate.GetNamePlateForUnit(plateOrUnit)
		else
			local id = string.match(plateOrUnit, "^nameplate(%d+)$") or plateOrUnit
			plate = _G["NamePlate" .. id]
		end
	elseif type(plateOrUnit) == "number" then
		plate = _G["NamePlate" .. plateOrUnit]
	end

	if not plate or DarkMode:IsForbidden(plate) then return false end
	local unitFrame = plate.UnitFrame
	if not unitFrame or DarkMode:IsForbidden(unitFrame) then return false end
	local levelDiff = unitFrame.PlayerLevelDiffFrame and unitFrame.PlayerLevelDiffFrame.playerLevelDiffIcon
	if coloredNameplates[unitFrame] then
		if levelDiff and levelDiff.SetVertexColor and not DMTextures["np"][levelDiff] then DarkMode:UpdateColor(levelDiff, "np") end
		DarkMode:ColorBBPNameplateBorders(unitFrame)
		return true
	end

	if levelDiff then DarkMode:FindTextures(levelDiff, "np") end
	local hbc = unitFrame.HealthBarsContainer
	if hbc and hbc.border then
		coloredNameplates[unitFrame] = true
		DarkMode:FindTextures(hbc.border, "np")
	elseif hbc and hbc.healthBar and hbc.healthBar.bgTexture then
		coloredNameplates[unitFrame] = true
		DarkMode:FindTextures(hbc.healthBar.bgTexture, "np")
		if unitFrame.CastBarsContainer and unitFrame.CastBarsContainer.castBar and unitFrame.CastBarsContainer.castBar.Background then DarkMode:FindTextures(unitFrame.CastBarsContainer.castBar.Background, "np") end
	elseif hbc then
		coloredNameplates[unitFrame] = true
		DarkMode:FindTextures(hbc, "np")
	elseif unitFrame.healthBar then
		coloredNameplates[unitFrame] = true
		if unitFrame.healthBar.border then DarkMode:FindTextures(unitFrame.healthBar.border, "np") end
		if unitFrame.CastBar then
			if unitFrame.CastBar.Border then DarkMode:FindTextures(unitFrame.CastBar.Border, "np") end
			if unitFrame.CastBar.BorderShield then DarkMode:FindTextures(unitFrame.CastBar.BorderShield, "np") end
		end
	end

	if coloredNameplates[unitFrame] and unitFrame.castBar and unitFrame.castBar.border then DarkMode:FindTextures(unitFrame.castBar.border, "np") end
	DarkMode:ColorBBPNameplateBorders(unitFrame)
	return coloredNameplates[unitFrame] == true
end

function DarkMode:ColorNameplates()
	if DarkMode:DMGV("COLORMODENP", 1) == DarkMode:GetColorModeID("Off") then return end
	if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		DarkMode:ColorNameplate(plate)
	end
end

npf:SetScript("OnEvent", function(self, event, name, ...)
	if DarkMode:DMGV("COLORMODENP", 1) == DarkMode:GetColorModeID("Off") then return end
	if DarkMode:ColorNameplate(name) then return end
	local delays = {0, 0.16, 0.31}
	local retry
	retry = function(step)
		DarkMode:After(delays[step], function()
			DarkMode:Debug(5, "NAME_PLATE_UNIT_ADDED " .. (step - 1))
			if not DarkMode:ColorNameplate(name) and delays[step + 1] then retry(step + 1) end
		end, "NAME_PLATE_UNIT_ADDED " .. (step - 1))
	end

	retry(1)
end)

function DarkMode:InitQuestBackgrounds()
	local panels = {}
	local function updatePanel(panel)
		local name = panels[panel]
		if not name then return end
		for _, key in ipairs({"Bg", "MaterialTopLeft", "MaterialTopRight", "MaterialBotLeft", "MaterialBotRight", "SealMaterialBG"}) do
			local texture = panel[key] or _G[name .. key]
			if texture and texture:GetTexture() then
				if texture.dmLockType == "questbackground" then
					DarkMode:UpdateColor(texture, "questbackground")
				else
					texture.dmQuestBackgroundColor = {texture:GetVertexColor()}
					DarkMode:LockColorType(texture, "questbackground")
				end
			end
		end
	end

	for _, name in ipairs({"QuestFrameDetailPanel", "QuestFrameGreetingPanel", "QuestFrameProgressPanel", "QuestFrameRewardPanel"}) do
		local panel = _G[name]
		if panel then
			panels[panel] = name
			panel:HookScript("OnShow", updatePanel)
			updatePanel(panel)
		end
	end

	if QuestFrame_SetMaterial then hooksecurefunc("QuestFrame_SetMaterial", updatePanel) end
end

function DarkMode:InitQuestFrameGreetingPanel()
	local frame = DarkMode:GetFrameByName("QuestFrameGreetingPanel")
	function DarkMode:UpdateQuestFrameGreetingPanel()
		DarkMode:FindTextsByName("QuestFrameGreetingPanel")
	end

	if frame then
		frame:HookScript("OnShow", function(sel, ...)
			DarkMode:After(questDelay, function()
				DarkMode:Debug(5, "InitQuestFrameGreetingPanel 1")
				DarkMode:UpdateQuestFrameGreetingPanel()
			end, "InitQuestFrameGreetingPanel 1")
		end)

		if QuestFrame.OnEvent then
			hooksecurefunc(QuestFrame, "OnEvent", function()
				DarkMode:After(questDelay, function()
					DarkMode:Debug(5, "InitQuestFrameGreetingPanel 2")
					DarkMode:UpdateQuestFrameGreetingPanel()
				end, "InitQuestFrameGreetingPanel 2")
			end)
		end
	end
end

function DarkMode:InitSlash()
	DarkMode:AddSlash("dm", DarkMode.ToggleSettings)
	DarkMode:AddSlash("dark", DarkMode.ToggleSettings)
	DarkMode:AddSlash("darkmode", DarkMode.ToggleSettings)
	DarkMode:AddSlashAlias("rl", "reload")
	DarkMode:AddSlashAlias("rel", "reload")
end

local AuraFrames = {}
local TargetBuffs = {}
local FocusBuffs = {}
local BuffFrameBuffs = {}
local BAGS = {"MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "DominosKeyRingButton", "KeyRingButton", "CharacterReagentBag0Slot"}
function DarkMode:AddClassicBagBorders()
	for i, v in pairs(BAGS) do
		local bagF = _G[v]
		local NT = _G[v .. "NormalTexture"]
		if bagF then
			local sw, sh = bagF:GetSize()
			if NT and NT.scalesetup == nil then
				NT.scalesetup = true
				if NT:GetTexture() == 130841 then
					local scale = 1.66
					NT:SetSize(sw * scale, sh * scale)
				end
			end

			local scale = 1.1
			if v == "KeyRingButton" then scale = 1 end
			if false then scale = 1.18 end
			DarkMode:AddActionButtonBorder(bagF, bagF, v, sw * scale, sh * scale, 0, 0, "bags", nil, false)
			if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
			if MSQ and bagF and v ~= "BagToggle" then
				if bagF.__MSQ_Mask then DarkMode:UpdateColor(bagF.__MSQ_Mask, "bags") end
				if bagF.__MSQ_Normal then DarkMode:UpdateColor(bagF.__MSQ_Normal, "bags") end
				if bagF.__MSQ_NewNormal then DarkMode:UpdateColor(bagF.__MSQ_NewNormal, "bags") end
			end
		end
	end
end
DarkMode:After(4, function()
	DarkMode:Debug(3, "startSearch 1")
	DarkMode:AddonsSearch("startSearch 1")
end, "startSearch 1")

DarkMode:After(8, function()
	DarkMode:Debug(3, "startSearch 2")
	DarkMode:AddonsSearch("startSearch 2")
end, "startSearch 2")

function DarkMode:IsClassicUIForever()
	return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ClassicUIForever") or false
end

function DarkMode:IsClassicUIChrome(texture)
	if texture == nil or texture.GetTexture == nil or texture.SetText then return false end
	local files = DarkMode:GetClassicUIChromeFiles()
	if texture.GetAtlas then
		local okAtlas, atlas = pcall(texture.GetAtlas, texture)
		if okAtlas and type(atlas) == "string" and not DarkMode:IsSecret(atlas) and files[atlas:lower()] then return true end
	end

	for _, getter in ipairs({"GetTextureFilePath", "GetTexture", "GetTextureFileID"}) do
		if texture[getter] then
			local ok, value = pcall(texture[getter], texture)
			if ok and value ~= nil and not DarkMode:IsSecret(value) then
				if type(value) == "number" and files[value] then return true end
				if type(value) == "string" then
					local base = value:match("([^\\/]+)$")
					if base and files[base:gsub("%.%a+$", ""):lower()] then return true end
				end
			end
		end
	end
	return false
end

function DarkMode:ColorBackdropEdges(frame)
	if frame.backdropInfo == nil or frame.backdropInfo.edgeFile == nil then return end
	for _, key in ipairs(DarkMode:GetDMRepeatingFrames2()) do
		if frame[key] then DarkMode:UpdateColor(frame[key], "frames") end
	end
end

function DarkMode:IsClassicUIRing(frame)
	if frame.GetName == nil or frame:GetName() ~= nil or frame.GetSize == nil then return false end
	local w, h = frame:GetSize()
	if type(w) ~= "number" or type(h) ~= "number" or DarkMode:IsSecret(w) or DarkMode:IsSecret(h) then return false end
	local size = DarkMode:GetClassicUIRingSize()
	return math.abs(w - size[1]) < 0.5 and math.abs(h - size[2]) < 0.5
end

function DarkMode:ColorClassicUITab(tab, typ)
	if type(tab) ~= "table" or DarkMode:IsForbidden(tab) or not rawget(tab, "fcuiTab") or tab.GetRegions == nil then return end
	DarkMode:ForeachRegions(tab, function(region) if region.IsObjectType and region:IsObjectType("Texture") and region:GetDrawLayer() ~= "HIGHLIGHT" then DarkMode:UpdateColor(region, typ or "frames") end end, "ClassicUITab")
end

function DarkMode:ColorClassicUIChrome(frame, typ, depth)
	depth = depth or 0
	if frame == nil or depth > 10 or DarkMode:IsForbidden(frame) then return end
	DarkMode:ColorBackdropEdges(frame)
	local own = rawget(frame, "fcui")
	if type(own) == "table" then
		for _, key in ipairs(DarkMode:GetClassicUIOwnKeys()) do
			local tex = own[key]
			if type(tex) == "table" and tex.SetVertexColor and tex.GetObjectType and tex:GetObjectType() == "Texture" then DarkMode:UpdateColor(tex, typ) end
		end
	end

	local column = rawget(frame, "fcuiColumn") or rawget(frame, "fcuiTrackArt")
	local ring = DarkMode:IsClassicUIRing(frame)
	if rawget(frame, "fcuiTab") then DarkMode:ColorClassicUITab(frame, typ) end
	if frame.GetRegions then DarkMode:ForeachRegions(frame, function(region) if DarkMode:IsClassicUIChrome(region) or (region.IsObjectType and region:IsObjectType("Texture") and (ring or (column and region:GetDrawLayer() == "BACKGROUND"))) then DarkMode:UpdateColor(region, typ) end end, "ClassicUIChrome") end
	if frame.GetChildren then DarkMode:ForeachChildren(frame, function(child) DarkMode:ColorClassicUIChrome(child, typ, depth + 1) end, "ClassicUIChrome") end
end

function DarkMode:ColorClassicUIQuestText(detailChild)
	if DarkMode:DMGV("COLORMODEF", 1) ~= DarkMode:GetColorModeID("Off") then DarkMode:FindTexts(detailChild, "ForeverClassicUIQuestLog") end
end

function DarkMode:ColorClassicUIRegions(frame, typ, layer)
	if type(frame) ~= "table" or frame.GetRegions == nil or DarkMode:IsForbidden(frame) then return end
	DarkMode:ForeachRegions(frame, function(region)
		if region.IsObjectType and region:IsObjectType("Texture") then
			local drawLayer = region:GetDrawLayer()
			if drawLayer ~= "HIGHLIGHT" and (layer == nil or drawLayer == layer) then DarkMode:UpdateColor(region, typ) end
		end
	end, "ClassicUIRegions")
end

function DarkMode:ColorClassicUINamedChrome(rootName, typ)
	for _, name in ipairs(DarkMode:GetClassicUINamedChrome(rootName) or {}) do
		DarkMode:FindTexturesByName(name, typ)
		local obj = DarkMode:GetFrameByName(name)
		if type(obj) == "table" and type(rawget(obj, "SetSelected")) == "function" and not obj.dm_classicui_selected then
			obj.dm_classicui_selected = true
			hooksecurefunc(obj, "SetSelected", function(sel) DarkMode:After(0.05, function() DarkMode:FindTextures(sel, typ) end, "ClassicUITab") end)
		end
	end

	for _, name in ipairs(DarkMode:GetClassicUIParentChrome(rootName) or {}) do
		local obj = DarkMode:GetFrameByName(name)
		if obj and obj.GetParent then DarkMode:ColorClassicUIRegions(obj:GetParent(), typ) end
	end

	local root = _G[rootName]
	for field, mode in pairs(DarkMode:GetClassicUITabLists(rootName) or {}) do
		local tabs = root and rawget(root, field)
		if type(tabs) == "table" then
			for _, tab in pairs(tabs) do
				if mode == "background" then
					DarkMode:ColorClassicUIRegions(tab, typ, "BACKGROUND")
				elseif mode == "states" then
					for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture"}) do
						local tex = tab[getter] and tab[getter](tab)
						if tex then DarkMode:UpdateColor(tex, typ) end
					end
				else
					DarkMode:ColorClassicUIRegions(tab, typ)
				end
			end
		end
	end
end

function DarkMode:SetupClassicUIChromeRoot(frame, typ, rootName)
	if frame.dm_classicui_chrome then return end
	frame.dm_classicui_chrome = true
	local detailChild = frame == _G["ForeverClassicUIQuestLog"] and frame.detailChild or nil
	local function ColorRoot()
		DarkMode:ColorClassicUIChrome(frame, typ)
		DarkMode:ColorClassicUINamedChrome(rootName, typ)
		DarkMode:After(0.1, function() DarkMode:ColorClassicUINamedChrome(rootName, typ) end, "ClassicUIChrome")
		if detailChild then DarkMode:ColorClassicUIQuestText(detailChild) end
		DarkMode:After(0.1, function() DarkMode:ColorClassicUIChrome(frame, typ) end, "ClassicUIChrome")
		DarkMode:After(1, function() DarkMode:ColorClassicUIChrome(frame, typ) end, "ClassicUIChrome")
		DarkMode:After(5, function() DarkMode:ColorClassicUIChrome(frame, typ) end, "ClassicUIChrome")
		DarkMode:After(15, function() DarkMode:ColorClassicUIChrome(frame, typ) end, "ClassicUIChrome")
	end

	frame:HookScript("OnShow", ColorRoot)
	if detailChild then hooksecurefunc(detailChild, "SetHeight", function() DarkMode:ColorClassicUIQuestText(detailChild) end) end
	ColorRoot()
end

function DarkMode:ColorClassicUIStatusBar(status)
	for _, strip in ipairs(status.fcuiStrips or {}) do
		DarkMode:UpdateColor(strip, "ui")
	end
end

function DarkMode:SetupClassicUIStatusBars()
	for _, name in ipairs(DarkMode:GetClassicUIStatusContainers()) do
		local container = _G[name]
		if container and type(container.bars) == "table" then
			for _, bar in pairs(container.bars) do
				local status = type(bar) == "table" and bar.StatusBar
				if status and status.HookScript and not status.dm_classicui_status then
					status.dm_classicui_status = true
					hooksecurefunc(status, "SetSize", function() DarkMode:After(0.05, function() DarkMode:ColorClassicUIStatusBar(status) end, "ClassicUIStatusBar") end)
					status:HookScript("OnShow", function() DarkMode:After(0.05, function() DarkMode:ColorClassicUIStatusBar(status) end, "ClassicUIStatusBar") end)
					DarkMode:ColorClassicUIStatusBar(status)
				end
			end
		end
	end
end

function DarkMode:GetDragonTexture(texture)
	if type(texture) ~= "string" then return "" end
	local name = texture:lower():gsub("%.%a+$", ""):match("([^\\/]+)$") or ""
	name = name:gsub("%-nomana$", ""):gsub("%-big$", ""):gsub("%-retail$", ""):gsub("%-nolevel$", ""):gsub("%-thickmana$", ""):gsub("%-thickname$", "")

	return DarkMode:GetDragonTextures()[name] or ""
end

function DarkMode:AddDragonOverlay(tex, host, path, onUpdate, coordFn, typ, isTarget)
	local dragon = host:CreateTexture(nil, "OVERLAY")
	dragon:SetAllPoints(tex)
	dragon:SetTexture("Interface\\AddOns\\DarkMode\\media\\UI-TargetingFrame-Rare-Elite_Dragon")
	DarkMode:LockColorType(dragon, typ or "ufdr")
	local function DMUpdateDragon()
		local layer, subLevel = tex:GetDrawLayer()
		local dragonSubLevel = math.min((subLevel or 0) + 1, 7)
		dragon:SetDrawLayer(layer, dragonSubLevel)
		if coordFn then
			dragon:SetTexCoord(coordFn(path, tex:GetTexCoord()))
		else
			dragon:SetTexCoord(tex:GetTexCoord())
		end
		if isTarget then
			dragon:SetTexture(DarkMode:GetTargetDragonFile(path))
		else
			dragon:SetTexture(DarkMode:GetDragonTexture(path))
		end
		if onUpdate then onUpdate(layer, dragonSubLevel) end
	end

	if isTarget then DarkMode:AddTargetDragonRefresh(DMUpdateDragon) end

	hooksecurefunc(tex, "SetTexture", function(sel, texture)
		path = texture
		DMUpdateDragon()
	end)

	hooksecurefunc(tex, "SetAtlas", function()
		path = nil
		DMUpdateDragon()
	end)

	hooksecurefunc(tex, "SetTexCoord", DMUpdateDragon)
	hooksecurefunc(tex, "SetShown", function(sel, shown) dragon:SetShown(shown) end)
	hooksecurefunc(tex, "Show", function() dragon:Show() end)
	hooksecurefunc(tex, "Hide", function() dragon:Hide() end)
	dragon:SetShown(tex:IsShown())
	DMUpdateDragon()

	return dragon
end

function DarkMode:GetPlayerDragonEntry()
	return DarkMode:GetPlayerDragons()[DarkMode:DMGV("PLAYERDRAGON", 1)]
end

function DarkMode:GetPlayerDragonFile(texture)
	local dragon = DarkMode:GetDragonTexture(texture)
	if dragon ~= "" then return dragon end
	local entry = DarkMode:GetPlayerDragonEntry()

	return entry and entry.file or ""
end

function DarkMode:GetTargetDragonEntry(unit)
	if not UnitExists(unit) or not UnitIsPlayer(unit) then return nil end
	if UnitIsUnit(unit, "player") then return DarkMode:GetPlayerDragonEntry() end
	local key = "TARGETDRAGONENEMY"
	if UnitFactionGroup(unit) == UnitFactionGroup("player") then key = "TARGETDRAGONFRIENDLY" end

	return DarkMode:GetPlayerDragons()[DarkMode:DMGV(key, 1)]
end

function DarkMode:GetTargetDragonFile(texture)
	if type(texture) ~= "string" then return "" end
	local dragon = DarkMode:GetDragonTexture(texture)
	if dragon ~= "" then return dragon end
	local entry = DarkMode:GetTargetDragonEntry("target")

	return entry and entry.file or ""
end

function DarkMode:GetPlayerDragonAtlas(entry)
	if entry == nil or C_Texture == nil or C_Texture.GetAtlasInfo == nil then return nil end
	for _, atlas in ipairs(entry.atlases) do
		if DarkMode:IsForever() and C_Texture.GetAtlasInfo(atlas .. "-c60") then return atlas, atlas .. "-c60" end
		if C_Texture.GetAtlasInfo(atlas) then return atlas, atlas end
	end

	return nil
end

function DarkMode:IsPlayerDragonBaseShown(tex)
	return tex ~= nil and tex:IsShown() and tex:GetAtlas() ~= nil
end

function DarkMode:UpdatePlayerDragon()
	local PlayerFrameTexture = getglobal("PlayerFrameTexture")
	if PlayerFrameDragon and PlayerFrameTexture then
		PlayerFrameDragon:SetTexture(DarkMode:GetPlayerDragonFile(PlayerFrameTexture:GetTexture()))
		return
	end

	local dragons = DarkMode.dmPlayerDragons
	if dragons == nil then return end
	local container = PlayerFrame.PlayerFrameContainer
	local atlas, shownAtlas = DarkMode:GetPlayerDragonAtlas(DarkMode:GetPlayerDragonEntry())
	if atlas == nil or not (DarkMode:IsPlayerDragonBaseShown(container.FrameTexture) or DarkMode:IsPlayerDragonBaseShown(container.AlternatePowerFrameTexture)) then shownAtlas = nil end
	for name, tex in pairs(dragons) do
		if name ~= shownAtlas then tex:Hide() end
	end

	if shownAtlas == nil then return end
	local dragon = dragons[shownAtlas]
	if dragon == nil then
		local offset = DarkMode:GetPlayerDragonOffsets()[atlas:lower()] or {9, -8, -2, 1}
		local x, y = offset[1], offset[2]
		if DarkMode:IsForever() then x, y = offset[3], offset[4] end
		dragon = container:CreateTexture(nil, "ARTWORK", nil, 2)
		dragon:SetAtlas(shownAtlas, true)
		if DarkMode:IsPlayerDragonMirrored(shownAtlas) then
			local ulX, ulY, llX, llY, urX, urY, lrX, lrY = dragon:GetTexCoord()
			dragon:SetTexCoord(urX, urY, lrX, lrY, ulX, ulY, llX, llY)
		end

		dragon:SetPoint("TOPLEFT", container, "TOPLEFT", x, y)
		dragons[shownAtlas] = dragon
		DarkMode:LockColorType(dragon, "ufdrp")
	end

	dragon:Show()
	DarkMode:UpdateColor(dragon, "ufdrp")
end

function DarkMode:SetupPlayerDragon()
	local container = PlayerFrame and PlayerFrame.PlayerFrameContainer
	if DarkMode.dmPlayerDragons or container == nil or container.FrameTexture == nil or DarkMode:IsAddOnLoaded("DragonflightUi") then return end
	DarkMode.dmPlayerDragons = {}
	local function DMRefreshPlayerDragon()
		DarkMode:UpdatePlayerDragon()
	end

	for _, tex in pairs({container.FrameTexture, container.AlternatePowerFrameTexture}) do
		for _, method in pairs({"Show", "Hide", "SetShown", "SetAtlas", "SetTexture"}) do
			hooksecurefunc(tex, method, DMRefreshPlayerDragon)
		end
	end

	DMRefreshPlayerDragon()
end

function DarkMode:AddTargetDragonRefresh(func)
	if DarkMode.dmTargetDragonRefresh == nil then
		DarkMode.dmTargetDragonRefresh = {}
		local frame = CreateFrame("Frame")
		frame:RegisterEvent("PLAYER_TARGET_CHANGED")
		frame:SetScript("OnEvent", function() DarkMode:UpdateTargetDragon() end)
	end

	tinsert(DarkMode.dmTargetDragonRefresh, func)
end

function DarkMode:UpdateTargetDragon()
	for _, func in ipairs(DarkMode.dmTargetDragonRefresh or {}) do
		func()
	end

	local TargetFrameTextureFrameTexture = getglobal("TargetFrameTextureFrameTexture")
	if TargetFrameDragon and TargetFrameTextureFrameTexture then
		if DarkMode:IsAddOnLoaded("DragonflightUi") then return end
		local path = TargetFrameTextureFrameTexture.GetTextureFilePath and TargetFrameTextureFrameTexture:GetTextureFilePath() or TargetFrameTextureFrameTexture:GetTexture()
		TargetFrameDragon:SetTexture(DarkMode:GetTargetDragonFile(path))
		return
	end

	local dragons = DarkMode.dmTargetDragons
	if dragons == nil then return end
	local container = TargetFrame.TargetFrameContainer
	local atlas, shownAtlas = DarkMode:GetPlayerDragonAtlas(DarkMode:GetTargetDragonEntry("target"))
	if atlas == nil or container.BossPortraitFrameTexture:IsShown() or not DarkMode:IsPlayerDragonBaseShown(container.FrameTexture) then shownAtlas = nil end
	for name, tex in pairs(dragons) do
		if name ~= shownAtlas then tex:Hide() end
	end

	if shownAtlas == nil then return end
	local dragon = dragons[shownAtlas]
	if dragon == nil then
		local offset = DarkMode:GetPlayerDragonOffsets()[atlas:lower()] or {9, -8, -2, 1}
		local x, y = offset[1], offset[2]
		if DarkMode:IsForever() then x, y = offset[3], offset[4] end
		dragon = container:CreateTexture(nil, "ARTWORK", nil, 2)
		dragon:SetAtlas(shownAtlas, true)
		if not DarkMode:IsPlayerDragonMirrored(shownAtlas) then
			local ulX, ulY, llX, llY, urX, urY, lrX, lrY = dragon:GetTexCoord()
			dragon:SetTexCoord(urX, urY, lrX, lrY, ulX, ulY, llX, llY)
		end

		dragon:SetPoint("TOPRIGHT", container, "TOPRIGHT", -x, y)
		dragons[shownAtlas] = dragon
		DarkMode:LockColorType(dragon, "ufdr")
	end

	dragon:Show()
	DarkMode:UpdateColor(dragon, "ufdr")
end

function DarkMode:SetupTargetDragon()
	local container = TargetFrame and TargetFrame.TargetFrameContainer
	if DarkMode.dmTargetDragons or container == nil or container.FrameTexture == nil or container.BossPortraitFrameTexture == nil or TargetFrame.CheckClassification == nil or DarkMode:IsAddOnLoaded("DragonflightUi") then return end
	DarkMode.dmTargetDragons = {}
	hooksecurefunc(TargetFrame, "CheckClassification", function() DarkMode:UpdateTargetDragon() end)
	DarkMode:UpdateTargetDragon()
end

function DarkMode:FixTargetLevelCircleLayer(frame)
	if not frame or DarkMode:IsForbidden(frame) then return end
	local content = frame.TargetFrameContent
	local main = content and content.TargetFrameContentMain
	local context = content and content.TargetFrameContentContextual
	local circle = main and main.LevelBackgroundCircle
	local pvp = context and context.PvpBackgroundIcon
	if not circle or not pvp or DarkMode:IsForbidden(circle) or DarkMode:IsForbidden(pvp) then return end
	if not circle.GetDrawLayer or not circle.SetDrawLayer or not pvp.GetDrawLayer then return end
	local okCircle, circleLayer, circleSub = pcall(circle.GetDrawLayer, circle)
	local okPvp, pvpLayer, pvpSub = pcall(pvp.GetDrawLayer, pvp)
	if not okCircle or not okPvp then return end
	if DarkMode:IsSecret(circleLayer) or DarkMode:IsSecret(circleSub) or DarkMode:IsSecret(pvpLayer) or DarkMode:IsSecret(pvpSub) then return end
	if circleLayer == "OVERLAY" and pvpLayer == "OVERLAY" and (circleSub or 0) >= (pvpSub or 0) then pcall(circle.SetDrawLayer, circle, "OVERLAY", math.max((pvpSub or 0) - 1, -8)) end
end

function DarkMode:FixTargetLevelCircleLayers()
	DarkMode:FixTargetLevelCircleLayer(TargetFrame)
	DarkMode:FixTargetLevelCircleLayer(FocusFrame)
end

function DarkMode:LeatrixChainCoords(path, ...)
	local coords = {...}
	if type(path) == "string" and path:lower():find("leatrix_plus") then
		for i = 1, #coords, 2 do
			coords[i] = 1 - coords[i]
			coords[i + 1] = coords[i + 1] * 2 - 0.25
		end
	end

	return unpack(coords)
end

function DarkMode:ApplyLeatrixChain(tex, container, path)
	local atlas = tex:GetAtlas()
	if type(atlas) == "string" and atlas:lower():find("portraiton%-boss") then
		DarkMode:UpdateColor(tex, "ufdrp")
	elseif not tex.dmDragon and DarkMode:GetDragonTexture(path) ~= "" and DarkMode:UpdateColor(tex, "uf") then
		tex.dmDragon = DarkMode:AddDragonOverlay(tex, container, path, nil, function(p, ...) return DarkMode:LeatrixChainCoords(p, ...) end, "ufdrp")
	end
end

function DarkMode:SetupLeatrixPlayerChain(tries)
	if not DarkMode:IsAddOnLoaded("Leatrix_Plus") or DarkMode:IsAddOnLoaded("DragonflightUi") then return end
	if type(LeaPlusDB) ~= "table" or LeaPlusDB["ShowPlayerChain"] ~= "On" then return end
	local container = PlayerFrame and PlayerFrame.PlayerFrameContainer
	if not container or not container.GetRegions then return end
	local keyed = {}
	for _, v in pairs(container) do
		if type(v) == "table" then keyed[v] = true end
	end

	local classicPaths = {
		[4] = "Interface\\TargetingFrame\\UI-TargetingFrame-Rare.blp",
		[5] = "Interface\\TargetingFrame\\UI-TargetingFrame-Elite.blp",
		[6] = "Interface\\AddOns\\Leatrix_Plus\\Leatrix_Plus.blp",
	}

	local found = 0
	for _, region in ipairs({container:GetRegions()}) do
		if not keyed[region] and not region.dmLeatrixChain and region:IsObjectType("Texture") and region:GetDrawLayer() == "OVERLAY" and region:GetBlendMode() ~= "ADD" then
			region.dmLeatrixChain = true
			found = found + 1
			hooksecurefunc(region, "SetAtlas", function(sel) DarkMode:ApplyLeatrixChain(sel, container) end)
			hooksecurefunc(region, "SetTexture", function(sel, path) DarkMode:ApplyLeatrixChain(sel, container, path) end)
			local path = nil
			if region:GetAtlas() == nil and region:GetTexture() ~= nil then path = classicPaths[LeaPlusDB["PlayerChainMenu"]] end
			DarkMode:ApplyLeatrixChain(region, container, path)
		end
	end

	if found == 0 and (tries or 0) > 0 then DarkMode:After(1, function() DarkMode:SetupLeatrixPlayerChain(tries - 1) end, "LeatrixChain") end
end

function DarkMode:ColorLeatrixMapsBorder(frame)
	DarkMode:ForeachRegions(frame, function(region) if region.IsObjectType and region:IsObjectType("Texture") and region:GetDrawLayer() == "BORDER" then DarkMode:UpdateColor(region, "frames") end end, "LeatrixMapsBorder")
	for _, child in ipairs({frame:GetChildren()}) do
		DarkMode:ColorBackdropEdges(child)
	end
end

function DarkMode:SetupLeatrixMapsBorder()
	if not DarkMode:IsAddOnLoaded("Leatrix_Maps") or not WorldMapFrame or not WorldMapFrame.GetChildren then return end
	if not WorldMapFrame.dmLeatrixMapsHook then
		WorldMapFrame.dmLeatrixMapsHook = true
		WorldMapFrame:HookScript("OnShow", function() DarkMode:SetupLeatrixMapsBorder() end)
	end

	for _, child in ipairs({WorldMapFrame:GetChildren()}) do
		local info = child.backdropInfo
		if not child.dmLeatrixMapsBorder and child:GetName() == nil and type(info) == "table" and info.bgFile == "Interface\\Buttons\\WHITE8X8" and info.edgeFile == nil and child:GetFrameStrata() == WorldMapFrame:GetFrameStrata() then
			child.dmLeatrixMapsBorder = true
			hooksecurefunc(child, "CreateTexture", function() DarkMode:After(0.1, function() DarkMode:ColorLeatrixMapsBorder(child) end, "LeatrixMapsBorder") end)
			DarkMode:ColorLeatrixMapsBorder(child)
		end
	end
end

function DarkMode:IsLeatrixDestroyFrame(frame)
	if type(frame) ~= "table" or DarkMode:IsForbidden(frame) then return false end
	if DarkMode:GetName(frame) ~= nil then return false end
	if frame.GetFrameStrata == nil or frame:GetFrameStrata() ~= "FULLSCREEN_DIALOG" then return false end
	return type(rawget(frame, "yes")) == "table" and type(rawget(frame, "no")) == "table" and type(rawget(frame, "alert")) == "table" and type(rawget(frame, "base")) == "table" and type(rawget(frame, "dialog")) == "table"
end

function DarkMode:ColorLeatrixDestroyFrame()
	local frame = DarkMode.dmLeatrixDestroyFrame
	if frame == nil and UIParent and UIParent.GetChildren then
		DarkMode:ForeachChildren(UIParent, function(child)
			if DarkMode:IsLeatrixDestroyFrame(child) then
				frame = child
				return true
			end
		end, "LeatrixDestroy")
	end

	if frame == nil then return false end
	DarkMode.dmLeatrixDestroyFrame = frame
	if DarkMode.dmLeatrixDestroyEvent then DarkMode.dmLeatrixDestroyEvent:UnregisterEvent("DELETE_ITEM_CONFIRM") end
	if frame.border then DarkMode:UpdateColor(frame.border, "frames") end
	if frame.bg then DarkMode:UpdateColor(frame.bg, "frames") end
	if frame.GetChildren then
		DarkMode:ForeachChildren(frame, function(child)
			if type(child) == "table" and not DarkMode:IsForbidden(child) and child.backdropInfo and child.backdropInfo.edgeFile then
				DarkMode:ColorBackdropEdges(child)
				if child.Center then DarkMode:UpdateColor(child.Center, "frames") end
			end
		end, "LeatrixDestroy")
	end

	DarkMode:UpdateWindowButtons()
	return true
end

function DarkMode:SetupLeatrixDestroyFrame()
	if not DarkMode:IsAddOnLoaded("Leatrix_Plus") or DarkMode.dmLeatrixDestroyEvent then return end
	local eventFrame = CreateFrame("Frame")
	DarkMode.dmLeatrixDestroyEvent = eventFrame
	DarkMode:RegisterEvent(eventFrame, "DELETE_ITEM_CONFIRM")
	DarkMode:OnEvent(eventFrame, function()
		if not DarkMode:ColorLeatrixDestroyFrame() then
			DarkMode:After(0, function()
				if not DarkMode:ColorLeatrixDestroyFrame() then DarkMode:After(0.05, function() DarkMode:ColorLeatrixDestroyFrame() end, "LeatrixDestroy") end
			end, "LeatrixDestroy")
		end
	end, "LeatrixDestroy")
end

local dmTrufiGCD = {
	["buttons"] = setmetatable({}, {__mode = "k"}),
	["scanned"] = false,
	["labels"] = {
		["Player"] = true,
		["Party 1"] = true,
		["Party 2"] = true,
		["Party 3"] = true,
		["Party 4"] = true,
		["Arena 1"] = true,
		["Arena 2"] = true,
		["Arena 3"] = true,
		["Arena 4"] = true,
		["Arena 5"] = true,
		["Target"] = true,
		["Focus"] = true
	}
}

local function IsTrufiGCDMasqueSkinned(btn)
	return btn.__MSQ_Mask ~= nil or btn.__MSQ_Normal ~= nil or btn.__MSQ_NewNormal ~= nil or btn.__MSQ_Enabled ~= nil
end

local function GetTrufiGCDIconTexture(btn)
	if type(btn) ~= "table" or DarkMode:IsForbidden(btn) then return nil end
	if DarkMode:GetName(btn) ~= nil then return nil end
	if not btn.IsObjectType or not btn:IsObjectType("Button") or not btn.GetRegions then return nil end
	if IsTrufiGCDMasqueSkinned(btn) then return nil end
	local entry = dmTrufiGCD.buttons[btn]
	local ownBorder = entry and entry.border or nil
	local icon = nil
	local hasCancel = false
	for _, region in ipairs({btn:GetRegions()}) do
		if region ~= ownBorder and not DarkMode:IsForbidden(region) and region.IsObjectType and region:IsObjectType("Texture") and region.GetDrawLayer then
			local layer = region:GetDrawLayer()
			if layer == "BACKGROUND" and icon == nil then
				icon = region
			elseif layer == "BORDER" and region.GetTexture then
				local ok, tex = pcall(region.GetTexture, region)
				if ok and tex ~= nil and not DarkMode:IsSecret(tex) and (tex == 137007 or (type(tex) == "string" and string.find(string.lower(tex), "ui-raidtargetingicon_7", 1, true) ~= nil)) then
					hasCancel = true
				end
			end
		end
	end

	if hasCancel then return icon end
	return nil
end

local function IsTrufiGCDQueueFrame(frame)
	if type(frame) ~= "table" or DarkMode:IsForbidden(frame) then return false end
	if DarkMode:GetName(frame) ~= nil then return false end
	if not frame.IsObjectType or not frame:IsObjectType("Frame") or not frame.GetRegions or not frame.GetChildren then return false end
	local hasLabel = false
	local hasBackground = false
	for _, region in ipairs({frame:GetRegions()}) do
		if not DarkMode:IsForbidden(region) and region.IsObjectType then
			if region:IsObjectType("FontString") and region.GetText then
				local ok, text = pcall(region.GetText, region)
				if ok and type(text) == "string" and not DarkMode:IsSecret(text) and dmTrufiGCD.labels[text] then
					hasLabel = true
				end
			elseif region:IsObjectType("Texture") and region.GetDrawLayer and region:GetDrawLayer() == "BACKGROUND" then
				hasBackground = true
			end
		end
	end

	return hasLabel and hasBackground
end

function DarkMode:ScanTrufiGCD()
	if not DarkMode:IsAddOnLoaded("TrufiGCD") or not UIParent or not UIParent.GetChildren then return false end
	local foundQueue = false
	for _, child in ipairs({UIParent:GetChildren()}) do
		if IsTrufiGCDQueueFrame(child) then
			local matched = {}
			for _, btn in ipairs({child:GetChildren()}) do
				local icon = GetTrufiGCDIconTexture(btn)
				if icon then
					matched[#matched + 1] = {["btn"] = btn, ["icon"] = icon}
				end
			end

			if #matched > 0 then
				foundQueue = true
				for _, item in ipairs(matched) do
					local entry = dmTrufiGCD.buttons[item.btn]
					if entry then
						entry.icon = item.icon
					else
						dmTrufiGCD.buttons[item.btn] = {["icon"] = item.icon}
					end
				end
			end
		end
	end

	if foundQueue then dmTrufiGCD.scanned = true end
	return foundQueue
end

function DarkMode:UpdateTrufiGCDBorders()
	if not DarkMode:IsAddOnLoaded("TrufiGCD") then return end
	if not dmTrufiGCD.scanned and next(dmTrufiGCD.buttons) == nil then
		DarkMode:ScanTrufiGCD()
		dmTrufiGCD.scanned = true
	end

	local r, g, b = DarkMode:GetTypeColor("addons")
	local enabled = r ~= nil and g ~= nil and b ~= nil
	local thin = DarkMode:IsEnabled("THINBORDERS", false)
	local texturePath = "Interface\\AddOns\\DarkMode\\media\\" .. (thin and "border_thin" or "defaultbuff2")
	for btn, entry in pairs(dmTrufiGCD.buttons) do
		if not DarkMode:IsForbidden(btn) then
			local icon = entry.icon
			local masqueSkinned = IsTrufiGCDMasqueSkinned(btn)
			local show = enabled and not masqueSkinned and icon ~= nil and not DarkMode:IsForbidden(icon)
			if show and not entry.border then
				local border = btn:CreateTexture(nil, "OVERLAY", nil, 7)
				border:SetAllPoints(icon)
				entry.border = border
			end

			if entry.border and not DarkMode:IsForbidden(entry.border) then
				if show then
					entry.border:SetTexture(texturePath)
					entry.border:ClearAllPoints()
					entry.border:SetAllPoints(icon)
					entry.border:Show()
					local cr, cg, cb, ca = DarkMode:GetTypeColor("addons", entry.border)
					DarkMode:SetVertexColor(entry.border, cr, cg, cb, ca, "addons")
				else
					entry.border:Hide()
					DarkMode:SetTextureDesaturation(entry.border, "grayscale", false)
				end
			end

			if icon and not DarkMode:IsForbidden(icon) and icon.SetTexCoord and not masqueSkinned then
				if show and thin then
					local inset = 0.075
					icon:SetTexCoord(inset, 1 - inset, inset, 1 - inset)
				else
					icon:SetTexCoord(0, 1, 0, 1)
				end

				SyncAuraIconMask(btn, icon, show and not thin)
			end
		end
	end
end

function DarkMode:SetupTrufiGCD()
	if not DarkMode:IsAddOnLoaded("TrufiGCD") then return end
	DarkMode:ScanTrufiGCD()
	DarkMode:UpdateTrufiGCDBorders()
end

function DarkMode:SetupMapUtilsSimpleMapFrame()
	if not WorldMapFrame or not WorldMapFrame.HookScript then return end
	if not WorldMapFrame.dmMapUtilsSimpleHook then
		WorldMapFrame.dmMapUtilsSimpleHook = true
		WorldMapFrame:HookScript("OnShow", function() DarkMode:SetupMapUtilsSimpleMapFrame() end)
	end

	local frame = _G["MapUtilsSimpleMapFrame"]
	if frame == nil or frame.dmMapUtilsSimple then return end
	frame.dmMapUtilsSimple = true
	DarkMode:ForeachRegions(frame, function(region) if region.IsObjectType and region:IsObjectType("Texture") then DarkMode:UpdateColor(region, "frames") end end, "MapUtilsSimpleMapFrame")
end

function DarkMode:ColorGamepadButtons(frame, depth)
	if frame == nil or depth > 6 or DarkMode:IsForbidden(frame) then return end
	if frame.GetNormalTexture and (frame.SetShapeToSquare or frame.SetShapeToCircle or frame.Border) then
		local nt = frame:GetNormalTexture()
		if nt then DarkMode:LockColorType(nt, "actionbuttons") end
		if frame.Border and frame.Border.SetVertexColor then DarkMode:LockColorType(frame.Border, "actionbuttons") end
	end

	if frame.LeftShoulderBackground then DarkMode:LockColorType(frame.LeftShoulderBackground, "actionbuttons") end
	if frame.RightShoulderBackground then DarkMode:LockColorType(frame.RightShoulderBackground, "actionbuttons") end

	if frame.GetChildren then
		for _, child in ipairs({frame:GetChildren()}) do
			DarkMode:ColorGamepadButtons(child, depth + 1)
		end
	end
end

function DarkMode:SetupGamepadActionBars()
	for _, name in ipairs({"GamepadMainActionBarFrame", "GamepadSpellFlyout", "GamepadPetActionFlyout", "GamepadPetSpellFlyout"}) do
		local root = _G[name]
		if root and not DarkMode:IsForbidden(root) then
			if not root.dmGamepadHooked and root.HookScript then
				root.dmGamepadHooked = true
				root:HookScript("OnShow", function(sel) DarkMode:After(0.1, function() DarkMode:ColorGamepadButtons(sel, 0) end, "GamepadActionBars") end)
			end

			if not root.IsVisible or root:IsVisible() then DarkMode:ColorGamepadButtons(root, 0) end
		end
	end
end

function DarkMode:ColorClassicUIBarBorder(bar, layer)
	local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	local found = false
	DarkMode:ForeachRegions(bar, function(region) if region ~= fill and region.IsObjectType and region:IsObjectType("Texture") and region:GetDrawLayer() == layer and DarkMode:UpdateColor(region, "ui") then found = true end end, "ClassicUIBarBorder")

	return found
end

function DarkMode:SetupClassicUIUnitArt()
	if DarkMode.dmClassicUIUnitArtDone then return end
	local pending = false
	for path, layer in pairs(DarkMode:GetClassicUIBarBorders()) do
		local bar = DarkMode:GetFrameByName(path)
		if bar and bar.GetRegions and not bar.dm_classicui_border and DarkMode:ColorClassicUIBarBorder(bar, layer) then bar.dm_classicui_border = true end
		if not (bar and bar.dm_classicui_border) then pending = true end
	end

	for _, path in ipairs(DarkMode:GetClassicUIUnitArt()) do
		local tex = DarkMode:GetFrameByName(path)
		if tex and not tex.dm_classicui_art and DarkMode:UpdateColor(tex, "uf") then tex.dm_classicui_art = true end
		if not (tex and tex.dm_classicui_art) then pending = true end
	end

	if not DarkMode:IsAddOnLoaded("DragonflightUi") then
		for _, path in ipairs(DarkMode:GetClassicUIDragonArt()) do
			local tex = DarkMode:GetFrameByName(path)
			if tex and tex.GetParent and not tex.dmDragon and DarkMode:UpdateColor(tex, "uf") then tex.dmDragon = DarkMode:AddDragonOverlay(tex, tex:GetParent(), nil, nil, nil, path:find("^PlayerFrame") and "ufdrp" or "ufdr", path:find("^TargetFrame") ~= nil) end
			if not (tex and tex.dmDragon) then pending = true end
		end
	end

	DarkMode.dmClassicUIUnitArtDone = not pending
end

function DarkMode:WatchClassicUIForever()
	if not DarkMode:IsClassicUIForever() then return end
	for _, fn in ipairs({"PanelTemplates_SelectTab", "PanelTemplates_DeselectTab"}) do
		if _G[fn] then hooksecurefunc(fn, function(tab) DarkMode:After(0.05, function() DarkMode:ColorClassicUITab(tab, "frames") end, "ClassicUITab") end) end
	end

	local names = DarkMode:GetClassicUIForeverFrames()
	local roots = DarkMode:GetClassicUIChromeRoots()
	C_Timer.NewTicker(0.25, function()
		local found = false
		for i = 1, #names do
			if DarkMode:GetFrameAddonsTable()[names[i]] and _G[names[i]] then found = true end
		end

		if found then DarkMode:AddonsSearch("ClassicUIForever") end
		DarkMode:SetupClassicUIStatusBars()
		DarkMode:SetupClassicUIUnitArt()
		for typ, list in pairs(roots) do
			for i = 1, #list do
				local root = _G[list[i]]
				if type(root) == "table" and root.HookScript and not root.dm_classicui_chrome then DarkMode:SetupClassicUIChromeRoot(root, typ, list[i]) end
			end
		end
	end)
end

local inspectFound = false
function DarkMode:Event(event, ...)
	if event == "PLAYER_LOGIN" then
		if DarkMode.Setup == nil then
			DarkMode.Setup = true
			DarkMode:WatchClassicUIForever()
			local foundBugSack = false
			local function StyleBugSack()
				local BugSackFrame = _G["BugSackFrame"]
				if BugSackFrame and foundBugSack == false then
					foundBugSack = true
					DarkMode:After(0.02, function()
						DarkMode:Debug(5, "foundBugSack")
						DarkMode:FindTextures(BugSackFrame, "addons")
					end, "foundBugSack")
				end
			end

			local BugSack = _G["BugSack"]
			if BugSack and BugSack.OpenSack then hooksecurefunc(BugSack, "OpenSack", StyleBugSack) end
			StyleBugSack()

			DarkMode:InitSlash()
			DarkMode:InitDB()
			DarkMode:WatchMinimapButtonRings()
			DarkMode:InitQuestBackgrounds()
			if QuestFrame then
				QuestFrame:HookScript("OnShow", function() DarkMode:UpdateWindowButtons() end)
				DarkMode:UpdateWindowButtons()
			end
			DarkMode:InitDMSettings()
			DarkMode:InitGreetingPanel()
			DarkMode:InitQuestLogFrame()
			DarkMode:InitQuestFrameGreetingPanel()
			DarkMode:After(1, function()
				DarkMode:Debug(5, "GroupLootUpdate")
				DarkMode:GroupLootUpdate()
			end, "GroupLootUpdate")

			local chatButtons = {
				["ChatFrame%sButtonFrameBottomButton"] = {0.77, -0.5, 0},
				["ChatFrame%sButtonFrameDownButton"] = {0.77, -0.5, 0},
				["ChatFrame%sButtonFrameUpButton"] = {0.77, -0.5, 0},
			}

			local chatSpecialButtons = {
				["ChatFrameMenuButton"] = {0.8, 0.77, 0, 0},
				["ChatFrameChannelButton"] = {0.94, 0.94, 0, 0},
				["FriendsMicroButton"] = {0.76, 0.98, -1, 0},
				["QuickJoinToastButton"] = {0.76, 0.98, -1, 0},
			}

			local ChatFrame1ButtonFrameBottomButton = getglobal("ChatFrame1ButtonFrameBottomButton")
			if ChatFrame1ButtonFrameBottomButton then
				for i = 1, 10 do
					for btnName, btnTab in pairs(chatButtons) do
						local btn = _G[format(btnName, i)]
						if btn then
							local scale = btnTab[1]
							local px = btnTab[2]
							local py = btnTab[3]
							local _, sh = btn:GetSize()
							sh = DarkMode:MathR(sh)
							DarkMode:AddActionButtonBorder(btn, btn, format(btnName, i), sh * scale, sh * scale, px, py, "ui", nil, false)
							hooksecurefunc(btn, "SetNormalTexture", function(sel, texture)
								-- Leatrix Plus fix...
								if texture == "" and btn.border then btn.border:SetAlpha(0) end
							end)
						end
					end
				end
			end

			for btnName, btnTab in pairs(chatSpecialButtons) do
				local btn = _G[btnName]
				if btn then
					local scalew = btnTab[1]
					local scaleh = btnTab[2]
					local px = btnTab[3]
					local py = btnTab[4]
					local sw, sh = btn:GetSize()
					sw = DarkMode:MathR(sw)
					sh = DarkMode:MathR(sh)
					DarkMode:AddActionButtonBorder(btn, btn, btnName, sh * scalew, sh * scaleh, px, py, "ui", nil, false)
				end
			end

			local function DMSetupClassicFrameDragon(frameName, tries)
				local frame = _G[frameName]
				local classicFrame = frame and frame.ClassicFrame
				local tex = classicFrame and classicFrame.Texture
				if not tex then
					if tries > 0 then
						C_Timer.After(1, function() DMSetupClassicFrameDragon(frameName, tries - 1) end)
					end

					return
				end

				if classicFrame.dmDragon or DarkMode:IsAddOnLoaded("DragonflightUi") then return end
				local content = frame.TargetFrameContent or frame.PlayerFrameContent
				local contentMain = content and (content.TargetFrameContentMain or content.PlayerFrameContentMain)
				local contentContext = content and (content.TargetFrameContentContextual or content.PlayerFrameContentContextual)
				local levelText = contentMain and contentMain.LevelText or frame == PlayerFrame and PlayerLevelText
				if contentContext and contentContext:GetParent() == classicFrame and contentContext:GetFrameLevel() <= classicFrame:GetFrameLevel() and not InCombatLockdown() then contentContext:SetFrameLevel(classicFrame:GetFrameLevel() + 1) end
				local function DMLiftLevelText(layer, dragonSubLevel)
					if levelText and levelText:GetParent() == classicFrame then
						local textLayer, textSubLevel = levelText:GetDrawLayer()
						if textLayer == layer and (textSubLevel or 0) <= dragonSubLevel then levelText:SetDrawLayer(textLayer, math.min(dragonSubLevel + 1, 7)) end
					end
				end

				local initialPath = tex:GetTexture()
				if type(initialPath) ~= "string" and tex.GetTextureFilePath then initialPath = tex:GetTextureFilePath() end
				classicFrame.dmDragon = DarkMode:AddDragonOverlay(tex, classicFrame, initialPath, DMLiftLevelText, nil, frame == PlayerFrame and "ufdrp" or "ufdr", frame == TargetFrame)
				local container = frame.PlayerFrameContainer
				if container then
					local function DMLockPlayerElite()
						if container.PlayerElite then DarkMode:LockColorType(container.PlayerElite, "ufdrp") end
					end

					DMLockPlayerElite()
					if type(BBF) == "table" and type(BBF.PlayerElite) == "function" then hooksecurefunc(BBF, "PlayerElite", DMLockPlayerElite) end
				end
			end

			for x, name in pairs({"PlayerFrame", "TargetFrame", "FocusFrame"}) do
				DMSetupClassicFrameDragon(name, 30)
			end

			if type(BBF) == "table" and type(BBF.SetClassicHDLevelRing) == "function" then
				local function DMLockHDLevelRing(frame)
					local classicFrame = frame and frame.ClassicFrame
					if classicFrame and classicFrame.HDLevelCircle then DarkMode:LockColorType(classicFrame.HDLevelCircle, "uf") end
				end

				hooksecurefunc(BBF, "SetClassicHDLevelRing", DMLockHDLevelRing)
				for x, frame in pairs({PlayerFrame, TargetFrame, FocusFrame}) do
					DMLockHDLevelRing(frame)
				end
			end

			if type(BBF) == "table" and type(BBF.UpdateClassicHDElite) == "function" then
				local function DMLockClassicHDElite(frame)
					local classicFrame = frame and frame.ClassicFrame
					if classicFrame and classicFrame.HDElite then DarkMode:LockColorType(classicFrame.HDElite, "ufdr") end
				end

				hooksecurefunc(BBF, "UpdateClassicHDElite", DMLockClassicHDElite)
				for x, frame in pairs({TargetFrame, FocusFrame}) do
					DMLockClassicHDElite(frame)
				end
			end

			DarkMode:After(1, function() DarkMode:SetupLeatrixPlayerChain(10) end, "LeatrixChain")
			if DarkMode:GetWoWBuild() == "RETAIL" then DarkMode:After(1, function() DarkMode:SetupPlayerDragon() end, "PlayerDragon") end
			if DarkMode:GetWoWBuild() == "RETAIL" then DarkMode:After(1, function() DarkMode:SetupTargetDragon() end, "TargetDragon") end
			DarkMode:After(1, function() DarkMode:SetupLeatrixMapsBorder() end, "LeatrixMapsBorder")
			DarkMode:SetupLeatrixDestroyFrame()
			DarkMode:After(1, function() DarkMode:SetupMapUtilsSimpleMapFrame() end, "MapUtilsSimpleMapFrame")
			DarkMode:After(1, function() DarkMode:SetupGamepadActionBars() end, "GamepadActionBars")

			if DarkMode:GetWoWBuild() ~= "RETAIL" then
				-- delay for other addons changing
				DarkMode:After(2, function()
					DarkMode:Debug(5, "BAGS ~= RETAIL")
					local mode = DarkMode:DMGV("COLORMODEBA", 1)
					if mode ~= 7 and mode ~= 9 then DarkMode:AddClassicBagBorders() end
				end, "BAGS")

				local function dm_endswith(sel, suffix)
					if type(suffix) ~= "string" then error("suffix must be a string", 2) end
					local len_s, len_suffix = #sel, #suffix
					if len_suffix == 0 then return true end
					if len_suffix > len_s then return false end
					return sel:sub(len_s - len_suffix + 1) == suffix
				end

				string.dm_endswith = dm_endswith
				local FocusFrameTextureFrame = getglobal("FocusFrameTextureFrame")
				local FocusFrameTextureFrameTexture = getglobal("FocusFrameTextureFrameTexture")
				if FocusFrameTextureFrame and FocusFrameTextureFrameTexture then
					FocusFrameDragon = FocusFrameTextureFrame:CreateTexture("FocusFrameDragon", "BACKGROUND")
					FocusFrameDragon:SetSize(256, 128)
					FocusFrameDragon:SetPoint("CENTER", FocusFramePortrait, "CENTER", -54, -20)
					hooksecurefunc(FocusFrameTextureFrameTexture, "SetTexture", function(sel, texture)
						if DarkMode:IsAddOnLoaded("DragonflightUi") then return end
						FocusFrameDragon:SetDrawLayer("BACKGROUND", 1)
						FocusFrameDragon:SetTexture(DarkMode:GetDragonTexture(texture))
					end)

					if not DarkMode:IsAddOnLoaded("DragonflightUi") then
						FocusFrameDragon:SetTexture("Interface\\AddOns\\DarkMode\\media\\UI-TargetingFrame-Rare-Elite_Dragon")
						DarkMode:UpdateColor(FocusFrameDragon, "ufdr")
						FocusFrameDragon:SetTexture("")
					end
				end

				local TargetFrameTextureFrame = getglobal("TargetFrameTextureFrame")
				local TargetFrameTextureFrameTexture = getglobal("TargetFrameTextureFrameTexture")
				if TargetFrameTextureFrame and TargetFrameTextureFrameTexture then
					TargetFrameDragon = TargetFrameTextureFrame:CreateTexture("TargetFrameDragon", "BACKGROUND")
					TargetFrameDragon:SetSize(256, 128)
					TargetFrameDragon:SetPoint("CENTER", TargetFramePortrait, "CENTER", -54, -20)
					hooksecurefunc(TargetFrameTextureFrameTexture, "SetTexture", function(sel, texture)
						if DarkMode:IsAddOnLoaded("DragonflightUi") then return end
						TargetFrameDragon:SetDrawLayer("BACKGROUND", 1)
						TargetFrameDragon:SetTexture(DarkMode:GetTargetDragonFile(texture))
					end)

					if not DarkMode:IsAddOnLoaded("DragonflightUi") then
						TargetFrameDragon:SetTexture("Interface\\AddOns\\DarkMode\\media\\UI-TargetingFrame-Rare-Elite_Dragon")
						DarkMode:UpdateColor(TargetFrameDragon, "ufdr")
						TargetFrameDragon:SetTexture("")
					end
				end

				local PlayerFrameTexture = getglobal("PlayerFrameTexture")
				if PlayerFrame and PlayerFrameTexture then
					local parent = DarkMode:GetParent(PlayerFrameTexture)
					if parent then
						PlayerFrameDragon = parent:CreateTexture("PlayerFrameDragon", "BORDER")
						PlayerFrameDragon:SetTexCoord(1, 0, 0, 1)
						PlayerFrameDragon:SetSize(256, 128)
						PlayerFrameDragon:SetPoint("CENTER", PlayerPortrait, "CENTER", 54, -20)
						hooksecurefunc(PlayerFrameTexture, "SetTexture", function(sel, texture)
							if DarkMode:IsAddOnLoaded("DragonflightUi") then return end
							PlayerFrameDragon:SetDrawLayer("BORDER", 1)
							PlayerFrameDragon:SetTexture(DarkMode:GetPlayerDragonFile(texture))
						end)

						hooksecurefunc(PlayerFrameTexture, "Show", function() PlayerFrameDragon:Show() end)
						hooksecurefunc(PlayerFrameTexture, "Hide", function() PlayerFrameDragon:Hide() end)
						hooksecurefunc(PlayerFrameTexture, "SetShown", function(sel, shown) PlayerFrameDragon:SetShown(shown) end)
						if not DarkMode:IsAddOnLoaded("DragonflightUi") then
							PlayerFrameDragon:SetDrawLayer("BORDER", 1)
							PlayerFrameDragon:SetTexture("Interface\\AddOns\\DarkMode\\media\\UI-TargetingFrame-Rare-Elite_Dragon")
							DarkMode:UpdateColor(PlayerFrameDragon, "ufdrp")
							PlayerFrameDragon:SetShown(PlayerFrameTexture:IsShown())
							DarkMode:UpdatePlayerDragon()
							DarkMode:UpdateTargetDragon()
						end
					end
				end

				for _, info in ipairs({{"PlayerFrame", "player"}, {"TargetFrame", "target"}, {"FocusFrame", "focus"}, {"TargetFrameToT", "targettarget"}, {"FocusFrameToT", "focustarget"}}) do
					local name, unit = info[1], info[2]
					local hp = DarkMode:GetFrameByName(name .. "HealthBar")
					if hp then
						local hpBar = select(1, hp:GetRegions())
						if hpBar then DarkMode:RegisterUnitHealthBar(hp, hpBar, unit) end
					end

					local portrait = DarkMode:GetFrameByName(name .. "Portrait") or (name == "PlayerFrame" and DarkMode:GetFrameByName("PlayerPortrait") or nil)
					if portrait then
						DarkMode:SetTextureUnit(portrait, unit)
						local redo = false
						hooksecurefunc(portrait, "SetVertexColor", function(sel, ...)
							if redo then return end
							redo = true
							DarkMode:UpdateColor(portrait, "ufpor", "portrait2", true)
							redo = false
						end)

						DarkMode:UpdateColor(portrait, "ufpor", "portrait1", true)
					end
				end
			else
				if TargetFrame and TargetFrame.TargetFrameContainer and TargetFrame.TargetFrameContainer.BossPortraitFrameTexture then
					DarkMode:SetTextureUnit(TargetFrame.TargetFrameContainer.BossPortraitFrameTexture, "target")
					DarkMode:UpdateColor(TargetFrame.TargetFrameContainer.BossPortraitFrameTexture, "ufdr")
				end
				if FocusFrame and FocusFrame.TargetFrameContainer and FocusFrame.TargetFrameContainer.BossPortraitFrameTexture then
					DarkMode:SetTextureUnit(FocusFrame.TargetFrameContainer.BossPortraitFrameTexture, "focus")
					DarkMode:UpdateColor(FocusFrame.TargetFrameContainer.BossPortraitFrameTexture, "ufdr")
				end
				DarkMode:FixTargetLevelCircleLayers()
				for _, info in ipairs({{"Player", "player"}, {"Target", "target"}, {"Focus", "focus"}, {"TargetFrameToT", "targettarget"}, {"FocusFrameToT", "focustarget"}}) do
					local name, unit = info[1], info[2]
					local healthbar = DarkMode:GetFrameByName(name .. "Frame.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer.HealthBar")
					if healthbar and healthbar.HealthBarTexture then
						DarkMode:SetTextureUnit(healthbar.HealthBarTexture, unit)
						DarkMode:UpdateColor(healthbar.HealthBarTexture, "ufhp")
					else
						local healthbar2 = DarkMode:GetFrameByName(name .. ".HealthBar") or (name == "Player" and DarkMode:GetFrameByName("PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar") or nil)
						local hpTex = healthbar2 and (healthbar2.HealthBarTexture or select(4, healthbar2:GetRegions()))
						if hpTex then
							DarkMode:SetTextureUnit(hpTex, unit)
							DarkMode:UpdateColor(hpTex, "ufhp")
						end
					end

					local portrait = DarkMode:GetFrameByName(name .. ".Portrait") or DarkMode:GetFrameByName(name .. "Frame." .. name .. "FrameContainer.Portrait") or DarkMode:GetFrameByName(name .. "Frame." .. "Target" .. "FrameContainer.Portrait") or (name == "Player" and DarkMode:GetFrameByName(name .. "Frame." .. name .. "FrameContainer.PlayerPortrait") or nil)
					if portrait then
						DarkMode:SetTextureUnit(portrait, unit)
						local redo = false
						hooksecurefunc(portrait, "SetVertexColor", function(sel, ...)
							if redo then return end
							redo = true
							DarkMode:UpdateColor(portrait, "ufpor")
							redo = false
						end)

						DarkMode:UpdateColor(portrait, "ufpor")
					end
				end

				-- delay for other addons changing
				DarkMode:After(1, function()
					DarkMode:Debug(5, "BAGS == RETAIL")
					local mode = DarkMode:DMGV("COLORMODEBA", 1)
					if mode ~= 7 and mode ~= 9 and DarkMode:IsClassicUIForever() then
						DarkMode:AddClassicBagBorders()
						for i, v in pairs(BAGS) do
							local bagF = _G[v]
							if bagF and bagF.GetNormalTexture and bagF:GetNormalTexture() then DarkMode:UpdateColor(bagF:GetNormalTexture(), "bags") end
						end
					elseif mode ~= 7 and mode ~= 9 then
						for i, v in pairs(BAGS) do
							local bagF = _G[v]
							local NT = _G[v .. "NormalTexture"]
							if NT == nil and bagF and bagF.GetNormalTexture and DarkMode:IsForever() then NT = bagF:GetNormalTexture() end
							if bagF and NT then
								if MainMenuBarBackpackButton ~= bagF or DarkMode:IsForever() then
									if DarkMode:IsEnabled("DESATURATE", true) then DarkMode:SetTextureDesaturation(NT, "grayscale", true) end
									DarkMode:UpdateColor(NT, "bags")
								elseif not DarkMode:IsAddOnLoaded("DragonflightUi") then
									bagF.border = bagF:CreateTexture(v .. ".BagBorder", "ARTWORK")
									bagF.border:SetTexture("Interface\\AddOns\\DarkMode\\media\\bag-main-border")
									bagF.border:SetSize(bagF:GetSize())
									bagF.border:SetPoint("CENTER", bagF, "CENTER", -1, 1)
									if DarkMode:IsEnabled("DESATURATE", true) then DarkMode:SetTextureDesaturation(bagF.border, "grayscale", true) end
									DarkMode:UpdateColor(bagF.border, "bags")
								end
							end
						end
					end
				end, "OtherAddons")
			end

			for i, v in pairs(DarkMode:GetNameBackgroundNames()) do
				local reputation = DarkMode:GetFrameByName(v)
				if reputation then
					DarkMode:SetTextureUnit(reputation, string.find(v, "Focus", 1, true) and "focus" or "target")
					local redo = false
					hooksecurefunc(reputation, "SetVertexColor", function(sel, ...)
						if redo then return end
						redo = true
						DarkMode:UpdateColor(reputation, "ufrep", "reputation2", true)
						redo = false
					end)

					DarkMode:UpdateColor(reputation, "ufrep", "reputation1", true)
				end
			end

			DarkMode:UpdateNameBackgrounds()
			DarkMode:SetupUnitMenuBorder()
			DarkMode:SetupLossOfControlBorder()
			DarkMode:SetupCooldownViewerBars()
			DarkMode:SetupUIWidgetContainers()
			DarkMode:SetupTimerTracker()
			DarkMode:SetupDamageMeter()
			DarkMode:SetupImproveAnySkillBars()
			DarkMode:SetupBBPNameplateHooks()
			DarkMode:UpdateQueueStatusButton()
			DarkMode:SetupBagContainers()
			DarkMode:SetupTradeFrame()
			DarkMode:SetupUnitFrameBuffBorders()
			DarkMode:UpdateAuraButtonTooltip()

			local BuffFrame_UpdateAllBuffAnchors = getglobal("BuffFrame_UpdateAllBuffAnchors")
			if DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true) then
				if not (DarkMode.SetupRestrictedTargetAuras and DarkMode:SetupRestrictedTargetAuras()) then
					DarkMode:HookTargetAuraContainer(TargetFrame, "target")
					DarkMode:HookTargetAuraContainer(FocusFrame, "focus")
				end
				DarkMode:HookTargetBuffPool(TargetFrame)
				DarkMode:HookTargetBuffPool(FocusFrame)
				if BuffFrame and BuffFrame.UpdateAuras then
					hooksecurefunc(BuffFrame, "UpdateAuras", function(sel)
						DarkMode:Debug(3, "BuffFrame Update")
						if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
						for index, btn in pairs(sel.auraFrames) do
							if btn then
								if MSQ then
									if AuraFrames[btn] == nil then
										AuraFrames[btn] = true
										DarkMode:Debug(3, "BuffFrame Added btn", btn)
										if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
										if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
										if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
									end
								else
									AuraFrames[btn] = true
									DarkMode:SyncAuraButtonBorder(btn)
								end
							end
						end
					end)
					DarkMode:UpdateBuffFrameBorders()
				end

				if AuraFrameMixin and AuraFrameMixin.Update then
					hooksecurefunc(AuraFrameMixin, "Update", function(sel)
						DarkMode:Debug(3, "AuraFrameMixin Update")
						if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
						for index, btn in pairs(sel.auraFrames) do
							if btn then
								if MSQ then
									if AuraFrames[btn] == nil then
										AuraFrames[btn] = true
										DarkMode:Debug(3, "AuraFrameMixin Added btn", btn)
										if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
										if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
										if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
									end
								else
									AuraFrames[btn] = true
									DarkMode:SyncAuraButtonBorder(btn)
								end
							end
						end
					end)
				elseif BuffFrame_UpdateAllBuffAnchors then
					hooksecurefunc("BuffFrame_UpdateAllBuffAnchors", function(sel, ...)
						DarkMode:Debug(3, "BuffFrame_UpdateAllBuffAnchors")
						local buttonName = "BuffButton"
						local BUFF_ACTUAL_DISPLAY = getglobal("BUFF_ACTUAL_DISPLAY")
						for index = 1, BUFF_ACTUAL_DISPLAY do
							local btn = _G[buttonName .. index]
							if btn and BuffFrameBuffs[index] == nil then
								BuffFrameBuffs[index] = true
								DarkMode:Debug(3, "BuffFrame_UpdateAllBuffAnchors Added index", index)
								if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
								if MSQ then
									if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
									if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
									if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
								else
									DarkMode:ColorAuraButton(btn)
								end
							end
						end
					end)
				end

				local TargetFrame_UpdateAuras = getglobal("TargetFrame_UpdateAuras")
				if TargetFrame_UpdateAuras then
					hooksecurefunc("TargetFrame_UpdateAuras", function(frame)
						DarkMode:Debug(3, "TargetFrame_UpdateAuras")
						local name = DarkMode:GetName(frame)
						if name == nil then return end
						local buttonName = name .. "Buff"
						for index = 1, 32 do
							local btn = _G[buttonName .. index]
							if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
							if btn and ((frame == TargetFrame and TargetBuffs[index] == nil) or (frame == FocusFrame and FocusBuffs[index] == nil)) then
								if frame == TargetFrame then
									TargetBuffs[index] = true
								elseif frame == FocusFrame then
									FocusBuffs[index] = true
								end

								DarkMode:Debug(3, "TargetFrame_UpdateAuras Added index", index)
								if MSQ and btn then
									if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
									if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
									if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
								else
									DarkMode:ColorAuraButton(btn)
								end
							end
						end
					end)
				else
					function DarkMode:UpdateTargetBuffs()
						DarkMode:Debug(3, "UNIT_AURA")
						local name = "TargetFrame"
						if name == nil then return end
						local buttonName = name .. "Buff"
						for index = 1, 32 do
							local btn = _G[buttonName .. index]
							if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
							if btn and TargetBuffs[index] == nil then
								TargetBuffs[index] = true
								DarkMode:Debug(3, "TargetFrame_UpdateAuras Added index", index)
								if MSQ and btn then
									if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
									if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
									if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
								else
									DarkMode:ColorAuraButton(btn)
								end
							end
						end
					end

					local frameT = CreateFrame("Frame")
					frameT:RegisterUnitEvent("UNIT_AURA", "target")
					frameT:SetScript("OnEvent", function(sel, eve, unit) if unit == "target" then DarkMode:UpdateTargetBuffs() end end)
					TargetFrame:HookScript("OnShow", function() DarkMode:After(0.1, function() DarkMode:UpdateTargetBuffs() end, "TargetFrameShow") end)
					function DarkMode:UpdateFocusBuffs()
						DarkMode:Debug(3, "UNIT_AURA")
						local name = "FocusFrame"
						if name == nil then return end
						local buttonName = name .. "Buff"
						for index = 1, 32 do
							local btn = _G[buttonName .. index]
							if LibStub and MSQ == nil then MSQ = LibStub("Masque", true) end
							if btn and FocusBuffs[index] == nil then
								FocusBuffs[index] = true
								DarkMode:Debug(3, "FocusFrame_UpdateAuras Added index", index)
								if MSQ and btn then
									if btn.__MSQ_Mask then DarkMode:UpdateColor(btn.__MSQ_Mask, "actionbuttons") end
									if btn.__MSQ_Normal then DarkMode:UpdateColor(btn.__MSQ_Normal, "actionbuttons") end
									if btn.__MSQ_NewNormal then DarkMode:UpdateColor(btn.__MSQ_NewNormal, "actionbuttons") end
								else
									DarkMode:ColorAuraButton(btn)
								end
							end
						end
					end

					local frameF = CreateFrame("Frame")
					frameF:RegisterUnitEvent("UNIT_AURA", "focus")
					frameF:SetScript("OnEvent", function(sel, eve, unit) if unit == "focus" then DarkMode:UpdateFocusBuffs() end end)
					if FocusFrame then FocusFrame:HookScript("OnShow", function() DarkMode:After(0.1, function() DarkMode:UpdateFocusBuffs() end, "FocusFrameShow") end) end
				end
			end

			local castbars = {"TargetFrameSpellBar", "FocusFrameSpellBar", "Boss1TargetFrameSpellBar", "Boss2TargetFrameSpellBar", "Boss3TargetFrameSpellBar", "Boss4TargetFrameSpellBar", "Boss5TargetFrameSpellBar"}
			for index, name in pairs(castbars) do
				local spellbar = _G[name]
				if spellbar then
					local icon = spellbar.Icon
					if icon then
						local thin = DarkMode:IsEnabled("THINBORDERS", false)
						local border = DarkMode:AddActionButtonBorder(spellbar, icon, name, 1, 1, 0, 0, "buffsanddebuffs", "Interface\\AddOns\\DarkMode\\media\\" .. (thin and "border_thin" or "defaultbuff2"), false)
						if border then
							border:ClearAllPoints()
							border:SetAllPoints(icon)
							if thin then icon:SetTexCoord(0.075, 0.925, 0.075, 0.925) end
						end
					end
				end
			end

			DarkMode:After(0.1, function()
				DarkMode:Debug(5, "setup")
				DarkMode:SearchUi("setup")
				DarkMode:ColorNameplates()
				DarkMode:UpdateBBFCastbarBorders()
				DarkMode:UpdateMirrorTimerBorders()
				DarkMode:UpdatePetHappinessBorders()
				DarkMode:UpdateObjectiveTrackerButton()
				DarkMode:UpdateActionBarPageSwitcher()
				DarkMode:UpdateBuffCollapseButton()
				DarkMode:UpdateSpellDarkening(true)
				DarkMode:SetupThreatMeter()
				DarkMode:SetupImproveAnySkillBars()
				DarkMode:SetupForeverDungeonJournal()
				DarkMode:SetupTrufiGCD()
				DarkMode:After(0.05, function()
					DarkMode:SearchFrames()
					DarkMode:SearchForTexts("INIT")
				end, "SearchFrames")
				if ItemTextPageText then
					hooksecurefunc(ItemTextPageText, "SetTextColor", function(sel, name, ...)
						if sel.dm_settextcolor then return end
						sel.dm_settextcolor = true
						local r, g, b, a = DarkMode:GetTypeColor("frames", sel)
						local cr, cg, cb, ca = DarkMode:GetTextColor(r, g, b, a)
						sel:SetTextColor(name, cr, cg, cb, ca)
						sel.dm_settextcolor = false
					end)

					local r, g, b = 1, 1, 1
					ItemTextPageText:SetTextColor("P", r, g, b)
					ItemTextPageText:SetTextColor("H1", r, g, b)
					ItemTextPageText:SetTextColor("H2", r, g, b)
					ItemTextPageText:SetTextColor("H3", r, g, b)
				end
			end, "PLAYER_LOGIN")

			if DarkMode:GetWoWBuild() ~= "RETAIL" and FriendsFramePortrait then
				hooksecurefunc(FriendsFramePortrait, "Show", function() FriendsFramePortrait:Hide() end)
				FriendsFramePortrait:Hide()
			end

			DarkMode:After(0, function()
				local DragonflightUIXPBar = getglobal("DragonflightUIXPBar")
				if DragonflightUIXPBar and DragonflightUIXPBar.Bar then DarkMode:ForeachRegions(DragonflightUIXPBar.Bar, function(region) if DarkMode:GetName(region) == "Border" then DarkMode:UpdateColor(region, "ui") end end) end
				local DragonflightUIRepBar = getglobal("DragonflightUIRepBar")
				if DragonflightUIRepBar and DragonflightUIRepBar.Bar then DarkMode:ForeachRegions(DragonflightUIRepBar.Bar, function(region) if DarkMode:GetName(region) == "Border" then DarkMode:UpdateColor(region, "ui") end end) end
				local DragonflightUIBigBagBorder = getglobal("DragonflightUIBigBagBorder")
				if DragonflightUIBigBagBorder then DarkMode:UpdateColor(DragonflightUIBigBagBorder, "ui") end
				local DragonflightUIKeyRingBorder = getglobal("DragonflightUIKeyRingBorder")
				if DragonflightUIKeyRingBorder then DarkMode:UpdateColor(DragonflightUIKeyRingBorder, "ui") end
				for x = 0, 3 do
					local btn = getglobal("CharacterBag" .. x .. "Slot")
					if btn then DarkMode:ForeachRegions(btn, function(region) if DarkMode:GetName(region) == "DragonflightUIBagBorder" then DarkMode:UpdateColor(region, "ui") end end) end
				end
			end, "DragonflightUI")

			DarkMode:CreateMinimapButton({
				["name"] = "DarkMode",
				["icon"] = DarkMode:GetAddonIcon(),
				["dbtab"] = DMTAB,
				["vTT"] = {{format("|T%s:16:16:0:0|t DarkMode", DarkMode:GetAddonIcon()),"v" .. DarkMode:GetVersion()}, {DarkMode:Trans("LID_LEFTCLICK"), DarkMode:Trans("LID_OPENSETTINGS")}, {DarkMode:Trans("LID_RIGHTCLICK"), DarkMode:Trans("LID_OPENSETTINGS")}, {DarkMode:Trans("LID_SHIFTRIGHTCLICK"), DarkMode:Trans("LID_HIDEMINIMAPBUTTON")}},
				["funcL"] = function() DarkMode:ToggleSettings() end,
				["funcR"] = function() DarkMode:ToggleSettings() end,
				["funcSR"] = function()
					DarkMode:SetEnabled("MMBTN", false)
					DarkMode:HideMMBtn("DarkMode")
				end,
				["addoncompEnabled"] = DarkMode:IsEnabled("ADDONCOMPARTMENT", true),
				["dbkey"] = "MMBTN"
			})

			if GameMenuFrame then
				GameMenuFrame:HookScript("OnShow", function(menu)
					DarkMode:UpdateGameMenuButtons(menu)
					DarkMode:FindTextures(menu, "frames")
				end)
			end

			DarkMode:RetryAddonsSearch()
		end
	elseif event == "ADDON_LOADED" then
		local from = ...
		if from == "Blizzard_CompactRaidFrames" then
			DarkMode:SetupUnitFrameBuffBorders()
			if DarkMode:GetDarkenSpellsMode() ~= 0 then
				dmSpellDim.EnsureGlobalAuraHooks()
				dmSpellDim.ScanCompactFrames()
			end
		end
		if from == "Blizzard_CooldownViewer" then DarkMode:SetupCooldownViewerBars() end
		if from == "Blizzard_UIWidgets" then DarkMode:SetupUIWidgetContainers() end
		if from == "Blizzard_DamageMeter" then DarkMode:SetupDamageMeter() end
		if from == "ThreatMeter" then DarkMode:SetupThreatMeter() end
		if from == "ImproveAny" then DarkMode:SetupImproveAnySkillBars() end
		if from == "Blizzard_QueueStatusFrame" then DarkMode:UpdateQueueStatusButton() end
		if from == "Blizzard_MirrorTimer" then DarkMode:UpdateMirrorTimerBorders() end
		if from == "Blizzard_StableUI" then DarkMode:UpdatePetHappinessBorders() end
		if from == "Blizzard_TokenUI" then DarkMode:SetupBagContainers() end
		if from == "BetterBlizzPlates" then DarkMode:SetupBBPNameplateHooks() end
		if from == "Blizzard_GamepadActionBars" then DarkMode:After(0.1, function() DarkMode:SetupGamepadActionBars() end, "GamepadActionBars") end
		if from == "Leatrix_Plus" then DarkMode:SetupLeatrixDestroyFrame() end
		if from == "TrufiGCD" then DarkMode:SetupTrufiGCD() end
		if from == "ForeverDungeonJournal" then DarkMode:SetupForeverDungeonJournal() end
		if not DarkMode.dmTradeFrameHooked and getglobal("TradeFrame") then DarkMode:SetupTradeFrame() end
		if InspectFrame and not inspectFound then
			inspectFound = true
			DarkMode:HookCharacterBorders(InspectFrame)
			DarkMode:After(0.1, function()
				if InspectModelFrame then DarkMode:FindTextures(InspectModelFrame, "frames") end
				if InspectMainHandSlot then
					DarkMode:ForeachRegions(InspectMainHandSlot, function(region, x)
						if x == 14 then
							tinsert(DarkMode:GetFrameTableSpecial(), region) -- CATA
						end
					end, "InspectMainHandSlot")
				end

				local InspectRangedSlot = getglobal("InspectRangedSlot")
				if InspectRangedSlot then
					DarkMode:ForeachRegions(InspectRangedSlot, function(region, x)
						if x == 14 then
							tinsert(DarkMode:GetFrameTableSpecial(), region) -- CATA
						end
					end, "InspectRangedSlot")
				end

				for index, frame in pairs(DarkMode:GetFrameTableSpecial()) do
					DarkMode:UpdateColor(frame, "frames")
				end
			end, "Inspect Found")
		end

		DarkMode:AddonsSearch(from)
	elseif event == "START_LOOT_ROLL" then
		DarkMode:After(0.1, function()
			DarkMode:Debug(5, "GroupLootUpdate")
			DarkMode:GroupLootUpdate()
		end, "START_LOOT_ROLL")
	end
end

function DarkMode:GroupLootUpdate()
	for i, name in pairs(DarkMode:GetGroupLootTable()) do
		local gf = _G[name]
		if gf then
			DarkMode:UpdateColor(gf, "ui")
			for x, v in pairs(DarkMode:GetDMRepeatingFrames2()) do
				local texture = gf[v]
				if texture then DarkMode:UpdateColor(texture, "ui") end
			end
		end
	end
end

function DarkMode:UpdateVigor()
	if UIWidgetPowerBarContainerFrame == nil then return end
	DarkMode:ForeachChildren(UIWidgetPowerBarContainerFrame, function(child)
		if child.DecorLeft and not DarkMode:IsForbidden(child.DecorLeft) and child.DecorLeft.GetAtlas then
			local ok, atlas = pcall(child.DecorLeft.GetAtlas, child.DecorLeft)
			if ok and not DarkMode:IsSecret(atlas) and type(atlas) == "string" and string.find(atlas, "vigor", 1, true) then
				DarkMode:UpdateColor(child.DecorLeft, "ui")
				DarkMode:UpdateColor(child.DecorRight, "ui")
			end
		end

		DarkMode:ForeachChildren(child, function(cchild)
			if cchild.Frame and not DarkMode:IsForbidden(cchild.Frame) and cchild.Frame.GetAtlas then
				local ok, atlas = pcall(cchild.Frame.GetAtlas, cchild.Frame)
				if ok and not DarkMode:IsSecret(atlas) and type(atlas) == "string" and string.find(atlas, "vigor", 1, true) then DarkMode:UpdateColor(cchild.Frame, "ui") end
			end
		end, "UpdateVigor 2")
	end, "UpdateVigor 1")
end

local vigor = CreateFrame("Frame")
vigor:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
vigor:RegisterEvent("PLAYER_ENTERING_WORLD")
vigor:SetScript("OnEvent", function(sel, event)
	if event == "PLAYER_ENTERING_WORLD" then
		DarkMode:SetupUIWidgetContainers()
		DarkMode:SetupTimerTracker()
		DarkMode:UpdateActionBarPageSwitcher()
		DarkMode:UpdateBuffCollapseButton()
		DarkMode:UpdateSpellDarkening(true)
		DarkMode:After(1.1, function()
			DarkMode:Debug(5, "UpdateVigor 1")
			DarkMode:UpdateVigor()
			DarkMode:SetupUIWidgetContainers()
			DarkMode:SetupTimerTracker()
			DarkMode:UpdateActionBarPageSwitcher()
			DarkMode:UpdateBuffCollapseButton()
		end, "PLAYER_ENTERING_WORLD")
	elseif event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
		DarkMode:After(0.26, function()
			DarkMode:Debug(5, "UpdateVigor 2")
			DarkMode:UpdateVigor()
		end, "PLAYER_MOUNT_DISPLAY_CHANGED")
	end
end)

DarkMode:After(1, function()
	if not DarkMode:IsAddOnLoaded("DragonflightUI") then return end
	for _, frameName in ipairs({"TargetFrame", "TargetFrameToT", "FocusFrame", "FocusFrameToT"}) do
		local frame = _G[frameName]
		if frame then
			for _, part in ipairs({"Border", "Background"}) do
				local texture = DarkMode:FindTextures(frame, "uf", "DragonflightUI" .. frameName .. part)
				if texture then DarkMode:UpdateColor(texture, "uf") end
			end
		end
	end
end, "DragonflightUIFix")

local f = CreateFrame("Frame")
f:SetScript("OnEvent", DarkMode.Event)
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("START_LOOT_ROLL")
f.incombat = false
if false then
	C_Timer.After(1, function()
		DarkMode:SetDebug(true)
		DarkMode:DrawDebug("DarkMode DrawDebug", function()
			local text = ""
			for i, v in pairs(DarkMode:GetCountAfter()) do
				if v > 100 then text = text .. i .. ": " .. v .. "\n" end
			end
			return text
		end, 14, 1440, 1440, "CENTER", UIParent, "CENTER", 400, 0)
	end)
end
