--!nocheck
-- Baut Lobby, Etagen und Monster mit dem ECHTEN Spielcode (src/shared/Build)
-- und exportiert sie als JSON-Szenen für den Blender-Renderer.
--
--   lune run tools/lune/preview.luau [Ausgabeordner]
--
-- Nebenbei ist das ein Test: jeder Fehler in den Bau-Modulen fällt hier auf.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Loader = require("./loader")
local roblox = Loader.roblox

local V = roblox.Vector3.new
local C = roblox.CFrame.new
local A = roblox.CFrame.Angles
local rad = math.rad

local outDir = process.args[1] or "build/preview"
fs.writeDir(outDir)

local Config = Loader.require("src/shared/Config")
local Lobby = Loader.require("src/shared/Build/Lobby")
local Floor = Loader.require("src/shared/Build/Floor")
local Monsters = Loader.require("src/shared/Build/Monsters")
local Elevator = Loader.require("src/shared/Build/Elevator")
local U = Loader.require("src/shared/Build/Util")
local Anim = Loader.require("src/client/MonsterAnimator")

-- Gelenk-Pose auf die Teile anwenden (wie Roblox es im Spiel macht)
local function poseModel(model, phase, w, t)
	local transforms = {}
	Anim.write = function(j, cf)
		transforms[j] = cf
	end
	local welds = {}
	for _, d in model:GetDescendants() do
		if d:IsA("WeldConstraint") and d.Part0 and d.Part1 then
			welds[d.Part1] = { d.Part0, d.Part0.CFrame:ToObjectSpace(d.Part1.CFrame) }
		end
	end
	Anim.pose(model, phase, w, t)
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Part1] = d
		end
	end
	local done = {}
	local function resolve(part)
		if done[part] then
			return
		end
		done[part] = true
		local m = motors[part]
		if m then
			resolve(m.Part0)
			part.CFrame = m.Part0.CFrame * m.C0 * (transforms[m] or roblox.CFrame.new()) * m.C1:Inverse()
		elseif welds[part] then
			resolve(welds[part][1])
			part.CFrame = welds[part][1].CFrame * welds[part][2]
		end
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			resolve(d)
		end
	end
end

---------------------------------------------------------------------------
-- Export
---------------------------------------------------------------------------
local function color(c)
	return { c.R, c.G, c.B }
end

local function exportParts(roots)
	local parts = {}
	local function visit(inst)
		if inst:IsA("BasePart") then
			local cf = inst.CFrame
			local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
			local entry = {
				n = inst.Name,
				sh = inst:IsA("Part") and inst.Shape.Name or "Block",
				sz = { inst.Size.X, inst.Size.Y, inst.Size.Z },
				p = { x, y, z },
				r = { r00, r01, r02, r10, r11, r12, r20, r21, r22 },
				c = color(inst.Color),
				m = inst.Material.Name,
				t = inst.Transparency,
				rf = inst.Reflectance,
			}
			for _, ch in inst:GetChildren() do
				if ch:IsA("SpecialMesh") and ch.MeshType == roblox.Enum.MeshType.Sphere then
					entry.mesh = "Sphere"
				elseif ch:IsA("PointLight") or ch:IsA("SpotLight") then
					entry.lights = entry.lights or {}
					table.insert(entry.lights, {
						k = ch.ClassName,
						b = ch.Brightness,
						rg = ch.Range,
						c = color(ch.Color),
						a = ch:IsA("SpotLight") and ch.Angle or nil,
						f = ch:IsA("SpotLight") and ch.Face.Name or nil,
						sh = ch.Shadows,
					})
				elseif ch:IsA("SurfaceGui") then
					local label = ch:FindFirstChildOfClass("TextLabel")
					if label then
						entry.gui = {
							face = ch.Face.Name,
							text = label.Text,
							c = color(label.TextColor3),
							li = ch.LightInfluence,
						}
					end
				end
			end
			-- Flackernde Lampen in der Vorschau teilweise "aus" zeigen
			table.insert(parts, entry)
		end
		for _, ch in inst:GetChildren() do
			visit(ch)
		end
	end
	for _, r in roots do
		visit(r)
	end
	return parts
end

local function writeScene(name, roots, scene)
	scene.parts = exportParts(roots)
	fs.writeFile(outDir .. "/" .. name .. ".json", serde.encode("json", scene))
	print(string.format("Szene %-18s %5d Teile", name, #scene.parts))
end

local function cam(pos, target, fov)
	return { pos = { pos.X, pos.Y, pos.Z }, target = { target.X, target.Y, target.Z }, fov = fov or 70 }
end

---------------------------------------------------------------------------
-- Platzhalter-Spielfiguren (nur für die Bilder, nicht im Spiel)
---------------------------------------------------------------------------
local shirtColors = {
	roblox.Color3.fromRGB(40, 70, 140),
	roblox.Color3.fromRGB(150, 40, 40),
	roblox.Color3.fromRGB(50, 110, 60),
	roblox.Color3.fromRGB(200, 160, 40),
	roblox.Color3.fromRGB(110, 60, 140),
	roblox.Color3.fromRGB(60, 60, 64),
}
local function dummy(parent, cf, k, flashlight)
	local m = U.model(parent, "Spieler" .. k)
	local skin = roblox.Color3.fromRGB(234, 184, 146)
	local shirt = shirtColors[(k - 1) % #shirtColors + 1]
	local pants = roblox.Color3.fromRGB(30, 34, 46)
	U.part(m, "Torso", V(2, 2, 1), cf * C(0, 4, 0), shirt, "SmoothPlastic")
	U.part(m, "Head", V(1.2, 1.2, 1.2), cf * C(0, 5.6, 0), skin, "SmoothPlastic")
	U.part(m, "LegL", V(1, 2, 1), cf * C(-0.5, 2, 0), pants, "SmoothPlastic")
	U.part(m, "LegR", V(1, 2, 1), cf * C(0.5, 2, 0), pants, "SmoothPlastic")
	U.part(m, "ArmL", V(1, 2, 1), cf * C(-1.5, 4, 0), skin, "SmoothPlastic")
	local arm = U.part(m, "ArmR", V(1, 2, 1), cf * C(1.5, 4.6, -0.6) * A(rad(80), 0, 0), skin, "SmoothPlastic")
	if flashlight then
		local lamp = U.part(m, "Flashlight", V(0.35, 0.35, 1.2), arm.CFrame * C(0, -1.1, 0) * A(rad(-90), 0, 0), roblox.Color3.fromRGB(30, 30, 30), "Metal")
		U.spotLight(lamp, roblox.Color3.fromRGB(255, 244, 220), 3, 45, 45, roblox.Enum.NormalId.Front)
	end
	return m
end

---------------------------------------------------------------------------
-- Szenen
---------------------------------------------------------------------------
local game = roblox.Instance.new("DataModel")
local ws = game:GetService("Workspace")

-- 1) Lobby
do
	local holder = U.model(ws, "LobbyScene")
	local lobby = Lobby.build(holder, 1931)
	-- Gruppe vor Aufzug B, zwei schon drin
	local pts = {
		{ V(12, 0, -28), 200 },
		{ V(18, 0, -30), 170 },
		{ V(15, 0, -24), 185 },
		{ V(20, 0, -22), 160 },
		{ V(14, 0, -45), 0 },
		{ V(19, 0, -46), 20 },
	}
	for k, p in pts do
		dummy(holder, C(p[1]) * A(0, rad(p[2]), 0), k, k <= 2)
	end
	writeScene("lobby", { holder }, {
		title = "Lobby – Hotel Morgenrot",
		camera = cam(V(-14, 9, 30), V(10, 7, -36), 72),
		ambient = 0.012,
		exposure = 0.4,
	})
	writeScene("lobby_spawn", { holder }, {
		title = "Erster Blick nach dem Spawnen",
		camera = cam(V(0, 8.5, 27), V(0, 5.5, -20), 70),
		ambient = 0.012,
		exposure = 0.4,
	})
	writeScene("lobby_elevators", { holder }, {
		title = "Die Aufzüge",
		camera = cam(V(4, 6.5, -10), V(16, 6, -44), 62),
		ambient = 0.01,
		exposure = 0.5,
	})
	holder:Destroy()
	local _ = lobby
end

-- Hilfsfunktion: langer gerader Gang in einer Etage suchen
local function longestStraight(layout)
	local best, bestDir = nil, nil
	for _, cell in layout.cells do
		for _, dn in { "N", "E", "S", "W" } do
			local run = { cell }
			local c = cell
			while c.links[dn] do
				local n = Floor.neighbor(layout, c, dn)
				if not n then
					break
				end
				table.insert(run, n)
				c = n
			end
			if not best or #run > #best then
				best, bestDir = run, dn
			end
		end
	end
	return best, bestDir
end

local function floorScene(fi, seed, monsterKind, name, title, opts)
	opts = opts or {}
	local holder = U.model(ws, "FloorScene")
	local origin = Config.RunOrigin
	local layout = Floor.generate(fi, seed, origin)
	local floorModel = Floor.build(holder, layout)
	if opts.openDoors then
		-- Türen offen (entfernt), damit der Blick bis zum Monster frei ist
		local doors = floorModel:FindFirstChild("Türen")
		if doors then
			doors:Destroy()
		end
	end
	Elevator.build(holder, C(origin), "Aufzug", { Label = Config.Floors[fi].Id })
	local run, dn = longestStraight(layout)
	local first = Floor.center(layout, run[1])
	local last = Floor.center(layout, run[#run])
	local dir = Floor.DIRS[dn].v
	local back = run[1].links[Floor.DIRS[dn].opp] and 6 or 1.5
	local camPos = first + V(0, 5.6, 0) - dir * back
	local runLen = (last - first).Magnitude
	local dist = (opts.monsterAt == "near") and math.min(opts.monsterDist or 26, runLen) or math.min(opts.monsterDist or 48, runLen)
	local mPos = first + dir * dist
	local yaw = math.atan2(dir.X, dir.Z) -- Monster schaut zur Kamera
	local hip = (Config.Monsters[monsterKind] and Config.Monsters[monsterKind].HipHeight) or 5
	local mcf = C(mPos.X, origin.Y + hip, mPos.Z) * A(0, yaw, 0)
	if monsterKind == "Flackern" then
		mcf = C(mPos.X, origin.Y + 6.5, mPos.Z) * A(0, yaw, 0)
	end
	Monsters[monsterKind](holder, mcf, U.rng(seed))
	-- Taschenlampe der Kamera
	local lamp = U.part(holder, "CamLamp", V(0.2, 0.2, 0.2), C(camPos + V(0.8, -0.8, 0)) * A(0, math.atan2(-dir.X, -dir.Z), 0) * A(rad(-2), 0, 0), roblox.Color3.fromRGB(0, 0, 0), "SmoothPlastic", { Transparency = 1 })
	if opts.flashlight ~= false then
		U.spotLight(lamp, roblox.Color3.fromRGB(255, 240, 215), 3.2, 60, 42, roblox.Enum.NormalId.Front)
	end
	local target = mPos + V(0, hip * 0.9, 0)
	writeScene(name, { holder }, {
		title = title,
		camera = cam(camPos, target, opts.fov or 70),
		ambient = opts.ambient or 0.004,
		exposure = opts.exposure or 0.8,
		redTint = opts.redTint,
	})
	holder:Destroy()
	return layout
end

floorScene(1, 4101, "Bleiche", "floor1_bleiche", "B1 · Hotelkeller – Der Bleiche", { monsterAt = "far", exposure = 0.9 })
floorScene(1, 4101, "Bleiche", "bleiche_close", "Der Bleiche – aus der Nähe", { monsterAt = "near", monsterDist = 9, exposure = 0.9 })
floorScene(2, 4207, "Flackern", "floor2_flackern", "B2 · Wäscherei – Das Flackern", { monsterAt = "far", flashlight = true, exposure = 0.9 })
floorScene(3, 4301, "Puppe", "floor3_puppe", "B3 · Krankenstation – Die Puppe", { monsterAt = "near", monsterDist = 18, openDoors = true, exposure = 0.9 })
floorScene(4, 4409, "Lauscher", "floor4_lauscher", "B4 · Der Schlund – Der Lauscher", { monsterAt = "near", exposure = 1.0 })

-- Draufsicht einer kompletten Etage (ohne Decke)
do
	local holder = U.model(ws, "MapScene")
	local origin = Config.RunOrigin
	local layout = Floor.generate(1, 4101, origin)
	local model = Floor.build(holder, layout)
	Elevator.build(holder, C(origin), "Aufzug", { Label = "B1" })
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Ceiling") then
			d:Destroy()
		end
	end
	for _, d in holder:GetDescendants() do
		if d:IsA("BasePart") and (d.Name == "Ceiling" or d.Name == "ShaftBack" or d.Name == "ShaftL" or d.Name == "ShaftR" or d.Name == "Cable") then
			d:Destroy()
		end
	end
	local mid = Floor.center(layout, layout.cells[math.floor(#layout.cells / 2) + 1])
	writeScene("map_b1", { holder }, {
		title = "Generierte Etage B1 (Draufsicht)",
		camera = { pos = { mid.X, origin.Y + 260, mid.Z + 1 }, target = { mid.X, origin.Y, mid.Z }, fov = 40, ortho = 190 },
		ambient = 0.08,
		exposure = 1.2,
		topLight = true,
	})
	holder:Destroy()
end

-- Monster-Aufstellung
do
	local holder = U.model(ws, "LineupScene")
	U.part(holder, "Ground", V(80, 1, 40), C(0, -0.5, 0), roblox.Color3.fromRGB(24, 22, 22), "Concrete")
	U.part(holder, "BackWall", V(80, 30, 1), C(0, 15, 12), roblox.Color3.fromRGB(30, 22, 22), "Concrete")
	Monsters.Bleiche(holder, C(-15, Config.Monsters.Bleiche.HipHeight, 0) * A(0, rad(15), 0))
	Monsters.Puppe(holder, C(-3, Config.Monsters.Puppe.HipHeight, -1) * A(0, rad(-5), 0), U.rng(7))
	Monsters.Lauscher(holder, C(8, Config.Monsters.Lauscher.HipHeight, -1) * A(0, rad(-25), 0))
	Monsters.Flackern(holder, C(21, 7, 2) * A(0, rad(-20), 0), U.rng(9))
	for k, x in { -15, -3, 8, 21 } do
		local spot = U.part(holder, "Spot" .. k, V(0.5, 0.5, 0.5), C(x, 20, -12) * A(rad(-130), 0, 0), roblox.Color3.fromRGB(0, 0, 0), "SmoothPlastic", { Transparency = 1 })
		U.spotLight(spot, roblox.Color3.fromRGB(255, 225, 200), 4, 40, 34, roblox.Enum.NormalId.Front)
	end
	local rim = U.part(holder, "Rim", V(0.5, 0.5, 0.5), C(0, 8, 10), roblox.Color3.fromRGB(0, 0, 0), "SmoothPlastic", { Transparency = 1 })
	U.pointLight(rim, roblox.Color3.fromRGB(200, 30, 30), 3, 40, false)
	writeScene("monsters", { holder }, {
		title = "Die Monster",
		camera = cam(V(3, 7, -34), V(3, 5, 0), 55),
		ambient = 0.004,
		exposure = 0.7,
	})
	holder:Destroy()
end

-- Lauf-Posen (Skelett-Animation)
do
	local holder = U.model(ws, "WalkScene")
	U.part(holder, "Ground", V(80, 1, 40), C(0, -0.5, 0), roblox.Color3.fromRGB(24, 22, 22), "Concrete")
	U.part(holder, "BackWall", V(80, 30, 1), C(0, 15, 12), roblox.Color3.fromRGB(30, 22, 22), "Concrete")
	local b1 = Monsters.Bleiche(holder, C(-13, Config.Monsters.Bleiche.HipHeight, 0) * A(0, rad(70), 0))
	poseModel(b1, 0.3, 1, 1.0)
	local b2 = Monsters.Bleiche(holder, C(-3, Config.Monsters.Bleiche.HipHeight, 2) * A(0, rad(-20), 0))
	poseModel(b2, 2.0, 1, 2.0)
	local l1 = Monsters.Lauscher(holder, C(10, Config.Monsters.Lauscher.HipHeight, -1) * A(0, rad(-40), 0))
	poseModel(l1, 0.2, 1, 0.5)
	for k, x in { -13, -3, 10 } do
		local spot = U.part(holder, "Spot" .. k, V(0.5, 0.5, 0.5), C(x, 20, -12) * A(rad(-130), 0, 0), roblox.Color3.fromRGB(0, 0, 0), "SmoothPlastic", { Transparency = 1 })
		U.spotLight(spot, roblox.Color3.fromRGB(255, 225, 200), 4, 40, 34, roblox.Enum.NormalId.Front)
	end
	writeScene("monsters_walk", { holder }, {
		title = "Laufanimation",
		camera = cam(V(-1, 7, -30), V(-1, 4.5, 0), 55),
		ambient = 0.006,
		exposure = 0.75,
	})
	holder:Destroy()
end

print("Fertig.")
