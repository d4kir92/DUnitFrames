local _, DUnitFrames = ...

local targetController = nil

function DUnitFrames:TargetFrameSetup()
	if not TargetFrame then return end
	targetController = DUnitFrames:SetupTargetLikeFrame({
		["frame"] = TargetFrame,
		["unit"] = "target",
		["totUnit"] = "targettarget",
		["prefix"] = "TargetFrame",
		["totFrameName"] = "TargetFrameToT",
		["changeEvent"] = "PLAYER_TARGET_CHANGED",
		["hideBackground"] = true,
		["customThreat"] = true,
		["rightInset"] = -3,
		["classicSpacerY"] = 22,
		["retailSpacerX"] = 4
	})
end

function DUnitFrames:UpdateTargetFrame()
	if targetController then targetController:UpdateBars() end
end

function DUnitFrames:UpdateTargetTexture()
	if targetController then targetController:UpdateTexture() end
end
