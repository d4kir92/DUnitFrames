local _, DUnitFrames = ...

local DEFAULT_LEGACY_BAR = "Interface\\TargetingFrame\\UI-StatusBar"
local FADE_SPEED = 5

local isModern = false
local healthBar = nil
local healthContainer = nil
local manaBar = nil
local portrait = nil
local borderTextures = {}
local healthTexts = {}
local manaTexts = {}
local altManaBar = nil
local inVehicleEvent = false

local fadeFrame = nil
local currentAlpha = 1
local targetAlpha = 1
local secretPollElapsed = 0
local hoveredRegions = {}

local fullResourceCurve = nil
if C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then
	fullResourceCurve = C_CurveUtil.CreateCurve()
	fullResourceCurve:SetType(Enum.LuaCurveType.Step)
	fullResourceCurve:AddPoint(0, 1)
	fullResourceCurve:AddPoint(1, 0)
end

local function SafeBool(val)
	return DUnitFrames:CanAccessValue(val) and val == true
end

local function GetPlayerUnit()
	return (PlayerFrame and PlayerFrame.unit) or "player"
end

local function IsPlayerInVehicle()
	if GetPlayerUnit() == "vehicle" then return true end
	if UnitInVehicle and SafeBool(UnitInVehicle("player")) then return true end
	return inVehicleEvent
end

local function GetComboPointFrames()
	local frames = {}
	if ComboPointPlayerFrame then tinsert(frames, {["frame"] = ComboPointPlayerFrame, ["useParent"] = true}) end
	if RogueComboPointBarFrame then tinsert(frames, {["frame"] = RogueComboPointBarFrame, ["useParent"] = false}) end
	if DruidComboPointBarFrame then tinsert(frames, {["frame"] = DruidComboPointBarFrame, ["useParent"] = false}) end
	if ComboFrame then tinsert(frames, {["frame"] = ComboFrame, ["useParent"] = false}) end
	return frames
end

function DUnitFrames:HasComboPointFrame()
	return #GetComboPointFrames() > 0
end

function DUnitFrames:UpdateComboPointsVisibility()
	local hide = DUnitFrames:GetConfig("hidecombopoints", false)
	local list = GetComboPointFrames()
	for i = 1, #list do
		local item = list[i]
		local f = item.frame
		if item.useParent then
			DUnitFrames:SetFrameHidden(f, hide)
		else
			DUnitFrames:SafeHook(f, "SetAlpha", function(sel)
				if DUnitFrames:GetConfig("hidecombopoints", false) then
					DUnitFrames:WithLock(sel, "comboAlpha", function() sel:SetAlpha(0) end)
				end
			end)
			DUnitFrames:WithLock(f, "comboAlpha", function() f:SetAlpha(hide and 0 or 1) end)
		end
	end
end

local function IsRegionHovered(region)
	if not region then return false end
	if region.IsMouseOver then
		local over = region:IsMouseOver()
		if DUnitFrames:CanAccessValue(over) then
			return over == true
		end
	end
	return hoveredRegions[region] == true
end

local function IsPlayerFrameHovered()
	if IsRegionHovered(PlayerFrame) then return true end
	if IsRegionHovered(healthBar) then return true end
	if IsRegionHovered(manaBar) then return true end
	return false
end

local function EvaluateHideWhenFull()
	if not DUnitFrames:GetConfig("hidewhenfull", false) then return false, false end
	if not PlayerFrame then return false, false end
	if (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and SafeBool(UnitAffectingCombat("player"))) then return false, false end
	if SafeBool(UnitExists("target")) then return false, false end
	if IsPlayerFrameHovered() then return false, false end

	local hp = UnitHealth("player")
	local hpMax = UnitHealthMax("player")
	if not DUnitFrames:CanAccessValues(hp, hpMax) then return nil, true end
	if hp < hpMax then return false, false end

	local manaCur = UnitPower("player", Enum.PowerType.Mana)
	local manaMax = UnitPowerMax("player", Enum.PowerType.Mana)
	if not DUnitFrames:CanAccessValues(manaCur, manaMax) then return nil, true end
	if manaMax > 0 and manaCur < manaMax then return false, false end

	local energyCur = UnitPower("player", Enum.PowerType.Energy)
	local energyMax = UnitPowerMax("player", Enum.PowerType.Energy)
	if not DUnitFrames:CanAccessValues(energyCur, energyMax) then return nil, true end
	if energyMax > 0 and energyCur < energyMax then return false, false end

	return true, false
end

local function SecretHideOnUpdate(_, elapsed)
	secretPollElapsed = secretPollElapsed + elapsed
	if secretPollElapsed < 0.1 then return end
	secretPollElapsed = 0
	DUnitFrames:UpdateHideWhenFull()
end

local function FadeOnUpdate(sel, elapsed)
	local step = elapsed * FADE_SPEED
	if currentAlpha < targetAlpha then
		currentAlpha = DUnitFrames:Clamp(currentAlpha + step, 0, targetAlpha)
	elseif currentAlpha > targetAlpha then
		currentAlpha = DUnitFrames:Clamp(currentAlpha - step, targetAlpha, 1)
	end
	if PlayerFrame then PlayerFrame:SetAlpha(currentAlpha) end
	if currentAlpha == targetAlpha then sel:SetScript("OnUpdate", nil) end
end

function DUnitFrames:UpdateHideWhenFull()
	if not PlayerFrame then return end
	if not DUnitFrames:GetConfig("hidewhenfull", false) then
		targetAlpha = 1
		currentAlpha = 1
		if fadeFrame then fadeFrame:SetScript("OnUpdate", nil) end
		PlayerFrame:SetAlpha(1)
		return
	end
	local shouldHide, isSecret = EvaluateHideWhenFull()
	if isSecret then
		if fullResourceCurve and UnitHealthPercent then
			local secretAlpha = UnitHealthPercent("player", true, fullResourceCurve)
			PlayerFrame:SetAlpha(secretAlpha)
		else
			PlayerFrame:SetAlpha(1)
		end
		if fadeFrame and fadeFrame:GetScript("OnUpdate") ~= SecretHideOnUpdate then
			secretPollElapsed = 0
			fadeFrame:SetScript("OnUpdate", SecretHideOnUpdate)
		end
		return
	end
	if fullResourceCurve and UnitHealthPercent and not DUnitFrames:CanAccessValue(UnitHealth("player")) then
		PlayerFrame:SetAlpha(1)
		if fadeFrame and fadeFrame:GetScript("OnUpdate") ~= SecretHideOnUpdate then
			secretPollElapsed = 0
			fadeFrame:SetScript("OnUpdate", SecretHideOnUpdate)
		end
		return
	end
	targetAlpha = shouldHide and 0 or 1
	if currentAlpha ~= targetAlpha and fadeFrame then
		fadeFrame:SetScript("OnUpdate", FadeOnUpdate)
	elseif fadeFrame and fadeFrame:GetScript("OnUpdate") == SecretHideOnUpdate then
		fadeFrame:SetScript("OnUpdate", nil)
		PlayerFrame:SetAlpha(currentAlpha)
	end
end

local function SetupHideWhenFull()
	if fadeFrame or not PlayerFrame then return end
	fadeFrame = CreateFrame("Frame")
	fadeFrame:RegisterUnitEvent("UNIT_HEALTH", "player")
	fadeFrame:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
	fadeFrame:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	fadeFrame:RegisterUnitEvent("UNIT_MAXPOWER", "player")
	fadeFrame:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
	fadeFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
	fadeFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
	fadeFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
	fadeFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
	fadeFrame:SetScript("OnEvent", function() DUnitFrames:UpdateHideWhenFull() end)

	local function HookHover(region)
		if not region or not region.HookScript then return end
		region:HookScript("OnEnter", function(sel)
			hoveredRegions[sel] = true
			DUnitFrames:UpdateHideWhenFull()
		end)
		region:HookScript("OnLeave", function(sel)
			hoveredRegions[sel] = nil
			DUnitFrames:UpdateHideWhenFull()
		end)
		if not region.HasScript or region:HasScript("OnHide") then
			region:HookScript("OnHide", function(sel)
				if hoveredRegions[sel] then
					hoveredRegions[sel] = nil
					DUnitFrames:UpdateHideWhenFull()
				end
			end)
		end
	end

	HookHover(PlayerFrame)
	HookHover(healthBar)
	HookHover(manaBar)
	DUnitFrames:UpdateHideWhenFull()
end

function DUnitFrames:UpdateAlternateManaBar()
	if not altManaBar then return end
	local texPath = DUnitFrames:GetCustomBarTexturePath() or DEFAULT_LEGACY_BAR
	altManaBar:SetStatusBarTexture(texPath)
	DUnitFrames:SetFont(altManaBar.textl, 9)
	DUnitFrames:SetFont(altManaBar.textr, 9)

	if not DUnitFrames:GetConfig("alternatemanabar", true) then
		altManaBar:Hide()
		return
	end
	if IsPlayerInVehicle() then
		altManaBar:Hide()
		return
	end
	if PlayerFrame_GetAlternatePowerBar and PlayerFrame_GetAlternatePowerBar() ~= nil then
		altManaBar:Hide()
		return
	end
	local powerType = UnitPowerType("player")
	local manaCur = UnitPower("player", Enum.PowerType.Mana)
	local manaMax = UnitPowerMax("player", Enum.PowerType.Mana)
	if not DUnitFrames:CanAccessValues(powerType, manaCur, manaMax) then
		altManaBar:Hide()
		return
	end
	if powerType == Enum.PowerType.Mana or manaMax <= 0 then
		altManaBar:Hide()
		return
	end
	altManaBar:SetMinMaxValues(0, manaMax)
	altManaBar:SetValue(manaCur)
	altManaBar.textl:SetText(DUnitFrames:PN(manaCur, manaMax))
	altManaBar.textr:SetText(tostring(DUnitFrames:NN(manaCur)))
	altManaBar:Show()
end

local function SetupAlternateManaBar()
	if altManaBar or not PlayerFrame or not manaBar then return end
	local rawW = manaBar.GetWidth and manaBar:GetWidth() or 120
	local sw = (DUnitFrames:CanAccessValue(rawW) and rawW and rawW > 0) and (rawW + 4) or 124
	local sh = 16

	altManaBar = CreateFrame("StatusBar", nil, PlayerFrame)
	altManaBar:SetSize(sw, sh)
	altManaBar:SetPoint("TOP", manaBar, "BOTTOM", 0, isModern and -6 or -10)
	altManaBar:SetStatusBarTexture(DUnitFrames:GetCustomBarTexturePath() or DEFAULT_LEGACY_BAR)
	altManaBar:SetStatusBarColor(0, 0.35, 1, 1)

	local bg = altManaBar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(altManaBar)
	bg:SetColorTexture(0, 0, 0, 0.5)

	local border = altManaBar:CreateTexture(nil, "BORDER")
	border:SetTexture("Interface\\Tooltips\\UI-StatusBar-Border")
	border:SetTexCoord(0, 1, 1, 0)
	border:SetSize(sw + 3, sh + 4)
	border:SetPoint("BOTTOM", altManaBar, "BOTTOM", 0, -2)

	altManaBar.textl = altManaBar:CreateFontString(nil, "ARTWORK", "TextStatusBarText")
	altManaBar.textl:SetPoint("LEFT", altManaBar, "LEFT", 5, 0)
	DUnitFrames:SetFont(altManaBar.textl, 9)

	altManaBar.textr = altManaBar:CreateFontString(nil, "ARTWORK", "TextStatusBarText")
	altManaBar.textr:SetPoint("RIGHT", altManaBar, "RIGHT", -5, 0)
	DUnitFrames:SetFont(altManaBar.textr, 9)

	altManaBar:RegisterUnitEvent("UNIT_POWER_UPDATE", "player")
	altManaBar:RegisterUnitEvent("UNIT_MAXPOWER", "player")
	altManaBar:RegisterUnitEvent("UNIT_DISPLAYPOWER", "player")
	altManaBar:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
	altManaBar:RegisterEvent("PLAYER_ENTERING_WORLD")
	altManaBar:SetScript("OnEvent", function() DUnitFrames:UpdateAlternateManaBar() end)

	DUnitFrames:UpdateAlternateManaBar()
end

function DUnitFrames:UpdatePlayerFrameLayout()
	if healthBar then DUnitFrames:LayoutBarTexts(healthTexts.left, healthTexts.right, healthTexts.center, healthBar, true, -2) end
	if manaBar then DUnitFrames:LayoutBarTexts(manaTexts.left, manaTexts.right, manaTexts.center, manaBar, false, -2) end
	if PlayerName then
		local st = DUnitFrames:GetState(PlayerName)
		if st.nameEntry then DUnitFrames:PositionNameEntry(st.nameEntry) end
	end
end

local function UpdateModernPlayerSpacer(fullBar)
	local main = PlayerFrame and PlayerFrame.PlayerFrameContent and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
	local container = PlayerFrame and PlayerFrame.PlayerFrameContainer
	if not main or not healthContainer then return end
	local regs = {}
	if container and container.FrameTexture then tinsert(regs, container.FrameTexture) end
	if container and container.AlternatePowerFrameTexture then tinsert(regs, container.AlternatePowerFrameTexture) end
	local spacer = DUnitFrames:EnsureModernSpacer(main, healthContainer, regs)
	if not spacer then return end
	if IsPlayerInVehicle() or fullBar then
		spacer:Hide()
	else
		spacer:Show()
	end
end

local function ApplyModernPlayerBarsLayout()
	if IsPlayerInVehicle() then
		UpdateModernPlayerSpacer(true)
		return
	end
	local main = PlayerFrame and PlayerFrame.PlayerFrameContent and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
	local container = PlayerFrame and PlayerFrame.PlayerFrameContainer
	local modernHpH, modernManaH, gap, fullBar = DUnitFrames:GetModernBarLayout()
	local isForever = DUnitFrames:IsForever()
	local altShown = container and container.AlternatePowerFrameTexture and container.AlternatePowerFrameTexture:IsShown()
	local x = isForever and 89 or 85
	local w = isForever and 120 or 124
	local topY = isForever and (altShown and -29 or -28.5) or -40.5
	local hpBottomY = topY - modernHpH
	if healthContainer and main then
		healthContainer:ClearAllPoints()
		healthContainer:SetPoint("TOPLEFT", main, "TOPLEFT", x, topY)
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
	UpdateModernPlayerSpacer(fullBar)
	DUnitFrames:UpdatePlayerFrameLayout()
end

local function ApplyModernPlayerBars()
	local _, _, _, fullBar = DUnitFrames:GetModernBarLayout()
	UpdateModernPlayerSpacer(fullBar)
	DUnitFrames:RunOutOfCombat("playerBars", ApplyModernPlayerBarsLayout)
end

local function ApplyLegacyPlayerBarsLayout()
	local hpH = DUnitFrames:HPHeight()
	local inVehicle = IsPlayerInVehicle()
	local isClassic = DUnitFrames:IsClassicOffset()
	if healthBar then
		DUnitFrames:WithLock(healthBar, "layout", function()
			healthBar:SetHeight(inVehicle and 12 or hpH)
			healthBar:ClearAllPoints()
			if isClassic then
				healthBar:SetPoint("TOPLEFT", 91, -27)
			else
				healthBar:SetPoint("TOPLEFT", 107, -24)
			end
		end)
	end
	if manaBar then
		DUnitFrames:WithLock(manaBar, "layout", function()
			manaBar:SetHeight(math.max(1, 38 - hpH))
			manaBar:ClearAllPoints()
			if isClassic then
				manaBar:SetPoint("TOPLEFT", 90, -27 - hpH - 1)
			else
				manaBar:SetPoint("TOPLEFT", 107, -24 - hpH - 1)
			end
		end)
	end
	DUnitFrames:UpdatePlayerFrameLayout()
end

function DUnitFrames:UpdatePlayerFrame()
	if isModern then
		local container = PlayerFrame and PlayerFrame.PlayerFrameContainer
		local main = PlayerFrame and PlayerFrame.PlayerFrameContent and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
		if container and container.FrameTexture then DUnitFrames:ApplyModernFrameTexture(container.FrameTexture) end
		if container and container.AlternatePowerFrameTexture then DUnitFrames:ApplyModernFrameTexture(container.AlternatePowerFrameTexture) end
		if container and container.FrameFlash then DUnitFrames:ApplyModernFrameTexture(container.FrameFlash) end
		if main and main.StatusTexture then DUnitFrames:ApplyModernFrameTexture(main.StatusTexture) end
		ApplyModernPlayerBars()
		for i = 1, #borderTextures do
			local st = DUnitFrames:GetState(borderTextures[i])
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
		DUnitFrames:UpdatePlayerFrameLayout()
		DUnitFrames:UpdateAlternateManaBar()
		return
	end

	local mediaPath = DUnitFrames:GetMediaPath()
	local texture = mediaPath .. "UI-TargetingFrame"
	if PlayerFrameTexture then PlayerFrameTexture:SetTexture(texture) end
	if PlayerStatusTexture then PlayerStatusTexture:SetTexture(mediaPath .. "UI-Player-Status") end

	local hpH = DUnitFrames:HPHeight()
	local inVehicle = IsPlayerInVehicle()
	local isClassic = DUnitFrames:IsClassicOffset()

	DUnitFrames:RunOutOfCombat("playerBars", ApplyLegacyPlayerBarsLayout)

	if PlayerFrameTexture then
		local spacer = DUnitFrames:GetBorderSpacer(PlayerFrameTexture)
		if spacer == nil then
			local parent = DUnitFrames:GetParent(PlayerFrameTexture)
			if parent then
				spacer = parent:CreateTexture(nil, "ARTWORK")
				spacer:SetDrawLayer("ARTWORK", 7)
				DUnitFrames:SetBorderSpacer(PlayerFrameTexture, spacer)
			end
		end
		if spacer then
			spacer:SetTexCoord(0, 1, 1, 0)
			spacer:ClearAllPoints()
			spacer:SetSize(128, 16)
			if isClassic then
				spacer:SetPoint("RIGHT", PlayerFrameTexture, "RIGHT", 3, 28 - hpH)
			else
				spacer:SetPoint("RIGHT", PlayerFrameTexture, "RIGHT", 1, 30 - hpH)
			end
			spacer:SetTexture(texture .. "_Spacer")
			if inVehicle or hpH >= 32 then
				spacer:Hide()
			else
				spacer:Show()
			end
		end
		local st = DUnitFrames:GetState(PlayerFrameTexture)
		if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
	end

	DUnitFrames:UpdatePlayerFrameLayout()
	DUnitFrames:UpdateAlternateManaBar()
end

local function ApplyLegacyHealthHeight(sel)
	if InCombatLockdown() then
		DUnitFrames:RunOutOfCombat("playerBars", ApplyLegacyPlayerBarsLayout)
		return
	end
	local inVeh = IsPlayerInVehicle()
	local hpH = DUnitFrames:HPHeight()
	sel:SetHeight(inVeh and 12 or hpH)
	local spacer = PlayerFrameTexture and DUnitFrames:GetBorderSpacer(PlayerFrameTexture)
	if not spacer then return end
	if inVeh or hpH >= 32 then
		spacer:Hide()
	else
		spacer:Show()
	end
end

local function SetupLegacyPlayerHooks()
	if healthBar then
		DUnitFrames:SafeHook(healthBar, "SetHeight", function(sel)
			DUnitFrames:WithLock(sel, "layout", function() ApplyLegacyHealthHeight(sel) end)
		end)
	end
	if manaBar then
		DUnitFrames:SafeHook(manaBar, "SetHeight", function(sel)
			if InCombatLockdown() then
				DUnitFrames:RunOutOfCombat("playerBars", ApplyLegacyPlayerBarsLayout)
				return
			end
			DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(math.max(1, 38 - DUnitFrames:HPHeight())) end)
		end)
		DUnitFrames:SafeHook(manaBar, "SetSize", function(sel)
			if InCombatLockdown() then
				DUnitFrames:RunOutOfCombat("playerBars", ApplyLegacyPlayerBarsLayout)
				return
			end
			DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(math.max(1, 38 - DUnitFrames:HPHeight())) end)
		end)
	end

	local vehicleEvents = CreateFrame("Frame")
	vehicleEvents:RegisterEvent("UNIT_ENTERING_VEHICLE")
	vehicleEvents:RegisterEvent("UNIT_ENTERED_VEHICLE")
	vehicleEvents:RegisterEvent("UNIT_EXITED_VEHICLE")
	vehicleEvents:SetScript("OnEvent", function(_, event, unit)
		if unit and unit ~= "player" then return end
		inVehicleEvent = event == "UNIT_ENTERING_VEHICLE" or event == "UNIT_ENTERED_VEHICLE"
		DUnitFrames:UpdatePlayerFrame()
		C_Timer.After(0.3, function() DUnitFrames:UpdatePlayerFrame() end)
	end)

	if UnitFrameHealthBar_Initialize and healthBar then
		UnitFrameHealthBar_Initialize("player", healthBar, healthTexts.center, true)
	end
	if UnitFrameManaBar_Initialize and manaBar then
		UnitFrameManaBar_Initialize("player", manaBar, manaTexts.center, true)
	end
end

function DUnitFrames:PlayerFrameSetup()
	if not PlayerFrame then return end
	isModern = DUnitFrames:IsModernPlayerFrame()
	borderTextures = {}
	healthTexts = {}
	manaTexts = {}

	if isModern then
		local container = PlayerFrame.PlayerFrameContainer
		local main = PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
		local isForever = DUnitFrames:IsForever()
		healthContainer = main.HealthBarsContainer
		healthBar = healthContainer and healthContainer.HealthBar
		manaBar = main.ManaBarArea and main.ManaBarArea.ManaBar
		portrait = container and container.PlayerPortrait
		if container and container.FrameTexture then
			DUnitFrames:RegisterModernFrameTexture(container.FrameTexture, {
				["file"] = isForever and "UI-Forever-PlayerFrame" or "UI-Retail-PlayerFrame",
				["cropW"] = 396,
				["cropH"] = 142,
				["uiW"] = 198,
				["uiH"] = 71
			})
			tinsert(borderTextures, container.FrameTexture)
		end
		if container and container.AlternatePowerFrameTexture then
			DUnitFrames:RegisterModernFrameTexture(container.AlternatePowerFrameTexture, {
				["file"] = isForever and "UI-Forever-PlayerFrame-ClassResource" or "UI-Retail-PlayerFrame-ClassResource",
				["cropW"] = 396,
				["cropH"] = 148,
				["uiW"] = 198,
				["uiH"] = 74
			})
			tinsert(borderTextures, container.AlternatePowerFrameTexture)
		end
		if container and container.FrameFlash then
			DUnitFrames:RegisterModernFrameTexture(container.FrameFlash, {
				["file"] = isForever and "UI-Forever-PlayerFrame-InCombat" or function()
					if PlayerFrame_GetAlternatePowerBar and PlayerFrame_GetAlternatePowerBar() ~= nil then
						return "UI-Retail-PlayerFrame-ClassResource-InCombat"
					end
					return "UI-Retail-PlayerFrame-InCombat"
				end,
				["cropW"] = isForever and 396 or 384,
				["cropH"] = 142,
				["uiW"] = isForever and 198 or 192,
				["uiH"] = 71,
				["shouldApply"] = function() return not IsPlayerInVehicle() end
			})
		end
		if isForever and main and main.StatusTexture then
			DUnitFrames:RegisterModernFrameTexture(main.StatusTexture, {
				["file"] = "UI-Forever-PlayerFrame-Status",
				["cropW"] = 396,
				["cropH"] = 142,
				["uiW"] = 198,
				["uiH"] = 71,
				["shouldApply"] = function() return not IsPlayerInVehicle() end
			})
		end
		if container and container.VehicleFrameTexture then tinsert(borderTextures, container.VehicleFrameTexture) end
		if main and main.LevelBackgroundCircle then tinsert(borderTextures, main.LevelBackgroundCircle) end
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
		healthBar = PlayerFrameHealthBar
		manaBar = PlayerFrameManaBar
		portrait = PlayerPortrait
		if PlayerFrameTexture then tinsert(borderTextures, PlayerFrameTexture) end
		healthTexts.left = PlayerFrame.HealthBarTextLeft or PlayerFrameHealthBarTextLeft
		healthTexts.right = PlayerFrame.HealthBarTextRight or PlayerFrameHealthBarTextRight
		healthTexts.center = PlayerFrame.HealthBarText or PlayerFrameHealthBarText
		manaTexts.left = PlayerFrame.ManaBarTextLeft or PlayerFrameManaBarTextLeft
		manaTexts.right = PlayerFrame.ManaBarTextRight or PlayerFrameManaBarTextRight
		manaTexts.center = PlayerFrame.ManaBarText or PlayerFrameManaBarText
	end

	local function GetHealthValues()
		local u = GetPlayerUnit()
		return UnitHealth(u), UnitHealthMax(u)
	end

	local function GetPowerValues()
		local u = GetPlayerUnit()
		return UnitPower(u), UnitPowerMax(u)
	end

	local function ShouldUsePlayerForeverBar()
		return DUnitFrames:IsForever() and not IsPlayerInVehicle()
	end

	if healthBar then
		DUnitFrames:RegisterStatusBar(healthBar, {
			["getUnit"] = GetPlayerUnit,
			["isHealth"] = true,
			["isModern"] = isModern,
			["mask"] = healthContainer and healthContainer.HealthBarMask,
			["defaultAtlas"] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health",
			["statusAtlas"] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Status",
			["useForeverBar"] = ShouldUsePlayerForeverBar
		})
	end

	if manaBar then
		DUnitFrames:RegisterStatusBar(manaBar, {
			["getUnit"] = GetPlayerUnit,
			["isHealth"] = false,
			["isModern"] = isModern,
			["mask"] = manaBar.ManaBarMask,
			["defaultAtlas"] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana",
			["useForeverBar"] = ShouldUsePlayerForeverBar
		})
	end

	for i = 1, #borderTextures do
		DUnitFrames:RegisterBorderTexture(borderTextures[i], GetPlayerUnit, isModern)
	end

	if healthTexts.left then DUnitFrames:HookStatusBarText(healthTexts.left, GetHealthValues, healthBar, {["slot"] = "left", ["getUnit"] = GetPlayerUnit, ["isHealth"] = true}) end
	if healthTexts.right then DUnitFrames:HookStatusBarText(healthTexts.right, GetHealthValues, healthBar, {["slot"] = "right", ["getUnit"] = GetPlayerUnit, ["isHealth"] = true}) end
	if healthTexts.center then DUnitFrames:HookStatusBarText(healthTexts.center, GetHealthValues, healthBar, {["slot"] = "center", ["getUnit"] = GetPlayerUnit, ["isHealth"] = true}) end
	if manaTexts.left then
		DUnitFrames:HookStatusBarText(manaTexts.left, GetPowerValues, manaBar, {["slot"] = "left", ["getUnit"] = GetPlayerUnit, ["isHealth"] = false})
		DUnitFrames:HookManaTextVisibility(manaTexts.left)
	end
	if manaTexts.right then
		DUnitFrames:HookStatusBarText(manaTexts.right, GetPowerValues, manaBar, {["slot"] = "right", ["getUnit"] = GetPlayerUnit, ["isHealth"] = false})
		DUnitFrames:HookManaTextVisibility(manaTexts.right)
	end
	if manaTexts.center then
		DUnitFrames:HookStatusBarText(manaTexts.center, GetPowerValues, manaBar, {["slot"] = "center", ["getUnit"] = GetPlayerUnit, ["isHealth"] = false})
		DUnitFrames:HookManaTextVisibility(manaTexts.center)
	end

	if PlayerName then
		DUnitFrames:RegisterNameText(PlayerName, {
			["owner"] = PlayerFrame,
			["portrait"] = portrait,
			["healthBar"] = healthBar,
			["healthAnchor"] = healthContainer or healthBar,
			["manaBar"] = manaBar,
			["overPortraitY"] = 12,
			["overHealthY"] = isModern and 4 or 6
		})
	end

	if isModern then
		if PlayerFrame_UpdateHealthBarVisuals then
			hooksecurefunc("PlayerFrame_UpdateHealthBarVisuals", function()
				ApplyModernPlayerBars()
				if healthBar then
					local st = DUnitFrames:GetState(healthBar)
					if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry) end
				end
				DUnitFrames:UpdatePlayerFrameLayout()
			end)
		end
		if PlayerFrame_UpdateManaBarVisuals then
			hooksecurefunc("PlayerFrame_UpdateManaBarVisuals", function()
				ApplyModernPlayerBars()
				if manaBar then
					local st = DUnitFrames:GetState(manaBar)
					if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry) end
				end
				DUnitFrames:UpdateAlternateManaBar()
			end)
		end
		if PlayerFrame_UpdatePlayerNameTextAnchor then
			hooksecurefunc("PlayerFrame_UpdatePlayerNameTextAnchor", function() DUnitFrames:UpdatePlayerFrameLayout() end)
		end
		if PlayerFrame_UpdateFlashTextureVisuals then
			hooksecurefunc("PlayerFrame_UpdateFlashTextureVisuals", function()
				local container = PlayerFrame and PlayerFrame.PlayerFrameContainer
				if container and container.FrameFlash then DUnitFrames:ApplyModernFrameTexture(container.FrameFlash) end
			end)
		end
		if PlayerFrame_UpdateStatusTextureVisuals then
			hooksecurefunc("PlayerFrame_UpdateStatusTextureVisuals", function()
				local main = PlayerFrame and PlayerFrame.PlayerFrameContent and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
				if main and main.StatusTexture then DUnitFrames:ApplyModernFrameTexture(main.StatusTexture) end
			end)
		end
		if PlayerFrame_ToPlayerArt then
			hooksecurefunc("PlayerFrame_ToPlayerArt", function() DUnitFrames:UpdatePlayerFrame() end)
		end
		if PlayerFrame_ToVehicleArt then
			hooksecurefunc("PlayerFrame_ToVehicleArt", function()
				UpdateModernPlayerSpacer(true)
				if healthBar then
					local st = DUnitFrames:GetState(healthBar)
					if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry, true) end
				end
				if manaBar then
					local st = DUnitFrames:GetState(manaBar)
					if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry, true) end
				end
			end)
		end
	else
		SetupLegacyPlayerHooks()
	end

	SetupAlternateManaBar()

	if ComboPointPlayerFrame and altManaBar then
		DUnitFrames:SafeHook(ComboPointPlayerFrame, "SetPoint", function(sel)
			local _, class = UnitClass("player")
			if class ~= "DRUID" then return end
			DUnitFrames:RunOutOfCombat("comboPointPos", function()
				DUnitFrames:WithLock(sel, "comboPoint", function()
					sel:SetScale(0.82)
					sel:SetPoint("TOP", altManaBar, "BOTTOM", 0, 0)
				end)
			end)
		end)
	end

	DUnitFrames:UpdateComboPointsVisibility()
	SetupHideWhenFull()
	DUnitFrames:UpdatePlayerFrame()
end
