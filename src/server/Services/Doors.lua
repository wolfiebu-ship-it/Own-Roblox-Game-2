-- Zimmertüren (Flügeltüren) und Aufzugs-Schiebetüren.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Doors = {}

-- Ursprüngliche CFrames merken (Teil -> CFrame)
local original = setmetatable({}, { __mode = "k" })
local busy = setmetatable({}, { __mode = "k" })

local function partsOf(root)
	local list = { root }
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("BasePart") then
			table.insert(list, d)
		end
	end
	return list
end

local function remember(parts)
	for _, p in ipairs(parts) do
		if not original[p] then
			original[p] = p.CFrame
		end
	end
end

-- Animiert eine Liste von Teilen: f(alpha, originalCF) -> neues CFrame
local function animate(parts, duration, f)
	local t = 0
	while t < duration do
		t += RunService.Heartbeat:Wait()
		local a = math.clamp(t / duration, 0, 1)
		a = a * a * (3 - 2 * a) -- weich
		for _, p in ipairs(parts) do
			if p.Parent then
				p.CFrame = f(a, original[p])
			end
		end
	end
end

---------------------------------------------------------------------------
-- Flügeltüren
---------------------------------------------------------------------------
function Doors.isOpen(door)
	return door:GetAttribute("Open") == true
end

function Doors.set(door, open, byMonster)
	if busy[door] or Doors.isOpen(door) == open or not door.Parent then
		return
	end
	busy[door] = true
	door:SetAttribute("Open", open)
	local leaves = {}
	for _, leaf in ipairs(door:GetChildren()) do
		if leaf:IsA("BasePart") and leaf:GetAttribute("Side") then
			table.insert(leaves, leaf)
		end
	end
	local jobs = {}
	for _, leaf in ipairs(leaves) do
		local parts = partsOf(leaf)
		remember(parts)
		local side = leaf:GetAttribute("Side")
		local base = original[leaf]
		local hinge = base * CFrame.new(side * leaf.Size.X / 2, 0, 0)
		local angle = math.rad(side * 100)
		table.insert(jobs, { parts = parts, hinge = hinge, angle = angle })
		for _, p in ipairs(parts) do
			p.CanCollide = (not open) and p == leaf
		end
	end
	Sounds.play(byMonster and "DoorBang" or "DoorCreak", door:FindFirstChild("PromptPart"), { 8, 90 })
	local prompt = door:FindFirstChild("PromptPart") and door.PromptPart:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = open and "Schließen" or "Öffnen"
	end
	local duration = byMonster and 0.18 or 0.45
	local threads = 0
	for _, job in ipairs(jobs) do
		threads += 1
		task.spawn(function()
			animate(job.parts, duration, function(a, orig)
				local amount = open and a or (1 - a)
				local rot = job.hinge * CFrame.Angles(0, job.angle * amount, 0) * job.hinge:Inverse()
				return rot * orig
			end)
			threads -= 1
		end)
	end
	while threads > 0 do
		task.wait()
	end
	-- geöffnete Türen sind durchlässig
	for _, job in ipairs(jobs) do
		job.parts[1].CanCollide = not open
	end
	busy[door] = nil
end

function Doors.toggle(door)
	task.spawn(Doors.set, door, not Doors.isOpen(door), false)
end

-- Monster öffnen geschlossene Türen in ihrer Nähe mit Gewalt
function Doors.forceNear(doorsFolder, pos, radius)
	if not doorsFolder then
		return
	end
	for _, door in ipairs(doorsFolder:GetChildren()) do
		if not Doors.isOpen(door) and not busy[door] then
			local pp = door:FindFirstChild("PromptPart")
			if pp and (pp.Position - pos).Magnitude < radius then
				task.spawn(Doors.set, door, true, true)
			end
		end
	end
end

---------------------------------------------------------------------------
-- Aufzug
---------------------------------------------------------------------------
function Doors.elevatorIsOpen(cab)
	return cab:GetAttribute("DoorsOpen") ~= false
end

function Doors.elevator(cab, open, instant)
	local folder = cab:FindFirstChild("Doors")
	if not folder then
		return
	end
	if cab:GetAttribute("DoorsOpen") == open and not instant then
		return
	end
	cab:SetAttribute("DoorsOpen", open)
	local jobs = {}
	for _, door in ipairs(folder:GetChildren()) do
		local parts = partsOf(door)
		remember(parts)
		local side = door:GetAttribute("Side") or 1
		table.insert(jobs, { parts = parts, offset = original[door].RightVector * side * (door.Size.X - 0.3) })
		door.CanCollide = not open
	end
	if not instant then
		Sounds.play("ElevatorDoors", cab:FindFirstChild("Floor"), { 10, 80 })
	end
	local duration = instant and 0 or 1.4
	local threads = 0
	for _, job in ipairs(jobs) do
		threads += 1
		task.spawn(function()
			if duration <= 0 then
				for _, p in ipairs(job.parts) do
					p.CFrame = (open and (original[p] + job.offset) or original[p])
				end
			else
				animate(job.parts, duration, function(a, orig)
					local amount = open and a or (1 - a)
					return orig + job.offset * amount
				end)
			end
			threads -= 1
		end)
	end
	while threads > 0 do
		task.wait()
	end
end

return Doors
