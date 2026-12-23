-- ABWÄRTS · zentrale Spielkonfiguration
-- Alle Werte, die das Spielgefühl bestimmen, stehen hier an einer Stelle.

local Config = {}

Config.GameTitle = "ABWÄRTS"
Config.HotelName = "HOTEL MORGENROT"

-- Gruppe / Aufzug in der Lobby
Config.MaxParty = 6 -- maximal 6 Spieler pro Aufzug
Config.LobbyCountdown = 20 -- Sekunden, sobald jemand im Aufzug steht
Config.FullCountdown = 3 -- Sekunden, wenn alle gewählten Spieler drin sind (oder "Starten")
Config.ChooseTimeout = 25 -- so lange darf der Erste die Personenzahl wählen, sonst gilt 6
Config.ElevatorRideTime = 9 -- Fahrtzeit zwischen den Etagen

-- Spieler
Config.WalkSpeed = 12
Config.SprintSpeed = 21
Config.CrouchSpeed = 6
Config.StaminaMax = 100
Config.StaminaDrain = 22 -- pro Sekunde beim Sprinten
Config.StaminaRegen = 14 -- pro Sekunde
Config.BatteryMax = 100
Config.BatteryDrain = 1.1 -- pro Sekunde mit eingeschalteter Lampe
Config.BatteryPickup = 45
Config.ValveCount = 3
Config.GeneratorHold = 4

-- Raster der Etagen (in Studs)
Config.CellSize = 28
Config.WallHeight = 14
Config.WallThickness = 1
Config.HallWidth = 10
Config.DoorHeight = 10
Config.CabSize = 14 -- Innenmaß der Aufzugskabine

-- Wo die Etagen in der Welt erzeugt werden (weit weg von der Lobby)
Config.RunOrigin = Vector3.new(0, -400, 3000)
Config.RunSpacing = 1200 -- Abstand zwischen parallelen Gruppen

-- Etagen von oben nach unten
Config.Floors = {
	{
		Id = "B1",
		Tasks = { "Fuses", "Generator" }, -- Aufgaben dieser Etage
		Name = "Hotelkeller",
		Theme = "Cellar",
		GridSize = 6,
		Fuses = 3,
		Monsters = { "Bleiche" },
		Flackern = false,
		FogEnd = 85,
	},
	{
		Id = "B2",
		Tasks = { "Fuses", "Valves" }, -- Aufgaben dieser Etage
		Name = "Wäscherei",
		Theme = "Laundry",
		GridSize = 7,
		Fuses = 3,
		Monsters = { "Bleiche" },
		Flackern = true,
		FogEnd = 80,
	},
	{
		Id = "B3",
		Tasks = { "Fuses", "Generator" }, -- Aufgaben dieser Etage
		Name = "Krankenstation",
		Theme = "Infirmary",
		GridSize = 7,
		Fuses = 4,
		Monsters = { "Puppe", "Puppe" },
		Flackern = true,
		FogEnd = 75,
	},
	{
		Id = "B4",
		Tasks = { "Fuses", "Valves", "Generator" }, -- Aufgaben dieser Etage
		Name = "Der Schlund",
		Theme = "Maw",
		GridSize = 8,
		Fuses = 5,
		Monsters = { "Lauscher", "Bleiche" },
		Flackern = true,
		FogEnd = 65,
	},
}

-- Monster-Werte
Config.Monsters = {
	Bleiche = {
		DisplayName = "Der Bleiche",
		PatrolSpeed = 8,
		ChaseSpeed = 18.5,
		SightRange = 70,
		SightRangeLit = 95, -- wenn deine Lampe an ist, sieht er dich früher
		CloseSense = 11, -- so nah spürt er dich auch ohne Sicht
		KillRange = 4.2,
		LoseTime = 6,
		HipHeight = 5.2,
		SpawnDelay = 30,
	},
	Puppe = {
		DisplayName = "Die Puppe",
		Speed = 30,
		SeeRangeDark = 24, -- ohne Licht erkennst du sie nur aus der Nähe
		SeeRangeLit = 110,
		KillRange = 3.8,
		HipHeight = 3.2,
		SpawnDelay = 20,
	},
	Lauscher = {
		DisplayName = "Der Lauscher",
		WanderSpeed = 7,
		HuntSpeed = 21,
		HearSprint = 75,
		HearWalk = 24,
		KillRange = 4.5,
		HipHeight = 2.4,
		SpawnDelay = 25,
	},
	Flackern = {
		DisplayName = "Das Flackern",
		Speed = 62,
		KillRadius = 15,
		WarnTime = 5,
		IntervalMin = 70,
		IntervalMax = 120,
		FirstDelay = 55,
	},
}

return Config
