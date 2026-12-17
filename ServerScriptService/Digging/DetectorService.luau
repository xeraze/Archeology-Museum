--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BiomeConfig = require(Shared:WaitForChild("BiomeConfig"))
local ToolConfig = require(Shared:WaitForChild("ToolConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local LimitsConfig = require(Shared:WaitForChild("LimitsConfig"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local Digging = ServerScriptService:WaitForChild("Digging")
local ArtifactSpawner = require(Digging:WaitForChild("ArtifactSpawner"))
local MoundService = require(Digging:WaitForChild("MoundService"))
local DS = require(Digging:WaitForChild("ArtifactDataStore"))

local DetectorService = {}

local started = false

local function remote(): RemoteEvent
	return SharedEvents:Get("DetectorState") :: RemoteEvent
end

local function rootPos(plr: Player): Vector3?
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function scan(radius: number, maxDepth: number, origin: Vector3): { any }
	local hits: { any } = {}
	local r2 = radius * radius
	for _, entry in ArtifactSpawner.Get() do
		if entry.DepthCells <= maxDepth then
			local biome = BiomeConfig.Biomes[entry.BiomeIndex]
			if biome then
				local key = biome.Id .. ":" .. entry.BlockCol .. ":" .. entry.BlockRow
				if MoundService.IsHidden(key) then
					local pos = MapLayout.GetBlockPosition(biome.Id, entry.BlockCol + 1, entry.BlockRow + 1)
					if pos then
						local dx = pos.X - origin.X
						local dz = pos.Z - origin.Z
						if dx * dx + dz * dz <= r2 then
							table.insert(hits, { Key = key, Position = pos, DepthCells = entry.DepthCells })
						end
					end
				end
			end
		end
	end
	return hits
end

function DetectorService.Start()
	if started then
		return
	end
	started = true

	task.spawn(function()
		while true do
			task.wait(LimitsConfig.DetectorUpdateInterval)
			for _, plr in Players:GetPlayers() do
				local data = DS:Get(plr)
				local def: any = nil
				local origin: Vector3? = nil
				if data and type(data.Detector) == "table" and (data.Detector.Level or 0) >= 1 then
					def = ToolConfig.GetDetector(data.Detector.Id)
					if def then
						origin = rootPos(plr)
					end
				end
				if def ~= nil and origin ~= nil then
					remote():FireClient(plr, { Hits = scan(def.Radius, def.Depth, origin) })
				end
			end
		end
	end)
end

return DetectorService
