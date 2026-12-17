--!strict

local ToolConfig = {}

ToolConfig.DigRange = 16

ToolConfig.DigTools = {
	{ Id = "hand",    Name = "Рука",    Cooldown = 0.8, BlocksPerClick = 1, Hold = false },
	{ Id = "shovel",  Name = "Лопата",  Cooldown = 0.6, BlocksPerClick = 2, Hold = false },
	{ Id = "pickaxe", Name = "Кирка",   Cooldown = 0.5, BlocksPerClick = 3, Hold = false },
	{ Id = "drill",   Name = "Бур",     Cooldown = 0.3, BlocksPerClick = 5, Hold = true },
}

ToolConfig.Detectors = {
	{ Id = "detector_1", Name = "Металлоискатель I",   Radius = 10, Depth = 4 },
	{ Id = "detector_2", Name = "Металлоискатель II",  Radius = 15, Depth = 6 },
	{ Id = "detector_3", Name = "Металлоискатель III", Radius = 20, Depth = 8 },
}

ToolConfig.Bat = {
	Range = 9,
	Cooldown = 1.0,
	Knockback = 85,
	StunSeconds = 1.6,
	MinDot = 0.35,
}

function ToolConfig.GetDigTool(id: string)
	for _, t in ToolConfig.DigTools do
		if t.Id == id then return t end
	end
	return nil
end

function ToolConfig.GetDetector(id: string)
	for _, d in ToolConfig.Detectors do
		if d.Id == id then return d end
	end
	return nil
end

return ToolConfig
