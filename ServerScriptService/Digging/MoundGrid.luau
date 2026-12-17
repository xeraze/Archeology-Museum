--!strict

local MoundGrid = {}
MoundGrid.__index = MoundGrid

export type Cell = { X: number, Y: number, Surface: number }

export type Grid = typeof(setmetatable({} :: {
	Side: number,
	MaxDelta: number,
	Surface: { number },
	Floor: { number },
	Art: { boolean },
	Frozen: { boolean },
	MaxDepth: number,
	Exposed: boolean,
	ArtX: number,
	ArtY: number,
	Footprint: number,
	Queue: { number },
	Queued: { boolean },
	Head: number,
}, MoundGrid))

local function index(side: number, x: number, y: number): number
	return y * side + x + 1
end

function MoundGrid.new(side: number, maxDelta: number): Grid
	local surface: { number } = {}
	local floor: { number } = {}
	local art: { boolean } = {}
	local frozen: { boolean } = {}
	for i = 1, side * side do
		surface[i] = 0
		floor[i] = 0
		art[i] = false
		frozen[i] = false
	end
	return setmetatable({
		Side = side,
		MaxDelta = maxDelta,
		Surface = surface,
		Floor = floor,
		Art = art,
		Frozen = frozen,
		MaxDepth = 0,
		Exposed = false,
		ArtX = 0,
		ArtY = 0,
		Footprint = 1,
		Queue = {},
		Queued = {},
		Head = 1,
	}, MoundGrid)
end

function MoundGrid.SetArtifact(self: Grid, x0: number, y0: number, footprint: number, depth: number)
	self.ArtX = x0
	self.ArtY = y0
	self.Footprint = footprint
	for i = 1, self.Side * self.Side do
		self.Floor[i] = -depth
	end
	for dy = 0, footprint - 1 do
		for dx = 0, footprint - 1 do
			local x = x0 + dx
			local y = y0 + dy
			if x >= 0 and x < self.Side and y >= 0 and y < self.Side then
				self.Art[index(self.Side, x, y)] = true
			end
		end
	end
end

function MoundGrid.BuildHeap(self: Grid, height: number)
	local side = self.Side
	local x1 = self.ArtX
	local y1 = self.ArtY
	local x2 = self.ArtX + self.Footprint - 1
	local y2 = self.ArtY + self.Footprint - 1
	for y = 0, side - 1 do
		for x = 0, side - 1 do
			local d = math.max(x1 - x, x - x2, y1 - y, y - y2, 0)
			self.Surface[index(side, x, y)] = math.max(height - d, 0)
		end
	end
end

function MoundGrid.GetSurface(self: Grid, x: number, y: number): number?
	if x < 0 or x >= self.Side or y < 0 or y >= self.Side then
		return nil
	end
	return self.Surface[index(self.Side, x, y)]
end

local function enqueue(self: Grid, i: number)
	if not self.Queued[i] then
		self.Queued[i] = true
		table.insert(self.Queue, i)
	end
end

function MoundGrid.Dig(self: Grid, x: number, y: number, amount: number): { Cell }
	if x < 0 or x >= self.Side or y < 0 or y >= self.Side then
		return {}
	end
	local i = index(self.Side, x, y)
	if self.Frozen[i] then
		return {}
	end
	local newSurface = math.max(self.Surface[i] - amount, self.Floor[i])
	if newSurface == self.Surface[i] then
		return {}
	end
	self.Surface[i] = newSurface
	if self.Art[i] and newSurface <= self.Floor[i] then
		self.Exposed = true
		self.Frozen[i] = true
	end
	enqueue(self, i)
	return { { X = x, Y = y, Surface = newSurface } }
end

local OFFSETS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

function MoundGrid.HasWork(self: Grid): boolean
	return self.Head <= #self.Queue
end

function MoundGrid.QueueSize(self: Grid): number
	return #self.Queue - self.Head + 1
end

function MoundGrid.Step(self: Grid, budget: number): { Cell }
	local changed: { Cell } = {}
	local seen: { [number]: boolean } = {}
	local processed = 0
	local side = self.Side

	while processed < budget and self.Head <= #self.Queue do
		local i = self.Queue[self.Head]
		self.Head += 1
		self.Queued[i] = nil
		processed += 1

		if not self.Frozen[i] then
			local x = (i - 1) % side
			local y = (i - 1 - x) / side
			local here = self.Surface[i]

			for _, o in OFFSETS do
				local nx = x + o[1]
				local ny = y + o[2]
				if nx >= 0 and nx < side and ny >= 0 and ny < side then
					local ni = index(side, nx, ny)
					local nSurface = self.Surface[ni]
					if nSurface - here > self.MaxDelta and nSurface > self.Floor[ni] then
						self.Surface[ni] = nSurface - 1
						self.Surface[i] = self.Surface[i] + 1
						here = self.Surface[i]
						seen[ni] = true
						seen[i] = true
						enqueue(self, ni)
						enqueue(self, i)
					end
				end
			end
		end
	end

	if self.Head > 64 and self.Head > #self.Queue then
		table.clear(self.Queue)
		self.Head = 1
	end

	for i in seen do
		local x = (i - 1) % side
		local y = (i - 1 - x) / side
		table.insert(changed, { X = x, Y = y, Surface = self.Surface[i] })
	end
	return changed
end

return MoundGrid
