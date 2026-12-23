-- Die Aufzüge in der Lobby: Spieler steigen ein (max. 6), ein Countdown
-- läuft, die Türen schließen sich – und die Gruppe fährt hinab.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Doors = require(script.Parent.Doors)
local PlayerService = require(script.Parent.PlayerService)

local LobbyService = {}

local cabs = {}

local function zoneContains(zone, pos)
	local rel = zone.CFrame:PointToObjectSpace(pos)
	local h = zone.Size / 2
	return math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y + 2 and math.abs(rel.Z) <= h.Z
end

local Elevator = require(ReplicatedStorage.Shared.Build.Elevator)

local GOLD = Color3.fromRGB(255, 196, 80)
local GREEN = Color3.fromRGB(120, 255, 140)
local RED = Color3.fromRGB(255, 80, 60)

local function setOuterText(cab, big, small, color)
	Elevator.setBoard(cab, big, small, color)
end

local function occupants(state)
	local list = {}
	local zone = state.cab:FindFirstChild("Zone")
	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and p:GetAttribute("Phase") == "Lobby" and PlayerService.isAlive(p) and zoneContains(zone, hrp.Position) then
			table.insert(list, p)
		end
	end
	-- wer zuerst drin war, hat Vorrang
	table.sort(list, function(a, b)
		local ta, tb = state.joined[a] or math.huge, state.joined[b] or math.huge
		if ta == tb then
			return a.UserId < b.UserId
		end
		return ta < tb
	end)
	return list
end

local function depart(state, group)
	state.busy = true
	setOuterText(state.cab, "ABFAHRT", "▼ ▼ ▼", RED)
	Doors.elevator(state.cab, false)
	-- wer jetzt noch drin ist, fährt mit (max. 6)
	local final = {}
	for _, p in ipairs(occupants(state)) do
		if #final < (state.capacity or Config.MaxParty) then
			table.insert(final, p)
		end
	end
	if #final == 0 then
		final = group
	end
	local riders = {}
	for _, p in ipairs(final) do
		if p.Parent and PlayerService.isAlive(p) then
			table.insert(riders, p)
		end
	end
	for _, p in ipairs(riders) do
		Remotes.ElevatorUI:FireClient(p, nil)
	end
	Sounds.play("ElevatorHum", state.cab:FindFirstChild("Floor"), { 10, 80 })
	task.wait(1.2)
	if #riders > 0 then
		LobbyService.startRun(riders)
	end
	-- leerer Aufzug kommt zurück
	setOuterText(state.cab, "▼ ▼ ▼", "UNTERWEGS", RED)
	task.wait(6)
	Sounds.play("ElevatorDing", state.cab:FindFirstChild("Floor"), { 10, 80 })
	Doors.elevator(state.cab, true)
	state.countdown = nil
	state.joined = {}
	state.host = nil
	state.capacity = nil
	state.hostSince = nil
	state.busy = false
end

local function tick(state, dt)
	if state.busy then
		return
	end
	local list = occupants(state)
	for _, p in ipairs(list) do
		state.joined[p] = state.joined[p] or os.clock()
	end
	for p in pairs(state.joined) do
		if not table.find(list, p) then
			state.joined[p] = nil
			Remotes.ElevatorUI:FireClient(p, nil)
		end
	end

	-- Aufzug leer: alles zurücksetzen
	if #list == 0 then
		state.countdown = nil
		state.host = nil
		state.capacity = nil
		state.hostSince = nil
		setOuterText(state.cab, "0 / " .. Config.MaxParty, "FREI", GOLD)
		return
	end

	-- wer zuerst drin ist, bestimmt die Personenzahl
	if not state.host or not table.find(list, state.host) then
		state.host = list[1]
		state.hostSince = os.clock()
	end
	-- wählt der Erste zu lange nichts, gilt automatisch die volle Kabine
	if not state.capacity and os.clock() - state.hostSince > Config.ChooseTimeout then
		state.capacity = Config.MaxParty
	end
	local cap = state.capacity or Config.MaxParty

	local riders = {}
	for k, p in ipairs(list) do
		if k <= cap then
			table.insert(riders, p)
		else
			-- zu viele: freundlich hinausschieben
			PlayerService.notify(p, "Der Aufzug ist voll (" .. cap .. " Personen)!", Color3.fromRGB(255, 120, 80), 2)
			local exit = state.cab:FindFirstChild("Zone").CFrame * CFrame.new(0, 0, -11)
			PlayerService.teleport(p, exit)
		end
	end

	local secs
	if state.capacity then
		if not state.countdown then
			state.countdown = Config.LobbyCountdown
		end
		-- alle gewählten Spieler drin: gleich geht's los
		if #riders >= cap then
			state.countdown = math.min(state.countdown, Config.FullCountdown)
		end
		state.countdown -= dt
		secs = math.max(0, math.ceil(state.countdown))
		local color = #riders >= cap and GREEN or (secs <= 5 and RED or GOLD)
		setOuterText(state.cab, #riders .. " / " .. cap, string.format("ABFAHRT %ds", secs), color)
	else
		setOuterText(state.cab, #riders .. " / ?", "WÄHLE PERSONEN", GOLD)
	end

	local names = {}
	for _, p in ipairs(riders) do
		table.insert(names, p.DisplayName)
	end
	for _, p in ipairs(riders) do
		Remotes.ElevatorUI:FireClient(p, {
			seconds = secs,
			count = #riders,
			max = Config.MaxParty,
			capacity = state.capacity,
			isHost = p == state.host,
			cab = state.cab,
			host = state.host and state.host.DisplayName or "",
			names = names,
		})
	end
	if state.countdown and state.countdown <= 0 then
		task.spawn(depart, state, riders)
	end
end

-- Befehle vom Ersten im Aufzug: Personenzahl wählen / sofort starten
local function onCommand(player, cmd, value)
	local ok, err = pcall(function()
		LobbyService.command(player, cmd, value)
	end)
	if not ok then
		warn("Aufzug-Befehl:", err)
		if _G.__ABWAERTS_REPORT then
			_G.__ABWAERTS_REPORT("Aufzug-Knopf: " .. tostring(err), true)
		end
	end
end

function LobbyService.command(player, cmd, value)
	-- Aussteigen: vor den Aufzug setzen (jeder darf das)
	if cmd == "leave" then
		for _, state in ipairs(cabs) do
			if state.joined[player] and not state.busy then
				state.joined[player] = nil
				if state.host == player then
					state.host = nil
				end
				local exit = state.cab:FindFirstChild("Zone").CFrame * CFrame.new(0, -1.5, -12)
				PlayerService.teleport(player, CFrame.lookAt(exit.Position, exit.Position + exit.LookVector))
				Remotes.ElevatorUI:FireClient(player, nil)
				return
			end
		end
		return
	end
	for _, state in ipairs(cabs) do
		if state.host == player and not state.busy then
			if cmd == "capacity" and type(value) == "number" then
				local n = math.clamp(math.floor(value), 1, Config.MaxParty)
				state.capacity = n
				Sounds.play("UIClick", state.cab:FindFirstChild("Floor"), { 10, 60 })
			elseif cmd == "start" then
				state.capacity = state.capacity or Config.MaxParty
				state.countdown = math.min(state.countdown or Config.FullCountdown, Config.FullCountdown)
			end
			return
		end
	end
end

function LobbyService.start(lobbyCabs, startRun)
	LobbyService.startRun = startRun
	Remotes.ElevatorCmd.OnServerEvent:Connect(onCommand)
	for _, cab in ipairs(lobbyCabs) do
		local state = { cab = cab, joined = {}, countdown = nil, busy = false }
		table.insert(cabs, state)
		Doors.elevator(cab, true, true)
	end
	task.spawn(function()
		while true do
			local dt = task.wait(0.25)
			for _, state in ipairs(cabs) do
				local ok, err = pcall(tick, state, dt)
				if not ok then
					warn("Lobby-Aufzug:", err)
					if not state.reported and _G.__ABWAERTS_REPORT then
						state.reported = true
						_G.__ABWAERTS_REPORT("Aufzug: " .. tostring(err), true)
					end
				end
			end
		end
	end)
end

return LobbyService
