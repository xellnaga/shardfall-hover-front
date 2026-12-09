-- 클라이언트: 호버 조종, 3인칭/지휘 카메라, 사격, 생산/명령 입력, HUD
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(RS:WaitForChild("Shared"):WaitForChild("Config"))
local Remotes = RS:WaitForChild("Remotes")
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local state = {
	hover = nil,
	yaw = 0,
	pitch = -0.1,
	command = false,
	vel = Vector3.zero,
	jumpUntil = 0,
	firing = false,
	lastFire = 0,
}

-- HUD -----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "HoverHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local function label(props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.Font = Enum.Font.GothamBold
	for k, v in pairs(props) do
		l[k] = v
	end
	l.Parent = gui
	return l
end

local info = label({
	Position = UDim2.fromOffset(16, 60),
	Size = UDim2.fromOffset(520, 80),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextSize = 16,
})
local cross = label({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(40, 40),
	Text = "+",
	TextSize = 28,
})
local banner = label({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.18),
	Size = UDim2.fromOffset(600, 60),
	TextSize = 42,
	Text = "",
})
local toast = label({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -40),
	Size = UDim2.fromOffset(500, 30),
	TextSize = 20,
	Text = "",
})

local toastToken = 0
Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(text)
	toastToken += 1
	local my = toastToken
	toast.Text = text
	task.delay(2, function()
		if toastToken == my then
			toast.Text = ""
		end
	end)
end)

local function updateHUD()
	local team = player.Team
	local shards = team and team:GetAttribute("Shards") or 0
	local hp = state.hover and state.hover:GetAttribute("Health") or 0
	local u = Config.Units
	info.Text = string.format(
		"팀 %s   샤드 %d   선체 %d\n[1] 하베스터 %d  [2] 드론 %d  [3] 포탑 %d\n[C] 지휘 모드  [Q] 드론 집결  [Shift] 부스트  [Space] 점프",
		team and team.Name or "-",
		shards,
		math.max(0, hp),
		u.Harvester.Cost,
		u.Drone.Cost,
		u.Turret.Cost
	)
	local winner = RS:GetAttribute("Winner")
	banner.Text = winner and (winner .. " 팀 승리! 15초 후 재시작") or ""
	cross.Visible = state.hover ~= nil and not state.command
end

-- 탑승 판정 -------------------------------------------------------------
local function getHover()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart
	local m = seat and seat.Parent
	if m and m:GetAttribute("Kind") == "Hover" and m:GetAttribute("OwnerUserId") == player.UserId then
		return m
	end
	return nil
end

local function rayParams()
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	local list = { workspace:FindFirstChild("Effects"), workspace:FindFirstChild("Pickups") }
	if state.hover then
		table.insert(list, state.hover)
	end
	if player.Character then
		table.insert(list, player.Character)
	end
	p.FilterDescendantsInstances = list
	return p
end

-- 입력 ----------------------------------------------------------------
-- Space: 좌석 이탈 대신 호버 점프로 사용
CAS:BindActionAtPriority("HoverJump", function(_, inputState)
	if not state.hover then
		return Enum.ContextActionResult.Pass
	end
	if inputState == Enum.UserInputState.Begin then
		state.jumpUntil = os.clock() + 0.6
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space)

local buildKeys = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }

local function issueMoveOrder()
	local mp = UIS:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mp.X, mp.Y)
	local res = workspace:Raycast(ray.Origin, ray.Direction * 3000, rayParams())
	if not res then
		return
	end
	Remotes.Order:FireServer("Move", res.Position)
	local marker = Instance.new("Part")
	marker.Anchored = true
	marker.CanCollide = false
	marker.CanQuery = false
	marker.Shape = Enum.PartType.Cylinder
	marker.Size = Vector3.new(0.4, 12, 12)
	marker.CFrame = CFrame.new(res.Position) * CFrame.Angles(0, 0, math.rad(90))
	marker.Material = Enum.Material.Neon
	marker.Color = player.Team and player.Team.TeamColor.Color or Color3.new(1, 1, 1)
	marker.Transparency = 0.3
	marker.Parent = workspace
	Debris:AddItem(marker, 1.5)
end

UIS.InputBegan:Connect(function(input, gp)
	if gp then
		return
	end
	if input.KeyCode == Enum.KeyCode.C and state.hover then
		state.command = not state.command
		state.firing = false
	elseif input.KeyCode == Enum.KeyCode.Q then
		Remotes.Order:FireServer("Follow")
	elseif buildKeys[input.KeyCode] then
		Remotes.Build:FireServer(Config.BuildOrder[buildKeys[input.KeyCode]])
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 and state.hover then
		if state.command then
			issueMoveOrder()
		else
			state.firing = true
		end
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		state.firing = false
	end
end)

UIS.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement and state.hover and not state.command then
		local s = Config.Hover.MouseSens
		state.yaw -= input.Delta.X * s
		state.pitch = math.clamp(state.pitch - input.Delta.Y * s, -0.6, 0.5)
	end
end)

local function key(k)
	return UIS:IsKeyDown(k) and 1 or 0
end

-- 프레임 루프 -----------------------------------------------------------
RunService.RenderStepped:Connect(function(dt)
	local hover = getHover()
	if hover ~= state.hover then
		state.hover = hover
		state.vel = Vector3.zero
		state.firing = false
		if hover then
			local _, y = hover.PrimaryPart.CFrame:ToOrientation()
			state.yaw = y
		else
			state.command = false
			camera.CameraType = Enum.CameraType.Custom
			UIS.MouseBehavior = Enum.MouseBehavior.Default
		end
	end
	updateHUD()
	if not hover then
		return
	end

	local body = hover.PrimaryPart
	local lv = body and body:FindFirstChildOfClass("LinearVelocity")
	local ao = body and body:FindFirstChildOfClass("AlignOrientation")
	if not (lv and ao) then
		return
	end
	local params = rayParams()

	-- 이동 (W/S 전후, A/D 스트레이프, 마우스로 선회)
	local yawCF = CFrame.Angles(0, state.yaw, 0)
	local f = key(Enum.KeyCode.W) - key(Enum.KeyCode.S)
	local r = key(Enum.KeyCode.D) - key(Enum.KeyCode.A)
	local wish = yawCF.LookVector * f + yawCF.RightVector * r
	if wish.Magnitude > 1 then
		wish = wish.Unit
	end
	local speed = Config.Hover.Speed * (UIS:IsKeyDown(Enum.KeyCode.LeftShift) and Config.Hover.Boost or 1)
	state.vel = state.vel:Lerp(wish * speed, math.clamp(dt * Config.Hover.Accel, 0, 1))

	-- 부양
	local res = workspace:Raycast(body.Position, Vector3.new(0, -60, 0), params)
	local groundY = res and res.Position.Y or (body.Position.Y - Config.Hover.HoverHeight)
	local jump = os.clock() < state.jumpUntil and Config.Hover.JumpHeight or 0
	local vy = math.clamp((groundY + Config.Hover.HoverHeight + jump - body.Position.Y) * 5, -50, 45)
	lv.VectorVelocity = Vector3.new(state.vel.X, vy, state.vel.Z)

	-- 자세 (가속 시 기울기)
	local lvLocal = yawCF:VectorToObjectSpace(state.vel)
	local roll = -lvLocal.X / Config.Hover.Speed * 0.25
	local tilt = lvLocal.Z / Config.Hover.Speed * 0.12
	ao.CFrame = yawCF * CFrame.Angles(tilt, 0, roll)

	-- 카메라
	camera.CameraType = Enum.CameraType.Scriptable
	if state.command then
		UIS.MouseBehavior = Enum.MouseBehavior.Default
		local p = body.Position
		camera.CFrame = CFrame.lookAt(p + Vector3.new(0, 160, 60), p)
	else
		UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
		local look = (yawCF * CFrame.Angles(state.pitch, 0, 0)).LookVector
		local focus = body.Position + Vector3.new(0, 4, 0)
		camera.CFrame = CFrame.lookAt(focus - look * 24 + Vector3.new(0, 3, 0), focus + look * 60)
	end

	-- 사격 (화면 중앙 조준점 → 서버로 방향만 전송)
	if state.firing and not state.command and os.clock() - state.lastFire >= Config.Weapon.Cooldown then
		state.lastFire = os.clock()
		local muzzle = body:FindFirstChild("Muzzle")
		local vs = camera.ViewportSize
		local ray = camera:ViewportPointToRay(vs.X / 2, vs.Y / 2)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * Config.Weapon.Range, params)
		local aim = hit and hit.Position or (ray.Origin + ray.Direction * Config.Weapon.Range)
		if muzzle then
			Remotes.Fire:FireServer((aim - muzzle.WorldPosition).Unit)
		end
	end
end)
