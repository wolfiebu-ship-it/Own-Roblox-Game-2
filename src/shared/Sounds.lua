-- Alle Sounds des Spiels an einer Stelle.
--
-- Die passenden Audiodateien liegen in assets/audio/ (selbst erzeugt, frei
-- verwendbar). So bindest du sie ein:
--   1. Roblox Studio -> Fenster "Asset-Manager" -> "Massenimport" -> alle .ogg wählen
--   2. Rechtsklick auf jede Datei -> "ID kopieren"
--   3. Die Zahl hier als "rbxassetid://123..." eintragen.
-- Leere IDs werden einfach übersprungen, das Spiel läuft auch ohne Ton.
-- Viele Einträge benutzen eingebaute Roblox-Geräusche (rbxasset://...),
-- verlangsamt und mit Hall – die funktionieren sofort ohne Hochladen.

local Sounds = {
	-- Atmosphäre (Client)
	AmbientLobby = { Id = "rbxasset://sounds/action_falling.mp3", Volume = 0.55, Looped = true, Speed = 0.32, Fx = "Cave" }, -- ambient_lobby.ogg
	AmbientDeep = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.7, Looped = true, Speed = 0.22, Fx = "Deep" }, -- ambient_deep.ogg
	Heartbeat = { Id = "", Volume = 0, Looped = true }, -- heartbeat.ogg (Lautstärke wird dynamisch gesetzt)
	HeartLub = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 1, Speed = 0.32, Fx = "Deep" }, -- Herzschlag (Puls)
	HeartDub = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.7, Speed = 0.28, Fx = "Deep" },
	Whisper = { Id = "rbxasset://sounds/action_get_up.mp3", Volume = 0.6, Speed = 0.55, Fx = "Cave" }, -- whisper.ogg
	Knock = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.9, Speed = 0.7, Fx = "Cave" }, -- knock.ogg
	Thunder = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 0.9, Speed = 0.22, Fx = "Deep" }, -- thunder.ogg
	Sting = { Id = "rbxasset://sounds/impact_water.mp3", Volume = 1, Speed = 0.6, Fx = "Scream" }, -- sting.ogg (Jumpscare)
	FlickerBuzz = { Id = "", Volume = 0.6 }, -- flicker_buzz.ogg
	Rumble = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 1, Speed = 0.15, Fx = "Deep" }, -- rumble.ogg (Das Flackern kündigt sich an)
	UIClick = { Id = "rbxasset://sounds/action_footsteps_plastic.mp3", Volume = 0.4, Speed = 1.6 }, -- click.ogg
	PageTurn = { Id = "", Volume = 0.6 }, -- page.ogg
	FlashlightClick = { Id = "", Volume = 0.5 }, -- click.ogg

	-- Aufzug (Server, 3D)
	ElevatorDing = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.8, Speed = 0.55, Fx = "Cave" }, -- ding.ogg
	ElevatorDoors = { Id = "rbxasset://sounds/action_falling.mp3", Volume = 0.5, Speed = 0.6 }, -- doors.ogg
	ElevatorHum = { Id = "rbxasset://sounds/action_swim.mp3", Volume = 0.6, Looped = true, Speed = 0.3, Fx = "Deep" }, -- elevator_hum.ogg

	-- Interaktion (Server, 3D)
	FusePickup = { Id = "", Volume = 0.7 }, -- fuse.ogg
	FuseInsert = { Id = "", Volume = 0.9 }, -- fuse_insert.ogg
	DoorCreak = { Id = "", Volume = 0.7 }, -- door_creak.ogg
	DoorBang = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 1, Speed = 0.45, Fx = "Cave" }, -- door_bang.ogg
	ClosetDoor = { Id = "rbxasset://sounds/action_jump_land.mp3", Volume = 0.5, Speed = 1.1 }, -- closet.ogg

	-- Monster (Server, 3D)
	BleicheSteps = { Id = "rbxasset://sounds/action_footsteps_plastic.mp3", Volume = 1, Looped = true, Speed = 0.55, Fx = "Cave" }, -- steps_heavy.ogg
	BleicheScream = { Id = "rbxasset://sounds/action_falling.mp3", Volume = 1, Speed = 1.4, Fx = "Scream" }, -- scream.ogg
	PuppeCrack = { Id = "", Volume = 0.9 }, -- crack.ogg
	LauscherClick = { Id = "", Volume = 0.8, Looped = true }, -- clicks.ogg
	LauscherShriek = { Id = "rbxasset://sounds/action_falling.mp3", Volume = 1, Speed = 1.8, Fx = "Scream" }, -- shriek.ogg
	FlackernRoar = { Id = "rbxasset://sounds/action_falling.mp3", Volume = 1, Looped = true, Speed = 0.4, Fx = "Scream" }, -- roar.ogg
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
	s.PlaybackSpeed = def.Speed or 1
	-- Effekte machen die eingebauten Roblox-Geräusche gruselig
	if def.Fx == "Cave" or def.Fx == "Deep" or def.Fx == "Scream" then
		local rev = Instance.new("ReverbSoundEffect")
		rev.DecayTime = def.Fx == "Deep" and 6 or 3.5
		rev.Density = 1
		rev.Diffusion = 1
		rev.WetLevel = def.Fx == "Scream" and -2 or 2
		rev.DryLevel = -4
		rev.Parent = s
	end
	if def.Fx == "Deep" then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain = -30
		eq.MidGain = -6
		eq.LowGain = 8
		eq.Parent = s
	end
	if def.Fx == "Scream" then
		local d = Instance.new("DistortionSoundEffect")
		d.Level = 0.6
		d.Parent = s
		local p = Instance.new("PitchShiftSoundEffect")
		p.Octave = 0.6
		p.Parent = s
	end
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
