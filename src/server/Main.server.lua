-- Shardfall: Hover Front — 서버 진입점
-- 맵 생성 → 팀/기지 → 플레이어 호버 스폰 → 원격 이벤트(사격/생산/명령) → 승패
local Players = game:GetService("Players")
local Teams = game:GetService("Teams")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local CS = game:GetService("CollectionService")
local Debris = game:GetService("Debris")

local Config = require(RS.Shared.Config)
local Modules = SSS:WaitForChild("Modules")
local MapGen = require(Modules.MapGen)
local Builders = require(Modules.Builders)
local Combat = require(Modules.Combat)
local Economy = require(Modules.Economy)
local UnitAI = require(Modules.UnitAI)

Players.RespawnTime = Config.RespawnDelay
local rng = Random.new()

local function folder(name)
	local f = workspace:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = workspace
	return f
end
local F = {
	Map = folder("Map"),
	Bases = folder("Bases"),
	Vehicles = folder("Vehicles"),
	Units = folder("Units"),
	Pickups = folder("Pickups"),
	Effects = folder("Effects"),
}

-- 원격 이벤트 ----------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = RS
local function remote(name)
	local r = Instance.new("RemoteEvent")
	r.Name = name
	r.Parent = remotes
	return r
end
local FireRE, BuildRE, OrderRE, NotifyRE = remote("Fire"), remote("Build"), remote("Order"), remote("Notify")

-- 맵 ------------------------------------------------------------------
MapGen.SetupLighting()
MapGen.Generate(F.Map)

-- 팀 & 기지 -----------------------------------------------------------
local teamInfo = {}
local bases = MapGen.BasePositions()
for i, def in ipairs(Config.Teams) do
	local team = Instance.new("Team")
	team.Name = def.Name
	team.TeamColor = def.Color
	team.AutoAssignable = false
	team:SetAttribute("Shards", Config.StartShards)
	team.Parent = Teams

	local base = bases[i]
	local toCenter = Vector3.new(-base.X, 0, -base.Z).Unit
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = base + toCenter * 60 + Vector3.new(0, 0.5, 0)
	spawn.Neutral = false
	spawn.TeamColor = def.Color
	spawn.AllowTeamChangeOnTouch = false
	spawn.Duration = 0
	spawn.Parent = F.Map

	teamInfo[def.Name] = { Def = def, Team = team, Base = base, ToCenter = toCenter }
end

local function otherTeam(name)
	for n in pairs(teamInfo) do
		if n ~= name then
			return n
		end
	end
	return nil
end

local function buildForges()
	for _, info in pairs(teamInfo) do
		local f = Builders.Forge(info.Def, info.Base)
		f.Parent = F.Bases
		info.Forge = f
	end
end
buildForges()

local function groundPos(p, lift)
	return Vector3.new(p.X, MapGen.HeightAt(p.X, p.Z) + (lift or 0), p.Z)
end

-- 플레이어 호버 ---------------------------------------------------------
local hovers = {} -- [player] = model

local function spawnHover(player, character)
	local info = player.Team and teamInfo[player.Team.Name]
	if not info then
		return
	end
	local hum = character:WaitForChild("Humanoid")
	local hrp = character:WaitForChild("HumanoidRootPart")
	task.wait(0.3)
	if not character.Parent then
		return
	end

	local side = Vector3.new(-info.ToCenter.Z, 0, info.ToCenter.X)
	local p = groundPos(info.Base + info.ToCenter * 85 + side * rng:NextNumber(-25, 25), 5)
	local cf = CFrame.lookAt(p, p + info.ToCenter)
	local hover = Builders.Hover(info.Def, cf)
	hover:SetAttribute("OwnerUserId", player.UserId)
	hover.Parent = F.Vehicles
	hover.PrimaryPart:SetNetworkOwner(player) -- 조종감: 클라이언트가 물리 소유

	hrp.CFrame = hover.PilotSeat.CFrame + Vector3.new(0, 3, 0)
	hover.PilotSeat:Sit(hum)

	local old = hovers[player]
	if old and old.Parent then
		old:Destroy()
	end
	hovers[player] = hover

	hum.Died:Connect(function()
		task.delay(1, function()
			if hover.Parent then
				hover:Destroy()
			end
		end)
	end)
end

local function assignTeam(player)
	local best, bestN
	for _, info in pairs(teamInfo) do
		local n = #info.Team:GetPlayers()
		if not bestN or n < bestN then
			best, bestN = info.Team, n
		end
	end
	player.Team = best
end

local function onPlayer(player)
	assignTeam(player)
	player.CharacterAdded:Connect(function(c)
		spawnHover(player, c)
	end)
	if player.Character then
		task.spawn(spawnHover, player, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	onPlayer(p)
end
Players.PlayerRemoving:Connect(function(p)
	if hovers[p] then
		hovers[p]:Destroy()
		hovers[p] = nil
	end
end)

-- 샤드 조각 드롭 & 획득 ---------------------------------------------------
local function dropChunk(pos, value)
	if not value or value <= 0 then
		return
	end
	local p = Builders.newPart(F.Pickups, {
		Name = "ShardChunk",
		Size = Vector3.new(2.5, 2.5, 2.5),
		CFrame = CFrame.new(groundPos(pos, 2.5)) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
		Material = Enum.Material.Neon,
		Color = Config.ShardColor,
		CanCollide = false,
	})
	p:SetAttribute("Value", value)
	Debris:AddItem(p, 90)
end

task.spawn(function()
	while true do
		task.wait(0.2)
		for player, hover in pairs(hovers) do
			local root = hover.Parent and hover.PrimaryPart
			if root and not hover:GetAttribute("Dead") then
				for _, chunk in ipairs(F.Pickups:GetChildren()) do
					if (chunk.Position - root.Position).Magnitude < 9 then
						local v = chunk:GetAttribute("Value") or 1
						Economy.Add(hover:GetAttribute("Team"), v)
						NotifyRE:FireClient(player, "+" .. v .. " 샤드 회수")
						chunk:Destroy()
					end
				end
			end
		end
	end
end)

-- 광맥 재생
task.spawn(function()
	while true do
		task.wait(20)
		for _, node in ipairs(CS:GetTagged("ShardNode")) do
			local max = node:GetAttribute("MaxAmount")
			node:SetAttribute("Amount", math.min(max, node:GetAttribute("Amount") + Config.ShardRegenPerTick))
			MapGen.RefreshNode(node)
		end
	end
end)

-- 승패 ----------------------------------------------------------------
local roundOver = false

local function resetRound()
	for _, f in ipairs({ F.Units, F.Bases, F.Vehicles, F.Pickups }) do
		f:ClearAllChildren()
	end
	table.clear(hovers)
	for name in pairs(teamInfo) do
		Economy.Set(name, Config.StartShards)
	end
	buildForges()
	RS:SetAttribute("Winner", nil)
	roundOver = false
	for _, p in ipairs(Players:GetPlayers()) do
		p:LoadCharacter()
	end
end

local function endRound(loserTeam)
	if roundOver then
		return
	end
	roundOver = true
	RS:SetAttribute("Winner", otherTeam(loserTeam))
	task.delay(15, resetRound)
end

Combat.Killed.Event:Connect(function(model)
	local kind = model:GetAttribute("Kind")
	local root = model.PrimaryPart
	if root then
		local ex = Instance.new("Explosion")
		ex.Position = root.Position
		ex.BlastPressure = 0
		ex.DestroyJointRadiusPercent = 0
		ex.BlastRadius = kind == "Forge" and 30 or 8
		ex.Parent = F.Effects
		dropChunk(root.Position, Config.ChunkValue[kind])
	end

	if kind == "Forge" then
		endRound(model:GetAttribute("Team"))
	elseif kind == "Hover" then
		local plr = Players:GetPlayerByUserId(model:GetAttribute("OwnerUserId") or 0)
		local hum = plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.SeatPart and hum.SeatPart:IsDescendantOf(model) then
			hum.Health = 0 -- 탑승 중 격파 = 파일럿 사망 (초벌 규칙)
		end
	end
	model:Destroy()
end)

-- 사격 ----------------------------------------------------------------
local lastFire = {}
FireRE.OnServerEvent:Connect(function(player, aimDir)
	if typeof(aimDir) ~= "Vector3" or aimDir.Magnitude < 0.5 or roundOver then
		return
	end
	local hover = hovers[player]
	if not hover or not hover.Parent or hover:GetAttribute("Dead") then
		return
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.SeatPart ~= hover:FindFirstChild("PilotSeat") then
		return
	end
	local now = os.clock()
	if lastFire[player] and now - lastFire[player] < Config.Weapon.Cooldown * 0.9 then
		return
	end
	lastFire[player] = now

	local body = hover.PrimaryPart
	-- 차체 전방 기준 약 75도 콘 밖 사격은 무시 (치트 방지)
	if body.CFrame.LookVector:Dot(aimDir.Unit) < 0.25 then
		return
	end
	Combat.Fire(
		body.Muzzle.WorldPosition,
		aimDir,
		Config.Weapon.Range,
		Config.Weapon.Damage,
		player.Team.Name,
		{ hover, player.Character },
		player.Team.TeamColor.Color,
		player
	)
end)

-- 생산 ----------------------------------------------------------------
BuildRE.OnServerEvent:Connect(function(player, kind)
	local cfg = Config.Units[kind]
	local info = player.Team and teamInfo[player.Team.Name]
	if not cfg or not info or roundOver then
		return
	end
	local teamName = info.Def.Name

	local count, mine = 0, 0
	for _, u in ipairs(CS:GetTagged("Unit")) do
		if u:GetAttribute("Team") == teamName and u:GetAttribute("Kind") == kind and not u:GetAttribute("Dead") then
			count += 1
			if u:GetAttribute("OwnerUserId") == player.UserId then
				mine += 1
			end
		end
	end
	if count >= cfg.Limit then
		NotifyRE:FireClient(player, kind .. " 팀 한도(" .. cfg.Limit .. ") 초과")
		return
	end
	if not Economy.TrySpend(teamName, cfg.Cost) then
		NotifyRE:FireClient(player, "샤드 부족 (필요 " .. cfg.Cost .. ")")
		return
	end

	local pos
	local hover = hovers[player]
	if kind == "Turret" and hover and hover.PrimaryPart then
		-- 포탑은 내 호버 앞에 즉시 전개
		local b = hover.PrimaryPart.CFrame
		pos = groundPos(b.Position + b.LookVector * 15, 0)
	else
		local side = Vector3.new(-info.ToCenter.Z, 0, info.ToCenter.X)
		pos = groundPos(info.Base + info.ToCenter * 35 + side * rng:NextNumber(-20, 20), 5)
	end

	local unit = Builders.Unit(kind, info.Def, pos)
	unit:SetAttribute("OwnerUserId", player.UserId)
	unit:SetAttribute("Slot", mine)
	unit.Parent = F.Units
	if kind ~= "Turret" then
		unit.PrimaryPart:SetNetworkOwner(nil)
	end
	NotifyRE:FireClient(player, kind .. " 생산 완료")
end)

-- 드론 명령 -------------------------------------------------------------
OrderRE.OnServerEvent:Connect(function(player, mode, pos)
	local n = 0
	for _, u in ipairs(CS:GetTagged("Unit")) do
		if u:GetAttribute("Kind") == "Drone" and u:GetAttribute("OwnerUserId") == player.UserId then
			if mode == "Move" and typeof(pos) == "Vector3" then
				local slot = u:GetAttribute("Slot") or 0
				u:SetAttribute("OrderPos", pos + Vector3.new((slot % 3 - 1) * 10, 0, math.floor(slot / 3) * 10))
			elseif mode == "Follow" then
				u:SetAttribute("OrderPos", nil)
			end
			n += 1
		end
	end
	NotifyRE:FireClient(
		player,
		n == 0 and "지휘할 드론 없음" or (mode == "Move" and "드론 이동" or "드론 집결") .. " x" .. n
	)
end)

UnitAI.Start()
print("[Shardfall] server ready")
