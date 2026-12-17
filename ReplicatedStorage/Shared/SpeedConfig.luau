--!strict

local minSpeed = 16
local maxSpeed = 40
local statCap = 1_000_000_000
local logCap = math.log10(1 + statCap)

local SpeedConfig = {
	MinSpeed = minSpeed,
	MaxSpeed = maxSpeed,
	StatCap = statCap,

	WeightPenalty = {
		MaxOrders = 2,
	},

	GetSpeed = function(stat: number): number
		local s = math.clamp(stat, 0, statCap)
		local frac = math.min(math.log10(1 + s) / logCap, 1)
		return minSpeed + (maxSpeed - minSpeed) * frac
	end,

	GetEffectiveStat = function(stat: number, penaltyOrders: number): number
		local orders = math.clamp(penaltyOrders, 0, 2)
		return stat / (10 ^ orders)
	end,

	GetPenaltyOrders = function(smoothedWeight: number): number
		if smoothedWeight <= 1 then return 0 end
		return math.clamp(math.log10(smoothedWeight), 0, 2)
	end,
}

return SpeedConfig
