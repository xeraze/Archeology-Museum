--!strict

local GameConfig = {
	PlayersPerServer = 6,

	MapLength = 960,

	BiomeBlock = {
		Size = 40,
		CellSize = 2,
		CellsPerSide = 20,
		DepthUnit = 2,
	},

	SafeZone = {
		Width = 160,
		Length = 440,
	},

	Base = {
		Width = 100,
		Length = 60,
		Count = 6,
	},

	Biome = {
		Width = 160,
		Length = 440,
		Columns = 4,
		Rows = 11,
	},
}

return GameConfig
