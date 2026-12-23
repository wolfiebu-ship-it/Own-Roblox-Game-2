-- Spieler: Charakter laden, Taschenlampe, Akku, Bestenliste, Speichern.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local PlayerService = {}

-- Wo soll der nächste Charakter erscheinen? (player -> CFrame)
local pendingSpawn = {}
-- Callback, wenn ein Spieler stirbt: function(player)
PlayerService.onDied = nil
PlayerService.lobbySpawn = CFrame.new(0, 4, 20)

local store
pcall(function()
	store = DataStoreService:GetDataStore("Abwaerts_v1")
end)

local GROUP = "Spieler"
pcall(function()
	PhysicsService:RegisterCollisionGroup(GROUP)
	PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)
end)

local function setGroup(character)
	for _, d in ipairs(character:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = GROUP
		end
	end)
end

-- Taschenlampe am Kopf (für die anderen sichtbar; der eigene Client
-- benutzt stattdessen ein Licht an der Kamera)
local function addFlashlight(character, player)
	local head = character:WaitForChild("Head", 5)
	if not head then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "FlashlightAttachment"
	att.CFrame = CFrame.new(0.4, -0.3, -0.6)
	att.Parent = head
	local light = Instance.new("SpotLight")
	light.Name = "Flashlight"
	light.Brightness = 3.2
	light.Range = 55
	light.Angle = 52
	light.Color = Color3.fromRGB(255, 242, 220)
	light.Shadows = true
	light.Face = Enum.NormalId.Front
	light.Enabled = player:GetAttribute("Flashlight") == true
	light.Parent = att
end

function PlayerService.setFlashlight(player, on)
	if on and (player:GetAttribute("Battery") or 0) <= 0 then
		on = false
	end
	player:SetAttribute("Flashlight", on)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local att = head and head:FindFirstChild("FlashlightAttachment")
	local light = att and att:FindFirstChild("Flashlight")
	if light then
		light.Enabled = on
	end
end

-- Charakter laden und an eine Stelle setzen
function PlayerService.spawnAt(player, cf)
	pendingSpawn[player] = cf
	player:LoadCharacter()
end

function PlayerService.teleport(player, cf)
	local char = player.Character
	if char and char.PrimaryPart then
		char:PivotTo(cf)
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

function PlayerService.isAlive(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0 and player:GetAttribute("Dying") ~= true
end

local function onCharacter(player, character)
	local hum = character:WaitForChild("Humanoid")
	hum.WalkSpeed = Config.WalkSpeed
	hum.BreakJointsOnDeath = false
	setGroup(character)
	player:SetAttribute("Dying", false)
	player:SetAttribute("Hidden", false)
	player:SetAttribute("Fuses", 0)
	task.spawn(addFlashlight, character, player)
	local cf = pendingSpawn[player]
	pendingSpawn[player] = nil
	if cf then
		task.defer(function()
			if character.Parent then
				character:PivotTo(cf)
			end
		end)
	end
	hum.Died:Connect(function()
		PlayerService.setFlashlight(player, false)
		if PlayerService.onDied then
			PlayerService.onDied(player)
		end
	end)
end

local function setupLeaderstats(player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local depth = Instance.new("IntValue")
	depth.Name = "Tiefste Etage"
	depth.Parent = ls
	local escaped = Instance.new("IntValue")
	escaped.Name = "Entkommen"
	escaped.Parent = ls
	ls.Parent = player
	if store then
		task.spawn(function()
		local ok, data = pcall(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
		if ok and type(data) == "table" then
			depth.Value = data.depth or 0
			escaped.Value = data.escaped or 0
		end
		end)
	end
end

local function save(player)
	if not store then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local data = { depth = ls["Tiefste Etage"].Value, escaped = ls.Entkommen.Value }
	pcall(function()
		store:SetAsync("p_" .. player.UserId, data)
	end)
end

function PlayerService.recordDepth(player, floorIndex)
	local ls = player:FindFirstChild("leaderstats")
	if ls and ls["Tiefste Etage"].Value < floorIndex then
		ls["Tiefste Etage"].Value = floorIndex
	end
end

function PlayerService.recordEscape(player)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		ls.Entkommen.Value += 1
	end
end

function PlayerService.setPhase(player, phase, info)
	player:SetAttribute("Phase", phase)
	Remotes.Phase:FireClient(player, phase, info)
end

function PlayerService.notify(player, text, color, duration)
	Remotes.Notify:FireClient(player, text, color, duration)
end

function PlayerService.start()
	Players.CharacterAutoLoads = false

	local function onPlayer(player)
		player:SetAttribute("Battery", Config.BatteryMax)
		player:SetAttribute("Flashlight", false)
		player:SetAttribute("Phase", "Lobby")
		setupLeaderstats(player)
		player.CharacterAdded:Connect(function(c)
			onCharacter(player, c)
		end)
		PlayerService.spawnAt(player, PlayerService.lobbySpawn)
	end
	local function safeOnPlayer(player)
		local ok, err = pcall(onPlayer, player)
		if not ok then
			warn("[ABWÄRTS] Spieler-Start:", err)
		end
		-- Sicherheitsnetz: nach ein paar Sekunden ohne Figur trotzdem laden
		task.delay(4, function()
			if player.Parent and not player.Character then
				pcall(PlayerService.spawnAt, player, PlayerService.lobbySpawn)
			end
		end)
	end
	Players.PlayerAdded:Connect(safeOnPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(safeOnPlayer, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		pendingSpawn[player] = nil
		save(player)
	end)
	game:BindToClose(function()
		for _, p in ipairs(Players:GetPlayers()) do
			save(p)
		end
	end)

	Remotes.Flashlight.OnServerEvent:Connect(function(player, on)
		if type(on) ~= "boolean" then
			return
		end
		PlayerService.setFlashlight(player, on)
	end)

	-- Akku leert sich nur auf den Etagen
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("Flashlight") and p:GetAttribute("Phase") == "Floor" then
				local b = (p:GetAttribute("Battery") or 0) - Config.BatteryDrain * step
				if b <= 0 then
					b = 0
					PlayerService.setFlashlight(p, false)
					PlayerService.notify(p, "Der Akku ist leer ...", Color3.fromRGB(255, 120, 80), 3)
				end
				p:SetAttribute("Battery", b)
			end
		end
	end)
end

return PlayerService
