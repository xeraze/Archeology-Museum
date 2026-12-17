--!strict

local DigConfig = require(script.Parent:WaitForChild("DigConfig"))

local function getRarityWindow(biomeIndex: number): {string}
	local order = DigConfig.Rarity.Order
	local window: {string} = {}
	for i = biomeIndex, biomeIndex + 4 do
		local r = order[i]
		if r then
			table.insert(window, r)
		end
	end
	return window
end

local BiomeConfig = {
	RarityWindow = 5,

	Biomes = {
		{ Id = "egypt",       Name = "Египет",      ArtifactRange = { 6, 8 }, SpawnChances = { 40, 25, 18, 11, 6 } },
		{ Id = "aztec",       Name = "Ацтеки",      ArtifactRange = { 6, 7 }, SpawnChances = { 35, 25, 20, 13, 7 } },
		{ Id = "rome",        Name = "Рим",         ArtifactRange = { 5, 7 }, SpawnChances = { 30, 25, 22, 15, 8 } },
		{ Id = "china",       Name = "Китай",       ArtifactRange = { 4, 5 }, SpawnChances = { 25, 25, 25, 15, 10 } },
		{ Id = "hyperborea",  Name = "Гиперборея",  ArtifactRange = { 3, 4 }, SpawnChances = { 20, 25, 25, 20, 10 } },
		{ Id = "atlantis",    Name = "Атлантида",   ArtifactRange = { 2, 3 }, SpawnChances = { 15, 25, 25, 20, 15 } },
	},

	GetRarityWindow = getRarityWindow,
}

return BiomeConfig
