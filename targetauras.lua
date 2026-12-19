local _, DarkMode = ...
local TA = {
	["frames"] = {},
	["styleCache"] = {},
	["assetMapCache"] = {},
	["small"] = 17,
	["large"] = 21,
	["scaleMin"] = 75,
	["scaleMax"] = 200,
	["scaleDefault"] = 100,
	["spacing"] = 3,
	["lineSize"] = 122,
	["totLineSize"] = 101,
	["groups"] = {
		{
			["key"] = "FirstMine",
			["layoutIndex"] = 1,
			["forceNewLine"] = false
		},
		{
			["key"] = "FirstShowAll",
			["layoutIndex"] = 2,
			["forceNewLine"] = false
		},
		{
			["key"] = "FirstOther",
			["layoutIndex"] = 3,
			["forceNewLine"] = false
		},
		{
			["key"] = "Second",
			["layoutIndex"] = 4,
			["forceNewLine"] = true
		}
	},
	["startX"] = 5,
	["startY"] = 9,
	["mirroredStartY"] = -6,
	["maxBuffs"] = 32,
	["maxDebuffs"] = 16,
	["dispelKeys"] = {"None", "", "Magic", "Curse", "Disease", "Poison", "Enrage", "Bleed"},
	["glowFlipbookAtlas"] = "UI-HUD-ActionBar-Proc-Loop-Flipbook",
	["glowFlipbookScale"] = 1.72,
	["glowFlipbookRows"] = 6,
	["glowFlipbookCols"] = 5,
	["glowFlipbookFrames"] = 30,
	["glowFlipbookDuration"] = 1,
	["glowAtlas"] = "UI-HUD-RotationHelper-ProcAltGlow",
	["glowAtlasScale"] = 1.32,
	["glowFallbackAsset"] = "Interface\\SpellActivationOverlay\\IconAlert",
	["glowFallbackScale"] = 2,
	["glowFallbackCoords"] = {
		["left"] = 0.00781250,
		["right"] = 0.50781250,
		["top"] = 0.53515625,
		["bottom"] = 0.78515625
	},
	["glowStrength"] = 1,
	["glowDefault"] = {0.2, 0.6, 1, 1},
	["glowColors"] = {
		["TARGETAURAPURGEGLOW"] = "CUSTOMTARGETAURAPURGEC",
		["TARGETAURADISPELGLOW"] = "CUSTOMTARGETAURADISPELC"
	}
}

function DarkMode:EnsureTargetAuraGlowColors()
	if type(DMTAB) ~= "table" then return end
	for _, colorKey in pairs(TA.glowColors) do
		if DMTAB[colorKey .. "_r"] == nil then
			DMTAB[colorKey .. "_r"], DMTAB[colorKey .. "_g"], DMTAB[colorKey .. "_b"], DMTAB[colorKey .. "_a"] = unpack(TA.glowDefault)
		end
	end
end

function DarkMode:GetTargetAuraGlowColorKey(key)
	return TA.glowColors[key]
end

function DarkMode:GetTargetAuraScaleRange()
	return TA.scaleMin, TA.scaleMax, TA.scaleDefault
end

function DarkMode:GetTargetAuraScale()
	local value = tonumber(DarkMode:DMGV("TARGETAURASCALE", TA.scaleDefault)) or TA.scaleDefault
	if value < TA.scaleMin then
		value = TA.scaleMin
	elseif value > TA.scaleMax then
		value = TA.scaleMax
	end

	return value
end

function DarkMode:GetTargetAuraSizes()
	local scale = DarkMode:GetTargetAuraScale() / 100
	local small = math.max(1, math.floor(TA.small * scale + 0.5))
	local large = math.max(1, math.floor(TA.large * scale + 0.5))
	return small, large
end

function TA:GetGroupSize(key)
	local small, large = DarkMode:GetTargetAuraSizes()
	return key == "FirstMine" and large or small
end

function TA:GetStealableSize(size)
	return math.floor(size * (24 / TA.small) + 0.5)
end

function TA:GetMaxLineSize(frame, tot)
	return tot and (frame.TOT_AURA_ROW_WIDTH or TA.totLineSize) or TA.lineSize
end

function TA:BuildGroupLayout(size, layoutIndex, forceNewLine)
	local spacing = TA.spacing
	return {
		["elementSpacing"] = spacing,
		["lineSpacing"] = spacing,
		["groupSpacing"] = 0,
		["groupLineSpacing"] = spacing,
		["forceNewLine"] = forceNewLine,
		["elementWidth"] = size,
		["elementHeight"] = size,
		["layoutIndex"] = layoutIndex
	}
end

function TA:IsRestricted()
	if type(GetBuildOption) ~= "function" then return false end
	local ok, value = pcall(GetBuildOption, "RestrictedAuraAPI")
	return ok and value == true
end

function TA:IsSupported()
	return AuraUtil and AuraUtil.AuraFilters and AuraUtil.IsValidFilterString and AnchorUtil and AnchorUtil.FlowDirection and Enum and Enum.CustomAuraButtonDispelTypeTextureStyle ~= nil
end

function TA:Bool(func, ...)
	local ok, value = pcall(func, ...)
	if not ok or DarkMode:IsSecret(value) then return nil end
	return value
end

function TA:Filter(...)
	local parts = {}
	for index = 1, select("#", ...) do
		local part = select(index, ...)
		if part then parts[#parts + 1] = part end
	end

	local filter = table.concat(parts, "|")
	if AuraUtil.IsValidFilterString(filter) then return filter end
	return nil
end

function DarkMode:IsTargetAuraGlowAnimated()
	return DarkMode:IsEnabled("TARGETAURAGLOWANIMATED", true) and true or false
end

function DarkMode:GetTargetAuraGlowStyle(animated)
	if animated == nil then animated = DarkMode:IsTargetAuraGlowAnimated() end
	local key = animated and "anim" or "static"
	local style = TA.styleCache[key]
	if style == nil then
		style = TA:BuildGlowStyle(animated)
		TA.styleCache[key] = style
	end

	return style
end

function TA:BuildGlowStyle(animated)
	if C_Texture and C_Texture.GetAtlasInfo then
		if animated and C_Texture.GetAtlasInfo(TA.glowFlipbookAtlas) then
			return {
				["asset"] = TA.glowFlipbookAtlas,
				["isAtlas"] = true,
				["isFlipbook"] = true,
				["rows"] = TA.glowFlipbookRows,
				["cols"] = TA.glowFlipbookCols,
				["frames"] = TA.glowFlipbookFrames,
				["duration"] = TA.glowFlipbookDuration,
				["scale"] = TA.glowFlipbookScale,
				["desaturate"] = true,
				["strength"] = TA.glowStrength
			}
		end

		if C_Texture.GetAtlasInfo(TA.glowAtlas) then
			return {
				["asset"] = TA.glowAtlas,
				["isAtlas"] = true,
				["scale"] = TA.glowAtlasScale,
				["desaturate"] = true,
				["strength"] = TA.glowStrength
			}
		end
	end

	return {
		["asset"] = TA.glowFallbackAsset,
		["isAtlas"] = false,
		["scale"] = TA.glowFallbackScale,
		["texCoords"] = TA.glowFallbackCoords,
		["desaturate"] = false,
		["strength"] = TA.glowStrength
	}
end

function DarkMode:AttachTargetAuraGlowAnimation(owner, texture, style)
	if not owner or not texture or not style or not style.isFlipbook or type(owner.CreateAnimationGroup) ~= "function" then return nil end
	local anim = owner:CreateAnimationGroup()
	anim:SetLooping("REPEAT")
	local flip = anim:CreateAnimation("FlipBook")
	if not flip then return nil end
	flip:SetTarget(texture)
	flip:SetDuration(style.duration or 1)
	flip:SetFlipBookRows(style.rows or 6)
	flip:SetFlipBookColumns(style.cols or 5)
	flip:SetFlipBookFrames(style.frames or 30)
	if flip.SetFlipBookFrameWidth then flip:SetFlipBookFrameWidth(0) end
	if flip.SetFlipBookFrameHeight then flip:SetFlipBookFrameHeight(0) end
	return anim
end

function TA:CreateAssetMap(asset, texCoords)
	local cached = TA.assetMapCache[asset]
	if cached and cached.texCoords == texCoords then return cached.map end
	local assets = {}
	for _, dispelKey in ipairs(TA.dispelKeys) do
		assets[dispelKey] = {
			["asset"] = asset,
			["useAtlasSize"] = false,
			["texCoords"] = texCoords
		}
	end

	TA.assetMapCache[asset] = {
		["texCoords"] = texCoords,
		["map"] = assets
	}

	return assets
end

function TA:CreateColorMap(r, g, b)
	if not CreateColor or r == nil or g == nil or b == nil then return nil end
	local color = CreateColor(r, g, b)
	local colors = {}
	for _, dispelKey in ipairs(TA.dispelKeys) do
		colors[dispelKey] = color
	end

	return colors
end

function TA:BuildGlowOptions(entry, useAnim)
	local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
	local usePreserve = useAnim and entry.animStyle and entry.animStyle.isFlipbook and styles.PreserveAsset ~= nil
	local opts = {
		["style"] = usePreserve and styles.PreserveAsset or styles.CustomAsset,
		["showWhenHarmful"] = entry.baseOptions.showWhenHarmful,
		["showWhenHelpful"] = entry.baseOptions.showWhenHelpful,
		["showWithoutDispelType"] = entry.baseOptions.showWithoutDispelType,
		["stealableFilter"] = entry.baseOptions.stealableFilter
	}

	if not usePreserve then opts["customDispelAssetMap"] = entry.staticAssets end
	local r, g, b, a = DarkMode:GetCustomColor(TA.glowColors[entry.key])
	local mult = (a or 1) * TA.glowStrength
	local colors = TA:CreateColorMap(r * mult, g * mult, b * mult)
	if colors then opts["customDispelColorMap"] = colors end
	return opts, r, g, b, mult
end

function TA:SchedulePendingGlows()
	TA.pendingGlows = true
	if TA.pendingFrame == nil then
		TA.pendingFrame = CreateFrame("Frame")
		TA.pendingFrame:SetScript("OnEvent", function(sel)
			sel:UnregisterEvent("PLAYER_REGEN_ENABLED")
			if TA.pendingGlows then
				TA.pendingGlows = nil
				DarkMode:UpdateTargetAuraSizes()
				DarkMode:UpdateTargetAuraBorders()
				DarkMode:UpdateTargetAuraGlows()
			end
		end)
	end

	TA.pendingFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
end

function TA:SyncIconMask(entry, shouldMask)
	local button = entry.button
	local icon = button and button.Icon
	if not button or not icon then return end
	if shouldMask then
		if not entry.mask and button.CreateMaskTexture and icon.AddMaskTexture then
			local ok, mask = pcall(button.CreateMaskTexture, button)
			if ok and mask then
				mask:SetTexture("Interface\\AddOns\\DarkMode\\media\\defaultbuff2_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				mask:SetAllPoints(icon)
				entry.mask = mask
				entry.maskApplied = false
			end
		end

		if entry.mask and not entry.maskApplied and icon.AddMaskTexture and pcall(icon.AddMaskTexture, icon, entry.mask) then entry.maskApplied = true end
	elseif entry.mask and entry.maskApplied and icon.RemoveMaskTexture and pcall(icon.RemoveMaskTexture, icon, entry.mask) then
		entry.maskApplied = false
	end

	if DarkMode.SyncSpellDimOverlay then DarkMode:SyncSpellDimOverlay(button) end
end

function TA:ApplyBorder(entry)
	local button = entry.button
	local border = entry.texture
	local enabled = DarkMode:IsEnabled("MASKBUFFSANDDEBUFFS", true) and true or false
	local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
	if not styles or not styles.CustomAsset then return end
	if entry.active then
		local okRemove = pcall(button.RemoveDispelTypeTexture, button, border)
		if not okRemove then
			TA:SchedulePendingGlows()
			return
		end

		entry.active = false
	end

	if not enabled then
		TA:SyncIconMask(entry, false)
		if not pcall(border.Hide, border) then TA:SchedulePendingGlows() end
		return
	end

	local thin = DarkMode:IsEnabled("THINBORDERS", false)
	TA:SyncIconMask(entry, not thin)
	local path = "Interface\\AddOns\\DarkMode\\media\\" .. (thin and "border_thin" or "defaultbuff2")
	local opts = {
		["style"] = styles.CustomAsset,
		["showWhenHarmful"] = false,
		["showWhenHelpful"] = true,
		["showWithoutDispelType"] = true,
		["customDispelAssetMap"] = TA:CreateAssetMap(path)
	}

	local r, g, b = DarkMode:GetTypeColor("buffsanddebuffs")
	local colors = TA:CreateColorMap(r, g, b)
	if colors then opts["customDispelColorMap"] = colors end
	local ok = pcall(button.AddDispelTypeTexture, button, border, opts)
	if not ok and opts["customDispelColorMap"] then
		opts["customDispelColorMap"] = nil
		ok = pcall(button.AddDispelTypeTexture, button, border, opts)
		if ok and r and g and b then pcall(border.SetVertexColor, border, r, g, b, 1) end
	end

	if ok then
		entry.active = true
	else
		pcall(border.Hide, border)
		TA:SchedulePendingGlows()
	end
end

function DarkMode:UpdateTargetAuraBorders()
	for _, host in pairs(TA.frames) do
		for _, entry in ipairs(host.borders) do
			TA:ApplyBorder(entry)
		end
	end
end

function TA:CreateGlowTexture(button, size, style)
	local glow = button:CreateTexture(nil, "BACKGROUND", nil, -2)
	glow:SetSize(size * style.scale, size * style.scale)
	glow:SetPoint("CENTER", button, "CENTER", 0, 0)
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

function TA:ApplyGlow(entry)
	local button = entry.button
	local enabled = DarkMode:IsEnabled(entry.key, false) and true or false
	local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
	local useAnim = DarkMode:IsTargetAuraGlowAnimated() and entry.animGlow ~= nil and styles and styles.PreserveAsset ~= nil
	local targetGlow = useAnim and entry.animGlow or entry.staticGlow
	if enabled and targetGlow then
		if entry.fallback and entry.fallbackActive then
			local okRemove = pcall(button.RemoveDispelTypeTexture, button, entry.fallback)
			local okHide = pcall(entry.fallback.Hide, entry.fallback)
			if not okRemove then
				TA:SchedulePendingGlows()
				return
			end

			entry.fallbackActive = false
			if not okHide then TA:SchedulePendingGlows() end
		end

		if entry.activeGlow then
			local oldGlow = entry.activeGlow
			local okRemove = pcall(button.RemoveDispelTypeTexture, button, oldGlow)
			if not okRemove then
				TA:SchedulePendingGlows()
				return
			end

			entry.activeGlow = nil
			if oldGlow ~= targetGlow and not pcall(oldGlow.Hide, oldGlow) then TA:SchedulePendingGlows() end
		end

		local opts, r, g, b, mult = TA:BuildGlowOptions(entry, useAnim)
		local ok = pcall(button.AddDispelTypeTexture, button, targetGlow, opts)
		if not ok and opts["customDispelColorMap"] then
			opts["customDispelColorMap"] = nil
			ok = pcall(button.AddDispelTypeTexture, button, targetGlow, opts)
			if ok then pcall(targetGlow.SetVertexColor, targetGlow, r, g, b, mult) end
		end

		if ok then
			entry.activeGlow = targetGlow
		else
			pcall(targetGlow.Hide, targetGlow)
			TA:SchedulePendingGlows()
		end
	else
		if entry.activeGlow then
			local oldGlow = entry.activeGlow
			local okRemove = pcall(button.RemoveDispelTypeTexture, button, oldGlow)
			local okHide = pcall(oldGlow.Hide, oldGlow)
			if not okRemove then
				TA:SchedulePendingGlows()
				return
			end

			entry.activeGlow = nil
			if not okHide then TA:SchedulePendingGlows() end
		end

		if entry.fallback and not entry.fallbackActive then
			if pcall(button.AddDispelTypeTexture, button, entry.fallback, entry.fallbackOptions) then
				entry.fallbackActive = true
			else
				TA:SchedulePendingGlows()
			end
		end
	end
end

function TA:AddGlow(host, button, size, key, baseOptions, fallback, fallbackOptions, groupKey)
	local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
	local staticGlow = nil
	local staticStyle = nil
	local staticAssets = nil
	local animGlow = nil
	local animStyle = nil
	if styles.CustomAsset then
		DarkMode:EnsureTargetAuraGlowColors()
		staticStyle = DarkMode:GetTargetAuraGlowStyle(false)
		staticAssets = TA:CreateAssetMap(staticStyle.asset, staticStyle.texCoords)
		staticGlow = TA:CreateGlowTexture(button, size, staticStyle)
		local flipStyle = DarkMode:GetTargetAuraGlowStyle(true)
		if flipStyle.isFlipbook then
			animStyle = flipStyle
			animGlow = TA:CreateGlowTexture(button, size, animStyle)
			local anim = DarkMode:AttachTargetAuraGlowAnimation(button, animGlow, animStyle)
			if anim then
				local ok = type(button.AddAuraShownAnimation) == "function" and pcall(button.AddAuraShownAnimation, button, anim)
				if not ok then anim:Play() end
			end
		end
	end

	local entry = {
		["button"] = button,
		["groupKey"] = groupKey,
		["staticGlow"] = staticGlow,
		["staticStyle"] = staticStyle,
		["staticAssets"] = staticAssets,
		["animGlow"] = animGlow,
		["animStyle"] = animStyle,
		["activeGlow"] = nil,
		["baseOptions"] = baseOptions,
		["fallback"] = fallback,
		["fallbackOptions"] = fallbackOptions,
		["fallbackActive"] = false,
		["key"] = key
	}

	host.glows[#host.glows + 1] = entry
	TA:ApplyGlow(entry)
end

function DarkMode:UpdateTargetAuraGlows()
	DarkMode:EnsureTargetAuraGlowColors()
	for _, host in pairs(TA.frames) do
		for _, entry in ipairs(host.glows) do
			TA:ApplyGlow(entry)
		end
	end
end

function TA:ApplySizes(host)
	local container = host.container
	local failed = false
	for _, group in ipairs(TA.groups) do
		local size = TA:GetGroupSize(group.key)
		local layout = TA:BuildGroupLayout(size, group.layoutIndex, group.forceNewLine)
		if type(container.SetAuraGroupLayout) == "function" and not pcall(container.SetAuraGroupLayout, container, group.key, layout) then failed = true end
	end

	for _, entry in ipairs(host.buttons) do
		local size = TA:GetGroupSize(entry.key)
		if not pcall(entry.button.SetSize, entry.button, size, size) then failed = true end
		if entry.stealable then
			local stealSize = TA:GetStealableSize(size)
			if not pcall(entry.stealable.SetSize, entry.stealable, stealSize, stealSize) then failed = true end
		end
	end

	for _, entry in ipairs(host.glows) do
		local size = TA:GetGroupSize(entry.groupKey)
		if entry.staticGlow and entry.staticStyle then
			local glowSize = size * entry.staticStyle.scale
			if not pcall(entry.staticGlow.SetSize, entry.staticGlow, glowSize, glowSize) then failed = true end
		end

		if entry.animGlow and entry.animStyle then
			local glowSize = size * entry.animStyle.scale
			if not pcall(entry.animGlow.SetSize, entry.animGlow, glowSize, glowSize) then failed = true end
		end
	end

	local tot = host.frame.totFrame and host.frame.totFrame:IsShown()
	local maxLineSize = TA:GetMaxLineSize(host.frame, tot)
	if not pcall(container.SetFlowLayoutMaximumLineSize, container, maxLineSize) then failed = true end
	if not pcall(container.UpdateAllAuras, container) then failed = true end
	if failed then TA:SchedulePendingGlows() end
end

function DarkMode:UpdateTargetAuraSizes()
	for _, host in pairs(TA.frames) do
		TA:ApplySizes(host)
	end
end

function TA:InitButton(host, button, key)
	local size = TA:GetGroupSize(key)
	button:SetSize(size, size)
	if button.SetFlattensRenderLayers then button:SetFlattensRenderLayers(true) end
	local icon = button:CreateTexture(nil, "BACKGROUND", nil, 0)
	icon:SetAllPoints(button)
	button.Icon = icon
	button:SetIcon(icon)
	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(button)
	cooldown:SetReverse(true)
	cooldown:SetDrawEdge(true)
	cooldown:SetHideCountdownNumbers(true)
	button:SetDurationCooldown(cooldown)
	local overlay = CreateFrame("Frame", nil, button)
	overlay:SetAllPoints(button)
	overlay:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
	local border = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
	border:SetAllPoints(button)
	border:Hide()
	button.dmAuraBorder = border
	local borderEntry = {
		["button"] = button,
		["texture"] = border,
		["active"] = false
	}

	host.borders[#host.borders + 1] = borderEntry
	TA:ApplyBorder(borderEntry)
	if DarkMode.RegisterSpellDimAuraButton then DarkMode:RegisterSpellDimAuraButton(button, true) end
	local dispel = overlay:CreateTexture(nil, "OVERLAY", nil, 0)
	dispel:SetTexture("Interface\\Buttons\\UI-Debuff-Overlays")
	dispel:SetTexCoord(0.296875, 0.5703125, 0, 0.515625)
	dispel:SetPoint("TOPLEFT", button, "TOPLEFT", -1, 1)
	dispel:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, -1)
	button:AddDispelTypeTexture(dispel, {
		["style"] = styles.PreserveAsset,
		["showWhenHarmful"] = true,
		["showWhenHelpful"] = false,
		["showWithoutDispelType"] = true
	})

	local stealable = nil
	if key == "Second" then
		TA:AddGlow(host, button, size, "TARGETAURADISPELGLOW", {
			["showWhenHarmful"] = true,
			["showWhenHelpful"] = false,
			["showWithoutDispelType"] = false
		}, nil, nil, key)

		local stealableOptions = nil
		if styles.CustomAsset and Enum.CustomAuraButtonDispelTypeStealableFilter then
			local stealSize = TA:GetStealableSize(size)
			stealable = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
			stealable:SetSize(stealSize, stealSize)
			stealable:SetPoint("CENTER", button, "CENTER", 0, 0)
			stealable:SetBlendMode("ADD")
			stealable:Hide()
			stealableOptions = {
				["style"] = styles.CustomAsset,
				["showWhenHarmful"] = false,
				["showWhenHelpful"] = true,
				["showWithoutDispelType"] = true,
				["stealableFilter"] = Enum.CustomAuraButtonDispelTypeStealableFilter.Stealable,
				["customDispelAssetMap"] = TA:CreateAssetMap("Interface\\TargetingFrame\\UI-TargetingFrame-Stealable")
			}
		end

		TA:AddGlow(host, button, size, "TARGETAURAPURGEGLOW", {
			["showWhenHarmful"] = false,
			["showWhenHelpful"] = true,
			["showWithoutDispelType"] = false
		}, stealable, stealableOptions, key)
	end

	host.buttons[#host.buttons + 1] = {
		["button"] = button,
		["key"] = key,
		["stealable"] = stealable
	}

	local count = overlay:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	count:SetJustifyH("RIGHT")
	count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 1, 0)
	count:SetShown(host.showCount ~= false)
	button:SetApplicationCount(count)
	host.counts[#host.counts + 1] = count
	if button.SetCancelAuraButtons then button:SetCancelAuraButtons(nil) end
end

function TA:AddGroup(host, key, size, layoutIndex, forceNewLine)
	host.container:AddAuraGroup(key, AuraUtil.AuraFilters.Helpful, {
		["maxFrameCount"] = 0,
		["initializeFrame"] = function(button)
			pcall(TA.InitButton, TA, host, button, key)
		end,
		["layout"] = TA:BuildGroupLayout(size, layoutIndex, forceNewLine)
	})
end

function TA:GetCVarBool(name)
	if type(GetCVarBool) == "function" then return TA:Bool(GetCVarBool, name) == true end
	if C_CVar and type(C_CVar.GetCVarBool) == "function" then return TA:Bool(C_CVar.GetCVarBool, name) == true end
	return false
end

function TA:RegisterCVarWatch()
	if TA.cvarWatched then return end
	if CVarCallbackRegistry and type(CVarCallbackRegistry.RegisterCallback) == "function" then
		TA.cvarWatched = true
		CVarCallbackRegistry:RegisterCallback("noBuffDebuffFilterOnTarget", function()
			for _, host in pairs(TA.frames) do
				pcall(TA.Configure, TA, host)
			end
		end)
	end
end

function TA:ShouldHideOtherDebuffs(unit, friendly)
	if friendly then return false end
	if TA:GetCVarBool("noBuffDebuffFilterOnTarget") then return false end
	if TA:Bool(UnitIsUnit, "player", unit) then return false end
	if TA:Bool(UnitIsPlayer, unit) then return false end
	if UnitIsOtherPlayersPet and TA:Bool(UnitIsOtherPlayersPet, unit) then return false end
	return true
end

function TA:BuffsDisabled()
	if not C_GameRules or not C_GameRules.IsGameRuleActive or not Enum.GameRule or not Enum.GameRule.TargetFrameBuffsDisabled then return false end
	return TA:Bool(C_GameRules.IsGameRuleActive, Enum.GameRule.TargetFrameBuffsDisabled) == true
end

function TA:SetGroup(container, key, filter, maxCount, candidates)
	local enabled = filter ~= nil and maxCount ~= nil and maxCount > 0
	if not enabled then maxCount = 0 end
	if filter then container:SetAuraGroupFilterString(key, filter) end
	container:SetAuraGroupCandidateFilters(key, enabled and candidates or nil)
	container:SetAuraGroupMaxFrameCount(key, maxCount)
	if type(container.SetAuraGroupEnabled) == "function" then container:SetAuraGroupEnabled(key, enabled) end
end

function TA:Configure(host)
	local frame = host.frame
	local container = host.container
	local unit = host.unit
	local AF = AuraUtil.AuraFilters
	local friendly = TA:Bool(UnitIsFriend, "player", unit) == true
	local maxBuffs = frame.maxBuffs or TA.maxBuffs
	local maxDebuffs = frame.maxDebuffs or TA.maxDebuffs
	if TA:BuffsDisabled() then maxBuffs = 0 end
	local helpful = AF.Helpful
	local harmful = AF.Harmful
	local nameplate = AF.IncludeNameplateOnly
	local player = AF.Player
	local notPlayer = (AuraUtil.AuraFilterNegationPrefix or "!") .. player
	local canSplit = TA:Filter(helpful, notPlayer) ~= nil
	if friendly then
		if canSplit then
			TA:SetGroup(container, "FirstMine", TA:Filter(helpful, player), maxBuffs, {
				["isFromPlayerOrPlayerPet"] = true
			})
			TA:SetGroup(container, "FirstShowAll", nil, 0)
			TA:SetGroup(container, "FirstOther", TA:Filter(helpful, notPlayer), maxBuffs)
		else
			TA:SetGroup(container, "FirstMine", nil, 0)
			TA:SetGroup(container, "FirstShowAll", nil, 0)
			TA:SetGroup(container, "FirstOther", TA:Filter(helpful), maxBuffs)
		end

		TA:SetGroup(container, "Second", TA:Filter(harmful, nameplate), maxDebuffs)
	else
		local hideOthers = TA:ShouldHideOtherDebuffs(unit, friendly)
		if hideOthers then
			if canSplit then
				TA:SetGroup(container, "FirstMine", TA:Filter(harmful, player, nameplate), maxDebuffs, {
					["isFromPlayerOrPlayerPet"] = true
				})
				TA:SetGroup(container, "FirstShowAll", TA:Filter(harmful, notPlayer, nameplate), maxDebuffs, {
					["isFromPlayerOrPlayerPet"] = true,
					["nameplateShowAll"] = true
				})
				TA:SetGroup(container, "FirstOther", TA:Filter(harmful, notPlayer, nameplate), maxDebuffs, {
					["isFromPlayerOrPlayerPet"] = false
				})
			else
				TA:SetGroup(container, "FirstMine", TA:Filter(harmful, player, nameplate), maxDebuffs, {
					["isFromPlayerOrPlayerPet"] = true,
					["nameplateShowAll"] = false
				})
				TA:SetGroup(container, "FirstShowAll", TA:Filter(harmful, nameplate), maxDebuffs, {
					["isFromPlayerOrPlayerPet"] = true,
					["nameplateShowAll"] = true
				})
				TA:SetGroup(container, "FirstOther", TA:Filter(harmful, nameplate), maxDebuffs, {
					["isFromPlayerOrPlayerPet"] = false
				})
			end
		elseif canSplit then
			TA:SetGroup(container, "FirstMine", TA:Filter(harmful, player, nameplate), maxDebuffs, {
				["isFromPlayerOrPlayerPet"] = true
			})
			TA:SetGroup(container, "FirstShowAll", nil, 0)
			TA:SetGroup(container, "FirstOther", TA:Filter(harmful, notPlayer, nameplate), maxDebuffs)
		else
			TA:SetGroup(container, "FirstMine", nil, 0)
			TA:SetGroup(container, "FirstShowAll", nil, 0)
			TA:SetGroup(container, "FirstOther", TA:Filter(harmful, nameplate), maxDebuffs)
		end

		TA:SetGroup(container, "Second", TA:Filter(helpful), maxBuffs)
	end

	local showCount = frame.showAuraCount == true
	if host.showCount ~= showCount then
		host.showCount = showCount
		for _, count in ipairs(host.counts) do
			pcall(count.SetShown, count, showCount)
		end
	end

	local tot = frame.totFrame and frame.totFrame:IsShown()
	container:SetFlowLayoutMaximumLineSize(TA:GetMaxLineSize(frame, tot))
	TA:Anchor(host)
	if frame.GetEffectiveScale and UIParent:GetEffectiveScale() > 0 then container:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale()) end
	container:SetFrameStrata(frame:GetFrameStrata())
	container:SetFrameLevel(frame:GetFrameLevel() + 30)
	container:SetShown(frame:IsShown() and (maxBuffs > 0 or maxDebuffs > 0))
	container:UpdateAllAuras()
end

function TA:Anchor(host)
	local frame = host.frame
	local container = host.container
	local anchor = frame.TargetFrameContainer and frame.TargetFrameContainer.FrameTexture or frame
	local mirrored = frame.buffsOnTop == true
	container:ClearAllPoints()
	if mirrored then
		local offsetY = TA.mirroredStartY
		local threat = frame.threatNumericIndicator
		if threat and threat:IsShown() then offsetY = offsetY + threat:GetHeight() end
		container:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", TA.startX, offsetY)
		container:SetFlowLayoutAnchorPoint("BOTTOMLEFT")
		container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Up)
	else
		container:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", TA.startX, TA.startY)
		container:SetFlowLayoutAnchorPoint("TOPLEFT")
		container:SetFlowLayoutGrowthDirection(AnchorUtil.FlowDirection.Right, AnchorUtil.FlowDirection.Down)
	end
end

function TA:Setup(frame, unit)
	if not frame or TA.frames[unit] or not frame.GetAuraContainer then return end
	local blizzard = frame:GetAuraContainer()
	if not blizzard or DarkMode:IsForbidden(blizzard) then return end
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
	if not ok or not container then return end
	local host = {
		["frame"] = frame,
		["unit"] = unit,
		["container"] = container,
		["buttons"] = {},
		["counts"] = {},
		["borders"] = {},
		["glows"] = {}
	}

	TA.frames[unit] = host
	if container.SetFlattensRenderLayers then container:SetFlattensRenderLayers(true) end
	for _, group in ipairs(TA.groups) do
		TA:AddGroup(host, group.key, TA:GetGroupSize(group.key), group.layoutIndex, group.forceNewLine)
	end
	container:SetUnit(unit)
	container:SetEnabled(true)
	blizzard:SetAlpha(0)
	hooksecurefunc(blizzard, "SetAlpha", function(sel, alpha)
		if not DarkMode:IsSecret(alpha) and alpha ~= 0 then sel:SetAlpha(0) end
	end)

	local function Refresh()
		pcall(TA.Configure, TA, host)
	end

	if type(frame.ConfigureAuraContainer) == "function" then hooksecurefunc(frame, "ConfigureAuraContainer", Refresh) end
	if type(frame.UpdateAuraContainerAnchors) == "function" then hooksecurefunc(frame, "UpdateAuraContainerAnchors", function() TA:Anchor(host) end) end
	hooksecurefunc(frame, "SetScale", Refresh)
	frame:HookScript("OnShow", Refresh)
	frame:HookScript("OnHide", function() container:Hide() end)
	TA:RegisterCVarWatch()
	Refresh()
end

function DarkMode:ScanCustomTargetAuraDimButtons()
	if not DarkMode.RegisterSpellDimAuraButton then return end
	for _, host in pairs(TA.frames) do
		for _, entry in ipairs(host.buttons) do
			DarkMode:RegisterSpellDimAuraButton(entry.button, true)
		end
	end
end

function DarkMode:CanReplaceTargetAuras()
	return TA:IsRestricted() and TA:IsSupported() and true or false
end

function DarkMode:IsBBFHandlingTargetAuras()
	return type(BBF) == "table" and type(BetterBlizzFramesDB) == "table" and BetterBlizzFramesDB.playerAuraFiltering and true or false
end

function DarkMode:SetupRestrictedTargetAuras()
	if DarkMode:IsBBFHandlingTargetAuras() then return true end
	if not DarkMode:IsEnabled("REPLACETARGETAURAS", false) or not DarkMode:CanReplaceTargetAuras() then return false end
	pcall(TA.Setup, TA, TargetFrame, "target")
	pcall(TA.Setup, TA, FocusFrame, "focus")
	return TA.frames.target ~= nil or TA.frames.focus ~= nil
end
