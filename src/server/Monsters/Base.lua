-- Gemeinsame Bewegung, Pfadsuche und Wahrnehmung aller Monster.
-- Monster bewegen sich über das Zellen-Raster der Etage (Breitensuche),
-- nicht über Physik. Das ist schnell, zuverlässig und bleibt nie hängen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Floor = require(ReplicatedStorage.Shared.Build.Floor)

local Base = {}
Base.__index = Base

function Base.new(run, model, kind, def, startPos)
	local self = setmetatable({}, Base)
	self.run = run
	self.layout = run.layout
	self.model = model
	self.kind = kind
	self.def = def
	self.root = model.PrimaryPart
	self.hip = def.HipHeight or 5
	self.pos = Vector3.new(startPos.X, run.layout.origin.Y, startPos.Z)
	self.yaw = 0
	self.path = {}
	self.speed = 0
	self.alive = true
	self:apply(0)
	return self
end

function Base:apply(dt)
	local cf = CFrame.new(self.pos + Vector3.new(0, self.hip, 0)) * CFrame.Angles(0, self.yaw, 0)
	if self.bob then
		cf = cf * CFrame.new(0, math.sin(os.clock() * 6) * self.bob, 0)
	end
	self.root.CFrame = cf
	self.model:SetAttribute("Speed", self.speed)
	local _ = dt
end

function Base:cell()
	return Floor.cellAt(self.layout, self.pos)
end

-- Weg zu einer Weltposition planen
function Base:planTo(target)
	local from = self:cell()
	local to = Floor.cellAt(self.layout, target)
	self.path = {}
	if not from or not to then
		return false
	end
	local cells = Floor.path(self.layout, from, to)
	if not cells then
		return false
	end
	local pts = Floor.waypoints(self.layout, cells)
	-- erste Zellmitte überspringen, wenn wir schon drin sind
	if #pts > 1 then
		table.remove(pts, 1)
	end
	pts[#pts] = Vector3.new(target.X, self.layout.origin.Y, target.Z)
	self.path = pts
	return true
end

-- Ein Stück dem Pfad folgen. Gibt true zurück, wenn das Ziel erreicht ist.
function Base:follow(dt, speed)
	self.speed = speed
	local remaining = speed * dt
	while remaining > 0 and #self.path > 0 do
		local wp = self.path[1]
		local delta = Vector3.new(wp.X - self.pos.X, 0, wp.Z - self.pos.Z)
		local d = delta.Magnitude
		if d < 0.05 then
			table.remove(self.path, 1)
		else
			local stepLen = math.min(d, remaining)
			self.pos += delta / d * stepLen
			remaining -= stepLen
			self:turnTo(delta, dt)
			if stepLen >= d - 0.01 then
				table.remove(self.path, 1)
			end
		end
	end
	return #self.path == 0
end

function Base:turnTo(dir, dt)
	if dir.Magnitude < 0.01 then
		return
	end
	local target = math.atan2(-dir.X, -dir.Z)
	local diff = (target - self.yaw + math.pi) % (2 * math.pi) - math.pi
	local maxTurn = 7 * dt
	self.yaw += math.clamp(diff, -maxTurn, maxTurn)
end

-- direkt auf einen Punkt zu (für die letzten Meter)
function Base:moveDirect(dt, target, speed)
	self.speed = speed
	local delta = Vector3.new(target.X - self.pos.X, 0, target.Z - self.pos.Z)
	local d = delta.Magnitude
	if d > 0.05 then
		self.pos += delta / d * math.min(d, speed * dt)
		self:turnTo(delta, dt)
	end
	return d
end

-- Sichtlinie zwischen zwei Punkten (Wände, Türen, Möbel blockieren)
function Base:lineOfSight(from, to)
	local result = workspace:Raycast(from, to - from, self.run:sightParams())
	return result == nil
end

function Base:eyePos()
	return self.pos + Vector3.new(0, self.hip * 1.7, 0)
end

function Base:randomCellNear(center, radius)
	local list = {}
	for _, c in ipairs(self.layout.cells) do
		if math.abs(c.i - center.i) + math.abs(c.j - center.j) <= radius then
			table.insert(list, c)
		end
	end
	return list[math.random(1, #list)]
end

function Base:destroy()
	self.alive = false
	if self.model then
		self.model:Destroy()
	end
end

return Base
