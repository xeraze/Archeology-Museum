local SharedEvents = {}

SharedEvents.Names = {
	"DigRequest",
	"DigState",
	"ArtifactReward",
	"TimingHit",
	"MuseumInteract",
	"CurrencyUpdate",
	"LocationUnlock",
	"MuseumPlace",
	"MuseumRemove",
	"MuseumIncome",
	"MuseumState",
	"PurchaseLocation",
	"LocationState",
	"MuseumNPCVisitors",
	"CycleState",
	"RareAnnounce",
	"MoundSync",
	"DigCell",
	"CarryInteract",
	"CarryState",
	"SpeedState",
	"UpgradeRequest",
	"UpgradeState",
	"DetectorState",
	"CombatRequest",
	"SellRequest",
	"SellState",
}

function SharedEvents:EnsureRemotes(parent)
	for _, name in self.Names do
		if not parent:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = parent
		end
	end
end

function SharedEvents:Init(rs)
	local folder = rs:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = rs
	end
	self:EnsureRemotes(folder)
	self._cache = folder
	return folder
end

function SharedEvents:Get(name)
	if self._cache then
		local hit = self._cache:FindFirstChild(name)
		if hit then return hit end
	end
	local folder = game.ReplicatedStorage:WaitForChild("Remotes", 30)
	if not folder then
		error("[SE] no remotes folder")
	end
	local ev = folder:WaitForChild(name, 30)
	if not ev then
		error("[SE] missing: " .. name)
	end
	return ev
end

return SharedEvents