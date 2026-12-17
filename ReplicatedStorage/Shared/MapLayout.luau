--!strict

local MapLayout = {
	FloorY = 0,
	BlockSize = 40,
	Columns = 4,
	Rows = 11,

	SafeZone = {
		Center = Vector3.new(-186, 0, 1384),
		Size = Vector3.new(160, 0, 440),
	},

	Biomes = {
		egypt      = { Center = Vector3.new(-26, 0, 1384),  Exists = true },
		aztec      = { Center = Vector3.new(144, 0, 1384),  Exists = true },
		rome       = { Center = Vector3.new(314, 0, 1384),  Exists = true },
		china      = { Center = Vector3.new(484, 0, 1384),  Exists = false },
		hyperborea = { Center = Vector3.new(654, 0, 1384),  Exists = false },
		atlantis   = { Center = Vector3.new(824, 0, 1384),  Exists = false },
	},

	Barriers = {
		{ LocationId = "egypt",      Attribute = "IsEgyptBarrier",      X = -107 },
		{ LocationId = "aztec",      Attribute = "IsAztecBarrier",      X = 59 },
		{ LocationId = "rome",       Attribute = "IsRomeBarrier",       X = 229 },
		{ LocationId = "china",      Attribute = "IsChinaBarrier",      X = 399 },
		{ LocationId = "hyperborea", Attribute = "IsHyperboreaBarrier", X = 569 },
		{ LocationId = "atlantis",   Attribute = "IsAtlantisBarrier",   X = 739 },
	},
}

function MapLayout.GetBiome(biomeId: string)
	return MapLayout.Biomes[biomeId]
end

function MapLayout.InSafeZone(pos: Vector3): boolean
	local zone = MapLayout.SafeZone
	return math.abs(pos.X - zone.Center.X) <= zone.Size.X / 2
		and math.abs(pos.Z - zone.Center.Z) <= zone.Size.Z / 2
end

function MapLayout.GetBlockPosition(biomeId: string, col: number, row: number): Vector3?
	local biome = MapLayout.Biomes[biomeId]
	if not biome then
		return nil
	end
	local midX = (MapLayout.Columns + 1) / 2
	local midZ = (MapLayout.Rows + 1) / 2
	local x = biome.Center.X + (col - midX) * MapLayout.BlockSize
	local z = biome.Center.Z + (row - midZ) * MapLayout.BlockSize
	return Vector3.new(x, MapLayout.FloorY, z)
end

return MapLayout
