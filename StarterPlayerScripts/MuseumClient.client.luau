local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenS = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")

local plr = Players.LocalPlayer
local cfg = require(RS:WaitForChild("Shared"):WaitForChild("DigConfig"))
local musCfg = nil
do
	local ok, res = pcall(function()
		return require(RS:WaitForChild("Shared"):WaitForChild("MuseumConfig"))
	end)
	if not ok then
		warn("[MuseumClient] Failed to require MuseumConfig:", res)
		musCfg = {
			Income = { CollectInterval = 30, CollectCooldown = 0 },
			Pedestals = { StartingSlots = 3, MaxSlots = 12 },
			Locations = {
				{ Id = "egypt", Name = "Египет", Cost = 200, Currency = "Coins", BarrierAttribute = "IsEgyptBarrier" },
				{ Id = "aztec", Name = "Ацтеки", Cost = 1000, Currency = "Coins", BarrierAttribute = "IsAztecBarrier" },
				{ Id = "rome", Name = "Рим", Cost = 4000, Currency = "Coins", BarrierAttribute = "IsRomeBarrier" },
				{ Id = "china", Name = "Китай", Cost = 10000, Currency = "Coins", BarrierAttribute = "IsChinaBarrier" },
				{ Id = "hyperborea", Name = "Гиперборея", Cost = 200, Currency = "Coins", BarrierAttribute = "IsHyperboreaBarrier" },
				{ Id = "atlantis", Name = "Атлантида", Cost = 1000, Currency = "Coins", BarrierAttribute = "IsAtlantisBarrier" },
			},
			NPC = { SpawnInterval = {10,25}, ViewTime = {5,15}, IncomePerVisit = {10,50}, MaxVisitors = 3 },
		}
	else
		musCfg = res
	end
end
local SE = require(RS:WaitForChild("Shared"):WaitForChild("SharedEvents"))

local evPlace = SE:Get("MuseumPlace")
local evRemove = SE:Get("MuseumRemove")
local evIncome = SE:Get("MuseumIncome")
local evMuseumState = SE:Get("MuseumState")
local evCurrency = SE:Get("CurrencyUpdate")
local evPurchaseLoc = SE:Get("PurchaseLocation")
local evLocState = SE:Get("LocationState")
local evMuseumInteract = SE:Get("MuseumInteract")

local gui = nil
local museumFrame = nil
local locFrame = nil
local pickerFrame = nil
local state = {Pedestals = {}, Income = 0, Level = 1, Artifacts = {}, UnlockedLocations = {}}
local playerCoins = 0
local playerDiamonds = 0
local guiReady = false

local CLR = {
	BG       = Color3.fromRGB(24, 22, 20),
	BG2      = Color3.fromRGB(36, 32, 29),
	CARD     = Color3.fromRGB(45, 40, 33),
	CARD_H   = Color3.fromRGB(58, 52, 44),
	GOLD     = Color3.fromRGB(212, 175, 55),
	GOLD_D   = Color3.fromRGB(160, 130, 50),
	TXT      = Color3.fromRGB(245, 238, 220),
	TXT_D    = Color3.fromRGB(190, 180, 165),
	GRN      = Color3.fromRGB(90, 200, 95),
	RED      = Color3.fromRGB(190, 55, 55),
	BLUE     = Color3.fromRGB(66, 165, 245),
	PURP     = Color3.fromRGB(171, 71, 188),
	WHT      = Color3.fromRGB(255, 255, 255),
}

local TIER_STARS = {Common = 1, Rare = 2, Epic = 3, Legendary = 4}

local function tw(obj, t, p, s, d)
	return TweenS:Create(obj, TweenInfo.new(t, s or Enum.EasingStyle.Quad, d or Enum.EasingDirection.Out), p)
end

local function corner(p, r)
	local c = Instance.new("UICorner", p)
	c.CornerRadius = UDim.new(0, r or 8)
	return c
end

local function stroke(p, col, th)
	local s = Instance.new("UIStroke", p)
	s.Color = col or CLR.GOLD
	s.Thickness = th or 1
	s.Transparency = 0.2
	return s
end

local function lighten(c, amt)
	return Color3.fromRGB(
		math.min(c.R * 255 + amt, 255),
		math.min(c.G * 255 + amt, 255),
		math.min(c.B * 255 + amt, 255)
	)
end

local function padding(p, n)
	local u = Instance.new("UIPadding", p)
	u.PaddingTop = UDim.new(0, n)
	u.PaddingBottom = UDim.new(0, n)
	u.PaddingLeft = UDim.new(0, n)
	u.PaddingRight = UDim.new(0, n)
	return u
end

local function closeBtn(parent, onClick)
	local b = Instance.new("TextButton", parent)
	b.Size = UDim2.new(0, 32, 0, 32)
	b.Position = UDim2.new(1, -10, 0, 10)
	b.AnchorPoint = Vector2.new(1, 0)
	b.ZIndex = 999
	b.BackgroundColor3 = Color3.fromRGB(150, 25, 25)
	b.Text = "X"
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextTransparency = 0
	b.TextSize = 20
	b.TextStrokeColor3 = Color3.new(0, 0, 0)
	b.TextStrokeTransparency = 0
	b.Font = Enum.Font.GothamBold
	b.AutoButtonColor = false
	corner(b, 8)

	b.MouseButton1Click:Connect(onClick)
	b.MouseEnter:Connect(function() tw(b, 0.12, {BackgroundColor3 = Color3.fromRGB(210, 45, 45)}):Play() end)
	b.MouseLeave:Connect(function() tw(b, 0.12, {BackgroundColor3 = Color3.fromRGB(150, 25, 25)}):Play() end)
	return b
end

local function cardBtn(parent, text, col, w, h)
	local b = Instance.new("TextButton", parent)
	local bw = w or 100
	local bh = h or 28
	b.Size = UDim2.new(0, bw, 0, bh)
	b.BackgroundColor3 = col
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextTransparency = 0
	b.TextScaled = false
	if bh <= 24 then
		b.TextSize = 15
	elseif bh <= 32 then
		b.TextSize = 17
	else
		b.TextSize = 18
	end
	b.Font = Enum.Font.GothamBold
	b.AutoButtonColor = false
	b.ZIndex = 40
	b.BorderSizePixel = 0
	b.TextStrokeColor3 = Color3.new(0, 0, 0)
	b.TextStrokeTransparency = 0
	corner(b, 6)

	local bStroke = Instance.new("UIStroke", b)
	bStroke.Color = Color3.new(1, 1, 1)
	bStroke.Transparency = 0.5
	bStroke.Thickness = 2
	bStroke.LineJoinMode = Enum.LineJoinMode.Round

	b.MouseEnter:Connect(function()
		tw(b, 0.12, {BackgroundColor3 = lighten(col, 25)}):Play()
		tw(bStroke, 0.12, {Transparency = 0.15}):Play()
	end)
	b.MouseLeave:Connect(function()
		tw(b, 0.12, {BackgroundColor3 = col}):Play()
		tw(bStroke, 0.12, {Transparency = 0.5}):Play()
	end)
	return b
end

local function headerBar(parent, titleText, titleColor, closeFn)
	local h = Instance.new("Frame", parent)
	h.Size = UDim2.new(1, 0, 0, 56)
	h.BackgroundColor3 = CLR.BG2
	corner(h, 12)

	local topAccent = Instance.new("Frame", h)
	topAccent.Size = UDim2.new(1, 0, 0, 3)
	topAccent.Position = UDim2.new(0, 0, 0, 0)
	topAccent.BackgroundColor3 = titleColor
	topAccent.BorderSizePixel = 0

	local gradH = Instance.new("UIGradient", topAccent)
	gradH.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.5, 0),
		NumberSequenceKeypoint.new(1, 0.3),
	})

	local t = Instance.new("TextLabel", h)
	t.Size = UDim2.new(1, -48, 1, 0)
	t.Position = UDim2.new(0, 16, 0, 0)
	t.BackgroundTransparency = 1
	t.Text = titleText
	t.TextColor3 = titleColor
	t.TextSize = 18
	t.Font = Enum.Font.GothamBold
	t.TextXAlignment = Enum.TextXAlignment.Left

	closeBtn(h, closeFn)
	return h
end

local pedHighlights = {}

local function updatePedestalHighlights()
	for _, h in pedHighlights do
		h:Destroy()
	end
	table.clear(pedHighlights)
	if not (museumFrame and museumFrame.Visible) then return end
	local map = workspace:FindFirstChild("Map")
	local safeZone = map and map:FindFirstChild("SafeZone")
	if not safeZone then return end
	for _, ped in state.Pedestals do
		if ped.Position then
			for _, base in safeZone:GetChildren() do
				local pf = base:FindFirstChild("Platforms")
				if pf then
					for _, part in pf:GetChildren() do
						if part:IsA("BasePart") and (part.Position - ped.Position).Magnitude < 1 then
							local h = Instance.new("Highlight")
							h.FillColor = ped.ArtifactIndex and CLR.GRN or CLR.GOLD
							h.OutlineColor = CLR.GOLD
							h.FillTransparency = 0.65
							h.Parent = part
							table.insert(pedHighlights, h)
						end
					end
				end
			end
		end
	end
end

local function createMuseumGUI()
	if museumFrame then return end

	museumFrame = Instance.new("Frame")
	museumFrame.Name = "MuseumPanel"
	museumFrame.Size = UDim2.new(0, 520, 0, 460)
	museumFrame.Position = UDim2.new(0.5, -260, 0.5, -230)
	museumFrame.BackgroundColor3 = CLR.BG
	museumFrame.Visible = false
	museumFrame.Parent = gui
	museumFrame.ZIndex = 30
	corner(museumFrame, 14)

	local mgGrad = Instance.new("UIGradient", museumFrame)
	mgGrad.Rotation = 90
	mgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(32, 28, 24)),
		ColorSequenceKeypoint.new(1, CLR.BG),
	})

	stroke(museumFrame, CLR.GOLD, 3)

	print("[MuseumClient] MuseumPanel created | ZIndex=" .. museumFrame.ZIndex)
	print("[MuseumClient] closeBtn: text=white("..tostring(Color3.new(1,1,1))..") | bg=dark-red | TextSize=" .. 20)

	headerBar(museumFrame, "МУЗЕЙ", CLR.GOLD, function()
		museumFrame.Visible = false
		updatePedestalHighlights()
	end)

	local incomeBar = Instance.new("Frame", museumFrame)
	incomeBar.Size = UDim2.new(1, -30, 0, 46)
	incomeBar.Position = UDim2.new(0, 15, 0, 64)
	incomeBar.BackgroundColor3 = CLR.CARD
	incomeBar.ZIndex = museumFrame.ZIndex + 1
	corner(incomeBar, 10)

	local coinLabel = Instance.new("TextLabel", incomeBar)
	coinLabel.Size = UDim2.new(0, 70, 1, 0)
	coinLabel.Position = UDim2.new(0, 12, 0, 0)
	coinLabel.BackgroundTransparency = 1
	coinLabel.Text = "Доход:"
	coinLabel.TextColor3 = CLR.TXT
	coinLabel.TextSize = 15
	coinLabel.Font = Enum.Font.GothamBold
	coinLabel.TextXAlignment = Enum.TextXAlignment.Left

	local incomeLabel = Instance.new("TextLabel", incomeBar)
	incomeLabel.Name = "IncomeLabel"
	incomeLabel.Size = UDim2.new(0, 140, 1, 0)
	incomeLabel.Position = UDim2.new(0, 86, 0, 0)
	incomeLabel.BackgroundTransparency = 1
	incomeLabel.Text = "0 / мин"
	incomeLabel.TextColor3 = CLR.GOLD
	incomeLabel.TextSize = 15
	incomeLabel.Font = Enum.Font.GothamBold
	incomeLabel.TextXAlignment = Enum.TextXAlignment.Left
	incomeLabel.TextStrokeColor3 = Color3.fromRGB(0,0,0)
	incomeLabel.TextStrokeTransparency = 0.7

	local collectBtn = cardBtn(incomeBar, "Собрать", CLR.GRN, 110, 32)
	collectBtn.Position = UDim2.new(1, -18, 0.5, 0)
	collectBtn.AnchorPoint = Vector2.new(1, 0.5)
	collectBtn.TextSize = 15
	collectBtn.TextColor3 = CLR.WHT
	collectBtn.ZIndex = incomeBar.ZIndex + 5

	local collectCooldown = (musCfg.Income.CollectCooldown and musCfg.Income.CollectCooldown > 0) and musCfg.Income.CollectCooldown or math.max(5, math.floor(musCfg.Income.CollectInterval / 4))
	local lastCollect = 0

	collectBtn.MouseButton1Click:Connect(function()
		local now = tick()
		if now - lastCollect < collectCooldown then
			return
		end
		lastCollect = now
		
		collectBtn.Active = false
		collectBtn.AutoButtonColor = false
		local origText = collectBtn.Text
		local remaining = collectCooldown
		collectBtn.Text = origText .. " (" .. tostring(remaining) .. "s)"
		spawn(function()
			while remaining > 0 do
				wait(1)
				remaining = remaining - 1
				if collectBtn and collectBtn.Parent then
					collectBtn.Text = origText .. " (" .. tostring(remaining) .. "s)"
				end
			end
			if collectBtn and collectBtn.Parent then
				collectBtn.Text = origText
				collectBtn.Active = true
				collectBtn.AutoButtonColor = false
			end
		end)
		evIncome:FireServer()
	end)

	local scroll = Instance.new("ScrollingFrame", museumFrame)
	scroll.Name = "PedestalScroll"
	scroll.Size = UDim2.new(1, -30, 1, -130)
	scroll.Position = UDim2.new(0, 15, 0, 118)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = CLR.GOLD_D
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

	local lay = Instance.new("UIListLayout", scroll)
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 5)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
end

local function createLocationGUI()
	if locFrame then return end

	locFrame = Instance.new("Frame")
	locFrame.Name = "LocationPanel"
	locFrame.Size = UDim2.new(0, 460, 0, 380)
	locFrame.Position = UDim2.new(0.5, -230, 0.5, -190)
	locFrame.BackgroundColor3 = CLR.BG
	locFrame.Visible = false
	locFrame.Parent = gui
	locFrame.ZIndex = 30
	corner(locFrame, 14)

	local lgGrad = Instance.new("UIGradient", locFrame)
	lgGrad.Rotation = 90
	lgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 24, 20)),
		ColorSequenceKeypoint.new(1, CLR.BG),
	})

	stroke(locFrame, CLR.PURP, 3)

	headerBar(locFrame, "ЛОКАЦИИ", CLR.PURP, function()
		locFrame.Visible = false
		updatePedestalHighlights()
	end)

	local scroll = Instance.new("ScrollingFrame", locFrame)
	scroll.Name = "LocScroll"
	scroll.Size = UDim2.new(1, -30, 1, -74)
	scroll.Position = UDim2.new(0, 15, 0, 74)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = CLR.GOLD_D
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

	local lay = Instance.new("UIListLayout", scroll)
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 5)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
end

local function buildPedestals()
	if not museumFrame then return end
	local scroll = museumFrame:FindFirstChild("PedestalScroll")
	if not scroll then return end

	for _, ch in scroll:GetChildren() do
		if ch:IsA("Frame") then ch:Destroy() end
	end

	for i, ped in ipairs(state.Pedestals) do
		local f = Instance.new("Frame", scroll)
		f.Name = "Ped_" .. i
		f.Size = UDim2.new(1, 0, 0, 72)
		f.BackgroundColor3 = CLR.CARD
		f.LayoutOrder = i
		f.ZIndex = scroll.ZIndex + 1
		corner(f, 10)

		local numBg = Instance.new("Frame", f)
		numBg.Size = UDim2.new(0, 36, 0, 36)
		numBg.Position = UDim2.new(0, 10, 0.5, -18)
		numBg.BackgroundColor3 = CLR.BG2
		numBg.ZIndex = f.ZIndex + 1
		corner(numBg, 18)

		local num = Instance.new("TextLabel", numBg)
		num.Size = UDim2.new(1, 0, 1, 0)
		num.BackgroundTransparency = 1
		num.Text = tostring(i)
		num.TextColor3 = CLR.GOLD
		num.TextSize = 14
		num.Font = Enum.Font.GothamBold

		if ped.ArtifactIndex and ped.ArtifactName then
			local rCol = cfg.Rarity.Color[ped.Rarity] or CLR.TXT
			local stars = string.rep(">", TIER_STARS[ped.Rarity] or 1) .. string.rep("-", 4 - (TIER_STARS[ped.Rarity] or 1))

			local nm = Instance.new("TextLabel", f)
			nm.Size = UDim2.new(1, -160, 0, 22)
			nm.Position = UDim2.new(0, 56, 0, 8)
			nm.BackgroundTransparency = 1
			nm.Text = ped.ArtifactName
			nm.TextColor3 = rCol
			nm.TextSize = 15
			nm.Font = Enum.Font.GothamBold
			nm.TextXAlignment = Enum.TextXAlignment.Left
			nm.TextTruncate = Enum.TextTruncate.AtEnd
			nm.TextStrokeColor3 = Color3.fromRGB(0,0,0)
			nm.TextStrokeTransparency = 0.75

			local dt = Instance.new("TextLabel", f)
			dt.Size = UDim2.new(1, -160, 0, 16)
			dt.Position = UDim2.new(0, 56, 0, 34)
			dt.BackgroundTransparency = 1
			dt.Text = stars .. " " .. (cfg.Rarity.DisplayName[ped.Rarity] or "") .. " " .. math.floor((ped.Integrity or 0) * 100) .. "%"
			dt.TextColor3 = CLR.TXT_D
			dt.TextSize = 12
			dt.Font = Enum.Font.Gotham
			dt.TextXAlignment = Enum.TextXAlignment.Left

			local rb = cardBtn(f, "X", CLR.RED, 34, 30)
			rb.Position = UDim2.new(1, -18, 0.5, 0)
			rb.AnchorPoint = Vector2.new(1, 0.5)
			rb.TextSize = 16
			rb.TextColor3 = CLR.WHT
			rb.ZIndex = f.ZIndex + 5
			rb.MouseButton1Click:Connect(function()
				evRemove:FireServer(i)
			end)
		else
			local em = Instance.new("TextLabel", f)
			em.Size = UDim2.new(1, -90, 0, 20)
			em.Position = UDim2.new(0, 56, 0, 8)
			em.BackgroundTransparency = 1
			em.Text = "Пусто"
			em.TextColor3 = CLR.TXT
			em.TextSize = 15
			em.Font = Enum.Font.GothamBold
			em.TextXAlignment = Enum.TextXAlignment.Left

			local sub = Instance.new("TextLabel", f)
			sub.Size = UDim2.new(1, -90, 0, 16)
			sub.Position = UDim2.new(0, 56, 0, 34)
			sub.BackgroundTransparency = 1
			sub.Text = "Нажми + чтобы разместить"
			sub.TextColor3 = CLR.TXT_D
			sub.TextSize = 12
			sub.Font = Enum.Font.Gotham
			sub.TextXAlignment = Enum.TextXAlignment.Left

			local pb = cardBtn(f, "+", CLR.GRN, 34, 30)
			pb.Position = UDim2.new(1, -18, 0.5, 0)
			pb.AnchorPoint = Vector2.new(1, 0.5)
			pb.TextSize = 18
			pb.TextColor3 = CLR.WHT
			pb.ZIndex = f.ZIndex + 5
			pb.MouseButton1Click:Connect(function()
				openArtifactPicker(i)
			end)
		end
	end
end

function openArtifactPicker(pedIndex)
	if pickerFrame then pickerFrame:Destroy() end

	pickerFrame = Instance.new("Frame")
	pickerFrame.Name = "ArtifactPicker"
	pickerFrame.Size = UDim2.new(0, 380, 0, 340)
	pickerFrame.Position = UDim2.new(0.5, -190, 0.5, -170)
	pickerFrame.BackgroundColor3 = CLR.BG
	pickerFrame.ZIndex = museumFrame.ZIndex + 50
	pickerFrame.Visible = true
	pickerFrame.Parent = gui
	pickerFrame:SetAttribute("PedIndex", pedIndex)
	corner(pickerFrame, 12)

	local pgGrad = Instance.new("UIGradient", pickerFrame)
	pgGrad.Rotation = 90
	pgGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(28, 24, 20)),
		ColorSequenceKeypoint.new(1, CLR.BG),
	})

	stroke(pickerFrame, CLR.GOLD, 2)

	headerBar(pickerFrame, "ВЫБОР АРТЕФАКТА", CLR.GOLD, function()
		if pickerFrame then pickerFrame:Destroy() pickerFrame = nil end
	end)

	local scroll = Instance.new("ScrollingFrame", pickerFrame)
	scroll.Size = UDim2.new(1, -16, 1, -52)
	scroll.Position = UDim2.new(0, 8, 0, 48)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarThickness = 3
	scroll.ScrollBarImageColor3 = CLR.GOLD_D
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y

	local lay = Instance.new("UIListLayout", scroll)
	lay.FillDirection = Enum.FillDirection.Vertical
	lay.Padding = UDim.new(0, 4)
	lay.SortOrder = Enum.SortOrder.LayoutOrder

	local anyAdded = false
	for i = 1, #state.Artifacts do
		local art = state.Artifacts[i]
		if art then
			local placed = false
			for _, ped in ipairs(state.Pedestals) do
				if ped.ArtifactIndex == i then placed = true break end
			end
			if not placed then
				anyAdded = true
				local rCol = cfg.Rarity.Color[art.Rarity] or CLR.TXT
				local artName = art.Name or art.ArtifactName or ("Item #" .. i)
				local stars = string.rep(">", TIER_STARS[art.Rarity] or 1) .. string.rep("-", 4 - (TIER_STARS[art.Rarity] or 1))

				local af = Instance.new("TextButton", scroll)
				af.Size = UDim2.new(1, 0, 0, 44)
				af.BackgroundColor3 = CLR.CARD
				af.Text = ""
				af.LayoutOrder = i
				af.AutoButtonColor = false
				corner(af, 6)

				local ind = Instance.new("Frame", af)
				ind.Size = UDim2.new(0, 3, 0, 28)
				ind.Position = UDim2.new(0, 8, 0.5, -14)
				ind.BackgroundColor3 = rCol
				corner(ind, 1)

				local an = Instance.new("TextLabel", af)
				an.Size = UDim2.new(1, -20, 0, 18)
				an.Position = UDim2.new(0, 18, 0, 4)
				an.BackgroundTransparency = 1
				an.Text = artName
				an.TextColor3 = rCol
				an.TextSize = 14
				an.Font = Enum.Font.GothamBold
				an.TextXAlignment = Enum.TextXAlignment.Left
				an.TextTruncate = Enum.TextTruncate.AtEnd

				local ad = Instance.new("TextLabel", af)
				ad.Size = UDim2.new(1, -20, 0, 12)
				ad.Position = UDim2.new(0, 18, 0, 24)
				ad.BackgroundTransparency = 1
				ad.Text = stars .. " " .. (cfg.Rarity.DisplayName[art.Rarity] or "") .. "  " .. math.floor((art.Integrity or 0) * 100) .. "%"
				ad.TextColor3 = CLR.TXT_D
				ad.TextSize = 11
				ad.Font = Enum.Font.Gotham
				ad.TextXAlignment = Enum.TextXAlignment.Left

				af.MouseEnter:Connect(function() tw(af, 0.1, {BackgroundColor3 = CLR.CARD_H}):Play() end)
				af.MouseLeave:Connect(function() tw(af, 0.1, {BackgroundColor3 = CLR.CARD}):Play() end)

				local ai = i
				af.MouseButton1Click:Connect(function()
					evPlace:FireServer(pedIndex, ai)
					if pickerFrame then pickerFrame:Destroy() pickerFrame = nil end
				end)
			end
		end
	end

	if not anyAdded then
		local e = Instance.new("TextLabel", scroll)
		e.Size = UDim2.new(1, 0, 0, 50)
		e.BackgroundTransparency = 1
		e.Text = "Нет артефактов\nСкопай курган"
		e.TextColor3 = CLR.TXT_D
		e.TextSize = 14
		e.Font = Enum.Font.Gotham
		e.TextWrapped = true
	end
end

local function rebuildLocPanel()
	if not locFrame then return end
	local scroll = locFrame:FindFirstChild("LocScroll")
	if not scroll then return end

	for _, ch in scroll:GetChildren() do
		if ch:IsA("Frame") then ch:Destroy() end
	end

	for idx, loc in musCfg.Locations do
		local unlocked = state.UnlockedLocations[loc.Id]
		local f = Instance.new("Frame", scroll)
		f.Size = UDim2.new(1, 0, 0, 64)
		f.BackgroundColor3 = unlocked and Color3.fromRGB(22, 42, 22) or CLR.CARD
		f.LayoutOrder = idx
		f.ZIndex = scroll.ZIndex + 1
		corner(f, 8)

		local nm = Instance.new("TextLabel", f)
		nm.Size = UDim2.new(1, -180, 1, 0)
		nm.Position = UDim2.new(0, 12, 0, 0)
		nm.BackgroundTransparency = 1
		nm.Text = loc.Name
		nm.TextColor3 = unlocked and CLR.GRN or CLR.TXT
		nm.TextSize = 16
		nm.Font = Enum.Font.GothamBold
		nm.TextXAlignment = Enum.TextXAlignment.Left

		if unlocked then
			local lbl = Instance.new("TextLabel", f)
			lbl.Size = UDim2.new(0, 96, 0, 28)
			lbl.Position = UDim2.new(1, -110, 0.5, -14)
			lbl.BackgroundColor3 = Color3.fromRGB(25, 55, 25)
			lbl.Text = "ОТКРЫТО"
			lbl.TextColor3 = CLR.GRN
			lbl.TextSize = 12
			lbl.Font = Enum.Font.GothamBold
			corner(lbl, 6)
		else
			local costStr = tostring(loc.Cost)
			local canBuy = (loc.Currency == "Coins") and (playerCoins >= loc.Cost) or (loc.Currency == "Diamonds") and (playerDiamonds >= loc.Cost) or false
			local btnCol = canBuy and CLR.BLUE or Color3.fromRGB(70, 65, 58)

			local cb = cardBtn(f, costStr, btnCol, 110, 32)
			cb.Position = UDim2.new(1, -18, 0.5, 0)
			cb.AnchorPoint = Vector2.new(1, 0.5)
			cb.TextSize = 15
			cb.TextColor3 = CLR.WHT
			cb.ZIndex = f.ZIndex + 5

			if canBuy then
				cb.MouseButton1Click:Connect(function()
					evPurchaseLoc:FireServer(loc.Id)
				end)
			else
				cb.TextColor3 = CLR.WHT
				cb.TextTransparency = 0.25
			end

			local curBg = Instance.new("Frame", f)
			curBg.Size = UDim2.new(0, 32, 0, 32)
			curBg.Position = UDim2.new(1, -52, 0.5, -16)
			curBg.BackgroundColor3 = Color3.fromRGB(35, 32, 28)
			corner(curBg, 8)

			if loc.Currency == "Coins" then
				local coinDot = Instance.new("Frame", curBg)
				coinDot.Size = UDim2.new(0, 20, 0, 20)
				coinDot.Position = UDim2.new(0.5, -10, 0.5, -10)
				coinDot.BackgroundColor3 = CLR.GOLD
				coinDot.Rotation = 0
				corner(coinDot, 10)
			else
				local diamond = Instance.new("Frame", curBg)
				diamond.Size = UDim2.new(0, 18, 0, 18)
				diamond.Position = UDim2.new(0.5, -9, 0.5, -9)
				diamond.BackgroundColor3 = CLR.BLUE
				diamond.Rotation = 45
				corner(diamond, 2)
				local shine = Instance.new("Frame", diamond)
				shine.Size = UDim2.new(0, 6, 0, 6)
				shine.Position = UDim2.new(0, 4, 0, 3)
				shine.BackgroundColor3 = Color3.fromRGB(220,220,255)
				shine.BackgroundTransparency = 0.0
				corner(shine, 2)
			end
		end
	end
end

function toggleMuseum()
	if not guiReady or not museumFrame then return end
	local vis = not museumFrame.Visible
	if vis and locFrame then locFrame.Visible = false end
	if vis and pickerFrame then pickerFrame:Destroy() pickerFrame = nil end
	museumFrame.Visible = vis
	if vis then
		evMuseumInteract:FireServer()
		buildPedestals()
	end
	updatePedestalHighlights()
end

function toggleLocations()
	if not guiReady or not locFrame then return end
	local vis = not locFrame.Visible
	if vis and museumFrame then museumFrame.Visible = false end
	if vis and pickerFrame then pickerFrame:Destroy() pickerFrame = nil end
	locFrame.Visible = vis
	updatePedestalHighlights()
	if vis then
		rebuildLocPanel()
	end
end

evMuseumState.OnClientEvent:Connect(function(s)
	state.Pedestals = s.Pedestals or state.Pedestals
	state.Income = s.Income or state.Income
	state.Level = s.Level or state.Level
	if s.Artifacts then
		state.Artifacts = s.Artifacts
	end
	buildPedestals()
	updatePedestalHighlights()
	if museumFrame and museumFrame.Visible then
		local il = museumFrame:FindFirstChild("IncomeLabel", true)
		if il then il.Text = math.floor(state.Income * 60) .. " / мин" end
	end
	if pickerFrame and pickerFrame.Parent then
		local scroll = pickerFrame:FindFirstChild("ScrollingFrame") or pickerFrame:FindFirstChildWhichIsA("ScrollingFrame")
		if scroll then
			for _, ch in scroll:GetChildren() do
				if ch:IsA("TextButton") then ch:Destroy() end
			end
			local lay = scroll:FindFirstChildOfClass("UIListLayout")
			local pedIdx = pickerFrame:GetAttribute("PedIndex")
			if pedIdx then
				for i = 1, #state.Artifacts do
					local art = state.Artifacts[i]
					if art then
						local placed = false
						for _, ped in ipairs(state.Pedestals) do
							if ped.ArtifactIndex == i then placed = true break end
						end
						if not placed then
							local rCol = cfg.Rarity.Color[art.Rarity] or CLR.TXT
							local artName = art.Name or art.ArtifactName or ("Item #" .. i)
							local stars = string.rep(">", TIER_STARS[art.Rarity] or 1) .. string.rep("-", 4 - (TIER_STARS[art.Rarity] or 1))
							local af = Instance.new("TextButton", scroll)
							af.Size = UDim2.new(1, 0, 0, 40)
							af.BackgroundColor3 = CLR.CARD
							af.Text = ""
							af.LayoutOrder = i
							af.AutoButtonColor = false
							corner(af, 6)
							local ind = Instance.new("Frame", af)
							ind.Size = UDim2.new(0, 3, 0, 24)
							ind.Position = UDim2.new(0, 6, 0.5, -12)
							ind.BackgroundColor3 = rCol
							corner(ind, 1)
							local an = Instance.new("TextLabel", af)
							an.Size = UDim2.new(1, -18, 0, 16)
							an.Position = UDim2.new(0, 14, 0, 4)
							an.BackgroundTransparency = 1
							an.Text = artName
							an.TextColor3 = rCol
							an.TextSize = 13
							an.Font = Enum.Font.GothamBold
							an.TextXAlignment = Enum.TextXAlignment.Left
							local ad = Instance.new("TextLabel", af)
							ad.Size = UDim2.new(1, -18, 0, 12)
							ad.Position = UDim2.new(0, 14, 0, 22)
							ad.BackgroundTransparency = 1
							ad.Text = stars .. " " .. (cfg.Rarity.DisplayName[art.Rarity] or "") .. " " .. math.floor((art.Integrity or 0) * 100) .. "%"
							ad.TextColor3 = CLR.TXT_D
							ad.TextSize = 11
							ad.Font = Enum.Font.Gotham
							ad.TextXAlignment = Enum.TextXAlignment.Left
							af.MouseEnter:Connect(function() tw(af, 0.1, {BackgroundColor3 = CLR.CARD_H}):Play() end)
							af.MouseLeave:Connect(function() tw(af, 0.1, {BackgroundColor3 = CLR.CARD}):Play() end)
							local ai = i
							af.MouseButton1Click:Connect(function()
								evPlace:FireServer(pedIdx, ai)
								if pickerFrame then pickerFrame:Destroy() pickerFrame = nil end
							end)
						end
					end
				end
			end
		end
	end
end)

evCurrency.OnClientEvent:Connect(function(s)
	if s.Coins then playerCoins = s.Coins end
	if s.Diamonds then playerDiamonds = s.Diamonds end
	if gui then
		local hc = gui:FindFirstChild("HudCurrency")
		if hc then
			local ct = hc:FindFirstChild("CoinText")
			if ct then ct.Text = tostring(math.floor(playerCoins)) end
			local dt = hc:FindFirstChild("DiamText")
			if dt then dt.Text = tostring(math.floor(playerDiamonds)) end
		end
	end
end)

evLocState.OnClientEvent:Connect(function(s)
	state.UnlockedLocations[s.LocationId] = s.Unlocked
	if locFrame and locFrame.Visible then rebuildLocPanel() end
end)

local UIController = require(script.Parent:WaitForChild("UIController"))

task.spawn(function()
	gui = Instance.new("ScreenGui")
	gui.Name = "MuseumGui"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = plr:WaitForChild("PlayerGui")

	createMuseumGUI()
	createLocationGUI()

	local hudCur = Instance.new("Frame")
	hudCur.Name = "HudCurrency"
	hudCur.AnchorPoint = Vector2.new(1, 1)
	hudCur.Position = UDim2.new(1, -10, 1, -10)
	hudCur.Size = UDim2.new(0, 160, 0, 36)
	hudCur.BackgroundColor3 = Color3.fromRGB(30, 27, 22)
	hudCur.BackgroundTransparency = 0.15
	hudCur.Parent = gui
	Instance.new("UICorner", hudCur).CornerRadius = UDim.new(0, 8)
	local hcs = Instance.new("UIStroke", hudCur)
	hcs.Color = CLR.GOLD
	hcs.Transparency = 0.5
	hcs.Thickness = 1

	local coinBg = Instance.new("Frame", hudCur)
	coinBg.Size = UDim2.new(0, 20, 0, 20)
	coinBg.Position = UDim2.new(0, 10, 0.5, -10)
	coinBg.BackgroundColor3 = CLR.GOLD
	Instance.new("UICorner", coinBg).CornerRadius = UDim.new(0, 10)

	local coinTxt = Instance.new("TextLabel", hudCur)
	coinTxt.Name = "CoinText"
	coinTxt.Size = UDim2.new(0, 60, 1, 0)
	coinTxt.Position = UDim2.new(0, 34, 0, 0)
	coinTxt.BackgroundTransparency = 1
	coinTxt.Text = "0"
	coinTxt.TextColor3 = CLR.WHT
	coinTxt.TextSize = 15
	coinTxt.Font = Enum.Font.GothamBold
	coinTxt.TextXAlignment = Enum.TextXAlignment.Left

	local diamBg = Instance.new("Frame", hudCur)
	diamBg.Size = UDim2.new(0, 16, 0, 16)
	diamBg.Position = UDim2.new(0, 100, 0.5, -8)
	diamBg.BackgroundColor3 = CLR.BLUE
	diamBg.Rotation = 45
	Instance.new("UICorner", diamBg).CornerRadius = UDim.new(0, 1)

	local diamTxt = Instance.new("TextLabel", hudCur)
	diamTxt.Name = "DiamText"
	diamTxt.Size = UDim2.new(0, 50, 1, 0)
	diamTxt.Position = UDim2.new(0, 120, 0, 0)
	diamTxt.BackgroundTransparency = 1
	diamTxt.Text = "0"
	diamTxt.TextColor3 = CLR.WHT
	diamTxt.TextSize = 15
	diamTxt.Font = Enum.Font.GothamBold
	diamTxt.TextXAlignment = Enum.TextXAlignment.Left

	guiReady = true

	UIController.SetMuseumToggle(toggleMuseum)
	UIController.SetLocationToggle(toggleLocations)
	UIController.SetReady()

	UIS.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.KeyCode == Enum.KeyCode.M then toggleMuseum()
		elseif input.KeyCode == Enum.KeyCode.L then toggleLocations() end
	end)
end)

return {
	ToggleMuseum = function() toggleMuseum() end,
	ToggleLocations = function() toggleLocations() end,
}