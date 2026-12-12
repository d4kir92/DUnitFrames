local _, DUnitFrames = ...

local isModern = false
local legacyOverlays = {}
local legacyFrames = {}

local function GetMemberUnit(memberFrame)
	if memberFrame.GetUnit then return memberFrame:GetUnit() end
	return memberFrame.unit or (memberFrame.layoutIndex and ("party" .. memberFrame.layoutIndex)) or "party1"
end

local function GetMemberPetUnit(memberFrame)
	if memberFrame.PetFrame and memberFrame.PetFrame.unit then return memberFrame.PetFrame.unit end
	if memberFrame.layoutIndex then return "partypet" .. memberFrame.layoutIndex end
	return "partypet1"
end

local function RefreshModernMemberFrame(memberFrame)
	if not memberFrame then return end
	if memberFrame.Texture then
		local st = DUnitFrames:GetState(memberFrame.Texture)
		if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
	end
	if memberFrame.VehicleTexture then
		local st = DUnitFrames:GetState(memberFrame.VehicleTexture)
		if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
	end
	if memberFrame.PetFrame and memberFrame.PetFrame.Texture then
		local st = DUnitFrames:GetState(memberFrame.PetFrame.Texture)
		if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
	end
	local healthBar = memberFrame.HealthBarContainer and memberFrame.HealthBarContainer.HealthBar
	if healthBar then
		local st = DUnitFrames:GetState(healthBar)
		if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry) end
	end
	if memberFrame.ManaBar then
		local st = DUnitFrames:GetState(memberFrame.ManaBar)
		if st.barEntry then DUnitFrames:ApplyStatusBarEntry(st.barEntry) end
	end
	if memberFrame.Name then
		local st = DUnitFrames:GetState(memberFrame.Name)
		if st.nameEntry then DUnitFrames:PositionNameEntry(st.nameEntry) end
	end
end

local function SetupModernMemberFrame(memberFrame)
	if not memberFrame then return end
	local st = DUnitFrames:GetState(memberFrame)
	if st.dufPartySetup then
		RefreshModernMemberFrame(memberFrame)
		return
	end
	st.dufPartySetup = true

	local healthContainer = memberFrame.HealthBarContainer
	local healthBar = healthContainer and healthContainer.HealthBar
	local manaBar = memberFrame.ManaBar
	local portrait = memberFrame.Portrait
	local nameFS = memberFrame.Name

	local function GetUnit()
		return GetMemberUnit(memberFrame)
	end

	local function GetPetUnit()
		return GetMemberPetUnit(memberFrame)
	end

	local function GetHealthValues()
		local u = GetUnit()
		return UnitHealth(u), UnitHealthMax(u)
	end

	local function GetPowerValues()
		local u = GetUnit()
		return UnitPower(u), UnitPowerMax(u)
	end

	if healthBar then
		DUnitFrames:RegisterStatusBar(healthBar, {
			["getUnit"] = GetUnit,
			["isHealth"] = true,
			["isModern"] = true,
			["mask"] = healthContainer and healthContainer.HealthBarMask,
			["defaultAtlas"] = "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health",
			["statusAtlas"] = "UI-HUD-UnitFrame-Party-PortraitOn-Bar-Health-Status"
		})
	end

	if manaBar then
		DUnitFrames:RegisterStatusBar(manaBar, {
			["getUnit"] = GetUnit,
			["isHealth"] = false,
			["isModern"] = true,
			["mask"] = manaBar.ManaBarMask,
			["defaultAtlas"] = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana"
		})
	end

	if memberFrame.Texture then DUnitFrames:RegisterBorderTexture(memberFrame.Texture, GetUnit, true) end
	if memberFrame.VehicleTexture then DUnitFrames:RegisterBorderTexture(memberFrame.VehicleTexture, GetUnit, true) end
	if memberFrame.PetFrame and memberFrame.PetFrame.Texture then DUnitFrames:RegisterBorderTexture(memberFrame.PetFrame.Texture, GetPetUnit, true) end

	if healthContainer then
		if healthContainer.LeftText then DUnitFrames:HookStatusBarText(healthContainer.LeftText, GetHealthValues, healthBar, {["slot"] = "left", ["getUnit"] = GetUnit, ["isHealth"] = true}) end
		if healthContainer.RightText then DUnitFrames:HookStatusBarText(healthContainer.RightText, GetHealthValues, healthBar, {["slot"] = "right", ["getUnit"] = GetUnit, ["isHealth"] = true}) end
		if healthContainer.CenterText then DUnitFrames:HookStatusBarText(healthContainer.CenterText, GetHealthValues, healthBar, {["slot"] = "center", ["getUnit"] = GetUnit, ["isHealth"] = true}) end
	end

	if manaBar then
		if manaBar.LeftText then DUnitFrames:HookStatusBarText(manaBar.LeftText, GetPowerValues, manaBar, {["slot"] = "left", ["getUnit"] = GetUnit, ["isHealth"] = false}) end
		if manaBar.RightText then DUnitFrames:HookStatusBarText(manaBar.RightText, GetPowerValues, manaBar, {["slot"] = "right", ["getUnit"] = GetUnit, ["isHealth"] = false}) end
		if manaBar.CenterText then DUnitFrames:HookStatusBarText(manaBar.CenterText, GetPowerValues, manaBar, {["slot"] = "center", ["getUnit"] = GetUnit, ["isHealth"] = false}) end
	end

	if nameFS then
		DUnitFrames:RegisterNameText(nameFS, {
			["owner"] = memberFrame,
			["portrait"] = portrait,
			["healthBar"] = healthBar,
			["healthAnchor"] = healthContainer or healthBar,
			["manaBar"] = manaBar,
			["overPortraitY"] = 3,
			["overHealthY"] = 3
		})
	end

	DUnitFrames:SafeHook(memberFrame, "ToPlayerArt", function(sel) RefreshModernMemberFrame(sel) end)
	DUnitFrames:SafeHook(memberFrame, "ToCharacterStyleArt", function(sel) RefreshModernMemberFrame(sel) end)
	DUnitFrames:SafeHook(memberFrame, "ToVehicleArt", function(sel) RefreshModernMemberFrame(sel) end)
	DUnitFrames:SafeHook(memberFrame, "UpdateMember", function(sel) RefreshModernMemberFrame(sel) end)
	DUnitFrames:SafeHook(memberFrame, "UpdateNameTextAnchors", function(sel)
		if sel.Name then
			local nst = DUnitFrames:GetState(sel.Name)
			if nst.nameEntry then DUnitFrames:PositionNameEntry(nst.nameEntry) end
		end
	end)

	RefreshModernMemberFrame(memberFrame)
end

local function SyncModernPartyFrames()
	if not PartyFrame or not PartyFrame.PartyMemberFramePool then return end
	for memberFrame in PartyFrame.PartyMemberFramePool:EnumerateActive() do
		SetupModernMemberFrame(memberFrame)
	end
end

local function ApplyLegacyBarText(overlay, cur, max)
	if not DUnitFrames:CanAccessValues(cur, max) or max <= 0 then
		overlay.center:SetText("")
		overlay.left:SetText("")
		overlay.right:SetText("")
		return
	end
	local mode = GetCVar("statusTextDisplay")
	if mode == "PERCENT" then
		overlay.center:SetText(DUnitFrames:PN(cur, max))
		overlay.left:SetText("")
		overlay.right:SetText("")
	elseif mode == "NUMERIC" then
		overlay.center:SetText(string.format("%s/%s", tostring(DUnitFrames:NN(cur)), tostring(DUnitFrames:NN(max))))
		overlay.left:SetText("")
		overlay.right:SetText("")
	elseif mode == "BOTH" then
		overlay.center:SetText("")
		overlay.left:SetText(DUnitFrames:PN(cur, max))
		overlay.right:SetText(tostring(DUnitFrames:NN(cur)))
	else
		overlay.center:SetText("")
		overlay.left:SetText("")
		overlay.right:SetText("")
	end
end

local function UpdateLegacyPartyUnit(id)
	local ov = legacyOverlays[id]
	if not ov then return end
	local unit = "party" .. id
	if not UnitExists(unit) then
		ov.hp.center:SetText("")
		ov.hp.left:SetText("")
		ov.hp.right:SetText("")
		ov.power.center:SetText("")
		ov.power.left:SetText("")
		ov.power.right:SetText("")
		return
	end
	ApplyLegacyBarText(ov.hp, UnitHealth(unit), UnitHealthMax(unit))
	ApplyLegacyBarText(ov.power, UnitPower(unit), UnitPowerMax(unit))
end

function DUnitFrames:UpdateLegacyPartyTexts()
	if isModern then return end
	for id = 1, 4 do
		UpdateLegacyPartyUnit(id)
	end
end

function DUnitFrames:UpdatePartyTextures()
	if isModern then
		SyncModernPartyFrames()
		return
	end
	local texPath = DUnitFrames:GetMediaPath() .. "UI-PartyFrame"
	for id = 1, 4 do
		local tex = _G["PartyMemberFrame" .. id .. "Texture"]
		if tex then
			tex:SetTexture(texPath)
			local st = DUnitFrames:GetState(tex)
			if st.borderEntry then DUnitFrames:ApplyBorderEntry(st.borderEntry) end
		end
	end
end

local function ApplyLegacyPartyBarsLayout()
	for id = 1, 4 do
		local entry = legacyFrames[id]
		if entry then
			if entry.healthBar then
				DUnitFrames:WithLock(entry.healthBar, "layout", function()
					entry.healthBar:SetHeight(13)
					entry.healthBar:ClearAllPoints()
					entry.healthBar:SetPoint("TOPLEFT", 45, -16)
				end)
			end
			if entry.manaBar and entry.healthBar then
				DUnitFrames:WithLock(entry.manaBar, "layout", function()
					entry.manaBar:ClearAllPoints()
					entry.manaBar:SetPoint("TOP", entry.healthBar, "BOTTOM", 0, -1)
				end)
			end
		end
	end
end

function DUnitFrames:UpdatePartyMemberFrames()
	if isModern then
		SyncModernPartyFrames()
		return
	end
	DUnitFrames:RunOutOfCombat("partyBars", ApplyLegacyPartyBarsLayout)
end

local function CreateBarOverlay(bar, fontSize)
	local center = bar:CreateFontString(nil, "OVERLAY")
	center:SetPoint("CENTER", bar, "CENTER", 0, 0)
	DUnitFrames:SetFont(center, fontSize)

	local left = bar:CreateFontString(nil, "OVERLAY")
	left:SetPoint("LEFT", bar, "LEFT", 0, 0)
	DUnitFrames:SetFont(left, fontSize)

	local right = bar:CreateFontString(nil, "OVERLAY")
	right:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
	DUnitFrames:SetFont(right, fontSize)

	return {
		["center"] = center,
		["left"] = left,
		["right"] = right
	}
end

local function ApplyLegacyDebuffAnchor(debuff, prev, pf)
	DUnitFrames:RunOutOfCombat(debuff, function()
		DUnitFrames:WithLock(debuff, "debuffPoint", function()
			debuff:ClearAllPoints()
			if prev == pf then
				debuff:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", -80, -6)
			else
				debuff:SetPoint("LEFT", prev, "RIGHT", 4, 0)
			end
		end)
	end)
end

local function HookLegacyPartyDebuffs(pf, id)
	for d = 1, 4 do
		local debuff = _G["PartyMemberFrame" .. id .. "Debuff" .. d]
		local prev = d == 1 and pf or _G["PartyMemberFrame" .. id .. "Debuff" .. (d - 1)]
		if debuff and prev then
			DUnitFrames:SafeHook(debuff, "SetPoint", function(sel) ApplyLegacyDebuffAnchor(sel, prev, pf) end)
			ApplyLegacyDebuffAnchor(debuff, prev, pf)
		end
	end
end

local function SetupLegacyPartyFrames()
	local texPath = DUnitFrames:GetMediaPath() .. "UI-PartyFrame"
	for id = 1, 4 do
		local pf = _G["PartyMemberFrame" .. id]
		if pf then
			local unit = "party" .. id
			local healthBar = _G["PartyMemberFrame" .. id .. "HealthBar"]
			local manaBar = _G["PartyMemberFrame" .. id .. "ManaBar"]
			local borderTex = _G["PartyMemberFrame" .. id .. "Texture"]
			local bg = _G["PartyMemberFrame" .. id .. "Background"]
			local nameFS = _G["PartyMemberFrame" .. id .. "Name"]
			local portrait = _G["PartyMemberFrame" .. id .. "Portrait"]

			legacyFrames[id] = {
				["frame"] = pf,
				["healthBar"] = healthBar,
				["manaBar"] = manaBar,
				["borderTex"] = borderTex
			}

			if borderTex then
				borderTex:SetTexture(texPath)
				DUnitFrames:RegisterBorderTexture(borderTex, unit, false)
			end

			if healthBar then
				DUnitFrames:RegisterStatusBar(healthBar, {
					["unit"] = unit,
					["isHealth"] = true,
					["isModern"] = false
				})
				DUnitFrames:SafeHook(healthBar, "SetHeight", function(sel)
					if InCombatLockdown() then
						DUnitFrames:UpdatePartyMemberFrames()
						return
					end
					DUnitFrames:WithLock(sel, "layout", function() sel:SetHeight(13) end)
				end)
				DUnitFrames:SafeHook(healthBar, "SetPoint", function(sel)
					if InCombatLockdown() then
						DUnitFrames:UpdatePartyMemberFrames()
						return
					end
					DUnitFrames:WithLock(sel, "layout", function() sel:SetPoint("TOPLEFT", 45, -16) end)
				end)
			end

			if manaBar and healthBar then
				DUnitFrames:RegisterStatusBar(manaBar, {
					["unit"] = unit,
					["isHealth"] = false,
					["isModern"] = false
				})
				DUnitFrames:SafeHook(manaBar, "SetPoint", function(sel)
					if InCombatLockdown() then
						DUnitFrames:UpdatePartyMemberFrames()
						return
					end
					DUnitFrames:WithLock(sel, "layout", function()
						sel:ClearAllPoints()
						sel:SetPoint("TOP", healthBar, "BOTTOM", 0, -1)
					end)
				end)
			end

			if bg then DUnitFrames:SetFrameHidden(bg, true) end

			if nameFS then
				DUnitFrames:RegisterNameText(nameFS, {
					["owner"] = pf,
					["portrait"] = portrait,
					["healthBar"] = healthBar,
					["manaBar"] = manaBar,
					["overPortraitY"] = 3,
					["overHealthY"] = 3
				})
			end

			if healthBar and manaBar then
				legacyOverlays[id] = {
					["hp"] = CreateBarOverlay(healthBar, 10),
					["power"] = CreateBarOverlay(manaBar, 9)
				}
			end

			HookLegacyPartyDebuffs(pf, id)

			C_Timer.After(2, function()
				local xpBar = _G["PartyFrameXPBar" .. id]
				if xpBar and xpBar.textureLvlBg then DUnitFrames:RegisterBorderTexture(xpBar.textureLvlBg, unit, false) end
			end)
		end
	end

	local ev = CreateFrame("Frame")
	ev:RegisterEvent("UNIT_HEALTH")
	ev:RegisterEvent("UNIT_MAXHEALTH")
	ev:RegisterEvent("UNIT_POWER_UPDATE")
	ev:RegisterEvent("UNIT_MAXPOWER")
	ev:RegisterEvent("UNIT_DISPLAYPOWER")
	ev:RegisterEvent("GROUP_ROSTER_UPDATE")
	ev:RegisterEvent("CVAR_UPDATE")
	ev:RegisterEvent("PLAYER_ENTERING_WORLD")
	ev:SetScript("OnEvent", function(_, event, unit)
		if event == "GROUP_ROSTER_UPDATE" or event == "CVAR_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
			DUnitFrames:UpdateLegacyPartyTexts()
			DUnitFrames:UpdateBorderColors()
			DUnitFrames:UpdateBarColors()
		elseif type(unit) == "string" then
			local id = tonumber(string.match(unit, "^party(%d)$"))
			if id then UpdateLegacyPartyUnit(id) end
		end
	end)

	DUnitFrames:UpdatePartyMemberFrames()
	DUnitFrames:UpdateLegacyPartyTexts()
end

function DUnitFrames:PartyMemberFramesSetup()
	isModern = DUnitFrames:IsModernPartyFrame()
	if isModern then
		DUnitFrames:SafeHook(PartyFrame, "InitializePartyMemberFrames", SyncModernPartyFrames)
		DUnitFrames:SafeHook(PartyFrame, "UpdateMemberFrames", SyncModernPartyFrames)
		DUnitFrames:SafeHook(PartyFrame, "UpdatePartyFrames", SyncModernPartyFrames)

		local ev = CreateFrame("Frame")
		ev:RegisterEvent("GROUP_ROSTER_UPDATE")
		ev:RegisterEvent("UNIT_FACTION")
		ev:RegisterEvent("UNIT_CONNECTION")
		ev:SetScript("OnEvent", function(_, event, unit)
			if event == "GROUP_ROSTER_UPDATE" or (type(unit) == "string" and string.match(unit, "^party%d$")) then SyncModernPartyFrames() end
		end)

		SyncModernPartyFrames()
		return
	end

	SetupLegacyPartyFrames()
end
