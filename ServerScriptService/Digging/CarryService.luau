--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SpawnConfig = require(Shared:WaitForChild("SpawnConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local Digging = ServerScriptService:WaitForChild("Digging")
local MoundService = require(Digging:WaitForChild("MoundService"))
local DS = require(Digging:WaitForChild("ArtifactDataStore"))
local RateLimit = require(ServerScriptService:WaitForChild("RateLimit"))

type Item = {
	Id: number?,
	Key: string?,
	Position: Vector3,
	Size: number,
	WeightKg: number,
	SmoothWeightKg: number,
	Entry: any,
	Carrier: number?,
}

local CarryService = {}

local held: { [number]: Item } = {}
local ground: { [number]: Item } = {}
local lastAction: { [number]: number } = {}
local nextId = 0
local started = false

local function remote(name: string): RemoteEvent
	return SharedEvents:Get(name) :: RemoteEvent
end

local function broadcast(packet: any)
	remote("CarryState"):FireAllClients(packet)
end

local function rootOf(plr: Player): BasePart?
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function inSafeZone(pos: Vector3): boolean
	return MapLayout.InSafeZone(pos)
end

local function deliver(plr: Player, item: Item)
	local data = DS:Get(plr)
	if not data then
		return
	end
	local entry = item.Entry
	DS:AddArtifact(plr, {
		Id = entry.ArtifactId,
		Rarity = entry.Rarity,
		Integrity = 1,
		WeightMult = entry.WeightMult,
		Biome = entry.Biome,
		BiomeIndex = entry.BiomeIndex,
	})
	held[plr.UserId] = nil
	broadcast({ Type = "Delivered", UserId = plr.UserId, ArtifactId = entry.ArtifactId, Rarity = entry.Rarity })
	broadcast({ Type = "Release", UserId = plr.UserId })
	print("[Carry] Артефакт сдан в сейф-зону:", plr.Name, entry.ArtifactId, "вес", math.floor(item.WeightKg * 1000) / 1000)
end

local function canAct(plr: Player): boolean
	if plr:GetAttribute("Stunned") == true then
		return false
	end
	local now = os.clock()
	if now - (lastAction[plr.UserId] or 0) < 0.3 then
		return false
	end
	lastAction[plr.UserId] = now
	return true
end

local function pickMound(plr: Player, key: string)
	if held[plr.UserId] then
		return
	end
	local info = MoundService.GetArtifactInfo(key)
	if not info then
		return
	end
	local root = rootOf(plr)
	if not root then
		return
	end
	if (info.Position - root.Position).Magnitude > SpawnConfig.PickupRange then
		return
	end
	if not MoundService.MarkTaken(key) then
		return
	end
	local item: Item = {
		Key = key,
		Position = info.Position,
		Size = info.Size,
		WeightKg = info.WeightKg,
		SmoothWeightKg = info.SmoothWeightKg,
		Entry = table.clone(info.Entry),
		Carrier = plr.UserId,
	}
	held[plr.UserId] = item
	broadcast({ Type = "Hold", UserId = plr.UserId, Size = item.Size, WeightKg = item.WeightKg })
	print("[Carry] Подобрано:", plr.Name, key, "вес", math.floor(item.WeightKg * 1000) / 1000)
end

local function pickGround(plr: Player, id: number)
	if held[plr.UserId] then
		return
	end
	local item = ground[id]
	if not item then
		return
	end
	local root = rootOf(plr)
	if not root then
		return
	end
	if (item.Position - root.Position).Magnitude > SpawnConfig.PickupRange then
		return
	end
	ground[id] = nil
	item.Carrier = plr.UserId
	held[plr.UserId] = item
	broadcast({ Type = "RemoveGround", Id = id })
	broadcast({ Type = "Hold", UserId = plr.UserId, Size = item.Size, WeightKg = item.WeightKg })
	print("[Carry] Поднято с земли:", plr.Name, "id", id)
end

local function dropItem(plr: Player, burn: boolean)
	local item = held[plr.UserId]
	if not item then
		return
	end
	local root = rootOf(plr)
	if not root then
		return
	end
	nextId += 1
	local id = nextId
	item.Id = id
	item.Position = root.Position
	item.Carrier = nil
	held[plr.UserId] = nil
	ground[id] = item
	broadcast({ Type = "Release", UserId = plr.UserId })
	broadcast({ Type = "Ground", Id = id, Position = item.Position, Size = item.Size, WeightKg = item.WeightKg })
	if burn then
		task.delay(0.5, function()
			if ground[id] then
				ground[id] = nil
				broadcast({ Type = "RemoveGround", Id = id })
				print("[Zone] Артефакт сгорел в зоне, id", id)
			end
		end)
	end
	print("Положено на землю:", plr.Name, "id", id)
end

local function drop(plr: Player)
	dropItem(plr, false)
end

function CarryService.ForceDrop(plr: Player, burn: boolean?)
	dropItem(plr, burn == true)
end

local function onInteract(plr: Player, action: any, arg: any)
	if not RateLimit.Allow(plr) then
		return
	end
	if not canAct(plr) then
		return
	end
	if action == "PickMound" and type(arg) == "string" then
		pickMound(plr, arg)
	elseif action == "PickGround" and type(arg) == "number" then
		pickGround(plr, math.floor(arg))
	elseif action == "Drop" then
		drop(plr)
	end
end

function CarryService.GetSmoothWeightKg(plr: Player): number
	local item = held[plr.UserId]
	if item then
		return item.SmoothWeightKg
	end
	return 0
end

function CarryService.Start()
	if started then
		return
	end
	started = true

	remote("CarryInteract").OnServerEvent:Connect(onInteract)

	local function sendAll(plr: Player)
		for _, item in held do
			if item.Carrier then
				remote("CarryState"):FireClient(plr, { Type = "Hold", UserId = item.Carrier, Size = item.Size, WeightKg = item.WeightKg })
			end
		end
		for id, item in ground do
			remote("CarryState"):FireClient(plr, { Type = "Ground", Id = id, Position = item.Position, Size = item.Size, WeightKg = item.WeightKg })
		end
	end
	Players.PlayerAdded:Connect(sendAll)
	for _, p in Players:GetPlayers() do
		task.spawn(sendAll, p)
	end

	Players.PlayerRemoving:Connect(function(plr)
		lastAction[plr.UserId] = nil
		if held[plr.UserId] then
			held[plr.UserId] = nil
			broadcast({ Type = "Release", UserId = plr.UserId })
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			for uid, item in held do
				local plr = Players:GetPlayerByUserId(uid)
				if plr then
					local root = rootOf(plr)
					if root and inSafeZone(root.Position) then
						deliver(plr, item)
					end
				end
			end
		end
	end)

	task.spawn(function()
		local cycleFolder = ServerScriptService:WaitForChild("Cycle")
		local phaseChanged = cycleFolder:WaitForChild("CycleService"):WaitForChild("PhaseChanged") :: BindableEvent
		phaseChanged.Event:Connect(function(phase: any)
			if phase ~= "Morning" then
				return
			end
			for uid in held do
				held[uid] = nil
				broadcast({ Type = "Release", UserId = uid })
			end
			for id in ground do
				ground[id] = nil
				broadcast({ Type = "RemoveGround", Id = id })
			end
			print("[Carry] Недонесённые артефакты удалены с началом цикла")
		end)
	end)
end

return CarryService
