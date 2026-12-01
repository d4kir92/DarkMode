local _, DarkMode = ...
if DarkMode.LoadMark then DarkMode.LoadMark("code start") end
DarkMode:SetupProfiler({
	title = "DarkMode",
	prefix = "DM",
	command = "/dmprofile",
	db = function()
		if type(DMTAB) == "table" then return DMTAB end

		return nil
	end,
	stateFlags = function(flags)
		if DMSettings ~= nil and DMSettings:IsShown() then tinsert(flags, 1, "Settings") end
		if EditModeManagerFrame ~= nil and EditModeManagerFrame:IsShown() then tinsert(flags, "EditMode") end
		if IsInGroup ~= nil and IsInGroup() then tinsert(flags, IsInRaid() and "raid" or "group") end
	end,
	skipTables = {"LANGUAGES", "LanguageNames", "CharacterBorderAtlases"},
})

DarkMode:AddSlash("dmprofile", function(args) DarkMode:ProfilerCommand(args) end)
