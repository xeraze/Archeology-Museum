--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local DS = require(ServerScriptService:WaitForChild("Digging"):WaitForChild("ArtifactDataStore"))
local RateLimit = require(ServerScriptService:WaitForChild("RateLimit"))

local SellService = {}

local started = false
local lastAction: { [number]: number } = {}

local function remote(name: string): RemoteEvent
	return SharedEvents:Get(name) :: RemoteEvent
end

local function rootPos(plr: Player): Vector3?
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position
	end
	return nil
end

local function reply(plr: Player, action: string, ok: boolean, reason: string?, gain: number?, count: number?)
	local d = DS:Get(plr)
	remote("SellState"):FireClient(plr, {
		Action = action,
		Ok = ok,
		Reason = reason,
		Gain = gain,
		Count = count,
		Coins = d and d.Coins or 0,
		Diamonds = d and d.Diamonds or 0,
	})
end

local function sellOne(plr: Player, artIndex: number)
	local price, err = DS:GetArtifactPrice(plr, artIndex)
	if not price then
		reply(plr, "SellOne", false, err)
		return
	end
	local gained = DS:SellArtifact(plr, artIndex)
	if not gained then
		reply(plr, "SellOne", false, "NotFound")
		return
	end
	remote("CurrencyUpdate"):FireClient(plr, { Coins = DS:GetCoins(plr), Diamonds = DS:GetDiamonds(plr) })
	reply(plr, "SellOne", true, nil, gained, 1)
	pcall(function()
		DS:SaveAsync(plr)
	end)
	print("[Sell] Продан один:", plr.Name, "цена", gained)
end

local function sellAll(plr: Player)
	local gained, count = DS:SellAllArtifacts(plr)
	if count == 0 then
		reply(plr, "SellAll", false, "Empty")
		return
	end
	remote("CurrencyUpdate"):FireClient(plr, { Coins = DS:GetCoins(plr), Diamonds = DS:GetDiamonds(plr) })
	reply(plr, "SellAll", true, nil, gained, count)
	pcall(function()
		DS:SaveAsync(plr)
	end)
	print("[Sell] Продано всего:", plr.Name, count, "шт, сумма", gained)
end

local function appraiseOne(plr: Player, artIndex: number)
	local price, err = DS:GetArtifactPrice(plr, artIndex)
	if not price then
		reply(plr, "AppraiseOne", false, err)
		return
	end
	reply(plr, "AppraiseOne", true, nil, price, 1)
end

local function appraiseAll(plr: Player)
	local total, count = DS:AppraiseAllArtifacts(plr)
	if count == 0 then
		reply(plr, "AppraiseAll", false, "Empty")
		return
	end
	reply(plr, "AppraiseAll", true, nil, total, count)
end

function SellService.Start()
	if started then
		return
	end
	started = true

	remote("SellRequest").OnServerEvent:Connect(function(plr: Player, action: any, index: any)
		if not RateLimit.Allow(plr) then
			return
		end
		local now = os.clock()
		if now - (lastAction[plr.UserId] or 0) < 0.3 then
			return
		end
		lastAction[plr.UserId] = now

		local pos = rootPos(plr)
		if not pos or not MapLayout.InSafeZone(pos) then
			reply(plr, type(action) == "string" and action or "Unknown", false, "TooFar")
			return
		end

		if action == "SellOne" and type(index) == "number" then
			sellOne(plr, math.floor(index))
		elseif action == "SellAll" then
			sellAll(plr)
		elseif action == "AppraiseOne" and type(index) == "number" then
			appraiseOne(plr, math.floor(index))
		elseif action == "AppraiseAll" then
			appraiseAll(plr)
		end
	end)

	Players.PlayerRemoving:Connect(function(plr: Player)
		lastAction[plr.UserId] = nil
	end)
end

return SellService
