local _, DUnitFrames = ...

function DUnitFrames:Clamp(val, minVal, maxVal)
	if val < minVal then return minVal end
	if val > maxVal then return maxVal end
	return val
end

function DUnitFrames:DottedNumber(num)
	if not DUnitFrames:CanAccessValue(num) then return "" end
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
	if not DUnitFrames:CanAccessValue(value) then return "" end
	local n = tonumber(value)
	if not n then return value end
	local mode = DUnitFrames:GetConfig("numbermode", "X.X Dynamic")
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

function DUnitFrames:PN(vcur, vmax)
	if vcur == nil or vmax == nil then return "" end
	if not DUnitFrames:CanAccessValues(vcur, vmax) then return "" end
	local cur = tonumber(vcur)
	local max = tonumber(vmax)
	if not cur or not max or max <= 0 then return "" end
	local pct = cur / max * 100
	local mode = DUnitFrames:GetConfig("percentmode", "X.X%")
	if mode == "X.X%" then
		return string.format("%.1f%%", pct)
	elseif mode == "X.XX%" then
		return string.format("%.2f%%", pct)
	end
	return string.format("%d%%", pct)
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
