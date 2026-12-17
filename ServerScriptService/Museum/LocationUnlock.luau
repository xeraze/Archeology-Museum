local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local cfg
local SE
local DS
do
	local ok1, mod1 = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("MuseumConfig") end)
	if ok1 and mod1 and mod1:IsA("ModuleScript") then
		print("[LocationUnlock] Found MuseumConfig module:", mod1:GetFullName())
		local s, r = pcall(function() return require(mod1) end)
		if s then cfg = r else warn("[LocationUnlock] require MuseumConfig failed:", r)
			pcall(function()
				warn("[LocationUnlock] MuseumConfig source snippet:\n", string.sub(mod1.Source,1,400))
			end)
		end
	end
	local ok2, mod2 = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("SharedEvents") end)
	if ok2 and mod2 and mod2:IsA("ModuleScript") then
		print("[LocationUnlock] Found SharedEvents module:", mod2:GetFullName())
		local s, r = pcall(function() return require(mod2) end)
		if s then SE = r else warn("[LocationUnlock] require SharedEvents failed:", r) end
	end
	local ok3, mod3 = pcall(function() return SSS:WaitForChild("Digging"):WaitForChild("ArtifactDataStore") end)
	if ok3 and mod3 and mod3:IsA("ModuleScript") then
		print("[LocationUnlock] Found ArtifactDataStore module:", mod3:GetFullName())
		local s, r = pcall(function() return require(mod3) end)
		if s then DS = r else warn("[LocationUnlock] require ArtifactDataStore failed:", r) end
	end
end

if not cfg then
	warn("[LocationUnlock] MuseumConfig missing; using fallback defaults")
	cfg = {
		Locations = {
			{ Id = "egypt", Name = "Египет", Cost = 200, Currency = "Coins", BarrierAttribute = "IsEgyptBarrier" },
			{ Id = "aztec", Name = "Ацтеки", Cost = 1000, Currency = "Coins", BarrierAttribute = "IsAztecBarrier" },
			{ Id = "rome", Name = "Рим", Cost = 4000, Currency = "Coins", BarrierAttribute = "IsRomeBarrier" },
			{ Id = "china", Name = "Китай", Cost = 10000, Currency = "Coins", BarrierAttribute = "IsChinaBarrier" },
			{ Id = "hyperborea", Name = "Гиперборея", Cost = 200, Currency = "Coins", BarrierAttribute = "IsHyperboreaBarrier" },
			{ Id = "atlantis", Name = "Атлантида", Cost = 1000, Currency = "Coins", BarrierAttribute = "IsAtlantisBarrier" },
		},
	}
end

if not SE or not DS then
	warn("[LocationUnlock] Critical modules missing; aborting initialization")
	return
end

SE:Init(RS)

local function findBarrier(loc)
	local locFolder = workspace:FindFirstChild("Locations")
	if not locFolder then return nil end
	for _, desc in locFolder:GetDescendants() do
		if desc:IsA("BasePart") and desc:GetAttribute(loc.BarrierAttribute) then
			return desc
		end
	end
	return nil
end

local function applyBarrierState(loc, unlocked)
	local barrier = findBarrier(loc)
	if barrier then
		barrier.CanCollide = not unlocked
		barrier.Transparency = unlocked and 1 or 0.3
		barrier:SetAttribute("Unlocked", unlocked)
	end
end

local function syncLocations(plr)
	local d = DS:Get(plr)
	if not d then return end
	for _, loc in cfg.Locations do
		local unlocked = d.Locations[loc.Id] == true
		SE:Get("LocationState"):FireClient(plr, {
			LocationId = loc.Id,
			Unlocked = unlocked,
			Cost = loc.Cost,
			Currency = loc.Currency,
		})
	end
end

local RateLimit = require(SSS:WaitForChild("RateLimit"))

SE:Get("PurchaseLocation").OnServerEvent:Connect(function(plr, locationId)
	if not RateLimit.Allow(plr) then return end
	if type(locationId) ~= "string" then return end

	local loc = nil
	for _, l in cfg.Locations do
		if l.Id == locationId then loc = l break end
	end
	if not loc then return end

	local d = DS:Get(plr)
	if not d then return end

	if d.Locations[loc.Id] then return end

	local char = plr.Character
	if not char or not char:FindFirstChild("HumanoidRootPart") then return end

	local barrier = findBarrier(loc)
	if barrier then
		local rel = barrier.CFrame:PointToObjectSpace(char.HumanoidRootPart.Position)
		local half = barrier.Size / 2
		local nearest = Vector3.new(math.clamp(rel.X, -half.X, half.X), math.clamp(rel.Y, -half.Y, half.Y), math.clamp(rel.Z, -half.Z, half.Z))
		if (rel - nearest).Magnitude > 30 then return end
	end

	if loc.Currency == "Coins" then
		if d.Coins < loc.Cost then return end
		d.Coins = d.Coins - loc.Cost
	elseif loc.Currency == "Diamonds" then
		if d.Diamonds < loc.Cost then return end
		d.Diamonds = d.Diamonds - loc.Cost
	else
		return
	end

	DS:UnlockLocation(plr, loc.Id)
	local s, e = pcall(function() DS:SaveAsync(plr) end)
	applyBarrierState(loc, true)
	syncLocations(plr)
	SE:Get("CurrencyUpdate"):FireClient(plr, {Coins = d.Coins, Diamonds = d.Diamonds})
end)

Players.PlayerAdded:Connect(function(plr)
	DS:LoadAsync(plr)
	task.wait(0.5)
	local d = DS:Get(plr)
	if not d then return end
	for _, loc in cfg.Locations do
		local unlocked = d.Locations[loc.Id] == true
		applyBarrierState(loc, unlocked)
	end
	syncLocations(plr)
end)

for _, plr in Players:GetPlayers() do
	task.spawn(function()
		if not DS:Get(plr) then DS:LoadAsync(plr) end
		local d = DS:Get(plr)
		if d then
			for _, loc in cfg.Locations do
				applyBarrierState(loc, d.Locations[loc.Id] == true)
			end
			syncLocations(plr)
		end
	end)
end

print("[LocationUnlock] Loaded")