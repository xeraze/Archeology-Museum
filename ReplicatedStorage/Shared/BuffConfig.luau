--!strict

local BuffConfig = {}

BuffConfig.Buffs = {
	{ Id = "stat_x2", Name = "Стат x2",  Duration = 300, StatGainMult = 2 },
	{ Id = "stat_x4", Name = "Стат x4",  Duration = 300, StatGainMult = 4 },
	{ Id = "stat_x8", Name = "Стат x8",  Duration = 300, StatGainMult = 8 },
}

function BuffConfig.GetBuff(id: string)
	for _, b in BuffConfig.Buffs do
		if b.Id == id then return b end
	end
	return nil
end

return BuffConfig
