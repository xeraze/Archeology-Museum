--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UpgradeConfig = require(Shared:WaitForChild("UpgradeConfig"))
local ToolConfig = require(Shared:WaitForChild("ToolConfig"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local DS = require(ServerScriptService:WaitForChild("Digging"):WaitForChild("ArtifactDataStore"))
local RateLimit = require(ServerScriptService:WaitForChild("RateLimit"))

local UpgradeService = {}

local started = false
local lastAction: { [number]: number } = {}

local function remote(name: string): RemoteEvent
	return SharedEvents:Get(name) :: RemoteEvent
end

local function reply(plr: Player, ok: boolean, what: string, reason: string?)
	local data = DS:Get(plr)
	if not data then
		return
	end
	remote("UpgradeState"):FireClient(plr, {
		Ok = ok,
		What = what,
		Reason = reason,
		DigTool = data.DigTool.Id,
		DetectorId = data.Detector.Id,
		DetectorLevel = data.Detector.Level,
		TreadmillLevel = data.TreadmillLevel,
		Coins = data.Coins,
		Diamonds = data.Diamonds,
	})
end

local function buyDigTool(plr: Player, id: string)
	local data = DS:Get(plr)
	if not data then
		return
	end
	local target = nil
	local current = nil
	for i, t in ToolConfig.DigTools do
		if t.Id == id then
			target = i
		end
		if t.Id == data.DigTool.Id then
			current = i
		end
	end
	if not target or not current or target ~= current + 1 then
		reply(plr, false, "DigTool", "Order")
		return
	end
	if data.Inventory.Tools[id] then
		reply(plr, false, "DigTool", "Owned")
		return
	end
	local cost = UpgradeConfig.DigTools[id]
	if type(cost) ~= "number" or cost <= 0 then
		reply(plr, false, "DigTool", "Price")
		return
	end
	if not DS:SpendCoins(plr, cost) then
		reply(plr, false, "DigTool", "Money")
		return
	end
	data.DigTool.Id = id
	data.DigTool.Level = target
	data.Inventory.Tools[id] = true
	remote("CurrencyUpdate"):FireClient(plr, { Coins = data.Coins, Diamonds = data.Diamonds })
	reply(plr, true, "DigTool")
	pcall(function()
		DS:SaveAsync(plr)
	end)
	print("[Upgrade] Инструмент куплен:", plr.Name, id)
end

local function buyTreadmill(plr: Player)
	local data = DS:Get(plr)
	if not data then
		return
	end
	local levels = UpgradeConfig.Treadmill.Levels
	local lvl = math.clamp(math.floor(data.TreadmillLevel or 1), 1, #levels)
	local nextRow = levels[lvl + 1]
	if not nextRow then
		reply(plr, false, "Treadmill", "Max")
		return
	end
	if not DS:SpendCoins(plr, nextRow.Cost) then
		reply(plr, false, "Treadmill", "Money")
		return
	end
	data.TreadmillLevel = nextRow.Level
	remote("CurrencyUpdate"):FireClient(plr, { Coins = data.Coins, Diamonds = data.Diamonds })
	reply(plr, true, "Treadmill")
	pcall(function()
		DS:SaveAsync(plr)
	end)
	print("[Upgrade] Беговая дорожка:", plr.Name, "уровень", nextRow.Level)
end

local function buyDetector(plr: Player, id: string)
	local data = DS:Get(plr)
	if not data then
		return
	end
	local target = nil
	for i, t in ToolConfig.Detectors do
		if t.Id == id then
			target = i
		end
	end
	local current = data.Detector.Level or 0
	if not target or target ~= current + 1 then
		reply(plr, false, "Detector", "Order")
		return
	end
	if data.Inventory.Detectors[id] then
		reply(plr, false, "Detector", "Owned")
		return
	end
	local cost = UpgradeConfig.Detectors[id]
	if type(cost) ~= "number" or cost <= 0 then
		reply(plr, false, "Detector", "Price")
		return
	end
	if not DS:SpendCoins(plr, cost) then
		reply(plr, false, "Detector", "Money")
		return
	end
	data.Detector.Id = id
	data.Detector.Level = target
	data.Inventory.Detectors[id] = true
	remote("CurrencyUpdate"):FireClient(plr, { Coins = data.Coins, Diamonds = data.Diamonds })
	reply(plr, true, "Detector")
	pcall(function()
		DS:SaveAsync(plr)
	end)
	print("[Upgrade] Металлоискатель куплен:", plr.Name, id)
end

function UpgradeService.Start()
	if started then
		return
	end
	started = true

	remote("UpgradeRequest").OnServerEvent:Connect(function(plr: Player, what: any, id: any)
		if not RateLimit.Allow(plr) then
			return
		end
		local now = os.clock()
		if now - (lastAction[plr.UserId] or 0) < 0.3 then
			return
		end
		lastAction[plr.UserId] = now
		if what == "DigTool" and type(id) == "string" then
			buyDigTool(plr, id)
		elseif what == "Treadmill" then
			buyTreadmill(plr)
		elseif what == "Detector" and type(id) == "string" then
			buyDetector(plr, id)
		end
	end)

	local function push(plr: Player)
		task.spawn(function()
			if not DS:Get(plr) then
				DS:LoadAsync(plr)
			end
			reply(plr, true, "Init")
		end)
	end
	Players.PlayerAdded:Connect(push)
	for _, p in Players:GetPlayers() do
		push(p)
	end

	Players.PlayerRemoving:Connect(function(plr: Player)
		lastAction[plr.UserId] = nil
	end)
end

return UpgradeService
