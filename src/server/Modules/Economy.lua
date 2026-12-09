-- 팀 자원(샤드). Team 인스턴스의 Attribute로 저장 → 클라이언트에 자동 복제
local Teams = game:GetService("Teams")

local Economy = {}

function Economy.Get(teamName)
	local t = Teams:FindFirstChild(teamName)
	return t and (t:GetAttribute("Shards") or 0) or 0
end

function Economy.Set(teamName, n)
	local t = Teams:FindFirstChild(teamName)
	if t then
		t:SetAttribute("Shards", math.max(0, math.floor(n)))
	end
end

function Economy.Add(teamName, n)
	Economy.Set(teamName, Economy.Get(teamName) + n)
end

function Economy.TrySpend(teamName, n)
	if Economy.Get(teamName) >= n then
		Economy.Add(teamName, -n)
		return true
	end
	return false
end

return Economy
