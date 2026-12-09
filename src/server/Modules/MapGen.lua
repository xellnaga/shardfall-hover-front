-- 절차적 맵 생성: "부서진 얼음 위성" 테마
-- 좌우(원점 대칭) 대칭 맵, 대각선 양 끝에 기지 2개
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Builders = require(script.Parent.Builders)

local MapGen = {}

local M = Config.Map
local HALF = M.Size / 2
local SEED = M.Seed
local VOX = M.VoxelRes

-- 원점 대칭 블렌딩: f(p)와 f(-p)를 대각선 기준으로 섞어 양 팀 지형을 동일하게 만든다
local function symmetric(fn, x, z)
	local w = math.clamp(0.5 + (x + z) / 300, 0, 1)
	w = w * w * (3 - 2 * w)
	return fn(x, z) * w + fn(-x, -z) * (1 - w)
end

local function rawFbm(x, z)
	local total, amp, freq = 0, 1, 1 / 220
	for i = 1, 4 do
		total += math.noise(x * freq, z * freq, SEED + i * 17.3) * amp
		amp *= 0.5
		freq *= 2
	end
	return total
end

local function rawRidge(x, z)
	return 1 - math.abs(math.noise(x / 300, z / 300, SEED + 99))
end

local function rawDetail(x, z)
	return math.noise(x / 90, z / 90, SEED + 5)
end

local function fbm(x, z)
	return symmetric(rawFbm, x, z)
end

function MapGen.BasePositions()
	local d = HALF - M.BaseInset
	return { Vector3.new(-d, M.BaseHeight, -d), Vector3.new(d, M.BaseHeight, d) }
end

-- 결정적 높이 함수 (AI 호버 높이 계산에도 재사용)
function MapGen.HeightAt(x, z)
	local h = M.BaseHeight + fbm(x, z) * M.HeightScale
	local ridge = symmetric(rawRidge, x, z)
	h += ridge ^ 3 * M.RidgeHeight

	for _, bp in ipairs(MapGen.BasePositions()) do
		local dist = Vector2.new(x - bp.X, z - bp.Z).Magnitude
		local t = math.clamp((dist - M.BaseRadius) / 60, 0, 1)
		h = M.BaseHeight * (1 - t) + h * t
	end

	-- 맵 가장자리 절벽
	local edge = math.max(math.abs(x), math.abs(z))
	if edge > HALF - 60 then
		h += (edge - (HALF - 60)) * 1.5
	end
	return math.clamp(h, 4, M.MaxHeight - 4)
end

local function surfaceMaterial(h, x, z)
	local n = symmetric(rawDetail, x, z)
	if h < M.BaseHeight - 8 then
		return Enum.Material.CrackedLava -- 저지대: 지열 균열
	elseif h > M.BaseHeight + 45 then
		return Enum.Material.Glacier
	elseif h > M.BaseHeight + 25 then
		return n > 0 and Enum.Material.Snow or Enum.Material.Slate
	end
	return n > 0.25 and Enum.Material.Salt or Enum.Material.Basalt
end

local function writeChunk(x0, z0, n)
	local yMin, yMax = -16, M.MaxHeight
	local region = Region3.new(Vector3.new(x0, yMin, z0), Vector3.new(x0 + n * VOX, yMax, z0 + n * VOX))
	local ny = (yMax - yMin) / VOX
	local mats, occ = {}, {}
	for ix = 1, n do
		local mx, ox = {}, {}
		mats[ix], occ[ix] = mx, ox
		for iy = 1, ny do
			mx[iy], ox[iy] = {}, {}
		end
		local wx = x0 + (ix - 0.5) * VOX
		for iz = 1, n do
			local wz = z0 + (iz - 0.5) * VOX
			local h = MapGen.HeightAt(wx, wz)
			local top = surfaceMaterial(h, wx, wz)
			for iy = 1, ny do
				local yb = yMin + (iy - 1) * VOX
				local o = math.clamp((h - yb) / VOX, 0, 1)
				if o > 0 then
					mx[iy][iz] = (h - yb) < VOX * 2 and top or Enum.Material.Basalt
				else
					mx[iy][iz] = Enum.Material.Air
				end
				ox[iy][iz] = o
			end
		end
	end
	workspace.Terrain:WriteVoxels(region, VOX, mats, occ)
end

local function makeSpire(rng, pos, parent)
	local h = rng:NextNumber(25, 70)
	local w = rng:NextNumber(6, 14)
	Builders.newPart(parent, {
		Name = "Spire",
		Size = Vector3.new(w, h, w),
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2 - 4, 0))
			* CFrame.Angles(rng:NextNumber(-0.25, 0.25), rng:NextNumber(0, 6.28), rng:NextNumber(-0.25, 0.25)),
		Material = Enum.Material.Ice,
		Color = Color3.fromRGB(150, 200, 230),
	})
end

local function makeShardNode(rng, pos, parent)
	local m = Instance.new("Model")
	m.Name = "ShardNode"
	local root = Builders.newPart(m, {
		Name = "Root",
		Size = Vector3.new(4, 1, 4),
		CFrame = CFrame.new(pos),
		Transparency = 1,
		CanCollide = false,
	})
	for _ = 1, 6 do
		local h = rng:NextNumber(5, 14)
		local off = Vector3.new(rng:NextNumber(-6, 6), h / 2 - 1, rng:NextNumber(-6, 6))
		Builders.newPart(m, {
			Name = "Crystal",
			Size = Vector3.new(rng:NextNumber(1.5, 3), h, rng:NextNumber(1.5, 3)),
			CFrame = CFrame.new(pos + off)
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
			Material = Enum.Material.Neon,
			Color = Config.ShardColor,
		})
	end
	local light = Instance.new("PointLight")
	light.Color = Config.ShardColor
	light.Range = 24
	light.Parent = root
	m.PrimaryPart = root
	m:SetAttribute("Amount", Config.ShardNodeAmount)
	m:SetAttribute("MaxAmount", Config.ShardNodeAmount)
	CS:AddTag(m, "ShardNode")
	m.Parent = parent
end

-- 광맥 잔량에 따라 결정 투명도 변경
function MapGen.RefreshNode(node)
	local ratio = (node:GetAttribute("Amount") or 0) / (node:GetAttribute("MaxAmount") or 1)
	for _, c in ipairs(node:GetChildren()) do
		if c.Name == "Crystal" then
			c.Transparency = ratio <= 0 and 0.85 or (1 - ratio) * 0.5
		end
	end
end

local function farFromBases(x, z, minDist)
	for _, bp in ipairs(MapGen.BasePositions()) do
		if Vector2.new(x - bp.X, z - bp.Z).Magnitude < minDist then
			return false
		end
	end
	return true
end

-- 원점 대칭 쌍으로 배치 (양 팀 공정성)
local function placeMirrored(rng, count, minBaseDist, fn)
	local placed, tries = 0, 0
	while placed < count and tries < count * 30 do
		tries += 1
		local x = rng:NextNumber(-HALF + 80, HALF - 80)
		local z = rng:NextNumber(-HALF + 80, HALF - 80)
		if farFromBases(x, z, minBaseDist) and math.abs(x + z) > 40 then
			fn(Vector3.new(x, MapGen.HeightAt(x, z), z))
			fn(Vector3.new(-x, MapGen.HeightAt(-x, -z), -z))
			placed += 1
		end
	end
end

function MapGen.Generate(mapFolder)
	workspace.Terrain:Clear()
	local n = 64 -- 청크당 복셀 수 (64*4 = 256 stud)
	local step = n * VOX
	for x0 = -HALF, HALF - step, step do
		for z0 = -HALF, HALF - step, step do
			writeChunk(x0, z0, n)
			task.wait()
		end
	end

	local rng = Random.new(SEED)
	local nodes = Instance.new("Folder")
	nodes.Name = "ShardNodes"
	nodes.Parent = mapFolder
	placeMirrored(rng, M.ShardNodePairs, 160, function(p)
		makeShardNode(rng, p, nodes)
	end)
	placeMirrored(rng, M.SpirePairs, 120, function(p)
		makeSpire(rng, p, mapFolder)
	end)
end

function MapGen.SetupLighting()
	local L = game:GetService("Lighting")
	L.ClockTime = 18.3
	L.Brightness = 2
	L.Ambient = Color3.fromRGB(60, 50, 80)
	L.OutdoorAmbient = Color3.fromRGB(90, 80, 120)
	local atm = L:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atm.Density = 0.38
	atm.Color = Color3.fromRGB(170, 140, 210)
	atm.Decay = Color3.fromRGB(90, 60, 130)
	atm.Glare = 0.3
	atm.Haze = 1.5
	atm.Parent = L
end

return MapGen
