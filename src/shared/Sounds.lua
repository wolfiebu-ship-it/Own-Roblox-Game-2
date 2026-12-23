-- Alle Sounds des Spiels an einer Stelle.
--
-- Die passenden Audiodateien liegen in assets/audio/ (selbst erzeugt, frei
-- verwendbar). So bindest du sie ein:
--   1. Roblox Studio -> Fenster "Asset-Manager" -> "Massenimport" -> alle .ogg wählen
--   2. Rechtsklick auf jede Datei -> "ID kopieren"
--   3. Die Zahl hier als "rbxassetid://123..." eintragen.
-- Leere IDs werden einfach übersprungen, das Spiel läuft auch ohne Ton.

local Sounds = {
	-- Atmosphäre (Client)
	AmbientLobby = { Id = "", Volume = 0.45, Looped = true }, -- ambient_lobby.ogg
	AmbientDeep = { Id = "", Volume = 0.55, Looped = true }, -- ambient_deep.ogg
	Heartbeat = { Id = "", Volume = 0, Looped = true }, -- heartbeat.ogg (Lautstärke wird dynamisch gesetzt)
	Whisper = { Id = "", Volume = 0.5 }, -- whisper.ogg
	Knock = { Id = "", Volume = 0.7 }, -- knock.ogg
	Thunder = { Id = "", Volume = 0.6 }, -- thunder.ogg
	Sting = { Id = "", Volume = 1 }, -- sting.ogg (Jumpscare)
	FlickerBuzz = { Id = "", Volume = 0.6 }, -- flicker_buzz.ogg
	Rumble = { Id = "", Volume = 0.9 }, -- rumble.ogg (Das Flackern kündigt sich an)
	UIClick = { Id = "", Volume = 0.4 }, -- click.ogg
	PageTurn = { Id = "", Volume = 0.6 }, -- page.ogg
	FlashlightClick = { Id = "", Volume = 0.5 }, -- click.ogg

	-- Aufzug (Server, 3D)
	ElevatorDing = { Id = "", Volume = 0.8 }, -- ding.ogg
	ElevatorDoors = { Id = "", Volume = 0.7 }, -- doors.ogg
	ElevatorHum = { Id = "", Volume = 0.6, Looped = true }, -- elevator_hum.ogg

	-- Interaktion (Server, 3D)
	FusePickup = { Id = "", Volume = 0.7 }, -- fuse.ogg
	FuseInsert = { Id = "", Volume = 0.9 }, -- fuse_insert.ogg
	DoorCreak = { Id = "", Volume = 0.7 }, -- door_creak.ogg
	DoorBang = { Id = "", Volume = 1 }, -- door_bang.ogg
	ClosetDoor = { Id = "", Volume = 0.6 }, -- closet.ogg

	-- Monster (Server, 3D)
	BleicheSteps = { Id = "", Volume = 0.9, Looped = true }, -- steps_heavy.ogg
	BleicheScream = { Id = "", Volume = 1 }, -- scream.ogg
	PuppeCrack = { Id = "", Volume = 0.9 }, -- crack.ogg
	LauscherClick = { Id = "", Volume = 0.8, Looped = true }, -- clicks.ogg
	LauscherShriek = { Id = "", Volume = 1 }, -- shriek.ogg
	FlackernRoar = { Id = "", Volume = 1, Looped = true }, -- roar.ogg
}

-- Erstellt einen Sound (oder nil, wenn keine ID eingetragen ist)
function Sounds.make(name, parent, rollOff)
	local def = Sounds[name]
	if type(def) ~= "table" or def.Id == nil or def.Id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = def.Id
	s.Volume = def.Volume or 0.7
	s.Looped = def.Looped == true
	if rollOff then
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = rollOff[1]
		s.RollOffMaxDistance = rollOff[2]
	end
	s.Parent = parent
	return s
end

-- Einmal abspielen und danach aufräumen
function Sounds.play(name, parent, rollOff)
	local s = Sounds.make(name, parent, rollOff)
	if s then
		s.Looped = false
		s:Play()
		s.Ended:Connect(function()
			s:Destroy()
		end)
		task.delay(15, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
	return s
end

return Sounds
