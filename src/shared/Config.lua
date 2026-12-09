-- Shardfall: Hover Front — 공용 설정값
-- 모든 밸런스 수치는 여기서 조정한다.
local Config = {}

Config.Map = {
	Size = 1024, -- 맵 한 변 길이(stud)
	Seed = 4242, -- 지형 시드 (바꾸면 다른 맵)
	VoxelRes = 4, -- Terrain 해상도 (Roblox 고정값 4)
	MaxHeight = 200,
	BaseHeight = 30, -- 기지 평탄면 높이
	HeightScale = 28, -- 기본 기복
	RidgeHeight = 45, -- 능선/협곡 높이
	BaseInset = 150, -- 맵 모서리에서 기지까지 거리
	BaseRadius = 70, -- 평탄화 반경
	ShardNodePairs = 7, -- 샤드 광맥 (좌우 대칭 쌍)
	SpirePairs = 24, -- 얼음 첨탑 장애물 (대칭 쌍)
}

Config.Teams = {
	{ Name = "Tide", Color = BrickColor.new("Cyan") },
	{ Name = "Ember", Color = BrickColor.new("Deep orange") },
}

Config.StartShards = 30
Config.ShardNodeAmount = 60
Config.ShardRegenPerTick = 5 -- 20초마다 광맥 회복량
Config.RespawnDelay = 5

Config.Forge = { Health = 3000 }

Config.Hover = {
	Health = 300,
	Speed = 60,
	Boost = 1.6,
	HoverHeight = 4,
	Accel = 6,
	JumpHeight = 28,
	MouseSens = 0.0035,
}

Config.Weapon = { Damage = 18, Cooldown = 0.2, Range = 500 }

-- 생산 유닛 (단축키 순서 = BuildOrder)
Config.BuildOrder = { "Harvester", "Drone", "Turret" }
Config.Units = {
	Harvester = { Cost = 10, Health = 250, Speed = 24, Cargo = 10, MineRate = 2, Limit = 4, HoverHeight = 3 },
	Drone = {
		Cost = 15,
		Health = 150,
		Speed = 45,
		Range = 160,
		Damage = 8,
		Cooldown = 0.5,
		Limit = 8,
		HoverHeight = 10,
	},
	Turret = { Cost = 20, Health = 500, Range = 200, Damage = 12, Cooldown = 0.4, Limit = 6 },
}

-- 파괴 시 떨어지는 샤드 조각 가치
Config.ChunkValue = { Hover = 5, Harvester = 4, Drone = 6, Turret = 8, Forge = 0 }

Config.ShardColor = Color3.fromRGB(190, 90, 255)

return Config
