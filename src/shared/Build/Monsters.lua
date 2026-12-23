-- Die Kreaturen von ABWÄRTS. Alles eigene Entwürfe.
--
--  DER BLEICHE  – 10 Studs groß, ausgemergelt, viel zu lange Arme, kein Gesicht
--                 außer zwei Löchern und einem Maul, das zu weit aufgeht.
--  DIE PUPPE    – Porzellan-Schaufensterpuppe voller Risse. Bewegt sich nur,
--                 wenn niemand hinsieht.
--  DER LAUSCHER – blinder Kriecher auf vier Spinnenbeinen. Kopf ist nur ein
--                 senkrecht gespaltenes Maul. Jagt nach Geräuschen.
--  DAS FLACKERN – schwarze Masse aus Rauch und Augen, rast durch die Gänge,
--                 sobald das Licht flackert.
--
-- Jedes Monster ist ein Model mit einem verankerten "Root" (Hüfthöhe).
-- Gliedmaßen hängen über Motor6D am Root, damit der Client sie animieren kann.

local Palette = require(script.Parent.Parent.Palette)
local U = require(script.Parent.Util)

local Monsters = {}

local V = Vector3.new
local C = CFrame.new
local A = CFrame.Angles
local rad = math.rad
local MP = Palette.Monsters

local function newRoot(m, cf, size)
	local root = U.part(m, "Root", size or V(2, 2, 1), cf, MP.FlackernCore, "SmoothPlastic", {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	})
	m.PrimaryPart = root
	return root
end

-- Glied zwischen zwei Punkten (im Root-Raum)
local function bone(m, root, name, a, b, thick, color, material, swing)
	local rel, len = U.between(a, b)
	return U.limb(m, root, name, V(thick, len, thick), rel, color, material, swing)
end

---------------------------------------------------------------------------
-- DER BLEICHE
---------------------------------------------------------------------------
function Monsters.Bleiche(parent, cf)
	local m = U.model(parent, "DerBleiche")
	m:SetAttribute("Monster", "Bleiche")
	m:SetAttribute("Gait", 4.2)
	local root = newRoot(m, cf)
	local skin, shade, vein = MP.BleicheSkin, MP.BleicheShadow, MP.BleicheVein
	local mat = "SmoothPlastic"

	-- Becken und Beine (Knie leicht nach hinten geknickt)
	U.limb(m, root, "Pelvis", V(1.7, 0.9, 1.0), C(0, 0, 0), shade, mat)
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		local ph = side < 0 and 0 or math.pi
		bone(m, root, "Thigh" .. s, V(side * 0.55, -0.1, 0), V(side * 0.62, -2.7, 0.35), 0.6, skin, mat, { axis = "X", amp = 0.45, phase = ph })
		bone(m, root, "Shin" .. s, V(side * 0.62, -2.7, 0.35), V(side * 0.58, -5.0, -0.1), 0.48, skin, mat, { axis = "X", amp = 0.35, phase = ph + 0.6 })
		U.limb(m, root, "Knee" .. s, V(0.7, 0.7, 0.7), C(side * 0.62, -2.7, 0.35), shade, mat, nil, { Ellipsoid = true })
		U.limb(m, root, "Foot" .. s, V(0.55, 0.3, 1.7), C(side * 0.58, -5.05, -0.55), shade, mat, { axis = "X", amp = 0.35, phase = ph + 0.6 })
		-- lange Zehen
		for t = -1, 1 do
			U.limb(m, root, "Toe" .. s, V(0.12, 0.12, 0.7), C(side * 0.58 + t * 0.17, -5.12, -1.6), shade, mat)
		end
	end

	-- Gekrümmter Rumpf
	U.limb(m, root, "Belly", V(1.3, 1.8, 0.75), C(0, 1.1, -0.15) * A(rad(-12), 0, 0), skin, mat)
	U.limb(m, root, "Chest", V(2.2, 2.2, 1.0), C(0, 2.8, -0.65) * A(rad(-28), 0, 0), skin, mat, { axis = "Y", amp = 0.06, phase = 0 })
	-- Rippen, die durch die Haut drücken
	for i = 0, 4 do
		U.limb(m, root, "Rib", V(2.25, 0.12, 1.04), C(0, 2.0 + i * 0.38, -0.25 - i * 0.2) * A(rad(-28), 0, 0), shade, mat)
	end
	-- Wirbelsäule (Höcker am Rücken)
	for i = 0, 6 do
		U.limb(m, root, "Vertebra", V(0.35, 0.3, 0.35), C(0, 0.5 + i * 0.55, 0.42 - i * 0.24) * A(rad(-25), 0, 0), shade, mat)
	end
	-- Adern
	U.limb(m, root, "Vein", V(0.08, 2.4, 0.08), C(0.45, 2.4, -1.15) * A(rad(-28), 0, rad(12)), vein, mat)
	U.limb(m, root, "Vein", V(0.08, 1.8, 0.08), C(-0.5, 1.2, -0.55) * A(rad(-12), 0, rad(-18)), vein, mat)

	-- Hals: lang, nach vorn gebeugt
	bone(m, root, "Neck", V(0, 3.7, -1.2), V(0, 4.7, -2.3), 0.45, skin, mat, { axis = "Z", amp = 0.08, phase = 1.2, speed = 0.5 })

	-- Kopf: lang gezogen, glatt, kein Gesicht ... nur Löcher und ein Maul
	local headCF = C(0, 5.0, -2.75) * A(rad(-35), 0, 0)
	U.limb(m, root, "Head", V(1.35, 2.3, 1.55), headCF, skin, mat, { axis = "Z", amp = 0.12, phase = 0.3, speed = 0.45 }, { Ellipsoid = true })
	for side = -1, 1, 2 do
		U.limb(m, root, "EyeSocket", V(0.42, 0.34, 0.2), headCF * C(side * 0.3, 0.3, -0.7), MP.FlackernCore, mat, nil, { Ellipsoid = true })
		U.limb(m, root, "Pupil", V(0.09, 0.09, 0.05), headCF * C(side * 0.3, 0.3, -0.79), MP.EyeRed, "Neon")
	end
	-- Maul: weit aufgerissen, senkrecht
	U.limb(m, root, "Mouth", V(0.62, 1.05, 0.25), headCF * C(0, -0.5, -0.66), MP.FlackernCore, mat, nil, { Ellipsoid = true })
	U.limb(m, root, "Gums", V(0.7, 0.18, 0.2), headCF * C(0, -0.02, -0.7), MP.Gums, mat)
	for i = -2, 2 do
		U.limb(m, root, "Tooth", V(0.1, 0.22, 0.08), headCF * C(i * 0.12, -0.15, -0.78) * A(0, 0, rad(i * 6)), MP.Teeth, mat)
		U.limb(m, root, "ToothLow", V(0.1, 0.2, 0.08), headCF * C(i * 0.12, -0.92, -0.74) * A(0, 0, rad(-i * 6)), MP.Teeth, mat)
	end

	-- Arme: viel zu lang, Hände hängen bis unter die Knie
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		local ph = side < 0 and math.pi or 0
		local sh = V(side * 1.25, 3.4, -1.05)
		local el = V(side * 1.55, 0.3, -1.25)
		local wr = V(side * 1.45, -2.9, -1.6)
		U.limb(m, root, "Shoulder" .. s, V(0.75, 0.6, 0.7), C(sh), shade, mat, nil, { Ellipsoid = true })
		bone(m, root, "UpperArm" .. s, sh, el, 0.42, skin, mat, { axis = "X", amp = 0.35, phase = ph })
		bone(m, root, "Forearm" .. s, el, wr, 0.36, skin, mat, { axis = "X", amp = 0.42, phase = ph + 0.4 })
		U.limb(m, root, "Hand" .. s, V(0.35, 0.8, 0.55), C(wr + V(0, -0.35, 0)), skin, mat, { axis = "X", amp = 0.42, phase = ph + 0.4 })
		-- Finger: lang wie Messer
		for f = -1.5, 1.5 do
			bone(m, root, "Finger" .. s, wr + V(0, -0.7, f * 0.13), wr + V(side * 0.15, -2.4, f * 0.2 - 0.3), 0.1, shade, mat, { axis = "X", amp = 0.42, phase = ph + 0.4 })
		end
	end
	return m
end

---------------------------------------------------------------------------
-- DIE PUPPE
---------------------------------------------------------------------------
function Monsters.Puppe(parent, cf, rng)
	local m = U.model(parent, "DiePuppe")
	m:SetAttribute("Monster", "Puppe")
	m:SetAttribute("Gait", 0)
	local root = newRoot(m, cf)
	local por, crack, joint = MP.PuppePorcelain, MP.PuppeCrack, MP.PuppeJoint
	local mat = "SmoothPlastic"

	U.limb(m, root, "Pelvis", V(1.6, 0.9, 0.9), C(0, 0, 0), por, mat, nil, { Ellipsoid = true })
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		bone(m, root, "Thigh" .. s, V(side * 0.45, -0.2, 0), V(side * 0.45, -1.55, 0), 0.6, por, mat)
		U.limb(m, root, "Knee" .. s, V(0.55, 0.55, 0.55), C(side * 0.45, -1.62, 0), joint, mat, nil, { Ellipsoid = true })
		bone(m, root, "Shin" .. s, V(side * 0.45, -1.7, 0), V(side * 0.45, -3.0, 0), 0.5, por, mat)
		U.limb(m, root, "Foot" .. s, V(0.5, 0.3, 1.1), C(side * 0.45, -3.05, -0.25), por, mat)
	end
	-- Rumpf
	U.limb(m, root, "Waist", V(1.1, 1.0, 0.75), C(0, 0.8, 0), por, mat, nil, { Ellipsoid = true })
	U.limb(m, root, "Chest", V(1.9, 1.9, 1.0), C(0, 2.0, 0), por, mat, nil, { Ellipsoid = true })
	-- Risse im Porzellan
	U.limb(m, root, "Crack", V(0.06, 1.3, 0.05), C(0.3, 2.1, -0.5) * A(0, 0, rad(25)), crack, "SmoothPlastic")
	U.limb(m, root, "Crack", V(0.05, 0.8, 0.05), C(0.55, 1.55, -0.45) * A(0, 0, rad(-30)), crack, "SmoothPlastic")
	U.limb(m, root, "Hole", V(0.45, 0.35, 0.1), C(-0.4, 2.4, -0.47), crack, "SmoothPlastic", nil, { Ellipsoid = true })
	-- Arme
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		local sh = V(side * 1.05, 2.6, 0)
		local el = V(side * 1.25, 1.2, -0.25)
		local wr = V(side * 1.1, 0.1, -0.9)
		U.limb(m, root, "Shoulder" .. s, V(0.55, 0.55, 0.55), C(sh), joint, mat, nil, { Ellipsoid = true })
		bone(m, root, "UpperArm" .. s, sh, el, 0.38, por, mat)
		U.limb(m, root, "Elbow" .. s, V(0.42, 0.42, 0.42), C(el), joint, mat, nil, { Ellipsoid = true })
		bone(m, root, "Forearm" .. s, el, wr, 0.33, por, mat)
		-- Hände greifen nach vorn
		U.limb(m, root, "Hand" .. s, V(0.3, 0.6, 0.45), C(wr + V(0, 0, -0.3)) * A(rad(-70), 0, 0), por, mat)
	end
	bone(m, root, "Neck", V(0, 2.9, 0), V(0, 3.5, 0), 0.35, joint, mat)
	-- Kopf: Ei-Form, kein Gesicht. Nur schwarze Löcher, Tränenspuren und ein rot gemaltes Lächeln.
	local tilt = rng and rad(rng:float(-25, 25)) or rad(14)
	local headCF = C(0, 4.15, 0) * A(0, 0, tilt)
	local head = U.limb(m, root, "Head", V(1.25, 1.65, 1.35), headCF, por, mat, nil, { Ellipsoid = true })
	head:SetAttribute("PuppeHead", true)
	for side = -1, 1, 2 do
		U.limb(m, root, "Eye", V(0.3, 0.22, 0.1), headCF * C(side * 0.26, 0.15, -0.6), crack, "SmoothPlastic", nil, { Ellipsoid = true })
		U.limb(m, root, "Tear", V(0.05, 0.6, 0.05), headCF * C(side * 0.26, -0.22, -0.62), crack, "SmoothPlastic")
	end
	U.limb(m, root, "Smile", V(0.7, 0.06, 0.05), headCF * C(0, -0.42, -0.64), Color3.fromRGB(150, 12, 14), "SmoothPlastic")
	U.limb(m, root, "SmileL", V(0.2, 0.06, 0.05), headCF * C(-0.42, -0.36, -0.6) * A(0, 0, rad(-35)), Color3.fromRGB(150, 12, 14), "SmoothPlastic")
	U.limb(m, root, "SmileR", V(0.2, 0.06, 0.05), headCF * C(0.42, -0.36, -0.6) * A(0, 0, rad(35)), Color3.fromRGB(150, 12, 14), "SmoothPlastic")
	U.limb(m, root, "HeadCrack", V(0.05, 0.9, 0.05), headCF * C(0.35, 0.45, -0.5) * A(0, 0, rad(-20)), crack, "SmoothPlastic")
	return m
end

---------------------------------------------------------------------------
-- DER LAUSCHER
---------------------------------------------------------------------------
function Monsters.Lauscher(parent, cf)
	local m = U.model(parent, "DerLauscher")
	m:SetAttribute("Monster", "Lauscher")
	m:SetAttribute("Gait", 6)
	local root = newRoot(m, cf)
	local skin, flesh = MP.LauscherSkin, MP.LauscherFlesh
	local mat = "SmoothPlastic"

	-- Körper: lang und flach, wie ein gehäuteter Hund
	U.limb(m, root, "Body", V(2.6, 1.6, 5.5), C(0, 0.6, 0.4) * A(rad(6), 0, 0), skin, mat, { axis = "X", amp = 0.04, phase = 0, speed = 2 }, { Ellipsoid = true, Reflectance = 0.12 })
	U.limb(m, root, "Hump", V(2.0, 1.4, 2.6), C(0, 1.3, 1.2), skin, mat, nil, { Ellipsoid = true, Reflectance = 0.12 })
	-- Rückenstacheln
	for i = 0, 6 do
		U.limb(m, root, "Spine", V(0.25, 0.9 - i * 0.07, 0.25), C(0, 1.55 + math.sin(i) * 0.1, -1.8 + i * 0.75) * A(rad(-25), 0, 0), Palette.Bone, mat)
	end
	-- Rippen, offen
	for i = 0, 3 do
		for side = -1, 1, 2 do
			U.limb(m, root, "Rib", V(0.12, 1.1, 0.12), C(side * 1.2, 0.3, -0.6 + i * 0.6) * A(0, 0, rad(side * 25)), Palette.Bone, mat)
		end
	end
	U.limb(m, root, "Wound", V(1.6, 0.9, 1.8), C(0, 0.1, 0) * A(0, 0, 0), flesh, mat, nil, { Ellipsoid = true })

	-- Vier lange Spinnenbeine (Knie ragen über den Körper hinaus)
	local legs = {
		{ "FL", V(-1.0, 0.6, -1.8), V(-3.4, 2.9, -2.6), V(-3.9, -2.4, -3.6), 0 },
		{ "FR", V(1.0, 0.6, -1.8), V(3.4, 2.9, -2.6), V(3.9, -2.4, -3.6), math.pi },
		{ "BL", V(-1.0, 0.6, 2.2), V(-3.2, 2.6, 3.0), V(-3.6, -2.4, 4.0), math.pi },
		{ "BR", V(1.0, 0.6, 2.2), V(3.2, 2.6, 3.0), V(3.6, -2.4, 4.0), 0 },
	}
	for _, l in ipairs(legs) do
		local swing = { axis = "X", amp = 0.35, phase = l[5] }
		bone(m, root, "Leg" .. l[1], l[2], l[3], 0.42, skin, mat, swing)
		U.limb(m, root, "Knee" .. l[1], V(0.6, 0.6, 0.6), C(l[3]), skin, mat, swing, { Ellipsoid = true })
		bone(m, root, "Shin" .. l[1], l[3], l[4], 0.3, skin, mat, swing)
		-- Krallen
		for k = -1, 1 do
			bone(m, root, "Claw" .. l[1], l[4], l[4] + V(k * 0.3, -0.05, -0.7), 0.1, Palette.Bone, mat, swing)
		end
	end

	-- Kopf: nur ein senkrecht gespaltenes Maul, keine Augen
	local headCF = C(0, 0.9, -3.6) * A(rad(10), 0, 0)
	bone(m, root, "Neck", V(0, 0.8, -2.3), V(0, 0.9, -3.2), 0.9, skin, mat)
	for side = -1, 1, 2 do
		-- zwei Kieferhälften, leicht geöffnet
		local jaw = headCF * A(0, rad(side * 14), 0) * C(side * 0.45, 0, -0.5)
		U.limb(m, root, "Jaw" .. (side < 0 and "L" or "R"), V(0.75, 1.7, 2.6), jaw, skin, mat, { axis = "Y", amp = 0.18, phase = 0, speed = 1.7 }, { Ellipsoid = true, Reflectance = 0.12 })
		-- Zahnreihe an der Innenkante
		for t = 0, 6 do
			U.limb(m, root, "Tooth", V(0.25, 0.12, 0.12), jaw * C(-side * 0.33, 0.65 - t * 0.22, -0.9 + t * 0.12), MP.Teeth, mat)
		end
	end
	U.limb(m, root, "Throat", V(0.6, 1.4, 1.6), headCF * C(0, 0, -0.2), MP.Gums, mat, nil, { Ellipsoid = true })
	-- Hörlöcher auf dem Schädel
	for i = 1, 5 do
		U.limb(m, root, "EarHole", V(0.22, 0.12, 0.22), C((i % 2 == 0 and 0.4 or -0.4), 1.75, -2.6 + i * 0.35), MP.FlackernCore, mat, nil, { Ellipsoid = true })
	end
	return m
end

---------------------------------------------------------------------------
-- DAS FLACKERN
---------------------------------------------------------------------------
function Monsters.Flackern(parent, cf, rng)
	local m = U.model(parent, "DasFlackern")
	m:SetAttribute("Monster", "Flackern")
	m:SetAttribute("Gait", 0)
	local root = newRoot(m, cf, V(1, 1, 1))
	local core = U.limb(m, root, "Core", V(6, 6, 6), C(), MP.FlackernCore, "SmoothPlastic", { axis = "Y", amp = 0.6, phase = 0, speed = 3 }, { Shape = "Ball" })
	U.limb(m, root, "Shell", V(8.5, 8.5, 8.5), C(), MP.FlackernCore, "Glass", { axis = "Z", amp = 0.4, phase = 1, speed = 2 }, { Shape = "Ball", Transparency = 0.55 })
	-- Ranken aus Schatten
	for i = 1, 8 do
		local a = rad(i * 45)
		local dir = V(math.cos(a), math.sin(a * 1.7) * 0.4, math.sin(a))
		bone(m, root, "Tendril", dir * 2.5, dir * 6.5 + V(0, -1.5, 2.5), 0.5, MP.FlackernCore, "SmoothPlastic", { axis = "X", amp = 0.5, phase = i, speed = 3 })
	end
	-- viele Augenpaare auf der Oberfläche
	rng = rng or U.rng(666)
	for _ = 1, 9 do
		local yaw = rad(rng:float(-70, 70))
		local pitch = rad(rng:float(-40, 40))
		local face = A(0, yaw, 0) * A(pitch, 0, 0) * C(0, 0, -3.05)
		for side = -1, 1, 2 do
			U.limb(m, root, "Eye", V(0.45, 0.25, 0.1), face * C(side * 0.35, 0, 0), MP.EyeWhite, "Neon", nil, { Ellipsoid = true })
			U.limb(m, root, "Pupil", V(0.1, 0.12, 0.05), face * C(side * 0.35, 0, -0.06), MP.FlackernCore, "SmoothPlastic")
		end
	end
	-- Maul
	U.limb(m, root, "Maw", V(2.6, 1.2, 0.2), C(0, -0.8, -3.0), Color3.fromRGB(170, 10, 10), "Neon", nil, { Ellipsoid = true })
	for i = -4, 4 do
		U.limb(m, root, "Fang", V(0.12, 0.5, 0.1), C(i * 0.28, -0.35, -3.1) * A(0, 0, rad(180)), MP.Teeth, "SmoothPlastic")
	end
	U.pointLight(core, Color3.fromRGB(255, 30, 20), 2.5, 24, false)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(10, 6, 8))
	smoke.Size = NumberSequence.new(5, 12)
	smoke.Transparency = NumberSequence.new(0.2, 1)
	smoke.Lifetime = NumberRange.new(0.8, 1.6)
	smoke.Rate = 60
	smoke.Speed = NumberRange.new(2, 6)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.LightEmission = 0
	smoke.Parent = core
	return m
end

return Monsters
