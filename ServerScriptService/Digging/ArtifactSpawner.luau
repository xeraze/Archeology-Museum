--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local BiomeConfig = require(Shared:WaitForChild("BiomeConfig"))
local DigConfig = require(Shared:WaitForChild("DigConfig"))
local SpawnConfig = require(Shared:WaitForChild("SpawnConfig"))
local WeightConfig = require(Shared:WaitForChild("WeightConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

type ArtifactDef = {
	Id: string,
	Name: string,
	Rarity: string,
	Size: string,
	BaseWeight: number,
	BaseCost: number,
	RestorationTime: number,
	Model: string,
}

type Entry = {
	Cycle: number,
	BiomeIndex: number,
	Biome: string,
	BlockCol: number,
	BlockRow: number,
	ArtifactId: string,
	ArtifactName: string,
	Rarity: string,
	WeightMult: number,
	DepthCells: number,
	PieceCells: number,
}

local CYCLE_SEED_PRIME = 92821
local CYCLE_SEED_OFFSET = 689282

local poolKeys: { string } = {}
for key in DigConfig.Artifacts do
	table.insert(poolKeys, key)
end
table.sort(poolKeys)

local announceThreshold = table.find(DigConfig.Rarity.Order, SpawnConfig.RareAnnounceThreshold)
	or #DigConfig.Rarity.Order

local function makeServerRandom(): Random
	local jobId = game.JobId
	if jobId == "" then
		return Random.new(os.time())
	end
	local hash = 0
	for i = 1, #jobId do
		hash = (hash * 31 + string.byte(jobId, i)) % 2147483647
	end
	return Random.new(hash)
end

local function poolDefs(poolKey: string): { ArtifactDef }?
	for key, defs in DigConfig.Artifacts do
		if key == poolKey then
			return defs
		end
	end
	return nil
end

local function filterDefs(pool: { ArtifactDef }, rarity: string?): { ArtifactDef }
	local out: { ArtifactDef } = {}
	for _, def in pool do
		if rarity == nil or def.Rarity == rarity then
			table.insert(out, def)
		end
	end
	return out
end

local function pickDef(rarity: string, biomeId: string, rng: Random): ArtifactDef?
	local biomePool = poolDefs(biomeId)
	if biomePool then
		local hits = filterDefs(biomePool, rarity)
		if #hits > 0 then
			return hits[rng:NextInteger(1, #hits)]
		end
	end

	local anyHits: { ArtifactDef } = {}
	for _, key in poolKeys do
		local pool = poolDefs(key)
		if pool then
			for _, def in filterDefs(pool, rarity) do
				table.insert(anyHits, def)
			end
		end
	end
	if #anyHits > 0 then
		return anyHits[rng:NextInteger(1, #anyHits)]
	end

	if biomePool and #biomePool > 0 then
		return biomePool[rng:NextInteger(1, #biomePool)]
	end

	local all: { ArtifactDef } = {}
	for _, key in poolKeys do
		local pool = poolDefs(key)
		if pool then
			for _, def in pool do
				table.insert(all, def)
			end
		end
	end
	if #all > 0 then
		return all[rng:NextInteger(1, #all)]
	end
	return nil
end

local function rollRarity(rng: Random, biomeIndex: number): string
	local biome = BiomeConfig.Biomes[biomeIndex]
	local window = BiomeConfig.GetRarityWindow(biomeIndex)
	local chances = biome.SpawnChances
	local total = 0
	for _, c in chances do
		total += c
	end
	local roll = rng:NextNumber(0, total)
	local acc = 0
	for i, c in chances do
		acc += c
		if roll <= acc then
			return window[i] or window[#window]
		end
	end
	return window[#window]
end

local function generate(cycle: number): { Entry }
	local commonRng = Random.new(cycle * CYCLE_SEED_PRIME + CYCLE_SEED_OFFSET)
	local serverRng = makeServerRandom()
	local blockCount = GameConfig.Biome.Columns * GameConfig.Biome.Rows
	local entries: { Entry } = {}

	for biomeIndex, biome in BiomeConfig.Biomes do
		local layout = MapLayout.Biomes[biome.Id]
		if layout and layout.Exists == false then
			continue
		end
		local count = commonRng:NextInteger(biome.ArtifactRange[1], biome.ArtifactRange[2])

		local blocks: { number } = {}
		for i = 1, blockCount do
			blocks[i] = i
		end
		for i = blockCount, 2, -1 do
			local j = serverRng:NextInteger(1, i)
			blocks[i], blocks[j] = blocks[j], blocks[i]
		end

		for i = 1, count do
			local rarity = rollRarity(commonRng, biomeIndex)
			local def = pickDef(rarity, biome.Id, commonRng)
			local blockIndex = blocks[i]
			local defSize = "M"
			local defId = "unknown"
			local defName = "Неизвестный артефакт"
			if def then
				defSize = def.Size
				defId = def.Id
				defName = def.Name
			end
			local sizeCells = SpawnConfig.PieceCellsBySize[defSize] or 5
			local rarityCells = SpawnConfig.PieceCellsByRarity[rarity] or 5

			table.insert(entries, {
				Cycle = cycle,
				BiomeIndex = biomeIndex,
				Biome = biome.Name,
				BlockCol = (blockIndex - 1) % GameConfig.Biome.Columns,
				BlockRow = math.floor((blockIndex - 1) / GameConfig.Biome.Columns),
				ArtifactId = defId,
				ArtifactName = defName,
				Rarity = rarity,
				WeightMult = WeightConfig.RollMultiplier(),
				DepthCells = SpawnConfig.DepthCells[rarity] or 4,
				PieceCells = math.max(sizeCells, rarityCells),
			})
		end
	end

	return entries
end

local function announce(entries: { Entry }, cycle: number)
	local remote = SharedEvents:Get("RareAnnounce")
	local sent = 0
	for _, entry in entries do
		local index = table.find(DigConfig.Rarity.Order, entry.Rarity)
		if index and index >= announceThreshold then
			remote:FireAllClients({
				Rarity = entry.Rarity,
				Biome = entry.Biome,
				Cycle = cycle,
			})
			sent += 1
		end
	end
	if sent > 0 then
		print("[Artifacts] Анонсов редких:", sent)
	end
end

local ArtifactSpawner = {}

local inGround: { Entry } = {}
local started = false

function ArtifactSpawner.Get(): { Entry }
	return inGround
end

function ArtifactSpawner.Start()
	if started then
		return
	end
	started = true

	task.spawn(function()
		local cycleFolder = ServerScriptService:WaitForChild("Cycle")
		local phaseChanged = cycleFolder:WaitForChild("CycleService"):WaitForChild("PhaseChanged")
		local runtime = require(cycleFolder:WaitForChild("CycleRuntime"))
		local generatedCycle = -1

		local function regenerate()
			local cycle = runtime.Get().Cycle
			if cycle == 0 or cycle == generatedCycle then
				return
			end
			generatedCycle = cycle
			inGround = generate(cycle)
			announce(inGround, cycle)
			print("[Artifacts] Генерация цикла " .. cycle .. ": скрыто " .. #inGround)
		end

		phaseChanged.Event:Connect(function(phase: any)
			if phase == "Morning" then
				regenerate()
			end
		end)

		for _ = 1, 60 do
			if runtime.Get().Cycle ~= 0 then
				break
			end
			task.wait(0.5)
		end
		if runtime.Get().Cycle == 0 then
			warn("[Artifacts] Цикл не запущен — генерация отложена до первой смены фазы")
		end
		regenerate()
	end)
end

return ArtifactSpawner
