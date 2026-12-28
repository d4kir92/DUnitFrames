local _, DUnitFrames = ...

local ICON = DUnitFrames:GetAddonIcon()
local DEFAULT_WIDTH = 680
local DEFAULT_HEIGHT = 560
local MIN_WIDTH = 580
local MIN_HEIGHT = 300
local DEFAULT_FONT_SIZE = 12

local dufset = nil
local dufsetting = false
local DUFLoaded = false
local fontStrings = {}
local fontStringSizes = setmetatable({}, {__mode = "k"})

function DUnitFrames:GetFontFlags()
	if DUnitFrames:GetConfig("outline", true) then return "THINOUTLINE" end
	return ""
end

function DUnitFrames:SetFont(fontString, fs)
	if not fontString then return end
	fs = fs or fontStringSizes[fontString] or DEFAULT_FONT_SIZE
	fontStringSizes[fontString] = fs
	local flags = DUnitFrames:GetFontFlags()
	local fontFamily, fontSize, fontFlags = fontString:GetFont()
	if fontFamily ~= STANDARD_TEXT_FONT or fontSize ~= fs or fontFlags ~= flags then
		fontString:SetFont(STANDARD_TEXT_FONT, fs, flags)
		if DUnitFrames:GetConfig("outline", true) then
			fontString:SetShadowOffset(0, 0)
		else
			fontString:SetShadowOffset(1, -1)
		end
	end
	if fontString.SetDrawLayer then fontString:SetDrawLayer("ARTWORK", 7) end
	if not tContains(fontStrings, fontString) then tinsert(fontStrings, fontString) end
end

function DUnitFrames:UpdateTexts()
	for i = 1, #fontStrings do
		local fs = fontStrings[i]
		DUnitFrames:SetFont(fs, fontStringSizes[fs])
	end
	if DUnitFrames.UpdateNames then DUnitFrames:UpdateNames() end
	if DUnitFrames.UpdateStatusBarTexts then DUnitFrames:UpdateStatusBarTexts() end
end

function DUnitFrames:GetConfig(key, value, pc)
	if DUFLoaded and DUFTAB ~= nil and DUFTABPC ~= nil then
		if pc then
			if DUFTABPC[key] ~= nil then
				value = DUFTABPC[key]
			else
				DUFTABPC[key] = value
			end
		else
			if DUFTAB[key] ~= nil then
				value = DUFTAB[key]
			else
				DUFTAB[key] = value
			end
		end
	end
	return value
end

function DUnitFrames:SetConfig(key, value, pc)
	if pc then
		if DUFTABPC == nil then return end
		DUFTABPC[key] = value
		return
	end
	if DUFTAB == nil then return end
	DUFTAB[key] = value
end

function DUnitFrames:ToggleSettings()
	if dufset == nil then return end
	dufset:Toggle()
end

local function GetSettingsTitle()
	return format("|T%d:16:16:0:0|t DUnitFrames by |cff55d2ffD4KiR|r v%s", ICON, DUnitFrames:GetVersion())
end

local function GetCollapsed(key)
	if key == nil then return nil end
	if type(DUFTAB) ~= "table" then return nil end
	if type(DUFTAB["COLLAPSED"]) ~= "table" then return nil end
	return DUFTAB["COLLAPSED"][key]
end

local function SetCollapsed(key, collapsed)
	if key == nil then return end
	if type(DUFTAB) ~= "table" then return end
	if type(DUFTAB["COLLAPSED"]) ~= "table" then DUFTAB["COLLAPSED"] = {} end
	if collapsed then
		DUFTAB["COLLAPSED"][key] = true
	else
		DUFTAB["COLLAPSED"][key] = nil
	end
end

local function LID(key)
	return "LID_" .. string.upper(key)
end

local function AddCategory(key, level, navIcon, navSection)
	dufset:AddCategory({
		["label"] = LID(key),
		["key"] = key,
		["search"] = key,
		["level"] = level,
		["navIcon"] = navIcon,
		["navSection"] = navSection
	})
end

local function AddCheckbox(key, default, func)
	return dufset:AddCheckbox({
		["label"] = LID(key),
		["search"] = key,
		["value"] = DUnitFrames:GetConfig(key, default),
		["func"] = function(value)
			DUnitFrames:SetConfig(key, value)
			if func then func(value) end
		end
	})
end

local function AddSlider(key, default, vmin, vmax, step, func)
	return dufset:AddSlider({
		["label"] = LID(key),
		["search"] = key,
		["value"] = DUnitFrames:GetConfig(key, default),
		["min"] = vmin,
		["max"] = vmax,
		["step"] = step,
		["decimals"] = 0,
		["func"] = function(value)
			DUnitFrames:SetConfig(key, value)
			if func then func() end
		end
	})
end

local function AddDropdown(key, default, choices, func, maxVisible)
	return dufset:AddDropdown({
		["label"] = LID(key),
		["search"] = key,
		["value"] = DUnitFrames:GetConfig(key, default),
		["choices"] = choices,
		["maxVisible"] = maxVisible,
		["func"] = function(value)
			DUnitFrames:SetConfig(key, value)
			if func then func() end
		end
	})
end

local function Choices(...)
	local choices = {}
	for _, value in ipairs({...}) do
		local label = value
		if value == "Default" then label = "LID_DEFAULT" end
		tinsert(choices, {
			["value"] = value,
			["label"] = label
		})
	end
	return choices
end

local function PortraitChoices()
	return Choices("Dark", "Bright", "Dark-Grey", "DarkV2", "DarkV2Small", "Light", "MediumGrey", "Muted", "Old", "White", "New", "Default")
end

local BAR_PREVIEW_COLOR = {0.22, 0.54, 0.82, 1}

local function BarTextureChoices()
	local media = DUnitFrames:GetMediaPath()
	local choices = {}
	local defaultChoice = {
		["value"] = 0,
		["label"] = "LID_DEFAULT",
		["textureColor"] = BAR_PREVIEW_COLOR
	}
	if DUnitFrames:IsForever() then
		defaultChoice["texture"] = media .. "UI-Forever-Bar-Status"
	elseif DUnitFrames:IsModernUnitFrames() then
		defaultChoice["atlas"] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status"
		defaultChoice["texture"] = "Interface\\TargetingFrame\\UI-StatusBar"
	else
		defaultChoice["texture"] = "Interface\\TargetingFrame\\UI-StatusBar"
	end
	tinsert(choices, defaultChoice)
	for i = 1, 18 do
		tinsert(choices, {
			["value"] = i,
			["label"] = tostring(i),
			["texture"] = media .. "bars\\bar_" .. i,
			["textureColor"] = BAR_PREVIEW_COLOR
		})
	end
	return choices
end

function DUnitFrames:InitSettings()
	if dufsetting then return end
	dufsetting = true

	DUFTAB = DUFTAB or {}
	DUFTAB["WHATSNEW"] = DUFTAB["WHATSNEW"] or {}
	DUnitFrames:InitLanguage({
		["getDB"] = function() return DUFTAB end,
		["key"] = "LANGUAGE"
	})

	DUnitFrames:InitAddonDesign({
		["getDB"] = function() return DUFTAB end,
		["key"] = "DESIGN",
		["default"] = "modern"
	})

	if DUnitFrames.CreateUIWhatsNew then
		DUnitFrames.WhatsNew = DUnitFrames:CreateUIWhatsNew({
			["name"] = "DUnitFramesWhatsNew",
			["title"] = GetSettingsTitle(),
			["db"] = DUFTAB["WHATSNEW"],
			["since"] = "2026-12-12",
			["getSettings"] = function() return dufset end
		})
	end

	dufset = DUnitFrames:CreateUIWindow({
		["name"] = "DUnitFramesSettings",
		["pTab"] = {"CENTER"},
		["width"] = math.max(MIN_WIDTH, DUnitFrames:GetConfig("WINDOWWIDTH", DEFAULT_WIDTH)),
		["height"] = math.max(MIN_HEIGHT, DUnitFrames:GetConfig("WINDOWHEIGHT", DEFAULT_HEIGHT)),
		["minWidth"] = MIN_WIDTH,
		["minHeight"] = MIN_HEIGHT,
		["navigation"] = "pages",
		["navWidth"] = 192,
		["design"] = DUnitFrames:GetDesign(),
		["onResize"] = function(width, height)
			DUnitFrames:SetConfig("WINDOWWIDTH", width)
			DUnitFrames:SetConfig("WINDOWHEIGHT", height)
		end,
		["getCollapsed"] = function(key) return GetCollapsed(key) end,
		["setCollapsed"] = function(key, collapsed) SetCollapsed(key, collapsed) end,
		["title"] = GetSettingsTitle()
	})

	dufset:SuspendLayout()
	dufset:AddSearch()

	AddCategory("PORTRAIT", 1, "Interface\\Icons\\Ability_Hunter_SniperShot", "LID_NAV_APPEARANCE")
	AddDropdown("portraitmodeself", "Dark", PortraitChoices(), function() DUnitFrames:UpdatePortraits() end)
	AddDropdown("portraitmode", "Dark", PortraitChoices(), function() DUnitFrames:UpdatePortraits() end)

	AddCategory("BARS", 1, "Interface\\Icons\\Spell_Nature_Regeneration", "LID_NAV_APPEARANCE")
	AddDropdown("barmode", "Class+Status", Choices("Class+Status", "Class", "Status", "Default"), function() DUnitFrames:UpdateBarColors() end)
	AddDropdown("bartexture", 0, BarTextureChoices(), function() DUnitFrames:UpdateBarTextures() end, 19)
	AddSlider("hpheight", 27, 12, 27, 1, function() DUnitFrames:UpdateAllUnitFrames() end)
	AddCheckbox("alternatemanabar", true, function()
		if DUnitFrames.UpdateAlternateManaBar then DUnitFrames:UpdateAlternateManaBar() end
	end)

	AddCategory("BORDER", 1, "Interface\\Icons\\INV_Shield_06", "LID_NAV_APPEARANCE")
	AddDropdown("bordermode", "Class+Status", Choices("Class+Status", "Class", "Status", "Dark", "Black", "Default"), function() DUnitFrames:UpdateBorderColors() end)

	AddCategory("TEXT", 1, "Interface\\Icons\\INV_Misc_Note_01", "LID_NAV_APPEARANCE")
	AddCheckbox("outline", true, function() DUnitFrames:UpdateTexts() end)
	AddCategory("NAME", 2)
	AddDropdown("namemode", "Over Portrait", Choices("Over Portrait", "Over Health", "Inside Health", "Hide"), function() DUnitFrames:UpdateNames() end)
	AddSlider("namesize", 10, 6, 20, 1, function() DUnitFrames:UpdateNames() end)
	AddCategory("VALUES", 2)
	AddDropdown("numbermode", "X.X Dynamic", Choices("Default", "X Dynamic", "X.X Dynamic", "X.XX Dynamic", "X.XXX", "XK", "X.XK", "X.XXK"), function() DUnitFrames:UpdateStatusBarTexts() end)
	AddDropdown("percentmode", "X.X%", Choices("Default", "X.X%", "X.XX%"), function() DUnitFrames:UpdateStatusBarTexts() end)

	AddCategory("PLAYERFRAME", 1, "Interface\\Icons\\INV_Helmet_06", "LID_NAV_FRAMES")
	AddCheckbox("hidewhenfull", false, function()
		if DUnitFrames.UpdateHideWhenFull then DUnitFrames:UpdateHideWhenFull() end
	end)
	if DUnitFrames.HasComboPointFrame and DUnitFrames:HasComboPointFrame() then
		AddCheckbox("hidecombopoints", false, function()
			if DUnitFrames.UpdateComboPointsVisibility then DUnitFrames:UpdateComboPointsVisibility() end
		end)
	end

	AddCategory("TARGETFRAME", 1, "Interface\\Icons\\Ability_DualWield", "LID_NAV_FRAMES")
	AddCheckbox("showthreat", true, function() DUnitFrames:UpdateAllThreat() end)
	if CanInspect and GetInspectSpecialization and GetSpecializationInfoByID then
		AddCheckbox("showspecs", true, function() DUnitFrames:UpdatePortraits() end)
	end

	AddCategory("GENERAL", 1, "Interface\\Icons\\Trade_Engineering", "LID_NAV_ADDON")
	dufset:AddAddonGeneralSettings({
		["getDB"] = function() return DUFTAB end,
		["mmBtnName"] = "DUnitFrames",
		["mmBtnKey"] = "MMBTN",
		["mmBtnDefault"] = DUnitFrames:GetWoWBuild() ~= "RETAIL",
		["designAdded"] = "2026-12-28",
		["compAdded"] = "2026-12-28",
		["whatsNew"] = DUnitFrames.WhatsNew
	})

	dufset:ResumeLayout()

	DUnitFrames:CreateMinimapButton({
		["name"] = "DUnitFrames",
		["icon"] = ICON,
		["dbtab"] = DUFTAB,
		["dbkey"] = "MMBTN",
		["addoncompEnabled"] = DUnitFrames:GetConfig("ADDONCOMPARTMENT", true),
		["vTT"] = {{format("|T%d:16:16:0:0|t DUnitFrames", ICON), "v" .. DUnitFrames:GetVersion()}, {DUnitFrames:Trans("LID_LEFTCLICK"), DUnitFrames:Trans("LID_OPENSETTINGS")}, {DUnitFrames:Trans("LID_RIGHTCLICK"), DUnitFrames:Trans("LID_OPENSETTINGS")}, {DUnitFrames:Trans("LID_SHIFTRIGHTCLICK"), DUnitFrames:Trans("LID_HIDEMINIMAPBUTTON")}},
		["funcL"] = function() DUnitFrames:ToggleSettings() end,
		["funcR"] = function() DUnitFrames:ToggleSettings() end,
		["funcSR"] = function()
			DUnitFrames:SetConfig("MMBTN", false)
			DUnitFrames:HideMMBtn("DUnitFrames")
			if dufset and dufset.SyncMMBtn then dufset:SyncMMBtn("DUnitFrames", false) end
		end
	})

	DUnitFrames:AddSlash("duf", function() DUnitFrames:ToggleSettings() end)
	DUnitFrames:AddSlash("dunitframes", function() DUnitFrames:ToggleSettings() end)

	if DUnitFrames.WhatsNew then
		C_Timer.After(2, function()
			if DUnitFrames.WhatsNew and not InCombatLockdown() then DUnitFrames.WhatsNew:ShowIfNew() end
		end)
	end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_ENTERING_WORLD")
local once = true
loader:SetScript("OnEvent", function(_, event)
	if event ~= "PLAYER_ENTERING_WORLD" or not once then return end
	once = false
	DUFTAB = DUFTAB or {}
	DUFTABPC = DUFTABPC or {}
	DUnitFrames:SetAddonOutput()
	DUnitFrames:SetVersion()
	if DUFTAB["bartexture"] == nil then DUFTAB["bartexture"] = 0 end
	DUFLoaded = true

	DUnitFrames:PlayerFrameSetup()
	DUnitFrames:TargetFrameSetup()
	if DUnitFrames.FocusFrameSetup then DUnitFrames:FocusFrameSetup() end
	if DUnitFrames.PartyMemberFramesSetup then DUnitFrames:PartyMemberFramesSetup() end
	DUnitFrames:UpdatePortraits()

	if PlayerFrame_ToPlayerArt then hooksecurefunc("PlayerFrame_ToPlayerArt", function() DUnitFrames:UpdatePlayerFrame() end) end
	if PlayerFrame_ToVehicleArt then hooksecurefunc("PlayerFrame_ToVehicleArt", function() DUnitFrames:UpdatePlayerFrame() end) end
	if TargetFrame_CheckClassification then
		hooksecurefunc("TargetFrame_CheckClassification", function()
			DUnitFrames:UpdateTargetTexture()
			if DUnitFrames.UpdateFocusTexture then DUnitFrames:UpdateFocusTexture() end
		end)
	end

	DUnitFrames:InitSettings()
end)
