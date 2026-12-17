--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LimitsConfig = require(Shared:WaitForChild("LimitsConfig"))

local RateLimit = {}

local hits: { [number]: { number } } = {}
local overSince: { [number]: number } = {}
local mutedUntil: { [number]: number } = {}

local function prune(list: { number }, now: number)
	local cutoff = now - 1
	local i = 1
	while i <= #list do
		if list[i] < cutoff then
			table.remove(list, i)
		else
			i += 1
		end
	end
end

function RateLimit.Allow(plr: Player): boolean
	local uid = plr.UserId
	local now = os.clock()
	local mute = mutedUntil[uid]
	if mute ~= nil then
		if now < mute then
			return false
		end
		mutedUntil[uid] = nil
		hits[uid] = nil
		overSince[uid] = nil
	end
	local list = hits[uid]
	if list == nil then
		list = {}
		hits[uid] = list
	end
	prune(list, now)
	table.insert(list, now)
	if #list > LimitsConfig.RemoteEventsPerSecond then
		local since = overSince[uid]
		if since == nil then
			overSince[uid] = now
			return true
		end
		if now - since >= LimitsConfig.RemoteBurstSeconds then
			mutedUntil[uid] = now + LimitsConfig.RemoteMuteSeconds
			overSince[uid] = nil
			hits[uid] = nil
			warn("[RateLimit] Пакеты проигнорированы на", LimitsConfig.RemoteMuteSeconds, "с:", plr.Name)
			return false
		end
		return true
	end
	overSince[uid] = nil
	return true
end

Players.PlayerRemoving:Connect(function(plr: Player)
	local uid = plr.UserId
	hits[uid] = nil
	overSince[uid] = nil
	mutedUntil[uid] = nil
end)

return RateLimit
