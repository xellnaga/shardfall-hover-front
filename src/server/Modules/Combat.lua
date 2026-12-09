-- 히트스캔 사격 + 데미지 처리 (서버 권한)
local CS = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")

local Combat = {}
Combat.Killed = Instance.new("BindableEvent") -- (model, attackerPlayer?)

function Combat.GetDamageable(inst)
	while inst and inst ~= workspace do
		if inst:IsA("Model") and CS:HasTag(inst, "Damageable") then
			return inst
		end
		inst = inst.Parent
	end
	return nil
end

function Combat.ApplyDamage(model, amount, attackerTeam, attacker)
	if model:GetAttribute("Dead") then
		return
	end
	if model:GetAttribute("Team") == attackerTeam then
		return -- 아군 사격 없음
	end
	local hp = (model:GetAttribute("Health") or 0) - amount
	model:SetAttribute("Health", hp)
	if hp <= 0 then
		model:SetAttribute("Dead", true)
		Combat.Killed:Fire(model, attacker)
	end
end

local function tracer(from, to, color)
	local dist = (to - from).Magnitude
	if dist < 0.1 then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color or Color3.new(1, 1, 1)
	p.Size = Vector3.new(0.25, 0.25, dist)
	p.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -dist / 2)
	p.Parent = workspace:FindFirstChild("Effects") or workspace
	Debris:AddItem(p, 0.06)
end

function Combat.Fire(origin, dir, range, damage, teamName, ignore, color, attacker)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore or {}
	local unit = dir.Unit
	local result = workspace:Raycast(origin, unit * range, params)
	local hitPos = result and result.Position or origin + unit * range
	tracer(origin, hitPos, color)

	if result then
		local target = Combat.GetDamageable(result.Instance)
		if target then
			Combat.ApplyDamage(target, damage, teamName, attacker)
		else
			-- 하차한(또는 콕핏에 노출된) 파일럿 저격
			local char = result.Instance:FindFirstAncestorOfClass("Model")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local plr = char and Players:GetPlayerFromCharacter(char)
			if hum and plr and plr.Team and plr.Team.Name ~= teamName then
				hum:TakeDamage(damage)
			end
		end
	end
	return result
end

return Combat
