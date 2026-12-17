local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local TweenS = game:GetService("TweenService")

local cfg = require(RS:WaitForChild("Shared"):WaitForChild("DigConfig"))
local SE = require(RS:WaitForChild("Shared"):WaitForChild("SharedEvents"))
local Mound = require(SSS:WaitForChild("Digging"):WaitForChild("SandMound"))
local DS = require(SSS:WaitForChild("Digging"):WaitForChild("ArtifactDataStore"))
local RateLimit = require(SSS:WaitForChild("RateLimit"))

SE:Init(RS)

local mounds = {}
local baselines = {}
local cds = {}

local function reg(mdl)
	if not mounds[mdl] then
		mounds[mdl] = Mound.new(mdl)
		mdl:SetAttribute("Completed", false)

		local dune = mdl:FindFirstChild("Sand Dune")
		if dune and dune:IsA("BasePart") then
			baselines[mdl] = {Size = dune.Size, Position = dune.Position}
		else
			warn("[DigServer] У кургана", mdl.Name, "нет BasePart 'Sand Dune' — этапы раскопки не будут анимироваться")
		end
	end
end

local function scan()
	local sites = workspace:FindFirstChild("DigSites")
	if not sites then
		sites = Instance.new("Folder")
		sites.Name = "DigSites"
		sites.Parent = workspace
	end
	for _, c in sites:GetChildren() do
		if c:IsA("Model") then reg(c) end
	end
	sites.ChildAdded:Connect(function(c)
		if c:IsA("Model") then
			task.wait()
			reg(c)
		end
	end)
end
scan()

local function roll(biome)
	local b = biome or "Desert"
	local arts = cfg.Artifacts[b]
	if not arts or #arts == 0 then return {Id="none",Rarity="Common",Name="???"} end
	
	local r = math.random(1, 100)
	local sum = 0
	local rarity = "Common"
	
	for _, k in ipairs({"Common","Rare","Epic","Legendary"}) do
		sum += (cfg.Rarity.Chances[k] or 0)
		if r <= sum then
			rarity = k
			break
		end
	end
	
	local cand = {}
	for _, a in arts do
		if a.Rarity == rarity then table.insert(cand, a) end
	end
	if #cand == 0 then cand = arts end
	return cand[math.random(1, #cand)]
end

local function fadeTransparency(container, value, time)
	if not container then return end
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	if container:IsA("BasePart") then
		TweenS:Create(container, info, {Transparency = value}):Play()
	else
		for _, part in container:GetDescendants() do
			if part:IsA("BasePart") then TweenS:Create(part, info, {Transparency = value}):Play() end
		end
	end
end

local function pickStage(pct)
	for _, s in cfg.Stages do
		if pct >= s.MinPercent then return s end
	end
	return cfg.Stages[#cfg.Stages]
end

local function applyStage(mdl, pct, dead, time)
	local stage = pickStage(dead and 0 or pct)
	local anim = time or 0.35
	local info = TweenInfo.new(anim, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	local dune = mdl:FindFirstChild("Sand Dune")
	local base = baselines[mdl]
	if dune and dune:IsA("BasePart") and base then
		local newHeight = base.Size.Y * stage.SandScale
		local bottomY = base.Position.Y - base.Size.Y * 0.5
		local newPos = Vector3.new(base.Position.X, bottomY + newHeight * 0.5, base.Position.Z)
		TweenS:Create(dune, info, {
			Size = Vector3.new(base.Size.X, newHeight, base.Size.Z),
			Position = newPos,
		}):Play()
		dune.CanCollide = not dead
	end

	fadeTransparency(mdl:FindFirstChild("Bone"), stage.BoneTransparency, anim)

	local c = mdl:FindFirstChild("Circle") or mdl:FindFirstChild("Indicator")
	if c and c:IsA("BasePart") then
		local sg = c:FindFirstChild("RingGui")
		if sg then
			sg.Enabled = not dead
			local st = sg:FindFirstChild("RingFrame") and sg.RingFrame:FindFirstChild("RingStroke")
			if st then TweenS:Create(st, info, {Color = stage.RingColor}):Play() end
		end
	end
end

SE:Get("DigRequest").OnServerEvent:Connect(function(plr, mdl, perf)
	if not RateLimit.Allow(plr) then
		return
	end
	print("[DigServer] Получен DigRequest от", plr.Name, "Модель:", mdl and mdl.Name or "nil")
	if type(mdl) ~= "userdata" or not mdl:IsA("Model") then 
		print("[DigServer] Отклонено: mdl не Model")
		return 
	end
	local m = mounds[mdl]
	if not m then 
		print("[DigServer] Отклонено: курган не зарегистрирован")
		return 
	end
	
	local now = tick()
	local last = cds[plr.UserId] or 0
	if now - last < cfg.Brush.Cooldown then 
		print("[DigServer] Отклонено: кулдаун")
		return 
	end
	cds[plr.UserId] = now
	
	local char = plr.Character
	if not char or not char:FindFirstChild("HumanoidRootPart") then return end
	local root = mdl:FindFirstChild("Root")
	if not root then return end
	if (char.HumanoidRootPart.Position - root.Position).Magnitude > cfg.Brush.Range then 
		print("[DigServer] Отклонено: слишком далеко")
		return 
	end
	
	if m.State.Completed then 
		print("[DigServer] Отклонено: уже раскопано")
		return 
	end
	if not m.State.Active then m:StartDig(plr) end
	if m.State.Owner ~= plr then 
		print("[DigServer] Отклонено: чужой курган")
		return 
	end
	
	local bDmg = math.random(cfg.Brush.BaseDamageMin, cfg.Brush.BaseDamageMax)
	local tDmg = perf == true and cfg.Brush.TimingBonusDamage or 0
	
	local d, dead = m:TakeDamage(bDmg, tDmg)
	print("[DigServer] Нанесен урон:", d, "Здоровье осталось:", m.State.Health, "Мертв:", dead)

	applyStage(mdl, m:GetHealthPercent(), dead, 0.35)
	
	SE:Get("DigState"):FireClient(plr, {
		Health = m.State.Health,
		MaxHealth = m.State.MaxHealth,
		HealthPercent = m:GetHealthPercent(),
		Damage = d,
		IsDead = dead,
		TotalClicks = m.State.TotalClicks,
	})
	
	if dead then
		local b = mdl:GetAttribute("Biome") or "Desert"
		local art = roll(b)
		local int = m:GetIntegrity()
		
		DS:AddArtifact(plr, {Id = art.Id, Rarity = art.Rarity, Integrity = int})

		local dAfter = DS:Get(plr)
		print("[DigServer] Артефакт добавлен! Всего артефактов:", dAfter and #dAfter.Artifacts or "?")

		SE:Get("ArtifactReward"):FireClient(plr, {
			Id = art.Id,
			Name = art.Name,
			Rarity = art.Rarity,
			Integrity = int,
			TimingHits = m.State.TimingHits,
			TotalClicks = m.State.TotalClicks,
		})

		task.delay(0.3, function()
			local pd = DS:Get(plr)
			if pd then
				local arts = {}
				for i, a in pd.Artifacts do
					local nm = a.Id
					local biome = mdl:GetAttribute("Biome") or "Desert"
					for _, b in ipairs(cfg.Artifacts[biome] or {}) do
						if b.Id == a.Id then nm = b.Name break end
					end
					table.insert(arts, {Index = i, Name = nm, Rarity = a.Rarity, Integrity = a.Integrity})
				end
				SE:Get("MuseumState"):FireClient(plr, {
					Pedestals = pd.Museum.Pedestals,
					Artifacts = arts,
					Income = 0,
					Level = pd.Museum.Level,
				})
			end
		end)
		
		mdl:SetAttribute("Completed", true)
		m:Finish()

		local delaySec = cfg.Mound.RespawnDelay
		print("[DigServer] Курган", mdl.Name, "раскопан, возврат через", delaySec, "сек")

		task.delay(delaySec, function()
			local ok, err = pcall(function()
				m:Reset()
				applyStage(mdl, 1, false, cfg.Mound.RespawnFadeTime)
			end)
			if not ok then
				warn("[DigServer] Ошибка возврата кургана:", err)
			end
			mdl:SetAttribute("Completed", false)
			print("[DigServer] Курган", mdl.Name, "восстановлен")
		end)
	end
end)

Players.PlayerRemoving:Connect(function(p)
	cds[p.UserId] = nil
end)

Players.PlayerAdded:Connect(function(p)
	DS:LoadAsync(p)
	local d = DS:Get(p)
	if d then
		SE:Get("CurrencyUpdate"):FireClient(p, {Coins = d.Coins, Diamonds = d.Diamonds})
	end
end)

for _, p in Players:GetPlayers() do
	task.spawn(function()
		if not DS:Get(p) then DS:LoadAsync(p) end
	end)
end