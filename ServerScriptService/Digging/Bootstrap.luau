local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local SE = require(RS:WaitForChild("Shared"):WaitForChild("SharedEvents"))
local DataConfig = require(RS:WaitForChild("Shared"):WaitForChild("DataConfig"))

SE:Init(RS)

local Digging = SSS:WaitForChild("Digging")
local Economy = SSS:WaitForChild("Economy")
local Museum = SSS:WaitForChild("Museum")
local Cycle = SSS:WaitForChild("Cycle")

require(Digging:WaitForChild("ArtifactSpawner")).Start()
require(Digging:WaitForChild("MoundService")).Start()
require(Digging:WaitForChild("CarryService")).Start()
require(Digging:WaitForChild("DetectorService")).Start()
require(Digging:WaitForChild("CombatService")).Start()
require(Economy:WaitForChild("SpeedService")).Start()
require(Economy:WaitForChild("UpgradeService")).Start()
require(Museum:WaitForChild("SellService")).Start()
require(Cycle:WaitForChild("ZoneService")).Start()
require(Digging:WaitForChild("ArtifactDataStore")):StartAutoSave(DataConfig.AutoSaveInterval)

print("[Bootstrap] Серверные системы запущены: спавн, кучи, перенос, детектор, бой, скорость, прокачка, продажа, зона, автосейв")
