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

local function setOuterText(cab, text)
	local d = cab:FindFirstChild("OuterDisplay")
	local gui = d and d:FindFirstChildOfClass("SurfaceGui")
	if gui and gui:FindFirstChild("Text") then
		gui.Text.Text = text
	end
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
	setOuterText(state.cab, "ABFAHRT")
	Doors.elevator(state.cab, false)
	-- wer jetzt noch drin ist, fährt mit (max. 6)
	local final = {}
	for _, p in ipairs(occupants(state)) do
		if #final < Config.MaxParty then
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
	setOuterText(state.cab, "▼ ▼ ▼")
	task.wait(6)
	Sounds.play("ElevatorDing", state.cab:FindFirstChild("Floor"), { 10, 80 })
	Doors.elevator(state.cab, true)
	state.countdown = nil
	state.joined = {}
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
	local riders = {}
	for k, p in ipairs(list) do
		if k <= Config.MaxParty then
			table.insert(riders, p)
		else
			-- zu viele: freundlich hinausschieben
			PlayerService.notify(p, "Der Aufzug ist voll (max. " .. Config.MaxParty .. ")!", Color3.fromRGB(255, 120, 80), 2)
			local exit = state.cab:FindFirstChild("Zone").CFrame * CFrame.new(0, 0, -11)
			PlayerService.teleport(p, exit)
		end
	end

	if #riders == 0 then
		state.countdown = nil
		setOuterText(state.cab, "0 / " .. Config.MaxParty)
		return
	end
	if not state.countdown then
		state.countdown = Config.LobbyCountdown
	end
	if #riders >= Config.MaxParty then
		state.countdown = math.min(state.countdown, Config.FullCountdown)
	end
	state.countdown -= dt
	local secs = math.max(0, math.ceil(state.countdown))
	setOuterText(state.cab, #riders .. " / " .. Config.MaxParty .. "  ·  " .. secs .. "s")
	local names = {}
	for _, p in ipairs(riders) do
		table.insert(names, p.DisplayName)
	end
	for _, p in ipairs(riders) do
		Remotes.ElevatorUI:FireClient(p, { seconds = secs, count = #riders, max = Config.MaxParty, names = names })
	end
	if state.countdown <= 0 then
		task.spawn(depart, state, riders)
	end
end

function LobbyService.start(lobbyCabs, startRun)
	LobbyService.startRun = startRun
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
				end
			end
		end
	end)
end

return LobbyService
