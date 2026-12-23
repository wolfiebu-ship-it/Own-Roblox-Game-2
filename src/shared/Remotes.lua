-- Zentrale Liste aller RemoteEvents. Der Server legt sie an, der Client wartet darauf.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"Notify", -- Server -> Client: kurze Meldung (Text, Farbe, Dauer)
	"State", -- Server -> Client: HUD-Status (Etage, Sicherungen, Akku ...)
	"Jumpscare", -- Server -> Client: Monster hat dich erwischt
	"ShowNote", -- Server -> Client: Notiz anzeigen
	"Phase", -- Server -> Client: "Lobby" | "Ride" | "Floor" | "Dead" | "Escaped" | "Failed"
	"FlickerWarn", -- Server -> Client: Licht flackert (Das Flackern kommt)
	"ElevatorUI", -- Server -> Client: Countdown im Lobby-Aufzug
	"ElevatorCmd", -- Client -> Server: Personenzahl wählen / sofort starten
	"RunCmd", -- Client -> Server: nach dem Tod "retry" oder "lobby"
	"Flashlight", -- Client -> Server: Taschenlampe an/aus
	"Look", -- Client -> Server: Blickrichtung der Kamera (für Die Puppe)
	"Hide", -- Server -> Client: im Schrank / wieder draußen
	"Stats", -- Server -> Client: Ergebnis am Ende
	"Alarm", -- Server -> Client: ein Monster hat dich entdeckt
}

local Remotes = {}

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(NAMES) do
		local ev = folder:FindFirstChild(name)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = folder
		end
		Remotes[name] = ev
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes", 12)
	if not folder then
		error("Der SERVER-Code läuft nicht! Prüfe das Script in ServerScriptService: oben muss SERVER-Script stehen. Fehler siehst du unter Ansicht › Ausgabe.", 0)
	end
	for _, name in ipairs(NAMES) do
		local ev = folder:WaitForChild(name, 15)
		if not ev then
			error("Verbindung '" .. name .. "' fehlt: Server- und Client-Code passen nicht zusammen. Bitte BEIDE Skripte neu kopieren!", 0)
		end
		Remotes[name] = ev
	end
end

return Remotes
