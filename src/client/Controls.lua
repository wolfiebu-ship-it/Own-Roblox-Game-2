-- Steuerung: Rennen (Shift), Schleichen (C), Taschenlampe (F),
-- Ego-Perspektive auf den Etagen, Kamerawackeln beim Gehen.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local Controls = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local stamina = Config.StaminaMax
local wantSprint = false
local crouching = false
local exhausted = false
local bobT = 0
Controls.locked = false -- z. B. während eines Jumpscares
Controls.shake = 0 -- zusätzliche Kamera-Erschütterung (0..1)
Controls.kick = 0 -- kurzer Stoß (z. B. Herzschlag)
Controls.zoomHoldUntil = 0

local lampPart, lampLight

local function phase()
	return player:GetAttribute("Phase") or "Lobby"
end

local function inRun()
	local p = phase()
	return p == "Floor" or p == "Ride"
end

local function humanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function ensureLamp()
	if lampPart and lampPart.Parent then
		return
	end
	lampPart = Instance.new("Part")
	lampPart.Name = "LokaleTaschenlampe"
	lampPart.Size = Vector3.new(0.2, 0.2, 0.2)
	lampPart.Transparency = 1
	lampPart.Anchored = true
	lampPart.CanCollide = false
	lampPart.CanQuery = false
	lampPart.CanTouch = false
	lampPart.CastShadow = false
	lampPart.Parent = camera
	lampLight = Instance.new("SpotLight")
	lampLight.Brightness = 3.4
	lampLight.Range = 60
	lampLight.Angle = 48
	lampLight.Color = Color3.fromRGB(255, 242, 220)
	lampLight.Shadows = true
	lampLight.Face = Enum.NormalId.Front
	lampLight.Parent = lampPart
	-- weiches Streulicht um den Kegel herum
	local spill = Instance.new("SpotLight")
	spill.Name = "Spill"
	spill.Brightness = 0.6
	spill.Range = 22
	spill.Angle = 110
	spill.Color = Color3.fromRGB(255, 235, 210)
	spill.Shadows = false
	spill.Parent = lampPart
end

function Controls.toggleFlashlight()
	local on = not player:GetAttribute("Flashlight")
	if on and (player:GetAttribute("Battery") or 0) <= 0 then
		return
	end
	Sounds.play("FlashlightClick", camera)
	Remotes.Flashlight:FireServer(on)
end

local function onAction(name, state)
	if state == Enum.UserInputState.Begin then
		if name == "Sprint" then
			wantSprint = true
		elseif name == "Crouch" then
			crouching = not crouching
		elseif name == "Flashlight" then
			Controls.toggleFlashlight()
		end
	elseif state == Enum.UserInputState.End and name == "Sprint" then
		wantSprint = false
	end
	return Enum.ContextActionResult.Sink
end

function Controls.getStamina()
	return stamina / Config.StaminaMax
end

function Controls.isCrouching()
	return crouching
end

function Controls.start()
	ensureLamp()
	ContextActionService:BindAction("Sprint", onAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:BindAction("Crouch", onAction, true, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
	ContextActionService:BindAction("Flashlight", onAction, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("Sprint", "Rennen")
	ContextActionService:SetTitle("Crouch", "Ducken")
	ContextActionService:SetTitle("Flashlight", "Lampe")

	local lookAcc = 0
	RunService.RenderStepped:Connect(function(dt)
		if workspace.CurrentCamera ~= camera then
			camera = workspace.CurrentCamera
			lampPart = nil
		end
		ensureLamp()
		local hum = humanoid()
		local run = inRun()

		-- Kamera-Modus
		-- frei zoombar (Mausrad / I und O): ganz nah = Ego-Sicht, weiter weg = Third Person
		player.CameraMode = Enum.CameraMode.Classic
		-- direkt nach dem Spawnen kurz etwas Abstand, damit man sich selbst sieht
		player.CameraMinZoomDistance = os.clock() < Controls.zoomHoldUntil and 7 or 0.5
		player.CameraMaxZoomDistance = run and 12 or 16

		-- Bewegung / Ausdauer
		local moving = hum and hum.MoveDirection.Magnitude > 0.1
		local sprinting = run and wantSprint and moving and not exhausted and not crouching and stamina > 0
		if sprinting then
			stamina = math.max(0, stamina - Config.StaminaDrain * dt)
			if stamina <= 0 then
				exhausted = true
			end
		else
			stamina = math.min(Config.StaminaMax, stamina + Config.StaminaRegen * dt * (moving and 0.6 or 1))
			if exhausted and stamina > Config.StaminaMax * 0.35 then
				exhausted = false
			end
		end
		if hum and not Controls.locked then
			if sprinting then
				hum.WalkSpeed = Config.SprintSpeed
			elseif crouching and run then
				hum.WalkSpeed = Config.CrouchSpeed
			else
				hum.WalkSpeed = Config.WalkSpeed
			end
			-- Kamera tiefer beim Schleichen, Wackeln beim Gehen
			local speed = hum.MoveDirection.Magnitude > 0.1 and hum.WalkSpeed or 0
			bobT += dt * speed * 0.75
			local amp = run and math.clamp(speed / 14, 0, 1.5) * 0.12 or 0
			local shake = Controls.shake + (Controls.kick or 0)
			local sx = (math.random() - 0.5) * shake * 0.5
			local sy = (math.random() - 0.5) * shake * 0.5
			local targetY = (crouching and run) and -1.6 or 0
			local cur = hum.CameraOffset
			local y = cur.Y + (targetY - cur.Y) * math.min(1, dt * 8)
			hum.CameraOffset = Vector3.new(math.sin(bobT) * amp * 0.6 + sx, y + math.abs(math.cos(bobT)) * amp + sy, 0)
		end
		Controls.kick = math.max(0, (Controls.kick or 0) - dt * 2.5)
		local fovTarget = (sprinting and 80 or 70) - (Controls.kick or 0) * 4
		camera.FieldOfView += (fovTarget - camera.FieldOfView) * math.min(1, dt * 5)

		-- Taschenlampe (lokal an der Kamera, mit etwas Trägheit)
		local on = player:GetAttribute("Flashlight") == true and not player:GetAttribute("Hidden") and not Controls.locked
		local battery = (player:GetAttribute("Battery") or 0) / Config.BatteryMax
		local target = camera.CFrame * CFrame.new(0.6, -0.5, 0.2)
		-- in der Third-Person-Ansicht leuchtet die Lampe vom Kopf aus in Blickrichtung
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head and (camera.CFrame.Position - head.Position).Magnitude > 2 then
			local from = head.Position + camera.CFrame.RightVector * 0.6 + Vector3.new(0, -0.2, 0)
			target = CFrame.lookAt(from, from + camera.CFrame.LookVector)
		end
		lampPart.CFrame = lampPart.CFrame:Lerp(target, math.min(1, dt * 18))
		local flicker = battery < 0.15 and math.random() < 0.08
		lampLight.Enabled = on and not flicker
		lampPart.Spill.Enabled = on and not flicker
		lampLight.Brightness = 1.6 + 1.8 * math.clamp(battery * 2, 0, 1)
		-- das Kopflicht sehen nur die anderen
		local head = player.Character and player.Character:FindFirstChild("Head")
		local att = head and head:FindFirstChild("FlashlightAttachment")
		local headLight = att and att:FindFirstChild("Flashlight")
		if headLight then
			headLight.Enabled = false
		end

		-- Blickrichtung an den Server (für Die Puppe)
		lookAcc += dt
		if lookAcc > 0.15 and phase() == "Floor" then
			lookAcc = 0
			Remotes.Look:FireServer(camera.CFrame.Position, camera.CFrame.LookVector)
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		wantSprint = false
	end)
end

return Controls
