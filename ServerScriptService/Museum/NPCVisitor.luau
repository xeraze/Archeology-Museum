local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local PathfindingService = game:GetService("PathfindingService")

local digCfg, musCfg, SE, DS
do
	local ok, mod = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("DigConfig") end)
	if ok and mod and mod:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod) end)
		if s then digCfg = r else warn("[NPCVisitor] require DigConfig failed:", r) end
	else warn("[NPCVisitor] DigConfig missing") end
	local ok2, mod2 = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("MuseumConfig") end)
	if ok2 and mod2 and mod2:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod2) end)
		if s then musCfg = r else warn("[NPCVisitor] require MuseumConfig failed:", r) end
	else warn("[NPCVisitor] MuseumConfig missing") end
	local ok3, mod3 = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("SharedEvents") end)
	if ok3 and mod3 and mod3:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod3) end)
		if s then SE = r else warn("[NPCVisitor] require SharedEvents failed:", r) end
	else warn("[NPCVisitor] SharedEvents missing") end
	local ok4, mod4 = pcall(function() return SSS:WaitForChild("Digging"):WaitForChild("ArtifactDataStore") end)
	if ok4 and mod4 and mod4:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod4) end)
		if s then DS = r else warn("[NPCVisitor] require ArtifactDataStore failed:", r) end
	else warn("[NPCVisitor] ArtifactDataStore missing") end
end

if not digCfg then
	warn("[NPCVisitor] DigConfig missing; using fallback")
	digCfg = { NPC = {} }
end
if not musCfg then
	warn("[NPCVisitor] MuseumConfig missing; using fallback")
	musCfg = { NPC = { SpawnInterval = {10,25}, ViewTime = {5,15}, IncomePerVisit = {10,50}, MaxVisitors = 3 } }
end
if not SE or not DS then
	warn("[NPCVisitor] Critical modules missing; aborting NPCVisitor")
	return
end

SE:Init(RS)

local activeNPCs = {}

local NPC_NAMES = {"Алексей","Мария","Дмитрий","Анна","Сергей","Елена","Андрей","Ольга","Максим","Наталья"}

local function createNPCModel(spawnPos)
	local model = Instance.new("Model")
	model.Name = "NPCVisitor"

	local torso = Instance.new("Part")
	torso.Name = "HumanoidRootPart"
	torso.Size = Vector3.new(2, 2, 1)
	torso.Position = spawnPos
	torso.Anchored = false
	torso.CanCollide = true
	torso.Material = Enum.Material.SmoothPlastic
	torso.BrickColor = BrickColor.new("Bright blue")
	torso.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.2, 1.2, 1.2)
	head.Shape = Enum.PartType.Ball
	head.Position = spawnPos + Vector3.new(0, 1.6, 0)
	head.Anchored = false
	head.CanCollide = false
	head.Material = Enum.Material.SmoothPlastic
	head.BrickColor = BrickColor.new("Bright yellow")
	head.Parent = model

	local hw = Instance.new("Weld")
	hw.Part0 = torso
	hw.Part1 = head
	hw.C0 = CFrame.new(0, 1.6, 0)
	hw.Parent = head

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = math.huge
	hum.Health = math.huge
	hum.WalkSpeed = 8
	hum.Parent = model

	model.PrimaryPart = torso
	model.Parent = workspace:FindFirstChild("Museum") or workspace

	return model
end

local PedestalMap = require(SSS:WaitForChild("Museum"):WaitForChild("PedestalMap"))

local function findPedestalPositions(player)
	local positions = {}
	local d = DS:Get(player)
	if not d then return positions end
	for i, ped in d.Museum.Pedestals do
		if ped.ArtifactIndex then
			local pos = PedestalMap.GetSlotPosition(player, i)
			if pos then
				table.insert(positions, pos + Vector3.new(0, 0, 3))
			end
		end
	end
	return positions
end

local function npcVisit(player, npcModel, pedPos)
	local hum = npcModel:FindFirstChildOfClass("Humanoid")
	if not hum then return 0 end

	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = false,
	})

	local ok, err = pcall(function()
		path:ComputeAsync(npcModel.PrimaryPart.Position, pedPos)
	end)

	if ok and path.Status == Enum.PathStatus.Success then
		local waypoints = path:GetWaypoints()
		for _, wp in waypoints do
			if not npcModel.Parent then return 0 end
			hum:MoveTo(wp.Position)
			hum.MoveToFinished:Wait()
		end
	else
		print("[NPCVisitor] Путь к плите не посчитан, иду напрямую")
		hum:MoveTo(pedPos)
		hum.MoveToFinished:Wait()
	end
	print("[NPCVisitor] Осмотр плиты начат")

	local viewMin, viewMax = musCfg.NPC.ViewTime[1], musCfg.NPC.ViewTime[2]
	local viewTime = math.random(viewMin * 10, viewMax * 10) / 10

	local lookTarget = pedPos + Vector3.new(0, 1, 0)
	local hrp = npcModel.PrimaryPart
	if hrp then
		hrp.CFrame = CFrame.lookAt(hrp.Position, lookTarget)
	end

	task.wait(viewTime)

	local incMin, incMax = musCfg.NPC.IncomePerVisit[1], musCfg.NPC.IncomePerVisit[2]
	return math.random(incMin, incMax)
end

local function npcLeave(npcModel, spawnPos)
	local hum = npcModel:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = false,
	})

	local ok, err = pcall(function()
		path:ComputeAsync(npcModel.PrimaryPart.Position, spawnPos)
	end)

	if ok and path.Status == Enum.PathStatus.Success then
		for _, wp in path:GetWaypoints() do
			if not npcModel.Parent then return end
			hum:MoveTo(wp.Position)
			hum.MoveToFinished:Wait()
		end
	else
		print("[NPCVisitor] Обратный путь не посчитан, ухожу напрямую")
		hum:MoveTo(spawnPos)
		hum.MoveToFinished:Wait()
	end

	print("[NPCVisitor] Визит завершён, удаляюсь")
	npcModel:Destroy()
end

local function spawnVisitor(player)
	if #activeNPCs >= musCfg.NPC.MaxVisitors then return end

	local d = DS:Get(player)
	if not d then return end

	local hasExhibits = false
	for _, ped in d.Museum.Pedestals do
		if ped.ArtifactIndex then hasExhibits = true break end
	end
	if not hasExhibits then return end

	local museumFolder = workspace:FindFirstChild("Museum")
	if not museumFolder then return end

	local spawnPoint = museumFolder:FindFirstChild(musCfg.NPC.SpawnPointName)
	local spawnPos = spawnPoint and spawnPoint.Position or Vector3.new(0, 5, 0)

	local npc = createNPCModel(spawnPos)
	table.insert(activeNPCs, npc)

	local pedPositions = findPedestalPositions(player)
	if #pedPositions == 0 then
		npc:Destroy()
		table.remove(activeNPCs, table.find(activeNPCs, npc))
		return
	end

	local income = 0
	for _, targetPos in pedPositions do
		if not npc.Parent then break end
		income += npcVisit(player, npc, targetPos)
	end

	if income > 0 and player.Parent then
		DS:AddCoins(player, income)
		pcall(function() DS:SaveAsync(player) end)
		SE:Get("CurrencyUpdate"):FireClient(player, {Coins = d.Coins, Diamonds = d.Diamonds})
	end

	if npc.Parent then
		npcLeave(npc, spawnPos)
	end

	local idx = table.find(activeNPCs, npc)
	if idx then table.remove(activeNPCs, idx) end
end

task.spawn(function()
	while true do
		local intervalMin, intervalMax = musCfg.NPC.SpawnInterval[1], musCfg.NPC.SpawnInterval[2]
		local waitTime = math.random(intervalMin * 10, intervalMax * 10) / 10
		task.wait(waitTime)

		for _, player in Players:GetPlayers() do
			task.spawn(function()
				spawnVisitor(player)
			end)
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	for i = #activeNPCs, 1, -1 do
		local npc = activeNPCs[i]
		if npc and npc.Parent then
			npc:Destroy()
		end
		table.remove(activeNPCs, i)
	end
end)

print("[NPCVisitor] Loaded")