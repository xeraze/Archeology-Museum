--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ZoneConfig = require(Shared:WaitForChild("ZoneConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))

local CarryService = require(ServerScriptService:WaitForChild("Digging"):WaitForChild("CarryService"))
local PedestalMap = require(ServerScriptService:WaitForChild("Museum"):WaitForChild("PedestalMap"))

local ZoneService = {}

local started = false
local zoneStunned: { [number]: boolean } = {}

local function rootOf(plr: Player): BasePart?
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function setZoneStun(plr: Player, on: boolean)
	if on then
		zoneStunned[plr.UserId] = true
		if plr:GetAttribute("StunnedBy") ~= "Combat" then
			plr:SetAttribute("Stunned", true)
			plr:SetAttribute("StunnedBy", "Zone")
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = 0
			end
		end
	elseif zoneStunned[plr.UserId] then
		zoneStunned[plr.UserId] = nil
		if plr:GetAttribute("StunnedBy") == "Zone" then
			plr:SetAttribute("Stunned", false)
			plr:SetAttribute("StunnedBy", nil)
		end
	end
end

local function runZone()
	local startClock = os.clock()
	print("[Zone] Проход зоны начат")
	while true do
		local elapsed = os.clock() - startClock
		local frontX = ZoneConfig.GetFrontX(math.min(elapsed, ZoneConfig.PassTime))
		for _, plr in Players:GetPlayers() do
			local root = rootOf(plr)
			if root then
				local pos = root.Position
				if MapLayout.InSafeZone(pos) then
					setZoneStun(plr, false)
				elseif pos.X > frontX then
					if not zoneStunned[plr.UserId] then
						CarryService.ForceDrop(plr, true)
						print("[Zone] Игрок накрыт фронтом:", plr.Name)
					end
					setZoneStun(plr, true)
					local target = Vector3.new(frontX - 6, pos.Y, pos.Z)
					root.CFrame = root.CFrame + (target - pos)
				end
			end
		end
		if elapsed >= ZoneConfig.PassTime then
			break
		end
		task.wait(0.1)
	end
	local deadline = os.clock() + 10
	while os.clock() < deadline do
		local pending = false
		for _, plr in Players:GetPlayers() do
			if zoneStunned[plr.UserId] then
				local root = rootOf(plr)
				if root and not MapLayout.InSafeZone(root.Position) then
					pending = true
					local pos = root.Position
					local target = Vector3.new(ZoneConfig.EndX - 6, pos.Y, pos.Z)
					root.CFrame = root.CFrame + (target - pos)
				end
			end
		end
		if not pending then
			break
		end
		task.wait(0.1)
	end
	for _, plr in Players:GetPlayers() do
		setZoneStun(plr, false)
	end
	print("[Zone] Проход зоны завершён")
end

local function safeSpot(plr: Player): Vector3
	local base = PedestalMap.GetBase(plr)
	if base then
		return base:GetPivot().Position + Vector3.new(0, 4, 0)
	end
	local spawnLoc = workspace:FindFirstChild("SpawnLocation")
	if spawnLoc and spawnLoc:IsA("BasePart") then
		return spawnLoc.Position + Vector3.new(0, 4, 0)
	end
	return MapLayout.SafeZone.Center + Vector3.new(0, 4, 0)
end

function ZoneService.Start()
	if started then
		return
	end
	started = true

	local cycleFolder = ServerScriptService:WaitForChild("Cycle")
	local cycleService = cycleFolder:WaitForChild("CycleService", 10)
	local phaseChanged: BindableEvent? = nil
	if cycleService then
		phaseChanged = cycleService:WaitForChild("PhaseChanged", 10) :: BindableEvent?
	end
	if not phaseChanged then
		warn("[ZoneService] PhaseChanged не найден — зона не будет запущена")
		return
	end
	phaseChanged.Event:Connect(function(phase: any)
		if phase == "Zone" then
			task.spawn(runZone)
		elseif phase == "Morning" then
			for _, plr in Players:GetPlayers() do
				setZoneStun(plr, false)
				local root = rootOf(plr)
				if root and not MapLayout.InSafeZone(root.Position) then
					root.CFrame = CFrame.new(safeSpot(plr))
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(plr: Player)
		zoneStunned[plr.UserId] = nil
	end)
end

return ZoneService
