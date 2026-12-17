--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))
local CycleUIState = require(Shared:WaitForChild("CycleUIState"))

local CycleStateEvent = SharedEvents:Get("CycleState")

local serverNowOffset = 0

CycleStateEvent.OnClientEvent:Connect(function(state)
	CycleUIState.Cycle = state.Cycle
	CycleUIState.Phase = state.Phase
	CycleUIState.PhaseEndsAt = state.PhaseEndsAt
	CycleUIState.Remaining = state.Remaining
	local serverNow = state.PhaseEndsAt - state.Remaining
	serverNowOffset = serverNow - workspace:GetServerTimeNow()
end)

RunService.Heartbeat:Connect(function()
	if CycleUIState.PhaseEndsAt > 0 then
		local serverNow = workspace:GetServerTimeNow() + serverNowOffset
		CycleUIState.Remaining = math.max(0, CycleUIState.PhaseEndsAt - serverNow)
	end
end)
