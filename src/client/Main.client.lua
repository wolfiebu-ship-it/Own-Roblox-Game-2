-- ABWÄRTS · Client-Start: verbindet UI, Steuerung, Atmosphäre und Server-Ereignisse.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

-- zuerst den schwarzen Startbildschirm zeigen (noch bevor der Server bereit ist)
local UI = require(script.Parent.UI)
UI.init()
UI.setHUDVisible(false)
UI.welcome()

local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)
local Controls = require(script.Parent.Controls)
local Atmosphere = require(script.Parent.Atmosphere)
local Jumpscare = require(script.Parent.Jumpscare)
local MonsterAnimator = require(script.Parent.MonsterAnimator)

local player = Players.LocalPlayer

Controls.start()
Atmosphere.start(UI, Controls)
MonsterAnimator.start()
-- Version anzeigen
local function showVersion()
	UI.version(ReplicatedStorage:GetAttribute("AbwaertsBuild"))
end
showVersion()
ReplicatedStorage:GetAttributeChangedSignal("AbwaertsBuild"):Connect(showVersion)

-- Kamera sauber an die eigene Figur hängen (kein seltsames Bild beim Laden)
local firstSpawn = true
local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	if hum then
		cam.CameraSubject = hum
	end
	-- Kamera fest HINTER die Figur setzen, Blick in Laufrichtung.
	-- (Roblox übernimmt danach genau diese Blickrichtung.)
	if hrp then
		for _ = 1, 4 do
			task.wait()
			if not hrp.Parent then
				break
			end
			local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.1 then
				look = Vector3.new(0, 0, -1)
			end
			look = look.Unit
			local head = hrp.Position + Vector3.new(0, 2, 0)
			cam.CFrame = CFrame.lookAt(head - look * 8 + Vector3.new(0, 2.2, 0), head + look * 6)
		end
	end
	if firstSpawn then
		firstSpawn = false
		task.wait(0.3)
		UI.reveal()
	end
end
player.CharacterAdded:Connect(function(char)
	task.spawn(onCharacter, char)
end)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
-- Start in der Lobby: Lobby-Stimmung und Sound sofort an
if (player:GetAttribute("Phase") or "Lobby") == "Lobby" then
	Atmosphere.setPhase("Lobby", {})
end

local members = {}
local spectateIndex = 1
local lastState = nil

local function spectate(step)
	local cam = workspace.CurrentCamera
	local alive = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and table.find(members, p.UserId) and p:GetAttribute("Phase") == "Floor" then
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				table.insert(alive, hum)
			end
		end
	end
	if #alive == 0 then
		return
	end
	spectateIndex = ((spectateIndex - 1 + step) % #alive) + 1
	cam.CameraSubject = alive[spectateIndex]
	player.CameraMode = Enum.CameraMode.Classic
end

local function objectiveText(s)
	if not s then
		return ""
	end
	local parts = {}
	for _, t in ipairs(s.tasks or {}) do
		local mark = t.done and "✓ " or "□ "
		table.insert(parts, mark .. t.text)
	end
	return table.concat(parts, "     ")
end

Remotes.Notify.OnClientEvent:Connect(function(text, color, duration)
	UI.notify(text, color, duration)
end)

Remotes.State.OnClientEvent:Connect(function(s)
	lastState = s
	members = s.members or members
	UI.setFloor(s.floor .. "  ·  " .. string.upper(s.name or ""))
	UI.setObjective(objectiveText(s))
	UI.setTeam(string.format("Lebend: %d / %d", s.alive or 0, s.total or 0))
	UI.setDepart(s.depart)
end)

-- Unsichtbare Wand an der Aufzugtür: wer drin ist, bleibt drin,
-- bis er auf AUSSTEIGEN drückt (nur für den eigenen Spieler)
local barrier = nil
local function setBarrier(cab)
	if not cab then
		if barrier then
			barrier:Destroy()
			barrier = nil
		end
		return
	end
	if barrier and barrier:GetAttribute("Cab") == cab:GetFullName() then
		return
	end
	if barrier then
		barrier:Destroy()
	end
	local zone = cab:FindFirstChild("Zone")
	if not zone then
		return
	end
	local b = Instance.new("Part")
	b.Name = "AufzugWand"
	b.Anchored = true
	b.CanQuery = false
	b.CanTouch = false
	b.Transparency = 1
	b.Size = Vector3.new(zone.Size.X + 2, 14, 0.6)
	b.CFrame = zone.CFrame * CFrame.new(0, 2, -zone.Size.Z / 2 - 0.6)
	b:SetAttribute("Cab", cab:GetFullName())
	b.Parent = workspace
	barrier = b
end

UI.onElevatorCmd = function(cmd, value)
	Sounds.play("UIClick", workspace.CurrentCamera)
	if cmd == "leave" then
		setBarrier(nil)
	end
	Remotes.ElevatorCmd:FireServer(cmd, value)
end

Remotes.ElevatorUI.OnClientEvent:Connect(function(data)
	local ok, err = pcall(setBarrier, data and data.cab or nil)
	if not ok then
		warn("Aufzug-Wand:", err)
	end
	UI.elevator(data)
end)

Remotes.ShowNote.OnClientEvent:Connect(function(title, text)
	Sounds.play("PageTurn", workspace.CurrentCamera)
	UI.showNote(title, text)
end)

Remotes.Hide.OnClientEvent:Connect(function(on)
	UI.closet(on)
end)

Remotes.FlickerWarn.OnClientEvent:Connect(function(duration)
	Atmosphere.flickerWarn(duration)
end)

Remotes.Alarm.OnClientEvent:Connect(function(kind)
	if kind == "Bleiche" then
		UI.notify("ER HAT DICH GESEHEN. LAUF!", Color3.fromRGB(255, 50, 40), 2.5)
	end
	UI.flash(Color3.fromRGB(120, 0, 0), 0.4, 0.6)
end)

Remotes.Jumpscare.OnClientEvent:Connect(function(kind, model)
	UI.setHUDVisible(false)
	Jumpscare.play(kind, model, UI, Controls)
end)

UI.onSpectate = function(step)
	spectate(step)
end

UI.onRunCmd = function(cmd)
	Sounds.play("UIClick", workspace.CurrentCamera)
	UI.deathMenu(false)
	Remotes.RunCmd:FireServer(cmd)
end

Remotes.Phase.OnClientEvent:Connect(function(phase, info)
	info = info or {}
	UI.spectateButtons(phase == "Dead")
	if phase ~= "Failed" then
		UI.deathMenu(false)
		if phase == "Ride" or phase == "Lobby" then
			UI.clearTitle(0.6)
		end
	end
	Atmosphere.setPhase(phase, info)
	local cam = workspace.CurrentCamera
	if phase ~= "Dead" and player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
	if phase == "Lobby" then
		UI.setHUDVisible(false)
		UI.elevator(nil)
		UI.setDepart(nil)
		UI.closet(false)
	elseif phase == "Ride" then
		UI.setHUDVisible(true)
		UI.closet(false)
		UI.elevator(nil)
		if info.up then
			UI.title("▲  NACH OBEN", "Der Aufzug fährt hinauf ...", "", { color = Color3.fromRGB(150, 255, 160), font = Enum.Font.Antique, hold = 4 })
		else
			UI.title("▼  " .. tostring(info.to), "Der Aufzug fährt hinab ...", "", { font = Enum.Font.Antique, hold = 3 })
		end
	elseif phase == "Floor" then
		UI.setHUDVisible(true)
		local def = Config.Floors[info.index or 1]
		UI.title(info.id or "", string.upper(info.name or ""), def and ("Etage " .. info.index .. " von " .. info.total) or "", { hold = 4 })
	elseif phase == "Dead" then
		UI.setHUDVisible(false)
		task.delay(1.6, function()
			if player:GetAttribute("Phase") == "Dead" then
				UI.title("DU BIST TOT", "Geholt von " .. tostring(info.killer), (UserInputService.TouchEnabled and "◀ ▶: den anderen zuschauen" or "Q / E: den anderen zuschauen") .. "  ·  Wenn sie weiterfahren, bist du wieder dabei", { black = true, blackFrom = 0, blackTo = 0.55, hold = 5 })
				spectate(0)
			end
		end)
	elseif phase == "Escaped" then
		UI.setHUDVisible(false)
		UI.title("ENTKOMMEN", "Ihr habt alle " .. tostring(info.floors) .. " Etagen überlebt ... vorerst.", "Zurück in die Lobby ...", {
			black = true,
			blackFrom = 1,
			blackTo = 0,
			fadeIn = 3,
			color = Color3.fromRGB(150, 255, 160),
			font = Enum.Font.Antique,
		})
		task.delay(8.5, function()
			UI.clearTitle(1)
		end)
	elseif phase == "Failed" then
		UI.setHUDVisible(false)
		task.delay(1.4, function()
			if player:GetAttribute("Phase") ~= "Failed" then
				return
			end
			UI.title("IHR SEID TOT", "Das Hotel behält euch auf Etage " .. tostring(info.floor) .. " ...", "Willst du es nochmal versuchen?", { black = true, blackFrom = 0.6, blackTo = 0.15, fadeIn = 2 })
			UI.deathMenu(true, info.floor)
		end)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if UI.noteOpen() and (input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		UI.closeNote()
		return
	end
	if processed then
		return
	end
	if player:GetAttribute("Phase") == "Dead" then
		if input.KeyCode == Enum.KeyCode.Q then
			spectate(-1)
		elseif input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
			spectate(1)
		end
	end
end)

-- HUD-Balken + getragene Sicherungen
game:GetService("RunService").Heartbeat:Connect(function()
	UI.setBars(Controls.getStamina(), (player:GetAttribute("Battery") or 0) / Config.BatteryMax, player:GetAttribute("Flashlight") == true)
	UI.setCarry(player:GetAttribute("Fuses") or 0)
	local _ = lastState
end)
