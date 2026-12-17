--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SpeedConfig = require(Shared:WaitForChild("SpeedConfig"))
local UpgradeConfig = require(Shared:WaitForChild("UpgradeConfig"))
local BuffConfig = require(Shared:WaitForChild("BuffConfig"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local Digging = ServerScriptService:WaitForChild("Digging")
local DS = require(Digging:WaitForChild("ArtifactDataStore"))
local CarryService = require(Digging:WaitForChild("CarryService"))

local SpeedService = {}

local started = false
local lastSent: { [number]: { Stat: number, Speed: number, Penalty: number } } = {}
local treadmill: BasePart? = nil

local function remote(): RemoteEvent
	return SharedEvents:Get("SpeedState") :: RemoteEvent
end

local function rootOf(plr: Player): BasePart?
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function humanoidOf(plr: Player): Humanoid?
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum
end

local function findTreadmill(): BasePart?
	local container = workspace:FindFirstChild("Museum")
	local part = container and container:FindFirstChild("Treadmill")
	if not part then
		part = workspace:FindFirstChild("Treadmill")
	end
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

local function onTreadmill(pos: Vector3): boolean
	local part = treadmill
	if not part then
		part = findTreadmill()
		treadmill = part
	end
	if not part then
		return false
	end
	local p = part.Position
	local s = part.Size
	return math.abs(pos.X - p.X) <= s.X / 2 + 1
		and math.abs(pos.Z - p.Z) <= s.Z / 2 + 1
		and pos.Y >= p.Y - s.Y / 2 - 4
		and pos.Y <= p.Y + s.Y / 2 + 6
end

local function buffMult(data: any): number
	local now = os.time()
	local mult = 1
	for _, b in data.Buffs do
		if type(b.EndsAtUTC) == "number" and b.EndsAtUTC > now then
			local def = BuffConfig.GetBuff(b.Id)
			if def and def.StatGainMult > mult then
				mult = def.StatGainMult
			end
		end
	end
	return mult
end

local function tickPlayer(plr: Player)
	local data = DS:Get(plr)
	if not data then
		return
	end
	local hum = humanoidOf(plr)
	if not hum then
		return
	end
	local root = rootOf(plr)

	if root and onTreadmill(root.Position) then
		local levels = UpgradeConfig.Treadmill.Levels
		local lvl = math.clamp(math.floor(data.TreadmillLevel or 1), 1, #levels)
		local row = levels[lvl]
		if row then
			local gain = row.StatPerSec * buffMult(data)
			if gain > 0 then
				data.SpeedStat = data.SpeedStat + gain
			end
		end
	end

	local penalty = SpeedConfig.GetPenaltyOrders(CarryService.GetSmoothWeightKg(plr))
	local speed = SpeedConfig.GetSpeed(SpeedConfig.GetEffectiveStat(data.SpeedStat, penalty))
	if plr:GetAttribute("Stunned") == true then
		hum.WalkSpeed = 0
	else
		hum.WalkSpeed = speed
	end

	local stat = data.SpeedStat
	local last = lastSent[plr.UserId]
	if not last or last.Stat ~= stat or last.Speed ~= speed or last.Penalty ~= penalty then
		lastSent[plr.UserId] = { Stat = stat, Speed = speed, Penalty = penalty }
		remote():FireClient(plr, { Stat = stat, Speed = speed, PenaltyOrders = penalty })
	end
end

function SpeedService.Start()
	if started then
		return
	end
	started = true

	Players.PlayerAdded:Connect(function(plr: Player)
		task.delay(0.5, function()
			tickPlayer(plr)
		end)
	end)

	Players.PlayerRemoving:Connect(function(plr: Player)
		lastSent[plr.UserId] = nil
	end)

	for _, p in Players:GetPlayers() do
		task.spawn(function()
			tickPlayer(p)
		end)
	end

	task.spawn(function()
		while true do
			task.wait(1)
			for _, p in Players:GetPlayers() do
				tickPlayer(p)
			end
		end
	end)
end

return SpeedService
