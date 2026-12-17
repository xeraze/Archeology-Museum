local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local digCfg, musCfg, SE, DS, CycleRuntime
do
	local ok, mod = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("DigConfig") end)
	if ok and mod and mod:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod) end)
		if s then digCfg = r else warn("[MuseumServer] require DigConfig failed:", r) end
	else warn("[MuseumServer] DigConfig module missing or invalid") end

	local ok2, mod2 = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("MuseumConfig") end)
	if ok2 and mod2 and mod2:IsA("ModuleScript") then
		print("[MuseumServer] Found MuseumConfig module:", mod2:GetFullName())
		local s, r = pcall(function() return require(mod2) end)
		if s then musCfg = r else warn("[MuseumServer] require MuseumConfig failed:", r)
			pcall(function()
				warn("[MuseumServer] MuseumConfig source snippet:\n", string.sub(mod2.Source,1,400))
			end)
		end
	else warn("[MuseumServer] MuseumConfig module missing or invalid") end

	local ok3, mod3 = pcall(function() return RS:WaitForChild("Shared"):WaitForChild("SharedEvents") end)
	if ok3 and mod3 and mod3:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod3) end)
		if s then SE = r else warn("[MuseumServer] require SharedEvents failed:", r) end
	else warn("[MuseumServer] SharedEvents module missing or invalid") end

	local ok4, mod4 = pcall(function() return SSS:WaitForChild("Digging"):WaitForChild("ArtifactDataStore") end)
	if ok4 and mod4 and mod4:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod4) end)
		if s then DS = r else warn("[MuseumServer] require ArtifactDataStore failed:", r) end
	else warn("[MuseumServer] ArtifactDataStore module missing or invalid") end

	local ok5, mod5 = pcall(function() return SSS:WaitForChild("Cycle"):WaitForChild("CycleRuntime") end)
	if ok5 and mod5 and mod5:IsA("ModuleScript") then
		local s, r = pcall(function() return require(mod5) end)
		if s then CycleRuntime = r else warn("[MuseumServer] require CycleRuntime failed:", r) end
	else warn("[MuseumServer] CycleRuntime module missing or invalid") end
end

if not digCfg then
	digCfg = { Artifacts = {} }
	warn("[MuseumServer] DigConfig missing; using fallback defaults")
end

if not musCfg then
	warn("[MuseumServer] MuseumConfig require failed; using fallback defaults")
	musCfg = {
		Income = { BaseRate = 1, ShelfMultipliers = {1,1.5,2,3}, CollectInterval = 30, CollectCooldown = 0 },
		Pedestals = { StartingSlots = 3, MaxSlots = 12 },
		Locations = {},
		NPC = { SpawnInterval = {10,25}, ViewTime = {5,15}, IncomePerVisit = {10,50}, MaxVisitors = 3 },
		RarityIncomeMultiplier = { Common=1, Rare=2, Epic=4, Legendary=8 },
		IntegrityMultiplier = { Threshold = 0.5, Bonus = 1.5, Penalty = 0.5 },
	}
end

if not SE or not DS then
	warn("[MuseumServer] Critical modules missing; aborting initialization")
	return
end

if not CycleRuntime then
	CycleRuntime = { Get = function() return { Phase = "Morning" } end }
end

SE:Init(RS)

local PedestalMap = require(SSS:WaitForChild("Museum"):WaitForChild("PedestalMap"))

local function getArtifactName(artId)
	for biome, arts in digCfg.Artifacts do
		for _, a in arts do
			if a.Id == artId then return a.Name end
		end
	end
	return "???"
end

local function sendMuseumState(plr)
	local d = DS:Get(plr)
	if not d then return end
	local pedestals = {}
	for i, ped in d.Museum.Pedestals do
		local entry = {Index = i, ArtifactIndex = ped.ArtifactIndex, State = ped.State}
		local pos = PedestalMap.GetSlotPosition(plr, i)
		if pos then entry.Position = pos end
		if ped.RestProgress then entry.RestProgress = ped.RestProgress end
		if ped.RestNeeded then entry.RestNeeded = ped.RestNeeded end
		if ped.ArtifactIndex then
			local art = d.Artifacts[ped.ArtifactIndex]
			if art then
				entry.ArtifactName = getArtifactName(art.Id)
				entry.Rarity = art.Rarity
				entry.Integrity = art.Integrity
				entry.ArtifactState = art.State
			end
		end
		table.insert(pedestals, entry)
	end
	local artifacts = {}
	for i, art in d.Artifacts do
		table.insert(artifacts, {
			Index = i,
			Id = art.Id,
			Name = getArtifactName(art.Id),
			Rarity = art.Rarity,
			Integrity = art.Integrity,
			State = art.State,
			WeightMult = art.WeightMult,
			BiomeIndex = art.BiomeIndex,
		})
	end
	SE:Get("MuseumState"):FireClient(plr, {
		Pedestals = pedestals,
		Income = DS:GetMuseumIncome(plr),
		Level = d.Museum.Level,
		Artifacts = artifacts,
	})
end

local RateLimit = require(SSS:WaitForChild("RateLimit"))

SE:Get("MuseumPlace").OnServerEvent:Connect(function(plr, pedIndex, artIndex)
	if not RateLimit.Allow(plr) then return end
	if type(pedIndex) ~= "number" or type(artIndex) ~= "number" then return end

	local d = DS:Get(plr)
	if not d then return end

	local ok, err = DS:PlaceArtifactOnPedestal(plr, pedIndex, artIndex)
	if not ok then return end

	pcall(function() DS:SaveAsync(plr) end)
	task.delay(0.2, function()
		sendMuseumState(plr)
	end)
end)

SE:Get("MuseumRemove").OnServerEvent:Connect(function(plr, pedIndex)
	if not RateLimit.Allow(plr) then return end
	if type(pedIndex) ~= "number" then return end

	local d = DS:Get(plr)
	if not d then return end

	local ok = DS:RemoveArtifactFromPedestal(plr, pedIndex)
	if ok then
		local s, e = pcall(function() DS:SaveAsync(plr) end)
		sendMuseumState(plr)
	end
end)

SE:Get("MuseumIncome").OnServerEvent:Connect(function(plr)
	if not RateLimit.Allow(plr) then return end
	local d = DS:Get(plr)
	if d then
		SE:Get("CurrencyUpdate"):FireClient(plr, {Coins = d.Coins, Diamonds = d.Diamonds})
	end
	sendMuseumState(plr)
end)

SE:Get("MuseumInteract").OnServerEvent:Connect(function(plr)
	if not RateLimit.Allow(plr) then return end
	local d = DS:Get(plr)
	if d then
		SE:Get("CurrencyUpdate"):FireClient(plr, {Coins = d.Coins, Diamonds = d.Diamonds})
	end
	sendMuseumState(plr)
end)

Players.PlayerAdded:Connect(function(plr)
	DS:LoadAsync(plr)
	DS:InitPedestals(plr, musCfg.Pedestals.StartingSlots)
	task.wait(0.5)
	local d = DS:Get(plr)
	if d then
		SE:Get("CurrencyUpdate"):FireClient(plr, {Coins = d.Coins, Diamonds = d.Diamonds})
		sendMuseumState(plr)
	end
end)

for _, plr in Players:GetPlayers() do
	task.spawn(function()
		if not DS:Get(plr) then DS:LoadAsync(plr) end
		DS:InitPedestals(plr, musCfg.Pedestals.StartingSlots)
		sendMuseumState(plr)
	end)
end

task.spawn(function()
	while true do
		task.wait(1)
		local night = CycleRuntime.Get().Phase == "Night"
		for _, plr in Players:GetPlayers() do
			task.spawn(function()
				local changed = DS:TickMuseum(plr, night)
				local income = DS:AccrueIncome(plr)
				local d = DS:Get(plr)
				if d and income > 0 then
					SE:Get("CurrencyUpdate"):FireClient(plr, {Coins = d.Coins, Diamonds = d.Diamonds})
				end
				if changed then
					sendMuseumState(plr)
				end
			end)
		end
	end
end)

print("[MuseumServer] Loaded")