-- ABWÄRTS · zentrale Farbpalette
-- Jede Farbe im Spiel kommt von hier, damit alles zusammenpasst.

local rgb = Color3.fromRGB

local Palette = {}

-- Grundtöne
Palette.Black = rgb(8, 8, 10)
Palette.Void = rgb(3, 3, 4)
Palette.Bone = rgb(214, 207, 190)
Palette.DirtyWhite = rgb(178, 172, 158)
Palette.Rust = rgb(110, 58, 34)
Palette.Blood = rgb(92, 6, 8)
Palette.BloodDry = rgb(58, 10, 10)
Palette.BloodFresh = rgb(130, 10, 12)
Palette.Brass = rgb(160, 122, 58)
Palette.BrassDark = rgb(96, 70, 34)
Palette.Steel = rgb(92, 94, 98)
Palette.SteelDark = rgb(48, 50, 54)
Palette.WoodDark = rgb(52, 32, 22)
Palette.Wood = rgb(84, 54, 34)
Palette.Paper = rgb(196, 186, 156)
Palette.FuseGlow = rgb(255, 196, 60)
Palette.BatteryGreen = rgb(120, 220, 110)
Palette.WarnRed = rgb(255, 40, 30)
Palette.Ivory = rgb(222, 214, 196)

-- Lobby (Hotel Morgenrot)
Palette.Lobby = {
	Wallpaper = rgb(122, 16, 20), -- tiefroter Samt
	WallpaperDark = rgb(92, 10, 14),
	Wainscot = rgb(40, 22, 16), -- dunkles Holz
	WainscotSlat = rgb(28, 15, 11),
	Trim = rgb(168, 120, 52), -- Goldleiste
	Pilaster = rgb(24, 20, 22), -- schwarzer Marmor
	Carpet = rgb(112, 20, 22),
	Runner = rgb(70, 34, 26),
	RunnerLine = rgb(196, 140, 60),
	Ceiling = rgb(18, 13, 12),
	CeilingRecess = rgb(10, 8, 8),
	Leather = rgb(78, 42, 28),
	Velvet = rgb(70, 12, 20),
	Light = rgb(255, 184, 110),
	Window = rgb(14, 20, 34),
	Plant = rgb(54, 70, 34),
	MarbleDark = rgb(28, 26, 26),
	Rope = rgb(170, 14, 18),
}

-- Etagen-Themen
Palette.Themes = {
	Cellar = {
		Wall = rgb(112, 16, 20),
		WallMaterial = "Fabric",
		Wainscot = rgb(40, 22, 16),
		Trim = rgb(150, 108, 48),
		Floor = rgb(104, 20, 22),
		FloorMaterial = "Carpet",
		HallFloor = rgb(96, 18, 20),
		HallFloorMaterial = "Carpet",
		Ceiling = rgb(20, 14, 12),
		Light = rgb(255, 176, 100),
		Accent = rgb(150, 108, 48),
		Ambient = rgb(10, 5, 5),
	},
	Laundry = {
		Wall = rgb(150, 160, 146),
		WallMaterial = "Concrete",
		Wainscot = rgb(84, 104, 96),
		Trim = rgb(60, 70, 66),
		Floor = rgb(78, 80, 78),
		FloorMaterial = "Slate",
		HallFloor = rgb(70, 72, 70),
		HallFloorMaterial = "Concrete",
		Ceiling = rgb(56, 58, 56),
		Light = rgb(196, 230, 210),
		Accent = rgb(100, 120, 110),
		Ambient = rgb(5, 8, 7),
	},
	Infirmary = {
		Wall = rgb(138, 156, 136),
		WallMaterial = "Plaster",
		Wainscot = rgb(96, 118, 108),
		Trim = rgb(170, 170, 160),
		Floor = rgb(112, 118, 104),
		FloorMaterial = "Marble",
		HallFloor = rgb(96, 102, 92),
		HallFloorMaterial = "Marble",
		Ceiling = rgb(84, 90, 84),
		Light = rgb(210, 236, 255),
		Accent = rgb(150, 30, 30),
		Ambient = rgb(5, 7, 8),
	},
	Maw = {
		Wall = rgb(68, 18, 22),
		WallMaterial = "Slate",
		Wainscot = rgb(40, 10, 14),
		Trim = rgb(30, 8, 10),
		Floor = rgb(46, 16, 18),
		FloorMaterial = "Slate",
		HallFloor = rgb(38, 12, 14),
		HallFloorMaterial = "Basalt",
		Ceiling = rgb(28, 8, 10),
		Light = rgb(255, 70, 50),
		Accent = rgb(150, 20, 24),
		Ambient = rgb(10, 2, 2),
	},
}

-- Monster
Palette.Monsters = {
	BleicheSkin = rgb(208, 202, 188),
	BleicheShadow = rgb(150, 144, 132),
	BleicheVein = rgb(96, 70, 80),
	PuppePorcelain = rgb(232, 226, 214),
	PuppeCrack = rgb(30, 26, 26),
	PuppeJoint = rgb(160, 150, 136),
	LauscherSkin = rgb(52, 44, 52),
	LauscherFlesh = rgb(120, 30, 40),
	FlackernCore = rgb(6, 4, 6),
	EyeRed = rgb(255, 20, 10),
	EyeWhite = rgb(255, 250, 230),
	Teeth = rgb(226, 216, 180),
	Gums = rgb(80, 10, 16),
}

return Palette
