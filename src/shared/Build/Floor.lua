-- Prozeduraler Etagen-Generator.
--
-- Eine Etage ist ein Raster aus Zellen (Config.CellSize Studs). Jede Zelle ist
-- ein RAUM (volle Fläche, Möbel) oder ein GANG (enger Kreuzgang, 10 Studs breit).
-- Ein zufälliger Spannbaum + ein paar Extra-Verbindungen ergibt ein Labyrinth
-- mit Schleifen, damit man vor Monstern im Kreis fliehen kann.
--
-- Rasterkoordinaten: i nach +X, j nach -Z (weg vom Aufzug).
-- Der Aufzug steht im Ursprung, Türen zeigen nach -Z; Zelle (ex, 0) liegt davor.

local Config = require(script.Parent.Parent.Config)
local Palette = require(script.Parent.Parent.Palette)
local Notes = require(script.Parent.Parent.Notes)
local U = require(script.Parent.Util)
local Props = require(script.Parent.Props)

local Floor = {}

local V = Vector3.new
local C = CFrame.new
local rad = math.rad

local CS = Config.CellSize
local WH = Config.WallHeight
local T = Config.WallThickness
local HW = Config.HallWidth
local DH = Config.DoorHeight
local ELEV_OFFSET = Config.CabSize / 2 + 1

local DIRS = {
	N = { di = 0, dj = 1, v = V(0, 0, -1), opp = "S" },
	S = { di = 0, dj = -1, v = V(0, 0, 1), opp = "N" },
	E = { di = 1, dj = 0, v = V(1, 0, 0), opp = "W" },
	W = { di = -1, dj = 0, v = V(-1, 0, 0), opp = "E" },
}
local DIR_ORDER = { "N", "E", "S", "W" }
Floor.DIRS = DIRS

local WRITINGS = {
	"ER SIEHT DICH",
	"NICHT RENNEN",
	"SCHAU SIE AN",
	"WIR SIND NOCH HIER",
	"HÖR AUF ZU ATMEN",
	"ES GIBT KEIN UNTEN",
	"VERSTECK DICH",
	"SECHS. IMMER SECHS.",
	"DREH DICH NICHT UM",
}

---------------------------------------------------------------------------
-- LAYOUT (reine Daten)
---------------------------------------------------------------------------

local function cellId(layout, i, j)
	if i < 0 or j < 0 or i >= layout.W or j >= layout.H then
		return nil
	end
	return j * layout.W + i + 1
end
Floor.cellId = cellId

function Floor.center(layout, cell)
	local o = layout.origin
	return V(o.X + (cell.i - layout.ex) * CS, o.Y, o.Z - (ELEV_OFFSET + CS / 2 + cell.j * CS))
end

function Floor.cellAt(layout, pos)
	local o = layout.origin
	local i = math.floor((pos.X - o.X) / CS + 0.5) + layout.ex
	local j = math.floor((-(pos.Z - o.Z) - ELEV_OFFSET - CS / 2) / CS + 0.5)
	local id = cellId(layout, i, j)
	return id and layout.cells[id] or nil
end

function Floor.neighbor(layout, cell, dirName)
	local d = DIRS[dirName]
	local id = cellId(layout, cell.i + d.di, cell.j + d.dj)
	return id and layout.cells[id] or nil
end

function Floor.linkedNeighbors(layout, cell)
	local out = {}
	for _, dn in ipairs(DIR_ORDER) do
		if cell.links[dn] then
			local n = Floor.neighbor(layout, cell, dn)
			if n then
				table.insert(out, n)
			end
		end
	end
	return out
end

-- Breitensuche: Distanzen und Vorgänger ab einer Zelle
function Floor.bfs(layout, start)
	local dist, prev = { [start.id] = 0 }, {}
	local queue, head = { start }, 1
	while head <= #queue do
		local c = queue[head]
		head += 1
		for _, n in ipairs(Floor.linkedNeighbors(layout, c)) do
			if dist[n.id] == nil then
				dist[n.id] = dist[c.id] + 1
				prev[n.id] = c
				table.insert(queue, n)
			end
		end
	end
	return dist, prev
end

-- Zellen-Pfad von a nach b (inklusive beider)
function Floor.path(layout, a, b)
	if a == b then
		return { a }
	end
	local _, prev = Floor.bfs(layout, a)
	if not prev[b.id] then
		return nil
	end
	local out = { b }
	local c = b
	while prev[c.id] do
		c = prev[c.id]
		table.insert(out, 1, c)
	end
	return out
end

-- Wegpunkte (Zellmitte -> Durchgang -> Zellmitte ...)
function Floor.waypoints(layout, cells)
	local pts = {}
	for k, c in ipairs(cells) do
		if k > 1 then
			local a = Floor.center(layout, cells[k - 1])
			local b = Floor.center(layout, c)
			table.insert(pts, (a + b) / 2)
		end
		table.insert(pts, Floor.center(layout, c))
	end
	return pts
end

function Floor.generate(floorIndex, seed, origin)
	local def = Config.Floors[floorIndex]
	local rng = U.rng(seed)
	local W = def.GridSize
	local H = def.GridSize
	local layout = {
		floorIndex = floorIndex,
		def = def,
		seed = seed,
		origin = origin,
		W = W,
		H = H,
		ex = math.floor(W / 2),
		cells = {},
	}
	for j = 0, H - 1 do
		for i = 0, W - 1 do
			local id = j * W + i + 1
			layout.cells[id] = { id = id, i = i, j = j, links = {}, kind = "Hall", items = {} }
		end
	end
	local start = layout.cells[cellId(layout, layout.ex, 0)]
	layout.start = start

	-- Spannbaum per Tiefensuche
	local visited = { [start.id] = true }
	local stack = { start }
	while #stack > 0 do
		local c = stack[#stack]
		local options = {}
		for _, dn in ipairs(DIR_ORDER) do
			local n = Floor.neighbor(layout, c, dn)
			if n and not visited[n.id] then
				table.insert(options, dn)
			end
		end
		if #options == 0 then
			table.remove(stack)
		else
			local dn = rng:pick(options)
			local n = Floor.neighbor(layout, c, dn)
			c.links[dn] = true
			n.links[DIRS[dn].opp] = true
			visited[n.id] = true
			table.insert(stack, n)
		end
	end
	-- Schleifen
	for _, c in ipairs(layout.cells) do
		for _, dn in ipairs({ "N", "E" }) do
			local n = Floor.neighbor(layout, c, dn)
			if n and not c.links[dn] and rng:chance(0.17) then
				c.links[dn] = true
				n.links[DIRS[dn].opp] = true
			end
		end
	end
	-- Raum oder Gang?
	for _, c in ipairs(layout.cells) do
		local degree = #Floor.linkedNeighbors(layout, c)
		local roomChance = degree == 1 and 0.7 or 0.42
		c.kind = rng:chance(roomChance) and "Room" or "Hall"
	end
	start.kind = "Elevator"
	start.links.S = true -- Öffnung zum Aufzug

	-- Distanz vom Aufzug
	local dist = Floor.bfs(layout, start)
	layout.dist = dist
	local maxD = 0
	for _, c in ipairs(layout.cells) do
		c.dist = dist[c.id] or 0
		maxD = math.max(maxD, c.dist)
	end
	layout.maxDist = maxD

	-- Sicherungen: bevorzugt in weit entfernten Räumen
	local candidates = {}
	for _, c in ipairs(layout.cells) do
		if c.kind ~= "Elevator" and c.dist >= 2 then
			table.insert(candidates, c)
		end
	end
	-- Gewichte vorher würfeln (eine Sortierfunktion darf nicht zufällig sein)
	local weight = {}
	for _, c in ipairs(candidates) do
		weight[c.id] = c.dist + (c.kind == "Room" and 2 or 0) + rng:float(0, 3)
	end
	table.sort(candidates, function(a, b)
		if weight[a.id] == weight[b.id] then
			return a.id < b.id
		end
		return weight[a.id] > weight[b.id]
	end)
	-- verteilt: keine zwei Sicherungen in derselben Zelle
	local fuseCells = {}
	for k = 1, math.min(def.Fuses, #candidates) do
		local c = candidates[k * 2 - 1] or candidates[k]
		table.insert(c.items, "Fuse")
		table.insert(fuseCells, c)
	end
	layout.fuseCells = fuseCells
	-- Zusatz-Aufgaben: Generator (weit weg, in einem Raum) und Ventile (verteilt)
	local function hasTask(name)
		return table.find(def.Tasks or {}, name) ~= nil
	end
	local free = {}
	for _, c in ipairs(candidates) do
		if #c.items == 0 then
			table.insert(free, c)
		end
	end
	if hasTask("Generator") then
		for _, c in ipairs(free) do
			if c.kind == "Room" and #c.items == 0 then
				table.insert(c.items, "Generator")
				layout.generatorCell = c
				break
			end
		end
	end
	if hasTask("Valves") then
		local pool = {}
		for _, c in ipairs(free) do
			if #c.items == 0 then
				table.insert(pool, c)
			end
		end
		rng:shuffle(pool)
		layout.valveCells = {}
		for k = 1, math.min(Config.ValveCount, #pool) do
			table.insert(pool[k].items, "Valve")
			table.insert(layout.valveCells, pool[k])
		end
	end
	-- Batterien und Notizen
	local rest = {}
	for _, c in ipairs(layout.cells) do
		if #c.items == 0 and c.kind ~= "Elevator" then
			table.insert(rest, c)
		end
	end
	rng:shuffle(rest)
	local nBatt = 2 + floorIndex
	for k = 1, math.min(nBatt, #rest) do
		table.insert(rest[k].items, "Battery")
	end
	for k = nBatt + 1, math.min(nBatt + 2, #rest) do
		table.insert(rest[k].items, "Note")
	end
	-- Notiz-IDs dieser Etage
	layout.noteIds = { ((floorIndex - 1) * 2) % #Notes + 1, ((floorIndex - 1) * 2 + 1) % #Notes + 1 }
	if floorIndex == #Config.Floors then
		layout.noteIds[2] = 9 -- "Notiz am Aufzug"
	end

	-- Monster-Startzellen: am weitesten weg
	local far = {}
	for _, c in ipairs(layout.cells) do
		table.insert(far, c)
	end
	table.sort(far, function(a, b)
		if a.dist == b.dist then
			return a.id < b.id
		end
		return a.dist > b.dist
	end)
	layout.monsterCells = { far[1], far[2], far[3] }
	return layout
end

---------------------------------------------------------------------------
-- BAU
---------------------------------------------------------------------------

-- Wandstück mit Sockel/Leiste (theme-abhängig)
local function wallSeg(folder, a, b, inward, y0, y1, th, floorY, deco)
	if (b - a).Magnitude < 0.05 then
		return
	end
	local wallMat = th.WallMaterial
	local w = U.wallBetween(folder, "Wall", a, b, floorY + y0, y1 - y0, T, th.Wall, wallMat)
	if deco and y0 == 0 then
		local off = inward * (T / 2 + 0.1)
		U.wallBetween(folder, "Wainscot", a + off, b + off, floorY, 4, 0.2, th.Wainscot, th.WallMaterial == "Fabric" and "Wood" or "SmoothPlastic").CanCollide = false
		local off2 = inward * (T / 2 + 0.22)
		U.wallBetween(folder, "Trim", a + off2, b + off2, floorY + 3.85, 0.35, 0.25, th.Trim, "Wood").CanCollide = false
	end
	return w
end

local function yawFor(dirVec)
	-- Ausrichtung, deren LookVector (-Z) in Richtung dirVec zeigt
	return math.atan2(-dirVec.X, -dirVec.Z)
end

local function faceCF(pos, dirVec)
	return C(pos) * CFrame.Angles(0, yawFor(dirVec), 0)
end

local function perpOf(d)
	return V(-d.Z, 0, d.X)
end

-- Doppeltür in einem Durchgang
local function buildDoor(parent, pos, d, floorY, th, rng)
	local m = U.model(parent, "Tür")
	m:SetAttribute("Interact", "Door")
	m:SetAttribute("Open", false)
	local cf = C(pos.X, floorY, pos.Z) * CFrame.Angles(0, yawFor(d), 0)
	local leafColor = th.WallMaterial == "Fabric" and Palette.WoodDark or Color3.fromRGB(110, 116, 110)
	local leafMat = th.WallMaterial == "Fabric" and "Wood" or "Metal"
	for side = -1, 1, 2 do
		local leaf = U.part(m, side < 0 and "LeafL" or "LeafR", V(HW / 2 - 0.1, DH - 0.2, 0.4), cf * C(side * HW / 4, (DH - 0.2) / 2, 0), leafColor, leafMat)
		leaf:SetAttribute("Side", side)
		-- Fenster und Griff hängen am Türblatt (der Server dreht alles zusammen)
		U.part(leaf, "Window", V(1.6, 2.2, 0.45), leaf.CFrame * C(0, 1.8, 0), Color3.fromRGB(16, 18, 20), "Glass", { Transparency = 0.25, CanCollide = false })
		U.part(leaf, "Handle", V(0.2, 0.9, 0.6), leaf.CFrame * C(-side * (HW / 4 - 0.6), -0.6, 0), Palette.Brass, "Metal", { CanCollide = false })
	end
	-- Rahmen
	U.part(m, "FrameTop", V(HW + 0.4, 0.5, T + 0.3), cf * C(0, DH + 0.05, 0), th.Trim, "Wood")
	local promptPart = U.part(m, "PromptPart", V(1, 1, 1), cf * C(0, 4.5, 0), Palette.Void, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
	U.prompt(promptPart, "Door", "Öffnen", "Tür", 0, 9)
	local _ = rng
	return m
end

local function themeCloset(theme)
	if theme == "Cellar" then
		return "Wardrobe"
	elseif theme == "Infirmary" then
		return "Cabinet"
	end
	return "Locker"
end

-- Möbel für einen Raum
local function decorateRoom(folder, cell, c, layout, rng, th, theme, floorY, hiding)
	local unlinked = {}
	for _, dn in ipairs(DIR_ORDER) do
		if not cell.links[dn] then
			table.insert(unlinked, dn)
		end
	end
	local corners = rng:shuffle({ { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } })
	local cornerIdx = 1
	local function nextCorner()
		local q = corners[cornerIdx]
		cornerIdx += 1
		return q
	end
	local function base(x, z)
		return V(c.X + x, floorY, c.Z + z)
	end
	-- Gegenstände zuerst in freie Ecken
	for _, item in ipairs(cell.items) do
		local q = nextCorner()
		if q and (item == "Generator" or item == "Valve") then
			local p = base(q[1] * 8.5, q[2] * 8.5)
			-- Maschinen stehen auf dem Boden und schauen zur Raummitte
			table.insert(layout.itemSpots, { kind = item, cf = faceCF(p, V(-q[1], 0, -q[2])), cell = cell })
		elseif q then
			local p = base(q[1] * 9.5, q[2] * 9.5)
			-- kleiner Sockel (Kiste / Tisch), damit es leuchtend auffällt
			U.part(folder, "Pedestal", V(2.4, 2.2, 2.4), C(p + V(0, 1.1, 0)) * CFrame.Angles(0, rad(rng:float(0, 90)), 0), theme == "Cellar" and Palette.WoodDark or Palette.SteelDark, theme == "Cellar" and "Wood" or "Metal")
			table.insert(layout.itemSpots, { kind = item, cf = C(p + V(0, 2.75, 0)) * CFrame.Angles(0, rad(rng:float(0, 180)), 0), cell = cell })
		end
	end

	-- Raumtyp
	local roomType
	if theme == "Cellar" then
		roomType = rng:pick({ "Guest", "Guest", "Storage", "Dining" })
	elseif theme == "Laundry" then
		roomType = rng:pick({ "Washers", "Washers", "Sheets", "Storage" })
	elseif theme == "Infirmary" then
		roomType = rng:pick({ "Ward", "Ward", "Morgue", "Storage" })
	else
		roomType = rng:pick({ "Nest", "Nest", "Storage" })
	end
	cell.roomType = roomType

	-- An unverbundenen Wänden: das große Möbelstück
	for k, dn in ipairs(unlinked) do
		local d = DIRS[dn].v
		local p = V(-d.Z, 0, d.X)
		local wallIn = c + d * (CS / 2 - T)
		if roomType == "Guest" and k == 1 then
			Props.hotelBed(folder, faceCF(wallIn - d * 3.7, -d), rng)
			local ns = wallIn - d * 1.1 + p * 4.0
			Props.nightstand(folder, faceCF(ns, -d), rng, rng:chance(0.35), th.Light)
		elseif (roomType == "Washers") and k <= 2 then
			for w = -1.5, 1.5 do
				local wp = wallIn - d * 1.6 + p * (w * 3.4)
				Props.washingMachine(folder, faceCF(wp, -d), rng)
			end
		elseif roomType == "Ward" and k <= 2 then
			for b = -1, 1, 2 do
				local bp = wallIn - d * 3.8 + p * (b * 4.6)
				Props.hospitalBed(folder, faceCF(bp, -d), rng)
				if rng:chance(0.6) then
					local ip = wallIn - d * 1.2 + p * (b * 7.6)
					Props.ivStand(folder, C(ip.X, floorY, ip.Z))
				end
			end
			if rng:chance(0.7) then
				local cp = wallIn - d * 3.8
				Props.curtain(folder, faceCF(cp, d), rng)
			end
		elseif roomType == "Storage" and k <= 2 then
			local sp = wallIn - d * 1.0
			Props.shelf(folder, faceCF(sp, -d), rng, theme)
		elseif roomType == "Sheets" and k == 1 then
			local lp = c + d * 8
			Props.sheetLine(folder, faceCF(lp, -d), rng, CS - 4)
		elseif roomType == "Morgue" and k <= 2 then
			for b = -1, 1, 2 do
				local gp = wallIn - d * 3.4 + p * (b * 5.5)
				Props.gurney(folder, faceCF(gp, -d), rng)
			end
		elseif roomType == "Nest" and k <= 2 then
			for b = -1, 1, 2 do
				local np = wallIn - d * 2.2 + p * (b * rng:float(3, 8))
				Props.cocoon(folder, C(np.X, floorY, np.Z), rng)
			end
		end
		-- Blutschrift an der Wand
		if rng:chance(0.18) then
			local wp = c + d * (CS / 2 - T - 0.06)
			Props.wallWriting(folder, faceCF(V(wp.X, floorY + 8.5, wp.Z), -d), rng:pick(WRITINGS), V(12, 2.6, 0.05))
		end
	end

	-- Ecken: Versteck + Kleinkram
	local placedCloset = false
	while true do
		local q = nextCorner()
		if not q then
			break
		end
		local roll = rng:next()
		if not placedCloset and roll < 0.75 then
			-- Schrank steht an der Wand (wählt die Z- oder X-Wand der Ecke)
			placedCloset = true
			local useZ = rng:chance(0.5)
			local d = useZ and V(0, 0, q[2]) or V(q[1], 0, 0)
			local along = useZ and V(q[1], 0, 0) or V(0, 0, q[2])
			local cp = c + d * (CS / 2 - T - 1.7) + along * 9.2
			local closet = Props.closet(folder, faceCF(cp, -d), themeCloset(theme), rng)
			table.insert(hiding, closet)
		elseif roll < 0.88 then
			local p = base(q[1] * 9.5, q[2] * 9.5)
			Props.crates(folder, C(p) * CFrame.Angles(0, rad(rng:float(0, 90)), 0), rng)
		elseif roll < 0.95 then
			local p = base(q[1] * 9.5, q[2] * 9.5)
			if theme == "Infirmary" then
				Props.wheelchair(folder, C(p) * CFrame.Angles(0, rad(rng:float(0, 360)), 0))
			elseif theme == "Laundry" then
				Props.laundryBasket(folder, C(p), rng)
			else
				Props.table(folder, C(p) * CFrame.Angles(0, rad(rng:float(0, 90)), 0), rng, theme)
			end
		end
	end

	-- Speisesaal: Tisch in der Mitte ist zu viel im Weg, daher kleine Tische an der Seite
	if roomType == "Dining" then
		for _, dn in ipairs(unlinked) do
			local d = DIRS[dn].v
			local tp = c + d * 8.5
			Props.table(folder, faceCF(tp, -d), rng, theme)
		end
	end

	-- Boden-Details
	if rng:chance(0.45) then
		Props.bloodPool(folder, C(base(rng:float(-6, 6), rng:float(-6, 6))), rng)
	end
	if rng:chance(0.3) then
		Props.papers(folder, C(base(rng:float(-5, 5), rng:float(-5, 5))), rng)
	end
end

-- Details für einen Gang
local function decorateHall(folder, cell, c, layout, rng, th, theme, floorY, hiding)
	local linked, capped = {}, {}
	for _, dn in ipairs(DIR_ORDER) do
		if cell.links[dn] then
			table.insert(linked, dn)
		else
			table.insert(capped, dn)
		end
	end
	-- Gegenstände in die Arme
	for k, item in ipairs(cell.items) do
		local dn = linked[((k - 1) % #linked) + 1]
		local d = DIRS[dn].v
		local p = perpOf(d)
		local pos = c + d * 8.5 + p * 3.3
		if item == "Valve" or item == "Generator" then
			local wallPos = c + d * 9 + p * (HW / 2 - 1.2)
			table.insert(layout.itemSpots, { kind = item, cf = faceCF(wallPos, -p), cell = cell })
		else
			U.part(folder, "Pedestal", V(2, 2.2, 2), C(pos + V(0, 1.1, 0)), Palette.WoodDark, "Wood")
			table.insert(layout.itemSpots, { kind = item, cf = C(pos + V(0, 2.75, 0)), cell = cell })
		end
	end
	-- Spind an einer Sackgasse
	if #capped > 0 and #linked <= 3 and rng:chance(0.55) then
		local dn = rng:pick(capped)
		local d = DIRS[dn].v
		local cp = c + d * (HW / 2 - 1.75)
		local closet = Props.closet(folder, faceCF(cp, -d), themeCloset(theme), rng)
		table.insert(hiding, closet)
	end
	-- Theme-Details entlang der Arme
	for _, dn in ipairs(linked) do
		local d = DIRS[dn].v
		local p = perpOf(d)
		if theme == "Cellar" then
			-- Läufer-Teppich
			local mid = c + d * (CS / 4)
			U.part(folder, "Runner", (math.abs(d.X) > 0.5) and V(CS / 2, 0.08, 4) or V(4, 0.08, CS / 2), C(mid.X, floorY + 0.04, mid.Z), Color3.fromRGB(80, 20, 26), "Carpet", { CanCollide = false })
			if rng:chance(0.35) then
				local side = rng:chance(0.5) and 1 or -1
				local wp = c + d * 9 + p * side * (HW / 2 - 0.05)
				Props.painting(folder, faceCF(V(wp.X, floorY + 7.5, wp.Z), -p * side), rng)
			end
		elseif theme == "Laundry" or theme == "Maw" then
			local side = rng:chance(0.5) and 1 or -1
			local a = c + d * (HW / 2) + p * side * (HW / 2 - 0.8) + V(0, WH - 1.2, 0)
			local b = c + d * (CS / 2) + p * side * (HW / 2 - 0.8) + V(0, WH - 1.2, 0)
			Props.pipe(folder, a, b, 0.45, theme == "Maw" and Color3.fromRGB(90, 30, 30) or Palette.Rust)
		elseif theme == "Infirmary" then
			for side = -1, 1, 2 do
				local a = c + d * (HW / 2) + p * side * (HW / 2 - 0.25) + V(0, 3.2, 0)
				local b = c + d * (CS / 2) + p * side * (HW / 2 - 0.25) + V(0, 3.2, 0)
				Props.pipe(folder, a, b, 0.15, Color3.fromRGB(180, 180, 170))
			end
			local mid = c + d * (CS / 4)
			U.part(folder, "GuideLine", (math.abs(d.X) > 0.5) and V(CS / 2, 0.06, 0.6) or V(0.6, 0.06, CS / 2), C(mid.X, floorY + 0.03, mid.Z), Color3.fromRGB(150, 40, 40), "SmoothPlastic", { CanCollide = false })
		end
		if theme == "Maw" and rng:chance(0.6) then
			-- pulsierende Adern an den Wänden
			local side = rng:chance(0.5) and 1 or -1
			local wp = c + d * rng:float(6, 12) + p * side * (HW / 2 - 0.05)
			U.part(folder, "Vein", V(0.3, rng:float(6, 11), 0.3), C(wp + V(0, floorY - wp.Y + 6, 0)) * CFrame.Angles(0, 0, rad(rng:float(-25, 25))), Color3.fromRGB(150, 20, 28), "Neon", { CanCollide = false, Transparency = 0.25 })
		end
	end
	if rng:chance(0.3) and #linked > 0 then
		local d = DIRS[rng:pick(linked)].v
		local m = c + d * 7
		Props.dragMark(folder, faceCF(m, d), rng, 12)
	end
	if rng:chance(0.3) then
		Props.bloodPool(folder, C(c + V(rng:float(-2, 2), 0, rng:float(-2, 2))), rng, 0.6)
	end
end

function Floor.build(parent, layout)
	local def = layout.def
	local theme = def.Theme
	local th = Palette.Themes[theme]
	local rng = U.rng(layout.seed * 7 + 3)
	local floorY = layout.origin.Y
	local root = U.model(parent, "Etage_" .. def.Id)
	root:SetAttribute("FloorId", def.Id)
	local structure = U.folder(root, "Struktur")
	local props = U.folder(root, "Deko")
	local lights = U.folder(root, "Licht")
	local doors = U.folder(root, "Türen")
	local hiding = {}
	layout.itemSpots = {}
	layout.hiding = hiding
	layout.model = root

	local brokenChance = 0.15 + layout.floorIndex * 0.06
	local flickerChance = 0.22

	for _, cell in ipairs(layout.cells) do
		local c = Floor.center(layout, cell)
		local isHall = cell.kind == "Hall"
		local cf = U.folder(structure, "Zelle_" .. cell.i .. "_" .. cell.j)
		-- Boden und Decke
		U.part(cf, "Floor", V(CS, 1, CS), C(c.X, floorY - 0.5, c.Z), isHall and th.HallFloor or th.Floor, isHall and th.HallFloorMaterial or th.FloorMaterial)
		U.part(cf, "Ceiling", V(CS, 1, CS), C(c.X, floorY + WH + 0.5, c.Z), th.Ceiling, "Concrete")

		for _, dn in ipairs(DIR_ORDER) do
			local d = DIRS[dn].v
			local p = perpOf(d)
			local linked = cell.links[dn] == true
			if not isHall then
				-- Raumwand
				local lineC = c + d * (CS / 2 - T / 2)
				local inward = -d
				if linked then
					local gap = (cell.kind == "Elevator" and dn == "S") and Config.CabSize or HW
					local topOfGap = (cell.kind == "Elevator" and dn == "S") and 13 or DH
					wallSeg(cf, lineC - p * (CS / 2), lineC - p * (gap / 2), inward, 0, WH, th, floorY, true)
					wallSeg(cf, lineC + p * (gap / 2), lineC + p * (CS / 2), inward, 0, WH, th, floorY, true)
					wallSeg(cf, lineC - p * (gap / 2), lineC + p * (gap / 2), inward, topOfGap, WH, th, floorY, false)
					-- Tür?
					local n = Floor.neighbor(layout, cell, dn)
					if n then
						-- zwischen zwei Räumen baut nur einer die Tür
						local otherRoom = n.kind ~= "Hall"
						local builder = (not otherRoom) or dn == "N" or dn == "E"
						if builder and rng:chance(0.45) then
							buildDoor(doors, lineC, d, floorY, th, rng)
						end
					end
				else
					wallSeg(cf, lineC - p * (CS / 2), lineC + p * (CS / 2), inward, 0, WH, th, floorY, true)
				end
			else
				-- Gang
				if linked then
					for side = -1, 1, 2 do
						local o = p * side * (HW / 2 + T / 2)
						wallSeg(cf, c + d * (HW / 2) + o, c + d * (CS / 2) + o, -p * side, 0, WH, th, floorY, true)
					end
				else
					local lineC = c + d * (HW / 2 + T / 2)
					wallSeg(cf, lineC - p * (HW / 2 + T), lineC + p * (HW / 2 + T), -d, 0, WH, th, floorY, true)
				end
			end
		end

		-- Licht
		local roll = rng:next()
		local state = roll < brokenChance and "Broken" or (roll < brokenChance + flickerChance and "Flicker" or "On")
		if cell.kind == "Elevator" then
			state = "Flicker"
		end
		Props.ceilingLamp(lights, C(c.X, floorY + WH, c.Z), th.Light, state, theme)

		-- Möbel
		if cell.kind == "Room" then
			decorateRoom(props, cell, c, layout, rng, th, theme, floorY, hiding)
		elseif cell.kind == "Hall" then
			decorateHall(props, cell, c, layout, rng, th, theme, floorY, hiding)
		else
			-- Aufzugsvorraum: Sicherungskasten neben der Öffnung + Schild
			local boxPos = V(c.X - 10.5, floorY + 5, c.Z + CS / 2 - T - 0.4)
			layout.fuseBox = Props.fuseBox(props, C(boxPos), def.Fuses)
			local signPos = V(c.X, floorY + 13.5, c.Z + CS / 2 - T - 0.08)
			local sign = U.part(props, "FloorSign", V(12, 1.0, 0.1), C(signPos), Color3.fromRGB(20, 16, 14), "SmoothPlastic", { CanCollide = false })
			U.sign(sign, Enum.NormalId.Front, def.Id .. " · " .. string.upper(def.Name), Palette.Brass, Enum.Font.Antique, { LightInfluence = 0.5 })
			Props.wallWriting(props, faceCF(V(c.X + 10, floorY + 8, c.Z + CS / 2 - T - 0.06), V(0, 0, -1)), layout.floorIndex == #Config.Floors and "LETZTE ETAGE" or rng:pick(WRITINGS), V(7, 2, 0.05))
			-- ein Versteck auch hier
			local cp = V(c.X + 9.2, floorY, c.Z - CS / 2 + T + 1.7)
			table.insert(hiding, Props.closet(props, faceCF(cp, V(0, 0, 1)), themeCloset(theme), rng))
		end
	end

	-- Gegenstände platzieren
	local items = U.folder(root, "Gegenstände")
	local noteK = 0
	for _, spot in ipairs(layout.itemSpots) do
		if spot.kind == "Fuse" then
			Props.fuse(items, spot.cf)
		elseif spot.kind == "Generator" then
			layout.generator = Props.generator(items, spot.cf)
		elseif spot.kind == "Valve" then
			Props.valve(items, spot.cf, layout.def.Theme)
		elseif spot.kind == "Battery" then
			Props.battery(items, spot.cf)
		elseif spot.kind == "Note" then
			noteK += 1
			Props.note(items, spot.cf * C(0, -0.25, 0), layout.noteIds[((noteK - 1) % #layout.noteIds) + 1])
		end
	end
	return root
end

return Floor
