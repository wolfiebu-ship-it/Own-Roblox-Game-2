-- DER BLEICHE
-- Patrouilliert durch die Etage. Sieht er dich, jagt er dich. Mit
-- eingeschalteter Lampe sieht er dich viel früher. Versteckst du dich, während
-- er dich anstarrt, holt er dich aus dem Schrank.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Floor = require(ReplicatedStorage.Shared.Build.Floor)
local Base = require(script.Parent.Base)

local Bleiche = {}
Bleiche.__index = Bleiche
setmetatable(Bleiche, { __index = Base })

local DEF = Config.Monsters.Bleiche

function Bleiche.new(run, model, startPos)
	local self = setmetatable(Base.new(run, model, "Bleiche", DEF, startPos), Bleiche)
	self.state = "Patrol"
	self.target = nil
	self.lastSeen = 0
	self.lastKnown = nil
	self.replan = 0
	self.pause = 0
	self.steps = Sounds.make("BleicheSteps", self.root, { 10, 110 })
	if self.steps then
		self.steps:Play()
	end
	return self
end

-- Kann er diesen Spieler sehen?
function Bleiche:canSee(player, hrp)
	local d = (hrp.Position - self.pos).Magnitude
	if d < DEF.CloseSense then
		return true
	end
	local range = player:GetAttribute("Flashlight") and DEF.SightRangeLit or DEF.SightRange
	if d > range then
		return false
	end
	-- Sichtfeld: vorne ~200 Grad
	local look = self.root.CFrame.LookVector
	local to = (hrp.Position - self:eyePos())
	if look:Dot(to.Unit) < -0.2 then
		return false
	end
	return self:lineOfSight(self:eyePos(), hrp.Position + Vector3.new(0, 1.5, 0))
end

function Bleiche:pickPatrol()
	local players = self.run:alivePlayers()
	local goal
	if #players > 0 and math.random() < 0.65 then
		-- er hat ein Gespür dafür, wo ihr seid
		local p = players[math.random(1, #players)]
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local c = hrp and Floor.cellAt(self.layout, hrp.Position)
		if c then
			goal = self:randomCellNear(c, 3)
		end
	end
	goal = goal or self.layout.cells[math.random(1, #self.layout.cells)]
	self:planTo(Floor.center(self.layout, goal))
end

function Bleiche:step(dt)
	if self.pause > 0 then
		self.pause -= dt
		self.speed = 0
		self:apply(dt)
		return
	end
	-- Wahrnehmung
	local seen, seenHrp, bestD = nil, nil, math.huge
	for _, p in ipairs(self.run:alivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and not p:GetAttribute("Hidden") and self:canSee(p, hrp) then
			local d = (hrp.Position - self.pos).Magnitude
			if d < bestD then
				seen, seenHrp, bestD = p, hrp, d
			end
		end
	end

	if seen then
		if self.state ~= "Chase" then
			Sounds.play("BleicheScream", self.root, { 15, 160 })
			self.run:alarm(seen, "Bleiche")
		end
		self.state = "Chase"
		self.target = seen
		self.lastSeen = os.clock()
		self.lastKnown = seenHrp.Position
	end

	if self.state == "Chase" then
		local target = self.target
		local hrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		-- hat sich das Ziel vor seinen Augen versteckt?
		if target and target:GetAttribute("Hidden") then
			local closet = self.run:closetOf(target)
			if closet and (os.clock() - self.lastSeen) < 1.5 and (self.lastKnown - self.pos).Magnitude < 22 then
				self.state = "Extract"
				self.extract = closet
				self:planTo(closet.PrimaryPart.Position)
			else
				self.state = "Search"
				self:planTo(self.lastKnown or self.pos)
			end
		elseif not hrp or not self.run:isAlivePlayer(target) then
			self.state = "Patrol"
			self.path = {}
		elseif os.clock() - self.lastSeen > DEF.LoseTime then
			self.state = "Search"
			self:planTo(self.lastKnown)
		else
			self.replan -= dt
			local d = (hrp.Position - self.pos).Magnitude
			local sameCell = Floor.cellAt(self.layout, hrp.Position) == self:cell()
			if sameCell or (seen == target and d < 30) then
				self.path = {}
				self:moveDirect(dt, hrp.Position, DEF.ChaseSpeed)
			else
				if self.replan <= 0 or #self.path == 0 then
					self.replan = 0.4
					self:planTo(self.lastKnown)
				end
				self:follow(dt, DEF.ChaseSpeed)
			end
		end
	elseif self.state == "Extract" then
		local done = self:follow(dt, DEF.ChaseSpeed)
		local closet = self.extract
		if done or (closet and closet.PrimaryPart and (closet.PrimaryPart.Position - self.pos).Magnitude < 5) then
			local victim = closet and self.run:occupantOf(closet)
			if victim then
				self.run:pullOut(victim)
				self.run:kill(victim, "Bleiche", self.model)
				self.pause = 2.5
			end
			self.state = "Patrol"
			self.path = {}
		end
	elseif self.state == "Search" then
		if self:follow(dt, DEF.PatrolSpeed * 1.5) then
			self.state = "Patrol"
			self.pause = 1.5
		end
	else
		if #self.path == 0 then
			self:pickPatrol()
		end
		self:follow(dt, DEF.PatrolSpeed)
	end

	-- Türen aufbrechen
	self.run:forceDoors(self.pos, 7)

	-- Fangen
	for _, p in ipairs(self.run:alivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and not p:GetAttribute("Hidden") then
			local flat = Vector3.new(hrp.Position.X - self.pos.X, 0, hrp.Position.Z - self.pos.Z)
			if flat.Magnitude < DEF.KillRange and math.abs(hrp.Position.Y - self.pos.Y) < 12 then
				self.run:kill(p, "Bleiche", self.model)
				self.pause = 2.5
				self.state = "Patrol"
				self.path = {}
				break
			end
		end
	end

	if self.steps then
		self.steps.PlaybackSpeed = self.state == "Chase" and 1.6 or 1
		self.steps.Volume = self.speed > 0.5 and 0.9 or 0
	end
	self:apply(dt)
end

return Bleiche
