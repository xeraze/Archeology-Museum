local RS = game:GetService("ReplicatedStorage")
local cfg = require(RS:WaitForChild("Shared"):WaitForChild("DigConfig"))

local SandMound = {}
SandMound.__index = SandMound

function SandMound.new(model, hp)
	local self = setmetatable({}, SandMound)
	local max = hp or cfg.Mound.BaseHealth
	self.Model = model
	self.State = {
		Health = max,
		MaxHealth = max,
		Active = false,
		Completed = false,
		Owner = nil,
		TimingHits = 0,
		TotalClicks = 0,
	}
	return self
end

function SandMound:StartDig(player)
	if self.State.Completed then return false end
	if self.State.Active and self.State.Owner ~= player then return false end
	self.State.Active = true
	self.State.Owner = player
	return true
end

function SandMound:TakeDamage(base, bonus)
	if self.State.Completed then return 0, true end
	local dmg = math.clamp(base + bonus, 0, cfg.Mound.MaxDamagePerClick)
	self.State.Health = math.max(0, self.State.Health - dmg)
	self.State.TotalClicks += 1
	if bonus > 0 then self.State.TimingHits += 1 end
	if self.State.Health <= 0 then
		self.State.Completed = true
		self.State.Active = false
		return dmg, true
	end
	return dmg, false
end

function SandMound:Finish()
	self.State.Active = false
	self.State.Owner = nil
end

function SandMound:GetHealthPercent()
	return self.State.Health / self.State.MaxHealth
end

function SandMound:GetIntegrity()
	if self.State.TotalClicks == 0 then return cfg.Integrity.MinIntegrity end
	local rate = self.State.TimingHits / self.State.TotalClicks
	local val = cfg.Integrity.MinIntegrity + rate * (1 - cfg.Integrity.MinIntegrity)
	return math.clamp(val, cfg.Integrity.MinIntegrity, 1)
end

function SandMound:Reset(hp)
	local max = hp or cfg.Mound.BaseHealth
	self.State.Health = max
	self.State.MaxHealth = max
	self.State.Active = false
	self.State.Completed = false
	self.State.Owner = nil
	self.State.TimingHits = 0
	self.State.TotalClicks = 0
end

return SandMound