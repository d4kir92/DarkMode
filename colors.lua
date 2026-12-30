local _, DarkMode = ...
local DMColorModeValues = {
	["Dimmed"] = {0.5, 0.5, 0.5, 1},
	["Dark"] = {0.360, 0.360, 0.360, 1},
	["More Dark"] = {0.200, 0.200, 0.200, 1},
	["Darker"] = {0.140, 0.140, 0.140, 1},
	["More Darker"] = {0.080, 0.080, 0.080, 1},
	["Black"] = {0.000, 0.000, 0.000, 1},
	["Default"] = {1, 1, 1, 1},
}

function DarkMode:GetColor(id, name)
	local colorMode = DarkMode:GetColorModes()[id]
	local value = DMColorModeValues[colorMode]
	if value then
		return value[1], value[2], value[3], value[4]
	elseif colorMode == "ClassColor" then
		local _, PlayerClassEng, _ = UnitClass("PLAYER")
		local r, g, b, _ = DarkMode:GetClassColor(PlayerClassEng)
		return r, g, b, 1
	elseif colorMode == "TargetClassColor" then
		return DarkMode:GetUnitColor("target")
	elseif colorMode == "Off" then
		return nil, nil, nil, nil
	elseif colorMode == "Custom" then
		return DarkMode:GetCustomColor(name)
	end

	DarkMode:INFO("[GetColor] Missing colorMode", colorMode)
	return 1.000, 0.000, 0.000, 0.3
end

function DarkMode:GetCustomColor(name)
	if name == nil then return 1, 1, 1, 0.5 end
	local r = DMTAB[name .. "_r"]
	local g = DMTAB[name .. "_g"]
	local b = DMTAB[name .. "_b"]
	local a = DMTAB[name .. "_a"]
	if r and g and b and a then
		return r, g, b, a
	else
		return 1, 1, 1, 0.5
	end
end

function DarkMode:SetCustomColor(name, r, g, b, a)
	DMTAB[name .. "_r"] = r
	DMTAB[name .. "_g"] = g
	DMTAB[name .. "_b"] = b
	DMTAB[name .. "_a"] = a
	DarkMode:InvalidateColorCache()
	DarkMode:UpdateColors()
end

local dmBrighterTextures = setmetatable({}, {__mode = "k"})
local dmBrighterCache = setmetatable({}, {__mode = "k"})
function DarkMode:AddBrighterTexture(texture)
	if texture == nil or DarkMode:IsForbidden(texture) then return end
	dmBrighterTextures[texture] = true
	dmBrighterCache[texture] = true
end

function DarkMode:GetBrighterColor(r, g, b, a, texture)
	if r == nil or g == nil or b == nil then return r, g, b, a end
	if texture then
		local brighter = dmBrighterCache[texture]
		if brighter == nil then
			if dmBrighterTextures[texture] then
				brighter = true
			else
				local name = DarkMode:GetName(texture)
				brighter = name ~= nil and DarkMode:IsBrighterFrame(name) or false
			end

			dmBrighterCache[texture] = brighter
		end

		if brighter then return DarkMode:MClamp(r + 0.4, 0, 1), DarkMode:MClamp(g + 0.4, 0, 1), DarkMode:MClamp(b + 0.4, 0, 1), a end
	end

	return r, g, b, a
end

local DMColorTypeList = {}
local DMColorTypes = {}
local function DMAddColorType(name, key, default, custom)
	local colorType = {
		["name"] = name,
		["key"] = key,
		["default"] = default,
		["custom"] = custom
	}

	tinsert(DMColorTypeList, colorType)
	DMColorTypes[name] = colorType
end

DMAddColorType("ufrep", "COLORMODEAUNFRREPA", "Off", "CUSTOMUFREC")
DMAddColorType("np", "COLORMODENP", 1, "CUSTOMNPC")
DMAddColorType("actionbuttons", "COLORMODEAB", 1, "CUSTOMABC")
DMAddColorType("bags", "COLORMODEBA", 1, "CUSTOMBAC")
DMAddColorType("micromenu", "COLORMODEMI", 1, "CUSTOMMIC")
DMAddColorType("buffsanddebuffs", "COLORMODEBAD", 1, "CUSTOMBADC")
DMAddColorType("ui", "COLORMODE", 1, "CUSTOMUIC")
DMAddColorType("uf", "COLORMODEUNFR", 1, "CUSTOMUFC")
DMAddColorType("btns", "COLORMODEABTNS", "Off", "CUSTOMBTNS")
DMAddColorType("ufdr", "COLORMODEAUNFRDRA", "Off", "CUSTOMUFDRC")
DMAddColorType("ufdrp", "COLORMODEAUNFRDRAP", "Off", "CUSTOMUFDRPC")
DMAddColorType("ufhp", "COLORMODEAUNFRHPA", "Off", "CUSTOMUFHPC")
DMAddColorType("ufpor", "COLORMODEAUNFRPORA", "Off", "CUSTOMUFPORC")
DMAddColorType("tt", "COLORMODETT", 1, "CUSTOMTTC")
DMAddColorType("addons", "COLORMODEFA", 1, "CUSTOMFRAC")
DMAddColorType("frames", "COLORMODEF", 1, "CUSTOMFRC")
DMAddColorType("questbackground", "COLORMODEQUESTBACKGROUND", 0, "CUSTOMQUESTBACKGROUNDC")
function DarkMode:GetColorTypes()
	return DMColorTypeList
end

function DarkMode:IsColorType(typ)
	return typ ~= nil and DMColorTypes[typ] ~= nil
end

local colorCache = {}
function DarkMode:InvalidateColorCache()
	wipe(colorCache)
end

local function DMIsDBReady()
	if DMTAB == nil or DMTAB["PROFILES"] == nil then return false end
	return DMTAB["PROFILES"][DMTAB["CURRENTPROFILE"] or "DEFAULT"] ~= nil
end

local dmDesaturation = setmetatable({}, {__mode = "k"})

function DarkMode:SetTextureDesaturation(texture, source, enabled, skipForbidden)
	if not texture.SetDesaturated or not texture.IsDesaturated or (not skipForbidden and DarkMode:IsForbidden(texture)) then return end
	local state = dmDesaturation[texture]
	if not state then
		if not enabled then return end
		state = {["original"] = texture:IsDesaturated()}
		dmDesaturation[texture] = state
	end

	state[source] = enabled
	if state["grayscale"] or state["button"] then
		if not texture:IsDesaturated() then texture:SetDesaturated(true) end
	else
		texture:SetDesaturated(state["original"])
		dmDesaturation[texture] = nil
	end
end

function DarkMode:UpdateGrayscale(enabled)
	if not enabled then
		for texture in pairs(dmDesaturation) do
			DarkMode:SetTextureDesaturation(texture, "grayscale", false)
		end
	end

	DarkMode:UpdateColors()
end

local dmTextureUnit = setmetatable({}, {__mode = "k"})
local DMTargetClassTypes = {"uf", "ufhp", "ufpor", "ufrep", "ufdr"}

function DarkMode:SetTextureUnit(texture, unit)
	if texture == nil or type(unit) ~= "string" or unit == "" or DarkMode:IsForbidden(texture) then return end
	dmTextureUnit[texture] = unit
end

local function DMInferUnitFromName(name)
	if type(name) ~= "string" or name == "" then return nil end
	if string.find(name, "TargetFrameToT", 1, true) or string.find(name, "TargetofTarget", 1, true) then return "targettarget" end
	if string.find(name, "FocusFrameToT", 1, true) or string.find(name, "TargetofFocus", 1, true) then return "focustarget" end
	if string.find(name, "TargetFrame", 1, true) or string.find(name, "ClassicTarget", 1, true) then return "target" end
	if string.find(name, "FocusFrame", 1, true) or string.find(name, "ClassicFocus", 1, true) then return "focus" end
	if string.find(name, "PlayerFrame", 1, true) or string.find(name, "PlayerPortrait", 1, true) or string.find(name, "ClassicPlayer", 1, true) then return "player" end
	if string.find(name, "PetFrame", 1, true) then return "pet" end
	local partyIdx = string.match(name, "PartyMemberFrame(%d+)") or string.match(name, "PartyFrame%.MemberFrame(%d+)")
	if partyIdx then return "party" .. partyIdx end
	local bossIdx = string.match(name, "Boss(%d+)TargetFrame")
	if bossIdx then return "boss" .. bossIdx end
	return nil
end

function DarkMode:GetTextureUnit(texture, skipForbidden)
	if texture == nil or (not skipForbidden and DarkMode:IsForbidden(texture)) then return nil end
	local cached = dmTextureUnit[texture]
	if cached ~= nil then return cached or nil end
	local cur = texture
	local resolved = nil
	for _ = 1, 8 do
		if cur == nil or cur == UIParent or DarkMode:IsForbidden(cur) then break end
		if cur == TargetFrameToT then
			resolved = "targettarget"
			break
		elseif cur == FocusFrameToT then
			resolved = "focustarget"
			break
		elseif cur == TargetFrame then
			resolved = "target"
			break
		elseif cur == FocusFrame then
			resolved = "focus"
			break
		elseif cur == PlayerFrame then
			resolved = "player"
			break
		elseif cur == PetFrame then
			resolved = "pet"
			break
		end

		local u = type(cur) == "table" and rawget(cur, "unit") or nil
		if type(u) == "string" and u ~= "" and not DarkMode:IsSecret(u) then
			resolved = u
			break
		end

		local name = DarkMode:GetName(cur)
		if name then
			resolved = DMInferUnitFromName(name)
			if resolved then break end
		end

		cur = cur.GetParent and cur:GetParent() or nil
	end

	dmTextureUnit[texture] = resolved or false
	return resolved
end

function DarkMode:GetUnitColor(unit)
	if not unit or not UnitExists or not UnitExists(unit) then
		local _, playerClassEng = UnitClass("PLAYER")
		local r, g, b = DarkMode:GetClassColor(playerClassEng)
		return r, g, b, 1
	end

	local isPlayer = UnitIsPlayer and UnitIsPlayer(unit)
	if not DarkMode:IsSecret(isPlayer) and isPlayer then
		local _, classEng = UnitClass(unit)
		if classEng and not DarkMode:IsSecret(classEng) then
			local r, g, b = DarkMode:GetClassColor(classEng)
			if r and g and b then return r, g, b, 1 end
		end
	end

	if UnitIsTapDenied and not (UnitPlayerControlled and UnitPlayerControlled(unit)) then
		local tapped = UnitIsTapDenied(unit)
		if not DarkMode:IsSecret(tapped) and tapped then return 0.5, 0.5, 0.5, 1 end
	end

	if UnitSelectionColor then
		local ok, r, g, b = pcall(UnitSelectionColor, unit)
		if ok and r and g and b and not DarkMode:IsSecret(r) and not DarkMode:IsSecret(g) and not DarkMode:IsSecret(b) then return r, g, b, 1 end
	end

	if UnitReaction then
		local reaction = UnitReaction(unit, "player")
		if reaction and not DarkMode:IsSecret(reaction) then
			local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[reaction]
			if c then return c.r, c.g, c.b, 1 end
			if reaction >= 5 then
				return 0.0, 1.0, 0.0, 1
			elseif reaction == 4 then
				return 1.0, 1.0, 0.0, 1
			else
				return 1.0, 0.0, 0.0, 1
			end
		end
	end

	return 0.0, 1.0, 0.0, 1
end

function DarkMode:IsTargetClassColorType(typ)
	local colorType = DMColorTypes[typ]
	if colorType == nil then return false end
	local targetModeId = DarkMode:GetColorModeID("TargetClassColor")
	if targetModeId == nil then return false end
	local default = colorType["default"]
	if type(default) == "string" then default = DarkMode:GetColorModeID(default) end
	return DarkMode:DMGV(colorType["key"], default) == targetModeId
end

function DarkMode:HasTargetClassColorMode()
	for i = 1, #DMTargetClassTypes do
		if DarkMode:IsTargetClassColorType(DMTargetClassTypes[i]) then return true end
	end

	return false
end

function DarkMode:GetTargetClassColorTypes()
	return DMTargetClassTypes
end

function DarkMode:GetTypeColor(typ, texture, skipForbidden)
	local questBackground = typ == "questbackground"
	if questBackground and DarkMode:DMGV("COLORMODEQUESTBACKGROUND", 0) == 0 then typ = "frames" end
	local colorType = DMColorTypes[typ]
	if colorType == nil then return nil, nil, nil, nil end
	local cache = colorCache[typ]
	if cache == nil then
		local default = colorType["default"]
		if type(default) == "string" then default = DarkMode:GetColorModeID(default) end
		local mode = DarkMode:DMGV(colorType["key"], default)
		local isTargetClass = mode == DarkMode:GetColorModeID("TargetClassColor")
		local r, g, b, a
		if not isTargetClass then r, g, b, a = DarkMode:GetColor(mode, colorType["custom"]) end
		cache = {
			["r"] = r,
			["g"] = g,
			["b"] = b,
			["a"] = a,
			["isTargetClass"] = isTargetClass,
			["colored"] = mode ~= DarkMode:GetColorModeID("Off"),
			["desaturate"] = DarkMode:IsEnabled("DESATURATE", true)
		}

		if DMIsDBReady() then colorCache[typ] = cache end
	end

	if questBackground and not cache["colored"] then
		if texture then DarkMode:SetTextureDesaturation(texture, "grayscale", false, skipForbidden) end
		if texture and texture.dmQuestBackgroundColor then return unpack(texture.dmQuestBackgroundColor) end
		return 1, 1, 1, 1
	end

	if cache["colored"] and cache["desaturate"] and texture then DarkMode:SetTextureDesaturation(texture, "grayscale", true, skipForbidden) end
	if cache["isTargetClass"] then
		local unit = texture and DarkMode:GetTextureUnit(texture, skipForbidden) or "target"
		local ur, ug, ub, ua = DarkMode:GetUnitColor(unit)
		return DarkMode:GetBrighterColor(ur, ug, ub, ua, texture)
	end

	return DarkMode:GetBrighterColor(cache["r"], cache["g"], cache["b"], cache["a"], texture)
end

function DarkMode:GetTextColor(r, g, b, a)
	if r ~= nil and g ~= nil and b ~= nil then
		local sum = r + g + b
		if sum >= 2 then return 0, 0, 0, 1 end
	end
	return 1, 1, 1, 1
end
