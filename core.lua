local _, DUnitFrames = ...

local MEDIA_PATH = "Interface\\Addons\\DUnitFrames\\media\\"
local DEFAULT_LEGACY_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local FOREVER_POWER_BARS = {
	["MANA"] = "UI-Forever-Bar-Mana",
	["RAGE"] = "UI-Forever-Bar-Rage",
	["ENERGY"] = "UI-Forever-Bar-Energy",
	["FOCUS"] = "UI-Forever-Bar-Focus"
}

local hiddenFrame = CreateFrame("Frame", nil, UIParent)
hiddenFrame:Hide()

local stateMap = setmetatable({}, {__mode = "k"})
local hookedMap = setmetatable({}, {__mode = "k"})
local lockMap = setmetatable({}, {__mode = "k"})
local originalParentMap = setmetatable({}, {__mode = "k"})
local portraitCustomMap = setmetatable({}, {__mode = "k"})
local portraitMaskMap = setmetatable({}, {__mode = "k"})
local spacerMap = setmetatable({}, {__mode = "k"})

local borderRegistry = {}
local statusBarRegistry = {}
local statusTextRegistry = {}
local nameRegistry = {}
local targetControllers = {}
local pendingCombatUpdates = {}

local combatDeferFrame = CreateFrame("Frame")
combatDeferFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
combatDeferFrame:SetScript("OnEvent", function()
	local queue = pendingCombatUpdates
	pendingCombatUpdates = {}
	for _, fn in pairs(queue) do
		fn()
	end
end)

function DUnitFrames:RunOutOfCombat(key, fn)
	if InCombatLockdown() then
		pendingCombatUpdates[key] = fn
		return false
	end
	pendingCombatUpdates[key] = nil
	fn()
	return true
end

function DUnitFrames:GetMediaPath()
	return MEDIA_PATH
end

function DUnitFrames:GetHiddenFrame()
	return hiddenFrame
end

function DUnitFrames:GetState(obj)
	local st = stateMap[obj]
	if st == nil then
		st = {}
		stateMap[obj] = st
	end
	return st
end

function DUnitFrames:SafeHook(obj, method, fn)
	if not obj or not obj[method] then return false end
	local hooks = hookedMap[obj]
	if hooks and hooks[method] then return false end
	if not hooks then
		hooks = {}
		hookedMap[obj] = hooks
	end
	hooks[method] = true
	hooksecurefunc(obj, method, fn)
	return true
end

function DUnitFrames:WithLock(obj, key, fn)
	local locks = lockMap[obj]
	if locks and locks[key] then return end
	if not locks then
		locks = {}
		lockMap[obj] = locks
	end
	locks[key] = true
	fn()
	locks[key] = false
end

function DUnitFrames:SetFrameHidden(frame, hidden)
	if not frame then return end
	DUnitFrames:RunOutOfCombat(frame, function()
		if hidden then
			if originalParentMap[frame] == nil then originalParentMap[frame] = frame:GetParent() end
			if frame:GetParent() ~= hiddenFrame then frame:SetParent(hiddenFrame) end
		elseif originalParentMap[frame] ~= nil then
			if frame:GetParent() ~= originalParentMap[frame] then frame:SetParent(originalParentMap[frame]) end
		end
	end)
end

function DUnitFrames:IsModernPlayerFrame()
	return PlayerFrame ~= nil and PlayerFrame.PlayerFrameContainer ~= nil and PlayerFrame.PlayerFrameContent ~= nil
end

function DUnitFrames:IsModernTargetFrame(frame)
	return frame ~= nil and frame.TargetFrameContainer ~= nil and frame.TargetFrameContent ~= nil
end

function DUnitFrames:IsModernPartyFrame()
	return PartyFrame ~= nil and PartyFrame.PartyMemberFramePool ~= nil
end

function DUnitFrames:IsModernUnitFrames()
	return DUnitFrames:IsModernPlayerFrame()
end

function DUnitFrames:IsClassicOffset()
	local build = DUnitFrames:GetWoWBuild()
	return build == "CLASSIC" or build == "TBC" or build == "MISTS"
end

function DUnitFrames:HPHeight()
	local height = DUnitFrames:GetConfig("hpheight", 27)
	if height >= 28 then height = 38 end
	return height
end

function DUnitFrames:GetModernBarLayout()
	local hpH = DUnitFrames:HPHeight()
	local fullBar = hpH >= 32
	if DUnitFrames:IsForever() then
		if fullBar then return 42, 1, 0, true end
		local modernHpH = DUnitFrames:Clamp(hpH + 4, 16, 31)
		return modernHpH, 40 - modernHpH, 2, false
	end
	if fullBar then return 31, 1, 0, true end
	local modernHpH = DUnitFrames:Clamp(math.floor(10 + (hpH - 12) * (12 / 15) + 0.5), 10, 22)
	return modernHpH, 30 - modernHpH, 1, false
end

function DUnitFrames:ApplyModernFrameTexture(region)
	if not region then return end
	local st = DUnitFrames:GetState(region)
	local spec = st.modernFrameSpec
	if not spec then return end
	if spec.shouldApply and not spec.shouldApply() then return end
	local file = type(spec.file) == "function" and spec.file() or spec.file
	if not file then return end
	DUnitFrames:WithLock(region, "frameTex", function()
		region:SetTexture(MEDIA_PATH .. file)
		region:SetTexCoord(0, spec.cropW / 512, 0, spec.cropH / 256)
		region:SetSize(spec.uiW, spec.uiH)
	end)
end

function DUnitFrames:RegisterModernFrameTexture(region, spec)
	if not region or not spec then return end
	local st = DUnitFrames:GetState(region)
	st.modernFrameSpec = spec
	if region.SetAtlas then
		DUnitFrames:SafeHook(region, "SetAtlas", function(sel)
			DUnitFrames:ApplyModernFrameTexture(sel)
			local regSt = DUnitFrames:GetState(sel)
			if regSt.borderEntry then DUnitFrames:ApplyBorderEntry(regSt.borderEntry) end
		end)
	end
	DUnitFrames:ApplyModernFrameTexture(region)
end

function DUnitFrames:EnsureModernSpacer(parent, anchorFrame, borderRegions)
	if not parent or not anchorFrame then return nil end
	local st = DUnitFrames:GetState(parent)
	local spacer = st.modernSpacer
	if spacer == nil then
		spacer = parent:CreateTexture(nil, "ARTWORK")
		spacer:SetDrawLayer("ARTWORK", 7)
		st.modernSpacer = spacer
	end
	if DUnitFrames:IsForever() then
		spacer:SetTexture(MEDIA_PATH .. "UI-Forever-UnitFrame-Spacer")
		spacer:SetTexCoord(0, 246 / 256, 0, 10 / 16)
		spacer:SetSize(123, 5)
		spacer:ClearAllPoints()
		spacer:SetPoint("TOPLEFT", anchorFrame, "BOTTOMLEFT", -1.5, 1.5)
	else
		spacer:SetTexture(MEDIA_PATH .. "UI-Retail-UnitFrame-Spacer")
		spacer:SetTexCoord(0, 250 / 256, 0, 6 / 16)
		spacer:SetSize(125, 3)
		spacer:ClearAllPoints()
		spacer:SetPoint("TOPLEFT", anchorFrame, "BOTTOMLEFT", -0.5, 1)
	end
	if borderRegions then
		for i = 1, #borderRegions do
			local reg = borderRegions[i]
			if reg then
				DUnitFrames:SetBorderSpacer(reg, spacer)
				local sr, sg, sb, sa = reg:GetVertexColor()
				if DUnitFrames:CanAccessValues(sr, sg, sb, sa) then spacer:SetVertexColor(sr, sg, sb, sa or 1) end
			end
		end
	end
	return spacer
end

function DUnitFrames:GetDisplayMode()
	return GetCVar("statusTextDisplay")
end

function DUnitFrames:GetCustomBarTexturePath()
	local idx = DUnitFrames:GetConfig("bartexture", 0)
	if type(idx) == "number" and idx > 0 then return MEDIA_PATH .. "bars\\bar_" .. idx end
	return nil
end

local function AtlasExists(atlasName)
	if not atlasName then return false end
	if C_Texture and C_Texture.GetAtlasInfo then return C_Texture.GetAtlasInfo(atlasName) ~= nil end
	if GetAtlasInfo then return GetAtlasInfo(atlasName) ~= nil end
	return false
end

function DUnitFrames:EnsureMask(texture, mask)
	if not texture or not mask then return end
	local attached = false
	if texture.GetNumMaskTextures and texture.GetMaskTexture then
		local count = texture:GetNumMaskTextures() or 0
		for i = 1, count do
			if texture:GetMaskTexture(i) == mask then
				attached = true
				break
			end
		end
	end
	if not attached and texture.AddMaskTexture then texture:AddMaskTexture(mask) end
	if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
	if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
end

local function SafeBool(val)
	return DUnitFrames:CanAccessValue(val) and val == true
end

local function SafeUnitExists(unit)
	return unit ~= nil and SafeBool(UnitExists(unit))
end

local function GetFactionColor(index)
	local color = FACTION_BAR_COLORS and FACTION_BAR_COLORS[index]
	if color and color.r and color.g and color.b then return color.r, color.g, color.b end
	return nil
end

local function GetUnitReactionColorFromAPI(unit)
	if not FACTION_BAR_COLORS or not UnitPlayerControlled then return nil end
	local pc = UnitPlayerControlled(unit)
	if not DUnitFrames:CanAccessValue(pc) then return nil end
	if not pc then
		local reaction = UnitReaction and UnitReaction(unit, "player")
		if not DUnitFrames:CanAccessValue(reaction) then return nil end
		if reaction then return GetFactionColor(reaction) end
		return 1, 1, 1
	end
	local canAttackPlayer = UnitCanAttack and UnitCanAttack(unit, "player")
	local playerCanAttack = UnitCanAttack and UnitCanAttack("player", unit)
	if not DUnitFrames:CanAccessValues(canAttackPlayer, playerCanAttack) then return nil end
	if canAttackPlayer then
		if not playerCanAttack then return 1, 1, 1 end
		return GetFactionColor(2)
	end
	if playerCanAttack then return GetFactionColor(4) end
	local isPVP = UnitIsPVP and UnitIsPVP(unit)
	if not DUnitFrames:CanAccessValue(isPVP) then return nil end
	if isPVP then return GetFactionColor(6) end
	return 1, 1, 1
end

local function GetUnitReactionColor(unit)
	local r, g, b = GetUnitReactionColorFromAPI(unit)
	if r and g and b then return r, g, b end
	if UnitSelectionColor then
		r, g, b = UnitSelectionColor(unit)
		if DUnitFrames:CanAccessValues(r, g, b) and r and g and b then return r, g, b end
	end
	return 1, 1, 1
end

local function GetSafeClassEng(unit)
	local _, classEng = UnitClass(unit)
	if DUnitFrames:CanAccessValue(classEng) then return classEng end
	return nil
end

local function IsSafePlayer(unit)
	return SafeBool(UnitIsPlayer(unit))
end

function DUnitFrames:GetBorderColor(unit, region)
	local st = region and DUnitFrames:GetState(region) or nil
	if st and st.origR == nil and region.GetVertexColor then
		local r, g, b = region:GetVertexColor()
		if DUnitFrames:CanAccessValues(r, g, b) then
			st.origR, st.origG, st.origB = r, g, b
		else
			st.origR, st.origG, st.origB = 1, 1, 1
		end
	end
	local mode = DUnitFrames:GetConfig("bordermode", "Class+Status")
	if mode == "Dark" then
		return 0.1, 0.1, 0.1, false
	elseif mode == "Black" then
		return 0, 0, 0, false
	elseif mode == "Default" then
		if st then return st.origR or 1, st.origG or 1, st.origB or 1, true end
		return 1, 1, 1, true
	end
	if not SafeUnitExists(unit) then
		if st then return st.origR or 1, st.origG or 1, st.origB or 1, true end
		return 1, 1, 1, true
	end
	local classEng = GetSafeClassEng(unit)
	if mode == "Class+Status" then
		if classEng ~= nil and IsSafePlayer(unit) then
			local r, g, b = DUnitFrames:GetClassColor(classEng)
			return r, g, b, false
		end
		local r, g, b = GetUnitReactionColor(unit)
		return r, g, b, false
	elseif mode == "Class" then
		if classEng ~= nil and IsSafePlayer(unit) then
			local r, g, b = DUnitFrames:GetClassColor(classEng)
			return r, g, b, false
		end
		return nil, nil, nil, false
	elseif mode == "Status" then
		local r, g, b = GetUnitReactionColor(unit)
		return r, g, b, false
	end
	if st then return st.origR or 1, st.origG or 1, st.origB or 1, true end
	return 1, 1, 1, true
end

function DUnitFrames:GetBarColor(unit, bar)
	local st = bar and DUnitFrames:GetState(bar) or nil
	if st and st.origBarR == nil and bar.GetStatusBarColor then
		local r, g, b = bar:GetStatusBarColor()
		if DUnitFrames:CanAccessValues(r, g, b) then
			st.origBarR, st.origBarG, st.origBarB = r, g, b
		end
	end
	if SafeUnitExists(unit) then
		if UnitPlayerControlled and UnitIsTapDenied then
			local pc = UnitPlayerControlled(unit)
			local tap = UnitIsTapDenied(unit)
			if DUnitFrames:CanAccessValues(pc, tap) and not pc and tap then return 0.75, 0.75, 0.75 end
		end
		local conn = UnitIsConnected(unit)
		if DUnitFrames:CanAccessValue(conn) and not conn then return 0.5, 0.5, 0.5 end
	end
	local mode = DUnitFrames:GetConfig("barmode", "Class+Status")
	if not SafeUnitExists(unit) or mode == "Default" then return nil, nil, nil end
	local classEng = GetSafeClassEng(unit)
	if mode == "Class+Status" then
		if classEng ~= nil and IsSafePlayer(unit) then return DUnitFrames:GetClassColor(classEng) end
		return GetUnitReactionColor(unit)
	elseif mode == "Class" then
		if classEng ~= nil and IsSafePlayer(unit) then return DUnitFrames:GetClassColor(classEng) end
	elseif mode == "Status" then
		return GetUnitReactionColor(unit)
	end
	return nil, nil, nil
end

function DUnitFrames:GetPowerColor(unit)
	if not SafeUnitExists(unit) then return 0, 0.5, 1 end
	local powerType, powerToken, altR, altG, altB = UnitPowerType(unit)
	if not DUnitFrames:CanAccessValues(powerType, powerToken) then return 0, 0.5, 1 end
	local info = PowerBarColor and (PowerBarColor[powerToken] or PowerBarColor[powerType])
	if info and info.r then return info.r, info.g, info.b end
	if DUnitFrames:CanAccessValues(altR, altG, altB) and altR and altG and altB then return altR, altG, altB end
	return 0, 0.5, 1
end

local function ResolveUnit(entry)
	if type(entry.getUnit) == "function" then return entry.getUnit() end
	return entry.unit
end

function DUnitFrames:ApplyBorderEntry(entry)
	local region = entry.region
	if not region or not region.SetVertexColor then return end
	local unit = ResolveUnit(entry)
	DUnitFrames:WithLock(region, "vertexColor", function()
		local r, g, b, isDefault = DUnitFrames:GetBorderColor(unit, region)
		if r and g and b and not isDefault then
			region:SetVertexColor(r, g, b, 1)
		elseif entry.isModern then
			region:SetVertexColor(1, 1, 1, 1)
		else
			local st = DUnitFrames:GetState(region)
			region:SetVertexColor(st.origR or 1, st.origG or 1, st.origB or 1, 1)
		end
		local spacer = spacerMap[region]
		if spacer then
			local sr, sg, sb, sa = region:GetVertexColor()
			if DUnitFrames:CanAccessValues(sr, sg, sb, sa) then spacer:SetVertexColor(sr, sg, sb, sa or 1) end
		end
	end)
end

function DUnitFrames:RegisterBorderTexture(region, getUnit, isModern)
	if not region or not region.SetVertexColor then return end
	local st = DUnitFrames:GetState(region)
	if st.borderEntry then
		st.borderEntry.getUnit = getUnit
		st.borderEntry.isModern = isModern
		DUnitFrames:ApplyBorderEntry(st.borderEntry)
		return
	end
	local entry = {
		["region"] = region,
		["getUnit"] = type(getUnit) == "function" and getUnit or nil,
		["unit"] = type(getUnit) == "string" and getUnit or nil,
		["isModern"] = isModern == true
	}
	st.borderEntry = entry
	tinsert(borderRegistry, entry)
	DUnitFrames:SafeHook(region, "SetVertexColor", function(sel, oR, oG, oB)
		DUnitFrames:WithLock(sel, "vertexColor", function()
			local unit = ResolveUnit(entry)
			local r, g, b, isDefault = DUnitFrames:GetBorderColor(unit, sel)
			if r and g and b and not isDefault then
				sel:SetVertexColor(r, g, b, 1)
			elseif entry.isModern then
				sel:SetVertexColor(1, 1, 1, 1)
			elseif DUnitFrames:CanAccessValues(oR, oG, oB) and oR and oG and oB then
				sel:SetVertexColor(oR, oG, oB, 1)
			else
				sel:SetVertexColor(1, 1, 1, 1)
			end
			local spacer = spacerMap[sel]
			if spacer then
				local sr, sg, sb, sa = sel:GetVertexColor()
				if DUnitFrames:CanAccessValues(sr, sg, sb, sa) then spacer:SetVertexColor(sr, sg, sb, sa or 1) end
			end
		end)
	end)
	if isModern and region.SetAtlas then
		DUnitFrames:SafeHook(region, "SetAtlas", function(sel)
			DUnitFrames:ApplyModernFrameTexture(sel)
			DUnitFrames:ApplyBorderEntry(entry)
		end)
	end
	DUnitFrames:ApplyBorderEntry(entry)
end

function DUnitFrames:SetBorderSpacer(region, spacer)
	if region then spacerMap[region] = spacer end
end

function DUnitFrames:GetBorderSpacer(region)
	return region and spacerMap[region] or nil
end

local function ApplyTextureMask(bar, mask, desaturate)
	local tex = bar:GetStatusBarTexture()
	if not tex then return end
	if desaturate ~= nil and tex.SetDesaturated then tex:SetDesaturated(desaturate) end
	DUnitFrames:EnsureMask(tex, mask)
end

local function ShouldUseForeverBar(entry)
	if not entry or not entry.useForeverBar then return false end
	if type(entry.useForeverBar) == "function" then return entry.useForeverBar() == true end
	return true
end

local function GetForeverManaTexture(unit, entry)
	if SafeUnitExists(unit) then
		local powerType, powerToken, altR = UnitPowerType(unit)
		if DUnitFrames:CanAccessValues(powerType, powerToken) then
			if DUnitFrames:CanAccessValue(altR) and altR then return MEDIA_PATH .. "UI-Forever-Bar-Status", true end
			local file = FOREVER_POWER_BARS[powerToken]
			if file then return MEDIA_PATH .. file, false end
			return MEDIA_PATH .. "UI-Forever-Bar-Status", true
		end
	end
	local native = entry and entry.lastNativeTex
	if type(native) == "string" then
		if string.find(native, "-Bar-Rage", 1, true) then return MEDIA_PATH .. "UI-Forever-Bar-Rage", false end
		if string.find(native, "-Bar-Energy", 1, true) then return MEDIA_PATH .. "UI-Forever-Bar-Energy", false end
		if string.find(native, "-Bar-Focus", 1, true) then return MEDIA_PATH .. "UI-Forever-Bar-Focus", false end
		if string.find(native, "-Bar-Mana", 1, true) then return MEDIA_PATH .. "UI-Forever-Bar-Mana", false end
	end
	return MEDIA_PATH .. "UI-Forever-Bar-Mana", false
end

local function ApplyModernHealthBar(bar, entry, unit, customPath)
	local r, g, b = DUnitFrames:GetBarColor(unit, bar)
	if customPath then
		bar:SetStatusBarTexture(customPath)
		ApplyTextureMask(bar, entry.mask, false)
		if r and g and b then
			bar:SetStatusBarColor(r, g, b)
		else
			bar:SetStatusBarColor(0, 1, 0)
		end
		return
	end
	if ShouldUseForeverBar(entry) then
		if not (r and g and b) then
			bar:SetStatusBarTexture(MEDIA_PATH .. "UI-Forever-Bar-Health")
			ApplyTextureMask(bar, entry.mask, false)
			bar:SetStatusBarColor(1, 1, 1)
			return
		end
		bar:SetStatusBarTexture(MEDIA_PATH .. "UI-Forever-Bar-Status")
		ApplyTextureMask(bar, entry.mask, false)
		bar:SetStatusBarColor(r, g, b)
		return
	end
	local defaultAtlas = entry.getDefaultAtlas and entry.getDefaultAtlas() or entry.defaultAtlas
	if not (r and g and b) then
		if AtlasExists(defaultAtlas) then bar:SetStatusBarTexture(defaultAtlas) end
		ApplyTextureMask(bar, entry.mask, false)
		bar:SetStatusBarColor(1, 1, 1)
		return
	end
	local statusAtlas = entry.getStatusAtlas and entry.getStatusAtlas() or entry.statusAtlas
	if AtlasExists(statusAtlas) then
		bar:SetStatusBarTexture(statusAtlas)
		ApplyTextureMask(bar, entry.mask, false)
	else
		if AtlasExists(defaultAtlas) then bar:SetStatusBarTexture(defaultAtlas) end
		ApplyTextureMask(bar, entry.mask, true)
	end
	bar:SetStatusBarColor(r, g, b)
end

local function GetModernManaAtlas(bar, unit, entry)
	if entry.lastNativeTex and AtlasExists(entry.lastNativeTex) then return entry.lastNativeTex, false end
	if SafeUnitExists(unit) and PowerBarColor then
		local powerType, powerToken, altR = UnitPowerType(unit)
		if DUnitFrames:CanAccessValues(powerType, powerToken) then
			local info = PowerBarColor[powerToken] or PowerBarColor[powerType]
			local uf = bar.unitFrame
			local frameType = uf and uf.frameType
			local portraitType = uf and uf.portrait and "PortraitOn" or "PortraitOff"
			if info and frameType and info.atlasElementName then
				local classRes = ""
				if frameType == "Player" and uf.state == "player" and uf.activeAlternatePowerBar and info.hasClassResourceVariant then classRes = "-ClassResource" end
				local vehicleText = (frameType == "Party" and uf.state == "vehicle") and "-Vehicle" or ""
				local candidate = "UI-HUD-UnitFrame-" .. frameType .. "-" .. portraitType .. vehicleText .. classRes .. "-Bar-" .. info.atlasElementName
				if AtlasExists(candidate) then return candidate, false end
			end
			if info and info.atlas and AtlasExists(info.atlas) then return info.atlas, false end
			if frameType and DUnitFrames:CanAccessValue(altR) and altR then
				local statusCandidate = "UI-HUD-UnitFrame-" .. frameType .. "-" .. portraitType .. "-Bar-Mana-Status"
				if AtlasExists(statusCandidate) then return statusCandidate, true end
			end
		end
	end
	if entry.defaultAtlas and AtlasExists(entry.defaultAtlas) then return entry.defaultAtlas, false end
	return nil, false
end

local function ApplyModernManaBar(bar, entry, unit, customPath, restoreDefault)
	if customPath then
		entry.foreverUsePowerColor = false
		bar:SetStatusBarTexture(customPath)
		ApplyTextureMask(bar, entry.mask, false)
		local r, g, b = DUnitFrames:GetPowerColor(unit)
		bar:SetStatusBarColor(r, g, b)
		return
	end
	if ShouldUseForeverBar(entry) then
		local texPath, usePowerColor = GetForeverManaTexture(unit, entry)
		entry.foreverUsePowerColor = usePowerColor
		bar:SetStatusBarTexture(texPath)
		ApplyTextureMask(bar, entry.mask, false)
		if usePowerColor then
			local r, g, b = DUnitFrames:GetPowerColor(unit)
			bar:SetStatusBarColor(r, g, b)
		else
			bar:SetStatusBarColor(1, 1, 1)
		end
		return
	end
	entry.foreverUsePowerColor = false
	if restoreDefault then
		local atlas, useAltColor = GetModernManaAtlas(bar, unit, entry)
		if atlas then
			bar:SetStatusBarTexture(atlas)
			if useAltColor then
				local r, g, b = DUnitFrames:GetPowerColor(unit)
				bar:SetStatusBarColor(r, g, b)
			else
				bar:SetStatusBarColor(1, 1, 1)
			end
		end
	end
	ApplyTextureMask(bar, entry.mask, nil)
end

local function ApplyLegacyStatusBar(bar, entry, unit, customPath)
	bar:SetStatusBarTexture(customPath or DEFAULT_LEGACY_BAR)
	if not entry.isHealth then return end
	local r, g, b = DUnitFrames:GetBarColor(unit, bar)
	if r and g and b then
		bar:SetStatusBarColor(r, g, b)
		return
	end
	local st = DUnitFrames:GetState(bar)
	if st.origBarR then
		bar:SetStatusBarColor(st.origBarR, st.origBarG, st.origBarB)
	else
		bar:SetStatusBarColor(0, 1, 0)
	end
end

function DUnitFrames:ApplyStatusBarEntry(entry, restoreDefault)
	local bar = entry.bar
	if not bar then return end
	local unit = ResolveUnit(entry)
	local customPath = DUnitFrames:GetCustomBarTexturePath()
	DUnitFrames:WithLock(bar, "statusBar", function()
		if not entry.isModern then
			ApplyLegacyStatusBar(bar, entry, unit, customPath)
		elseif entry.isHealth then
			ApplyModernHealthBar(bar, entry, unit, customPath)
		else
			ApplyModernManaBar(bar, entry, unit, customPath, restoreDefault)
		end
	end)
	if entry.onApply then entry.onApply(unit, customPath) end
end

function DUnitFrames:RegisterStatusBar(bar, opts)
	if not bar then return end
	local st = DUnitFrames:GetState(bar)
	if st.barEntry then
		for k, v in pairs(opts) do
			st.barEntry[k] = v
		end
		DUnitFrames:ApplyStatusBarEntry(st.barEntry)
		return
	end
	local entry = {
		["bar"] = bar,
		["unit"] = opts.unit,
		["getUnit"] = opts.getUnit,
		["isHealth"] = opts.isHealth == true,
		["isModern"] = opts.isModern == true,
		["mask"] = opts.mask,
		["defaultAtlas"] = opts.defaultAtlas,
		["statusAtlas"] = opts.statusAtlas,
		["getDefaultAtlas"] = opts.getDefaultAtlas,
		["getStatusAtlas"] = opts.getStatusAtlas,
		["useForeverBar"] = opts.useForeverBar,
		["onApply"] = opts.onApply
	}
	local initTex = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if initTex and initTex.GetAtlas then
		local initAtlas = initTex:GetAtlas()
		if DUnitFrames:CanAccessValue(initAtlas) and type(initAtlas) == "string" and initAtlas ~= "" then entry.lastNativeTex = initAtlas end
	end
	st.barEntry = entry
	tinsert(statusBarRegistry, entry)
	DUnitFrames:SafeHook(bar, "SetStatusBarTexture", function(sel, tex)
		local locks = lockMap[sel]
		if not (locks and locks.statusBar) and DUnitFrames:CanAccessValue(tex) and type(tex) == "string" and tex ~= "" and not string.find(tex, MEDIA_PATH, 1, true) then
			entry.lastNativeTex = tex
		end
		DUnitFrames:ApplyStatusBarEntry(entry)
	end)
	if initTex and initTex.SetAtlas then
		DUnitFrames:SafeHook(initTex, "SetAtlas", function(_, atlasName)
			local locks = lockMap[bar]
			if locks and locks.statusBar then return end
			if DUnitFrames:CanAccessValue(atlasName) and type(atlasName) == "string" and atlasName ~= "" and not string.find(atlasName, MEDIA_PATH, 1, true) then
				entry.lastNativeTex = atlasName
			end
			DUnitFrames:ApplyStatusBarEntry(entry)
		end)
	end
	if entry.isHealth then
		DUnitFrames:SafeHook(bar, "SetStatusBarColor", function(sel, oR, oG, oB)
			DUnitFrames:WithLock(sel, "statusBar", function()
				local unit = ResolveUnit(entry)
				local r, g, b = DUnitFrames:GetBarColor(unit, sel)
				if r and g and b then
					sel:SetStatusBarColor(r, g, b)
				elseif entry.isModern and not DUnitFrames:GetCustomBarTexturePath() then
					sel:SetStatusBarColor(1, 1, 1)
				elseif DUnitFrames:CanAccessValues(oR, oG, oB) and oR and oG and oB then
					sel:SetStatusBarColor(oR, oG, oB)
				end
			end)
		end)
	elseif entry.isModern then
		DUnitFrames:SafeHook(bar, "SetStatusBarColor", function(sel)
			local customPath = DUnitFrames:GetCustomBarTexturePath()
			if not customPath and not ShouldUseForeverBar(entry) then return end
			DUnitFrames:WithLock(sel, "statusBar", function()
				if not customPath and not entry.foreverUsePowerColor then
					sel:SetStatusBarColor(1, 1, 1)
					return
				end
				local unit = ResolveUnit(entry)
				local r, g, b = DUnitFrames:GetPowerColor(unit)
				sel:SetStatusBarColor(r, g, b)
			end)
		end)
	end
	DUnitFrames:ApplyStatusBarEntry(entry)
end

local function ApplySecretTextForSlot(sel, entry)
	local unit = ResolveUnit(entry)
	if not SafeUnitExists(unit) then return end
	local cur, max = entry.getValues()
	local slot = entry.slot
	local displayMode = GetCVar("statusTextDisplay")
	if slot == "left" then
		if displayMode == "BOTH" then DUnitFrames:ApplyFormattedPercent(sel, unit, entry.isHealth, cur, max) end
	elseif slot == "right" then
		if displayMode == "BOTH" then
			local formatted = DUnitFrames:NN(cur)
			if formatted ~= nil then sel:SetFormattedText("%s", formatted) end
		end
	elseif slot == "center" then
		if displayMode == "PERCENT" then
			DUnitFrames:ApplyFormattedPercent(sel, unit, entry.isHealth, cur, max)
		elseif displayMode == "NUMERIC" or displayMode == "NONE" then
			local curStr = DUnitFrames:NN(cur)
			local maxStr = DUnitFrames:NN(max)
			if curStr ~= nil and maxStr ~= nil then sel:SetFormattedText("%s / %s", curStr, maxStr) end
		end
	end
end

local function ApplyStatusTextEntry(sel, entry, text)
	DUnitFrames:WithLock(sel, "setText", function()
		DUnitFrames:SetFont(sel)
		if text ~= nil and DUnitFrames:CanAccessValue(text) then
			if type(text) ~= "string" or text == "" or not string.find(text, "%d") then return end
			local cur, max = entry.getValues()
			if DUnitFrames:CanAccessValues(cur, max) then
				local newText = DUnitFrames:ModifyText(text, cur, max)
				if newText ~= text then sel:SetText(newText) end
				return
			end
		end
		if entry.slot then ApplySecretTextForSlot(sel, entry) end
	end)
end

function DUnitFrames:HookStatusBarText(fontString, getValues, bar, opts)
	if not fontString then return end
	local st = DUnitFrames:GetState(fontString)
	if st.statusTextEntry then
		st.statusTextEntry.getValues = getValues
		st.statusTextEntry.bar = bar
		if opts then
			st.statusTextEntry.slot = opts.slot
			st.statusTextEntry.unit = opts.unit
			st.statusTextEntry.getUnit = opts.getUnit
			st.statusTextEntry.isHealth = opts.isHealth == true
		end
		return
	end
	local entry = {
		["fontString"] = fontString,
		["getValues"] = getValues,
		["bar"] = bar,
		["slot"] = opts and opts.slot or nil,
		["unit"] = opts and opts.unit or nil,
		["getUnit"] = opts and opts.getUnit or nil,
		["isHealth"] = opts and opts.isHealth == true or false
	}
	st.statusTextEntry = entry
	tinsert(statusTextRegistry, entry)
	DUnitFrames:SafeHook(fontString, "SetText", function(sel, text) ApplyStatusTextEntry(sel, entry, text) end)
	DUnitFrames:SetFont(fontString)
	local existing = fontString:GetText()
	if not DUnitFrames:CanAccessValue(existing) then
		if SafeBool(fontString:IsShown()) then ApplyStatusTextEntry(fontString, entry, nil) end
	elseif existing and existing ~= "" then
		fontString:SetText(existing)
	end
end

function DUnitFrames:HookManaTextVisibility(fontString)
	if not fontString then return end
	DUnitFrames:SafeHook(fontString, "Show", function(sel)
		if DUnitFrames:HPHeight() >= 32 then sel:Hide() end
	end)
end

function DUnitFrames:LayoutBarTexts(leftText, rightText, centerText, bar, isHealth, rightInset)
	if not bar then return end
	local insetR = rightInset or -2
	local insideHealth = isHealth and DUnitFrames:GetConfig("namemode", "Over Portrait") == "Inside Health"
	if leftText then
		leftText:ClearAllPoints()
		if insideHealth then
			leftText:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 2, 2)
		else
			leftText:SetPoint("LEFT", bar, "LEFT", 2, 0)
		end
	end
	if rightText then
		rightText:ClearAllPoints()
		if insideHealth then
			rightText:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", insetR, 2)
		else
			rightText:SetPoint("RIGHT", bar, "RIGHT", insetR, 0)
		end
	end
	if centerText then
		centerText:ClearAllPoints()
		if insideHealth then
			centerText:SetPoint("BOTTOM", bar, "BOTTOM", 0, 2)
		else
			centerText:SetPoint("CENTER", bar, "CENTER", 0, 0)
		end
	end
end

function DUnitFrames:PositionNameEntry(entry)
	local nameFS = entry.nameFS
	if not nameFS then return end
	local mode = DUnitFrames:GetConfig("namemode", "Over Portrait")
	DUnitFrames:SetFont(nameFS, DUnitFrames:GetConfig("namesize", 10))
	if mode == "Hide" then
		nameFS:SetAlpha(0)
		return
	end
	nameFS:SetAlpha(1)
	nameFS:ClearAllPoints()
	if mode == "Over Portrait" and entry.portrait then
		nameFS:SetPoint("BOTTOM", entry.portrait, "TOP", 0, entry.overPortraitY or 12)
	elseif mode == "Over Health" then
		local buffsOnTop = entry.owner and entry.owner.buffsOnTop
		local hAnchor = entry.getHealthAnchor and entry.getHealthAnchor() or entry.healthAnchor
		local hBar = entry.getHealthBar and entry.getHealthBar() or entry.healthBar
		if buffsOnTop and entry.manaBar then
			nameFS:SetPoint("TOP", entry.manaBar, "BOTTOM", 0, -4)
		elseif hAnchor then
			nameFS:SetPoint("BOTTOM", hAnchor, "TOP", 0, entry.overHealthY or 6)
		elseif hBar then
			nameFS:SetPoint("BOTTOM", hBar, "TOP", 0, entry.overHealthY or 6)
		end
	elseif mode == "Inside Health" then
		local hBar = entry.getHealthBar and entry.getHealthBar() or entry.healthBar
		if hBar then
			nameFS:SetPoint("TOP", hBar, "TOP", 0, -1)
		elseif entry.portrait then
			nameFS:SetPoint("BOTTOM", entry.portrait, "TOP", 0, entry.overPortraitY or 12)
		end
	elseif entry.portrait then
		nameFS:SetPoint("BOTTOM", entry.portrait, "TOP", 0, entry.overPortraitY or 12)
	end
end

function DUnitFrames:RegisterNameText(nameFS, opts)
	if not nameFS then return end
	local st = DUnitFrames:GetState(nameFS)
	if st.nameEntry then
		for k, v in pairs(opts) do
			st.nameEntry[k] = v
		end
		DUnitFrames:PositionNameEntry(st.nameEntry)
		return
	end
	local entry = {
		["nameFS"] = nameFS,
		["owner"] = opts.owner,
		["portrait"] = opts.portrait,
		["healthBar"] = opts.healthBar,
		["healthAnchor"] = opts.healthAnchor,
		["getHealthBar"] = opts.getHealthBar,
		["getHealthAnchor"] = opts.getHealthAnchor,
		["manaBar"] = opts.manaBar,
		["overPortraitY"] = opts.overPortraitY,
		["overHealthY"] = opts.overHealthY
	}
	st.nameEntry = entry
	tinsert(nameRegistry, entry)
	DUnitFrames:SafeHook(nameFS, "SetText", function(sel)
		DUnitFrames:WithLock(sel, "setName", function()
			DUnitFrames:SetFont(sel, DUnitFrames:GetConfig("namesize", 10))
			if DUnitFrames:GetConfig("namemode", "Over Portrait") == "Hide" then
				sel:SetAlpha(0)
			else
				sel:SetAlpha(1)
			end
		end)
	end)
	DUnitFrames:PositionNameEntry(entry)
end

function DUnitFrames:UpdateBorderColors()
	for i = 1, #borderRegistry do
		DUnitFrames:ApplyBorderEntry(borderRegistry[i])
	end
	DUnitFrames:UpdateAllThreat()
end

function DUnitFrames:UpdateBarColors()
	for i = 1, #statusBarRegistry do
		if statusBarRegistry[i].isHealth then DUnitFrames:ApplyStatusBarEntry(statusBarRegistry[i]) end
	end
end

function DUnitFrames:UpdateBarTextures()
	for i = 1, #statusBarRegistry do
		DUnitFrames:ApplyStatusBarEntry(statusBarRegistry[i], true)
	end
	if DUnitFrames.UpdateAlternateManaBar then DUnitFrames:UpdateAlternateManaBar() end
end

local function CanRefreshBarText(bar)
	if not bar then return false end
	local v = bar.GetValue and bar:GetValue() or nil
	local vmin, vmax
	if bar.GetMinMaxValues then vmin, vmax = bar:GetMinMaxValues() end
	return DUnitFrames:CanAccessValues(v, vmin, vmax)
end

function DUnitFrames:UpdateStatusBarTexts()
	local refreshedBars = {}
	for i = 1, #statusTextRegistry do
		local entry = statusTextRegistry[i]
		local bar = entry.bar
		if bar and CanRefreshBarText(bar) then
			if not refreshedBars[bar] then
				refreshedBars[bar] = true
				if bar.UpdateTextString then
					bar:UpdateTextString()
				elseif TextStatusBar_UpdateTextString then
					TextStatusBar_UpdateTextString(bar)
				end
			end
		elseif entry.fontString and SafeBool(entry.fontString:IsShown()) then
			local existing = entry.fontString:GetText()
			if entry.slot then
				if not DUnitFrames:CanAccessValue(existing) or (type(existing) == "string" and string.find(existing, "%d") ~= nil) then
					ApplyStatusTextEntry(entry.fontString, entry, nil)
				end
			elseif DUnitFrames:CanAccessValue(existing) and existing then
				entry.fontString:SetText(existing)
			end
		end
	end
	if DUnitFrames.UpdateAlternateManaBar then DUnitFrames:UpdateAlternateManaBar() end
	if DUnitFrames.UpdateLegacyPartyTexts then DUnitFrames:UpdateLegacyPartyTexts() end
end

function DUnitFrames:UpdateNames()
	for i = 1, #nameRegistry do
		DUnitFrames:PositionNameEntry(nameRegistry[i])
	end
	if DUnitFrames.UpdatePlayerFrameLayout then DUnitFrames:UpdatePlayerFrameLayout() end
	for i = 1, #targetControllers do
		targetControllers[i]:UpdateLayout()
	end
	DUnitFrames:UpdateAllThreat()
end

function DUnitFrames:UpdateAllThreat()
	for i = 1, #targetControllers do
		targetControllers[i]:UpdateThreat()
	end
end

function DUnitFrames:UpdatePortraits()
	if not UnitFramePortrait_Update then return end
	if PlayerFrame then UnitFramePortrait_Update(PlayerFrame) end
	if TargetFrame and SafeUnitExists("target") then UnitFramePortrait_Update(TargetFrame) end
	if FocusFrame and SafeUnitExists("focus") then UnitFramePortrait_Update(FocusFrame) end
	if DUnitFrames:IsModernPartyFrame() then
		for memberFrame in PartyFrame.PartyMemberFramePool:EnumerateActive() do
			if SafeUnitExists(memberFrame.unit) then UnitFramePortrait_Update(memberFrame) end
		end
	else
		for id = 1, 4 do
			local pf = _G["PartyMemberFrame" .. id]
			if pf and SafeUnitExists("party" .. id) then UnitFramePortrait_Update(pf) end
		end
	end
	for i = 1, #targetControllers do
		targetControllers[i]:RequestSpecInspect()
	end
end

function DUnitFrames:UpdateAllUnitFrames()
	if DUnitFrames.UpdatePlayerFrame then DUnitFrames:UpdatePlayerFrame() end
	if DUnitFrames.UpdateTargetFrame then DUnitFrames:UpdateTargetFrame() end
	if DUnitFrames.UpdateTargetTexture then DUnitFrames:UpdateTargetTexture() end
	if DUnitFrames.UpdateFocusFrame then DUnitFrames:UpdateFocusFrame() end
	if DUnitFrames.UpdateFocusTexture then DUnitFrames:UpdateFocusTexture() end
	if DUnitFrames.UpdatePartyMemberFrames then DUnitFrames:UpdatePartyMemberFrames() end
	if DUnitFrames.UpdatePartyTextures then DUnitFrames:UpdatePartyTextures() end
end

local inspectFrame = nil
local inspectPendingUnit = nil
local inspectControllers = {}

local function EnsureInspectFrame()
	if inspectFrame or not CanInspect or not GetInspectSpecialization or not GetSpecializationInfoByID then return end
	inspectFrame = CreateFrame("Frame")
	inspectFrame:SetScript("OnEvent", function(sel, _, guid)
		sel:UnregisterEvent("INSPECT_READY")
		local unit = inspectPendingUnit
		inspectPendingUnit = nil
		if not unit or not DUnitFrames:GetConfig("showspecs", true) or InCombatLockdown() then
			if ClearInspectPlayer then ClearInspectPlayer() end
			return
		end
		local unitGuid = UnitGUID(unit)
		if DUnitFrames:CanAccessValues(guid, unitGuid) and guid and unitGuid and guid ~= unitGuid then
			if ClearInspectPlayer then ClearInspectPlayer() end
			return
		end
		local specID = GetInspectSpecialization(unit)
		if ClearInspectPlayer then ClearInspectPlayer() end
		if not DUnitFrames:CanAccessValue(specID) or not specID or specID <= 0 then return end
		local id, _, _, icon = GetSpecializationInfoByID(specID)
		local ctrl = inspectControllers[unit]
		if id ~= nil and icon and ctrl and ctrl.portrait then
			ctrl.portrait:SetTexture(icon)
			ctrl.portrait:SetTexCoord(0, 1, 0, 1)
			portraitCustomMap[ctrl.portrait] = true
		end
	end)
end

local function RequestUnitSpecInspect(unit)
	if not CanInspect or not GetInspectSpecialization or not GetSpecializationInfoByID then return end
	if not DUnitFrames:GetConfig("showspecs", true) or InCombatLockdown() then return end
	if not SafeUnitExists(unit) or not IsSafePlayer(unit) then return end
	if not SafeBool(CanInspect(unit)) or not SafeBool(CheckInteractDistance(unit, 1)) then return end
	EnsureInspectFrame()
	if not inspectFrame then return end
	inspectPendingUnit = unit
	inspectFrame:RegisterEvent("INSPECT_READY")
	NotifyInspect(unit)
end

local function GetClassificationTexture(unit)
	local class = UnitClassification(unit)
	if DUnitFrames:CanAccessValue(class) then
		if class == "worldboss" or class == "elite" then
			return MEDIA_PATH .. "UI-TargetingFrame-Elite", class
		elseif class == "rareelite" then
			return MEDIA_PATH .. "UI-TargetingFrame-Rare-Elite", class
		elseif class == "rare" then
			return MEDIA_PATH .. "UI-TargetingFrame-Rare", class
		end
		return MEDIA_PATH .. "UI-TargetingFrame", class
	end
	return MEDIA_PATH .. "UI-TargetingFrame", nil
end

local function FindThreatBorder(threatFrame)
	if not threatFrame then return nil end
	local regions = {threatFrame:GetRegions()}
	for i = 1, #regions do
		local r = regions[i]
		if r and r.GetObjectType and r:GetObjectType() == "Texture" and r ~= threatFrame.bg then return r end
	end
	return select(3, threatFrame:GetRegions())
end

function DUnitFrames:SetupTargetLikeFrame(cfg)
	local frame = cfg.frame
	if not frame then return nil end
	local unit = cfg.unit
	local totUnit = cfg.totUnit
	local isModern = DUnitFrames:IsModernTargetFrame(frame)
	local ctrl = {
		["frame"] = frame,
		["unit"] = unit,
		["isModern"] = isModern
	}
	tinsert(targetControllers, ctrl)
	inspectControllers[unit] = ctrl

	local healthBar
	local healthContainer
	local manaBar
	local nameFS
	local portrait
	local deadText
	local unconsciousText
	local threatFrame
	local threatBorder
	local customThreatText
	local borderTextures = {}
	local totBorderTex
	local healthTexts = {}
	local manaTexts = {}
	local legacyTexFrame
	local legacyFlash
	local legacyBg
	local legacyNameBg
	local combatHealthBar
	local combatHealthActive = false

	local function GetActiveHealthAnchor()
		if combatHealthActive and combatHealthBar then return combatHealthBar end
		return healthContainer or healthBar
	end

	local function GetActiveHealthBar()
		if combatHealthActive and combatHealthBar then return combatHealthBar end
		return healthBar
	end

	local function SyncCombatHealthBarVisuals(targetUnit, customPath)
		if not combatHealthBar or not healthBar then return end
		local st = DUnitFrames:GetState(healthBar)
		local barEntry = st and st.barEntry
		if not barEntry then return end
		local u = targetUnit or unit
		local cPath = customPath
		if cPath == nil then cPath = DUnitFrames:GetCustomBarTexturePath() end
		local spec = {
			["defaultAtlas"] = barEntry.defaultAtlas,
			["statusAtlas"] = barEntry.statusAtlas,
			["getDefaultAtlas"] = barEntry.getDefaultAtlas,
			["getStatusAtlas"] = barEntry.getStatusAtlas,
			["useForeverBar"] = barEntry.useForeverBar
		}
		ApplyModernHealthBar(combatHealthBar, spec, u, cPath)
		local tex = combatHealthBar:GetStatusBarTexture()
		if tex and tex.SetDrawLayer then tex:SetDrawLayer("BACKGROUND", 0) end
	end

	local function EnsureCombatHealthBar()
		if combatHealthBar or not isModern then return combatHealthBar end
		local content = frame.TargetFrameContent
		local main = content and content.TargetFrameContentMain
		if not main then return nil end
		local parent = content or main
		combatHealthBar = CreateFrame("StatusBar", nil, parent)
		if combatHealthBar.EnableMouse then combatHealthBar:EnableMouse(false) end
		if combatHealthBar.SetFrameLevel then
			local mainLevel = main.GetFrameLevel and main:GetFrameLevel() or nil
			local contentLevel = content and content.GetFrameLevel and content:GetFrameLevel() or nil
			if DUnitFrames:CanAccessValues(mainLevel, contentLevel) and contentLevel and mainLevel and contentLevel < mainLevel then
				combatHealthBar:SetFrameLevel(contentLevel)
			elseif DUnitFrames:CanAccessValue(mainLevel) and mainLevel and mainLevel > 1 then
				combatHealthBar:SetFrameLevel(mainLevel - 1)
			end
		end
		combatHealthBar:Hide()
		if healthBar then
			DUnitFrames:SafeHook(healthBar, "SetMinMaxValues", function(_, mn, mx)
				if combatHealthActive and combatHealthBar then combatHealthBar:SetMinMaxValues(mn, mx) end
			end)
			DUnitFrames:SafeHook(healthBar, "SetValue", function(_, val, interp)
				if combatHealthActive and combatHealthBar then combatHealthBar:SetValue(val, interp) end
			end)
			DUnitFrames:SafeHook(healthBar, "SetAlpha", function(sel)
				if combatHealthActive then
					DUnitFrames:WithLock(sel, "combatAlpha", function() sel:SetAlpha(0) end)
				end
			end)
		end
		return combatHealthBar
	end

	local function SetCombatHealthBarActive(active)
		if not isModern then return end
		if active then
			local bar = EnsureCombatHealthBar()
			local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
			if not bar or not main then return end
			local modernHpH = DUnitFrames:GetModernBarLayout()
			local isForever = DUnitFrames:IsForever()
			local x = 24
			local w = isForever and 120 or 124
			local topY = isForever and -26.5 or -40
			combatHealthActive = true
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", main, "TOPLEFT", x, topY)
			bar:SetSize(w, modernHpH)
			SyncCombatHealthBarVisuals(unit)
			if healthBar then
				if healthBar.GetMinMaxValues then
					local mn, mx = healthBar:GetMinMaxValues()
					bar:SetMinMaxValues(mn, mx)
				end
				if healthBar.GetValue then bar:SetValue(healthBar:GetValue()) end
				DUnitFrames:WithLock(healthBar, "combatAlpha", function() healthBar:SetAlpha(0) end)
			end
			if healthContainer and healthContainer.TempMaxHealthLoss then
				healthContainer.TempMaxHealthLoss:SetAlpha(0)
			end
			bar:Show()
		else
			if not combatHealthActive and not combatHealthBar then return end
			combatHealthActive = false
			if combatHealthBar then combatHealthBar:Hide() end
			if healthBar then
				DUnitFrames:WithLock(healthBar, "combatAlpha", function() healthBar:SetAlpha(1) end)
			end
			if healthContainer and healthContainer.TempMaxHealthLoss then
				healthContainer.TempMaxHealthLoss:SetAlpha(1)
			end
		end
	end

	if isModern then
		local container = frame.TargetFrameContainer
		local main = frame.TargetFrameContent.TargetFrameContentMain
		local contextual = frame.TargetFrameContent.TargetFrameContentContextual
		healthContainer = main.HealthBarsContainer
		healthBar = healthContainer and healthContainer.HealthBar
		manaBar = main.ManaBar
		nameFS = main.Name
		portrait = container and container.Portrait
		deadText = healthContainer and healthContainer.DeadText
		unconsciousText = healthContainer and healthContainer.UnconsciousText
		threatFrame = contextual and contextual.NumericalThreat
		if container and container.FrameTexture then tinsert(borderTextures, container.FrameTexture) end
		if container and container.BossPortraitFrameTexture then tinsert(borderTextures, container.BossPortraitFrameTexture) end
		if main and main.LevelBackgroundCircle then tinsert(borderTextures, main.LevelBackgroundCircle) end
		local totFrame = frame.totFrame or _G[cfg.totFrameName]
		totBorderTex = totFrame and totFrame.FrameTexture
		if healthContainer then
			healthTexts.left = healthContainer.LeftText
			healthTexts.right = healthContainer.RightText
			healthTexts.center = healthContainer.HealthBarText
		end
		if manaBar then
			manaTexts.left = manaBar.LeftText
			manaTexts.right = manaBar.RightText
			manaTexts.center = manaBar.ManaBarText
		end
	else
		healthBar = _G[cfg.prefix .. "HealthBar"]
		manaBar = _G[cfg.prefix .. "ManaBar"]
		legacyTexFrame = _G[cfg.prefix .. "TextureFrame"]
		nameFS = _G[cfg.prefix .. "TextureFrameName"]
		portrait = _G[cfg.prefix .. "Portrait"]
		deadText = _G[cfg.prefix .. "TextureFrameDeadText"]
		threatFrame = _G[cfg.prefix .. "NumericalThreat"]
		legacyFlash = _G[cfg.prefix .. "Flash"]
		legacyBg = _G[cfg.prefix .. "Background"]
		legacyNameBg = _G[cfg.prefix .. "NameBackground"]
		local mainBorder = _G[cfg.prefix .. "TextureFrameTexture"]
		if mainBorder then tinsert(borderTextures, mainBorder) end
		totBorderTex = _G[cfg.totFrameName .. "TextureFrameTexture"]
	end

	ctrl.portrait = portrait
	ctrl.healthBar = healthBar
	ctrl.manaBar = manaBar
	threatBorder = FindThreatBorder(threatFrame)

	local function GetHealthValues()
		return UnitHealth(unit), UnitHealthMax(unit)
	end

	local function GetPowerValues()
		return UnitPower(unit), UnitPowerMax(unit)
	end

	local function HookLegacyBarTextSet(lText, rText, cText, mL, mR, mC)
		if lText then DUnitFrames:HookStatusBarText(lText, GetHealthValues, healthBar, {["slot"] = "left", ["unit"] = unit, ["isHealth"] = true}) end
		if rText then DUnitFrames:HookStatusBarText(rText, GetHealthValues, healthBar, {["slot"] = "right", ["unit"] = unit, ["isHealth"] = true}) end
		if cText then DUnitFrames:HookStatusBarText(cText, GetHealthValues, healthBar, {["slot"] = "center", ["unit"] = unit, ["isHealth"] = true}) end
		if mL then
			DUnitFrames:HookStatusBarText(mL, GetPowerValues, manaBar, {["slot"] = "left", ["unit"] = unit, ["isHealth"] = false})
			DUnitFrames:HookManaTextVisibility(mL)
		end
		if mR then
			DUnitFrames:HookStatusBarText(mR, GetPowerValues, manaBar, {["slot"] = "right", ["unit"] = unit, ["isHealth"] = false})
			DUnitFrames:HookManaTextVisibility(mR)
		end
		if mC then
			DUnitFrames:HookStatusBarText(mC, GetPowerValues, manaBar, {["slot"] = "center", ["unit"] = unit, ["isHealth"] = false})
			DUnitFrames:HookManaTextVisibility(mC)
		end
	end

	local function ResolveLegacyTextSets()
		local directL = _G[cfg.prefix .. "HealthBarTextLeft"]
		local directR = _G[cfg.prefix .. "HealthBarTextRight"]
		local directC = _G[cfg.prefix .. "HealthBarText"]
		local directML = _G[cfg.prefix .. "ManaBarTextLeft"]
		local directMR = _G[cfg.prefix .. "ManaBarTextRight"]
		local directMC = _G[cfg.prefix .. "ManaBarText"]
		local texL = _G[cfg.prefix .. "TextureFrameHealthBarTextLeft"] or (legacyTexFrame and legacyTexFrame.HealthBarTextLeft)
		local texR = _G[cfg.prefix .. "TextureFrameHealthBarTextRight"] or (legacyTexFrame and legacyTexFrame.HealthBarTextRight)
		local texC = _G[cfg.prefix .. "TextureFrameHealthBarText"] or (legacyTexFrame and legacyTexFrame.HealthBarText)
		local texML = _G[cfg.prefix .. "TextureFrameManaBarTextLeft"] or (legacyTexFrame and legacyTexFrame.ManaBarTextLeft)
		local texMR = _G[cfg.prefix .. "TextureFrameManaBarTextRight"] or (legacyTexFrame and legacyTexFrame.ManaBarTextRight)
		local texMC = _G[cfg.prefix .. "TextureFrameManaBarText"] or (legacyTexFrame and legacyTexFrame.ManaBarText)
		if directL or directR or directC then HookLegacyBarTextSet(directL, directR, directC, directML, directMR, directMC) end
		if texL or texR or texC then HookLegacyBarTextSet(texL, texR, texC, texML, texMR, texMC) end
		if directL then
			healthTexts.left, healthTexts.right, healthTexts.center = directL, directR, directC
			manaTexts.left, manaTexts.right, manaTexts.center = directML, directMR, directMC
		elseif texL then
			healthTexts.left, healthTexts.right, healthTexts.center = texL, texR, texC
			manaTexts.left, manaTexts.right, manaTexts.center = texML, texMR, texMC
		end
	end

	local function ShouldApplyTargetFrameArt()
		local class = SafeUnitExists(unit) and UnitClassification(unit) or "normal"
		return not (DUnitFrames:CanAccessValue(class) and class == "minus")
	end

	local function ShouldUseTargetForeverBar()
		return DUnitFrames:IsForever() and ShouldApplyTargetFrameArt()
	end

	if healthBar then
		DUnitFrames:RegisterStatusBar(healthBar, {
			["unit"] = unit,
			["isHealth"] = true,
			["isModern"] = isModern,
			["mask"] = healthContainer and healthContainer.HealthBarMask,
			["getDefaultAtlas"] = function()
				local class = UnitClassification(unit)
				if DUnitFrames:CanAccessValue(class) and class == "minus" and not DUnitFrames:IsForever() then return "UI-HUD-UnitFrame-Target-MinusMob-PortraitOn-Bar-Health" end
				return "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health"
			end,
			["statusAtlas"] = DUnitFrames:IsForever() and "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status" or "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Health-Status",
			["useForeverBar"] = ShouldUseTargetForeverBar,
			["onApply"] = isModern and function(u, cPath)
				if combatHealthActive then SyncCombatHealthBarVisuals(u, cPath) end
			end or nil
		})
	end

	if manaBar then
		DUnitFrames:RegisterStatusBar(manaBar, {
			["unit"] = unit,
			["isHealth"] = false,
			["isModern"] = isModern,
			["mask"] = manaBar.ManaBarMask,
			["defaultAtlas"] = "UI-HUD-UnitFrame-Target-PortraitOn-Bar-Mana",
			["useForeverBar"] = ShouldUseTargetForeverBar
		})
	end

	if isModern and frame.TargetFrameContainer then
		local isForever = DUnitFrames:IsForever()
		if frame.TargetFrameContainer.FrameTexture then
			DUnitFrames:RegisterModernFrameTexture(frame.TargetFrameContainer.FrameTexture, {
				["file"] = isForever and "UI-Forever-TargetFrame" or "UI-Retail-TargetFrame",
				["cropW"] = isForever and 388 or 384,
				["cropH"] = isForever and 136 or 134,
				["uiW"] = isForever and 194 or 192,
				["uiH"] = isForever and 68 or 67,
				["shouldApply"] = ShouldApplyTargetFrameArt
			})
		end
		if frame.TargetFrameContainer.Flash then
			DUnitFrames:RegisterModernFrameTexture(frame.TargetFrameContainer.Flash, {
				["file"] = isForever and "UI-Forever-TargetFrame-InCombat" or "UI-Retail-TargetFrame-InCombat",
				["cropW"] = isForever and 384 or 376,
				["cropH"] = 134,
				["uiW"] = isForever and 192 or 188,
				["uiH"] = 67,
				["shouldApply"] = ShouldApplyTargetFrameArt
			})
		end
	end

	for i = 1, #borderTextures do
		DUnitFrames:RegisterBorderTexture(borderTextures[i], unit, isModern)
	end

	if totBorderTex then DUnitFrames:RegisterBorderTexture(totBorderTex, totUnit, isModern) end

	if isModern then
		if healthTexts.left then DUnitFrames:HookStatusBarText(healthTexts.left, GetHealthValues, healthBar, {["slot"] = "left", ["unit"] = unit, ["isHealth"] = true}) end
		if healthTexts.right then DUnitFrames:HookStatusBarText(healthTexts.right, GetHealthValues, healthBar, {["slot"] = "right", ["unit"] = unit, ["isHealth"] = true}) end
		if healthTexts.center then DUnitFrames:HookStatusBarText(healthTexts.center, GetHealthValues, healthBar, {["slot"] = "center", ["unit"] = unit, ["isHealth"] = true}) end
		if manaTexts.left then
			DUnitFrames:HookStatusBarText(manaTexts.left, GetPowerValues, manaBar, {["slot"] = "left", ["unit"] = unit, ["isHealth"] = false})
			DUnitFrames:HookManaTextVisibility(manaTexts.left)
		end
		if manaTexts.right then
			DUnitFrames:HookStatusBarText(manaTexts.right, GetPowerValues, manaBar, {["slot"] = "right", ["unit"] = unit, ["isHealth"] = false})
			DUnitFrames:HookManaTextVisibility(manaTexts.right)
		end
		if manaTexts.center then
			DUnitFrames:HookStatusBarText(manaTexts.center, GetPowerValues, manaBar, {["slot"] = "center", ["unit"] = unit, ["isHealth"] = false})
			DUnitFrames:HookManaTextVisibility(manaTexts.center)
		end
	else
		ResolveLegacyTextSets()
		C_Timer.After(3, function()
			ResolveLegacyTextSets()
			ctrl:UpdateLayout()
		end)
	end

	if nameFS then
		DUnitFrames:RegisterNameText(nameFS, {
			["owner"] = frame,
			["portrait"] = portrait,
			["healthBar"] = healthBar,
			["healthAnchor"] = healthContainer or healthBar,
			["getHealthBar"] = GetActiveHealthBar,
			["getHealthAnchor"] = GetActiveHealthAnchor,
			["manaBar"] = manaBar,
			["overPortraitY"] = 12,
			["overHealthY"] = isModern and 4 or 6
		})
	end

	function ctrl:UpdateLayout()
		local insideHealth = DUnitFrames:GetConfig("namemode", "Over Portrait") == "Inside Health"
		local activeBar = GetActiveHealthBar()
		if deadText and activeBar then
			deadText:ClearAllPoints()
			deadText:SetPoint(insideHealth and "BOTTOM" or "CENTER", activeBar, insideHealth and "BOTTOM" or "CENTER", 0, 0)
		end
		if unconsciousText and activeBar then
			unconsciousText:ClearAllPoints()
			unconsciousText:SetPoint(insideHealth and "BOTTOM" or "CENTER", activeBar, insideHealth and "BOTTOM" or "CENTER", 0, 0)
		end
		if not isModern then
			if activeBar then DUnitFrames:LayoutBarTexts(healthTexts.left, healthTexts.right, healthTexts.center, activeBar, true, cfg.rightInset or -3) end
			if manaBar then DUnitFrames:LayoutBarTexts(manaTexts.left, manaTexts.right, manaTexts.center, manaBar, false, cfg.rightInset or -3) end
		else
			if activeBar then DUnitFrames:LayoutBarTexts(healthTexts.left, healthTexts.right, healthTexts.center, activeBar, true, -5) end
			if manaBar then DUnitFrames:LayoutBarTexts(manaTexts.left, manaTexts.right, manaTexts.center, manaBar, false, -5) end
		end
		if nameFS then
			local st = DUnitFrames:GetState(nameFS)
			if st.nameEntry then DUnitFrames:PositionNameEntry(st.nameEntry) end
		end
	end

	function ctrl:UpdateThreat()
		if threatBorder and SafeBool(threatBorder:IsShown()) then
			local r, g, b, isDefault = DUnitFrames:GetBorderColor(unit, threatBorder)
			if r and g and b and not isDefault then
				threatBorder:SetVertexColor(r, g, b, 1)
			else
				threatBorder:SetVertexColor(1, 0, 0, 1)
			end
			if customThreatText then customThreatText:SetText("") end
			return
		end
		if not cfg.customThreat then return end
		if not DUnitFrames:GetConfig("showthreat", true) or not SafeUnitExists(unit) then
			if customThreatText then customThreatText:SetText("") end
			return
		end
		local _, _, threatpct = UnitDetailedThreatSituation("player", unit)
		if not DUnitFrames:CanAccessValue(threatpct) or threatpct == nil or threatpct <= 0 then
			if customThreatText then customThreatText:SetText("") end
			return
		end
		if not customThreatText and healthBar then customThreatText = frame:CreateFontString(nil, "ARTWORK") end
		if not customThreatText then return end
		DUnitFrames:SetFont(customThreatText, 12)
		customThreatText:ClearAllPoints()
		local yOff = DUnitFrames:GetConfig("namemode", "Over Portrait") == "Over Health" and 20 or 6
		customThreatText:SetPoint("BOTTOM", GetActiveHealthAnchor(), "TOP", 0, yOff)
		customThreatText:SetText(string.format("%.0f%%", threatpct))
	end

	function ctrl:RequestSpecInspect()
		RequestUnitSpecInspect(unit)
	end

	function ctrl:UpdateTexture()
		if isModern then
			local container = frame.TargetFrameContainer
			if container and container.FrameTexture then DUnitFrames:ApplyModernFrameTexture(container.FrameTexture) end
			if container and container.Flash then DUnitFrames:ApplyModernFrameTexture(container.Flash) end
			ctrl:UpdateBars()
			for i = 1, #borderTextures do
				local st = DUnitFrames:GetState(borderTextures[i])
				if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
			end
			if totBorderTex then
				local st = DUnitFrames:GetState(totBorderTex)
				if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
			end
			if healthBar then
				local st = DUnitFrames:GetState(healthBar)
				if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry) end
			end
			if manaBar then
				local st = DUnitFrames:GetState(manaBar)
				if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry) end
			end
			ctrl:UpdateLayout()
			ctrl:RequestSpecInspect()
			return
		end

		local mainBorder = borderTextures[1]
		if mainBorder then
			local texPath, class = GetClassificationTexture(unit)
			DUnitFrames:WithLock(mainBorder, "setTexture", function() mainBorder:SetTexture(texPath) end)
			if class == "minus" and legacyFlash then legacyFlash:SetTexture("") end
			local spacer = DUnitFrames:GetBorderSpacer(mainBorder)
			if spacer == nil and legacyTexFrame then
				spacer = legacyTexFrame:CreateTexture(nil, "ARTWORK")
				spacer:SetDrawLayer("ARTWORK", 7)
				DUnitFrames:SetBorderSpacer(mainBorder, spacer)
			end
			if spacer then
				spacer:SetSize(128, 16)
				spacer:ClearAllPoints()
				if DUnitFrames:IsClassicOffset() then
					spacer:SetPoint("LEFT", mainBorder, "LEFT", 2, (cfg.classicSpacerY or 22) - DUnitFrames:HPHeight())
				else
					spacer:SetPoint("LEFT", mainBorder, "LEFT", cfg.retailSpacerX or 4, 21 - DUnitFrames:HPHeight())
				end
				spacer:SetTexture(MEDIA_PATH .. "UI-TargetingFrame_Spacer")
				if DUnitFrames:HPHeight() >= 32 then
					spacer:Hide()
				else
					spacer:Show()
				end
			end
			local st = DUnitFrames:GetState(mainBorder)
			if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
		end
		ctrl:UpdateLayout()
		ctrl:RequestSpecInspect()
	end

	local function UpdateModernSpacer(isMinus, fullBar)
		local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
		local container = frame.TargetFrameContainer
		local anchor = GetActiveHealthAnchor()
		if not main or not anchor then return end
		local spacer = DUnitFrames:EnsureModernSpacer(main, anchor, container and container.FrameTexture and {container.FrameTexture} or nil)
		if not spacer then return end
		if isMinus or fullBar then
			spacer:Hide()
		else
			spacer:Show()
		end
	end

	local function ApplyModernBarsLayout()
		local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
		local class = SafeUnitExists(unit) and UnitClassification(unit) or "normal"
		if DUnitFrames:CanAccessValue(class) and class == "minus" then
			SetCombatHealthBarActive(false)
			UpdateModernSpacer(true, false)
			return
		end
		local modernHpH, modernManaH, gap, fullBar = DUnitFrames:GetModernBarLayout()
		local isForever = DUnitFrames:IsForever()
		local x = 24
		local w = isForever and 120 or 124
		local topY = isForever and -26.5 or -40
		local hpBottomY = topY - modernHpH
		if healthContainer and main then
			healthContainer:ClearAllPoints()
			healthContainer:SetPoint("BOTTOMRIGHT", main, "TOPLEFT", x + w, hpBottomY)
			healthContainer:SetSize(w, modernHpH)
			if healthBar then
				healthBar:ClearAllPoints()
				healthBar:SetPoint("TOPLEFT", healthContainer, "TOPLEFT", 0, 0)
				healthBar:SetSize(w, modernHpH)
			end
			if healthContainer.HealthBarMask then
				healthContainer.HealthBarMask:SetTexture("Interface\\Buttons\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				healthContainer.HealthBarMask:ClearAllPoints()
				healthContainer.HealthBarMask:SetPoint("TOPLEFT", healthContainer, "TOPLEFT", 0, 0)
				healthContainer.HealthBarMask:SetSize(w, modernHpH)
			end
		end
		if manaBar and main then
			manaBar:ClearAllPoints()
			manaBar:SetPoint("TOPLEFT", main, "TOPLEFT", x, hpBottomY - gap)
			manaBar:SetSize(w, modernManaH)
			if manaBar.ManaBarMask then
				manaBar.ManaBarMask:SetTexture("Interface\\Buttons\\WHITE8X8", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				manaBar.ManaBarMask:ClearAllPoints()
				manaBar.ManaBarMask:SetPoint("TOPLEFT", manaBar, "TOPLEFT", 0, 0)
				manaBar.ManaBarMask:SetSize(w, modernManaH)
			end
		end
		SetCombatHealthBarActive(false)
		UpdateModernSpacer(false, fullBar)
		ctrl:UpdateLayout()
	end

	local function ApplyLegacyBarsLayout()
		local hpH = DUnitFrames:HPHeight()
		local manaH = math.max(1, 38 - hpH)
		local isClassic = DUnitFrames:IsClassicOffset()
		if healthBar then
			DUnitFrames:WithLock(healthBar, "layout", function()
				healthBar:SetHeight(hpH)
				healthBar:ClearAllPoints()
				if isClassic then
					healthBar:SetPoint("TOPLEFT", 24, -27)
				else
					healthBar:SetPoint("TOPLEFT", 6, -24)
				end
			end)
		end
		if manaBar then
			DUnitFrames:WithLock(manaBar, "layout", function()
				manaBar:SetHeight(manaH)
				manaBar:ClearAllPoints()
				if isClassic then
					manaBar:SetPoint("TOPLEFT", 24, -27 - hpH - 1)
				else
					manaBar:SetPoint("TOPLEFT", 6, -23 - hpH - 1)
				end
			end)
		end
		ctrl:UpdateLayout()
	end

	function ctrl:UpdateBars()
		if isModern then
			local main = frame.TargetFrameContent and frame.TargetFrameContent.TargetFrameContentMain
			if main and main.ReputationColor then main.ReputationColor:SetAlpha(0) end
			local class = SafeUnitExists(unit) and UnitClassification(unit) or "normal"
			local isMinus = DUnitFrames:CanAccessValue(class) and class == "minus"
			local _, _, _, fullBar = DUnitFrames:GetModernBarLayout()
			if InCombatLockdown() then
				if isMinus then
					SetCombatHealthBarActive(false)
				else
					SetCombatHealthBarActive(true)
				end
				UpdateModernSpacer(isMinus, fullBar)
				ctrl:UpdateLayout()
			else
				UpdateModernSpacer(isMinus, fullBar)
			end
			DUnitFrames:RunOutOfCombat("targetBars:" .. unit, ApplyModernBarsLayout)
			return
		end
		DUnitFrames:RunOutOfCombat("targetBars:" .. unit, ApplyLegacyBarsLayout)
	end

	if isModern then
		DUnitFrames:SafeHook(frame, "CheckClassification", function() ctrl:UpdateTexture() end)
		DUnitFrames:SafeHook(frame, "UpdateHealthBarVisuals", function() ctrl:UpdateTexture() end)
		DUnitFrames:SafeHook(frame, "CheckFaction", function() ctrl:UpdateTexture() end)
		DUnitFrames:SafeHook(frame, "Update", function()
			ctrl:UpdateTexture()
			ctrl:UpdateThreat()
		end)
		DUnitFrames:SafeHook(frame, "AnchorAuraContainer", function() ctrl:UpdateLayout() end)
		local totFrame = frame.totFrame or _G[cfg.totFrameName]
		if totFrame then
			DUnitFrames:SafeHook(totFrame, "Update", function()
				if totBorderTex then
					local st = DUnitFrames:GetState(totBorderTex)
					if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
				end
			end)
		end
	else
		if healthBar then
			DUnitFrames:SafeHook(healthBar, "SetHeight", function(sel)
				if InCombatLockdown() then
					ctrl:UpdateBars()
					return
				end
				DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(DUnitFrames:HPHeight()) end)
			end)
			DUnitFrames:SafeHook(healthBar, "SetSize", function(sel)
				if InCombatLockdown() then
					ctrl:UpdateBars()
					return
				end
				DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(DUnitFrames:HPHeight()) end)
			end)
			DUnitFrames:SafeHook(healthBar, "SetPoint", function(sel)
				if InCombatLockdown() then
					ctrl:UpdateBars()
					return
				end
				DUnitFrames:WithLock(sel, "layout", function()
					if DUnitFrames:IsClassicOffset() then
						sel:SetPoint("TOPLEFT", 24, -27)
					else
						sel:SetPoint("TOPLEFT", 6, -24)
					end
				end)
			end)
		end
		if manaBar then
			DUnitFrames:SafeHook(manaBar, "SetHeight", function(sel)
				if InCombatLockdown() then
					ctrl:UpdateBars()
					return
				end
				DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(math.max(1, 38 - DUnitFrames:HPHeight())) end)
			end)
			DUnitFrames:SafeHook(manaBar, "SetSize", function(sel)
				if InCombatLockdown() then
					ctrl:UpdateBars()
					return
				end
				DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(math.max(1, 38 - DUnitFrames:HPHeight())) end)
			end)
			DUnitFrames:SafeHook(manaBar, "SetPoint", function(sel)
				if InCombatLockdown() then
					ctrl:UpdateBars()
					return
				end
				DUnitFrames:WithLock(sel, "layout", function()
					local hpH = DUnitFrames:HPHeight()
					if DUnitFrames:IsClassicOffset() then
						sel:SetPoint("TOPLEFT", 24, -27 - hpH - 1)
					else
						sel:SetPoint("TOPLEFT", 6, -23 - hpH - 1)
					end
				end)
			end)
		end
		if legacyBg then
			legacyBg:SetHeight(40)
			legacyBg:ClearAllPoints()
			if cfg.hideBackground then legacyBg:Hide() end
			if DUnitFrames:IsClassicOffset() then
				legacyBg:SetPoint("TOPLEFT", 24, -26)
			else
				legacyBg:SetPoint("TOPLEFT", 6, -24)
			end
		end
		if legacyNameBg then DUnitFrames:SetFrameHidden(legacyNameBg, true) end
		if borderTextures[1] then
			DUnitFrames:SafeHook(borderTextures[1], "SetTexture", function(sel)
				DUnitFrames:WithLock(sel, "setTexture", function() ctrl:UpdateTexture() end)
			end)
		end
	end

	local ev = CreateFrame("Frame")
	ev:RegisterEvent(cfg.changeEvent)
	ev:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
	ev:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
	ev:RegisterEvent("UNIT_FACTION")
	ev:RegisterEvent("UNIT_CONNECTION")
	ev:RegisterEvent("UNIT_TARGET")
	ev:SetScript("OnEvent", function(_, event, eventUnit)
		if event == cfg.changeEvent then
			ctrl:UpdateTexture()
			ctrl:UpdateThreat()
		elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "UNIT_THREAT_LIST_UPDATE" then
			ctrl:UpdateThreat()
		elseif event == "UNIT_FACTION" or event == "UNIT_CONNECTION" then
			if eventUnit == unit then ctrl:UpdateTexture() end
		elseif event == "UNIT_TARGET" then
			if eventUnit == unit and totBorderTex then
				local st = DUnitFrames:GetState(totBorderTex)
				if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
			end
		end
	end)

	ctrl:UpdateBars()
	ctrl:UpdateTexture()
	ctrl:UpdateThreat()
	return ctrl
end

if TargetFrame_UpdateAuras then
	hooksecurefunc("TargetFrame_UpdateAuras", function(f)
		for i = 1, #targetControllers do
			if targetControllers[i].frame == f then targetControllers[i]:UpdateLayout() end
		end
	end)
end

if UnitFrame_UpdateThreatIndicator then
	hooksecurefunc("UnitFrame_UpdateThreatIndicator", function() DUnitFrames:UpdateAllThreat() end)
end

local function ApplyCustomClassPortrait(unit, portrait)
	if not IsSafePlayer(unit) then return false end
	local classEng = GetSafeClassEng(unit)
	local coords = classEng and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classEng]
	if not coords then return false end
	local mode = unit == "player" and DUnitFrames:GetConfig("portraitmodeself", "Dark") or DUnitFrames:GetConfig("portraitmode", "Dark")
	if not mode or mode == "Default" then return false end
	if mode == "Old" then
		portrait:SetTexture(MEDIA_PATH .. "UI-CLASSES-CIRCLES-OLD")
	else
		portrait:SetTexture(MEDIA_PATH .. "UI-CLASSES-CIRCLES-" .. mode)
	end
	portrait:SetTexCoord(unpack(coords))
	return true
end

if UnitFramePortrait_Update then
	hooksecurefunc("UnitFramePortrait_Update", function(self)
		if not self or self.unit == nil or self.portrait == nil then return end
		local frameName = DUnitFrames:GetName(self)
		if frameName == "TargetFrameToT" or frameName == "FocusFrameToT" then return end
		DUnitFrames:WithLock(self, "portrait", function()
			local portrait = self.portrait
			local hasMask = portrait.GetNumMaskTextures and (portrait:GetNumMaskTextures() or 0) > 0
			if not hasMask and portraitMaskMap[portrait] == nil and self.CreateMaskTexture and portrait.AddMaskTexture then
				local mask = self:CreateMaskTexture()
				mask:SetAllPoints(portrait)
				mask:SetTexture("Interface/CHARACTERFRAME/TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
				portrait:AddMaskTexture(mask)
				portraitMaskMap[portrait] = mask
			end

			if ApplyCustomClassPortrait(self.unit, portrait) then
				portraitCustomMap[portrait] = true
			elseif portraitCustomMap[portrait] then
				portraitCustomMap[portrait] = false
				portrait:SetTexCoord(0, 1, 0, 1)
			end

			if self.unit == "player" and DUnitFrames.UpdateComboPointsVisibility then DUnitFrames:UpdateComboPointsVisibility() end
		end)
	end)
end
