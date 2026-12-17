--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local mouse = player:GetMouse()

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local syncRemote = remotes:WaitForChild("MoundSync") :: RemoteEvent
local digRemote = remotes:WaitForChild("DigCell") :: RemoteEvent
local carryRemote = remotes:WaitForChild("CarryInteract") :: RemoteEvent

local SpawnConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SpawnConfig"))

local SAND = Color3.fromRGB(205, 178, 128)
local SHELL = Color3.fromRGB(110, 105, 100)

type View = {
	Key: string,
	Center: Vector3,
	TopY: number,
	BottomY: number,
	Side: number,
	CellSize: number,
	DepthUnit: number,
	Surface: { number },
	Parts: { Part },
	Shell: Part?,
}

local folder = Instance.new("Folder")
folder.Name = "MoundParts"
folder.Parent = workspace

local views: { [string]: View } = {}
local pool: { Part } = {}

local function takePart(): Part
	local part = table.remove(pool)
	if part then
		part.Parent = folder
		return part
	end
	local fresh = Instance.new("Part")
	fresh.Anchored = true
	fresh.CanCollide = true
	fresh.CanQuery = true
	fresh.CastShadow = false
	fresh.TopSurface = Enum.SurfaceType.Smooth
	fresh.BottomSurface = Enum.SurfaceType.Smooth
	fresh.Material = Enum.Material.Sand
	fresh.Color = SAND
	fresh.Parent = folder
	return fresh
end

local function releasePart(part: Part)
	part.Parent = nil
	table.insert(pool, part)
end

local function layout(v: View, i: number)
	local x = (i - 1) % v.Side
	local y = (i - 1 - x) / v.Side
	local half = v.Side * v.CellSize / 2
	local top = v.TopY + v.Surface[i] * v.DepthUnit
	local height = math.max(top - v.BottomY, 0.05)
	local part = v.Parts[i]
	part.Size = Vector3.new(v.CellSize, height, v.CellSize)
	part.Position = Vector3.new(
		v.Center.X - half + (x + 0.5) * v.CellSize,
		v.BottomY + height / 2,
		v.Center.Z - half + (y + 0.5) * v.CellSize
	)
end

local function removeView(key: string)
	local v = views[key]
	if not v then
		return
	end
	for _, part in v.Parts do
		releasePart(part)
	end
	if v.Shell then
		v.Shell:Destroy()
	end
	views[key] = nil
end

local function addView(p: any)
	removeView(p.Key)
	local v: View = {
		Key = p.Key,
		Center = p.Center,
		TopY = p.TopY,
		BottomY = p.TopY - p.MaxDepth * p.DepthUnit - p.DepthUnit,
		Side = p.Side,
		CellSize = p.CellSize,
		DepthUnit = p.DepthUnit,
		Surface = table.clone(p.Surface),
		Parts = {},
		Shell = nil,
	}
	for i = 1, v.Side * v.Side do
		local part = takePart()
		local x = (i - 1) % v.Side
		local y = (i - 1 - x) / v.Side
		part:SetAttribute("MoundKey", v.Key)
		part:SetAttribute("CX", x)
		part:SetAttribute("CY", y)
		v.Parts[i] = part
		layout(v, i)
		part:SetAttribute("H0", part.Size.Y)
	end
	views[v.Key] = v
end

local function applyDiff(p: any)
	local v = views[p.Key]
	if not v then
		return
	end
	local cells: { number } = p.Cells
	for n = 1, #cells, 3 do
		local i = cells[n + 1] * v.Side + cells[n] + 1
		v.Surface[i] = cells[n + 2]
		layout(v, i)
	end
end

local function showShell(p: any)
	local v = views[p.Key]
	if not v then
		return
	end
	if v.Shell then
		v.Shell:Destroy()
	end
	local shell = Instance.new("Part")
	shell.Shape = Enum.PartType.Ball
	shell.Anchored = true
	shell.CanCollide = false
	shell.CanQuery = false
	shell.Material = Enum.Material.Slate
	shell.Color = SHELL
	shell.Size = Vector3.new(p.Size, p.Size, p.Size)
	shell.Position = p.Position + Vector3.new(0, p.Size / 4, 0)
	shell.Parent = folder

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Подобрать"
	prompt.MaxActivationDistance = SpawnConfig.PickupRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = shell
	prompt.Triggered:Connect(function()
		carryRemote:FireServer("PickMound", p.Key)
	end)

	v.Shell = shell
end

syncRemote.OnClientEvent:Connect(function(p: any)
	if type(p) ~= "table" then
		return
	end
	if p.Type == "Add" then
		addView(p)
	elseif p.Type == "Diff" then
		applyDiff(p)
	elseif p.Type == "Exposed" then
		showShell(p)
	elseif p.Type == "ShellHide" then
		local v = views[p.Key]
		if v and v.Shell then
			v.Shell:Destroy()
			v.Shell = nil
		end
	elseif p.Type == "Remove" then
		removeView(p.Key)
	end
end)

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= "Brush" then
		return
	end
	if tool:GetAttribute("MoundHooked") then
		return
	end
	tool:SetAttribute("MoundHooked", true)
	tool.Activated:Connect(function()
		local target = mouse.Target
		if not target then
			return
		end
		local key = target:GetAttribute("MoundKey")
		if type(key) ~= "string" then
			return
		end
		digRemote:FireServer(key, target:GetAttribute("CX"), target:GetAttribute("CY"))
	end)
end

local function hookContainer(container: Instance)
	for _, c in container:GetChildren() do
		hookTool(c)
	end
	container.ChildAdded:Connect(hookTool)
end

hookContainer(player:WaitForChild("Backpack"))
if player.Character then
	hookContainer(player.Character)
end
player.CharacterAdded:Connect(function(char)
	hookContainer(char)
	hookContainer(player:WaitForChild("Backpack"))
end)
