--!strict

local GameConfig = require(script.Parent:WaitForChild("GameConfig"))
local SpeedConfig = require(script.Parent:WaitForChild("SpeedConfig"))
local MapLayout = require(script.Parent:WaitForChild("MapLayout"))

local passTime = 30
local mapLength = GameConfig.MapLength
local frontSpeed = mapLength / passTime
local safeEdgeX = MapLayout.SafeZone.Center.X + MapLayout.SafeZone.Size.X / 2
local startX = safeEdgeX + mapLength

if frontSpeed > SpeedConfig.MaxSpeed then
	warn("[ZoneConfig] Скорость фронтa (" .. frontSpeed .. ") выше максимальной скорости игрока (" .. SpeedConfig.MaxSpeed .. ") — пересмотреть кривую скорости или длину карты")
end

local ZoneConfig = {
	PassTime = passTime,
	MapLength = mapLength,
	FrontSpeed = frontSpeed,
	StartX = startX,
	EndX = safeEdgeX,
	PushToSafeZone = true,

	SafeDistance = function(speed: number): number
		return speed * passTime
	end,

	GetFrontX = function(elapsed: number): number
		return startX - frontSpeed * math.clamp(elapsed, 0, passTime)
	end,
}

return ZoneConfig
