--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local BiomeConfig = require(Shared:WaitForChild("BiomeConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local LimitsConfig = require(Shared:WaitForChild("LimitsConfig"))
local ToolConfig = require(Shared:WaitForChild("ToolConfig"))
local SpawnConfig = require(Shared:WaitForChild("SpawnConfig"))
local WeightConfig = require(Shared:WaitForChild("WeightConfig"))
local DigConfig = require(Shared:WaitForChild("DigConfig"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local MoundGrid = require(script.Parent:WaitForChild("MoundGrid"))
local Spawner = require(script.Parent:WaitForChild("ArtifactSpawner"))
local DS = require(script.Parent:WaitForChild("ArtifactDataStore"))
local RateLimit = require(ServerScriptService:WaitForChild("RateLimit"))

type Mound = {
	Key: string,
	Grid: any,
	Center: Vector3,
	TopY: number,
	Plate: BasePart?,
	PlateTransparency: number,
	PlateCollide: boolean,
	ArtX: number,
	ArtY: number,
	Footprint: number,
	Depth: number,
	Notified: boolean,
	Taken: boolean,
	Entry: any,
	BiomeId: string,
	WeightKg: number,
	SmoothWeightKg: number,
}

local MoundService = {}

local mounds: { [string]: Mound } = {}
local activeCount = 0
local cooldowns: { [number]: number } = {}
local plates: { [string]: BasePart } = {}
local scanned = false
local started = false

local CELLS = GameConfig.BiomeBlock.CellsPerSide
local CELL_SIZE = GameConfig.BiomeBlock.CellSize
local DEPTH_UNIT = GameConfig.BiomeBlock.DepthUnit
local MAX_ACTIVE = math.max(1, math.floor(LimitsConfig.MaxActiveMoundParts / (CELLS * CELLS)))

local function syncRemote(): RemoteEvent
	return SharedEvents:Get("MoundSync") :: RemoteEvent
end

local function plateKey(x: number, z: number): string
	return math.floor(x + 0.5) .. ":" .. math.floor(z + 0.5)
end

local function scanPlates()
	scanned = true
	local map = workspace:FindFirstChild("Map")
	if not map then
		warn("[MoundService] Workspace.Map не найден")
		return
	end
	local size = GameConfig.BiomeBlock.Size
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") then
			local s = d.Size
			if math.abs(s.X - size) < 0.5 and math.abs(s.Y - size) < 0.5 and math.abs(s.Z - size) < 0.5 then
				plates[plateKey(d.Position.X, d.Position.Z)] = d
			end
		end
	end
end

local function cellWorld(m: Mound, x: number, y: number): Vector3
	local half = GameConfig.BiomeBlock.Size / 2
	local wx = m.Center.X - half + (x + 0.5) * CELL_SIZE
	local wz = m.Center.Z - half + (y + 0.5) * CELL_SIZE
	local surface = m.Grid:GetSurface(x, y) or 0
	return Vector3.new(wx, m.TopY + surface * DEPTH_UNIT, wz)
end

local function artifactWorld(m: Mound): Vector3
	local half = GameConfig.BiomeBlock.Size / 2
	local wx = m.Center.X - half + (m.ArtX + m.Footprint / 2) * CELL_SIZE
	local wz = m.Center.Z - half + (m.ArtY + m.Footprint / 2) * CELL_SIZE
	return Vector3.new(wx, m.TopY - m.Depth * DEPTH_UNIT, wz)
end

local function addPacket(m: Mound): any
	return {
		Type = "Add",
		Key = m.Key,
		Center = m.Center,
		TopY = m.TopY,
		Side = CELLS,
		CellSize = CELL_SIZE,
		DepthUnit = DEPTH_UNIT,
		MaxDepth = m.Grid.MaxDepth,
		Surface = m.Grid.Surface,
	}
end

local function exposedPacket(m: Mound): any
	return {
		Type = "Exposed",
		Key = m.Key,
		Position = artifactWorld(m),
		Size = m.Footprint * CELL_SIZE,
	}
end

local function sendDiff(m: Mound, cells: { any })
	if #cells == 0 then
		return
	end
	local flat: { number } = {}
	for _, c in cells do
		table.insert(flat, c.X)
		table.insert(flat, c.Y)
		table.insert(flat, c.Surface)
	end
	syncRemote():FireAllClients({ Type = "Diff", Key = m.Key, Cells = flat })
end

local function checkExposed(m: Mound)
	if m.Grid.Exposed and not m.Notified then
		m.Notified = true
		syncRemote():FireAllClients(exposedPacket(m))
		print("[Mound] Артефакт вскрыт в блоке", m.Key)
	end
end

local function baseWeightOf(biomeId: string, artifactId: string): number
	local list = DigConfig.Artifacts[biomeId]
	if list then
		for _, a in list do
			if a.Id == artifactId then
				return a.BaseWeight
			end
		end
	end
	return 1
end

function MoundService.Activate(entry: any): boolean
	local biome = BiomeConfig.Biomes[entry.BiomeIndex]
	if not biome then
		return false
	end
	local key = biome.Id .. ":" .. entry.BlockCol .. ":" .. entry.BlockRow
	if mounds[key] then
		return true
	end
	if activeCount >= MAX_ACTIVE then
		warn("[MoundService] Достигнут лимит активных куч:", MAX_ACTIVE)
		return false
	end
	local pos = MapLayout.GetBlockPosition(biome.Id, entry.BlockCol + 1, entry.BlockRow + 1)
	if not pos then
		return false
	end
	if not scanned then
		scanPlates()
	end
	local plate = plates[plateKey(pos.X, pos.Z)]
	local topY = MapLayout.FloorY
	if plate then
		topY = plate.Position.Y + plate.Size.Y / 2
	end

	local footprint = math.clamp(math.ceil(math.sqrt(entry.PieceCells)), 1, CELLS)
	local artX = math.random(0, CELLS - footprint)
	local artY = math.random(0, CELLS - footprint)
	local smoothMult = WeightConfig.Smooth(entry.WeightMult)
	local baseWeight = baseWeightOf(biome.Id, entry.ArtifactId)
	local heapHeight = math.clamp(
		math.ceil(footprint * SpawnConfig.Heap.SizeFactor + smoothMult * SpawnConfig.Heap.WeightFactor),
		1,
		SpawnConfig.Heap.MaxHeight
	)
	local grid = MoundGrid.new(CELLS, LimitsConfig.MaxSlopeDelta)
	grid:SetArtifact(artX, artY, footprint, entry.DepthCells)
	grid:BuildHeap(heapHeight)
	grid.MaxDepth = entry.DepthCells

	local mound: Mound = {
		Key = key,
		Grid = grid,
		Center = pos,
		TopY = topY,
		Plate = plate,
		PlateTransparency = 0,
		PlateCollide = true,
		ArtX = artX,
		ArtY = artY,
		Footprint = footprint,
		Depth = entry.DepthCells,
		Notified = false,
		Taken = false,
		Entry = entry,
		BiomeId = biome.Id,
		WeightKg = baseWeight * entry.WeightMult,
		SmoothWeightKg = baseWeight * smoothMult,
	}
	if plate then
		mound.PlateTransparency = plate.Transparency
		mound.PlateCollide = plate.CanCollide
		plate.Transparency = 1
		plate.CanCollide = false
	end
	mounds[key] = mound
	activeCount += 1
	syncRemote():FireAllClients(addPacket(mound))
	print("[Mound] Куча активна:", key, "центр", pos, "глубина", entry.DepthCells, "горка", heapHeight, "вес", math.floor(mound.WeightKg * 1000) / 1000)
	return true
end

function MoundService.GetArtifactInfo(key: string): any?
	local m = mounds[key]
	if not m or m.Taken or not m.Grid.Exposed then
		return nil
	end
	return {
		Key = key,
		Position = artifactWorld(m),
		Size = m.Footprint * CELL_SIZE,
		WeightKg = m.WeightKg,
		SmoothWeightKg = m.SmoothWeightKg,
		Entry = m.Entry,
	}
end

function MoundService.MarkTaken(key: string): boolean
	local m = mounds[key]
	if not m or m.Taken or not m.Grid.Exposed then
		return false
	end
	m.Taken = true
	syncRemote():FireAllClients({ Type = "ShellHide", Key = key })
	return true
end

function MoundService.GetCenter(key: string): Vector3?
	local m = mounds[key]
	if m then
		return Vector3.new(m.Center.X, m.TopY, m.Center.Z)
	end
	return nil
end

function MoundService.IsHidden(key: string): boolean
	local m = mounds[key]
	if not m then
		return true
	end
	return not m.Taken and not m.Grid.Exposed
end

local function deactivate(m: Mound)
	if m.Plate then
		m.Plate.Transparency = m.PlateTransparency
		m.Plate.CanCollide = m.PlateCollide
	end
	syncRemote():FireAllClients({ Type = "Remove", Key = m.Key })
	mounds[m.Key] = nil
	activeCount -= 1
end

function MoundService.DeactivateAll()
	local list: { Mound } = {}
	for _, m in mounds do
		table.insert(list, m)
	end
	for _, m in list do
		deactivate(m)
	end
end

function MoundService.ActivateNearest(plr: Player): boolean
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local best: any = nil
	local bestDist = math.huge
	for _, entry in Spawner.Get() do
		local biome = BiomeConfig.Biomes[entry.BiomeIndex]
		if biome then
			local pos = MapLayout.GetBlockPosition(biome.Id, entry.BlockCol + 1, entry.BlockRow + 1)
			if pos then
				local dist = (Vector3.new(pos.X, root.Position.Y, pos.Z) - root.Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					best = entry
				end
			end
		end
	end
	if not best then
		return false
	end
	if not MoundService.Activate(best) then
		return false
	end
	local biome = BiomeConfig.Biomes[best.BiomeIndex]
	local center = MoundService.GetCenter(biome.Id .. ":" .. best.BlockCol .. ":" .. best.BlockRow)
	if center and char then
		char:PivotTo(CFrame.new(center + Vector3.new(0, 6, GameConfig.BiomeBlock.Size / 2 + 6)))
	end
	return true
end

local function handleDig(plr: Player, key: any, x: any, y: any)
	if not RateLimit.Allow(plr) then
		return
	end
	if type(key) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then
		return
	end
	if x % 1 ~= 0 or y % 1 ~= 0 or x < 0 or y < 0 or x >= CELLS or y >= CELLS then
		return
	end
	local m = mounds[key]
	if not m then
		return
	end
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end

	local data = DS:Get(plr)
	local toolId = "hand"
	if data and data.DigTool and type(data.DigTool.Id) == "string" then
		toolId = data.DigTool.Id
	end
	local tool = ToolConfig.GetDigTool(toolId) or ToolConfig.DigTools[1]

	local now = os.clock()
	local last = cooldowns[plr.UserId] or 0
	if now - last < tool.Cooldown then
		return
	end

	if (cellWorld(m, x, y) - root.Position).Magnitude > ToolConfig.DigRange then
		return
	end
	cooldowns[plr.UserId] = now

	local changed = m.Grid:Dig(x, y, tool.BlocksPerClick)
	sendDiff(m, changed)
	checkExposed(m)
end

function MoundService.Start()
	if started then
		return
	end
	started = true

	local sync = syncRemote()
	local digRemote = SharedEvents:Get("DigCell") :: RemoteEvent
	digRemote.OnServerEvent:Connect(handleDig)

	local function sendAll(plr: Player)
		for _, m in mounds do
			sync:FireClient(plr, addPacket(m))
			if m.Notified and not m.Taken then
				sync:FireClient(plr, exposedPacket(m))
			end
		end
	end
	Players.PlayerAdded:Connect(sendAll)
	for _, p in Players:GetPlayers() do
		sendAll(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		cooldowns[p.UserId] = nil
	end)

	local nextActivate = 0
	RunService.Heartbeat:Connect(function()
		local work: { Mound } = {}
		for _, m in mounds do
			if m.Grid:HasWork() then
				table.insert(work, m)
			end
		end
		if #work > 0 then
			local budget = math.max(1, math.floor(LimitsConfig.CascadeCellsPerFrame / #work))
			for _, m in work do
				sendDiff(m, m.Grid:Step(budget))
			end
		end

		local now = os.clock()
		if now < nextActivate then
			return
		end
		nextActivate = now + 1
		if activeCount >= MAX_ACTIVE then
			return
		end
		local entries = Spawner.Get()
		if #entries == 0 then
			return
		end
		local radius = SpawnConfig.ActivationRadius
		for _, plr in Players:GetPlayers() do
			local char = plr.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				for _, entry in entries do
					local biome = BiomeConfig.Biomes[entry.BiomeIndex]
					if biome then
						local key = biome.Id .. ":" .. entry.BlockCol .. ":" .. entry.BlockRow
						if not mounds[key] then
							local pos = MapLayout.GetBlockPosition(biome.Id, entry.BlockCol + 1, entry.BlockRow + 1)
							if pos then
								local dx = pos.X - root.Position.X
								local dz = pos.Z - root.Position.Z
								if dx * dx + dz * dz <= radius * radius then
									MoundService.Activate(entry)
								end
							end
						end
					end
				end
			end
		end
	end)

	task.spawn(function()
		local cycleFolder = ServerScriptService:WaitForChild("Cycle")
		local phaseChanged = cycleFolder:WaitForChild("CycleService"):WaitForChild("PhaseChanged") :: BindableEvent
		phaseChanged.Event:Connect(function(phase: any)
			if phase == "Morning" then
				MoundService.DeactivateAll()
			end
		end)
	end)
end

return MoundService
