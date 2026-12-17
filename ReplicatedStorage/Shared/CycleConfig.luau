--!strict

local morning = 90
local zone = 30
local night = 30

local CycleConfig = {
	Morning = morning,
	Zone = zone,
	Night = night,
	Total = morning + zone + night,
}

return CycleConfig
