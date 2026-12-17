--!strict

local UpgradeConfig = {
	DigTools = {
		shovel = 250,
		pickaxe = 1000,
		drill = 5000,
	},

	Detectors = {
		detector_1 = 100,
		detector_2 = 500,
		detector_3 = 2000,
	},

	Treadmill = {
		Levels = {
			{ Level = 1, Cost = 0,     StatPerSec = 1 },
			{ Level = 2, Cost = 500,   StatPerSec = 2 },
			{ Level = 3, Cost = 2000,  StatPerSec = 4 },
			{ Level = 4, Cost = 8000,  StatPerSec = 8 },
			{ Level = 5, Cost = 30000, StatPerSec = 16 },
		},
	},

	Base = {
		StartingPlatforms = 3,
		ExtraPlatformsPerLevel = 1,
		LevelCosts = { 5000, 20000, 75000, 250000 },
	},
}

return UpgradeConfig
