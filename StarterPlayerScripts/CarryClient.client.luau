--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SpawnConfig = require(Shared:WaitForChild("SpawnConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local carryRemote = remotes:WaitForChild("CarryInteract") :: RemoteEvent
local stateRemote = remotes:WaitForChild("CarryState") :: RemoteEvent

local folder = Instance.new("Folder")
folder.Name = "CarryParts"
folder.Parent = workspace

local SHELL_COLOR = Color3.fromRGB(110, 105, 100)

type HeldView = { Part: Part }
type GroundView = { Part: Part, Prompt: ProximityPrompt }

local held: { [number]: HeldView } = {}
local ground: { [number]: GroundView } = {}
local iAmHolding = false

local function makePart(size: number): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(size, size, size)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Material = Enum.Material.Slate
	part.Color = SHELL_COLOR
	part.Parent = folder
	return part
end

local function setHolding(on: boolean)
	if iAmHolding == on then
		return
	end
	iAmHolding = on
	for _, g in ground do
		g.Prompt.Enabled = not on
	end
	if on then
		ContextActionService:BindAction("DropCarried", function(_name: string, inputState: Enum.UserInputState)
			if inputState == Enum.UserInputState.Begin then
				carryRemote:FireServer("Drop")
			end
			return Enum.ContextActionResult.Sink
		end, true, Enum.KeyCode.Z)
		ContextActionService:SetTitle("DropCarried", "Положить")
		ContextActionService:SetPosition("DropCarried", UDim2.new(1, -170, 1, -220))
	else
		ContextActionService:UnbindAction("DropCarried")
	end
end

local function removeHeld(userId: number)
	local v = held[userId]
	if v then
		v.Part:Destroy()
		held[userId] = nil
	end
	if userId == player.UserId then
		setHolding(false)
	end
end

local function removeGround(id: number)
	local v = ground[id]
	if v then
		v.Part:Destroy()
		ground[id] = nil
	end
end

local function addHeld(userId: number, size: number)
	removeHeld(userId)
	local part = makePart(size)
	held[userId] = { Part = part }
	if userId == player.UserId then
		setHolding(true)
	end
end

local function addGround(id: number, pos: Vector3, size: number)
	removeGround(id)
	local part = makePart(size)
	part.Position = pos + Vector3.new(0, size / 2, 0)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Подобрать"
	prompt.MaxActivationDistance = SpawnConfig.PickupRange
	prompt.RequiresLineOfSight = false
	prompt.Enabled = not iAmHolding
	prompt.Parent = part
	prompt.Triggered:Connect(function()
		carryRemote:FireServer("PickGround", id)
	end)
	ground[id] = { Part = part, Prompt = prompt }
end

stateRemote.OnClientEvent:Connect(function(p: any)
	if type(p) ~= "table" then
		return
	end
	if p.Type == "Hold" and type(p.UserId) == "number" then
		addHeld(p.UserId, p.Size)
	elseif p.Type == "Release" and type(p.UserId) == "number" then
		removeHeld(p.UserId)
	elseif p.Type == "Ground" and type(p.Id) == "number" then
		addGround(p.Id, p.Position, p.Size)
	elseif p.Type == "RemoveGround" and type(p.Id) == "number" then
		removeGround(p.Id)
	end
end)

RunService.RenderStepped:Connect(function()
	for userId, v in held do
		local holder = Players:GetPlayerByUserId(userId)
		local char = holder and holder.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			v.Part.Transparency = 0
			v.Part.CFrame = root.CFrame * CFrame.new(0, 0, -2.5 - v.Part.Size.X / 2)
		else
			v.Part.Transparency = 1
		end
	end
end)
