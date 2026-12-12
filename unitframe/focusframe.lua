local _, DUnitFrames = ...

local focusController = nil

function DUnitFrames:FocusFrameSetup()
	if not FocusFrame then return end
	focusController = DUnitFrames:SetupTargetLikeFrame({
		["frame"] = FocusFrame,
		["unit"] = "focus",
		["totUnit"] = "focustarget",
		["prefix"] = "FocusFrame",
		["totFrameName"] = "FocusFrameToT",
		["changeEvent"] = "PLAYER_FOCUS_CHANGED",
		["hideBackground"] = false,
		["customThreat"] = false,
		["rightInset"] = -2,
		["classicSpacerY"] = 21,
		["retailSpacerX"] = 5
	})
end

function DUnitFrames:UpdateFocusFrame()
	if focusController then focusController:UpdateBars() end
end

function DUnitFrames:UpdateFocusTexture()
	if focusController then focusController:UpdateTexture() end
end
