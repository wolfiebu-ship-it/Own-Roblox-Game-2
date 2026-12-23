-- DIE PUPPE
-- Bewegt sich nur, wenn KEIN Spieler sie ansieht. Im Dunkeln erkennt man sie
-- nur aus der Nähe – mit Taschenlampe aus großer Entfernung. Wenn man
-- wieder hinsieht, steht sie still … nur der Kopf ist jedes Mal anders geneigt.
-- Gruppen sind hier im Vorteil: einer schaut, die anderen suchen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Floor = require(ReplicatedStorage.Shared.Build.Floor)
local Base = require(script.Parent.Base)

local Puppe = {}
Puppe.__index = Puppe
setmetatable(Puppe, { __index = Base })

local DEF = Config.Monsters.Puppe

function Puppe.new(run, model, startPos)
	local self = setmetatable(Base.new(run, model, "Puppe", DEF, startPos), Puppe)
	self.watched = true
	self.moved = false
	self.replan = 0
	self.pause = 0
	local head = model:FindFirstChild("Head")
	self.headJoint = head and head:FindFirstChildOfClass("Motor6D")
	self.headBase = self.headJoint and self.headJoint.C0
	return self
end

-- Sieht irgendein lebender Spieler die Puppe gerade?
function Puppe:isObserved()
	local chest = self.pos + Vector3.new(0, self.hip + 1.2, 0)
	for _, p in ipairs(self.run:alivePlayers()) do
		if not p:GetAttribute("Hidden") then
			local look = self.run:lookOf(p)
			if look then
				local origin, dir = look.origin, look.dir
				local to = chest - origin
				local d = to.Magnitude
				local range = p:GetAttribute("Flashlight") and DEF.SeeRangeLit or DEF.SeeRangeDark
				if d < range and dir:Dot(to.Unit) > 0.6 and self:lineOfSight(origin, chest) then
					return true
				end
			end
		end
	end
	return false
end

function Puppe:nearestTarget()
	local best, bestD = nil, math.huge
	for _, p in ipairs(self.run:alivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and not p:GetAttribute("Hidden") then
			local d = (hrp.Position - self.pos).Magnitude
			if d < bestD then
				best, bestD = hrp, d
			end
		end
	end
	return best
end

function Puppe:step(dt)
	local observed = self:isObserved()
	if observed then
		if self.moved then
			-- erstarrt – mit neu geneigtem Kopf
			self.moved = false
			Sounds.play("PuppeCrack", self.root, { 8, 70 })
			if self.headJoint then
				self.headJoint.C0 = self.headBase * CFrame.Angles(math.rad(math.random(-20, 20)), math.rad(math.random(-40, 40)), math.rad(math.random(-35, 35)))
			end
		end
		self.speed = 0
		self:apply(dt)
		return
	end

	local hrp = self:nearestTarget()
	if hrp then
		self.moved = true
		local sameCell = Floor.cellAt(self.layout, hrp.Position) == self:cell()
		if sameCell then
			self.path = {}
			self:moveDirect(dt, hrp.Position, DEF.Speed)
		else
			self.replan -= dt
			if self.replan <= 0 or #self.path == 0 then
				self.replan = 0.5
				self:planTo(hrp.Position)
			end
			self:follow(dt, DEF.Speed)
		end
		-- Puppe schaut immer zum Ziel
		self:turnTo(hrp.Position - self.pos, dt * 3)
	else
		-- alle versteckt: langsam herumschleichen
		if #self.path == 0 then
			local c = self.layout.cells[math.random(1, #self.layout.cells)]
			self:planTo(Floor.center(self.layout, c))
		end
		self.moved = true
		self:follow(dt, DEF.Speed * 0.3)
	end

	self.run:forceDoors(self.pos, 6)

	for _, p in ipairs(self.run:alivePlayers()) do
		local h = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if h and not p:GetAttribute("Hidden") then
			local flat = Vector3.new(h.Position.X - self.pos.X, 0, h.Position.Z - self.pos.Z)
			if flat.Magnitude < DEF.KillRange and math.abs(h.Position.Y - self.pos.Y) < 10 then
				self.run:kill(p, "Puppe", self.model)
				break
			end
		end
	end
	self:apply(dt)
end

return Puppe
