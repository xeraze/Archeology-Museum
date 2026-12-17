--!strict

local minMult = 0.8
local baseMaxMult = 2.0
local maxMult = 100
local smoothingPower = 0.5
local modelScaleCap = 5

local rareRolls = {
	{ Mult = 100, Chance = 0.000001 },
	{ Mult = 20,  Chance = 0.0001 },
	{ Mult = 10,  Chance = 0.001 },
	{ Mult = 5,   Chance = 0.01 },
	{ Mult = 2,   Chance = 0.1 },
}

local function rollMultiplier(): number
	for _, r in rareRolls do
		if math.random() < r.Chance then
			return r.Mult
		end
	end
	return math.random() * (baseMaxMult - minMult) + minMult
end

local WeightConfig = {
	Min = minMult,
	BaseMax = baseMaxMult,
	Max = maxMult,
	SmoothingPower = smoothingPower,
	ModelScaleCap = modelScaleCap,
	RareRolls = rareRolls,

	RollMultiplier = rollMultiplier,

	Smooth = function(weightMult: number): number
		return weightMult ^ smoothingPower
	end,

	ModelScale = function(weightMult: number): number
		return math.min(weightMult ^ (1 / 3), modelScaleCap)
	end,
}

return WeightConfig
