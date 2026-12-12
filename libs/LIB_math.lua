local _, DUnitFrames = ...

local abbrevConfigs = {}
local abbrevBuilt = false

local ABBREV_SPECS = {
	["X Dynamic"] = {
		{["breakpoint"] = 1000000000, ["abbreviation"] = " B", ["significandDivisor"] = 1000000000, ["fractionDivisor"] = 1, ["abbreviationIsGlobal"] = false},
		{["breakpoint"] = 1000000, ["abbreviation"] = " M", ["significandDivisor"] = 1000000, ["fractionDivisor"] = 1, ["abbreviationIsGlobal"] = false},
		{["breakpoint"] = 1000, ["abbreviation"] = " K", ["significandDivisor"] = 1000, ["fractionDivisor"] = 1, ["abbreviationIsGlobal"] = false}
	},
	["X.X Dynamic"] = {
		{["breakpoint"] = 1000000000, ["abbreviation"] = " B", ["significandDivisor"] = 100000000, ["fractionDivisor"] = 10, ["abbreviationIsGlobal"] = false},
		{["breakpoint"] = 1000000, ["abbreviation"] = " M", ["significandDivisor"] = 100000, ["fractionDivisor"] = 10, ["abbreviationIsGlobal"] = false},
		{["breakpoint"] = 1000, ["abbreviation"] = " K", ["significandDivisor"] = 100, ["fractionDivisor"] = 10, ["abbreviationIsGlobal"] = false}
	},
	["X.XX Dynamic"] = {
		{["breakpoint"] = 1000000000, ["abbreviation"] = " B", ["significandDivisor"] = 10000000, ["fractionDivisor"] = 100, ["abbreviationIsGlobal"] = false},
		{["breakpoint"] = 1000000, ["abbreviation"] = " M", ["significandDivisor"] = 10000, ["fractionDivisor"] = 100, ["abbreviationIsGlobal"] = false},
		{["breakpoint"] = 1000, ["abbreviation"] = " K", ["significandDivisor"] = 10, ["fractionDivisor"] = 100, ["abbreviationIsGlobal"] = false}
	},
	["XK"] = {
		{["breakpoint"] = 1000, ["abbreviation"] = " K", ["significandDivisor"] = 1000, ["fractionDivisor"] = 1, ["abbreviationIsGlobal"] = false}
	},
	["X.XK"] = {
		{["breakpoint"] = 1000, ["abbreviation"] = " K", ["significandDivisor"] = 100, ["fractionDivisor"] = 10, ["abbreviationIsGlobal"] = false}
	},
	["X.XXK"] = {
		{["breakpoint"] = 1000, ["abbreviation"] = " K", ["significandDivisor"] = 10, ["fractionDivisor"] = 100, ["abbreviationIsGlobal"] = false}
	}
}

local function GetAbbrevOptions(mode)
	if not abbrevBuilt then
		abbrevBuilt = true
		if CreateAbbreviateConfig then
			for key, spec in pairs(ABBREV_SPECS) do
				local ok, cfg = pcall(CreateAbbreviateConfig, spec)
				if ok and cfg then abbrevConfigs[key] = {["config"] = cfg} end
			end
		end
	end
	if abbrevConfigs[mode] then return abbrevConfigs[mode] end
	if mode == "X.XX Dynamic" and abbrevConfigs["X.X Dynamic"] then return abbrevConfigs["X.X Dynamic"] end
	if mode == "X.XXK" and abbrevConfigs["X.XK"] then return abbrevConfigs["X.XK"] end
	return nil
end

function DUnitFrames:Clamp(val, minVal, maxVal)
	if val < minVal then return minVal end
	if val > maxVal then return maxVal end
	return val
end

function DUnitFrames:DottedNumber(num)
	if not DUnitFrames:CanAccessValue(num) then
		if BreakUpLargeNumbers then return BreakUpLargeNumbers(num) end
		return ""
	end
	local n = tonumber(num)
	if not n then return tostring(num or "") end
	local neg = n < 0
	if neg then n = -n end
	local intPart = tostring(math.floor(n + 0.5))
	local rev = intPart:reverse():gsub("(%d%d%d)", "%1."):gsub("%.$", "")
	local formatted = rev:reverse()
	if neg then return "-" .. formatted end
	return formatted
end

function DUnitFrames:NN(value)
	local mode = DUnitFrames:GetConfig("numbermode", "X.X Dynamic")
	if not DUnitFrames:CanAccessValue(value) then
		if mode == "Default" then
			if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(value) end
			return value
		elseif mode == "X.XXX" then
			if BreakUpLargeNumbers then return BreakUpLargeNumbers(value) end
			return value
		end
		if AbbreviateNumbers then
			local opts = GetAbbrevOptions(mode)
			if opts then return AbbreviateNumbers(value, opts) end
			return AbbreviateNumbers(value)
		end
		if AbbreviateLargeNumbers then return AbbreviateLargeNumbers(value) end
		return value
	end
	local n = tonumber(value)
	if not n then return value end
	if mode == "X Dynamic" then
		if n > 999999999 then
			return format("%.0f B", n / 1000000000)
		elseif n > 999999 then
			return format("%.0f M", n / 1000000)
		elseif n > 999 then
			return format("%.0f K", n / 1000)
		end
		return n
	elseif mode == "X.X Dynamic" then
		if n > 999999999 then
			return format("%.1f B", n / 1000000000)
		elseif n > 999999 then
			return format("%.1f M", n / 1000000)
		elseif n > 999 then
			return format("%.1f K", n / 1000)
		end
		return n
	elseif mode == "X.XX Dynamic" then
		if n > 999999999 then
			return format("%.2f B", n / 1000000000)
		elseif n > 999999 then
			return format("%.2f M", n / 1000000)
		elseif n > 999 then
			return format("%.2f K", n / 1000)
		end
		return n
	elseif mode == "X.XXX" then
		return DUnitFrames:DottedNumber(n)
	elseif mode == "XK" then
		if n > 1000 then return format("%.0f K", n / 1000) end
		return n
	elseif mode == "X.XK" then
		if n > 1000 then return format("%.1f K", n / 1000) end
		return n
	elseif mode == "X.XXK" then
		if n > 1000 then return format("%.2f K", n / 1000) end
		return n
	end
	return n
end

function DUnitFrames:GetPercentFormat()
	local mode = DUnitFrames:GetConfig("percentmode", "X.X%")
	if mode == "X.X%" then
		return "%.1f%%"
	elseif mode == "X.XX%" then
		return "%.2f%%"
	end
	return "%d%%"
end

function DUnitFrames:PN(vcur, vmax)
	if vcur == nil or vmax == nil then return "" end
	if not DUnitFrames:CanAccessValues(vcur, vmax) then return "" end
	local cur = tonumber(vcur)
	local max = tonumber(vmax)
	if not cur or not max or max <= 0 then return "" end
	local pct = cur / max * 100
	return string.format(DUnitFrames:GetPercentFormat(), pct)
end

function DUnitFrames:ApplyFormattedPercent(fontString, unit, isHealth, cur, max)
	if not fontString then return false end
	if DUnitFrames:CanAccessValues(cur, max) then
		local txt = DUnitFrames:PN(cur, max)
		if txt ~= "" then
			fontString:SetText(txt)
			return true
		end
		return false
	end
	if not unit or not UnitExists(unit) or not CurveConstants or not CurveConstants.ScaleTo100 then return false end
	local pct
	if isHealth and UnitHealthPercent then
		pct = UnitHealthPercent(unit, true, CurveConstants.ScaleTo100)
	elseif not isHealth and UnitPowerPercent then
		local powerType = UnitPowerType(unit)
		pct = UnitPowerPercent(unit, powerType, false, CurveConstants.ScaleTo100)
	end
	if pct ~= nil then
		fontString:SetFormattedText(DUnitFrames:GetPercentFormat(), pct)
		return true
	end
	return false
end

local function IsNumericToken(str)
	if type(str) ~= "string" then return false end
	return string.match(str, "^%s*[%d%.,]+%s*[KMBkmb]?%s*$") ~= nil
end

function DUnitFrames:ModifyText(text, cur, max)
	if not DUnitFrames:CanAccessValues(text, cur, max) then return text end
	if type(text) ~= "string" or text == "" then return text end
	if string.find(text, "%", 1, true) then return DUnitFrames:PN(cur, max) end
	local mode = DUnitFrames:GetConfig("numbermode", "X.X Dynamic")
	if string.find(text, "/", 1, true) then
		local left, right = strsplit("/", text)
		if IsNumericToken(left) and IsNumericToken(right) then
			if mode == "Default" then return text end
			local sep = string.find(text, " / ", 1, true) and " / " or "/"
			return tostring(DUnitFrames:NN(cur)) .. sep .. tostring(DUnitFrames:NN(max))
		end
		return text
	end
	if IsNumericToken(text) then
		if mode == "Default" then return text end
		return tostring(DUnitFrames:NN(cur))
	end
	return text
end
