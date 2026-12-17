local DigConfig = {}

DigConfig.Brush = {
	BaseDamageMin = 1,
	BaseDamageMax = 3,
	TimingBonusDamage = 2,
	Cooldown = 0.5,
	Range = 10,
}

DigConfig.Mound = {
	BaseHealth = 20,
	MaxDamagePerClick = 5,
	RespawnDelay = 45,
	RespawnFadeTime = 3,
}

DigConfig.Timing = {
	HitWindow = 0.55,
	CycleTime = 2.0,
}

DigConfig.Stages = {
	{MinPercent = 0.75, SandScale = 1.00, BoneTransparency = 1.00, RingColor = Color3.fromRGB(50, 255, 50)},
	{MinPercent = 0.50, SandScale = 0.82, BoneTransparency = 0.55, RingColor = Color3.fromRGB(200, 255, 50)},
	{MinPercent = 0.25, SandScale = 0.60, BoneTransparency = 0.15, RingColor = Color3.fromRGB(255, 165, 0)},
	{MinPercent = 0.00, SandScale = 0.40, BoneTransparency = 0.00, RingColor = Color3.fromRGB(255, 50, 50)},
}

DigConfig.Rarity = {
	Order = {
		"Common", "Uncommon", "Rare", "Epic", "Legendary",
		"Mythic", "Divine", "Cosmic", "Secret", "Celestial",
	},
	Chances = {
		Common = 50,
		Rare = 30,
		Epic = 15,
		Legendary = 5,
	},
	ValueMultiplier = {
		Common = 1,
		Rare = 3,
		Epic = 8,
		Legendary = 20,
	},
	DisplayName = {
		Common = "Обычный",
		Uncommon = "Необычный",
		Rare = "Редкий",
		Epic = "Эпический",
		Legendary = "Легендарный",
		Mythic = "Мифический",
		Divine = "Божественный",
		Cosmic = "Космический",
		Secret = "Секретный",
		Celestial = "Небесный",
	},
	Color = {
		Common = Color3.fromRGB(180, 180, 180),
		Uncommon = Color3.fromRGB(110, 220, 120),
		Rare = Color3.fromRGB(80, 160, 255),
		Epic = Color3.fromRGB(180, 80, 255),
		Legendary = Color3.fromRGB(255, 200, 50),
		Mythic = Color3.fromRGB(255, 120, 60),
		Divine = Color3.fromRGB(255, 235, 150),
		Cosmic = Color3.fromRGB(140, 120, 255),
		Secret = Color3.fromRGB(120, 120, 135),
		Celestial = Color3.fromRGB(255, 255, 255),
	},
}

DigConfig.Artifacts = {
	Desert = {
		{Id = "desert_mask", Name = "Египетская маска", Rarity = "Common", Size = "M", BaseWeight = 1.2, BaseCost = 5, RestorationTime = 10, Model = ""},
		{Id = "desert_vase", Name = "Древняя ваза", Rarity = "Common", Size = "M", BaseWeight = 2.5, BaseCost = 6, RestorationTime = 10, Model = ""},
		{Id = "desert_bone", Name = "Окаменелая кость", Rarity = "Rare", Size = "L", BaseWeight = 3.4, BaseCost = 25, RestorationTime = 60, Model = ""},
		{Id = "desert_scarab", Name = "Скарабей", Rarity = "Rare", Size = "S", BaseWeight = 0.35, BaseCost = 22, RestorationTime = 60, Model = ""},
		{Id = "desert_sarcoph", Name = "Мини-саркофаг", Rarity = "Epic", Size = "XL", BaseWeight = 12.0, BaseCost = 110, RestorationTime = 600, Model = ""},
		{Id = "desert_fossil", Name = "Скелет ящера", Rarity = "Epic", Size = "XL", BaseWeight = 18.5, BaseCost = 120, RestorationTime = 600, Model = ""},
		{Id = "desert_idol", Name = "Золотой идол", Rarity = "Legendary", Size = "M", BaseWeight = 4.2, BaseCost = 520, RestorationTime = 3600, Model = ""},
		{Id = "desert_egg", Name = "Окаменелое яйцо", Rarity = "Legendary", Size = "S", BaseWeight = 0.9, BaseCost = 480, RestorationTime = 3600, Model = ""},
	},
}

-- Пулы артефактов по биомам (ключ = BiomeConfig.Biomes[i].Id).
-- Названия, размеры, вес и цены — заглушки до наполнения геймдизайнером.
do
	local Economy = require(script.Parent:WaitForChild("EconomyConfig"))
	local order = DigConfig.Rarity.Order
	local sizes = {"M", "S", "L", "XL", "M"}
	local sizeWeight = {S = 0.5, M = 2.0, L = 5.0, XL = 15.0}
	local rarityCost = {5, 12, 30, 80, 200, 500, 1300, 3200, 8000, 20000}
	local pools = {
		egypt = {"Амулет скарабея", "Папирус", "Канопа", "Маска фараона", "Анкх"},
		aztec = {"Нефритовая бусина", "Обсидиановый нож", "Календарный диск", "Золотой жрец", "Кристальный череп"},
		rome = {"Монета денарий", "Бронзовый шлем", "Лавровый венец", "Орёл легиона", "Меч императора"},
		china = {"Нефритовый диск би", "Бронзовый цзунь", "Терракотовый воин", "Императорская печать", "Драконья жемчужина"},
		hyperborea = {"Рунический камень", "Ледяной амулет", "Шлем северных богов", "Звёздный компас", "Сердце вечной зимы"},
		atlantis = {"Кристалл Посейдона", "Трезубец глубин", "Корона Атлантиды", "Жемчужина бездны", "Сердце океана"},
	}
	local biomeOrder = {"egypt", "aztec", "rome", "china", "hyperborea", "atlantis"}
	for biomeIndex, biomeId in biomeOrder do
		local list = {}
		for i, name in pools[biomeId] do
			local rarityIdx = biomeIndex + i - 1
			local rarity = order[rarityIdx]
			if rarity then
				local size = sizes[i]
				table.insert(list, {
					Id = biomeId .. "_" .. string.lower(rarity),
					Name = name,
					Rarity = rarity,
					Size = size,
					BaseWeight = sizeWeight[size],
					BaseCost = math.floor(rarityCost[rarityIdx] * Economy.BiomeIncomeFactor ^ (biomeIndex - 1)),
					RestorationTime = Economy.RestorationTime[rarity],
					Model = "",
				})
			end
		end
		DigConfig.Artifacts[biomeId] = list
	end
end

DigConfig.Restoration = {
	WeightMultCap = 6,
}

DigConfig.Integrity = {
	HitBonus = 0.1,
	MissPenalty = 0.05,
	MinIntegrity = 0.1,
}

function DigConfig.RarityDisplayName(rarity: string): string
	return DigConfig.Rarity.DisplayName[rarity] or rarity
end

function DigConfig.RarityColor(rarity: string): Color3
	return DigConfig.Rarity.Color[rarity] or Color3.fromRGB(255, 210, 90)
end

return DigConfig
