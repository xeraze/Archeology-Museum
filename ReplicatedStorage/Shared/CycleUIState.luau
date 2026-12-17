local CycleUIState = {
	Cycle = 0,
	Phase = "Morning",
	PhaseEndsAt = 0,
	Remaining = 0,
}

function CycleUIState.Get()
	return CycleUIState
end

return CycleUIState
