-- 파트로 조립하는 플레이스홀더 모델들 (나중에 Studio에서 만든 메시 모델로 교체)
local CS = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)

local Builders = {}

local DARK = Color3.fromRGB(55, 57, 64)
local METAL = Color3.fromRGB(85, 88, 98)

local function newPart(parent, props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props.Shape then
		p.Shape = props.Shape
		props.Shape = nil
	end
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end
Builders.newPart = newPart

local function weldAll(model, root)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root then
			local w = Instance.new("WeldConstraint")
			w.Part0 = root
			w.Part1 = d
			w.Parent = d
			d.Anchored = false
			d.Massless = true
		end
	end
	root.Anchored = false
end

-- 호버 이동용 구속: LinearVelocity(속도) + AlignOrientation(자세)
local function addMover(root, cf)
	local att = Instance.new("Attachment")
	att.Name = "MoverAtt"
	att.Parent = root

	local lv = Instance.new("LinearVelocity")
	lv.Attachment0 = att
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = 1e6
	lv.VectorVelocity = Vector3.zero
	lv.Parent = root

	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.MaxTorque = 1e6
	ao.Responsiveness = 25
	ao.CFrame = cf.Rotation
	ao.Parent = root
end

local function tagDamageable(model, kind, teamName, health)
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Team", teamName)
	model:SetAttribute("Health", health)
	model:SetAttribute("MaxHealth", health)
	CS:AddTag(model, "Damageable")
end

local function addMuzzle(root, pos)
	local a = Instance.new("Attachment")
	a.Name = "Muzzle"
	a.Position = pos
	a.Parent = root
end

-- 본진 "포지" (파괴되면 패배)
function Builders.Forge(teamDef, pos)
	local m = Instance.new("Model")
	m.Name = teamDef.Name .. "Forge"
	local base = newPart(m, {
		Name = "Root",
		Size = Vector3.new(40, 4, 40),
		CFrame = CFrame.new(pos + Vector3.new(0, 2, 0)),
		Material = Enum.Material.Metal,
		Color = DARK,
	})
	newPart(m, {
		Size = Vector3.new(26, 14, 26),
		CFrame = CFrame.new(pos + Vector3.new(0, 11, 0)),
		Material = Enum.Material.DiamondPlate,
		BrickColor = teamDef.Color,
	})
	newPart(m, {
		Name = "Core",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(12, 12, 12),
		CFrame = CFrame.new(pos + Vector3.new(0, 24, 0)),
		Material = Enum.Material.Neon,
		BrickColor = teamDef.Color,
	})
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		newPart(m, {
			Size = Vector3.new(3, 28, 3),
			CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * 17, 14, math.sin(a) * 17)),
			Material = Enum.Material.Metal,
			Color = METAL,
		})
	end
	local light = Instance.new("PointLight")
	light.Color = teamDef.Color.Color
	light.Range = 40
	light.Brightness = 3
	light.Parent = m.Core

	m.PrimaryPart = base
	tagDamageable(m, "Forge", teamDef.Name, Config.Forge.Health)
	CS:AddTag(m, "Forge")
	return m
end

-- 플레이어 호버 전차 (오픈 콕핏)
function Builders.Hover(teamDef, cf)
	local m = Instance.new("Model")
	m.Name = "Hovercraft"
	local body = newPart(m, {
		Name = "Body",
		Size = Vector3.new(7, 1.6, 11),
		CFrame = cf,
		Material = Enum.Material.Metal,
		Color = METAL,
	})
	newPart(m, {
		Size = Vector3.new(7.2, 0.4, 4),
		CFrame = cf * CFrame.new(0, 0.9, 1),
		Material = Enum.Material.Neon,
		BrickColor = teamDef.Color,
	})
	for _, sx in ipairs({ -4.2, 4.2 }) do
		newPart(m, {
			Size = Vector3.new(2, 1.4, 10),
			CFrame = cf * CFrame.new(sx, -0.3, 0.5),
			Material = Enum.Material.Metal,
			Color = DARK,
		})
		newPart(m, { -- 하부 부양 글로우
			Size = Vector3.new(1.6, 0.3, 9),
			CFrame = cf * CFrame.new(sx, -1.05, 0.5),
			Material = Enum.Material.Neon,
			BrickColor = teamDef.Color,
		})
	end
	newPart(m, {
		Size = Vector3.new(0.8, 0.8, 5),
		CFrame = cf * CFrame.new(0, 0.6, -7),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(30, 30, 32),
	})
	local seat = Instance.new("Seat")
	seat.Name = "PilotSeat"
	seat.Size = Vector3.new(2.5, 1, 2.5)
	seat.CFrame = cf * CFrame.new(0, 1.3, 1.5)
	seat.Transparency = 1
	seat.Anchored = true
	seat.Parent = m

	addMuzzle(body, Vector3.new(0, 0.6, -9.5))
	m.PrimaryPart = body
	weldAll(m, body)
	addMover(body, cf)
	tagDamageable(m, "Hover", teamDef.Name, Config.Hover.Health)
	CS:AddTag(m, "Hover")
	return m
end

-- AI 유닛: Harvester / Drone / Turret
function Builders.Unit(kind, teamDef, pos)
	local cfg = Config.Units[kind]
	local cf = CFrame.new(pos)
	local m = Instance.new("Model")
	m.Name = teamDef.Name .. kind
	local root

	if kind == "Harvester" then
		root = newPart(m, {
			Name = "Root",
			Size = Vector3.new(8, 4, 10),
			CFrame = cf,
			Material = Enum.Material.CorrodedMetal,
			Color = Color3.fromRGB(110, 100, 80),
		})
		newPart(m, {
			Name = "Hopper",
			Size = Vector3.new(6, 3, 4),
			CFrame = cf * CFrame.new(0, 3, 2),
			Material = Enum.Material.Glass,
			Color = Config.ShardColor,
			Transparency = 0.3,
		})
		newPart(m, {
			Size = Vector3.new(8.2, 0.5, 3),
			CFrame = cf * CFrame.new(0, 0.5, -3),
			Material = Enum.Material.Neon,
			BrickColor = teamDef.Color,
		})
		addMuzzle(root, Vector3.new(0, 0, -5))
	elseif kind == "Drone" then
		root = newPart(m, {
			Name = "Root",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(4, 4, 4),
			CFrame = cf,
			Material = Enum.Material.Metal,
			Color = DARK,
		})
		newPart(m, {
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.6, 1.6, 1.6),
			CFrame = cf * CFrame.new(0, 0, -1.8),
			Material = Enum.Material.Neon,
			BrickColor = teamDef.Color,
		})
		newPart(m, {
			Size = Vector3.new(7, 0.3, 1.2),
			CFrame = cf,
			Material = Enum.Material.Metal,
			Color = METAL,
		})
		addMuzzle(root, Vector3.new(0, 0, -3))
	elseif kind == "Turret" then
		root = newPart(m, {
			Name = "Root",
			Size = Vector3.new(7, 6, 7),
			CFrame = cf * CFrame.new(0, 3, 0),
			Material = Enum.Material.Slate,
			Color = DARK,
		})
		newPart(m, {
			Size = Vector3.new(4, 3, 4),
			CFrame = cf * CFrame.new(0, 7.5, 0),
			Material = Enum.Material.Metal,
			Color = METAL,
		})
		newPart(m, {
			Size = Vector3.new(7.2, 0.6, 7.2),
			CFrame = cf * CFrame.new(0, 5.8, 0),
			Material = Enum.Material.Neon,
			BrickColor = teamDef.Color,
		})
		addMuzzle(root, Vector3.new(0, 6, 0))
	else
		error("Unknown unit kind: " .. tostring(kind))
	end

	m.PrimaryPart = root
	if kind ~= "Turret" then
		weldAll(m, root)
		addMover(root, cf)
		m:SetAttribute("HoverHeight", cfg.HoverHeight)
	end
	tagDamageable(m, kind, teamDef.Name, cfg.Health)
	CS:AddTag(m, "Unit")
	return m
end

return Builders
