--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ToolConfig = require(Shared:WaitForChild("ToolConfig"))
local MapLayout = require(Shared:WaitForChild("MapLayout"))
local SharedEvents = require(Shared:WaitForChild("SharedEvents"))

local CarryService = require(ServerScriptService:WaitForChild("Digging"):WaitForChild("CarryService"))
local RateLimit = require(ServerScriptService:WaitForChild("RateLimit"))

local CombatService = {}

local started = false
local lastSwing: { [number]: number } = {}

local function remote(): RemoteEvent
	return SharedEvents:Get("CombatRequest") :: RemoteEvent
end

local function rootOf(plr: Player): BasePart?
	local char = plr.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function stun(plr: Player, seconds: number)
	plr:SetAttribute("Stunned", true)
	plr:SetAttribute("StunnedBy", "Combat")
	task.delay(seconds, function()
		if plr:GetAttribute("StunnedBy") == "Combat" then
			plr:SetAttribute("Stunned", false)
			plr:SetAttribute("StunnedBy", nil)
		end
	end)
end

local function onCombat(plr: Player, targetId: any)
	if not RateLimit.Allow(plr) then
		return
	end
	if type(targetId) ~= "number" then
		return
	end
	if plr:GetAttribute("Stunned") == true then
		return
	end
	local now = os.clock()
	if now - (lastSwing[plr.UserId] or 0) < ToolConfig.Bat.Cooldown then
		return
	end
	local target = Players:GetPlayerByUserId(math.floor(targetId))
	if not target or target == plr then
		return
	end
	local aRoot = rootOf(plr)
	local tRoot = rootOf(target)
	if not aRoot or not tRoot then
		return
	end
	local aPos = aRoot.Position
	local tPos = tRoot.Position
	local delta = tPos - aPos
	local dist = delta.Magnitude
	if dist > ToolConfig.Bat.Range or dist < 0.1 then
		return
	end
	local dir = delta.Unit
	if aRoot.CFrame.LookVector:Dot(dir) < ToolConfig.Bat.MinDot then
		return
	end
	if MapLayout.InSafeZone(aPos) or MapLayout.InSafeZone(tPos) then
		return
	end
	lastSwing[plr.UserId] = now
	tRoot.AssemblyLinearVelocity = Vector3.new(dir.X * ToolConfig.Bat.Knockback, 40, dir.Z * ToolConfig.Bat.Knockback)
	stun(target, ToolConfig.Bat.StunSeconds)
	CarryService.ForceDrop(target, false)
	print("[Combat] Удар:", plr.Name, "->", target.Name)
end

function CombatService.Start()
	if started then
		return
	end
	started = true

	remote().OnServerEvent:Connect(onCombat)

	Players.PlayerRemoving:Connect(function(plr: Player)
		lastSwing[plr.UserId] = nil
	end)
end

return CombatService
