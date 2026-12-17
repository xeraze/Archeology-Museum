local MuseumConfig = {}

MuseumConfig.Income = {
	BaseRate = 1,
	ShelfMultipliers = {1.0, 1.5, 2.0, 3.0},
	CollectInterval = 30,
	CollectCooldown = 0,
}

MuseumConfig.Pedestals = {
	StartingSlots = 3,
	MaxSlots = 12,
	UnlockCost = {500, 1500, 3000, 5000, 8000, 12000, 18000, 25000, 35000},
	UnlockCurrency = "Coins",
}

MuseumConfig.Locations = {
	{
		Id = "egypt",
		Name = "Египет",
		Cost = 200,
		Currency = "Coins",
		BarrierAttribute = "IsEgyptBarrier",
	},
	{
		Id = "aztec",
		Name = "Ацтеки",
		Cost = 1000,
		Currency = "Coins",
		BarrierAttribute = "IsAztecBarrier",
	},
	{
		Id = "rome",
		Name = "Рим",
		Cost = 4000,
		Currency = "Coins",
		BarrierAttribute = "IsRomeBarrier",
	},
	{
		Id = "china",
		Name = "Китай",
		Cost = 10000,
		Currency = "Coins",
		BarrierAttribute = "IsChinaBarrier",
	},
	{
		Id = "hyperborea",
		Name = "Гиперборея",
		Cost = 200,
		Currency = "Coins",
		BarrierAttribute = "IsHyperboreaBarrier",
	},
	{
		Id = "atlantis",
		Name = "Атлантида",
		Cost = 1000,
		Currency = "Coins",
		BarrierAttribute = "IsAtlantisBarrier",
	},
}

MuseumConfig.NPC = {
	SpawnInterval = {10, 25},
	ViewTime = {5, 15},
	IncomePerVisit = {10, 50},
	MaxVisitors = 5,
	SpawnPointName = "NPCSpawn",
}

MuseumConfig.RarityIncomeMultiplier = {
	Common = 1,
	Rare = 2,
	Epic = 4,
	Legendary = 8,
}

MuseumConfig.IntegrityMultiplier = {
	Threshold = 0.5,
	Bonus = 1.5,
	Penalty = 0.5,
}

return MuseumConfig