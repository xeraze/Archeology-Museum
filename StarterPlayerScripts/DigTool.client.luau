local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunS = game:GetService("RunService")
local TweenS = game:GetService("TweenService")

local plr = Players.LocalPlayer
local mouse = plr:GetMouse()

local cfg = require(RS:WaitForChild("Shared"):WaitForChild("DigConfig"))
local SE = require(RS:WaitForChild("Shared"):WaitForChild("SharedEvents"))

local evState = SE:Get("DigState")
local evRew = SE:Get("ArtifactReward")

local tool, ueqC = nil, nil

local gui, pFrame, pBar, pText, pScale, hint, hScale, tFrame, tScale, tBar, tInd, rFrame, rScale, depMsg, depScale = nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil

local TIER_STARS = {Common = 1, Rare = 2, Epic = 3, Legendary = 4}
local tAct, tPos, tDir = false, 0, 1
local shown = {}

local GOLD = Color3.fromRGB(230, 190, 110)
local BG = Color3.fromRGB(22, 19, 16)

local function tw(obj, time, props, style, dir)
	return TweenS:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
end

local function getCol(pct)
	if pct > 0.75 then return Color3.fromRGB(50, 255, 50)
	elseif pct > 0.5 then return Color3.fromRGB(255, 255, 50)
	elseif pct > 0.25 then return Color3.fromRGB(255, 165, 0)
	else return Color3.fromRGB(255, 50, 50) end
end

local function panelShow(frame, scale, transparency)
	if shown[frame] then return end
	shown[frame] = true
	frame.Visible = true
	scale.Scale = 0.85
	frame.BackgroundTransparency = 1
	tw(frame, 0.18, {BackgroundTransparency = transparency}):Play()
	tw(scale, 0.25, {Scale = 1}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
end

local function panelHide(frame, scale)
	if not shown[frame] then return end
	shown[frame] = false
	tw(frame, 0.15, {BackgroundTransparency = 1}):Play()
	local t = tw(scale, 0.15, {Scale = 0.85})
	t:Play()
	t.Completed:Connect(function()
		if not shown[frame] then frame.Visible = false end
	end)
end

local function isMound(m)
	return m and m:IsA("BasePart") and m:GetAttribute("MoundKey") ~= nil
end

local function getMound(t)
	local c = t
	while c and c ~= workspace do
		if isMound(c) then return c end
		c = c.Parent
	end
	return nil
end

local function getNearest()
	local parts = workspace:FindFirstChild("MoundParts")
	if not parts or not plr.Character or not plr.Character:FindFirstChild("HumanoidRootPart") then return nil end
	local root = plr.Character.HumanoidRootPart
	local best, bestD = nil, cfg.Brush.Range
	for _, c in parts:GetChildren() do
		if isMound(c) then
			local d = (root.Position - c.Position).Magnitude
			if d < bestD then
				best = c
				bestD = d
			end
		end
	end
	return best
end


local function mkGui()
	if gui then return end
	gui = Instance.new("ScreenGui")
	gui.Name = "DigGui"
	gui.ResetOnSpawn = false
	gui.Parent = plr:WaitForChild("PlayerGui")

	local hud = Instance.new("Frame")
	hud.Name = "Hud"
	hud.AnchorPoint = Vector2.new(0.5, 1)
	hud.Position = UDim2.new(0.5, 0, 1, -110)
	hud.Size = UDim2.new(0, 260, 0, 0)
	hud.AutomaticSize = Enum.AutomaticSize.Y
	hud.BackgroundTransparency = 1
	hud.Parent = gui

	local hudLayout = Instance.new("UIListLayout", hud)
	hudLayout.FillDirection = Enum.FillDirection.Vertical
	hudLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hudLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	hudLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hudLayout.Padding = UDim.new(0, 8)

	pFrame = Instance.new("Frame")
	pFrame.Name = "HealthPanel"
	pFrame.LayoutOrder = 1
	pFrame.Size = UDim2.new(0, 240, 0, 64)
	pFrame.BackgroundColor3 = BG
	pFrame.BackgroundTransparency = 1
	pFrame.Visible = false
	pFrame.Parent = hud
	Instance.new("UICorner", pFrame).CornerRadius = UDim.new(0, 12)
	local pStroke = Instance.new("UIStroke", pFrame)
	pStroke.Color = GOLD
	pStroke.Transparency = 0.5
	pStroke.Thickness = 1
	pScale = Instance.new("UIScale", pFrame)

	local pCaption = Instance.new("TextLabel", pFrame)
	pCaption.Size = UDim2.new(1, -20, 0, 16)
	pCaption.Position = UDim2.new(0, 12, 0, 6)
	pCaption.BackgroundTransparency = 1
	pCaption.TextXAlignment = Enum.TextXAlignment.Left
	pCaption.TextColor3 = Color3.fromRGB(190, 190, 190)
	pCaption.Text = "Курган"
	pCaption.TextScaled = true
	pCaption.Font = Enum.Font.Gotham

	local bg = Instance.new("Frame", pFrame)
	bg.Size = UDim2.new(1, -20, 0, 24)
	bg.Position = UDim2.new(0, 10, 0, 30)
	bg.BackgroundColor3 = Color3.fromRGB(45, 40, 35)
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 8)

	pBar = Instance.new("Frame", bg)
	pBar.Size = UDim2.new(1, 0, 1, 0)
	pBar.BackgroundColor3 = Color3.fromRGB(50, 255, 50)
	Instance.new("UICorner", pBar).CornerRadius = UDim.new(0, 8)
	local pGrad = Instance.new("UIGradient", pBar)
	pGrad.Rotation = 90
	pGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 210, 210)),
	})
	pGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0.85),
	})

	pText = Instance.new("TextLabel", bg)
	pText.Name = "HP"
	pText.Size = UDim2.new(1, 0, 1, 0)
	pText.ZIndex = 2
	pText.BackgroundTransparency = 1
	pText.Text = "100%"
	pText.TextColor3 = Color3.new(1, 1, 1)
	pText.TextScaled = true
	pText.Font = Enum.Font.GothamBold
	local pTextStroke = Instance.new("UIStroke", pText)
	pTextStroke.Color = Color3.new(0, 0, 0)
	pTextStroke.Transparency = 0.5

	tFrame = Instance.new("Frame")
	tFrame.Name = "TimingPanel"
	tFrame.LayoutOrder = 2
	tFrame.Size = UDim2.new(0, 240, 0, 56)
	tFrame.BackgroundColor3 = BG
	tFrame.BackgroundTransparency = 1
	tFrame.Visible = false
	tFrame.Parent = hud
	Instance.new("UICorner", tFrame).CornerRadius = UDim.new(0, 8)
	local tStroke = Instance.new("UIStroke", tFrame)
	tStroke.Color = GOLD
	tStroke.Transparency = 0.5
	tStroke.Thickness = 1
	tScale = Instance.new("UIScale", tFrame)

	local tCaption = Instance.new("TextLabel", tFrame)
	tCaption.Size = UDim2.new(1, -20, 0, 16)
	tCaption.Position = UDim2.new(0, 10, 0, 6)
	tCaption.BackgroundTransparency = 1
	tCaption.TextXAlignment = Enum.TextXAlignment.Left
	tCaption.TextColor3 = Color3.fromRGB(190, 190, 190)
	tCaption.Text = "Попади в зелёную зону"
	tCaption.TextScaled = true
	tCaption.Font = Enum.Font.Gotham

	tBar = Instance.new("Frame", tFrame)
	tBar.Size = UDim2.new(1, -20, 0, 20)
	tBar.Position = UDim2.new(0, 10, 0, 28)
	tBar.BackgroundColor3 = Color3.fromRGB(45, 40, 35)
	Instance.new("UICorner", tBar).CornerRadius = UDim.new(0, 6)

	local z = Instance.new("Frame", tBar)
	z.Size = UDim2.new(cfg.Timing.HitWindow, 0, 1, 0)
	z.Position = UDim2.new((1 - cfg.Timing.HitWindow) / 2, 0, 0, 0)
	z.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
	z.BackgroundTransparency = 0.4
	z.ZIndex = 2
	Instance.new("UICorner", z).CornerRadius = UDim.new(0, 6)

	tInd = Instance.new("Frame", tBar)
	tInd.Size = UDim2.new(0, 6, 1, 4)
	tInd.Position = UDim2.new(0, 0, 0, -2)
	tInd.BackgroundColor3 = Color3.new(1, 1, 1)
	tInd.ZIndex = 3
	Instance.new("UICorner", tInd).CornerRadius = UDim.new(0, 3)

	hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.LayoutOrder = 3
	hint.Size = UDim2.new(0, 280, 0, 36)
	hint.BackgroundColor3 = BG
	hint.BackgroundTransparency = 1
	hint.TextColor3 = GOLD
	hint.Text = "Кликни по кургану чтобы копать"
	hint.TextScaled = true
	hint.Font = Enum.Font.GothamBold
	hint.Visible = false
	hint.Parent = hud
	Instance.new("UICorner", hint).CornerRadius = UDim.new(0, 8)
	local hStroke = Instance.new("UIStroke", hint)
	hStroke.Color = GOLD
	hStroke.Transparency = 0.5
	hStroke.Thickness = 1
	hScale = Instance.new("UIScale", hint)

	depMsg = Instance.new("TextLabel")
	depMsg.Name = "Depleted"
	depMsg.LayoutOrder = 4
	depMsg.Size = UDim2.new(0, 280, 0, 40)
	depMsg.BackgroundColor3 = BG
	depMsg.BackgroundTransparency = 1
	depMsg.TextColor3 = Color3.fromRGB(150, 220, 255)
	depMsg.TextScaled = true
	depMsg.Font = Enum.Font.GothamBold
	depMsg.Visible = false
	depMsg.Parent = hud
	Instance.new("UICorner", depMsg).CornerRadius = UDim.new(0, 8)
	local dStroke = Instance.new("UIStroke", depMsg)
	dStroke.Color = Color3.fromRGB(150, 220, 255)
	dStroke.Transparency = 0.5
	dStroke.Thickness = 1
	depScale = Instance.new("UIScale", depMsg)

	local btnBar = Instance.new("Frame")
	btnBar.Name = "BtnBar"
	btnBar.LayoutOrder = 5
	btnBar.Size = UDim2.new(0, 256, 0, 40)
	btnBar.BackgroundTransparency = 1
	btnBar.Parent = hud

	local btnLayout = Instance.new("UIListLayout", btnBar)
	btnLayout.FillDirection = Enum.FillDirection.Horizontal
	btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	btnLayout.Padding = UDim.new(0, 8)
	btnLayout.SortOrder = Enum.SortOrder.LayoutOrder

	local function mkBtn(parent, text, col1, col2, order, callback)
		local b = Instance.new("TextButton", parent)
		b.LayoutOrder = order
		b.Size = UDim2.new(0, 120, 0, 36)
		b.BackgroundColor3 = col1
		b.Text = ""
		b.AutoButtonColor = false
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)

		local grad = Instance.new("UIGradient", b)
		grad.Rotation = 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, col2),
			ColorSequenceKeypoint.new(1, col1),
		})

		local stroke = Instance.new("UIStroke", b)
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Transparency = 0.7
		stroke.Thickness = 1

		local iconBg = Instance.new("Frame", b)
		iconBg.Size = UDim2.new(0, 18, 0, 18)
		iconBg.Position = UDim2.new(0, 10, 0.5, -9)
		iconBg.BackgroundColor3 = Color3.new(1, 1, 1)
		iconBg.BackgroundTransparency = 0.3
		Instance.new("UICorner", iconBg).CornerRadius = UDim.new(0, 4)

		local txtLbl = Instance.new("TextLabel", b)
		txtLbl.Size = UDim2.new(1, -36, 1, 0)
		txtLbl.Position = UDim2.new(0, 34, 0, 0)
		txtLbl.BackgroundTransparency = 1
		txtLbl.Text = text
		txtLbl.TextColor3 = Color3.new(1, 1, 1)
		txtLbl.TextScaled = true
		txtLbl.Font = Enum.Font.GothamBold
		txtLbl.TextXAlignment = Enum.TextXAlignment.Left

		b.MouseEnter:Connect(function()
			TweenS:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(
				math.min(col1.R * 255 + 25, 255),
				math.min(col1.G * 255 + 25, 255),
				math.min(col1.B * 255 + 25, 255)
			)}):Play()
			TweenS:Create(stroke, TweenInfo.new(0.15), {Transparency = 0.3}):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenS:Create(b, TweenInfo.new(0.15), {BackgroundColor3 = col1}):Play()
			TweenS:Create(stroke, TweenInfo.new(0.15), {Transparency = 0.7}):Play()
		end)
		b.MouseButton1Click:Connect(callback)
		return b
	end

	local UIController = require(script.Parent:WaitForChild("UIController"))
	local mBtn = mkBtn(btnBar, "Музей", Color3.fromRGB(30, 75, 120), Color3.fromRGB(45, 100, 155), 1, function()
		UIController.ToggleMuseum()
	end)
	local mIcon = mBtn:FindFirstChildOfClass("Frame")
	if mIcon then
		mIcon.BackgroundColor3 = Color3.fromRGB(100, 180, 255)
		mIcon.Rotation = 0
	end

	local lBtn = mkBtn(btnBar, "Локации", Color3.fromRGB(85, 40, 105), Color3.fromRGB(110, 55, 135), 2, function()
		UIController.ToggleLocations()
	end)
	local lIcon = lBtn:FindFirstChildOfClass("Frame")
	if lIcon then
		lIcon.BackgroundColor3 = Color3.fromRGB(180, 120, 255)
		lIcon.Rotation = 45
		lIcon.Size = UDim2.new(0, 14, 0, 14)
		lIcon.Position = UDim2.new(0, 12, 0.5, -7)
	end

	print("[DigTool] BtnBar created | Museum text color=" .. tostring(mBtn:FindFirstChildOfClass("TextLabel").TextColor3) .. " | bg=" .. tostring(mBtn.BackgroundColor3))
	print("[DigTool] Museum icon bg=" .. tostring(mIcon.BackgroundColor3) .. " | Locations icon bg=" .. tostring(lIcon.BackgroundColor3))

	rFrame = Instance.new("Frame")
	rFrame.Size = UDim2.new(0, 340, 0, 140)
	rFrame.Position = UDim2.new(0.5, -170, 0, 80)
	rFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
	rFrame.BackgroundTransparency = 1
	rFrame.Visible = false
	rFrame.Parent = gui
	Instance.new("UICorner", rFrame).CornerRadius = UDim.new(0, 14)
	local rGrad = Instance.new("UIGradient", rFrame)
	rGrad.Rotation = 90
	rGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 30, 42)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 16, 24)),
	})
	local strk = Instance.new("UIStroke", rFrame)
	strk.Name = "UIStroke"
	strk.Thickness = 2
	rScale = Instance.new("UIScale", rFrame)

	local rTitle = Instance.new("TextLabel", rFrame)
	rTitle.Name = "Title"
	rTitle.Size = UDim2.new(1, -20, 0, 32)
	rTitle.Position = UDim2.new(0, 10, 0, 10)
	rTitle.BackgroundTransparency = 1
	rTitle.Text = "★ Найден артефакт! ★"
	rTitle.TextScaled = true
	rTitle.Font = Enum.Font.GothamBold

	local rName = Instance.new("TextLabel", rFrame)
	rName.Name = "NameLabel"
	rName.Size = UDim2.new(1, -20, 0, 36)
	rName.Position = UDim2.new(0, 10, 0, 46)
	rName.BackgroundTransparency = 1
	rName.TextColor3 = Color3.new(1, 1, 1)
	rName.TextScaled = true
	rName.Font = Enum.Font.GothamBold

	local rDet = Instance.new("TextLabel", rFrame)
	rDet.Name = "Det"
	rDet.Size = UDim2.new(1, -20, 0, 22)
	rDet.Position = UDim2.new(0, 10, 0, 84)
	rDet.BackgroundTransparency = 1
	rDet.TextColor3 = Color3.fromRGB(180, 180, 180)
	rDet.TextScaled = true
	rDet.Font = Enum.Font.Gotham

	local rStars = Instance.new("TextLabel", rFrame)
	rStars.Name = "Stars"
	rStars.Size = UDim2.new(1, -20, 0, 22)
	rStars.Position = UDim2.new(0, 10, 0, 106)
	rStars.BackgroundTransparency = 1
	rStars.TextScaled = true
	rStars.Font = Enum.Font.GothamBold
end

local function setProg(pct, h, mh)
	if not pFrame then return end
	tw(pBar, 0.2, {BackgroundColor3 = getCol(pct), Size = UDim2.new(math.clamp(pct, 0, 1), 0, 1, 0)}):Play()
	pText.Text = tostring(math.floor(math.clamp(pct, 0, 1) * 100)) .. "%"
end

local lastProgKey, lastProgPct = nil, -1

local function updProg(m)
	local key = m and m:GetAttribute("MoundKey")
	if not key then return end
	local parts = workspace:FindFirstChild("MoundParts")
	if not parts then return end
	local cur, base = 0, 0
	for _, c in parts:GetChildren() do
		if c:GetAttribute("MoundKey") == key then
			cur += c.Size.Y
			base += c:GetAttribute("H0") or c.Size.Y
		end
	end
	if base <= 0 then return end
	local pct = math.floor(math.clamp(cur / base, 0, 1) * 100)
	if key == lastProgKey and pct == lastProgPct then return end
	lastProgKey, lastProgPct = key, pct
	setProg(pct / 100, pct, 100)
end

local function shwRew(r)
	if not rFrame then return end
	local col = cfg.Rarity.Color[r.Rarity] or Color3.new(1, 1, 1)
	local rName = cfg.Rarity.DisplayName[r.Rarity] or r.Rarity
	local tier = TIER_STARS[r.Rarity] or 1

	rFrame.UIStroke.Color = col
	rFrame.Title.TextColor3 = col
	rFrame.NameLabel.Text = r.Name
	rFrame.Det.Text = rName .. "  ·  Целостность: " .. math.floor(r.Integrity * 100) .. "%"
	rFrame.Stars.TextColor3 = col
	rFrame.Stars.Text = string.rep("★", tier) .. string.rep("☆", 4 - tier)

	panelShow(rFrame, rScale, 0.1)
	task.delay(5, function() panelHide(rFrame, rScale) end)
end

local function chkHit()
	if not tAct then return false end
	local s = (1 - cfg.Timing.HitWindow) / 2
	local e = s + cfg.Timing.HitWindow
	return tPos >= s and tPos <= e
end

local function onEquip(t)
	tool = t
	if ueqC then ueqC:Disconnect() end
	ueqC = t.Unequipped:Connect(function()
		if tool == t then tool = nil end
		tAct = false
		if hint then panelHide(hint, hScale) end
		if tFrame then panelHide(tFrame, tScale) end
		if pFrame then panelHide(pFrame, pScale) end
	end)
	tAct, tPos, tDir = true, 0, 1
end

local function hTool(t)
	if t.Name ~= "Brush" then return end
	if t:GetAttribute("Hooked") then return end
	t:SetAttribute("Hooked", true)

	t.Equipped:Connect(function()
		onEquip(t)
	end)

	if t.Parent == plr.Character then
		onEquip(t)
	end
end

local function watch(c)
	if not c then return end
	c.ChildAdded:Connect(function(x) if x:IsA("Tool") then hTool(x) end end)
	for _, x in c:GetChildren() do if x:IsA("Tool") then hTool(x) end end
end

task.spawn(function()
	mkGui()

	plr.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then watch(c) end
	end)
	if plr:FindFirstChildOfClass("Backpack") then
		watch(plr:FindFirstChildOfClass("Backpack"))
	end

	plr.CharacterAdded:Connect(watch)
	if plr.Character then watch(plr.Character) end
end)

evState.OnClientEvent:Connect(function(s)
	setProg(s.HealthPercent, s.Health, s.MaxHealth)
	if s.IsDead then
		if pFrame then panelHide(pFrame, pScale) end
		if tFrame then panelHide(tFrame, tScale) end
		if hint then panelHide(hint, hScale) end
		if depMsg then
			depMsg.Text = "Курган раскопан! Новый появится через " .. cfg.Mound.RespawnDelay .. " сек."
			panelShow(depMsg, depScale, 0.4)
			task.delay(4, function() panelHide(depMsg, depScale) end)
		end
	end
end)

evRew.OnClientEvent:Connect(function(r)
	shwRew(r)
end)

RunS.RenderStepped:Connect(function(dt)
	local char = plr.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")

	local m = getMound(mouse.Target) or getNearest()
	local near = false
	if tool and hrp and m then
		if (hrp.Position - m.Position).Magnitude <= cfg.Brush.Range then
			near = true
		end
	end

	if near then
		if pFrame then panelShow(pFrame, pScale, 0.3) end
		if hint then panelShow(hint, hScale, 0.4) end
		if tFrame and tAct then panelShow(tFrame, tScale, 0.3) end
		updProg(m)
	else
		if pFrame then panelHide(pFrame, pScale) end
		if hint then panelHide(hint, hScale) end
		if tFrame then panelHide(tFrame, tScale) end
	end

	if not tAct or not near then return end
	tPos += (1 / cfg.Timing.CycleTime) * dt * tDir
	if tPos >= 1 then tPos, tDir = 1, -1
	elseif tPos <= 0 then tPos, tDir = 0, 1 end

	if tInd and tBar then
		local w = tBar.AbsoluteSize.X - tInd.AbsoluteSize.X
		tInd.Position = UDim2.new(0, tPos * math.max(0, w), 0, -2)
		tInd.BackgroundColor3 = chkHit() and Color3.fromRGB(80, 255, 80) or Color3.new(1, 1, 1)
	end
end)