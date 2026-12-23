-- Alter Messing-Aufzug von 1931. Wird in der Lobby und auf jeder Etage benutzt.
-- cf: Mitte des Kabinenbodens. Die Türen zeigen in Richtung cf.LookVector (-Z).

local Config = require(script.Parent.Parent.Config)
local Palette = require(script.Parent.Parent.Palette)
local U = require(script.Parent.Util)

local Elevator = {}

-- Anzeigetafel mit großer Zahl (z. B. "2 / 4") und kleiner Zeile (Countdown)
function Elevator.makeBoard(part, big)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Board"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.Parent = part
	local function lbl(name, pos, size, color, font)
		local t = Instance.new("TextLabel")
		t.Name = name
		t.BackgroundTransparency = 1
		t.Position = pos
		t.Size = size
		t.TextScaled = true
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.3
		t.TextStrokeColor3 = Color3.fromRGB(120, 20, 0)
		t.Text = ""
		if Font and Font.fromEnum then
			t.FontFace = Font.fromEnum(font)
		end
		t.Parent = gui
		return t
	end
	lbl("Top", UDim2.new(0.05, 0, 0.04, 0), UDim2.new(0.9, 0, 0.2, 0), Color3.fromRGB(200, 150, 80), Enum.Font.Antique).Text = "▼  ABWÄRTS  ▼"
	lbl("Big", UDim2.new(0.05, 0, 0.24, 0), UDim2.new(0.9, 0, 0.5, 0), Color3.fromRGB(255, 196, 80), Enum.Font.Creepster).Text = big
	lbl("Small", UDim2.new(0.05, 0, 0.74, 0), UDim2.new(0.9, 0, 0.22, 0), Color3.fromRGB(255, 90, 50), Enum.Font.Antique)
	return gui
end

-- Tafel beschriften (Server)
function Elevator.setBoard(cab, big, small, color)
	local d = cab:FindFirstChild("OuterDisplay")
	local gui = d and d:FindFirstChild("Board")
	if gui then
		gui.Big.Text = big or ""
		gui.Small.Text = small or ""
		gui.Big.TextColor3 = color or Color3.fromRGB(255, 196, 80)
	end
	-- innen über der Tür: Countdown
	local inner = cab:FindFirstChild("InnerDisplay")
	local ig = inner and inner:FindFirstChildOfClass("SurfaceGui")
	if ig and ig:FindFirstChild("Text") then
		ig.Text.Text = small ~= nil and small ~= "" and small or (big or "")
	end
end

local V = Vector3.new
local C = CFrame.new
local rad = math.rad

function Elevator.build(parent, cf, name, opts)
	opts = opts or {}
	local S = Config.CabSize
	local H = 12
	local half = S / 2
	local doorW = 8
	local m = U.model(parent, name or "Aufzug")
	m:SetAttribute("Elevator", true)

	local wood = Color3.fromRGB(58, 36, 24)
	local woodLight = Color3.fromRGB(86, 56, 34)
	local brass = Palette.Brass
	local shaft = Color3.fromRGB(34, 32, 30)

	local function L(x, y, z)
		return cf * C(x, y, z)
	end

	-- Boden mit Messingrand
	U.part(m, "Floor", V(S, 1, S), L(0, -0.5, 0), Color3.fromRGB(40, 26, 18), "WoodPlanks")
	U.part(m, "FloorInlay", V(S - 3, 0.06, S - 3), L(0, 0.03, 0.5), Color3.fromRGB(80, 16, 20), "Fabric", { CanCollide = false })
	U.part(m, "Threshold", V(doorW + 1, 0.12, 1.2), L(0, 0.06, -half + 0.4), brass, "DiamondPlate", { CanCollide = false })

	-- Rück- und Seitenwände: Holz mit Kassetten und Messinghandlauf
	local walls = {
		{ "Back", V(S, H, 1), L(0, H / 2, half + 0.5), C(0, 0, 0) },
		{ "Left", V(1, H, S), L(-half - 0.5, H / 2, 0), CFrame.Angles(0, rad(90), 0) },
		{ "Right", V(1, H, S), L(half + 0.5, H / 2, 0), CFrame.Angles(0, rad(-90), 0) },
	}
	for _, w in ipairs(walls) do
		U.part(m, w[1] .. "Wall", w[2], w[3], wood, "Wood")
	end
	-- Kassetten (Innenseite)
	local function panelRow(faceCF)
		for i = -1, 1 do
			local x = i * 4.2
			U.part(m, "Panel", V(3.6, 4.2, 0.15), faceCF * C(x, 7.6, 0), woodLight, "Wood", { CanCollide = false })
			U.part(m, "PanelLow", V(3.6, 2.6, 0.15), faceCF * C(x, 1.8, 0), woodLight, "Wood", { CanCollide = false })
			U.part(m, "PanelTrim", V(3.8, 0.12, 0.2), faceCF * C(x, 9.8, 0), brass, "Metal", { CanCollide = false })
		end
		U.part(m, "Rail", V(S - 1, 0.3, 0.3), faceCF * C(0, 3.7, -0.4), brass, "Metal")
		U.part(m, "Kick", V(S - 0.3, 0.8, 0.12), faceCF * C(0, 0.4, 0), brass, "DiamondPlate", { CanCollide = false })
	end
	panelRow(L(0, 0, half - 0.08) * CFrame.Angles(0, 0, 0))
	panelRow(L(-half + 0.08, 0, 0) * CFrame.Angles(0, rad(-90), 0))
	panelRow(L(half - 0.08, 0, 0) * CFrame.Angles(0, rad(90), 0))

	-- Spiegel an der Rückwand (zeigt im Spiel nichts ... oder doch?)
	U.part(m, "Mirror", V(5, 4, 0.1), L(0, 7.6, half - 0.2), Color3.fromRGB(70, 76, 80), "Glass", { Reflectance = 0.6, CanCollide = false })

	-- Decke mit Leuchtfeld
	U.part(m, "Ceiling", V(S + 2, 1, S + 2), L(0, H + 0.5, 0), wood, "Wood")
	local lightPanel = U.part(m, "LightPanel", V(6, 0.2, 6), L(0, H - 0.1, 0), Color3.fromRGB(255, 196, 120), "Neon", { CanCollide = false, CastShadow = false })
	U.pointLight(lightPanel, Color3.fromRGB(255, 180, 110), 1.6, 18, true).Name = "CabLight"
	for i = -2, 2 do
		U.part(m, "Grille", V(0.2, 0.25, 6.2), L(i * 1.3, H - 0.25, 0), brass, "Metal", { CanCollide = false })
	end
	m:SetAttribute("CabLight", true)

	-- Vorderwand mit Türöffnung
	local sideW = (S - doorW) / 2
	U.part(m, "FrontL", V(sideW, H, 1), L(-doorW / 2 - sideW / 2, H / 2, -half - 0.5), wood, "Wood")
	U.part(m, "FrontR", V(sideW, H, 1), L(doorW / 2 + sideW / 2, H / 2, -half - 0.5), wood, "Wood")
	U.part(m, "Lintel", V(doorW, H - 10, 1), L(0, 10 + (H - 10) / 2, -half - 0.5), wood, "Wood")

	-- Schiebetüren (Messing, mit Gitter-Muster)
	local doors = U.folder(m, "Doors")
	for side = -1, 1, 2 do
		local d = U.part(doors, side < 0 and "DoorL" or "DoorR", V(doorW / 2, 10, 0.4), L(side * doorW / 4, 5, -half - 1.2), brass, "Metal")
		d:SetAttribute("Side", side)
		for k = 1, 4 do
			U.part(d, "Bar", V(0.12, 9.4, 0.1), d.CFrame * C(-doorW / 4 + k * (doorW / 2) / 5, 0, -0.25), Palette.BrassDark, "Metal", { CanCollide = false })
		end
	end

	-- Bedienfeld innen rechts neben der Tür
	local panel = U.part(m, "ButtonPanel", V(1.6, 3.6, 0.2), L(half - 1.8, 5, -half + 0.12), brass, "Metal", { CanCollide = false })
	for i = 0, 4 do
		local b = U.part(m, "Button", V(0.18, 0.45, 0.45), panel.CFrame * C(0, 1.3 - i * 0.65, 0.1) * CFrame.Angles(0, rad(90), 0), i == 4 and Color3.fromRGB(255, 40, 30) or Color3.fromRGB(255, 220, 160), "Neon", {
			Shape = "Cylinder",
			CanCollide = false,
		})
		if i == 4 then
			b.Name = "AlarmButton"
		end
	end

	-- Schild innen
	local cap = U.part(m, "CapacitySign", V(3.2, 1.0, 0.1), L(-half + 2.8, 9.6, -half + 0.1), Color3.fromRGB(20, 18, 16), "SmoothPlastic", { CanCollide = false })
	U.sign(cap, Enum.NormalId.Back, "MAX. " .. Config.MaxParty .. " PERSONEN", Palette.Brass, Enum.Font.Antique, { LightInfluence = 0.6 })

	-- Etagenanzeige innen über der Tür
	U.part(m, "InnerDisplayFrame", V(4.6, 1.9, 0.08), L(0, 11, -half + 0.08), brass, "Metal", { CanCollide = false })
	local inner = U.part(m, "InnerDisplay", V(4.2, 1.5, 0.1), L(0, 11, -half + 0.05), Color3.fromRGB(14, 6, 6), "SmoothPlastic", { CanCollide = false })
	local _, innerLabel = U.sign(inner, Enum.NormalId.Back, opts.Label or "L", Color3.fromRGB(255, 90, 50), Enum.Font.Antique, { LightInfluence = 0, PixelsPerStud = 60 })
	innerLabel.TextStrokeTransparency = 0.4
	innerLabel.TextStrokeColor3 = Color3.fromRGB(255, 40, 0)

	-- Außenseite: Messingrahmen + Zeiger-Anzeige
	local fz = -half - 1.6
	U.part(m, "FramePostL", V(1.2, 11.5, 0.8), L(-doorW / 2 - 0.6, 5.75, fz), brass, "Metal")
	U.part(m, "FramePostR", V(1.2, 11.5, 0.8), L(doorW / 2 + 0.6, 5.75, fz), brass, "Metal")
	U.part(m, "FrameTop", V(doorW + 3.6, 1.4, 0.8), L(0, 11.2, fz), brass, "Metal")
	local dial = U.part(m, "Dial", V(0.3, 3.4, 3.4), L(0, 16.2, fz) * CFrame.Angles(0, rad(90), 0), Palette.BrassDark, "Metal", { Shape = "Cylinder" })
	U.part(m, "DialFace", V(0.32, 2.9, 2.9), L(0, 16.2, fz - 0.03) * CFrame.Angles(0, rad(90), 0), Palette.Ivory, "SmoothPlastic", { Shape = "Cylinder", CanCollide = false })
	local needle = U.part(m, "Needle", V(0.12, 1.3, 0.1), L(0, 16.2 + 0.55, fz - 0.22), Palette.Black, "Metal", { CanCollide = false })
	needle:SetAttribute("NeedleBase", true)
	local _ = dial
	-- große Anzeigetafel über der Tür: Personen + Countdown
	U.part(m, "OuterDisplayFrame", V(7.4, 3.3, 0.5), L(0, 13.1, fz - 0.25), brass, "Metal")
	local outer = U.part(m, "OuterDisplay", V(6.8, 2.8, 0.1), L(0, 13.1, fz - 0.55), Color3.fromRGB(10, 4, 4), "SmoothPlastic", { CanCollide = false })
	Elevator.makeBoard(outer, opts.OuterText or "")

	-- Ruf-Knopf außen rechts
	local call = U.part(m, "CallPlate", V(0.9, 1.6, 0.2), L(doorW / 2 + 2.0, 4.8, fz + 0.2), brass, "Metal")
	local callButton = U.part(m, "CallButton", V(0.2, 0.55, 0.55), call.CFrame * C(0, 0, -0.15) * CFrame.Angles(0, rad(90), 0), Color3.fromRGB(110, 20, 10), "Neon", {
		Shape = "Cylinder",
		CanCollide = false,
	})
	local _ = callButton

	-- Schacht-Hülle (damit man nicht ins Leere sieht)
	U.part(m, "ShaftBack", V(S + 6, H + 30, 1), L(0, H / 2, half + 3), shaft, "Concrete")
	U.part(m, "ShaftL", V(1, H + 30, S + 6), L(-half - 3, H / 2, 0.5), shaft, "Concrete")
	U.part(m, "ShaftR", V(1, H + 30, S + 6), L(half + 3, H / 2, 0.5), shaft, "Concrete")
	U.part(m, "Cable", V(0.4, 14, 0.4), L(0, H + 8, 0), Palette.SteelDark, "Metal", { CanCollide = false })

	-- Erkennungszone (wer steht in der Kabine?)
	U.part(m, "Zone", V(S - 0.5, 9, S - 0.5), L(0, 4.5, 0), Palette.Void, nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	-- Spawn-Punkte in der Kabine (für bis zu 6 Spieler)
	local spawns = U.folder(m, "Spawns")
	local idx = 0
	for row = 0, 1 do
		for col = -1, 1 do
			idx += 1
			U.part(spawns, "Spawn" .. idx, V(1, 1, 1), L(col * 3.6, 3, 1.5 + row * 3.2) * CFrame.Angles(0, rad(180), 0), Palette.Void, nil, {
				Transparency = 1,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			})
		end
	end

	m.PrimaryPart = m:FindFirstChild("Floor")
	return m
end

return Elevator
