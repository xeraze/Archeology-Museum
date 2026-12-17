--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local shared = ReplicatedStorage:WaitForChild("Shared")
local DigConfig = require(shared:WaitForChild("DigConfig"))

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RareAnnounce")

local GUI_NAME = "RareAnnounceGui"
local SHOW_TIME = 4.0
local FADE_TIME = 0.35
local GAP_TIME = 0.3

local queue: { any } = {}
local showing = false

local screenGui = Instance.new("ScreenGui")
screenGui.Name = GUI_NAME
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 50
screenGui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Name = "Banner"
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Position = UDim2.new(0.5, 0, 0, 104)
frame.Size = UDim2.fromOffset(440, 68)
frame.BackgroundColor3 = Color3.fromRGB(20, 17, 13)
frame.BackgroundTransparency = 1
frame.BorderSizePixel = 0
frame.Visible = false
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local stroke = Instance.new("UIStroke")
stroke.Thickness = 2
stroke.Transparency = 1
stroke.Color = Color3.fromRGB(255, 210, 90)
stroke.Parent = frame

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Position = UDim2.new(0, 14, 0, 8)
title.Size = UDim2.new(1, -28, 0, 20)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(255, 210, 90)
title.Text = "РЕДКИЙ ДРОП"
title.Parent = frame

local sub = Instance.new("TextLabel")
sub.BackgroundTransparency = 1
sub.Position = UDim2.new(0, 14, 0, 32)
sub.Size = UDim2.new(1, -28, 0, 26)
sub.Font = Enum.Font.Gotham
sub.TextSize = 18
sub.TextXAlignment = Enum.TextXAlignment.Left
sub.TextTruncate = Enum.TextTruncate.AtEnd
sub.TextColor3 = Color3.fromRGB(240, 235, 225)
sub.Text = ""
sub.Parent = frame

local function fade(visible: boolean)
	local info = TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local alpha = 1
	if visible then
		alpha = 0
	end
	TweenService:Create(frame, info, { BackgroundTransparency = alpha }):Play()
	TweenService:Create(stroke, info, { Transparency = alpha }):Play()
	TweenService:Create(title, info, { TextTransparency = alpha }):Play()
	TweenService:Create(sub, info, { TextTransparency = alpha }):Play()
	task.wait(FADE_TIME)
end

local function playNext()
	if showing or #queue == 0 then
		return
	end
	showing = true

	local payload: any = table.remove(queue, 1)
	local rarity: string = payload.Rarity
	local rarityName: string = DigConfig.RarityDisplayName(rarity)
	local color = DigConfig.RarityColor(rarity)

	stroke.Color = color
	title.TextColor3 = color
	sub.Text = rarityName .. " — " .. payload.Biome
	frame.Visible = true

	fade(true)
	task.wait(SHOW_TIME)
	fade(false)
	frame.Visible = false

	showing = false
	if #queue > 0 then
		task.wait(GAP_TIME)
		task.spawn(playNext)
	end
end

remote.OnClientEvent:Connect(function(payload: any)
	if payload == nil then
		return
	end
	table.insert(queue, payload)
	task.spawn(playNext)
end)
