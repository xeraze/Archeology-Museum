--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

type Handler = (any) -> ()
type Disconnect = () -> ()

local UIBindings = {}

local handlers: { [string]: { Handler } } = {}
local latest: { [string]: any } = {}

local SUBSCRIBE = {
	"CurrencyUpdate",
	"CycleState",
	"CarryState",
	"UpgradeState",
	"MuseumState",
	"SellState",
	"LocationState",
	"RareAnnounce",
	"MuseumNPCVisitors",
	"SpeedState",
}

for _, name in SUBSCRIBE do
	local ev = SharedEvents:Get(name) :: RemoteEvent
	ev.OnClientEvent:Connect(function(state: any)
		latest[name] = state
		local list = handlers[name]
		if list then
			for _, fn in list do
				task.spawn(fn, state)
			end
		end
	end)
end

function UIBindings.Bind(name: string, fn: Handler): Disconnect
	local list = handlers[name]
	if list == nil then
		list = {}
		handlers[name] = list
	end
	table.insert(list, fn)
	local cached = latest[name]
	if cached ~= nil then
		task.spawn(fn, cached)
	end
	return function()
		local idx = table.find(list, fn)
		if idx ~= nil then
			table.remove(list, idx)
		end
	end
end

function UIBindings.Get(name: string): any
	return latest[name]
end

function UIBindings.Sell(action: string, index: number?)
	(SharedEvents:Get("SellRequest") :: RemoteEvent):FireServer(action, index)
end

function UIBindings.BuyUpgrade(what: string, id: string?)
	(SharedEvents:Get("UpgradeRequest") :: RemoteEvent):FireServer(what, id)
end

function UIBindings.Place(pedIndex: number, artIndex: number)
	(SharedEvents:Get("MuseumPlace") :: RemoteEvent):FireServer(pedIndex, artIndex)
end

function UIBindings.Remove(pedIndex: number)
	(SharedEvents:Get("MuseumRemove") :: RemoteEvent):FireServer(pedIndex)
end

function UIBindings.RefreshMuseum()
	(SharedEvents:Get("MuseumIncome") :: RemoteEvent):FireServer()
end

function UIBindings.OpenMuseum()
	(SharedEvents:Get("MuseumInteract") :: RemoteEvent):FireServer()
end

function UIBindings.BuyLocation(locationId: string)
	(SharedEvents:Get("PurchaseLocation") :: RemoteEvent):FireServer(locationId)
end

return UIBindings
