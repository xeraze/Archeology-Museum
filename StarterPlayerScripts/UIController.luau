local UIController = {}
local ready = false
local museumFn = nil
local locationFn = nil
local queued = {}

local function flush()
	if not ready then return end
	for _, tag in queued do
		if tag == "Museum" and museumFn then museumFn() end
		if tag == "Locations" and locationFn then locationFn() end
	end
	table.clear(queued)
end

function UIController.SetMuseumToggle(fn)
	museumFn = fn
	flush()
end

function UIController.SetLocationToggle(fn)
	locationFn = fn
	flush()
end

function UIController.ToggleMuseum()
	if museumFn then
		museumFn()
	else
		table.insert(queued, "Museum")
	end
end

function UIController.ToggleLocations()
	if locationFn then
		locationFn()
	else
		table.insert(queued, "Locations")
	end
end

function UIController.SetReady()
	ready = true
end

function UIController.IsReady()
	return ready
end

return UIController