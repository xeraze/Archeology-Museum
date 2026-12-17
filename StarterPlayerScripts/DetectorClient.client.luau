--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local detRemote = remotes:WaitForChild("DetectorState") :: RemoteEvent

local HIGH = Color3.fromRGB(80, 255, 120)

local active: { [string]: { Instance } } = {}
local lastCount = -1

local function clearKey(key: string)
	local list = active[key]
	if not list then
		return
	end
	for _, inst in list do
		inst:Destroy()
	end
	active[key] = nil
end

local function highlightKey(key: string, pos: Vector3)
	local list = active[key]
	if list == nil then
		list = {}
		active[key] = list
	end
	if #list > 0 then
		return
	end
	local folder = workspace:FindFirstChild("MoundParts")
	local found = false
	if folder then
		for _, part in folder:GetChildren() do
			if part:IsA("BasePart") and part:GetAttribute("MoundKey") == key then
				local h = Instance.new("Highlight")
				h.FillColor = HIGH
				h.FillTransparency = 0.7
				h.OutlineColor = HIGH
				h.OutlineTransparency = 0
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.Parent = part
				table.insert(list, h)
				found = true
			end
		end
	end
	if not found then
		local marker = Instance.new("Part")
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.Transparency = 1
		marker.Size = Vector3.new(1, 1, 1)
		marker.Position = pos
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.new(0, 60, 0, 60)
		bb.AlwaysOnTop = true
		bb.Parent = marker
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = "▼"
		label.TextColor3 = HIGH
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.Parent = bb
		marker.Parent = folder or workspace
		table.insert(list, marker)
	end
end

detRemote.OnClientEvent:Connect(function(state: any)
	if type(state) ~= "table" or type(state.Hits) ~= "table" then
		return
	end
	local seen: { [string]: Vector3 } = {}
	for _, hit in state.Hits do
		if type(hit) == "table" and type(hit.Key) == "string" then
			seen[hit.Key] = hit.Position
		end
	end
	for key, pos in seen do
		highlightKey(key, pos)
	end
	for key in active do
		if seen[key] == nil then
			clearKey(key)
		end
	end
	local count = 0
	for _ in seen do
		count += 1
	end
	if count ~= lastCount then
		lastCount = count
		print("[Detector] Целей в радиусе:", count)
	end
end)
