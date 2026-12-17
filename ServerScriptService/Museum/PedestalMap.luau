--!strict

local Players = game:GetService("Players")

local PedestalMap = {}

local bases: { Model } = {}
local ownerBase: { [number]: Model } = {}
local baseOwner: { [Model]: number } = {}
local platformsCache: { [Model]: { BasePart } } = {}
local inited = false

local function init()
	if inited then
		return
	end
	inited = true
	local map = workspace:WaitForChild("Map", 10)
	local safeZone = map and map:WaitForChild("SafeZone", 10)
	if not safeZone then
		warn("[PedestalMap] workspace.Map.SafeZone не найдена")
		return
	end
	for _, child in safeZone:GetChildren() do
		if child:IsA("Model") then
			local pf = child:FindFirstChild("Platforms")
			if pf then
				table.insert(bases, child)
			end
		end
	end
	local spawnLoc = workspace:FindFirstChild("SpawnLocation")
	local spawnPos = spawnLoc and spawnLoc:IsA("BasePart") and spawnLoc.Position or nil
	table.sort(bases, function(a, b)
		local pa = a:GetPivot().Position
		local pb = b:GetPivot().Position
		if spawnPos then
			local da = (Vector3.new(pa.X, 0, pa.Z) - Vector3.new(spawnPos.X, 0, spawnPos.Z)).Magnitude
			local db = (Vector3.new(pb.X, 0, pb.Z) - Vector3.new(spawnPos.X, 0, spawnPos.Z)).Magnitude
			if da ~= db then
				return da < db
			end
		end
		return pa.Z < pb.Z
	end)
	for _, base in bases do
		local list: { BasePart } = {}
		local pf = base:FindFirstChild("Platforms")
		if pf then
			for _, part in pf:GetChildren() do
				if part:IsA("BasePart") then
					table.insert(list, part)
				end
			end
		end
		table.sort(list, function(a, b)
			if a.Position.Z ~= b.Position.Z then
				return a.Position.Z < b.Position.Z
			end
			return a.Position.X < b.Position.X
		end)
		for i, part in list do
			part:SetAttribute("Slot", i)
		end
		platformsCache[base] = list
	end
	print("[PedestalMap] Баз найдено:", #bases)
end

function PedestalMap.Assign(plr: Player): Model?
	init()
	local existing = ownerBase[plr.UserId]
	if existing then
		return existing
	end
	for _, base in bases do
		if baseOwner[base] == nil then
			ownerBase[plr.UserId] = base
			baseOwner[base] = plr.UserId
			print("[PedestalMap] База назначена:", plr.Name, "->", table.find(bases, base))
			return base
		end
	end
	return nil
end

function PedestalMap.Release(plr: Player)
	local base = ownerBase[plr.UserId]
	if base then
		baseOwner[base] = nil
		ownerBase[plr.UserId] = nil
	end
end

function PedestalMap.GetBase(plr: Player): Model?
	return PedestalMap.Assign(plr)
end

function PedestalMap.GetPlatforms(plr: Player): { BasePart }
	local base = PedestalMap.Assign(plr)
	if not base then
		return {}
	end
	return platformsCache[base] or {}
end

function PedestalMap.GetSlotPosition(plr: Player, slot: number): Vector3?
	local list = PedestalMap.GetPlatforms(plr)
	local part = list[slot]
	if part then
		return part.Position
	end
	return nil
end

function PedestalMap.GetPositions(plr: Player, count: number?): { Vector3 }
	local list = PedestalMap.GetPlatforms(plr)
	local out: { Vector3 } = {}
	local n = math.min(count or #list, #list)
	for i = 1, n do
		table.insert(out, list[i].Position)
	end
	return out
end

Players.PlayerAdded:Connect(function(plr: Player)
	PedestalMap.Assign(plr)
end)

Players.PlayerRemoving:Connect(function(plr: Player)
	PedestalMap.Release(plr)
end)

for _, plr in Players:GetPlayers() do
	task.spawn(function()
		PedestalMap.Assign(plr)
	end)
end

return PedestalMap
