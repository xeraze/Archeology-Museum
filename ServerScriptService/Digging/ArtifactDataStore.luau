--!strict

local DSS = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DataConfig"))
local EconomyConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("EconomyConfig"))

local DS = {}
local NAME = DataConfig.StoreName

local store: DataStore? = nil
do
	local ok, res = pcall(function() return DSS:GetDataStore(NAME) end)
	if ok then
		store = res
	else
		warn("[DataStore] GetDataStore недоступен — временные данные, сессия не сохраняется:", res)
	end
end

local cache: { [number]: any } = {}
local sessions: { [number]: string } = {}
local loading: { [number]: boolean } = {}

local function finishRestoration(d: any, ped: any)
	local art = d.Artifacts[ped.ArtifactIndex or -1]
	if art then
		art.State = "Clean"
		art.Integrity = EconomyConfig.StateMultiplier.Clean
	end
	ped.State = "Exhibition"
	ped.RestProgress = nil
	ped.RestNeeded = nil
end

local function applyOffline(d: any)
	local now = os.time()
	local last = d.LastSeen or 0
	if last > 0 and now > last then
		local rawElapsed = now - last
		local income = (d.IncomePerSec or 0) * math.min(rawElapsed, EconomyConfig.OfflineCapSeconds) * EconomyConfig.OfflineIncomeMultiplier
		if income > 0 then
			d.Coins += income
			print("[DataStore] Офлайн-доход:", math.floor(income), "за", math.min(rawElapsed, EconomyConfig.OfflineCapSeconds), "с")
		end
		if type(d.Museum) == "table" and type(d.Museum.Pedestals) == "table" then
			for _, ped in d.Museum.Pedestals do
				if ped.State == "Restoration" then
					ped.RestProgress = (ped.RestProgress or 0) + rawElapsed
					if ped.RestProgress >= (ped.RestNeeded or 1) then
						finishRestoration(d, ped)
					end
				end
			end
		end
	end
	d.LastSeen = now
end

function DS:LoadAsync(plr: Player)
	local uid = plr.UserId
	if cache[uid] then return cache[uid] end
	if loading[uid] then
		local deadline = os.clock() + DataConfig.LoadAttempts * DataConfig.LoadRetryDelay + 15
		while loading[uid] and os.clock() < deadline do
			task.wait(0.1)
		end
		return cache[uid]
	end
	loading[uid] = true
	local result = self:_LoadRaw(plr, uid)
	if result then
		applyOffline(result)
	end
	loading[uid] = nil
	return result
end

function DS:_LoadRaw(plr: Player, uid: number)
	local key = "player_" .. tostring(uid)
	local myId = HttpService:GenerateGUID(false)

	if not store then
		local d = self:_Def()
		cache[uid] = d
		return d
	end

	local ignoreLock = DataConfig.IgnoreSessionLockInStudio and RunService:IsStudio()
	local refused = false
	local apiDown = false

	for attempt = 1, DataConfig.LoadAttempts do
		local s = store
		if not s then break end
		local ok, res = pcall(s.UpdateAsync, s, key, function(old: any)
			local data: any
			if old then
				local sess = old._Session
				if type(sess) == "table" and sess.Id ~= nil and not ignoreLock and os.time() - (sess.Stamp or 0) < DataConfig.SessionStaleSeconds then
					return nil
				end
				data = old
			else
				data = self:_Def()
			end
			self:_Migrate(data)
			data._Session = { Id = myId, Owner = uid, Stamp = os.time() }
			return data
		end)
		if ok and type(res) == "table" then
			sessions[uid] = myId
			cache[uid] = res
			return res
		end
		if ok and res == nil then
			refused = true
			break
		end
		if not ok then
			local msg = tostring(res)
			if msg:find("ApiAccess", 1, true) or msg:find("StudioAccess", 1, true) then
				apiDown = true
				break
			end
		end
		if attempt < DataConfig.LoadAttempts then task.wait(DataConfig.LoadRetryDelay) end
	end

	if apiDown and DataConfig.StudioFallbackWithoutSave and RunService:IsStudio() then
		warn("[DataStore] API Services недоступны — временные данные без сохранения:", plr.Name)
		store = nil
		local d = self:_Def()
		cache[uid] = d
		return d
	end

	if refused then
		warn("[DataStore] Сессионный лок удерживается, загрузка отклонена:", plr.Name)
		plr:Kick(DataConfig.KickMessageLocked)
	else
		warn("[DataStore] Ошибка загрузки данных:", plr.Name)
		if not RunService:IsStudio() then
			plr:Kick(DataConfig.KickMessageFailed)
		else
			local d = self:_Def()
			cache[uid] = d
			return d
		end
	end
	return nil
end

function DS:SaveAsync(plr: Player)
	local uid = plr.UserId
	local d = cache[uid]
	local myId = sessions[uid]
	if not d or not store or not myId then return false end
	local key = "player_" .. tostring(uid)
	for attempt = 1, DataConfig.SaveAttempts do
		local s = store
		if not s then return false end
		local ok, res = pcall(s.UpdateAsync, s, key, function(old: any)
			if old then
				local sess = old._Session
				if type(sess) == "table" and sess.Id ~= nil and sess.Id ~= myId and os.time() - (sess.Stamp or 0) < DataConfig.SessionStaleSeconds then
					return nil
				end
			end
			d._Session = { Id = myId, Owner = uid, Stamp = os.time() }
			return d
		end)
		if ok then
			return res ~= nil
		end
		if attempt < DataConfig.SaveAttempts then task.wait(DataConfig.SaveRetryDelay) end
	end
	warn("[DataStore] Ошибка сохранения данных:", plr.Name)
	return false
end

function DS:ReleaseAsync(plr: Player)
	local uid = plr.UserId
	local myId = sessions[uid]
	if not store or not myId then return end
	local key = "player_" .. tostring(uid)
	local s = store
	if not s then return end
	pcall(s.UpdateAsync, s, key, function(old: any)
		if old then
			local sess = old._Session
			if type(sess) == "table" and sess.Id == myId then
				old._Session = nil
			end
		end
		return old
	end)
end

function DS:OnLeave(plr: Player)
	local d = cache[plr.UserId]
	if d then
		d.LastSeen = os.time()
		d.IncomePerSec = self:GetMuseumIncome(plr)
		self:SaveAsync(plr)
	end
	self:ReleaseAsync(plr)
	self:ClearCache(plr)
end

function DS:Get(plr: Player)
	return cache[plr.UserId]
end

function DS:AddArtifact(plr: Player, art: any)
	local d = cache[plr.UserId]
	if not d then
		print("[DataStore] AddArtifact: нет данных для", plr.Name)
		return -1
	end
	local state: string = if art.State == "Clean" then "Clean" else "Shell"
	local entry: any = {
		Id = art.Id,
		Rarity = art.Rarity,
		State = state,
		Integrity = EconomyConfig.StateMultiplier[state] or 0.5,
		Timestamp = os.time(),
	}
	if type(art.WeightMult) == "number" then entry.WeightMult = art.WeightMult end
	if type(art.Biome) == "string" then entry.Biome = art.Biome end
	if type(art.BiomeIndex) == "number" then entry.BiomeIndex = art.BiomeIndex end
	table.insert(d.Artifacts, entry)
	print("[DataStore] AddArtifact: добавлен", art.Id, "состояние", state, "| Всего:", #d.Artifacts)
	return #d.Artifacts
end

function DS:GetAvailableArtifacts(plr: Player)
	local d = cache[plr.UserId]
	if not d then return {} end
	local disp = {}
	for _, p in d.Museum.Pedestals do
		if p.ArtifactIndex then disp[p.ArtifactIndex] = true end
	end
	local avail = {}
	for i in d.Artifacts do
		if not disp[i] then table.insert(avail, i) end
	end
	return avail
end

function DS:GetCoins(plr: Player)
	local d = cache[plr.UserId]
	return d and d.Coins or 0
end

function DS:GetDiamonds(plr: Player)
	local d = cache[plr.UserId]
	return d and d.Diamonds or 0
end

function DS:AddCoins(plr: Player, amt: number)
	local d = cache[plr.UserId]
	if not d then return false end
	d.Coins = d.Coins + math.max(0, amt)
	return true
end

function DS:SpendCoins(plr: Player, amt: number)
	local d = cache[plr.UserId]
	if not d or d.Coins < amt then return false end
	d.Coins = d.Coins - amt
	return true
end

function DS:AddDiamonds(plr: Player, amt: number)
	local d = cache[plr.UserId]
	if not d then return false end
	d.Diamonds = d.Diamonds + math.max(0, amt)
	return true
end

function DS:SpendDiamonds(plr: Player, amt: number)
	local d = cache[plr.UserId]
	if not d or d.Diamonds < amt then return false end
	d.Diamonds = d.Diamonds - amt
	return true
end

function DS:IsLocationUnlocked(plr: Player, loc: string)
	local d = cache[plr.UserId]
	return d and d.Locations[loc] == true
end

function DS:UnlockLocation(plr: Player, loc: string)
	local d = cache[plr.UserId]
	if d then d.Locations[loc] = true end
end

function DS:ClearCache(plr: Player)
	cache[plr.UserId] = nil
	sessions[plr.UserId] = nil
end

function DS:GetPedestals(plr: Player)
	local d = cache[plr.UserId]
	if not d then return {} end
	return d.Museum.Pedestals
end

function DS:PlaceArtifactOnPedestal(plr: Player, pedIndex: number, artIndex: number)
	local d = cache[plr.UserId]
	if not d then return false, "no data" end
	if pedIndex < 1 or pedIndex > #d.Museum.Pedestals then return false, "bad pedestal" end
	if d.Museum.Pedestals[pedIndex].ArtifactIndex then return false, "occupied" end
	if artIndex < 1 or artIndex > #d.Artifacts then
		print("[DataStore] Попытка выставить артефакт #" .. artIndex .. ", но их всего " .. #d.Artifacts)
		return false, "bad artifact"
	end
	for i, p in d.Museum.Pedestals do
		if i ~= pedIndex and p.ArtifactIndex == artIndex then
			return false, "already placed"
		end
	end
	d.Museum.Pedestals[pedIndex].ArtifactIndex = artIndex
	local ped = d.Museum.Pedestals[pedIndex]
	local art = d.Artifacts[artIndex]
	ped.State = nil
	ped.RestProgress = nil
	ped.RestNeeded = nil
	if art and art.State ~= "Clean" then
		ped.State = "Restoration"
		ped.RestProgress = 0
		ped.RestNeeded = (EconomyConfig.RestorationTime[art.Rarity] or 10) * (if type(art.WeightMult) == "number" then art.WeightMult else 1)
	else
		ped.State = "Exhibition"
	end
	print("[DataStore] Артефакт #" .. artIndex .. " выставлен на пьедестал #" .. pedIndex, "состояние", ped.State)
	return true
end

function DS:RemoveArtifactFromPedestal(plr: Player, pedIndex: number)
	local d = cache[plr.UserId]
	if not d then return false end
	if pedIndex < 1 or pedIndex > #d.Museum.Pedestals then return false end
	local ped = d.Museum.Pedestals[pedIndex]
	ped.ArtifactIndex = nil
	ped.State = nil
	ped.RestProgress = nil
	ped.RestNeeded = nil
	return true
end

function DS:UnlockPedestalSlot(plr: Player)
	local d = cache[plr.UserId]
	if not d then return false, "no data" end
	local cur = #d.Museum.Pedestals
	local cfg = require(game.ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MuseumConfig"))
	if cur >= cfg.Pedestals.MaxSlots then return false, "max reached" end
	local cost = cfg.Pedestals.UnlockCost[cur]
	if not cost then return false, "no cost" end
	if d.Coins < cost then return false, "not enough coins" end
	d.Coins = d.Coins - cost
	table.insert(d.Museum.Pedestals, {})
	return true, cost
end

function DS:InitPedestals(plr: Player, count: number)
	local d = cache[plr.UserId]
	if not d then return end
	while #d.Museum.Pedestals < count do
		table.insert(d.Museum.Pedestals, {})
	end
end

function DS:GetMuseumIncome(plr: Player)
	local d = cache[plr.UserId]
	if not d then return 0 end
	local total = 0
	local musCfg = require(game.ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MuseumConfig"))
	local shelfMults = musCfg.Income.ShelfMultipliers
	for i, ped in d.Museum.Pedestals do
		if ped.ArtifactIndex and ped.State == "Exhibition" then
			local art = d.Artifacts[ped.ArtifactIndex]
			if art then
				local biomeIndex = if type(art.BiomeIndex) == "number" then art.BiomeIndex else 1
				local weightMult = if type(art.WeightMult) == "number" then art.WeightMult else 1
				local state: string = if art.State == "Clean" then "Clean" else "Shell"
				local shelfLevel = d.Museum.ShelfLevels[i] or 1
				local shelfMult = shelfMults[math.min(shelfLevel, #shelfMults)] or 1
				total += EconomyConfig.GetIncomePerSec(biomeIndex, art.Rarity) * weightMult * EconomyConfig.StateMultiplier[state] * shelfMult
			end
		end
	end
	return total
end

function DS:CollectMuseumIncome(plr: Player)
	local income = self:GetMuseumIncome(plr)
	if income <= 0 then return 0 end
	self:AddCoins(plr, income)
	return income
end

local function unlinkArtifact(d: any, artIndex: number)
	for _, p in d.Museum.Pedestals do
		if p.ArtifactIndex == artIndex then
			p.ArtifactIndex = nil
			p.State = nil
			p.RestProgress = nil
			p.RestNeeded = nil
		elseif p.ArtifactIndex and p.ArtifactIndex > artIndex then
			p.ArtifactIndex -= 1
		end
	end
end

function DS:GetArtifactPrice(plr: Player, artIndex: number)
	local d = cache[plr.UserId]
	if not d then return nil, "no data" end
	local art = d.Artifacts[artIndex]
	if not art then return nil, "not found" end
	for _, p in d.Museum.Pedestals do
		if p.ArtifactIndex == artIndex then
			return nil, "placed"
		end
	end
	local biomeIndex = if type(art.BiomeIndex) == "number" then art.BiomeIndex else 1
	local weightMult = if type(art.WeightMult) == "number" then art.WeightMult else 1
	local state: string = if art.State == "Clean" then "Clean" else "Shell"
	local income = EconomyConfig.GetIncomePerSec(biomeIndex, art.Rarity)
	return income * EconomyConfig.SellSeconds * weightMult * EconomyConfig.StateMultiplier[state]
end

function DS:SellArtifact(plr: Player, artIndex: number)
	local price, err = self:GetArtifactPrice(plr, artIndex)
	if not price then return nil, err end
	local d = cache[plr.UserId]
	if not d then return nil, "no data" end
	table.remove(d.Artifacts, artIndex)
	unlinkArtifact(d, artIndex)
	d.Coins += price
	return price
end

function DS:SellAllArtifacts(plr: Player)
	local d = cache[plr.UserId]
	if not d then return 0, 0 end
	local gained = 0
	local count = 0
	for i = #d.Artifacts, 1, -1 do
		local price = self:GetArtifactPrice(plr, i)
		if price then
			table.remove(d.Artifacts, i)
			unlinkArtifact(d, i)
			gained += price
			count += 1
		end
	end
	d.Coins += gained
	return gained, count
end

function DS:AppraiseAllArtifacts(plr: Player)
	local d = cache[plr.UserId]
	if not d then return 0, 0 end
	local total = 0
	local count = 0
	for i in d.Artifacts do
		local price = self:GetArtifactPrice(plr, i)
		if price then
			total += price
			count += 1
		end
	end
	return total, count
end

function DS:TickMuseum(plr: Player, night: boolean): boolean
	local d = cache[plr.UserId]
	if not d then return false end
	local speed = if night then EconomyConfig.NightRestorationMultiplier else 1
	local changed = false
	for i, ped in d.Museum.Pedestals do
		if ped.State == "Restoration" then
			ped.RestProgress = (ped.RestProgress or 0) + speed
			if ped.RestProgress >= (ped.RestNeeded or 1) then
				finishRestoration(d, ped)
				changed = true
				print("[DataStore] Реставрация завершена, пьедестал #" .. i)
			end
		end
	end
	return changed
end

function DS:AccrueIncome(plr: Player): number
	local d = cache[plr.UserId]
	if not d then return 0 end
	local income = self:GetMuseumIncome(plr)
	if income > 0 then
		d.Coins += income
	end
	return income
end

function DS:GetBrushLevel(plr: Player)
	local d = cache[plr.UserId]
	return d and d.BrushLevel or 1
end

function DS:SetBrushLevel(plr: Player, lvl: number)
	local d = cache[plr.UserId]
	if d then d.BrushLevel = math.max(1, math.floor(lvl)) end
end

function DS:GetMuseumLevel(plr: Player)
	local d = cache[plr.UserId]
	return d and d.Museum and d.Museum.Level or 1
end

function DS:SetMuseumLevel(plr: Player, lvl: number)
	local d = cache[plr.UserId]
	if d and d.Museum then d.Museum.Level = math.max(1, math.floor(lvl)) end
end

function DS:GetShelfLevel(plr: Player, pedIndex: number)
	local d = cache[plr.UserId]
	if not d then return 1 end
	return d.Museum.ShelfLevels[pedIndex] or 1
end

function DS:SetShelfLevel(plr: Player, pedIndex: number, lvl: number)
	local d = cache[plr.UserId]
	if d and d.Museum then
		d.Museum.ShelfLevels[pedIndex] = math.max(1, math.floor(lvl))
	end
end

function DS:GetPets(plr: Player)
	local d = cache[plr.UserId]
	return d and d.Pets or {}
end

function DS:AddPet(plr: Player, petData: any)
	local d = cache[plr.UserId]
	if not d then return false end
	table.insert(d.Pets, {
		Id = petData.Id,
		Name = petData.Name,
		Rarity = petData.Rarity,
		Timestamp = os.time(),
	})
	return #d.Pets
end

function DS:GetPotions(plr: Player)
	local d = cache[plr.UserId]
	return d and d.Potions or {}
end

function DS:AddPotion(plr: Player, potionData: any)
	local d = cache[plr.UserId]
	if not d then return false end
	table.insert(d.Potions, {
		Id = potionData.Id,
		Name = potionData.Name,
		Count = potionData.Count or 1,
	})
	return #d.Potions
end

function DS:UsePotion(plr: Player, index: number)
	local d = cache[plr.UserId]
	if not d then return false end
	local p = d.Potions[index]
	if not p or p.Count <= 0 then return false end
	p.Count = p.Count - 1
	if p.Count <= 0 then table.remove(d.Potions, index) end
	return true
end

function DS:GetBoosts(plr: Player)
	local d = cache[plr.UserId]
	return d and d.Boosts or {}
end

function DS:AddBoost(plr: Player, boostData: any)
	local d = cache[plr.UserId]
	if not d then return false end
	table.insert(d.Boosts, {
		Id = boostData.Id,
		Name = boostData.Name,
		Duration = boostData.Duration,
		StartTime = os.time(),
	})
	return #d.Boosts
end

function DS:RemoveExpiredBoosts(plr: Player)
	local d = cache[plr.UserId]
	if not d then return end
	local now = os.time()
	for i = #d.Boosts, 1, -1 do
		local b = d.Boosts[i]
		if b.StartTime + b.Duration <= now then
			table.remove(d.Boosts, i)
		end
	end
end

function DS:RemoveExpiredBuffs(plr: Player)
	local d = cache[plr.UserId]
	if not d then return end
	local now = os.time()
	for i = #d.Buffs, 1, -1 do
		local b = d.Buffs[i]
		if b.EndsAtUTC <= now then
			table.remove(d.Buffs, i)
		end
	end
end

function DS:_Def(): any
	return {
		Coins = 0, Diamonds = 0, Artifacts = {},
		Museum = { Pedestals = {}, Level = 1, ShelfLevels = {} },
		Locations = {},
		Pets = {}, Potions = {}, Boosts = {}, BrushLevel = 1,

		SpeedStat = 0,
		TreadmillLevel = 1,
		DigTool = { Id = "hand", Level = 1 },
		Detector = { Id = "none", Level = 0 },
		BaseLevel = 1,
		LastSeen = 0,
		IncomePerSec = 0,
		Inventory = { Tools = {}, Detectors = {}, Trails = {}, Items = {} },
		Buffs = {},
	}
end

function DS:_Migrate(d: any)
	local def = self:_Def()
	for k, v in def do
		if d[k] == nil then d[k] = v end
	end
	if type(d.Artifacts) ~= "table" then d.Artifacts = {} end
	if type(d.Museum) ~= "table" then d.Museum = def.Museum end
	if type(d.Museum.Pedestals) ~= "table" then d.Museum.Pedestals = {} end
	if type(d.Museum.ShelfLevels) ~= "table" then d.Museum.ShelfLevels = {} end
	if type(d.Locations) ~= "table" then d.Locations = def.Locations end
	if type(d.Pets) ~= "table" then d.Pets = {} end
	if type(d.Potions) ~= "table" then d.Potions = {} end
	if type(d.Boosts) ~= "table" then d.Boosts = {} end
	if type(d.Buffs) ~= "table" then d.Buffs = {} end
	if type(d.Inventory) ~= "table" then d.Inventory = def.Inventory end
	if type(d.Inventory.Tools) ~= "table" then d.Inventory.Tools = {} end
	if type(d.Inventory.Detectors) ~= "table" then d.Inventory.Detectors = {} end
	if type(d.Inventory.Trails) ~= "table" then d.Inventory.Trails = {} end
	if type(d.Inventory.Items) ~= "table" then d.Inventory.Items = {} end
	if type(d.BrushLevel) ~= "number" then d.BrushLevel = 1 end
	if type(d.SpeedStat) ~= "number" then d.SpeedStat = 0 end
	if type(d.TreadmillLevel) ~= "number" or d.TreadmillLevel < 1 then d.TreadmillLevel = 1 end
	if type(d.DigTool) ~= "table" then d.DigTool = def.DigTool end
	if type(d.Detector) ~= "table" then d.Detector = def.Detector end
	if type(d.BaseLevel) ~= "number" then d.BaseLevel = 1 end
	if type(d.LastSeen) ~= "number" then d.LastSeen = 0 end
	if type(d.IncomePerSec) ~= "number" then d.IncomePerSec = 0 end
	for _, art in d.Artifacts do
		if art.State ~= "Clean" and art.State ~= "Shell" then
			art.State = if (art.Integrity or 1) >= 1 then "Clean" else "Shell"
		end
		art.Integrity = EconomyConfig.StateMultiplier[art.State] or 1
	end
	for _, ped in d.Museum.Pedestals do
		if ped.ArtifactIndex then
			local art = d.Artifacts[ped.ArtifactIndex]
			if not art then
				ped.ArtifactIndex = nil
				ped.State = nil
				ped.RestProgress = nil
				ped.RestNeeded = nil
			elseif ped.State ~= "Restoration" and ped.State ~= "Exhibition" then
				if art.State == "Clean" then
					ped.State = "Exhibition"
				else
					ped.State = "Restoration"
					ped.RestProgress = 0
					ped.RestNeeded = (EconomyConfig.RestorationTime[art.Rarity] or 10) * (if type(art.WeightMult) == "number" then art.WeightMult else 1)
				end
			end
		elseif ped.State ~= nil then
			ped.State = nil
			ped.RestProgress = nil
			ped.RestNeeded = nil
		end
	end
	return d
end

function DS:StartAutoSave(interval: number?)
	local period = interval or DataConfig.AutoSaveInterval
	task.spawn(function()
		while true do
			task.wait(period)
			for _, p in Players:GetPlayers() do
				task.spawn(function()
					local d = cache[p.UserId]
					if d then
						d.LastSeen = os.time()
						d.IncomePerSec = self:GetMuseumIncome(p)
					end
					self:SaveAsync(p)
				end)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(30)
			local s = store
			if not s then continue end
			for uid, myId in sessions do
				if cache[uid] then
					pcall(s.UpdateAsync, s, "player_" .. tostring(uid), function(old: any)
						if old then
							local sess = old._Session
							if type(sess) == "table" and sess.Id == myId then
								sess.Stamp = os.time()
								return old
							end
						end
						return nil
					end)
				end
			end
		end
	end)
end

Players.PlayerRemoving:Connect(function(plr)
	DS:OnLeave(plr)
end)

game:BindToClose(function()
	for _, p in Players:GetPlayers() do
		task.spawn(function()
			pcall(function() DS:OnLeave(p) end)
		end)
	end
	local deadline = os.clock() + DataConfig.ShutdownSaveTimeout
	while os.clock() < deadline do
		local left = false
		for _, p in Players:GetPlayers() do
			if cache[p.UserId] then
				left = true
				break
			end
		end
		if not left then break end
		task.wait(0.5)
	end
end)

return DS
