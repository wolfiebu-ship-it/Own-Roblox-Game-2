-- DAS FLACKERN
-- Ein Ereignis, kein Bewohner: Erst flackern alle Lichter, dann rast eine Masse
-- aus Rauch und Augen durch die Gänge – mitten durch die Zelle eines Spielers.
-- Wer nicht in einem Schrank steckt und in Sichtweite ist, ist tot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Floor = require(ReplicatedStorage.Shared.Build.Floor)
local Base = require(script.Parent.Base)

local Flackern = {}
Flackern.__index = Flackern
setmetatable(Flackern, { __index = Base })

local DEF = Config.Monsters.Flackern

-- Weg wählen: von weit weg, durch die Zelle des Opfers, wieder weit weg
function Flackern.route(layout, victimCell)
	local dist = Floor.bfs(layout, victimCell)
	local farA, farB, dA = nil, nil, -1
	for _, c in ipairs(layout.cells) do
		local d = dist[c.id] or 0
		if d > dA then
			farA, dA = c, d
		end
	end
	-- zweites Ziel: weit weg vom Opfer UND von farA
	local distA = Floor.bfs(layout, farA)
	local best = -1
	for _, c in ipairs(layout.cells) do
		local score = (dist[c.id] or 0) + 0.5 * (distA[c.id] or 0)
		if c ~= farA and score > best then
			farB, best = c, score
		end
	end
	local a = Floor.path(layout, farA, victimCell) or { victimCell }
	local b = Floor.path(layout, victimCell, farB) or { victimCell }
	table.remove(b, 1)
	for _, c in ipairs(b) do
		table.insert(a, c)
	end
	return Floor.waypoints(layout, a)
end

function Flackern.new(run, model, waypoints)
	local self = setmetatable(Base.new(run, model, "Flackern", { HipHeight = 6.5 }, waypoints[1]), Flackern)
	self.path = waypoints
	table.remove(self.path, 1)
	self.bob = 0.6
	self.roar = Sounds.make("FlackernRoar", self.root, { 20, 220 })
	if self.roar then
		self.roar:Play()
	end
	return self
end

function Flackern:step(dt)
	local done = self:follow(dt, DEF.Speed)
	self.run:forceDoors(self.pos, 14)
	for _, p in ipairs(self.run:alivePlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and not p:GetAttribute("Hidden") then
			local d = (hrp.Position - (self.pos + Vector3.new(0, 4, 0))).Magnitude
			if d < DEF.KillRadius and self:lineOfSight(self.pos + Vector3.new(0, 6, 0), hrp.Position) then
				self.run:kill(p, "Flackern", self.model)
			end
		end
	end
	self:apply(dt)
	if done then
		self:destroy()
	end
end

return Flackern
