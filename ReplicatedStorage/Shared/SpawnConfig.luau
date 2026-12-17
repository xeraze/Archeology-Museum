--!strict

type Config = {
	DepthCells: { [string]: number },
	PieceCellsBySize: { [string]: number },
	PieceCellsByRarity: { [string]: number },
	RareAnnounceThreshold: string,
	MaxPerBlock: number,
	Heap: { SizeFactor: number, WeightFactor: number, MaxHeight: number },
	ActivationRadius: number,
	PickupRange: number,
}

local SpawnConfig: Config = {
	DepthCells = {
		Common = 2,
		Uncommon = 3,
		Rare = 4,
		Epic = 5,
		Legendary = 6,
		Mythic = 7,
		Divine = 8,
		Cosmic = 9,
		Secret = 10,
		Celestial = 11,
	},

	PieceCellsBySize = {
		S = 5,
		M = 10,
		L = 20,
		XL = 20,
	},

	PieceCellsByRarity = {
		Common = 5,
		Uncommon = 5,
		Rare = 10,
		Epic = 10,
		Legendary = 20,
		Mythic = 20,
		Divine = 20,
		Cosmic = 20,
		Secret = 20,
		Celestial = 20,
	},

	RareAnnounceThreshold = "Secret",

	MaxPerBlock = 1,

	Heap = {
		SizeFactor = 0.5,
		WeightFactor = 0.5,
		MaxHeight = 12,
	},

	ActivationRadius = 48,
	PickupRange = 14,
}

return SpawnConfig
