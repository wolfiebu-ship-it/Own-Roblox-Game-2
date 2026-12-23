-- Die Lobby des verlassenen HOTEL MORGENROT.
-- Mittelpunkt (0,0,0). Halle: X -50..50, Z -40..40, Höhe 28.
-- Nordwand (Z = -40) mit zwei Aufzügen, Südwand (Z = +40) mit vernageltem Eingang.

local Config = require(script.Parent.Parent.Config)
local Palette = require(script.Parent.Parent.Palette)
local U = require(script.Parent.Util)
local Props = require(script.Parent.Props)
local Elevator = require(script.Parent.Elevator)

local Lobby = {}

local V = Vector3.new
local C = CFrame.new
local rad = math.rad
local LP = Palette.Lobby

local HX, HZ, HH = 50, 40, 28
local wallCount = 0

-- Wand mit Tapete, Holzvertäfelung und Messingleiste.
-- a, b: Endpunkte auf Bodenhöhe; inward: Richtung in den Raum (Einheitsvektor)
local function decoratedWall(parent, a, b, inward, y0, y1, rng)
	local mid = (a + b) / 2
	local delta = b - a
	local len = delta.Magnitude
	local yaw = math.atan2(-delta.Z, delta.X)
	local h = y1 - y0
	local base = CFrame.new(mid.X, y0, mid.Z) * CFrame.Angles(0, yaw, 0)
	-- inward liegt bei dieser Ausrichtung auf lokal +Z oder -Z
	local sideSign = (base.LookVector:Dot(inward) > 0) and -1 or 1
	local function F(x, y, d)
		return base * C(x, y, sideSign * d)
	end
	U.part(parent, "Wall", V(len, h, 1), F(0, h / 2, 0.5), LP.Wallpaper, "Fabric")
	if y0 == 0 then
		-- jede Wand minimal andere Höhe der Leisten: in den Ecken überlappen
		-- sich sonst zwei gleich hohe Flächen und flackern
		wallCount += 1
		local k = (wallCount % 7) * 0.015
		-- dunkle Holzvertäfelung mit senkrechten Leisten (wie in einem alten Grandhotel)
		U.part(parent, "Wainscot", V(len, 5.5, 0.3), F(0, 2.75, -0.1), LP.Wainscot, "Wood")
		U.part(parent, "ChairRail", V(len, 0.45 + k, 0.6), F(0, 5.6 + k / 2, -0.25), LP.Wainscot, "Wood")
		U.part(parent, "GoldLine", V(len, 0.12 + k, 0.62), F(0, 5.3 + k / 2, -0.26), LP.Trim, "Metal", { CanCollide = false })
		U.part(parent, "Skirting", V(len, 0.7 + k, 0.45), F(0, 0.35 + k / 2, -0.2), LP.WainscotSlat, "Wood")
		local n = math.floor(len / 1.6)
		for i = 0, n - 1 do
			local x = -len / 2 + 0.8 + i * 1.6
			U.part(parent, "Slat", V(0.28, 4.3, 0.12), F(x, 2.95, -0.3), LP.WainscotSlat, "Wood", { CanCollide = false, CastShadow = false })
		end
	end
	if y1 >= HH then
		U.part(parent, "Crown", V(len, 1.2, 1.0), F(0, h - 0.6, -0.4), LP.Trim, "Wood", { CanCollide = false })
	end
	-- Feuchtigkeitsflecken
	if rng and len > 10 then
		for _ = 1, math.floor(len / 18) do
			U.part(parent, "Damp", V(rng:float(2, 5), rng:float(3, 7), 0.05), F(rng:float(-len / 2 + 3, len / 2 - 3), rng:float(9, 20), -0.04), Color3.fromRGB(40, 22, 20), "SmoothPlastic", { CanCollide = false, Transparency = 0.35, CastShadow = false })
		end
	end
	return base, sideSign
end

local function pillar(parent, pos)
	local m = U.model(parent, "Säule")
	U.part(m, "Base", V(4.2, 1.4, 4.2), C(pos + V(0, 0.7, 0)), LP.Pilaster, "Marble")
	U.part(m, "Shaft", V(3.2, HH - 3, 3.2), C(pos + V(0, (HH - 3) / 2 + 1.4, 0)), LP.Pilaster, "Marble")
	U.part(m, "Capital", V(4.0, 1.2, 4.0), C(pos + V(0, HH - 1.0, 0)), LP.Trim, "Metal")
	U.part(m, "Band", V(3.4, 0.3, 3.4), C(pos + V(0, 6, 0)), LP.Trim, "Metal")
	return m
end

-- Wandpfeiler aus schwarzem Marmor mit senkrechter Wandleuchte (cf: Front zeigt in den Raum)
local function pilaster(parent, cf, rng, withLight)
	local m = U.model(parent, "Wandpfeiler")
	U.part(m, "Shaft", V(2.6, HH, 1.2), cf * C(0, HH / 2, 0), LP.Pilaster, "Marble")
	U.part(m, "Base", V(3.0, 5.8, 1.6), cf * C(0, 2.9, -0.1), LP.Pilaster, "Marble")
	U.part(m, "Capital", V(3.2, 1.2, 1.8), cf * C(0, HH - 1.4, -0.2), LP.Trim, "Wood")
	if withLight then
		local lamp = U.model(m, "Wandleuchte")
		lamp:SetAttribute("Lamp", true)
		U.part(lamp, "Frame", V(1.3, 3.4, 0.3), cf * C(0, 11, -0.65), LP.Trim, "Metal", { CanCollide = false })
		local broken = rng:chance(0.15)
		local glow = U.part(lamp, "Glow", V(0.9, 3.0, 0.3), cf * C(0, 11, -0.75), broken and Color3.fromRGB(60, 44, 30) or Color3.fromRGB(255, 196, 120), broken and "Glass" or "Neon", { CanCollide = false, CastShadow = false })
		if not broken then
			U.pointLight(glow, LP.Light, 0.8, 16, true).Name = "Light"
			if rng:chance(0.25) then
				lamp:SetAttribute("Flicker", true)
			end
		end
	end
	return m
end

-- Runde Deckenleuchte (eingelassen)
local function ceilingDisc(parent, pos, rng)
	local m = U.model(parent, "Deckenleuchte")
	m:SetAttribute("Lamp", true)
	local disc = U.part(m, "Disc", V(0.3, 3.2, 3.2), C(pos) * CFrame.Angles(0, 0, rad(90)), Color3.fromRGB(255, 204, 130), "Neon", { Shape = "Cylinder", CanCollide = false, CastShadow = false })
	U.part(m, "Ring", V(0.25, 3.8, 3.8), C(pos + V(0, 0.08, 0)) * CFrame.Angles(0, 0, rad(90)), LP.Trim, "Metal", { Shape = "Cylinder", CanCollide = false })
	U.pointLight(disc, LP.Light, 0.9, 30, true).Name = "Light"
	if rng:chance(0.2) then
		m:SetAttribute("Flicker", true)
	end
	return m
end

-- Absperrpfosten mit roter Kordel
local function stanchions(parent, a, b)
	local m = U.model(parent, "Absperrung")
	local n = math.max(1, math.floor((b - a).Magnitude / 5))
	for i = 0, n do
		local p = a + (b - a) * (i / n)
		U.part(m, "Post", V(0.35, 3.4, 0.35), C(p + V(0, 1.7, 0)), LP.Trim, "Metal")
		U.part(m, "Foot", V(1.3, 0.25, 1.3), C(p + V(0, 0.12, 0)), LP.Trim, "Metal")
		U.part(m, "Knob", V(0.55, 0.55, 0.55), C(p + V(0, 3.5, 0)), LP.Trim, "Metal", { Shape = "Ball" })
		if i < n then
			local q = a + (b - a) * ((i + 1) / n)
			local mid = (p + q) / 2 + V(0, 2.7, 0)
			local cf, len = U.between(p + V(0, 3.2, 0), mid)
			U.part(m, "Rope", V(0.25, len, 0.25), cf, LP.Rope, "Fabric", { CanCollide = false })
			local cf2, len2 = U.between(mid, q + V(0, 3.2, 0))
			U.part(m, "Rope", V(0.25, len2, 0.25), cf2, LP.Rope, "Fabric", { CanCollide = false })
		end
	end
	return m
end

-- Steckbrief-Poster der Monster (eigene Motive)
local function monsterPoster(parent, cf, title, sub, motif)
	local m = U.model(parent, "Poster")
	U.part(m, "Frame", V(5.4, 7.6, 0.3), cf, LP.Trim, "Metal", { CanCollide = false })
	U.part(m, "Paper", V(4.8, 7.0, 0.1), cf * C(0, 0, -0.18), Color3.fromRGB(16, 12, 12), "SmoothPlastic", { CanCollide = false })
	local t = U.part(m, "Title", V(4.4, 1.0, 0.05), cf * C(0, 2.8, -0.26), Color3.fromRGB(16, 12, 12), "SmoothPlastic", { CanCollide = false })
	U.sign(t, Enum.NormalId.Front, title, Color3.fromRGB(220, 40, 30), Enum.Font.Creepster, { LightInfluence = 0.4 })
	local b = U.part(m, "Sub", V(4.4, 0.6, 0.05), cf * C(0, -3.0, -0.26), Color3.fromRGB(16, 12, 12), "SmoothPlastic", { CanCollide = false })
	U.sign(b, Enum.NormalId.Front, sub, Color3.fromRGB(210, 190, 150), Enum.Font.SpecialElite, { LightInfluence = 0.6 })
	local pale = Color3.fromRGB(190, 180, 165)
	if motif == "Bleiche" then
		U.ellipsoid(m, "Head", V(0.9, 1.5, 0.05), cf * C(0, 1.3, -0.25), pale, "SmoothPlastic", { CanCollide = false })
		U.part(m, "Body", V(0.7, 2.4, 0.05), cf * C(0, -0.6, -0.25), pale, "SmoothPlastic", { CanCollide = false })
		U.part(m, "ArmL", V(0.2, 3.2, 0.05), cf * C(-0.6, -0.9, -0.25) * CFrame.Angles(0, 0, rad(-6)), pale, "SmoothPlastic", { CanCollide = false })
		U.part(m, "ArmR", V(0.2, 3.2, 0.05), cf * C(0.6, -0.9, -0.25) * CFrame.Angles(0, 0, rad(6)), pale, "SmoothPlastic", { CanCollide = false })
	elseif motif == "Puppe" then
		U.ellipsoid(m, "Head", V(1.2, 1.5, 0.05), cf * C(0, 0.6, -0.25), Color3.fromRGB(230, 224, 210), "SmoothPlastic", { CanCollide = false })
		U.part(m, "Smile", V(0.6, 0.08, 0.05), cf * C(0, 0.2, -0.28), Color3.fromRGB(160, 10, 12), "SmoothPlastic", { CanCollide = false })
		for _, x in ipairs({ -0.25, 0.25 }) do
			U.part(m, "Eye", V(0.22, 0.16, 0.05), cf * C(x, 0.75, -0.28), Palette.Black, "SmoothPlastic", { CanCollide = false })
		end
	elseif motif == "Lauscher" then
		U.ellipsoid(m, "Body", V(3.4, 1.0, 0.05), cf * C(0, -0.4, -0.25), Color3.fromRGB(70, 60, 70), "SmoothPlastic", { CanCollide = false })
		for _, x in ipairs({ -1.4, -0.5, 0.5, 1.4 }) do
			U.part(m, "Leg", V(0.12, 1.8, 0.05), cf * C(x, -0.6, -0.26) * CFrame.Angles(0, 0, rad(x * 18)), Color3.fromRGB(70, 60, 70), "SmoothPlastic", { CanCollide = false })
		end
	else
		U.part(m, "Mass", V(2.6, 2.6, 0.05), cf * C(0, 0.2, -0.25), Color3.fromRGB(4, 4, 4), "SmoothPlastic", { CanCollide = false, Shape = "Cylinder" }).CFrame = cf * C(0, 0.2, -0.25) * CFrame.Angles(0, rad(90), 0)
		for k = 1, 6 do
			U.part(m, "Eye", V(0.2, 0.1, 0.05), cf * C(math.cos(k) * 0.8, 0.2 + math.sin(k * 2) * 0.7, -0.29), Color3.fromRGB(255, 250, 230), "Neon", { CanCollide = false })
		end
	end
	return m
end

local function chandelier(parent, pos, rng, fallen)
	local m = U.model(parent, fallen and "Kronleuchter_Gestürzt" or "Kronleuchter")
	m:SetAttribute("Lamp", true)
	local base = C(pos)
	if fallen then
		base = base * CFrame.Angles(rad(18), rad(30), rad(-12))
	else
		U.part(m, "Chain", V(0.3, HH - pos.Y, 0.3), C(pos + V(0, (HH - pos.Y) / 2, 0)), LP.Trim, "Metal", { CanCollide = false })
	end
	U.part(m, "Ring", V(0.6, 10, 10), base * CFrame.Angles(0, 0, rad(90)), LP.Trim, "Metal", { Shape = "Cylinder", CanCollide = fallen })
	U.part(m, "RingInner", V(0.7, 8.6, 8.6), base * CFrame.Angles(0, 0, rad(90)), Palette.Void, "SmoothPlastic", { Shape = "Cylinder", Transparency = 1, CanCollide = false })
	U.part(m, "Hub", V(1.6, 3, 1.6), base * C(0, 1.2, 0), LP.Trim, "Metal", { CanCollide = false })
	local n = 10
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local x, z = math.cos(a) * 4.7, math.sin(a) * 4.7
		local broken = fallen or rng:chance(0.3)
		local bulb = U.part(m, "Candle", V(0.55, 0.9, 0.55), base * C(x, 0.9, z), broken and Color3.fromRGB(60, 50, 40) or Color3.fromRGB(255, 190, 110), broken and "Glass" or "Neon", { CanCollide = false, CastShadow = false })
		U.part(m, "Crystal", V(0.35, 1.4, 0.35), base * C(x, -1.0, z) * CFrame.Angles(0, rad(45), 0), Color3.fromRGB(200, 196, 180), "Glass", { Transparency = 0.35, CanCollide = false, Reflectance = 0.2 })
		if not broken and i % 3 == 0 then
			U.pointLight(bulb, LP.Light, 1.0, 34, true).Name = "Light"
		end
	end
	if not fallen then
		m:SetAttribute("Flicker", true)
	else
		-- Scherben
		for i = 1, 14 do
			U.part(m, "Shard", V(rng:float(0.2, 0.6), 0.1, rng:float(0.2, 0.8)), C(pos.X + rng:float(-7, 7), 0.06 + i * 0.008, pos.Z + rng:float(-7, 7)) * CFrame.Angles(0, rad(rng:float(0, 360)), 0), Color3.fromRGB(190, 190, 180), "Glass", { Transparency = 0.3, CanCollide = false })
		end
	end
	return m
end

local function sconce(parent, cf, rng)
	local m = U.model(parent, "Wandleuchte")
	m:SetAttribute("Lamp", true)
	U.part(m, "Plate", V(1, 1.6, 0.25), cf, LP.Trim, "Metal", { CanCollide = false })
	U.part(m, "Arm", V(0.2, 0.2, 1.2), cf * C(0, -0.2, -0.6), LP.Trim, "Metal", { CanCollide = false })
	local broken = rng:chance(0.25)
	local shade = U.part(m, "Shade", V(1.1, 1.2, 1.1), cf * C(0, 0.4, -1.2), broken and Color3.fromRGB(50, 40, 34) or Color3.fromRGB(255, 160, 90), broken and "Glass" or "Neon", { CanCollide = false, Transparency = broken and 0.2 or 0.15, CastShadow = false })
	if not broken then
		U.pointLight(shade, LP.Light, 0.9, 16, true).Name = "Light"
		if rng:chance(0.35) then
			m:SetAttribute("Flicker", true)
		end
	end
	return m
end

local function sofa(parent, cf, rng)
	local m = U.model(parent, "Sofa")
	local vel = LP.Leather
	U.part(m, "Seat", V(8, 1.4, 3.4), cf * C(0, 1.3, 0), vel, "Leather")
	U.part(m, "Back", V(8, 3.2, 1), cf * C(0, 2.8, 1.3) * CFrame.Angles(rad(-8), 0, 0), vel, "Leather")
	for _, x in ipairs({ -4.1, 4.1 }) do
		U.part(m, "Arm", V(0.9, 2.6, 3.4), cf * C(x, 1.9, 0), vel, "Leather")
	end
	U.part(m, "Base", V(8.4, 0.6, 3.5), cf * C(0, 0.3, 0), Palette.WoodDark, "Wood")
	if rng:chance(0.5) then
		U.part(m, "Tear", V(2, 0.1, 1.4), cf * C(rng:float(-2, 2), 2.02, -0.2), Color3.fromRGB(170, 150, 110), "Fabric", { CanCollide = false })
	end
	return m
end

local function armchair(parent, cf)
	local m = U.model(parent, "Sessel")
	U.part(m, "Seat", V(3.6, 1.4, 3.4), cf * C(0, 1.3, 0), LP.Leather, "Leather")
	U.part(m, "Back", V(3.6, 4.2, 0.9), cf * C(0, 3.2, 1.3), LP.Leather, "Leather")
	for _, x in ipairs({ -1.9, 1.9 }) do
		U.part(m, "Arm", V(0.6, 2.4, 3.4), cf * C(x, 1.9, 0), LP.Leather, "Leather")
	end
	return m
end

local function deadPlant(parent, cf, rng)
	local m = U.model(parent, "Pflanze")
	U.part(m, "Pot", V(3, 3.2, 3), cf * C(0, 1.6, 0), Color3.fromRGB(120, 100, 70), "SmoothPlastic")
	U.part(m, "Soil", V(2.6, 0.2, 2.6), cf * C(0, 3.2, 0), Color3.fromRGB(30, 22, 16), "Ground", { CanCollide = false })
	for i = 1, 6 do
		local a = rad(i * 60 + rng:float(-20, 20))
		local lean = rad(rng:float(20, 55))
		U.part(m, "Stem", V(0.2, 4.5, 0.2), cf * C(0, 3.2, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(lean, 0, 0) * C(0, 2.2, 0), LP.Plant, "Grass", { CanCollide = false })
		U.part(m, "Leaf", V(1.2, 0.08, 0.6), cf * C(0, 3.2, 0) * CFrame.Angles(0, a, 0) * CFrame.Angles(lean, 0, 0) * C(0, 4.3, 0) * CFrame.Angles(rad(60), 0, 0), Color3.fromRGB(70, 60, 30), "Grass", { CanCollide = false })
	end
	return m
end

local function grandfatherClock(parent, cf)
	local m = U.model(parent, "Standuhr")
	U.part(m, "Body", V(2.6, 9, 1.6), cf * C(0, 4.5, 0), Palette.WoodDark, "Wood")
	U.part(m, "Head", V(3, 2.6, 1.8), cf * C(0, 10.3, 0), Palette.Wood, "Wood")
	local face = U.part(m, "Face", V(0.1, 2, 2), cf * C(0, 10.3, -0.92) * CFrame.Angles(0, rad(90), 0), Palette.Ivory, "SmoothPlastic", { Shape = "Cylinder", CanCollide = false })
	local _ = face
	-- Zeiger auf 3:33 stehengeblieben
	U.part(m, "HourHand", V(0.12, 0.6, 0.05), cf * C(0, 10.3, -1.0) * CFrame.Angles(0, 0, rad(-100)) * C(0, 0.3, 0), Palette.Black, "Metal", { CanCollide = false })
	U.part(m, "MinuteHand", V(0.08, 0.85, 0.05), cf * C(0, 10.3, -1.0) * CFrame.Angles(0, 0, rad(-198)) * C(0, 0.42, 0), Palette.Black, "Metal", { CanCollide = false })
	U.part(m, "Window", V(1.6, 4, 0.1), cf * C(0, 4.5, -0.82), Color3.fromRGB(20, 16, 14), "Glass", { Transparency = 0.2, CanCollide = false })
	U.part(m, "Pendulum", V(0.15, 2.8, 0.1), cf * C(0, 4.8, -0.7), Palette.Brass, "Metal", { CanCollide = false })
	U.part(m, "Bob", V(0.2, 0.9, 0.9), cf * C(0, 3.3, -0.7) * CFrame.Angles(0, rad(90), 0), Palette.Brass, "Metal", { Shape = "Cylinder", CanCollide = false })
	return m
end

local function luggageCart(parent, cf, rng)
	local m = U.model(parent, "Gepäckwagen")
	U.part(m, "Deck", V(4, 0.4, 6), cf * C(0, 1.2, 0), Color3.fromRGB(80, 20, 24), "Fabric")
	for _, x in ipairs({ -1.9, 1.9 }) do
		U.part(m, "PostF", V(0.25, 7, 0.25), cf * C(x, 4.6, -2.8), LP.Trim, "Metal")
		U.part(m, "PostB", V(0.25, 7, 0.25), cf * C(x, 4.6, 2.8), LP.Trim, "Metal")
		U.part(m, "Top", V(0.25, 0.25, 5.8), cf * C(x, 8.1, 0), LP.Trim, "Metal")
	end
	for _ = 1, 3 do
		local s = V(rng:float(2, 3.4), rng:float(1.2, 2.2), rng:float(2.6, 4))
		U.part(m, "Suitcase", s, cf * C(rng:float(-0.5, 0.5), 1.4 + s.Y / 2 + rng:float(0, 1.5), rng:float(-1, 1)) * CFrame.Angles(0, rad(rng:float(-25, 25)), 0), Color3.fromRGB(rng:int(50, 90), rng:int(36, 50), 30), "Leather")
	end
	return m
end

-- Schild mit Steuerung
local function tutorialBoard(parent, cf)
	local m = U.model(parent, "Anleitung")
	local board = U.part(m, "Board", V(11, 8.6, 0.3), cf, Color3.fromRGB(22, 16, 12), "Wood")
	U.part(m, "Frame", V(11.6, 9.4, 0.2), cf * C(0, 0, 0.1), LP.Trim, "Metal")
	-- eigene kleine Lampe, damit man die Tafel lesen kann
	local lamp = U.part(m, "Lamp", V(4, 0.4, 0.8), cf * C(0, 4.9, -0.6), LP.Trim, "Metal", { CanCollide = false })
	U.spotLight(lamp, LP.Light, 1.4, 12, 90, Enum.NormalId.Bottom)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 70
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.Parent = board
	local function row(text, y, h, color, font)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.new(0.05, 0, y, 0)
		t.Size = UDim2.new(0.9, 0, h, 0)
		t.TextScaled = true
		t.TextColor3 = color
		t.Text = text
		if Font and Font.fromEnum then
			t.FontFace = Font.fromEnum(font)
		end
		t.Parent = gui
	end
	local gold = Color3.fromRGB(230, 190, 110)
	local bone = Color3.fromRGB(235, 225, 200)
	local red = Color3.fromRGB(255, 80, 60)
	row("HAUSORDNUNG", 0.03, 0.12, gold, Enum.Font.Antique)
	row("SHIFT  Rennen        C  Schleichen", 0.19, 0.08, bone, Enum.Font.SourceSansBold)
	row("F  Taschenlampe        E  Benutzen", 0.28, 0.08, bone, Enum.Font.SourceSansBold)
	row("Erledigt die Aufgaben: Sicherungen, Generator, Ventile.", 0.42, 0.07, bone, Enum.Font.SourceSans)
	row("Versteckt euch in Schränken.", 0.51, 0.07, bone, Enum.Font.SourceSans)
	row("DIE PUPPE: immer anschauen!", 0.62, 0.075, red, Enum.Font.SourceSansBold)
	row("DER LAUSCHER: leise sein (C)!", 0.71, 0.075, red, Enum.Font.SourceSansBold)
	row("LICHT FLACKERT: sofort verstecken!", 0.80, 0.075, red, Enum.Font.SourceSansBold)
	return m
end

function Lobby.build(parent, seed)
	local rng = U.rng(seed or 1931)
	local lobby = U.model(parent, "Lobby")
	local structure = U.folder(lobby, "Struktur")
	local deco = U.folder(lobby, "Deko")
	local lights = U.folder(lobby, "Licht")

	-- Boden: roter Teppich mit dunklem Läufer, Goldlinien und Pfeilen zu den Aufzügen
	U.part(structure, "Floor", V(2 * HX, 1, 2 * HZ), C(0, -0.5, 0), LP.Carpet, "Carpet")
	local function runner(center, size, alongZ)
		U.part(deco, "Runner", size, C(center + V(0, 0.06, 0)), LP.Runner, "Carpet", { CanCollide = false })
		local w = alongZ and size.X or size.Z
		local l = alongZ and size.Z or size.X
		for _, o in ipairs({ -w / 2 + 0.6, w / 2 - 0.6 }) do
			local off = alongZ and V(o, 0.14, 0) or V(0, 0.14, o)
			local sz = alongZ and V(0.15, 0.04, l - 1) or V(l - 1, 0.04, 0.15)
			U.part(deco, "GoldLine", sz, C(center + off), LP.RunnerLine, "Metal", { CanCollide = false, CastShadow = false })
		end
	end
	runner(V(0, 0, 8), V(10, 0.12, 64), true)
	runner(V(0, 0, -31), V(46, 0.12, 10), false)
	-- Pfeile (Chevrons) zeigen zu den Aufzügen
	for z = 34, -18, -8 do
		for _, sgn in ipairs({ -1, 1 }) do
			U.part(deco, "Chevron", V(2.4, 0.04, 0.18), C(sgn * 0.85, 0.14 + (sgn + 1) * 0.012, z) * CFrame.Angles(0, rad(sgn * -35), 0), LP.RunnerLine, "Metal", { CanCollide = false, CastShadow = false })
		end
	end
	for _, x in ipairs({ -16, 16 }) do
		for _, sgn in ipairs({ -1, 1 }) do
			U.part(deco, "Chevron", V(2.4, 0.04, 0.18), C(x + sgn * 0.85, 0.14 + (sgn + 1) * 0.012, -30) * CFrame.Angles(0, rad(sgn * -35), 0), LP.RunnerLine, "Metal", { CanCollide = false, CastShadow = false })
		end
	end

	-- Dunkle Kassettendecke mit Goldkanten und runden Leuchten
	U.part(structure, "Ceiling", V(2 * HX + 2, 1, 2 * HZ + 2), C(0, HH + 4.5, 0), LP.CeilingRecess, "Wood")
	-- abgehängter Rand um eine tiefere Mitte
	U.part(structure, "SoffitN", V(2 * HX, 4, 12), C(0, HH + 2, -HZ + 6), LP.Ceiling, "Wood")
	U.part(structure, "SoffitS", V(2 * HX, 4, 12), C(0, HH + 2, HZ - 6), LP.Ceiling, "Wood")
	U.part(structure, "SoffitW", V(14, 4, 2 * HZ - 24), C(-HX + 7, HH + 2, 0), LP.Ceiling, "Wood")
	U.part(structure, "SoffitE", V(14, 4, 2 * HZ - 24), C(HX - 7, HH + 2, 0), LP.Ceiling, "Wood")
	U.part(structure, "TrimN", V(2 * HX - 28, 0.5, 0.5), C(0, HH + 0.1, -HZ + 12), LP.Trim, "Metal", { CanCollide = false })
	U.part(structure, "TrimS", V(2 * HX - 28, 0.5, 0.5), C(0, HH + 0.1, HZ - 12), LP.Trim, "Metal", { CanCollide = false })
	U.part(structure, "TrimW", V(0.5, 0.5, 2 * HZ - 24), C(-HX + 14, HH + 0.1, 0), LP.Trim, "Metal", { CanCollide = false })
	U.part(structure, "TrimE", V(0.5, 0.5, 2 * HZ - 24), C(HX - 14, HH + 0.1, 0), LP.Trim, "Metal", { CanCollide = false })
	for x = -24, 24, 16 do
		U.part(structure, "Beam", V(1.2, 1.4, 2 * HZ - 24), C(x, HH + 3.6, 0), LP.Ceiling, "Wood", { CanCollide = false })
	end
	local discs = U.folder(lights, "Deckenleuchten")
	for _, x in ipairs({ -30, 0, 30 }) do
		for _, z in ipairs({ -34, 34 }) do
			ceilingDisc(discs, V(x, HH - 0.2, z), rng)
		end
	end
	for _, x in ipairs({ -43, 43 }) do
		for _, z in ipairs({ -18, 0, 18 }) do
			ceilingDisc(discs, V(x, HH - 0.2, z), rng)
		end
	end

	-- Wände
	local walls = U.folder(structure, "Wände")
	-- Ost / West
	decoratedWall(walls, V(HX, 0, -HZ), V(HX, 0, HZ), V(-1, 0, 0), 0, HH, rng)
	decoratedWall(walls, V(-HX, 0, HZ), V(-HX, 0, -HZ), V(1, 0, 0), 0, HH, rng)
	-- Süd (Eingang in der Mitte, Breite 14)
	decoratedWall(walls, V(-HX, 0, HZ), V(-7, 0, HZ), V(0, 0, -1), 0, HH, rng)
	decoratedWall(walls, V(7, 0, HZ), V(HX, 0, HZ), V(0, 0, -1), 0, HH, rng)
	decoratedWall(walls, V(-7, 0, HZ), V(7, 0, HZ), V(0, 0, -1), 14, HH, rng)
	-- Nord (zwei Aufzugsöffnungen bei x = ±16, Breite 14)
	local ex = 16
	local gap = Config.CabSize / 2
	decoratedWall(walls, V(-HX, 0, -HZ), V(-ex - gap, 0, -HZ), V(0, 0, 1), 0, HH, rng)
	decoratedWall(walls, V(-ex + gap, 0, -HZ), V(ex - gap, 0, -HZ), V(0, 0, 1), 0, HH, rng)
	decoratedWall(walls, V(ex + gap, 0, -HZ), V(HX, 0, -HZ), V(0, 0, 1), 0, HH, rng)
	decoratedWall(walls, V(-ex - gap, 0, -HZ), V(-ex + gap, 0, -HZ), V(0, 0, 1), 13, HH, rng)
	decoratedWall(walls, V(ex - gap, 0, -HZ), V(ex + gap, 0, -HZ), V(0, 0, 1), 13, HH, rng)

	-- Aufzüge
	local elevators = U.folder(lobby, "Aufzüge")
	local cabs = {}
	for i, x in ipairs({ -ex, ex }) do
		local cab = Elevator.build(elevators, C(x, 0, -HZ - Config.CabSize / 2 - 1) * CFrame.Angles(0, rad(180), 0), "Aufzug" .. (i == 1 and "A" or "B"), {
			Label = "L",
			OuterText = "0 / " .. Config.MaxParty,
		})
		cab:SetAttribute("LobbyElevator", true)
		cabs[i] = cab
	end
	-- Schild zwischen den Aufzügen
	local plaque = U.part(deco, "Plaque", V(10, 3, 0.4), C(0, 15, -HZ + 0.5), Palette.BrassDark, "Metal")
	U.sign(plaque, Enum.NormalId.Back, "AUFZÜGE\nNUR ABWÄRTS", Palette.Ivory, Enum.Font.Antique, { LightInfluence = 0.7 })
	-- Blutschrift an der Wand zwischen den Aufzügen
	Props.wallWriting(deco, C(0, 7, -HZ + 1.05) * CFrame.Angles(0, rad(180), 0), "SIE WARTEN UNTEN", V(11, 2.6, 0.05))

	-- Säulen
	for _, x in ipairs({ -30, 30 }) do
		for _, z in ipairs({ -22, -2, 18 }) do
			pillar(deco, V(x, 0, z))
		end
	end

	-- Kronleuchter
	chandelier(lights, V(0, 21, 2), rng, false)
	chandelier(lights, V(-14, 0.4, 16), rng, true)
	Props.bloodPool(deco, C(-12, 0, 19), rng, 0.8)

	-- Wandpfeiler aus schwarzem Marmor mit senkrechten Wandleuchten
	local pil = U.folder(structure, "Wandpfeiler")
	for _, z in ipairs({ -30, 26 }) do
		pilaster(pil, C(HX - 0.6, 0, z) * CFrame.Angles(0, rad(90), 0), rng, true)
	end
	for _, z in ipairs({ -34, -8, 8, 22 }) do
		pilaster(pil, C(-HX + 0.6, 0, z) * CFrame.Angles(0, rad(-90), 0), rng, true)
	end
	for _, x in ipairs({ -44, -27, -7.6, 7.6, 27, 44 }) do
		pilaster(pil, C(x, 0, -HZ + 0.6) * CFrame.Angles(0, rad(180), 0), rng, math.abs(x) > 8)
	end
	for _, x in ipairs({ -44, -30, -12, 12, 30, 44 }) do
		pilaster(pil, C(x, 0, HZ - 0.6), rng, true)
	end

	-- Steckbriefe der Monster neben dem Eingang
	monsterPoster(deco, C(-37, 9, HZ - 0.4), "DER BLEICHE", "Lampe aus. Nicht rennen.", "Bleiche")
	monsterPoster(deco, C(-21, 9, HZ - 0.4), "DIE PUPPE", "Nicht wegschauen.", "Puppe")
	monsterPoster(deco, C(21, 9, HZ - 0.4), "DER LAUSCHER", "Leise sein. Schleichen.", "Lauscher")
	monsterPoster(deco, C(37, 9, HZ - 0.4), "DAS FLACKERN", "Licht flackert = Schrank!", "Flackern")

	-- Absperrkordeln bilden Gassen zu den Aufzügen
	for _, x in ipairs({ -16, 16 }) do
		stanchions(deco, V(x - 7, 0, -37.5), V(x - 7, 0, -25))
		stanchions(deco, V(x + 7, 0, -37.5), V(x + 7, 0, -25))
	end

	-- Rezeption (Osten)
	local rec = U.model(deco, "Rezeption")
	U.part(rec, "Desk", V(5, 4.2, 24), C(36, 2.1, -2), Palette.WoodDark, "Wood")
	U.part(rec, "DeskTop", V(5.8, 0.4, 24.8), C(36, 4.4, -2), LP.MarbleDark, "Marble")
	U.part(rec, "DeskFront", V(0.3, 3, 22), C(33.4, 2.0, -2), LP.Trim, "Metal")
	U.part(rec, "Bell", V(0.8, 0.5, 0.8), C(35, 4.85, 4), Palette.Brass, "Metal", { Shape = "Ball" })
	U.part(rec, "Book", V(2, 0.3, 1.5), C(35.5, 4.75, -1) * CFrame.Angles(0, rad(15), 0), Color3.fromRGB(70, 20, 20), "Leather")
	U.part(rec, "Phone", V(1.4, 0.6, 1), C(36.5, 4.9, -7), Palette.Black, "SmoothPlastic")
	U.part(rec, "Receiver", V(1.6, 0.35, 0.4), C(35.2, 4.5, -8.8) * CFrame.Angles(0, rad(40), rad(70)), Palette.Black, "SmoothPlastic", { CanCollide = false })
	-- Schlüsselfächer an der Ostwand
	local keys = U.model(deco, "Schlüsselbrett")
	U.part(keys, "Board", V(0.6, 8, 16), C(HX - 1.4, 9, -2), Palette.WoodDark, "Wood")
	for row = 0, 3 do
		for col = 0, 7 do
			local z = -2 - 7 + col * 2
			local y = 6 + row * 2
			U.part(keys, "Cubby", V(0.2, 1.6, 1.6), C(HX - 1.75, y, z), Color3.fromRGB(20, 14, 10), "Wood", { CanCollide = false })
			if rng:chance(0.3) then
				U.part(keys, "Key", V(0.1, 0.7, 0.25), C(HX - 1.95, y - 0.2, z), Palette.Brass, "Metal", { CanCollide = false })
			end
		end
	end
	local hotelSign = U.part(deco, "HotelSign", V(0.4, 3.2, 20), C(HX - 1.1, 17, -2), Palette.BrassDark, "Metal")
	U.sign(hotelSign, Enum.NormalId.Left, Config.HotelName, Color3.fromRGB(230, 190, 120), Enum.Font.Antique, { LightInfluence = 0.5 })
	grandfatherClock(deco, C(HX - 2.2, 0, 16) * CFrame.Angles(0, rad(90), 0))

	-- Sitzecke (Westen)
	sofa(deco, C(-40, 0, 2) * CFrame.Angles(0, rad(-90), 0), rng)
	sofa(deco, C(-33, 0, -7) * CFrame.Angles(0, rad(180), 0), rng)
	armchair(deco, C(-30, 0, 9) * CFrame.Angles(0, rad(150), 0))
	armchair(deco, C(-25, 0, 1) * CFrame.Angles(0, rad(70), 0) * CFrame.Angles(0, 0, rad(-85)) * C(1.5, 1.6, 0))
	U.part(deco, "Rug", V(18, 0.1, 16), C(-34, 0.05, 1), Color3.fromRGB(90, 70, 50), "Fabric", { CanCollide = false })
	local coffee = U.model(deco, "Couchtisch")
	U.part(coffee, "Top", V(6, 0.4, 4), C(-33, 2, 1), LP.MarbleDark, "Marble")
	U.part(coffee, "Base", V(4, 1.8, 2), C(-33, 0.9, 1), Palette.WoodDark, "Wood")
	Props.papers(deco, C(-31, 0, 4), rng)
	tutorialBoard(deco, C(-HX + 1.4, 9.5, -0.8) * CFrame.Angles(0, rad(90), 0) * CFrame.Angles(0, rad(180), 0))

	-- Pflanzen
	for _, p in ipairs({ V(-46, 0, -36), V(46, 0, -36), V(-46, 0, 36), V(46, 0, 36), V(-10, 0, -36), V(10, 0, -36) }) do
		deadPlant(deco, C(p), rng)
	end

	-- Gemälde
	for _, z in ipairs({ -28, 14, 28 }) do
		Props.painting(deco, C(-HX + 1.2, 15, z) * CFrame.Angles(0, rad(-90), 0), rng)
	end
	for _, x in ipairs({ -35.5, 35.5 }) do
		Props.painting(deco, C(x, 15, -HZ + 1.2) * CFrame.Angles(0, 0, 0) * CFrame.Angles(0, rad(180), 0), rng)
	end

	-- Fenster (Ost/West), teilweise vernagelt
	local windows = U.folder(deco, "Fenster")
	for _, side in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -12, 8 }) do
			local x = side * (HX - 0.45)
			U.part(windows, "Glass", V(0.3, 10, 6), C(x, 15, z + (side > 0 and 20 or 0)), LP.Window, "Glass", { Transparency = 0.1, Reflectance = 0.25 })
			U.part(windows, "Frame", V(0.6, 10.8, 0.5), C(x - side * 0.1, 15, z + (side > 0 and 20 or 0)), Palette.WoodDark, "Wood")
			U.part(windows, "FrameH", V(0.6, 0.5, 6.6), C(x - side * 0.1, 15, z + (side > 0 and 20 or 0)), Palette.WoodDark, "Wood")
			for k = 1, 3 do
				U.part(windows, "Plank", V(0.4, 1.0, 7.4), C(x - side * 0.5, 12 + k * 2.2, z + (side > 0 and 20 or 0)) * CFrame.Angles(rad(rng:float(-25, 25)), 0, 0), Color3.fromRGB(78, 58, 38), "WoodPlanks")
			end
		end
	end

	-- Vernagelter Eingang (Süden)
	local door = U.model(deco, "Eingang")
	for _, x in ipairs({ -3.5, 3.5 }) do
		U.part(door, "Door", V(7, 14, 0.6), C(x, 7, HZ - 0.3), Color3.fromRGB(30, 22, 16), "Wood")
		U.part(door, "Glass", V(4, 7, 0.1), C(x, 8.5, HZ - 0.65), Color3.fromRGB(10, 12, 18), "Glass", { Transparency = 0.1, Reflectance = 0.3, CanCollide = false })
	end
	for k = 0, 4 do
		U.part(door, "Plank", V(16, 1.2, 0.5), C(0, 2.5 + k * 2.4, HZ - 1.0) * CFrame.Angles(0, 0, rad((k % 2 == 0 and 1 or -1) * rng:float(6, 16))), Color3.fromRGB(86, 64, 40), "WoodPlanks")
	end
	U.part(door, "Chain", V(14, 0.35, 0.35), C(0, 7, HZ - 1.4) * CFrame.Angles(0, 0, rad(25)), Palette.SteelDark, "Metal", { CanCollide = true })
	U.part(door, "Chain2", V(14, 0.35, 0.35), C(0, 7, HZ - 1.45) * CFrame.Angles(0, 0, rad(-25)), Palette.SteelDark, "Metal", { CanCollide = true })
	U.part(door, "Lock", V(1.2, 1.5, 0.6), C(0, 7, HZ - 1.6), Palette.Rust, "CorrodedMetal", { CanCollide = true })
	local closed = U.part(door, "ClosedSign", V(5, 1.6, 0.2), C(0, 11.5, HZ - 1.4) * CFrame.Angles(0, 0, rad(-6)), Palette.Paper, "SmoothPlastic", { CanCollide = false })
	U.sign(closed, Enum.NormalId.Front, "GESCHLOSSEN SEIT 1987", Color3.fromRGB(110, 10, 10), Enum.Font.SpecialElite, { LightInfluence = 1 })
	luggageCart(deco, C(14, 0, 32) * CFrame.Angles(0, rad(20), 0), rng)

	-- Blutspuren: jemand wurde zu den Aufzügen geschleift ...
	local gore = U.folder(deco, "Blut")
	-- Schleifspur neben dem Läufer (nicht darüber, sonst flackern Linien/Pfeile)
	Props.dragMark(gore, C(14, 0.02, -4) * CFrame.Angles(0, rad(-28), 0), rng, 20)
	Props.bloodPool(gore, C(10, 0.1, -20), rng, 1.2)
	Props.bloodPool(gore, C(-3, 0.13, 14), rng, 0.7) -- liegt auf dem Läufer: klar darüber
	Props.bloodPool(gore, C(-40, 0.1, 30), rng, 0.9)
	Props.wallWriting(gore, C(HX - 0.5, 8, -20) * CFrame.Angles(0, rad(90), 0), "LAUF", V(7, 3.5, 0))
	Props.wallWriting(gore, C(-21, 3, HZ - 0.5), "ES HÖRT DICH", V(8, 2, 0))
	Props.wallWriting(gore, C(-HX + 0.5, 4.5, 15) * CFrame.Angles(0, rad(-90), 0), "NICHT EINSTEIGEN", V(9.5, 2.2, 0))

	-- Gesperrte Treppe (Nordwest)
	local stairs = U.model(deco, "Treppe")
	for i = 0, 9 do
		U.part(stairs, "Step", V(8, 1, 2), C(-45, 0.5 + i, -6 - i * 2), Palette.WoodDark, "Wood")
		U.part(stairs, "Runner", V(4, 0.1, 2), C(-45, 1.05 + i, -6 - i * 2), LP.Carpet, "Carpet", { CanCollide = false })
	end
	U.part(stairs, "Landing", V(8, 1, 10), C(-45, 9.5, -31), Palette.WoodDark, "Wood")
	U.part(stairs, "Banister", V(0.4, 1.2, 22), C(-40.8, 7, -16) * CFrame.Angles(rad(26.5), 0, 0), Palette.Wood, "Wood")
	for k = 0, 2 do
		U.part(stairs, "Tape", V(8.2, 0.4, 0.05), C(-45, 3 + k * 1.3, -5) * CFrame.Angles(0, 0, rad((k - 1) * 8)), Color3.fromRGB(220, 190, 30), "SmoothPlastic", { CanCollide = false })
	end
	U.part(stairs, "Block", V(8, 4, 1), C(-45, 2, -4.6), Palette.Void, nil, { Transparency = 1 })
	Props.crates(stairs, C(-45, 10, -31), rng)

	-- Spawn
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = V(10, 0.2, 6)
	spawn.CFrame = C(0, 0.1, 20) * CFrame.Angles(0, 0, 0) -- weit genug von der Eingangstür, damit die Kamera frei ist
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Parent = lobby

	lobby:SetAttribute("Elevators", #cabs)
	return lobby, cabs
end

return Lobby
