--!strict

local ZoneConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ZoneConfig"))

local state = {
	Cycle = 0,
	Phase = "Morning",
	PhaseEndsAt = 0,
	Remaining = 0,
}

local CycleRuntime = {}

function CycleRuntime.Get()
	return state
end

function CycleRuntime.Update(cycle: number, phase: string, phaseEndsAt: number, remaining: number)
	state.Cycle = cycle
	state.Phase = phase
	state.PhaseEndsAt = phaseEndsAt
	state.Remaining = remaining
end

function CycleRuntime.GetFrontSpeed(): number
	return ZoneConfig.FrontSpeed
end

return CycleRuntime
