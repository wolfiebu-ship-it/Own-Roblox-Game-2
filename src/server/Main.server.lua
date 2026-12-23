-- ABWÄRTS · Server-Start
-- Baut die Lobby (falls sie nicht schon in der Place-Datei liegt) und startet
-- alle Dienste.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
require(Shared.Remotes) -- legt die RemoteEvents an
local Lobby = require(Shared.Build.Lobby)

local Services = script.Parent.Services
local PlayerService = require(Services.PlayerService)
local LobbyService = require(Services.LobbyService)
local RunManager = require(Services.RunManager)

-- Grundbeleuchtung (der Client passt sie je nach Ort an)
Lighting.ClockTime = 0
Lighting.Brightness = 0
Lighting.GlobalShadows = true

-- Statusmeldung (im Kopier-Skript gibt es eine Bildschirm-Anzeige)
local function status(msg, isError)
	if isError then
		warn("[ABWÄRTS] " .. msg)
	else
		print("[ABWÄRTS] " .. msg)
	end
	local report = _G.__ABWAERTS_REPORT
	if report then
		report(msg, isError)
	end
end

-- Jeder Startschritt einzeln abgesichert: ein Fehler blockiert nicht den Rest
local function step(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		status(name .. " fehlgeschlagen: " .. tostring(err), true)
	end
	return ok
end

-- Lobby holen oder bauen
local lobby = workspace:FindFirstChild("Lobby")
local cabs = {}
step("Lobby bauen", function()
	if lobby then
		for _, cab in ipairs(lobby:WaitForChild("Aufzüge"):GetChildren()) do
			table.insert(cabs, cab)
		end
		table.sort(cabs, function(a, b)
			return a.Name < b.Name
		end)
	else
		lobby, cabs = Lobby.build(workspace, 1931)
	end
	local spawn = lobby:FindFirstChild("LobbySpawn")
	if spawn then
		PlayerService.lobbySpawn = spawn.CFrame + Vector3.new(0, 3.5, 0)
	end
end)

step("Spieler-Dienst", PlayerService.start)
step("Runden-Dienst", RunManager.start)
task.spawn(step, "Aufzüge", function()
	LobbyService.start(cabs, RunManager.startRun)
end)

print("[ABWÄRTS] Server bereit. Steig in den Aufzug ...")
