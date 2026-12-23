-- Atmosphäre: Licht & Nebel je Ort, flackernde Lampen, Gewitter in der Lobby,
-- Herzschlag in Monsternähe, Aufzug-Rütteln und zufällige Schreckmomente.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Palette = require(ReplicatedStorage.Shared.Palette)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Atmosphere = {}

local player = Players.LocalPlayer
local UI, Controls

local cc, bloom
local lamps = {} -- model -> { bulbs = {}, lights = {}, flicker = bool, dead = bool }
local warnUntil = 0
local blackoutUntil = 0
local ambient = {}
local heartbeat
local currentFloor = nil

---------------------------------------------------------------------------
-- Lampen
---------------------------------------------------------------------------
local monsterPos = nil -- Position des nächsten Monsters (für Lampen)
local baseSat = -0.12

local function registerLamp(model)
	if lamps[model] then
		return
	end
	local entry = { bulbs = {}, lights = {}, flicker = model:GetAttribute("Flicker") == true, seed = math.random() * 100 }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Light") then
			table.insert(entry.lights, { light = d, base = d.Brightness })
		elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(entry.bulbs, { part = d, color = d.Color })
		end
	end
	lamps[model] = entry
end

local function setLamp(entry, level, tint)
	for _, l in ipairs(entry.lights) do
		l.light.Enabled = level > 0.05
		l.light.Brightness = l.base * level
		if tint then
			l.light.Color = tint
		end
	end
	for _, b in ipairs(entry.bulbs) do
		b.part.Material = level > 0.3 and Enum.Material.Neon or Enum.Material.Glass
		b.part.Color = tint or b.color
	end
end

local function updateLamps(t)
	local cam = workspace.CurrentCamera
	local cpos = cam.CFrame.Position
	local warning = t < warnUntil
	local blackout = t < blackoutUntil
	for model, e in pairs(lamps) do
		if not model.Parent then
			lamps[model] = nil
		elseif not e.dead then
			local pivot = e.bulbs[1] and e.bulbs[1].part.Position or (e.lights[1] and e.lights[1].light.Parent.Position)
			if pivot and (pivot - cpos).Magnitude < 220 then
				if warning then
					local on = math.noise(t * 14, e.seed) > -0.1
					setLamp(e, on and 1.4 or 0, Color3.fromRGB(255, 60, 40))
					e.tinted = true
				elseif blackout then
					setLamp(e, 0.12, Color3.fromRGB(255, 30, 20))
					e.tinted = true
				else
					local level = 1
					if monsterPos and (pivot - monsterPos).Magnitude < 30 then
						-- in der Nähe eines Monsters spielt das Licht verrückt
						local n = math.noise(t * 16, e.seed)
						level = n > 0.05 and 1 or (n > -0.2 and 0.25 or 0)
						e.lastLevel = -1
					elseif e.flicker then
						local n = math.noise(t * 3, e.seed)
						if n > 0.35 then
							level = 0
						elseif n > 0.25 then
							level = 0.4
						end
					end
					if e.tinted then
						e.tinted = false
						for _, l in ipairs(e.lights) do
							l.light.Color = (e.bulbs[1] and e.bulbs[1].color) or l.light.Color
						end
						setLamp(e, level, nil)
					elseif e.flicker or e.lastLevel ~= level then
						setLamp(e, level, nil)
					end
					e.lastLevel = level
				end
			end
		end
	end
end

-- Eine Lampe in der Nähe zerplatzt (lokal)
local function burstNearbyLamp()
	local cpos = workspace.CurrentCamera.CFrame.Position
	local best, bestD
	for model, e in pairs(lamps) do
		if model.Parent and not e.dead and e.bulbs[1] then
			local d = (e.bulbs[1].part.Position - cpos).Magnitude
			if d < 40 and d > 10 and (not bestD or d < bestD) then
				best, bestD = e, d
			end
		end
	end
	if best then
		setLamp(best, 2.5, nil)
		task.wait(0.08)
		best.dead = true
		setLamp(best, 0, Color3.fromRGB(30, 30, 30))
		Sounds.play("FlickerBuzz", best.bulbs[1].part)
	end
end

---------------------------------------------------------------------------
-- Licht-Voreinstellungen
---------------------------------------------------------------------------
local function applyLobby()
	currentFloor = nil
	Lighting.Ambient = Color3.fromRGB(18, 10, 10)
	Lighting.OutdoorAmbient = Color3.fromRGB(8, 6, 10)
	Lighting.FogColor = Color3.fromRGB(8, 2, 2)
	Lighting.FogStart = 10
	Lighting.FogEnd = 160
	Lighting.ExposureCompensation = 0.2
	cc.Saturation = -0.12
	baseSat = cc.Saturation
	cc.Contrast = 0.12
	cc.TintColor = Color3.fromRGB(255, 236, 222)
end

local function applyFloor(index)
	local def = Config.Floors[index]
	if not def then
		return
	end
	currentFloor = index
	local th = Palette.Themes[def.Theme]
	Lighting.Ambient = th.Ambient
	Lighting.OutdoorAmbient = Color3.new(0, 0, 0)
	Lighting.FogColor = Color3.new(0, 0, 0)
	Lighting.FogStart = 6
	Lighting.FogEnd = def.FogEnd
	Lighting.ExposureCompensation = 0.1
	cc.Saturation = def.Theme == "Maw" and -0.05 or -0.3
	baseSat = cc.Saturation
	cc.Contrast = 0.18
	cc.TintColor = def.Theme == "Maw" and Color3.fromRGB(255, 225, 220) or Color3.fromRGB(235, 240, 255)
end

---------------------------------------------------------------------------
-- Schattengestalt (Halluzination, nur lokal)
---------------------------------------------------------------------------
local function shadowFigure()
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.3 then
		return
	end
	flat = flat.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, cam }
	local origin = cam.CFrame.Position
	local hit = workspace:Raycast(origin, flat * 70, params)
	local dist = hit and (hit.Position - origin).Magnitude - 3 or 60
	if dist < 22 then
		return
	end
	local base = origin + flat * dist
	local floorHit = workspace:Raycast(base, Vector3.new(0, -20, 0), params)
	if not floorHit then
		return
	end
	local fig = Instance.new("Model")
	fig.Name = "Schatten"
	local cf = CFrame.new(floorHit.Position) * CFrame.Angles(0, math.atan2(flat.X, flat.Z), 0)
	local function p(size, offset)
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = cf * offset
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(0, 0, 0)
		part.CastShadow = false
		part.Parent = fig
		return part
	end
	p(Vector3.new(1.6, 5, 0.8), CFrame.new(0, 5.5, 0))
	p(Vector3.new(0.5, 3.5, 0.5), CFrame.new(-0.4, 1.75, 0))
	p(Vector3.new(0.5, 3.5, 0.5), CFrame.new(0.4, 1.75, 0))
	p(Vector3.new(0.35, 4.5, 0.35), CFrame.new(-1.1, 4.8, 0) * CFrame.Angles(0, 0, math.rad(-6)))
	p(Vector3.new(0.35, 4.5, 0.35), CFrame.new(1.1, 4.8, 0) * CFrame.Angles(0, 0, math.rad(6)))
	local head = p(Vector3.new(1.1, 1.4, 1.1), CFrame.new(0, 8.8, 0))
	for _, x in ipairs({ -0.22, 0.22 }) do
		local eye = p(Vector3.new(0.12, 0.08, 0.05), CFrame.new(x, 8.95, -0.56))
		eye.Material = Enum.Material.Neon
		eye.Color = Color3.fromRGB(255, 255, 240)
	end
	local _ = head
	fig.Parent = cam
	local born = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local d = (cam.CFrame.Position - cf.Position).Magnitude
		local dot = cam.CFrame.LookVector:Dot((cf.Position + Vector3.new(0, 6, 0) - cam.CFrame.Position).Unit)
		if d < 20 or os.clock() - born > 2.8 or (os.clock() - born > 0.8 and dot < 0.5) then
			conn:Disconnect()
			fig:Destroy()
		end
	end)
	Sounds.play("Whisper", workspace.CurrentCamera)
end

local function randomScare()
	local r = math.random()
	if r < 0.35 then
		shadowFigure()
	elseif r < 0.55 then
		burstNearbyLamp()
	elseif r < 0.75 then
		Sounds.play("Knock", workspace.CurrentCamera)
	else
		Sounds.play("Whisper", workspace.CurrentCamera)
	end
end

---------------------------------------------------------------------------
-- Monster-Nähe
---------------------------------------------------------------------------
local function nearestMonster()
	local cpos = workspace.CurrentCamera.CFrame.Position
	local best = math.huge
	local bestPos = nil
	for _, folder in ipairs(workspace:GetChildren()) do
		local mf = folder.Name:sub(1, 4) == "Run_" and folder:FindFirstChild("Monster")
		if mf then
			for _, m in ipairs(mf:GetChildren()) do
				local root = m.PrimaryPart
				if root then
					local d = (root.Position - cpos).Magnitude
					if d < best then
						best = d
						bestPos = root.Position
					end
				end
			end
		end
	end
	return best, bestPos
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------
function Atmosphere.flickerWarn(duration)
	local t = os.clock()
	warnUntil = t + duration
	blackoutUntil = t + duration + 7
	Sounds.play("Rumble", workspace.CurrentCamera)
	UI.notify("Das Licht flackert ... VERSTECK DICH!", Color3.fromRGB(255, 60, 50), duration)
	task.spawn(function()
		while os.clock() < warnUntil do
			Controls.shake = 0.6
			task.wait(0.1)
		end
		Controls.shake = 0
	end)
end

function Atmosphere.setPhase(phase, info)
	if phase == "Lobby" then
		applyLobby()
		ambient.lobby = ambient.lobby or Sounds.make("AmbientLobby", workspace.CurrentCamera)
		if ambient.deep then
			ambient.deep:Stop()
		end
		if ambient.lobby then
			ambient.lobby:Play()
		end
	elseif phase == "Floor" and info and info.index then
		applyFloor(info.index)
	end
	if phase == "Floor" or phase == "Ride" then
		ambient.deep = ambient.deep or Sounds.make("AmbientDeep", workspace.CurrentCamera)
		if ambient.lobby then
			ambient.lobby:Stop()
		end
		if ambient.deep and not ambient.deep.IsPlaying then
			ambient.deep:Play()
		end
	end
	if phase == "Ride" then
		task.spawn(function()
			local t0 = os.clock()
			while player:GetAttribute("Phase") == "Ride" do
				local k = os.clock() - t0
				Controls.shake = 0.12 + (k < 1 and (1 - k) * 0.8 or 0) + (math.random() < 0.03 and 0.8 or 0)
				task.wait(0.05)
			end
			Controls.shake = 0
		end)
	end
end

function Atmosphere.start(ui, controls)
	UI, Controls = ui, controls
	cc = Lighting:FindFirstChild("Farbkorrektur") or Instance.new("ColorCorrectionEffect")
	cc.Name = "Farbkorrektur"
	cc.Parent = Lighting
	bloom = Lighting:FindFirstChild("Glühen") or Instance.new("BloomEffect")
	bloom.Name = "Glühen"
	bloom.Intensity = 0.7
	bloom.Size = 30
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
	applyLobby()

	-- Lampen finden
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Lamp") then
			registerLamp(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") and d:GetAttribute("Lamp") then
			task.defer(registerLamp, d)
		end
	end)

	heartbeat = Sounds.make("Heartbeat", workspace.CurrentCamera)
	if heartbeat then
		heartbeat:Play()
	end

	local nextScare = os.clock() + 50
	local nextThunder = os.clock() + 8
	local nextLobbyNoise = os.clock() + 6
	local nextLobbyFigure = os.clock() + 25
	local fearSmooth = 0
	local nextBeat = 0
	local nextNearWhisper = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		updateLamps(t)
		local phase = player:GetAttribute("Phase")

		-- Angst / Herzschlag
		local fear = 0
		monsterPos = nil
		if phase == "Floor" or phase == "Dead" then
			local d, pos = nearestMonster()
			monsterPos = pos
			fear = math.clamp(1 - (d - 12) / 70, 0, 1)
		end
		if t < warnUntil then
			fear = math.max(fear, 0.7)
		end
		fearSmooth += (fear - fearSmooth) * math.min(1, dt * 3)
		UI.fear(fearSmooth)
		-- Puls: je näher das Monster, desto schneller schlägt das Herz
		local bpm = 62 + fearSmooth * 118
		UI.pulse(fearSmooth, bpm)
		if fearSmooth > 0.1 and t >= nextBeat then
			nextBeat = t + 60 / bpm
			local vol = math.clamp(fearSmooth * 1.5, 0.15, 1.3)
			local lub = Sounds.play("HeartLub", workspace.CurrentCamera)
			if lub then
				lub.Volume = vol
			end
			task.delay(0.17, function()
				local dub = Sounds.play("HeartDub", workspace.CurrentCamera)
				if dub then
					dub.Volume = vol * 0.7
				end
			end)
			UI.beat(fearSmooth)
			if fearSmooth > 0.55 and Controls.shake < 0.2 then
				Controls.kick = (Controls.kick or 0) + fearSmooth * 0.5
			end
		end
		-- ganz nah: Flüstern direkt am Ohr
		if fearSmooth > 0.72 and t > nextNearWhisper then
			nextNearWhisper = t + math.random(6, 12)
			Sounds.play("Whisper", workspace.CurrentCamera)
		end
		-- Farben werden blasser, je größer die Angst
		cc.Saturation = baseSat - fearSmooth * 0.55
		cc.Contrast = 0.12 + fearSmooth * 0.2
		if heartbeat then
			heartbeat.Volume = fearSmooth * 1.2
			heartbeat.PlaybackSpeed = 0.9 + fearSmooth * 0.7
		end
		if phase == "Floor" and fearSmooth > 0.6 and Controls.shake < 0.05 then
			Controls.shake = 0
		end

		-- Zufällige Schrecken
		if phase == "Floor" and t > nextScare then
			nextScare = t + math.random(35, 80)
			task.spawn(randomScare)
		end

		-- Gewitter in der Lobby
		if phase == "Lobby" and t > nextThunder then
			nextThunder = t + math.random(14, 35)
			task.spawn(function()
				for _ = 1, math.random(1, 3) do
					Lighting.Ambient = Color3.fromRGB(150, 160, 190)
					Lighting.OutdoorAmbient = Color3.fromRGB(180, 190, 220)
					task.wait(0.05 + math.random() * 0.08)
					applyLobby()
					task.wait(0.06 + math.random() * 0.15)
				end
				task.wait(0.6 + math.random() * 1.2)
				Sounds.play("Thunder", workspace.CurrentCamera)
			end)
		end
		-- Schattengestalt am Ende der Lobby (nur du siehst sie ...)
		if phase == "Lobby" and t > nextLobbyFigure then
			nextLobbyFigure = t + math.random(40, 90)
			task.spawn(shadowFigure)
		end
		-- unheimliche Geräusche irgendwo in der Lobby (Klopfen, Flüstern)
		if phase == "Lobby" and t > nextLobbyNoise then
			nextLobbyNoise = t + math.random(9, 22)
			local cam = workspace.CurrentCamera
			local holder = Instance.new("Part")
			holder.Anchored = true
			holder.CanCollide = false
			holder.CanQuery = false
			holder.Transparency = 1
			local ang = math.random() * math.pi * 2
			holder.Position = cam.CFrame.Position + Vector3.new(math.cos(ang) * 25, 2, math.sin(ang) * 25)
			holder.Parent = workspace
			local kind = ({ "Knock", "Whisper", "Knock", "DoorBang" })[math.random(1, 4)]
			if kind == "Knock" then
				task.spawn(function()
					for _ = 1, math.random(2, 4) do
						Sounds.play("Knock", holder, { 5, 120 })
						task.wait(0.35 + math.random() * 0.2)
					end
				end)
			else
				Sounds.play(kind, holder, { 5, 120 })
			end
			task.delay(8, function()
				holder:Destroy()
			end)
		end
		local _ = currentFloor
	end)
end

return Atmosphere
