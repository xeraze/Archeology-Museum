--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CycleConfig = require(Shared:WaitForChild("CycleConfig"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))
local CycleStateEvent = SharedEvents:Get("CycleState")

local runtime = require(script.Parent:WaitForChild("CycleRuntime"))

local PhaseChanged = Instance.new("BindableEvent")
PhaseChanged.Name = "PhaseChanged"
PhaseChanged.Parent = script

local function getPhaseAt(t: number): (string, number, number)
	local cycle = math.floor(t / CycleConfig.Total)
	local inCycle = t - cycle * CycleConfig.Total
	if inCycle < CycleConfig.Morning then
		return "Morning", cycle, cycle * CycleConfig.Total + CycleConfig.Morning
	elseif inCycle < CycleConfig.Morning + CycleConfig.Zone then
		return "Zone", cycle, cycle * CycleConfig.Total + CycleConfig.Morning + CycleConfig.Zone
	else
		return "Night", cycle, cycle * CycleConfig.Total + CycleConfig.Total
	end
end

local function broadcast()
	local now = os.time()
	local phase, cycle, endsAt = getPhaseAt(now)
	runtime.Update(cycle, phase, endsAt, math.max(0, endsAt - now))
	CycleStateEvent:FireAllClients({
		Cycle = cycle,
		Phase = phase,
		PhaseEndsAt = endsAt,
		Remaining = math.max(0, endsAt - now),
	})
	return phase
end

local currentPhase = broadcast()

task.spawn(function()
	while true do
		task.wait(1)
		local phase = broadcast()
		if phase ~= currentPhase then
			currentPhase = phase
			PhaseChanged:Fire(phase)
			print("[Cycle] Фаза:", phase)
		end
	end
end)

print("[Cycle] Сервис цикла запущен. Длина цикла:", CycleConfig.Total, "сек")
