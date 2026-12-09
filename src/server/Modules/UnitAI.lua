-- 간단한 상태 기반 유닛 AI (0.15초 틱)
--  Harvester: 광맥 채굴 → 포지로 귀환 → 샤드 입금
--  Drone    : 명령 지점 이동 / 주인 호버 호위, 사거리 내 적 자동 사격
--  Turret   : 고정, 사거리 내 적 자동 사격
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Teams = game:GetService("Teams")
local Config = require(RS.Shared.Config)
local MapGen = require(script.Parent.MapGen)
local Combat = require(script.Parent.Combat)
local Economy = require(script.Parent.Economy)

local UnitAI = {}
local TICK = 0.15
local lastShot = setmetatable({}, { __mode = "k" })

local function flatDist(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function teamColor(name)
	local t = Teams:FindFirstChild(name)
	return t and t.TeamColor.Color or Color3.new(1, 1, 1)
end

local function nearestEnemy(pos, team, range)
	local best, bestD
	for _, m in ipairs(CS:GetTagged("Damageable")) do
		if m:GetAttribute("Team") ~= team and not m:GetAttribute("Dead") and m.PrimaryPart and m.Parent then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if d <= range and (not bestD or d < bestD) then
				best, bestD = m, d
			end
		end
	end
	return best
end

local function findForge(team)
	for _, f in ipairs(CS:GetTagged("Forge")) do
		if f:GetAttribute("Team") == team and f.PrimaryPart then
			return f
		end
	end
	return nil
end

local function findHoverOf(userId)
	for _, h in ipairs(CS:GetTagged("Hover")) do
		if h:GetAttribute("OwnerUserId") == userId and h.PrimaryPart and not h:GetAttribute("Dead") then
			return h
		end
	end
	return nil
end

-- 목표 지점으로 수평 이동 + 지면 위 부양 유지
local function drive(m, targetPos, speed, facePos)
	local root = m.PrimaryPart
	local lv = root:FindFirstChildOfClass("LinearVelocity")
	local ao = root:FindFirstChildOfClass("AlignOrientation")
	if not (lv and ao) then
		return
	end
	local pos = root.Position
	local hv = Vector3.zero
	if targetPos then
		local flat = Vector3.new(targetPos.X - pos.X, 0, targetPos.Z - pos.Z)
		if flat.Magnitude > 6 then
			hv = flat.Unit * math.min(speed, flat.Magnitude * 2)
		end
	end
	local ground = MapGen.HeightAt(pos.X, pos.Z)
	local vy = math.clamp((ground + (m:GetAttribute("HoverHeight") or 4) - pos.Y) * 4, -40, 40)
	lv.VectorVelocity = Vector3.new(hv.X, vy, hv.Z)

	local look = facePos and (facePos - pos) or hv
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude > 0.1 then
		ao.CFrame = CFrame.lookAt(Vector3.zero, look)
	end
end

local function tryFire(m, target, cfg)
	local now = os.clock()
	if lastShot[m] and now - lastShot[m] < cfg.Cooldown then
		return
	end
	lastShot[m] = now
	local muzzle = m.PrimaryPart:FindFirstChild("Muzzle")
	local from = muzzle and muzzle.WorldPosition or m.PrimaryPart.Position
	local dir = (target.PrimaryPart.Position - from).Unit
	local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 0.04
	local team = m:GetAttribute("Team")
	Combat.Fire(from, dir + spread, cfg.Range * 1.1, cfg.Damage, team, { m }, teamColor(team))
end

local function harvesterTick(m, cfg)
	local team = m:GetAttribute("Team")
	local cargo = m:GetAttribute("Cargo") or 0
	local pos = m.PrimaryPart.Position

	if cargo >= cfg.Cargo then
		local forge = findForge(team)
		if not forge then
			return drive(m, nil, 0)
		end
		local fp = forge.PrimaryPart.Position
		if flatDist(pos, fp) < 32 then
			Economy.Add(team, math.floor(cargo))
			m:SetAttribute("Cargo", 0)
		else
			drive(m, fp, cfg.Speed)
		end
		return
	end

	local node, bestD
	for _, n in ipairs(CS:GetTagged("ShardNode")) do
		if (n:GetAttribute("Amount") or 0) > 0 and n.PrimaryPart then
			local d = flatDist(pos, n.PrimaryPart.Position)
			if not bestD or d < bestD then
				node, bestD = n, d
			end
		end
	end
	if not node then
		return drive(m, nil, 0)
	end

	if bestD < 14 then
		drive(m, nil, 0, node.PrimaryPart.Position)
		local amount = node:GetAttribute("Amount")
		local take = math.min(cfg.MineRate * TICK, amount, cfg.Cargo - cargo)
		node:SetAttribute("Amount", amount - take)
		m:SetAttribute("Cargo", cargo + take)
		MapGen.RefreshNode(node)
	else
		drive(m, node.PrimaryPart.Position, cfg.Speed)
	end
end

local function droneTick(m, cfg)
	local team = m:GetAttribute("Team")
	local pos = m.PrimaryPart.Position
	local enemy = nearestEnemy(pos, team, cfg.Range)
	local facePos = enemy and enemy.PrimaryPart.Position or nil

	local order = m:GetAttribute("OrderPos")
	if order then
		drive(m, order, cfg.Speed, facePos)
	else
		local owner = findHoverOf(m:GetAttribute("OwnerUserId"))
		if owner then
			local slot = m:GetAttribute("Slot") or 0
			local ocf = owner.PrimaryPart.CFrame
			local offset = CFrame.Angles(0, math.pi + (slot - 2) * 0.5, 0).LookVector * (14 + slot * 2)
			drive(m, ocf.Position + ocf:VectorToWorldSpace(offset), cfg.Speed, facePos)
		else
			drive(m, nil, 0, facePos)
		end
	end
	if enemy then
		tryFire(m, enemy, cfg)
	end
end

local function turretTick(m, cfg)
	local enemy = nearestEnemy(m.PrimaryPart.Position, m:GetAttribute("Team"), cfg.Range)
	if enemy then
		tryFire(m, enemy, cfg)
	end
end

local handlers = { Harvester = harvesterTick, Drone = droneTick, Turret = turretTick }

function UnitAI.Start()
	task.spawn(function()
		while true do
			for _, m in ipairs(CS:GetTagged("Unit")) do
				if m.Parent and m.PrimaryPart and not m:GetAttribute("Dead") then
					local kind = m:GetAttribute("Kind")
					local ok, err = pcall(handlers[kind], m, Config.Units[kind])
					if not ok then
						warn("[UnitAI]", kind, err)
					end
				end
			end
			task.wait(TICK)
		end
	end)
end

return UnitAI
