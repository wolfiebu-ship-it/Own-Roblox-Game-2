-- Ein "Run" = eine Gruppe (1-6 Spieler) auf dem Weg nach unten.
--
-- Ablauf:  Aufzug fährt -> Etage wird erzeugt -> Türen auf -> Sicherungen
-- suchen und einsetzen -> alle zurück in den Aufzug -> nächste Etage ...
-- Nach der letzten Etage fährt der Aufzug HOCH = entkommen.
-- Wer stirbt, schaut zu und steht bei der nächsten Fahrt wieder im Aufzug.
-- Sterben alle, ist der Run vorbei.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Notes = require(ReplicatedStorage.Shared.Notes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Build = ReplicatedStorage.Shared.Build
local Floor = require(Build.Floor)
local Elevator = require(Build.Elevator)
local MonsterModels = require(Build.Monsters)
local Props = require(Build.Props)
local U = require(Build.Util)

local PlayerService = require(script.Parent.PlayerService)
local Doors = require(script.Parent.Doors)

local MonsterAI = {
	Bleiche = require(script.Parent.Parent.Monsters.Bleiche),
	Puppe = require(script.Parent.Parent.Monsters.Puppe),
	Lauscher = require(script.Parent.Parent.Monsters.Lauscher),
	Flackern = require(script.Parent.Parent.Monsters.Flackern),
}

local Run = {}
Run.__index = Run

local RED = Color3.fromRGB(255, 70, 60)
local GOLD = Color3.fromRGB(255, 205, 90)
local GREEN = Color3.fromRGB(120, 230, 120)

function Run.new(manager, slot, players)
	local self = setmetatable({}, Run)
	self.manager = manager
	self.slot = slot
	self.origin = Config.RunOrigin + Vector3.new(slot * Config.RunSpacing, 0, 0)
	self.players = {}
	for _, p in ipairs(players) do
		table.insert(self.players, p)
	end
	self.seed = math.random(1, 2 ^ 30)
	self.folder = U.folder(workspace, "Run_" .. slot)
	self.monsterFolder = U.folder(self.folder, "Monster")
	self.cab = Elevator.build(self.folder, CFrame.new(self.origin), "RunAufzug", { Label = "L" })
	self.cab:SetAttribute("DoorsOpen", false)
	self.floorIndex = 0
	self.monsters = {}
	self.closetOccupant = {} -- closet -> player
	self.playerCloset = {} -- player -> closet
	self.looks = {}
	self.noise = nil
	self.state = "Init"
	self.fuses = 0
	self.fusesNeeded = 0
	self.departAt = nil
	self.dead = {}
	self.ending = false
	self.hum = Sounds.make("ElevatorHum", self.cab:FindFirstChild("Floor"), { 10, 60 })

	self.conn = RunService.Heartbeat:Connect(function(dt)
		self:update(dt)
	end)
	return self
end

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------
function Run:has(player)
	return table.find(self.players, player) ~= nil
end

function Run:isAlivePlayer(p)
	return p and p.Parent ~= nil and self:has(p) and PlayerService.isAlive(p)
end

function Run:alivePlayers()
	local out = {}
	for _, p in ipairs(self.players) do
		if self:isAlivePlayer(p) then
			table.insert(out, p)
		end
	end
	return out
end

function Run:notifyAll(text, color, duration)
	if not text then
		return
	end
	for _, p in ipairs(self.players) do
		PlayerService.notify(p, text, color, duration)
	end
end

function Run:phaseAll(phase, info)
	for _, p in ipairs(self.players) do
		PlayerService.setPhase(p, phase, info)
	end
end

function Run:alarm(player, kind)
	Remotes.Alarm:FireClient(player, kind)
end

function Run:sightParams()
	if self._sightT ~= os.clock() then
		self._sightT = os.clock()
		local list = { self.monsterFolder }
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Character then
				table.insert(list, p.Character)
			end
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = list
		params.IgnoreWater = true
		self._sight = params
	end
	return self._sight
end

function Run:lookOf(p)
	local l = self.looks[p]
	if l and os.clock() - l.t < 1 then
		return l
	end
	local head = p.Character and p.Character:FindFirstChild("Head")
	if head then
		return { origin = head.Position, dir = head.CFrame.LookVector }
	end
	return nil
end

function Run:setLook(p, origin, dir)
	if typeof(origin) ~= "Vector3" or typeof(dir) ~= "Vector3" then
		return
	end
	local head = p.Character and p.Character:FindFirstChild("Head")
	-- gegen Schummeln: Kamera muss nahe am Kopf sein
	if head and (origin - head.Position).Magnitude < 16 and dir.Magnitude > 0.5 then
		self.looks[p] = { origin = origin, dir = dir.Unit, t = os.clock() }
	end
end

function Run:forceDoors(pos, radius)
	local m = self.layout and self.layout.model
	Doors.forceNear(m and m:FindFirstChild("Türen"), pos, radius)
end

function Run:makeNoise(pos)
	self.noise = { pos = pos, t = os.clock() }
end

function Run:recentNoise()
	if self.noise and os.clock() - self.noise.t < 3 then
		return self.noise.pos
	end
	return nil
end

function Run:inCab(p)
	local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	local zone = self.cab:FindFirstChild("Zone")
	if not hrp or not zone then
		return false
	end
	local rel = zone.CFrame:PointToObjectSpace(hrp.Position)
	local h = zone.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y + 2 and math.abs(rel.Z) <= h.Z
end

function Run:cabSpawn(k)
	local spawns = self.cab.Spawns:GetChildren()
	table.sort(spawns, function(a, b)
		return a.Name < b.Name
	end)
	local s = spawns[((k - 1) % #spawns) + 1]
	return s.CFrame
end

function Run:setCabLabel(text)
	local d = self.cab:FindFirstChild("InnerDisplay")
	local gui = d and d:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("Text")
	if label then
		label.Text = text
	end
end

---------------------------------------------------------------------------
-- Ablauf
---------------------------------------------------------------------------
function Run:start()
	for k, p in ipairs(self.players) do
		p:SetAttribute("Battery", Config.BatteryMax)
		PlayerService.setFlashlight(p, false)
		PlayerService.teleport(p, self:cabSpawn(k))
	end
	task.spawn(function()
		self:ride(1)
	end)
end

function Run:clearFloor()
	for _, m in ipairs(self.monsters) do
		m:destroy()
	end
	self.monsters = {}
	self.monsterFolder:ClearAllChildren()
	for p in pairs(self.playerCloset) do
		self:unhide(p, true)
	end
	self.closetOccupant = {}
	self.playerCloset = {}
	if self.layout and self.layout.model then
		self.layout.model:Destroy()
	end
	self.layout = nil
end

function Run:ride(nextIndex)
	if self.ending then
		return
	end
	self.state = "Ride"
	self.departAt = nil
	Doors.elevator(self.cab, false)
	if self.ending then
		return
	end
	local escaping = nextIndex > #Config.Floors
	-- Zurückgelassene und Tote stehen wieder im Aufzug
	for k, p in ipairs(self.players) do
		p:SetAttribute("Fuses", 0)
		if not PlayerService.isAlive(p) or not self:inCab(p) then
			if PlayerService.isAlive(p) then
				PlayerService.notify(p, "Der Aufzug hat dich geholt ...", GOLD, 3)
			end
			PlayerService.spawnAt(p, self:cabSpawn(k))
		end
		self.dead[p] = nil
	end
	self:phaseAll("Ride", { to = escaping and "EG" or Config.Floors[nextIndex].Id, up = escaping })
	if self.hum then
		self.hum:Play()
	end
	self:setCabLabel(escaping and "▲" or "▼")
	task.wait(Config.ElevatorRideTime * 0.35)
	self:clearFloor()
	if escaping then
		self:escape()
		return
	end

	-- neue Etage bauen, während der Aufzug "fährt"
	self.floorIndex = nextIndex
	local def = Config.Floors[nextIndex]
	self.layout = Floor.generate(nextIndex, self.seed + nextIndex * 7919, self.origin)
	Floor.build(self.folder, self.layout)
	self.fuses = 0
	self.fusesNeeded = math.min(def.Fuses, #self.layout.fuseCells)
	self.generatorDone = self.layout.generator == nil
	self.valves = 0
	self.valvesNeeded = self.layout.valveCells and #self.layout.valveCells or 0
	self:updateFuseBox()
	self.flackernAt = def.Flackern and (os.clock() + Config.ElevatorRideTime + Config.Monsters.Flackern.FirstDelay) or nil

	task.wait(Config.ElevatorRideTime * 0.65)
	if self.ending then
		return
	end
	if self.hum then
		self.hum:Stop()
	end
	self:setCabLabel(def.Id)
	Sounds.play("ElevatorDing", self.cab:FindFirstChild("Floor"), { 10, 80 })
	for _, p in ipairs(self.players) do
		PlayerService.recordDepth(p, nextIndex)
	end
	self.state = "Floor"
	self:phaseAll("Floor", { id = def.Id, name = def.Name, index = nextIndex, total = #Config.Floors, fuses = self.fusesNeeded })
	Doors.elevator(self.cab, true)
	self:notifyAll(string.format("Findet %d Sicherungen und setzt sie in den Kasten neben dem Aufzug.", self.fusesNeeded), GOLD, 6)
	if nextIndex == 1 then
		self:notifyAll("Taschenlampe: Taste F (Handy: Knopf „Lampe“). Sie verbraucht Akku – Batterien laden sie wieder auf!", Color3.fromRGB(150, 230, 140), 7)
	end
	if not self.generatorDone then
		self:notifyAll("Irgendwo steht ein Notstrom-Generator. Startet ihn (Knopf gedrückt halten).", GOLD, 6)
	end
	if self.valvesNeeded > 0 then
		self:notifyAll(string.format("Dreht %d Ventile zu, bevor der Druck alles sprengt.", self.valvesNeeded), GOLD, 6)
	end

	-- Monster erscheinen nach und nach
	for k, kind in ipairs(def.Monsters) do
		local delay = (Config.Monsters[kind].SpawnDelay or 25) + (k - 1) * 12
		task.delay(delay, function()
			if self.layout and self.floorIndex == nextIndex and self.state ~= "Ride" and not self.ending then
				self:spawnMonster(kind, k)
			end
		end)
	end
end

function Run:spawnMonster(kind, k)
	local cells = self.layout.monsterCells
	local cell = cells[((k - 1) % #cells) + 1]
	-- nicht direkt neben einem Spieler erscheinen
	for _, c in ipairs(cells) do
		local ok = true
		for _, p in ipairs(self:alivePlayers()) do
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if hrp and (hrp.Position - Floor.center(self.layout, c)).Magnitude < 40 then
				ok = false
			end
		end
		if ok then
			cell = c
			break
		end
	end
	local pos = Floor.center(self.layout, cell)
	local def = Config.Monsters[kind]
	local model = MonsterModels[kind](self.monsterFolder, CFrame.new(pos + Vector3.new(0, def.HipHeight or 5, 0)), U.rng(math.random(1, 99999)))
	local ai = MonsterAI[kind].new(self, model, pos)
	table.insert(self.monsters, ai)
	return ai
end

function Run:triggerFlackern()
	local alive = self:alivePlayers()
	if #alive == 0 or not self.layout then
		return
	end
	local victim = alive[math.random(1, #alive)]
	local hrp = victim.Character and victim.Character:FindFirstChild("HumanoidRootPart")
	local cell = hrp and Floor.cellAt(self.layout, hrp.Position) or self.layout.start
	local layoutAtStart = self.layout
	for _, p in ipairs(self.players) do
		Remotes.FlickerWarn:FireClient(p, Config.Monsters.Flackern.WarnTime)
	end
	task.delay(Config.Monsters.Flackern.WarnTime, function()
		if self.layout ~= layoutAtStart or self.state == "Ride" or self.ending then
			return
		end
		local route = MonsterAI.Flackern.route(self.layout, cell)
		if #route < 2 then
			return
		end
		local model = MonsterModels.Flackern(self.monsterFolder, CFrame.new(route[1] + Vector3.new(0, 6.5, 0)), U.rng(math.random(1, 9999)))
		table.insert(self.monsters, MonsterAI.Flackern.new(self, model, route))
	end)
end

function Run:update(dt)
	if self.ending then
		return
	end
	if self.state == "Floor" or self.state == "Depart" then
		for i = #self.monsters, 1, -1 do
			local m = self.monsters[i]
			if m.alive then
				local ok, err = pcall(m.step, m, dt)
				if not ok then
					warn("Monster-Fehler:", err)
					m:destroy()
				end
			end
			if not m.alive then
				table.remove(self.monsters, i)
			end
		end
		if self.flackernAt and os.clock() >= self.flackernAt then
			local f = Config.Monsters.Flackern
			self.flackernAt = os.clock() + math.random(f.IntervalMin, f.IntervalMax)
			self:triggerFlackern()
		end
	end
	if self.state == "Depart" and self.departAt then
		local alive = self:alivePlayers()
		local allIn = #alive > 0
		for _, p in ipairs(alive) do
			if not self:inCab(p) then
				allIn = false
			end
		end
		if allIn and self.departAt - os.clock() > 3 then
			self.departAt = os.clock() + 3
		end
		if os.clock() >= self.departAt then
			self.departAt = nil
			task.spawn(function()
				self:ride(self.floorIndex + 1)
			end)
		end
	end
	-- HUD-Status
	self._hud = (self._hud or 0) + dt
	if self._hud > 0.4 then
		self._hud = 0
		local def = Config.Floors[self.floorIndex]
		local members = {}
		for _, p in ipairs(self.players) do
			table.insert(members, p.UserId)
		end
		local okTasks, tasks = pcall(self.taskList, self)
		for _, p in ipairs(self.players) do
			Remotes.State:FireClient(p, {
				floor = def and def.Id or "L",
				name = def and def.Name or "",
				fuses = self.fuses,
				need = self.fusesNeeded,
				tasks = okTasks and tasks or {},
				members = members,
				depart = self.departAt and math.max(0, math.ceil(self.departAt - os.clock())) or nil,
				alive = #self:alivePlayers(),
				total = #self.players,
			})
		end
	end
end

---------------------------------------------------------------------------
-- Sicherungen
---------------------------------------------------------------------------
function Run:updateFuseBox()
	local box = self.layout and self.layout.fuseBox
	if not box then
		return
	end
	for _, d in ipairs(box:GetChildren()) do
		local slot = d:GetAttribute("Slot")
		if slot and d.Name:find("SlotLamp") then
			d.Color = slot <= self.fuses and Color3.fromRGB(60, 255, 90) or Color3.fromRGB(120, 10, 10)
		elseif slot and d.Name:find("Slot") then
			d.Color = slot <= self.fuses and Color3.fromRGB(255, 196, 60) or Color3.fromRGB(25, 25, 25)
			d.Material = slot <= self.fuses and Enum.Material.Neon or Enum.Material.Glass
		end
	end
	local label = box:FindFirstChild("Label")
	local gui = label and label:FindFirstChildOfClass("SurfaceGui")
	if gui and gui:FindFirstChild("Text") then
		gui.Text.Text = self.fuses .. " / " .. self.fusesNeeded
	end
end

function Run:insertFuses(player)
	local carry = player:GetAttribute("Fuses") or 0
	if carry <= 0 then
		PlayerService.notify(player, "Du hast keine Sicherung dabei.", RED, 2.5)
		return
	end
	if self.fuses >= self.fusesNeeded then
		return
	end
	local used = math.min(carry, self.fusesNeeded - self.fuses)
	self.fuses += used
	player:SetAttribute("Fuses", carry - used)
	Sounds.play("FuseInsert", self.layout.fuseBox.PrimaryPart, { 8, 60 })
	self:updateFuseBox()
	if self:tasksDone() then
		self:allFusesIn()
	elseif self.fuses >= self.fusesNeeded then
		self:notifyAll("Alle Sicherungen sind drin! Erledigt noch die anderen Aufgaben.", GOLD, 4)
	else
		self:notifyAll(string.format("%s hat eine Sicherung eingesetzt (%d/%d).", player.DisplayName, self.fuses, self.fusesNeeded), GOLD, 3.5)
	end
end

function Run:tasksDone()
	if self.fusesNeeded == nil then
		return false
	end
	return self.fuses >= self.fusesNeeded and self.generatorDone and self.valves >= self.valvesNeeded
end

function Run:taskList()
	-- während der Fahrt gibt es noch keine Etage: leere Liste
	if not self.layout or self.fusesNeeded == nil then
		return {}
	end
	self.fuses = self.fuses or 0
	self.valves = self.valves or 0
	self.valvesNeeded = self.valvesNeeded or 0
	local list = {
		{ text = string.format("Sicherungen %d/%d", self.fuses, self.fusesNeeded), done = self.fuses >= self.fusesNeeded },
	}
	if self.layout and self.layout.generator then
		table.insert(list, { text = "Generator starten", done = self.generatorDone })
	end
	if self.valvesNeeded > 0 then
		table.insert(list, { text = string.format("Ventile %d/%d", self.valves, self.valvesNeeded), done = self.valves >= self.valvesNeeded })
	end
	if self.state == "Depart" then
		table.insert(list, { text = "Zurück zum Aufzug!", done = false })
	end
	return list
end

function Run:checkTasks()
	if self.state == "Floor" and self:tasksDone() then
		self:allFusesIn()
	end
end

function Run:startGenerator(player, model)
	if self.generatorDone then
		return
	end
	self.generatorDone = true
	local lamp = model:FindFirstChild("StatusLamp")
	if lamp then
		lamp.Color = Color3.fromRGB(60, 255, 90)
	end
	local prompt = model.PrimaryPart and model.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
	end
	local body = model.PrimaryPart
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 120)
	light.Range = 18
	light.Brightness = 1.5
	light.Parent = body
	Sounds.play("ElevatorHum", body, { 10, 80 })
	-- der Lärm lockt alles an
	self:makeNoise(body.Position)
	for _, m in ipairs(self.monsters) do
		if m.kind == "Bleiche" and m.state ~= "Chase" then
			m.state = "Search"
			m:planTo(body.Position)
			m.lastKnown = body.Position
		end
	end
	self:notifyAll(player.DisplayName .. " hat den Generator gestartet ... das war LAUT.", GOLD, 4)
	self:checkTasks()
end

function Run:turnValve(player, model)
	if model:GetAttribute("Done") then
		return
	end
	model:SetAttribute("Done", true)
	self.valves += 1
	local wheel = model:FindFirstChild("Wheel")
	if wheel then
		wheel.CFrame = wheel.CFrame * CFrame.Angles(math.rad(90), 0, 0)
		wheel.Color = Color3.fromRGB(60, 140, 60)
		local steam = wheel:FindFirstChild("Steam")
		if steam then
			steam.Enabled = false
		end
		local prompt = wheel:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Enabled = false
		end
	end
	self:makeNoise(model.PrimaryPart.Position)
	self:notifyAll(string.format("%s hat ein Ventil zugedreht (%d/%d).", player.DisplayName, self.valves, self.valvesNeeded), GOLD, 3.5)
	self:checkTasks()
end

function Run:allFusesIn()
	self.state = "Depart"
	local last = self.floorIndex >= #Config.Floors
	self.departAt = os.clock() + 30
	local cabLight = self.cab:FindFirstChild("LightPanel")
	if cabLight then
		cabLight.Color = last and Color3.fromRGB(190, 255, 200) or Color3.fromRGB(255, 220, 150)
	end
	if last then
		self:notifyAll("DER AUFZUG FÄHRT NACH OBEN! Alle sofort in den Aufzug!", GREEN, 6)
	else
		self:notifyAll("Alle Aufgaben erledigt! Alle in den Aufzug – er fährt in 30 Sekunden!", GREEN, 5)
	end
	-- die Monster werden wütend
	for _, m in ipairs(self.monsters) do
		if m.kind == "Bleiche" then
			m.state = "Patrol"
			m.path = {}
		end
	end
	if self.floorIndex >= 2 then
		self.flackernAt = os.clock() + 12
	end
end

function Run:dropFuses(player, pos)
	local n = player:GetAttribute("Fuses") or 0
	if n <= 0 or not self.layout then
		return
	end
	player:SetAttribute("Fuses", 0)
	local items = self.layout.model:FindFirstChild("Gegenstände")
	for i = 1, n do
		local p = Vector3.new(pos.X + (i - 1) * 1.6, self.origin.Y + 0.6, pos.Z)
		Props.fuse(items, CFrame.new(p))
	end
	self:notifyAll(player.DisplayName .. " hat Sicherungen fallen gelassen!", RED, 4)
end

---------------------------------------------------------------------------
-- Verstecken
---------------------------------------------------------------------------
function Run:closetOf(p)
	return self.playerCloset[p]
end

function Run:occupantOf(closet)
	return self.closetOccupant[closet]
end

function Run:hide(p, closet)
	local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	local hidePoint = closet:FindFirstChild("HidePoint")
	if not hrp or not hidePoint then
		return
	end
	self.closetOccupant[closet] = p
	self.playerCloset[p] = closet
	p:SetAttribute("Hidden", true)
	hrp.Anchored = true
	p.Character:PivotTo(hidePoint.CFrame)
	Sounds.play("ClosetDoor", hidePoint, { 6, 50 })
	Remotes.Hide:FireClient(p, true, closet)
	local prompt = closet:FindFirstChild("PromptPart") and closet.PromptPart:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = "Rauskommen"
	end
end

function Run:unhide(p, silent)
	local closet = self.playerCloset[p]
	if not closet then
		return
	end
	self.closetOccupant[closet] = nil
	self.playerCloset[p] = nil
	p:SetAttribute("Hidden", false)
	local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.Anchored = false
		local exitPoint = closet:FindFirstChild("ExitPoint")
		if exitPoint and closet.Parent then
			p.Character:PivotTo(exitPoint.CFrame)
		end
	end
	if not silent then
		Sounds.play("ClosetDoor", hrp, { 6, 50 })
	end
	Remotes.Hide:FireClient(p, false)
	local prompt = closet.Parent and closet:FindFirstChild("PromptPart") and closet.PromptPart:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ActionText = "Verstecken"
	end
end

function Run:pullOut(p)
	self:unhide(p, true)
end

---------------------------------------------------------------------------
-- Interaktion (ProximityPrompts)
---------------------------------------------------------------------------
function Run:onInteract(player, action, prompt)
	if self.ending or not PlayerService.isAlive(player) then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	if action == "Closet" then
		if self.playerCloset[player] then
			self:unhide(player)
		elseif self.closetOccupant[model] then
			PlayerService.notify(player, "Da ist schon jemand drin.", RED, 2)
		else
			self:hide(player, model)
		end
	elseif self.playerCloset[player] then
		return -- aus dem Schrank heraus kann man nichts anderes tun
	elseif action == "Fuse" then
		Sounds.play("FusePickup", prompt.Parent, { 6, 50 })
		model:Destroy()
		player:SetAttribute("Fuses", (player:GetAttribute("Fuses") or 0) + 1)
		local total = self.fuses
		for _, p in ipairs(self.players) do
			total += p:GetAttribute("Fuses") or 0
		end
		self:notifyAll(string.format("%s hat eine Sicherung gefunden (%d/%d)", player.DisplayName, math.min(total, self.fusesNeeded), self.fusesNeeded), GOLD, 3.5)
	elseif action == "FuseBox" then
		self:insertFuses(player)
	elseif action == "Generator" then
		self:startGenerator(player, model)
	elseif action == "Valve" then
		self:turnValve(player, model)
	elseif action == "Battery" then
		model:Destroy()
		local b = math.min(Config.BatteryMax, (player:GetAttribute("Battery") or 0) + Config.BatteryPickup)
		player:SetAttribute("Battery", b)
		PlayerService.notify(player, "🔋 Batterie! Sie lädt deine TASCHENLAMPE auf – Akku jetzt " .. math.floor(b) .. "%", GREEN, 4)
	elseif action == "Note" then
		local id = prompt:GetAttribute("NoteId") or 1
		local note = Notes[id]
		if note then
			Remotes.ShowNote:FireClient(player, note.Title, note.Text)
		end
	elseif action == "Door" then
		local door = prompt:FindFirstAncestor("Tür")
		if door then
			Doors.toggle(door)
			self:makeNoise(prompt.Parent.Position)
		end
	end
end

---------------------------------------------------------------------------
-- Tod
---------------------------------------------------------------------------
function Run:kill(p, kind, model)
	if not self:isAlivePlayer(p) then
		return
	end
	p:SetAttribute("Dying", true)
	if self.playerCloset[p] then
		self:pullOut(p)
	end
	local char = p.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.Anchored = true
	end
	Remotes.Jumpscare:FireClient(p, kind, model)
	local name = Config.Monsters[kind] and Config.Monsters[kind].DisplayName or kind
	for _, other in ipairs(self.players) do
		if other ~= p then
			PlayerService.notify(other, p.DisplayName .. " wurde von " .. name .. " geholt.", RED, 4)
		end
	end
	if hrp then
		self:dropFuses(p, hrp.Position)
	end
	self.dead[p] = kind
	task.delay(1.4, function()
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Health = 0
		end
	end)
end

function Run:onDied(p)
	if self.ending then
		return
	end
	local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	if hrp then
		self:dropFuses(p, hrp.Position)
	end
	self:unhide(p, true)
	local killer = self.dead[p]
	PlayerService.setPhase(p, "Dead", { killer = killer and Config.Monsters[killer] and Config.Monsters[killer].DisplayName or "der Dunkelheit" })
	task.delay(2, function()
		if not self.ending and #self:alivePlayers() == 0 and self.state ~= "Ride" then
			self:fail()
		end
	end)
end

---------------------------------------------------------------------------
-- Ende
---------------------------------------------------------------------------
function Run:escape()
	self.ending = true
	self.state = "End"
	self:phaseAll("Escaped", { floors = #Config.Floors })
	for _, p in ipairs(self.players) do
		PlayerService.recordEscape(p)
	end
	task.wait(9)
	self:returnToLobby()
end

function Run:fail()
	if self.ending then
		return
	end
	self.ending = true
	self.state = "End"
	self.failed = true
	self.failToken = (self.failToken or 0) + 1
	local token = self.failToken
	self:phaseAll("Failed", { floor = Config.Floors[self.floorIndex] and Config.Floors[self.floorIndex].Id or "?" })
	-- Niemand wird automatisch weggeschickt: jeder wählt "Nochmal" oder "Lobby".
	-- Nur wenn 3 Minuten lang niemand etwas drückt, geht es zurück in die Lobby.
	task.delay(180, function()
		if self.failed and self.failToken == token and not self.destroyed then
			self:returnToLobby()
		end
	end)
end

-- Knöpfe im Todes-Menü
function Run:command(p, cmd)
	if not self.failed or self.destroyed then
		return
	end
	if cmd == "retry" then
		self.failed = false
		self.ending = false
		self.seed += 101 -- neue Etage, gleiche Tiefe
		self:notifyAll(p.DisplayName .. " versucht es nochmal ...", GOLD, 3)
		task.spawn(function()
			self:ride(self.floorIndex)
		end)
	elseif cmd == "lobby" then
		self:sendToLobby(p)
	end
end

function Run:sendToLobby(p)
	if p.Parent then
		p:SetAttribute("Battery", Config.BatteryMax)
		PlayerService.setPhase(p, "Lobby")
		PlayerService.spawnAt(p, PlayerService.lobbySpawn * CFrame.new(math.random(-4, 4), 0, math.random(-2, 2)))
	end
	self.manager:leave(p, self)
	self:removePlayer(p)
end

function Run:returnToLobby()
	for _, p in ipairs(self.players) do
		if p.Parent then
			p:SetAttribute("Battery", Config.BatteryMax)
			PlayerService.setPhase(p, "Lobby")
			PlayerService.spawnAt(p, PlayerService.lobbySpawn * CFrame.new(math.random(-4, 4), 0, math.random(-2, 2)))
		end
	end
	self:destroy()
end

function Run:removePlayer(p)
	local i = table.find(self.players, p)
	if i then
		self:unhide(p, true)
		table.remove(self.players, i)
	end
	if #self.players == 0 then
		self.ending = true
		self:destroy()
	end
end

function Run:destroy()
	if self.destroyed then
		return
	end
	self.destroyed = true
	self.ending = true
	if self.conn then
		self.conn:Disconnect()
	end
	for _, m in ipairs(self.monsters) do
		m.alive = false
	end
	self.folder:Destroy()
	self.manager:release(self)
end

return Run
