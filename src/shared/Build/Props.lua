-- Möbel, Requisiten und interaktive Gegenstände.
-- Jede Funktion bekommt einen CFrame auf Bodenhöhe; die "Vorderseite"
-- eines Objekts zeigt in Richtung cf.LookVector.

local Palette = require(script.Parent.Parent.Palette)
local U = require(script.Parent.Util)

local P = {}
local V = Vector3.new
local C = CFrame.new
local rad = math.rad

local function at(cf, x, y, z)
	return cf * C(x, y, z)
end

---------------------------------------------------------------------------
-- VERSTECKE
---------------------------------------------------------------------------

-- Kleiderschrank / Spind / Medizinschrank. Spieler können sich darin verstecken.
-- style: "Wardrobe" | "Locker" | "Cabinet"
function P.closet(parent, cf, style, rng)
	local m = U.model(parent, "Versteck")
	m:SetAttribute("Interact", "Closet")
	local body, mat, door, doorMat
	if style == "Locker" then
		body, mat = Palette.SteelDark, "DiamondPlate"
		door, doorMat = Color3.fromRGB(62, 74, 70), "Metal"
	elseif style == "Cabinet" then
		body, mat = Palette.DirtyWhite, "Metal"
		door, doorMat = Color3.fromRGB(190, 186, 172), "Metal"
	else
		body, mat = Palette.WoodDark, "Wood"
		door, doorMat = Palette.Wood, "Wood"
	end
	local w, h, d = 5, 9, 3.2
	-- Korpus (Rückwand, Seiten, Deckel, Boden)
	U.part(m, "Back", V(w, h, 0.3), at(cf, 0, h / 2, d / 2 - 0.15), body, mat)
	U.part(m, "SideL", V(0.3, h, d), at(cf, -w / 2 + 0.15, h / 2, 0), body, mat)
	U.part(m, "SideR", V(0.3, h, d), at(cf, w / 2 - 0.15, h / 2, 0), body, mat)
	U.part(m, "Top", V(w + 0.4, 0.4, d + 0.4), at(cf, 0, h + 0.2, 0), body, mat)
	U.part(m, "Base", V(w, 0.4, d), at(cf, 0, 0.2, 0), body, mat)
	-- Türen mit Sehschlitzen (man soll von innen hinausschauen können)
	for side = -1, 1, 2 do
		local x = side * (w / 4)
		local ajar = (style == "Wardrobe" and side == 1 and rng and rng:chance(0.35)) and rad(-12) or 0
		local hinge = at(cf, side * (w / 2 - 0.15), 0, -d / 2 + 0.1) * CFrame.Angles(0, ajar * side, 0)
		local dcf = hinge * C(-side * (w / 4 - 0.05), h / 2 + 0.1, 0)
		-- Türblatt in Streifen, damit Schlitze entstehen
		local slatH = 0.55
		for i = 0, 5 do
			local y = 1.4 + i * (slatH + 0.18)
			U.part(m, "Slat", V(w / 2 - 0.2, slatH, 0.2), hinge * C(-side * (w / 4 - 0.05), y + slatH / 2, 0), door, doorMat)
		end
		U.part(m, "DoorLow", V(w / 2 - 0.2, 1.2, 0.22), hinge * C(-side * (w / 4 - 0.05), 0.8, 0), door, doorMat)
		U.part(m, "DoorHigh", V(w / 2 - 0.2, h - 6.0, 0.22), hinge * C(-side * (w / 4 - 0.05), 6.0 + (h - 6.0) / 2, 0), door, doorMat)
		U.part(m, "Handle", V(0.15, 0.8, 0.25), at(cf, x - side * (w / 4 - 0.4), 4.6, -d / 2 - 0.05), Palette.Brass, "Metal")
		local _ = dcf
	end
	-- Innenraum verdunkeln
	U.part(m, "Inner", V(w - 0.6, h - 0.8, 0.1), at(cf, 0, h / 2, d / 2 - 0.35), Palette.Void, "SmoothPlastic", { CanCollide = false })
	-- Versteck-Punkt (unsichtbar) + Interaktion
	local hide = U.part(m, "HidePoint", V(1, 1, 1), at(cf, 0, 3, 0.2) * CFrame.Angles(0, 0, 0), Palette.Void, nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local exitPoint = U.part(m, "ExitPoint", V(1, 1, 1), at(cf, 0, 3, -d / 2 - 2.6), Palette.Void, nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local promptPart = U.part(m, "PromptPart", V(1, 1, 1), at(cf, 0, 4, -d / 2 - 0.3), Palette.Void, nil, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	U.prompt(promptPart, "Closet", "Verstecken", style == "Locker" and "Spind" or "Schrank", 0, 7)
	local _ = hide
	local _ = exitPoint
	m.PrimaryPart = m:FindFirstChild("Back")
	return m
end

---------------------------------------------------------------------------
-- MÖBEL
---------------------------------------------------------------------------

function P.hotelBed(parent, cf, rng)
	local m = U.model(parent, "Bett")
	-- Kopfteil steht an der Wand (hinten = +Z)
	U.part(m, "Headboard", V(5, 5, 0.5), at(cf, 0, 2.5, 3.4), Palette.WoodDark, "Wood")
	U.part(m, "HeadTop", V(5.4, 0.4, 0.7), at(cf, 0, 5.1, 3.4), Palette.Wood, "Wood")
	U.part(m, "Frame", V(5, 1.2, 7), at(cf, 0, 1.0, 0), Palette.WoodDark, "Wood")
	U.part(m, "Mattress", V(4.7, 0.9, 6.7), at(cf, 0, 2.05, 0.1), Palette.DirtyWhite, "Fabric")
	U.part(m, "Pillow", V(3.6, 0.6, 1.3), at(cf, 0, 2.75, 2.5) * CFrame.Angles(rad(-10), rad(rng:float(-8, 8)), 0), Palette.Bone, "Fabric")
	U.part(m, "Blanket", V(4.9, 0.35, 4.2), at(cf, 0.2, 2.6, -0.9) * CFrame.Angles(0, rad(rng:float(-10, 10)), rad(rng:float(-4, 4))), Color3.fromRGB(88, 20, 28), "Fabric")
	U.part(m, "BlanketDrop", V(0.35, 2.2, 3.6), at(cf, 2.6, 1.8, -1.0) * CFrame.Angles(0, 0, rad(8)), Color3.fromRGB(80, 18, 26), "Fabric")
	if rng:chance(0.45) then
		-- dunkler Fleck auf der Matratze
		U.part(m, "Stain", V(2.2, 0.05, 1.6), at(cf, -0.5, 2.52, 0.6) * CFrame.Angles(0, rad(rng:float(0, 90)), 0), Palette.BloodDry, "SmoothPlastic", { CanCollide = false })
	end
	for _, x in ipairs({ -2.3, 2.3 }) do
		U.part(m, "Leg", V(0.4, 0.5, 0.4), at(cf, x, 0.25, -3.3), Palette.WoodDark, "Wood")
	end
	return m
end

function P.nightstand(parent, cf, rng, lit, lightColor)
	local m = U.model(parent, "Nachttisch")
	U.part(m, "Body", V(2, 2.4, 2), at(cf, 0, 1.2, 0), Palette.WoodDark, "Wood")
	U.part(m, "Drawer", V(1.7, 0.8, 0.1), at(cf, 0, 1.7, -1.02), Palette.Wood, "Wood")
	U.part(m, "Knob", V(0.25, 0.25, 0.2), at(cf, 0, 1.7, -1.1), Palette.Brass, "Metal", { Shape = "Ball" })
	-- kleine Lampe
	U.part(m, "LampBase", V(1.2, 0.4, 0.4), at(cf, 0.3, 3.0, 0.2) * CFrame.Angles(0, 0, rad(90)), Palette.Brass, "Metal", { Shape = "Cylinder" })
	local shade = U.part(m, "Shade", V(1.3, 1.0, 1.3), at(cf, 0.3, 3.9, 0.2), Color3.fromRGB(170, 140, 100), "Fabric")
	if lit then
		shade.Material = Enum.Material.Neon
		shade.Color = Color3.fromRGB(255, 170, 90)
		shade.Transparency = 0.2
		U.pointLight(shade, lightColor or Palette.Lobby.Light, 0.9, 12)
	end
	if rng:chance(0.5) then
		U.part(m, "Book", V(1, 0.25, 1.3), at(cf, -0.4, 2.53, -0.2) * CFrame.Angles(0, rad(rng:float(0, 40)), 0), Color3.fromRGB(40, 50, 70), "Fabric")
	end
	return m
end

function P.hospitalBed(parent, cf, rng)
	local m = U.model(parent, "Krankenbett")
	local steel = Color3.fromRGB(150, 152, 150)
	U.part(m, "Frame", V(4, 0.4, 7.4), at(cf, 0, 2.2, 0), steel, "Metal")
	U.part(m, "Mattress", V(3.8, 0.6, 7.0), at(cf, 0, 2.7, 0), Color3.fromRGB(170, 176, 166), "Fabric")
	U.part(m, "Pillow", V(2.8, 0.5, 1.2), at(cf, 0, 3.2, 2.8), Palette.Bone, "Fabric")
	U.part(m, "HeadRail", V(4, 2.6, 0.25), at(cf, 0, 3.3, 3.6), steel, "Metal")
	U.part(m, "FootRail", V(4, 1.6, 0.25), at(cf, 0, 2.8, -3.6), steel, "Metal")
	for _, x in ipairs({ -1.9, 1.9 }) do
		for _, z in ipairs({ -3.4, 3.4 }) do
			U.part(m, "Leg", V(0.25, 2.0, 0.25), at(cf, x, 1.0, z), steel, "Metal")
			U.part(m, "Wheel", V(0.4, 0.6, 0.6), at(cf, x, 0.3, z), Palette.Black, "Rubber", { Shape = "Cylinder" })
		end
	end
	U.part(m, "SideRail", V(0.15, 0.8, 4), at(cf, 2.0, 3.4, 0.5), steel, "Metal")
	if rng:chance(0.55) then
		U.part(m, "Stain", V(2.2, 0.06, 2.6), at(cf, 0.3, 3.02, -0.4) * CFrame.Angles(0, rad(rng:float(0, 90)), 0), Palette.BloodDry, "SmoothPlastic", { CanCollide = false })
	end
	if rng:chance(0.3) then
		-- Fixiergurte
		for _, z in ipairs({ -1.5, 1.0 }) do
			U.part(m, "Strap", V(4.1, 0.15, 0.5), at(cf, 0, 3.05, z), Color3.fromRGB(110, 84, 50), "Leather", { CanCollide = false })
		end
	end
	return m
end

function P.gurney(parent, cf, rng)
	local m = U.model(parent, "Trage")
	local steel = Color3.fromRGB(140, 142, 140)
	U.part(m, "Top", V(2.6, 0.25, 6.4), at(cf, 0, 2.8, 0), steel, "Metal")
	for _, x in ipairs({ -1.1, 1.1 }) do
		for _, z in ipairs({ -2.9, 2.9 }) do
			U.part(m, "Leg", V(0.2, 2.6, 0.2), at(cf, x, 1.4, z), steel, "Metal")
		end
	end
	if rng:chance(0.6) then
		-- Leichensack
		U.ellipsoid(m, "BodyBag", V(2.0, 1.1, 5.8), at(cf, 0, 3.4, 0), Color3.fromRGB(26, 28, 30), "Plastic", { Reflectance = 0.08 })
		U.part(m, "Zipper", V(0.08, 0.06, 4.8), at(cf, 0, 3.96, 0), Palette.Steel, "Metal", { CanCollide = false })
	else
		U.part(m, "Sheet", V(2.7, 0.2, 5.0), at(cf, 0, 3.0, 0.3), Palette.DirtyWhite, "Fabric")
		U.part(m, "Stain", V(1.2, 0.05, 1.4), at(cf, 0.3, 3.12, -0.5), Palette.Blood, "SmoothPlastic", { CanCollide = false })
	end
	return m
end

function P.ivStand(parent, cf)
	local m = U.model(parent, "Infusion")
	local steel = Color3.fromRGB(160, 162, 160)
	U.part(m, "Pole", V(0.2, 6.5, 0.2), at(cf, 0, 3.4, 0), steel, "Metal")
	U.part(m, "Base", V(1.6, 0.2, 1.6), at(cf, 0, 0.2, 0), steel, "Metal")
	U.part(m, "Hook", V(1.4, 0.12, 0.12), at(cf, 0, 6.6, 0), steel, "Metal")
	U.part(m, "Bag", V(0.8, 1.2, 0.3), at(cf, 0.5, 5.9, 0), Color3.fromRGB(120, 20, 20), "Glass", { Transparency = 0.25 })
	U.part(m, "Tube", V(0.06, 3.5, 0.06), at(cf, 0.5, 3.6, 0), Color3.fromRGB(200, 200, 200), "Glass", { Transparency = 0.4, CanCollide = false })
	return m
end

function P.curtain(parent, cf, rng)
	local m = U.model(parent, "Vorhang")
	U.part(m, "Rail", V(0.15, 0.15, 7), at(cf, 0, 9.5, 0), Palette.Steel, "Metal", { CanCollide = false })
	for i = -3, 3 do
		local sway = rng:float(-0.25, 0.25)
		U.part(m, "Cloth", V(0.12, 7.5, 1.05), at(cf, sway, 5.6, i * 0.98) * CFrame.Angles(0, rad(i % 2 == 0 and 12 or -12), 0), Color3.fromRGB(110, 140, 120), "Fabric", {
			Transparency = 0.15,
			CanCollide = false,
		})
	end
	return m
end

function P.wheelchair(parent, cf)
	local m = U.model(parent, "Rollstuhl")
	local steel = Color3.fromRGB(120, 122, 124)
	U.part(m, "Seat", V(2.2, 0.3, 2.2), at(cf, 0, 1.9, 0), Color3.fromRGB(40, 40, 44), "Leather")
	U.part(m, "Back", V(2.2, 2.2, 0.25), at(cf, 0, 3.0, 1.05) * CFrame.Angles(rad(-8), 0, 0), Color3.fromRGB(40, 40, 44), "Leather")
	for _, x in ipairs({ -1.25, 1.25 }) do
		U.part(m, "Wheel", V(0.2, 2.8, 2.8), at(cf, x, 1.4, 0.3), steel, "Metal", { Shape = "Cylinder" })
	end
	U.part(m, "Handles", V(2.6, 0.2, 0.2), at(cf, 0, 4.1, 1.3), steel, "Metal")
	return m
end

function P.shelf(parent, cf, rng, theme)
	local m = U.model(parent, "Regal")
	local frame = theme == "Cellar" and Palette.WoodDark or Palette.SteelDark
	local mat = theme == "Cellar" and "Wood" or "Metal"
	for _, x in ipairs({ -2.9, 2.9 }) do
		for _, z in ipairs({ -0.8, 0.8 }) do
			U.part(m, "Post", V(0.25, 9, 0.25), at(cf, x, 4.5, z), frame, mat)
		end
	end
	for i = 0, 3 do
		local y = 0.6 + i * 2.6
		U.part(m, "Board", V(6, 0.2, 1.8), at(cf, 0, y, 0), frame, mat)
		-- Zeug auf den Brettern
		local x = -2.5
		while x < 2.4 do
			local wbox = rng:float(0.5, 1.4)
			if rng:chance(0.7) then
				local kind = rng:int(1, 3)
				if kind == 1 then
					local hbox = rng:float(0.6, 1.8)
					U.part(m, "Box", V(wbox, hbox, rng:float(0.8, 1.5)), at(cf, x + wbox / 2, y + 0.1 + hbox / 2, rng:float(-0.2, 0.2)) * CFrame.Angles(0, rad(rng:float(-15, 15)), 0), Color3.fromRGB(110 + rng:int(-20, 20), 86, 56), "Cardboard", { CanCollide = false })
				elseif kind == 2 then
					U.part(m, "Jar", V(0.9, 0.6, 0.6), at(cf, x + 0.3, y + 0.55, 0) * CFrame.Angles(0, 0, rad(90)), rng:chance(0.3) and Color3.fromRGB(90, 30, 20) or Color3.fromRGB(80, 110, 70), "Glass", { Shape = "Cylinder", Transparency = 0.3, CanCollide = false })
					wbox = 0.7
				else
					U.part(m, "Book", V(0.25, 1.1, 0.9), at(cf, x + 0.15, y + 0.65, 0) * CFrame.Angles(0, 0, rad(rng:float(-20, 0))), Color3.fromRGB(rng:int(30, 80), rng:int(20, 40), rng:int(20, 40)), "Fabric", { CanCollide = false })
					wbox = 0.35
				end
			end
			x = x + wbox + 0.1
		end
	end
	return m
end

function P.crates(parent, cf, rng)
	local m = U.model(parent, "Kisten")
	local n = rng:int(2, 4)
	local y = 0
	for i = 1, n do
		local s = rng:float(2.4, 3.4)
		local px, pz = rng:float(-0.6, 0.6), rng:float(-0.6, 0.6)
		if i == 3 then
			y = 0
			px = px + 3.2
		end
		U.part(m, "Crate", V(s, s, s), at(cf, px, y + s / 2, pz) * CFrame.Angles(0, rad(rng:float(-20, 20)), 0), Color3.fromRGB(96, 70, 44), "WoodPlanks")
		y = y + s
	end
	return m
end

function P.table(parent, cf, rng, theme)
	local m = U.model(parent, "Tisch")
	local wood = theme == "Cellar" and Palette.WoodDark or Palette.SteelDark
	local mat = theme == "Cellar" and "Wood" or "Metal"
	local tilt = rng:chance(0.25)
	local base = tilt and cf * CFrame.Angles(0, 0, rad(-70)) * C(-1.5, 1.6, 0) or cf
	U.part(m, "Top", V(6, 0.3, 3.4), at(base, 0, 3.2, 0), wood, mat)
	for _, x in ipairs({ -2.7, 2.7 }) do
		for _, z in ipairs({ -1.4, 1.4 }) do
			U.part(m, "Leg", V(0.3, 3.1, 0.3), at(base, x, 1.55, z), wood, mat)
		end
	end
	if not tilt then
		if rng:chance(0.6) then
			U.part(m, "Plate", V(0.15, 1.2, 1.2), at(cf, -1.2, 3.42, 0.3) * CFrame.Angles(0, 0, rad(90)), Palette.Bone, "SmoothPlastic", { Shape = "Cylinder", CanCollide = false })
		end
		if rng:chance(0.5) then
			U.part(m, "Candle", V(0.35, 1.0, 0.35), at(cf, 1.4, 3.85, -0.4), Palette.Ivory, "SmoothPlastic", { CanCollide = false })
		end
	end
	-- umgeworfene Stühle
	for i = 1, rng:int(1, 3) do
		P.chair(m, cf * C(rng:float(-3, 3), 0, (i % 2 == 0 and 1 or -1) * 2.8) * CFrame.Angles(0, rad(rng:float(0, 360)), 0), rng, rng:chance(0.4))
	end
	return m
end

function P.chair(parent, cf, rng, fallen)
	local m = U.model(parent, "Stuhl")
	local base = fallen and cf * C(0, 0.4, 0) * CFrame.Angles(rad(-88), 0, 0) * C(0, 0.2, 1.7) or cf
	local wood = Palette.WoodDark
	U.part(m, "Seat", V(1.8, 0.25, 1.8), at(base, 0, 2.0, 0), wood, "Wood")
	U.part(m, "Back", V(1.8, 2.2, 0.2), at(base, 0, 3.2, 0.8), wood, "Wood")
	for _, x in ipairs({ -0.75, 0.75 }) do
		for _, z in ipairs({ -0.75, 0.75 }) do
			U.part(m, "Leg", V(0.2, 1.9, 0.2), at(base, x, 0.95, z), wood, "Wood")
		end
	end
	local _ = rng
	return m
end

function P.washingMachine(parent, cf, rng)
	local m = U.model(parent, "Waschmaschine")
	local white = Color3.fromRGB(196, 196, 186)
	U.part(m, "Body", V(3.2, 3.6, 3.0), at(cf, 0, 1.8, 0), white, "Metal")
	U.part(m, "Panel", V(3.2, 0.7, 0.3), at(cf, 0, 3.3, -1.45), Color3.fromRGB(150, 150, 140), "Metal")
	U.part(m, "Rim", V(0.2, 2.2, 2.2), at(cf, 0, 1.75, -1.5) * CFrame.Angles(0, rad(90), 0), Palette.Steel, "Metal", { Shape = "Cylinder" })
	local glass = U.part(m, "Window", V(0.22, 1.7, 1.7), at(cf, 0, 1.75, -1.53) * CFrame.Angles(0, rad(90), 0), Color3.fromRGB(20, 26, 30), "Glass", { Shape = "Cylinder", Transparency = 0.15 })
	if rng:chance(0.2) then
		-- etwas Rotes dreht sich darin...
		glass.Color = Color3.fromRGB(70, 6, 8)
	end
	U.part(m, "Knob", V(0.3, 0.45, 0.45), at(cf, 1.0, 3.3, -1.65) * CFrame.Angles(0, rad(90), 0), Palette.SteelDark, "Metal", { Shape = "Cylinder" })
	U.part(m, "Rust", V(1.4, 0.8, 0.05), at(cf, -0.7, 0.5, -1.52), Palette.Rust, "CorrodedMetal", { CanCollide = false })
	return m
end

function P.laundryBasket(parent, cf, rng)
	local m = U.model(parent, "Wäschekorb")
	U.part(m, "Basket", V(2.4, 1.8, 1.8), at(cf, 0, 0.9, 0) * CFrame.Angles(0, rad(rng:float(0, 30)), 0), Color3.fromRGB(110, 96, 70), "Fabric")
	U.part(m, "Clothes", V(2.2, 0.9, 1.6), at(cf, 0, 1.9, 0) * CFrame.Angles(0, rad(rng:float(0, 30)), rad(5)), Palette.DirtyWhite, "Fabric", { CanCollide = false })
	return m
end

-- Wäscheleinen mit hängenden Laken quer durch einen Raum
function P.sheetLine(parent, cf, rng, length)
	local m = U.model(parent, "Wäscheleine")
	U.part(m, "Line", V(length, 0.08, 0.08), at(cf, 0, 10.5, 0), Color3.fromRGB(120, 120, 110), "Fabric", { CanCollide = false })
	local x = -length / 2 + 1.5
	while x < length / 2 - 1.5 do
		local w = rng:float(2.4, 3.6)
		if rng:chance(0.8) then
			local h = rng:float(5, 7.5)
			local tint = rng:chance(0.12) and Color3.fromRGB(150, 110, 100) or Color3.fromRGB(200, 198, 186)
			U.part(m, "Sheet", V(w, h, 0.08), at(cf, x + w / 2, 10.5 - h / 2, rng:float(-0.1, 0.1)) * CFrame.Angles(rad(rng:float(-4, 4)), 0, 0), tint, "Fabric", {
				CanCollide = false,
				Transparency = 0.1,
			})
		end
		x = x + w + 0.3
	end
	return m
end

function P.cocoon(parent, cf, rng)
	local m = U.model(parent, "Kokon")
	local s = rng:float(0.8, 1.3)
	U.ellipsoid(m, "Sack", V(3 * s, 6 * s, 3 * s), at(cf, 0, 3.2 * s, 0), Palette.Monsters.LauscherFlesh, "Slate")
	for i = 1, 5 do
		local a = rad(i * 72 + rng:float(-20, 20))
		U.part(m, "Vein", V(0.18, 5.5 * s, 0.18), at(cf, math.cos(a) * 1.35 * s, 3.2 * s, math.sin(a) * 1.35 * s) * CFrame.Angles(rad(rng:float(-10, 10)), 0, rad(rng:float(-10, 10))), Color3.fromRGB(150, 20, 30), "Neon", { CanCollide = false, Transparency = 0.35 })
	end
	-- Silhouette einer Hand, die sich von innen gegen die Haut drückt
	if rng:chance(0.5) then
		U.part(m, "Hand", V(0.9, 1.1, 0.4), at(cf, 0, 4 * s, -1.35 * s), Color3.fromRGB(150, 60, 66), "Slate", { CanCollide = false })
	end
	return m
end

function P.painting(parent, cf, rng)
	-- cf: Mitte der Wandfläche, Vorderseite zeigt in den Raum
	local m = U.model(parent, "Gemälde")
	if rng:chance(0.3) then
		-- schief hängende Bilder
		cf = cf * CFrame.Angles(0, 0, rad(rng:float(-9, 9)))
	end
	local w, h = rng:float(3, 4.5), rng:float(3.5, 5)
	U.part(m, "Frame", V(w + 0.6, h + 0.6, 0.3), cf, Palette.BrassDark, "Metal", { CanCollide = false })
	U.part(m, "Canvas", V(w, h, 0.1), cf * C(0, 0, -0.17), Color3.fromRGB(24, 20, 18), "Fabric", { CanCollide = false })
	-- gesichtslose Figur im Bild
	U.ellipsoid(m, "Figure", V(w * 0.32, h * 0.36, 0.05), cf * C(0, h * 0.12, -0.23), Color3.fromRGB(150, 140, 124), "SmoothPlastic", { CanCollide = false })
	U.part(m, "Shoulders", V(w * 0.6, h * 0.3, 0.05), cf * C(0, -h * 0.3, -0.23), Color3.fromRGB(40, 30, 30), "SmoothPlastic", { CanCollide = false })
	if rng:chance(0.4) then
		-- ausgekratzte Augen
		for _, x in ipairs({ -0.25, 0.25 }) do
			U.part(m, "Scratch", V(w * 0.08, h * 0.04, 0.05), cf * C(x * w * 0.3, h * 0.16, -0.26), Palette.Black, "SmoothPlastic", { CanCollide = false })
		end
	end
	return m
end

function P.bloodPool(parent, cf, rng, scale)
	scale = scale or 1
	local m = U.model(parent, "Blut")
	local s = rng:float(2.5, 5) * scale
	U.part(m, "Pool", V(0.06, s, s * rng:float(0.6, 1)), at(cf, 0, 0.03, 0) * CFrame.Angles(0, rad(rng:float(0, 180)), rad(90)), Palette.Blood, "Glass", {
		Shape = "Cylinder",
		CanCollide = false,
		Reflectance = 0.15,
	})
	for i = 1, rng:int(2, 4) do
		local d = rng:float(0.8, 1.6) * scale
		U.part(m, "Drop", V(0.05, d, d), at(cf, rng:float(-s, s) * 0.7, 0.03 + i * 0.015, rng:float(-s, s) * 0.7) * CFrame.Angles(0, 0, rad(90)), Palette.BloodDry, "SmoothPlastic", {
			Shape = "Cylinder",
			CanCollide = false,
		})
	end
	return m
end

-- Schleifspur über den Boden (etwas wurde hier entlang gezogen ...)
function P.dragMark(parent, cf, rng, length)
	local m = U.model(parent, "Schleifspur")
	U.part(m, "Smear", V(1.6, 0.04, length), at(cf, 0, 0.025, 0) * CFrame.Angles(0, rad(rng:float(-6, 6)), 0), Palette.BloodDry, "SmoothPlastic", { CanCollide = false, Transparency = 0.1 })
	U.part(m, "SmearB", V(0.9, 0.045, length * 0.8), at(cf, 0.3, 0.03, 0) * CFrame.Angles(0, rad(rng:float(-6, 6)), 0), Palette.Blood, "SmoothPlastic", { CanCollide = false })
	return m
end

-- Schrift an der Wand ("ER SIEHT DICH" ...)
function P.wallWriting(parent, cf, text, size)
	local p = U.part(parent, "Schrift", V(size.X, size.Y, 0.05), cf, Palette.Black, "SmoothPlastic", {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	U.sign(p, Enum.NormalId.Front, text, Color3.fromRGB(120, 8, 10), Enum.Font.Creepster, { LightInfluence = 1 })
	return p
end

function P.papers(parent, cf, rng)
	local m = U.model(parent, "Papiere")
	for i = 1, rng:int(3, 7) do
		-- jedes Blatt ein bisschen höher, damit sich überlappende nicht flackern
		U.part(m, "Paper", V(0.9, 0.03, 1.2), at(cf, rng:float(-2, 2), 0.03 + i * 0.012, rng:float(-2, 2)) * CFrame.Angles(0, rad(rng:float(0, 360)), 0), Palette.Paper, "SmoothPlastic", { CanCollide = false })
	end
	return m
end

function P.pipe(parent, a, b, radius, color)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local cf = CFrame.new(mid)
	if math.abs(dir.Y) > 0.9 then
		cf = cf * CFrame.Angles(0, 0, rad(90))
	elseif math.abs(dir.Z) > math.abs(dir.X) then
		cf = cf * CFrame.Angles(0, rad(90), 0)
	end
	return U.part(parent, "Rohr", V(len, radius * 2, radius * 2), cf, color or Palette.Rust, "CorrodedMetal", { Shape = "Cylinder", CanCollide = false })
end

---------------------------------------------------------------------------
-- BELEUCHTUNG
---------------------------------------------------------------------------

-- Deckenlampe. state: "On" | "Flicker" | "Broken"
function P.ceilingLamp(parent, cf, color, state, theme)
	local m = U.model(parent, "Deckenlampe")
	m:SetAttribute("Lamp", true)
	local housing = theme == "Cellar" and Palette.BrassDark or Palette.SteelDark
	U.part(m, "Cord", V(0.12, 1.6, 0.12), at(cf, 0, -0.8, 0), Palette.Black, "SmoothPlastic", { CanCollide = false })
	U.part(m, "Shade", V(0.6, 2.4, 2.4), at(cf, 0, -1.8, 0) * CFrame.Angles(0, 0, rad(90)), housing, "Metal", { CanCollide = false, Shape = "Cylinder" })
	local bulb = U.part(m, "Bulb", V(0.9, 0.9, 0.9), at(cf, 0, -2.35, 0), color, state == "Broken" and "Glass" or "Neon", {
		Shape = "Ball",
		CanCollide = false,
		CastShadow = false,
	})
	if state == "Broken" then
		bulb.Color = Color3.fromRGB(40, 40, 40)
		bulb.Transparency = 0.3
	else
		local l = U.pointLight(bulb, color, 1.25, 26, true)
		l.Name = "Light"
	end
	if state == "Flicker" then
		m:SetAttribute("Flicker", true)
	end
	return m
end

---------------------------------------------------------------------------
-- AUFSAMMELN / INTERAKTION
---------------------------------------------------------------------------

function P.fuse(parent, cf)
	local m = U.model(parent, "Sicherung")
	m:SetAttribute("Interact", "Fuse")
	local core = U.part(m, "Core", V(1.6, 0.7, 0.7), cf * CFrame.Angles(0, 0, 0), Palette.FuseGlow, "Neon", { Shape = "Cylinder", CanCollide = false })
	U.part(m, "CapA", V(0.3, 0.8, 0.8), cf * C(-0.85, 0, 0), Palette.Brass, "Metal", { Shape = "Cylinder", CanCollide = false })
	U.part(m, "CapB", V(0.3, 0.8, 0.8), cf * C(0.85, 0, 0), Palette.Brass, "Metal", { Shape = "Cylinder", CanCollide = false })
	U.pointLight(core, Palette.FuseGlow, 1.2, 9, false)
	U.prompt(core, "Fuse", "Aufheben", "Sicherung", 0.3, 8)
	m.PrimaryPart = core
	return m
end

function P.battery(parent, cf)
	local m = U.model(parent, "Batterie")
	m:SetAttribute("Interact", "Battery")
	local body = U.part(m, "Body", V(0.9, 0.5, 0.5), cf * CFrame.Angles(0, 0, rad(90)), Color3.fromRGB(30, 30, 32), "SmoothPlastic", { Shape = "Cylinder", CanCollide = false })
	U.part(m, "Band", V(0.35, 0.52, 0.52), cf * C(0, 0.1, 0) * CFrame.Angles(0, 0, rad(90)), Palette.BatteryGreen, "Neon", { Shape = "Cylinder", CanCollide = false })
	U.pointLight(body, Palette.BatteryGreen, 0.6, 5, false)
	U.prompt(body, "Battery", "Aufheben", "Batterie (für die Taschenlampe)", 0, 7)
	m.PrimaryPart = body
	return m
end

function P.note(parent, cf, noteId)
	local m = U.model(parent, "Notiz")
	m:SetAttribute("Interact", "Note")
	local paper = U.part(m, "Paper", V(1.3, 0.05, 1.7), cf, Palette.Paper, "SmoothPlastic", { CanCollide = false })
	U.part(m, "Ink", V(0.9, 0.06, 1.1), cf * C(0, 0.005, 0), Color3.fromRGB(110, 100, 80), "SmoothPlastic", { CanCollide = false, Transparency = 0.5 })
	local pr = U.prompt(paper, "Note", "Lesen", "Notiz", 0, 7)
	pr:SetAttribute("NoteId", noteId)
	m.PrimaryPart = paper
	return m
end

-- Sicherungskasten neben dem Aufzug. cf = Mitte auf der Wand, Front zeigt in den Raum.
function P.fuseBox(parent, cf, needed)
	local m = U.model(parent, "Sicherungskasten")
	m:SetAttribute("Interact", "FuseBox")
	local w = 1.2 + needed * 1.0
	local box = U.part(m, "Box", V(w, 4, 0.8), cf, Color3.fromRGB(70, 74, 70), "DiamondPlate")
	U.part(m, "Warn", V(w, 0.5, 0.05), cf * C(0, 2.4, -0.42), Color3.fromRGB(200, 160, 30), "SmoothPlastic", { CanCollide = false })
	U.part(m, "Stripe", V(w, 0.2, 0.06), cf * C(0, 2.4, -0.43), Palette.Black, "SmoothPlastic", { CanCollide = false })
	for i = 1, needed do
		local x = -w / 2 + 0.6 + (i - 0.5) * 1.0
		local slot = U.part(m, "Slot" .. i, V(0.6, 2.2, 0.1), cf * C(x, -0.2, -0.45), Color3.fromRGB(25, 25, 25), "Glass", { CanCollide = false })
		slot:SetAttribute("Slot", i)
		local lamp = U.part(m, "SlotLamp" .. i, V(0.35, 0.35, 0.1), cf * C(x, 1.4, -0.45), Color3.fromRGB(120, 10, 10), "Neon", { CanCollide = false, Shape = "Ball" })
		lamp:SetAttribute("Slot", i)
	end
	local label = U.part(m, "Label", V(w - 0.2, 0.6, 0.05), cf * C(0, -1.7, -0.43), Color3.fromRGB(20, 20, 20), "SmoothPlastic", { CanCollide = false })
	U.sign(label, Enum.NormalId.Front, "0 / " .. needed, Color3.fromRGB(255, 80, 60), Enum.Font.Code, { LightInfluence = 0 })
	U.prompt(box, "FuseBox", "Sicherung einsetzen", "Sicherungskasten", 0.6, 8)
	m.PrimaryPart = box
	return m
end

-- Alter Notstrom-Generator (Aufgabe: E gedrückt halten). Vorderseite = LookVector.
function P.generator(parent, cf)
	local m = U.model(parent, "Generator")
	m:SetAttribute("Interact", "Generator")
	local body = U.part(m, "Body", V(5, 3.6, 3.4), at(cf, 0, 2.2, 0), Color3.fromRGB(70, 78, 62), "Metal")
	U.part(m, "Skid", V(5.6, 0.4, 3.8), at(cf, 0, 0.2, 0), Palette.SteelDark, "Metal")
	U.part(m, "Tank", V(4.6, 1.2, 2.6), at(cf, 0, 4.6, 0.2), Color3.fromRGB(150, 40, 30), "Metal")
	U.part(m, "Cap", V(0.5, 0.4, 0.5), at(cf, 1.5, 5.4, 0.3), Palette.Steel, "Metal", { Shape = "Ball" })
	U.part(m, "Exhaust", V(0.5, 3.5, 0.5), at(cf, -2.0, 5.3, 1.2), Palette.Rust, "CorrodedMetal")
	U.part(m, "Grille", V(3.2, 2.0, 0.1), at(cf, -0.5, 2.2, -1.72), Palette.Black, "DiamondPlate", { CanCollide = false })
	U.part(m, "Rust", V(1.8, 1.0, 0.05), at(cf, 1.4, 1.0, -1.72), Palette.Rust, "CorrodedMetal", { CanCollide = false })
	U.part(m, "Handle", V(0.6, 0.3, 0.3), at(cf, 1.8, 3.0, -1.85), Palette.Black, "Rubber", { CanCollide = false })
	local lamp = U.part(m, "StatusLamp", V(0.4, 0.4, 0.4), at(cf, 1.8, 3.8, -1.75), Color3.fromRGB(160, 10, 10), "Neon", { Shape = "Ball", CanCollide = false })
	lamp:SetAttribute("Status", true)
	local warn = U.part(m, "Warn", V(2.2, 0.8, 0.05), at(cf, -0.5, 3.75, -1.73), Color3.fromRGB(200, 160, 30), "SmoothPlastic", { CanCollide = false })
	U.sign(warn, Enum.NormalId.Front, "NOTSTROM", Palette.Black, Enum.Font.Code, { LightInfluence = 1 })
	local pr = U.prompt(body, "Generator", "Generator starten", "Notstrom", 4, 9)
	pr.HoldDuration = 4
	m.PrimaryPart = body
	return m
end

-- Ventil an einem Rohr (Aufgabe: zudrehen). Vorderseite = LookVector.
function P.valve(parent, cf, theme)
	local m = U.model(parent, "Ventil")
	m:SetAttribute("Interact", "Valve")
	m:SetAttribute("Done", false)
	local pipeColor = theme == "Maw" and Color3.fromRGB(90, 30, 30) or Palette.Rust
	U.part(m, "Pipe", V(14, 1.0, 1.0), at(cf, 0, 7, 0.6) * CFrame.Angles(0, 0, rad(90)), pipeColor, "CorrodedMetal", { Shape = "Cylinder" })
	U.part(m, "Body", V(1.6, 1.8, 1.6), at(cf, 0, 4.2, 0.6), Palette.SteelDark, "Metal")
	U.part(m, "Stem", V(1.2, 0.3, 0.3), at(cf, 0, 4.2, -0.4) * CFrame.Angles(0, rad(90), 0), Palette.Steel, "Metal", { Shape = "Cylinder", CanCollide = false })
	local wheel = U.part(m, "Wheel", V(0.25, 2.6, 2.6), at(cf, 0, 4.2, -1.0) * CFrame.Angles(0, rad(90), 0), Color3.fromRGB(170, 20, 20), "Metal", { Shape = "Cylinder", CanCollide = false })
	for k = 0, 1 do
		U.part(m, "Spoke", V(2.4, 0.2, 0.15), at(cf, 0, 4.2, -1.05) * CFrame.Angles(0, 0, rad(45 + k * 90)), Color3.fromRGB(140, 16, 16), "Metal", { CanCollide = false })
	end
	U.part(m, "Gauge", V(0.2, 0.9, 0.9), at(cf, 0.9, 5.5, 0.0) * CFrame.Angles(0, rad(90), 0), Palette.Ivory, "SmoothPlastic", { Shape = "Cylinder", CanCollide = false })
	-- Dampf zischt, solange das Ventil offen ist
	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Steam"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Color = ColorSequence.new(Color3.fromRGB(200, 200, 200))
	steam.Size = NumberSequence.new(0.6, 3)
	steam.Transparency = NumberSequence.new(0.5, 1)
	steam.Lifetime = NumberRange.new(0.5, 1)
	steam.Rate = 25
	steam.Speed = NumberRange.new(4, 7)
	steam.Parent = wheel
	U.prompt(wheel, "Valve", "Ventil zudrehen", "Ventil", 2, 8)
	m.PrimaryPart = wheel
	return m
end

return P
