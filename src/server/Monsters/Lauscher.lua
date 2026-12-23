-- DER LAUSCHER
-- Blind. Hört Rennen von weit her, Gehen aus mittlerer Entfernung und
-- Schleichen (C) gar nicht. Auch aufgehende Türen lockt ihn an.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Floor = require(ReplicatedStorage.Shared.Build.Floor)
local Base = require(script.Parent.Base)

local Lauscher = {}
Lauscher.__index = Lauscher
setmetatable(Lauscher, { __index = Base })

local DEF = Config.Monsters.Lauscher

function Lauscher.new(run, model, startPos)
	local self = setmetatable(Base.new(run, model, "Lauscher", DEF, startPos), Lauscher)
	self.state = "Wander"
	self.noise = nil
	self.sniff = 0
	self.replan = 0
	self.clicks = Sounds.make("LauscherClick", self.root, { 8, 90 })
	if self.clicks then
		self.clicks:Play()
	end
	return self
end

-- Lautestes Geräusch in Hörweite
function Lauscher:listen()
	local best, bestScore = nil, 0
	for _, p in ipairs(self.run:alivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and not p:GetAttribute("Hidden") then
			local v = hrp.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local radius = 0
			if speed > Config.WalkSpeed + 2 then
				radius = DEF.HearSprint
			elseif speed > Config.CrouchSpeed + 1.5 then
				radius = DEF.HearWalk
			end
			if math.abs(v.Y) > 20 then
				radius = math.max(radius, DEF.HearWalk * 1.5) -- Landung nach einem Sprung
			end
			local d = (hrp.Position - self.pos).Magnitude
			if d < radius then
				local score = radius - d
				if score > bestScore then
					best, bestScore = hrp.Position, score
				end
			end
		end
	end
	-- Geräusche aus der Etage (z. B. Türen)
	local ev = self.run:recentNoise()
	if ev and (ev - self.pos).Magnitude < 45 and not best then
		best = ev
	end
	return best
end

function Lauscher:step(dt)
	local heard = self:listen()
	if heard then
		if self.state ~= "Hunt" then
			Sounds.play("LauscherShriek", self.root, { 12, 140 })
		end
		self.state = "Hunt"
		self.noise = heard
	end

	if self.state == "Hunt" then
		self.replan -= dt
		local sameCell = Floor.cellAt(self.layout, self.noise) == self:cell()
		if sameCell then
			self.path = {}
			if self:moveDirect(dt, self.noise, DEF.HuntSpeed) < 1.5 then
				self.state = "Sniff"
				self.sniff = 2.5
			end
		else
			if self.replan <= 0 or #self.path == 0 then
				self.replan = 0.35
				self:planTo(self.noise)
			end
			if self:follow(dt, DEF.HuntSpeed) then
				self.state = "Sniff"
				self.sniff = 2.5
			end
		end
	elseif self.state == "Sniff" then
		self.speed = 0
		self.sniff -= dt
		self.yaw += math.sin(os.clock() * 3) * dt
		if self.sniff <= 0 then
			self.state = "Wander"
		end
	else
		if #self.path == 0 then
			local c = self:randomCellNear(self:cell() or self.layout.start, 4)
			self:planTo(Floor.center(self.layout, c))
		end
		self:follow(dt, DEF.WanderSpeed)
	end

	self.run:forceDoors(self.pos, 6)

	for _, p in ipairs(self.run:alivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and not p:GetAttribute("Hidden") then
			local flat = Vector3.new(hrp.Position.X - self.pos.X, 0, hrp.Position.Z - self.pos.Z)
			if flat.Magnitude < DEF.KillRange and math.abs(hrp.Position.Y - self.pos.Y) < 10 then
				self.run:kill(p, "Lauscher", self.model)
				self.state = "Sniff"
				self.sniff = 3
				break
			end
		end
	end
	if self.clicks then
		self.clicks.PlaybackSpeed = self.state == "Hunt" and 1.8 or 1
	end
	self:apply(dt)
end

return Lauscher
