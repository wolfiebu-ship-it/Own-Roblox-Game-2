-- ================================================================
-- ABWÄRTS – Hotel Morgenrot  ·  CLIENT-LocalScript
-- Version: 23.12. 16:10 #cdd9b5
-- Gehört nach:  StarterPlayer › StarterPlayerScripts  ›  LocalScript
-- Den GANZEN Text hineinkopieren (alten Inhalt vorher löschen).
-- ================================================================
local __BUILD = "23.12. 16:10 #cdd9b5"

-- Fehleranzeige auf dem Bildschirm (damit man Probleme ohne Output-Fenster sieht)
local __REPORT
do
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local side = RunService:IsServer() and "SERVER" or "CLIENT"
	local lines = {}
	local function guiFor(pg)
		local g = pg:FindFirstChild("AbwaertsStatus_" .. side)
		if not g then
			g = Instance.new("ScreenGui")
			g.Name = "AbwaertsStatus_" .. side
			g.ResetOnSpawn = false
			g.DisplayOrder = 1000
			g.IgnoreGuiInset = true
			local t = Instance.new("TextLabel")
			t.Name = "Text"
			t.BackgroundColor3 = Color3.new(0, 0, 0)
			t.BackgroundTransparency = 0.25
			t.TextColor3 = Color3.new(1, 1, 1)
			t.Font = Enum.Font.Code
			t.TextSize = 15
			t.TextWrapped = true
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.TextYAlignment = Enum.TextYAlignment.Top
			t.AutomaticSize = Enum.AutomaticSize.Y
			t.Size = UDim2.new(0.6, 0, 0, 20)
			t.Position = side == "SERVER" and UDim2.new(0.2, 0, 0, 60) or UDim2.new(0.2, 0, 0.55, 0)
			t.Parent = g
			g.Parent = pg
		end
		return g.Text
	end
	local function render()
		local text = table.concat(lines, "\n")
		local function apply(p)
			local pg = p:FindFirstChildOfClass("PlayerGui") or p:WaitForChild("PlayerGui", 10)
			if pg then
				local label = guiFor(pg)
				label.Text = text
				label.Visible = text:match("%S") ~= nil
				label.TextColor3 = (#lines > 1) and Color3.fromRGB(255, 90, 80) or Color3.fromRGB(140, 255, 150)
			end
		end
		if side == "SERVER" then
			for _, p in ipairs(Players:GetPlayers()) do task.spawn(apply, p) end
		else
			task.spawn(apply, Players.LocalPlayer)
		end
	end
	if side == "SERVER" then
		Players.PlayerAdded:Connect(function() task.wait(1) render() end)
	end
	__REPORT = function(msg, isError)
		if isError then
			warn("[ABWÄRTS " .. side .. "] " .. msg)
			if #lines < 6 then
				table.insert(lines, "FEHLER (" .. side .. "): " .. msg)
			end
		else
			lines[1] = msg
		end
		render()
	end
	lines[1] = "ABWÄRTS " .. side .. " startet ..."
	_G.__ABWAERTS_REPORT = __REPORT
	pcall(function()
		game:GetService("ScriptContext").Error:Connect(function(message, trace)
			__REPORT(tostring(message) .. "\n" .. tostring(trace):sub(1, 300), true)
		end)
	end)
	render()
end

-- Virtuelles Dateisystem: ersetzt ModuleScripts, damit alles in EIN Skript passt.
local __VFS
do
	local Node = {}
	local cache, loading = {}, {}
	local nodes = {}
	local function node(path)
		local key = table.concat(path, "/")
		if nodes[key] then return nodes[key] end
		local n = setmetatable({ __path = path, __children = {} }, Node)
		nodes[key] = n
		if #path > 1 then
			local pp = table.move(path, 1, #path - 1, 1, {})
			local parent = node(pp)
			parent.__children[path[#path]] = n
			rawset(n, "__parent", parent)
		end
		return n
	end
	Node.__index = function(self, k)
		if k == "Parent" then return rawget(self, "__parent") end
		if k == "Name" then return self.__path[#self.__path] end
		if k == "WaitForChild" or k == "FindFirstChild" then
			return function(_, name) return self.__children[name] end
		end
		local c = self.__children[k]
		if c == nil then error("Modul nicht gefunden: " .. table.concat(self.__path, "/") .. "/" .. tostring(k), 2) end
		return c
	end
	Node.__tostring = function(self) return table.concat(self.__path, ".") end
	local realRequire = require
	local function vrequire(target)
		if getmetatable(target) ~= Node then return realRequire(target) end
		local key = table.concat(target.__path, "/")
		if cache[key] ~= nil then return cache[key] end
		if loading[key] then error("Zirkuläres require: " .. key) end
		local fn = rawget(target, "__fn")
		if not fn then error("Kein Code für " .. key) end
		loading[key] = true
		local result = fn(target, vrequire)
		loading[key] = nil
		cache[key] = result == nil and true or result
		return result
	end
	__VFS = { node = node, require = vrequire, define = function(path, fn) rawset(node(path), "__fn", fn) end }
	__VFS.Shared = node({ "Shared" })
end

-- Passen Server- und Client-Code zusammen?
task.spawn(function()
	local RS = game:GetService("ReplicatedStorage")
	local t0 = os.clock()
	while RS:GetAttribute("AbwaertsBuild") == nil and os.clock() - t0 < 10 do
		task.wait(0.5)
	end
	local serverBuild = RS:GetAttribute("AbwaertsBuild")
	if serverBuild == nil then
		__REPORT("Der SERVER-Code läuft nicht! Öffne das Script in ServerScriptService: oben muss 'SERVER-Script' stehen. Den genauen Fehler siehst du unter Ansicht › Ausgabe (Output).", true)
	elseif serverBuild ~= __BUILD then
		__REPORT("Server-Code (Version " .. tostring(serverBuild) .. ") und Client-Code (Version " .. __BUILD .. ") passen nicht zusammen! Bitte BEIDE Skripte neu kopieren.", true)
	end
end)

-- ---------------- Shared/Build/Elevator ----------------
__VFS.define({"Shared", "Build", "Elevator"}, function(script, require)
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
end)

-- ---------------- Shared/Build/Floor ----------------
__VFS.define({"Shared", "Build", "Floor"}, function(script, require)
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
end)

-- ---------------- Shared/Build/Lobby ----------------
__VFS.define({"Shared", "Build", "Lobby"}, function(script, require)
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
end)

-- ---------------- Shared/Build/Monsters ----------------
__VFS.define({"Shared", "Build", "Monsters"}, function(script, require)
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

local BLOOD = Color3.fromRGB(110, 6, 10)
local BLOOD_DARK = Color3.fromRGB(60, 4, 6)

-- Teil fest an ein Körperteil schweißen (bewegt sich mit, z. B. Haare am Kopf)
local function attach(m, onto, name, size, worldCF, color, material, opts)
	opts = opts or {}
	opts.Anchored = false
	opts.CanCollide = false
	opts.Massless = true
	opts.CanQuery = false
	opts.CanTouch = false
	local maker = opts.Ellipsoid and U.ellipsoid or U.part
	opts.Ellipsoid = nil
	local p = maker(m, name, size, worldCF, color, material, opts)
	local w = Instance.new("WeldConstraint")
	w.Part0 = onto
	w.Part1 = p
	w.Parent = p
	return p
end

-- leuchtende Augen, die man im Dunkeln sieht
local function glow(part, color, range)
	local l = Instance.new("PointLight")
	l.Name = "EyeGlow"
	l.Color = color
	l.Brightness = 2.2
	l.Range = range or 7
	l.Shadows = false
	l.Parent = part
	return l
end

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

-- ===== Skelett =====
-- Jedes Teil hängt mit einem Gelenk (Motor6D) an seinem Eltern-Teil.
-- Der Drehpunkt liegt genau im Gelenk (Hüfte, Knie, Schulter ...),
-- darum biegen sich die Glieder wie bei einem echten Körper.
-- relCF = Lage des Teils, pivot = Gelenkpunkt (beides relativ zum Root).
local function piece(m, root, parentPart, name, size, relCF, pivot, color, material, role, opts)
	opts = opts or {}
	opts.Anchored = false
	opts.CanCollide = false
	opts.Massless = true
	opts.CanQuery = false
	opts.CanTouch = false
	local maker = opts.Ellipsoid and U.ellipsoid or U.part
	opts.Ellipsoid = nil
	local p = maker(m, name, size, root.CFrame * relCF, color, material, opts)
	local jointWorld = root.CFrame * C(pivot)
	local j = Instance.new("Motor6D")
	j.Name = name .. "Joint"
	j.Part0 = parentPart
	j.Part1 = p
	j.C0 = parentPart.CFrame:ToObjectSpace(jointWorld)
	j.C1 = p.CFrame:ToObjectSpace(jointWorld)
	if role then
		j:SetAttribute("Role", role)
	end
	j.Parent = p
	return p
end

-- rundes Glied von Gelenk a nach Gelenk b (Drehpunkt bei a)
local function seg(m, root, parentPart, name, a, b, thick, color, material, role, opts)
	local rel, len = U.between(a, b)
	opts = opts or {}
	if opts.Ellipsoid == nil then
		opts.Ellipsoid = true
	end
	return piece(m, root, parentPart, name, V(thick, len + thick * 0.55, thick), rel, a, color, material, role, opts)
end

-- festes rundes Stück zwischen zwei Punkten (z. B. Krallen, Adern)
local function stick(m, root, onto, name, a, b, thick, color, material, opts)
	local rel, len = U.between(a, b)
	opts = opts or {}
	if opts.Ellipsoid == nil then
		opts.Ellipsoid = true
	end
	return attach(m, onto, name, V(thick, len + thick * 0.4, thick), root.CFrame * rel, color, material, opts)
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
	local wet = { Ellipsoid = true, Reflectance = 0.06 }
	local function W()
		return { Ellipsoid = true, Reflectance = 0.06 }
	end
	local RC = root.CFrame

	-- Becken (Körperschwerpunkt)
	local pelvis = piece(m, root, root, "Pelvis", V(1.8, 1.1, 1.15), C(0, 0, 0), V(0, 0, 0), shade, mat, "Body", W())

	-- Beine: Hüfte -> Knie -> Knöchel -> Fuß
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		local hip = V(side * 0.6, -0.1, 0)
		local knee = V(side * 0.68, -2.65, 0.4)
		local ankle = V(side * 0.6, -4.85, 0.05)
		local thigh = seg(m, root, pelvis, "Thigh" .. s, hip, knee, 0.72, skin, mat, "Hip" .. s, W())
		attach(m, thigh, "KneeBall" .. s, V(0.66, 0.7, 0.66), RC * C(knee), shade, mat, W())
		local shin = seg(m, root, thigh, "Shin" .. s, knee, ankle, 0.52, skin, mat, "Knee" .. s, W())
		-- Sehne hinten am Unterschenkel
		stick(m, root, shin, "Tendon" .. s, knee + V(0, -0.3, 0.25), ankle + V(0, 0.4, 0.22), 0.16, shade, mat)
		local foot = piece(m, root, shin, "Foot" .. s, V(0.62, 0.36, 1.85), C(side * 0.6, -5.0, -0.5), ankle, shade, mat, "Ankle" .. s, W())
		for t = -1, 1 do
			stick(m, root, foot, "Toe" .. s, V(side * 0.6 + t * 0.18, -5.08, -1.3), V(side * 0.6 + t * 0.22, -5.15, -2.05), 0.14, shade, mat)
		end
	end

	-- Bauch und Brustkorb, nach vorn gekrümmt
	local belly = piece(m, root, pelvis, "Belly", V(1.35, 2.1, 0.85), C(0, 1.1, -0.15) * A(rad(-12), 0, 0), V(0, 0.3, 0), skin, mat, "Spine", W())
	local chest = piece(m, root, belly, "Chest", V(2.3, 2.35, 1.2), C(0, 2.8, -0.65) * A(rad(-28), 0, 0), V(0, 1.9, -0.3), skin, mat, "Chest", W())
	-- Rippen drücken durch die dünne Haut
	for i = 0, 4 do
		attach(m, chest, "Rib", V(2.28 - i * 0.12, 0.17, 1.12), RC * C(0, 2.05 + i * 0.36, -0.3 - i * 0.2) * A(rad(-28), 0, 0), shade, mat, W())
	end
	-- Wirbelsäule (Höcker am Rücken)
	for i = 0, 6 do
		attach(m, i < 3 and belly or chest, "Vertebra", V(0.36, 0.32, 0.36), RC * C(0, 0.5 + i * 0.55, 0.42 - i * 0.24), shade, mat, W())
	end
	-- Schulterblätter, die herausstehen
	for side = -1, 1, 2 do
		attach(m, chest, "Blade", V(0.75, 1.1, 0.3), RC * C(side * 0.6, 3.3, -0.2) * A(rad(-30), 0, rad(side * 12)), shade, mat, W())
	end
	-- Adern
	stick(m, root, chest, "Vein", V(0.45, 1.6, -0.8), V(0.65, 3.4, -1.55), 0.09, vein, mat)
	stick(m, root, belly, "Vein", V(-0.45, 0.4, -0.4), V(-0.6, 1.9, -0.75), 0.09, vein, mat)

	-- Hals: lang, nach vorn gebeugt
	local neck = seg(m, root, chest, "Neck", V(0, 3.7, -1.2), V(0, 4.7, -2.3), 0.5, skin, mat, "Neck", W())
	stick(m, root, neck, "NeckCord", V(0.15, 3.8, -1.4), V(0.12, 4.6, -2.45), 0.12, shade, mat)
	stick(m, root, neck, "NeckCord", V(-0.15, 3.8, -1.4), V(-0.12, 4.6, -2.45), 0.12, shade, mat)

	-- Kopf: lang gezogen, glatt, kein Gesicht ... nur Löcher und ein Maul
	local headCF = C(0, 5.0, -2.75) * A(rad(-35), 0, 0)
	local head = piece(m, root, neck, "Head", V(1.35, 2.3, 1.55), headCF, V(0, 4.7, -2.3), skin, mat, "Head", W())
	local hw = RC * headCF
	for side = -1, 1, 2 do
		attach(m, head, "EyeSocket", V(0.46, 0.38, 0.22), hw * C(side * 0.3, 0.3, -0.7), MP.FlackernCore, mat, { Ellipsoid = true })
		attach(m, head, "GlowEye", V(0.13, 0.13, 0.06), hw * C(side * 0.3, 0.3, -0.81), MP.EyeRed, "Neon", { Ellipsoid = true })
		attach(m, head, "BloodTear", V(0.08, 1.1, 0.06), hw * C(side * 0.32, -0.25, -0.76) * A(rad(-8), 0, 0), BLOOD, "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.2 })
		-- eingefallene Wangen
		attach(m, head, "Cheek", V(0.35, 0.7, 0.4), hw * C(side * 0.55, -0.35, -0.45), shade, mat, { Ellipsoid = true })
	end
	glow(head, Color3.fromRGB(255, 30, 20), 8)
	-- Maul: schwarzes Loch, Oberkiefer mit Zähnen am Kopf ...
	attach(m, head, "Mouth", V(0.66, 0.9, 0.26), hw * C(0, -0.55, -0.68), MP.FlackernCore, mat, { Ellipsoid = true })
	attach(m, head, "Gums", V(0.72, 0.16, 0.2), hw * C(0, -0.1, -0.71), MP.Gums, mat, { Ellipsoid = true })
	for i = -2, 2 do
		attach(m, head, "Tooth", V(0.1, 0.28, 0.08), hw * C(i * 0.12, -0.25, -0.78) * A(0, 0, rad(i * 6)), MP.Teeth, mat)
	end
	-- ... und ein Unterkiefer, der sich weit öffnen kann
	local jaw = piece(m, root, head, "Jaw", V(0.8, 0.95, 0.85), headCF * C(0, -1.05, -0.35), (headCF * C(0, -0.55, 0.1)).Position, skin, mat, "Jaw", W())
	local jw = hw * C(0, -1.05, -0.35)
	for i = -2, 2 do
		attach(m, jaw, "ToothLow", V(0.1, 0.26, 0.08), jw * C(i * 0.12, 0.38, -0.36) * A(0, 0, rad(-i * 6)), MP.Teeth, mat)
	end
	attach(m, jaw, "MouthBlood", V(0.5, 0.9, 0.08), jw * C(0, -0.2, -0.4), BLOOD, "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.2 })
	attach(m, jaw, "Drip", V(0.09, 1.4, 0.09), jw * C(0.12, -0.75, -0.35), BLOOD, "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.2 })
	-- lange, nasse schwarze Haarsträhnen
	for k = 0, 15 do
		local ang = (k / 16) * math.pi * 2
		local x = math.cos(ang) * 0.6
		local z = math.sin(ang) * 0.65
		local len = 2.4 + (k % 3) * 0.7
		local front = z < 0 and 1 or 0
		attach(m, head, "Hair", V(0.1, len, 0.1), hw * C(x, 1.0 - len / 2 + 0.2, z - front * 0.15) * A(rad(front * -8), 0, rad(x * 6)), Color3.fromRGB(8, 6, 6), "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.15 })
	end

	-- Arme: viel zu lang, Hände hängen bis unter die Knie
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		local sh = V(side * 1.3, 3.4, -1.05)
		local el = V(side * 1.6, 0.3, -1.3)
		local wr = V(side * 1.5, -2.9, -1.65)
		attach(m, chest, "Shoulder" .. s, V(0.8, 0.68, 0.75), RC * C(sh), shade, mat, W())
		local upper = seg(m, root, chest, "UpperArm" .. s, sh, el, 0.48, skin, mat, "Shoulder" .. s, W())
		attach(m, upper, "Elbow" .. s, V(0.5, 0.55, 0.5), RC * C(el), shade, mat, W())
		local fore = seg(m, root, upper, "Forearm" .. s, el, wr, 0.4, skin, mat, "Elbow" .. s, W())
		local hand = piece(m, root, fore, "Hand" .. s, V(0.45, 0.85, 0.6), C(wr + V(0, -0.35, 0)), wr, skin, mat, "Wrist" .. s, W())
		-- Finger: lang wie Messer, mit Gelenk
		for f = -1.5, 1.5 do
			local base = wr + V(0, -0.7, f * 0.13)
			local mid = wr + V(side * 0.08, -1.6, f * 0.17 - 0.12)
			local tip = wr + V(side * 0.15, -2.5, f * 0.2 - 0.45)
			local f1 = seg(m, root, hand, "Finger" .. s, base, mid, 0.13, shade, mat, "Finger" .. s)
			local f2 = seg(m, root, f1, "FingerTip" .. s, mid, tip, 0.11, shade, mat, "Finger" .. s)
			attach(m, f2, "BloodTip", V(0.13, 0.45, 0.13), RC * C(tip + V(0, 0.15, 0)), BLOOD, "SmoothPlastic", { Ellipsoid = true })
		end
	end

	-- Blut auf der Brust, Lumpen um die Hüfte
	attach(m, chest, "ChestBlood", V(1.2, 1.4, 0.1), chest.CFrame * C(0.1, 0.1, -0.56), BLOOD_DARK, "SmoothPlastic", { Ellipsoid = true })
	attach(m, chest, "ChestBlood2", V(0.5, 0.9, 0.1), chest.CFrame * C(-0.6, -0.4, -0.55), BLOOD, "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.2 })
	for k = -3, 3 do
		attach(m, pelvis, "Rag", V(0.32, 1.6 + (k % 2) * 0.7, 0.05), pelvis.CFrame * C(k * 0.24, -0.9, -0.56) * A(rad(4), 0, rad(k * 4)), Color3.fromRGB(46, 40, 34), "Fabric")
	end
	local _ = wet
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
	local hj = head:FindFirstChild("HeadJoint")
	if hj then
		hj:SetAttribute("Role", "Head")
	end
	for side = -1, 1, 2 do
		U.limb(m, root, "Eye", V(0.3, 0.22, 0.1), headCF * C(side * 0.26, 0.15, -0.6), crack, "SmoothPlastic", nil, { Ellipsoid = true })
		U.limb(m, root, "Tear", V(0.05, 0.6, 0.05), headCF * C(side * 0.26, -0.22, -0.62), crack, "SmoothPlastic")
	end
	U.limb(m, root, "Smile", V(0.7, 0.06, 0.05), headCF * C(0, -0.42, -0.64), Color3.fromRGB(150, 12, 14), "SmoothPlastic")
	U.limb(m, root, "SmileL", V(0.2, 0.06, 0.05), headCF * C(-0.42, -0.36, -0.6) * A(0, 0, rad(-35)), Color3.fromRGB(150, 12, 14), "SmoothPlastic")
	U.limb(m, root, "SmileR", V(0.2, 0.06, 0.05), headCF * C(0.42, -0.36, -0.6) * A(0, 0, rad(35)), Color3.fromRGB(150, 12, 14), "SmoothPlastic")
	U.limb(m, root, "HeadCrack", V(0.05, 0.9, 0.05), headCF * C(0.35, 0.45, -0.5) * A(0, 0, rad(-20)), crack, "SmoothPlastic")

	-- ===== GRUSEL-DETAILS =====
	local hw = root.CFrame * headCF
	-- winzige rote Pupillen tief in den schwarzen Augenlöchern
	for side = -1, 1, 2 do
		attach(m, head, "Pupil", V(0.07, 0.07, 0.05), hw * C(side * 0.26, 0.15, -0.66), MP.EyeRed, "Neon")
		-- blutige Tränen statt schwarzer
		attach(m, head, "BloodTear", V(0.06, 0.75, 0.05), hw * C(side * 0.27, -0.3, -0.64), BLOOD, "SmoothPlastic")
	end
	glow(head, Color3.fromRGB(255, 40, 30), 5)
	-- aufgerissenes Grinsen mit Zähnen
	attach(m, head, "Grin", V(0.85, 0.22, 0.05), hw * C(0, -0.45, -0.63), Color3.fromRGB(20, 4, 4), "SmoothPlastic")
	for t = -3, 3 do
		attach(m, head, "Tooth", V(0.08, 0.1, 0.04), hw * C(t * 0.11, -0.39, -0.66), MP.Teeth, "SmoothPlastic")
		attach(m, head, "ToothLow", V(0.08, 0.09, 0.04), hw * C(t * 0.11, -0.51, -0.66), MP.Teeth, "SmoothPlastic")
	end
	-- herausgebrochenes Stück im Gesicht
	attach(m, head, "Chunk", V(0.35, 0.3, 0.06), hw * C(-0.3, 0.5, -0.55) * A(0, 0, rad(20)), Color3.fromRGB(10, 6, 6), "SmoothPlastic")
	for k = 1, 4 do
		attach(m, head, "Crack", V(0.035, 0.35 + k * 0.1, 0.04), hw * C(-0.3 + k * 0.08, 0.2 - k * 0.12, -0.6) * A(0, 0, rad(30 * k - 60)), crack, "SmoothPlastic")
	end
	-- blutige Hände
	for _, d in ipairs(m:GetChildren()) do
		if d:IsA("BasePart") and (d.Name == "HandL" or d.Name == "HandR") then
			attach(m, d, "HandBlood", V(0.32, 0.4, 0.47), d.CFrame * C(0, -0.15, 0), BLOOD, "SmoothPlastic")
		end
	end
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
	local RC = root.CFrame
	local function W()
		return { Ellipsoid = true, Reflectance = 0.14 }
	end

	-- Körper: lang und flach, wie ein gehäuteter Hund
	local body = piece(m, root, root, "Body", V(2.6, 1.6, 5.5), C(0, 0.6, 0.4) * A(rad(6), 0, 0), V(0, 0.6, 0.4), skin, mat, "Body", W())
	attach(m, body, "Hump", V(2.0, 1.4, 2.6), RC * C(0, 1.3, 1.2), skin, mat, W())
	for i = 0, 6 do
		stick(m, root, body, "Spine", V(0, 1.4 + math.sin(i) * 0.1, -1.9 + i * 0.75), V(0, 2.25 - i * 0.06, -1.6 + i * 0.75), 0.24, Palette.Bone, mat)
	end
	for i = 0, 3 do
		for side = -1, 1, 2 do
			stick(m, root, body, "Rib", V(side * 0.9, 1.0, -0.6 + i * 0.6), V(side * 1.35, -0.05, -0.5 + i * 0.6), 0.13, Palette.Bone, mat)
		end
	end
	attach(m, body, "Wound", V(1.6, 0.9, 1.8), RC * C(0, 0.1, 0), flesh, mat, W())
	for k = 0, 3 do
		attach(m, body, "RawFlesh", V(0.9, 0.16, 1.1), RC * C((k % 2 == 0 and 0.6 or -0.5), 1.35, -1.5 + k * 1.0), flesh, "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.3 })
	end
	for i = 1, 5 do
		attach(m, body, "EarHole", V(0.24, 0.14, 0.24), RC * C((i % 2 == 0 and 0.4 or -0.4), 1.4, -2.4 + i * 0.35), MP.FlackernCore, mat, { Ellipsoid = true })
	end

	-- Vier lange Spinnenbeine: Hüfte -> Knie (hoch über dem Körper) -> Klaue
	local legs = {
		{ "FL", V(-1.0, 0.6, -1.8), V(-3.4, 2.9, -2.6), V(-3.9, -2.4, -3.6) },
		{ "FR", V(1.0, 0.6, -1.8), V(3.4, 2.9, -2.6), V(3.9, -2.4, -3.6) },
		{ "BL", V(-1.0, 0.6, 2.2), V(-3.2, 2.6, 3.0), V(-3.6, -2.4, 4.0) },
		{ "BR", V(1.0, 0.6, 2.2), V(3.2, 2.6, 3.0), V(3.6, -2.4, 4.0) },
	}
	for _, l in ipairs(legs) do
		local upper = seg(m, root, body, "Leg" .. l[1], l[2], l[3], 0.46, skin, mat, "Leg" .. l[1], W())
		attach(m, upper, "Knee" .. l[1], V(0.66, 0.66, 0.66), RC * C(l[3]), skin, mat, W())
		stick(m, root, upper, "KneeSpike", l[3], l[3] + V(0, 0.8, 0.2), 0.16, Palette.Bone, mat)
		local shin = seg(m, root, upper, "Shin" .. l[1], l[3], l[4], 0.34, skin, mat, "Shin" .. l[1], W())
		for k = -1, 1 do
			stick(m, root, shin, "Claw" .. l[1], l[4], l[4] + V(k * 0.3, -0.05, -0.75), 0.12, Palette.Bone, mat)
		end
	end

	-- Kopf: nur ein senkrecht gespaltenes Maul, keine Augen
	local headCF = C(0, 0.9, -3.6) * A(rad(10), 0, 0)
	local neck = seg(m, root, body, "Neck", V(0, 0.8, -2.3), V(0, 0.9, -3.2), 0.95, skin, mat, "Neck", W())
	local throat = piece(m, root, neck, "Throat", V(0.6, 1.4, 1.6), headCF * C(0, 0, -0.2), headCF.Position, MP.Gums, mat, nil, { Ellipsoid = true, Reflectance = 0.3 })
	for side = -1, 1, 2 do
		local s = side < 0 and "L" or "R"
		local jawCF = headCF * A(0, rad(side * 14), 0) * C(side * 0.45, 0, -0.5)
		local jaw = piece(m, root, neck, "Jaw" .. s, V(0.75, 1.7, 2.6), jawCF, (headCF * C(side * 0.25, 0, 0.5)).Position, skin, mat, "Jaw" .. s, W())
		for t = 0, 6 do
			attach(m, jaw, "Tooth", V(0.27, 0.12, 0.12), RC * jawCF * C(-side * 0.33, 0.65 - t * 0.22, -0.9 + t * 0.12), MP.Teeth, mat)
		end
	end
	glow(throat, Color3.fromRGB(255, 50, 40), 6)
	for k = -2, 2 do
		attach(m, throat, "Drool", V(0.09, 1.2 + math.abs(k) * 0.4, 0.09), throat.CFrame * C(k * 0.15, -1.2 - math.abs(k) * 0.2, -0.6), BLOOD, "SmoothPlastic", { Ellipsoid = true, Reflectance = 0.35 })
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
end)

-- ---------------- Shared/Build/Props ----------------
__VFS.define({"Shared", "Build", "Props"}, function(script, require)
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
end)

-- ---------------- Shared/Build/Util ----------------
__VFS.define({"Shared", "Build", "Util"}, function(script, require)
-- Bau-Helfer, die überall genutzt werden.
-- Diese Module benutzen nur Instance/CFrame/Vector3/Color3/Enum, damit sie
-- sowohl in Roblox als auch im Vorschau-Werkzeug (Lune) laufen.

local U = {}

local function applyMaterial(p, material)
	if material then
		p.Material = Enum.Material[material]
	end
end

-- Erstellt ein verankertes Bauteil.
-- opts: Transparency, Shape ("Ball"/"Cylinder"), CanCollide, Anchored,
--       CastShadow, Reflectance, Class ("WedgePart"), CanQuery
function U.part(parent, name, size, cf, color, material, opts)
	opts = opts or {}
	local p = Instance.new(opts.Class or "Part")
	p.Name = name
	if opts.Shape then
		p.Shape = Enum.PartType[opts.Shape]
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	applyMaterial(p, material or "SmoothPlastic")
	p.Anchored = opts.Anchored ~= false
	p.CanCollide = opts.CanCollide ~= false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if opts.Transparency then
		p.Transparency = opts.Transparency
	end
	if opts.Reflectance then
		p.Reflectance = opts.Reflectance
	end
	if opts.CastShadow == false then
		p.CastShadow = false
	end
	if opts.CanQuery == false then
		p.CanQuery = false
	end
	if opts.CanTouch == false then
		p.CanTouch = false
	end
	if opts.Massless then
		p.Massless = true
	end
	p.Parent = parent
	return p
end

-- Ellipsoid (Kugel, die über ein SpecialMesh gestreckt wird)
function U.ellipsoid(parent, name, size, cf, color, material, opts)
	local p = U.part(parent, name, size, cf, color, material, opts)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

function U.model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function U.folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Licht an ein Bauteil hängen
function U.pointLight(part, color, brightness, range, shadows)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Shadows = shadows ~= false
	l.Parent = part
	return l
end

function U.spotLight(part, color, brightness, range, angle, face)
	local l = Instance.new("SpotLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = range
	l.Angle = angle
	l.Face = face or Enum.NormalId.Front
	l.Shadows = true
	l.Parent = part
	return l
end

-- Interaktions-Aufforderung (E drücken)
function U.prompt(part, action, actionText, objectText, hold, distance)
	local pr = Instance.new("ProximityPrompt")
	pr.ActionText = actionText
	pr.ObjectText = objectText or ""
	pr.HoldDuration = hold or 0
	pr.MaxActivationDistance = distance or 8
	pr.RequiresLineOfSight = false
	pr.KeyboardKeyCode = Enum.KeyCode.E
	pr:SetAttribute("Action", action)
	pr.Parent = part
	return pr
end

-- Text auf einer Fläche (Schilder, Anzeigen, Zettel)
function U.sign(part, face, text, color, font, opts)
	opts = opts or {}
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = opts.PixelsPerStud or 50
	gui.LightInfluence = opts.LightInfluence or 1
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	if Font and Font.fromEnum and font then
		label.FontFace = Font.fromEnum(font)
	end
	label.Parent = gui
	return gui, label
end

-- Gelenk für Monster-Gliedmaßen (Root ist verankert, Glieder hängen dran).
-- swing = {axis = "X"/"Y"/"Z", amp = Radiant, phase = Radiant, speed = Faktor}
function U.limb(model, root, name, size, rel, color, material, swing, opts)
	opts = opts or {}
	opts.Anchored = false
	opts.CanCollide = false
	opts.Massless = true
	opts.CanQuery = false
	opts.CanTouch = false
	local maker = opts.Ellipsoid and U.ellipsoid or U.part
	local p = maker(model, name, size, root.CFrame * rel, color, material, opts)
	local j = Instance.new("Motor6D")
	j.Name = name .. "Joint"
	j.Part0 = root
	j.Part1 = p
	j.C0 = rel
	j.C1 = CFrame.new()
	if swing then
		j:SetAttribute("SwingAxis", swing.axis or "X")
		j:SetAttribute("SwingAmp", swing.amp or 0.3)
		j:SetAttribute("SwingPhase", swing.phase or 0)
		j:SetAttribute("SwingSpeed", swing.speed or 1)
	end
	j.Parent = p
	return p
end

-- Deterministischer Zufall (gleicher Seed = gleiche Etage)
function U.rng(seed)
	local state = (math.floor(seed) % 2147483646) + 1
	local r = {}
	function r:next()
		state = bit32.bxor(state, bit32.lshift(state, 13))
		state = bit32.bxor(state, bit32.rshift(state, 17))
		state = bit32.bxor(state, bit32.lshift(state, 5))
		if state == 0 then
			state = 123456789
		end
		return state / 4294967296
	end
	function r:float(a, b)
		return a + (b - a) * self:next()
	end
	function r:int(a, b)
		return math.min(b, a + math.floor(self:next() * (b - a + 1)))
	end
	function r:chance(p)
		return self:next() < p
	end
	function r:pick(t)
		return t[self:int(1, #t)]
	end
	function r:shuffle(t)
		for i = #t, 2, -1 do
			local j = self:int(1, i)
			t[i], t[j] = t[j], t[i]
		end
		return t
	end
	-- ein paar Schritte vorlaufen, damit kleine Seeds nicht ähnlich starten
	for _ = 1, 8 do
		r:next()
	end
	return r
end

-- Wand von Punkt A nach Punkt B (horizontal), Höhe h ab y0
function U.wallBetween(parent, name, a, b, y0, h, thickness, color, material)
	local mid = (a + b) / 2
	local delta = b - a
	local len = delta.Magnitude
	local cf = CFrame.new(Vector3.new(mid.X, y0 + h / 2, mid.Z))
		* CFrame.Angles(0, math.atan2(-delta.Z, delta.X), 0)
	return U.part(parent, name, Vector3.new(len, h, thickness), cf, color, material)
end

-- CFrame zwischen zwei Punkten: Mitte, Y-Achse zeigt von a nach b.
-- Gibt CFrame und Länge zurück. (Ohne CFrame.lookAt, damit es überall läuft.)
function U.between(a, b)
	local d = b - a
	local len = d.Magnitude
	local up = d / len
	local ref = math.abs(up.Y) < 0.95 and Vector3.new(0, 1, 0) or Vector3.new(1, 0, 0)
	local right = ref:Cross(up).Unit
	local back = right:Cross(up).Unit
	local m = (a + b) / 2
	return CFrame.new(m.X, m.Y, m.Z, right.X, up.X, back.X, right.Y, up.Y, back.Y, right.Z, up.Z, back.Z), len
end

return U
end)

-- ---------------- Shared/Config ----------------
__VFS.define({"Shared", "Config"}, function(script, require)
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
end)

-- ---------------- Shared/Notes ----------------
__VFS.define({"Shared", "Notes"}, function(script, require)
-- Notizen, die man auf den Etagen findet. Sie erzählen, was 1987 im
-- HOTEL MORGENROT passiert ist.

return {
	{
		Title = "Dienstplan, 12. Oktober 1987",
		Text = "Neue Regel vom Direktor: Der Aufzug fährt nachts NICHT unter das Erdgeschoss.\nEs gibt kein Untergeschoss. Wer etwas anderes behauptet, wird entlassen.\n\nWarum steht dann B1 auf dem Knopf?",
	},
	{
		Title = "Zimmermädchen Greta",
		Text = "Der große Mann im Keller hat kein Gesicht.\nIch habe ihn nur gesehen, weil meine Lampe an war.\nMach die Lampe aus, wenn du ihn hörst. MACH SIE AUS.",
	},
	{
		Title = "Wartungsbericht",
		Text = "Sicherungen fehlen schon wieder. Der Aufzug fährt erst weiter, wenn der Kasten voll ist.\nIch habe die Ersatzsicherungen in den Zimmern versteckt, damit SIE sie nicht finden.",
	},
	{
		Title = "Kinderzeichnung",
		Text = "(Eine Puppe mit roten Lippen. Darunter in krakeliger Schrift:)\n\nSIE SPIELT NUR, WENN DU WEGGUCKST.",
	},
	{
		Title = "Tagebuch, Gast Zimmer 114",
		Text = "Das Licht hat dreimal geflackert, dann kam das Geräusch.\nWie ein Zug, aber aus Augen.\nIch war im Schrank. Herr Albers war nicht im Schrank.",
	},
	{
		Title = "Krankenstation – Akte 07",
		Text = "Patientin lacht im Schlaf. Patientin hat keine Augen mehr.\nPatientin ist nicht mehr in ihrem Bett.\nPatientin ist nicht mehr eine Patientin.",
	},
	{
		Title = "Zettel, mit Blut geschrieben",
		Text = "NICHT RENNEN. ER HÖRT DICH.\nER HAT KEINE AUGEN ABER ER HÖRT DEIN HERZ.\nGEH LANGSAM. GANZ LANGSAM.",
	},
	{
		Title = "Brief des Direktors",
		Text = "Das Hotel hat Hunger. Es war schon immer hungrig.\nWir füttern es, damit es oben ruhig bleibt.\nSechs auf einmal. Immer sechs.",
	},
	{
		Title = "Notiz am Aufzug",
		Text = "Wenn ihr ganz unten seid und alle Sicherungen drin sind,\nfährt der Aufzug HOCH.\nDas ist der einzige Weg hinaus. Ich habe es nicht geschafft.",
	},
	{
		Title = "Hausmeister Kowalski",
		Text = "Der Schlund war früher der Heizungskeller.\nJetzt atmet er.\nDie Wände sind warm. Die Wände haben einen Puls.",
	},
}
end)

-- ---------------- Shared/Palette ----------------
__VFS.define({"Shared", "Palette"}, function(script, require)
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
	BleicheSkin = rgb(132, 128, 116),
	BleicheShadow = rgb(70, 64, 60),
	BleicheVein = rgb(60, 22, 38),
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
end)

-- ---------------- Shared/Remotes ----------------
__VFS.define({"Shared", "Remotes"}, function(script, require)
-- Zentrale Liste aller RemoteEvents. Der Server legt sie an, der Client wartet darauf.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"Notify", -- Server -> Client: kurze Meldung (Text, Farbe, Dauer)
	"State", -- Server -> Client: HUD-Status (Etage, Sicherungen, Akku ...)
	"Jumpscare", -- Server -> Client: Monster hat dich erwischt
	"ShowNote", -- Server -> Client: Notiz anzeigen
	"Phase", -- Server -> Client: "Lobby" | "Ride" | "Floor" | "Dead" | "Escaped" | "Failed"
	"FlickerWarn", -- Server -> Client: Licht flackert (Das Flackern kommt)
	"ElevatorUI", -- Server -> Client: Countdown im Lobby-Aufzug
	"ElevatorCmd", -- Client -> Server: Personenzahl wählen / sofort starten
	"RunCmd", -- Client -> Server: nach dem Tod "retry" oder "lobby"
	"Flashlight", -- Client -> Server: Taschenlampe an/aus
	"Look", -- Client -> Server: Blickrichtung der Kamera (für Die Puppe)
	"Hide", -- Server -> Client: im Schrank / wieder draußen
	"Stats", -- Server -> Client: Ergebnis am Ende
	"Alarm", -- Server -> Client: ein Monster hat dich entdeckt
}

local Remotes = {}

local folder
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(NAMES) do
		local ev = folder:FindFirstChild(name)
		if not ev then
			ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = folder
		end
		Remotes[name] = ev
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes", 12)
	if not folder then
		error("Der SERVER-Code läuft nicht! Prüfe das Script in ServerScriptService: oben muss SERVER-Script stehen. Fehler siehst du unter Ansicht › Ausgabe.", 0)
	end
	for _, name in ipairs(NAMES) do
		local ev = folder:WaitForChild(name, 15)
		if not ev then
			error("Verbindung '" .. name .. "' fehlt: Server- und Client-Code passen nicht zusammen. Bitte BEIDE Skripte neu kopieren!", 0)
		end
		Remotes[name] = ev
	end
end

return Remotes
end)

-- ---------------- Shared/Sounds ----------------
__VFS.define({"Shared", "Sounds"}, function(script, require)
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
end)

-- ---------------- Client/Atmosphere ----------------
__VFS.define({"Client", "Atmosphere"}, function(script, require)
-- Atmosphäre: Licht & Nebel je Ort, flackernde Lampen, Gewitter in der Lobby,
-- Herzschlag in Monsternähe, Aufzug-Rütteln und zufällige Schreckmomente.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(__VFS.Shared.Config)
local Palette = require(__VFS.Shared.Palette)
local Sounds = require(__VFS.Shared.Sounds)

local Atmosphere = {}

local player = Players.LocalPlayer
local UI, Controls

local cc, bloom
local lamps = {} -- model -> { bulbs = {}, lights = {}, flicker = bool, dead = bool }
local warnUntil = 0
local blackoutUntil = 0
local ambient = {}
local heartbeat
local currentFloor = nil

---------------------------------------------------------------------------
-- Lampen
---------------------------------------------------------------------------
local monsterPos = nil -- Position des nächsten Monsters (für Lampen)
local baseSat = -0.12

local function registerLamp(model)
	if lamps[model] then
		return
	end
	local entry = { bulbs = {}, lights = {}, flicker = model:GetAttribute("Flicker") == true, seed = math.random() * 100 }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Light") then
			table.insert(entry.lights, { light = d, base = d.Brightness })
		elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(entry.bulbs, { part = d, color = d.Color })
		end
	end
	lamps[model] = entry
end

local function setLamp(entry, level, tint)
	for _, l in ipairs(entry.lights) do
		l.light.Enabled = level > 0.05
		l.light.Brightness = l.base * level
		if tint then
			l.light.Color = tint
		end
	end
	for _, b in ipairs(entry.bulbs) do
		b.part.Material = level > 0.3 and Enum.Material.Neon or Enum.Material.Glass
		b.part.Color = tint or b.color
	end
end

local function updateLamps(t)
	local cam = workspace.CurrentCamera
	local cpos = cam.CFrame.Position
	local warning = t < warnUntil
	local blackout = t < blackoutUntil
	for model, e in pairs(lamps) do
		if not model.Parent then
			lamps[model] = nil
		elseif not e.dead then
			local pivot = e.bulbs[1] and e.bulbs[1].part.Position or (e.lights[1] and e.lights[1].light.Parent.Position)
			if pivot and (pivot - cpos).Magnitude < 220 then
				if warning then
					local on = math.noise(t * 14, e.seed) > -0.1
					setLamp(e, on and 1.4 or 0, Color3.fromRGB(255, 60, 40))
					e.tinted = true
				elseif blackout then
					setLamp(e, 0.12, Color3.fromRGB(255, 30, 20))
					e.tinted = true
				else
					local level = 1
					if monsterPos and (pivot - monsterPos).Magnitude < 30 then
						-- in der Nähe eines Monsters spielt das Licht verrückt
						local n = math.noise(t * 16, e.seed)
						level = n > 0.05 and 1 or (n > -0.2 and 0.25 or 0)
						e.lastLevel = -1
					elseif e.flicker then
						local n = math.noise(t * 3, e.seed)
						if n > 0.35 then
							level = 0
						elseif n > 0.25 then
							level = 0.4
						end
					end
					if e.tinted then
						e.tinted = false
						for _, l in ipairs(e.lights) do
							l.light.Color = (e.bulbs[1] and e.bulbs[1].color) or l.light.Color
						end
						setLamp(e, level, nil)
					elseif e.flicker or e.lastLevel ~= level then
						setLamp(e, level, nil)
					end
					e.lastLevel = level
				end
			end
		end
	end
end

-- Eine Lampe in der Nähe zerplatzt (lokal)
local function burstNearbyLamp()
	local cpos = workspace.CurrentCamera.CFrame.Position
	local best, bestD
	for model, e in pairs(lamps) do
		if model.Parent and not e.dead and e.bulbs[1] then
			local d = (e.bulbs[1].part.Position - cpos).Magnitude
			if d < 40 and d > 10 and (not bestD or d < bestD) then
				best, bestD = e, d
			end
		end
	end
	if best then
		setLamp(best, 2.5, nil)
		task.wait(0.08)
		best.dead = true
		setLamp(best, 0, Color3.fromRGB(30, 30, 30))
		Sounds.play("FlickerBuzz", best.bulbs[1].part)
	end
end

---------------------------------------------------------------------------
-- Licht-Voreinstellungen
---------------------------------------------------------------------------
local function applyLobby()
	currentFloor = nil
	Lighting.Ambient = Color3.fromRGB(18, 10, 10)
	Lighting.OutdoorAmbient = Color3.fromRGB(8, 6, 10)
	Lighting.FogColor = Color3.fromRGB(8, 2, 2)
	Lighting.FogStart = 10
	Lighting.FogEnd = 160
	Lighting.ExposureCompensation = 0.2
	cc.Saturation = -0.12
	baseSat = cc.Saturation
	cc.Contrast = 0.12
	cc.TintColor = Color3.fromRGB(255, 236, 222)
end

local function applyFloor(index)
	local def = Config.Floors[index]
	if not def then
		return
	end
	currentFloor = index
	local th = Palette.Themes[def.Theme]
	Lighting.Ambient = th.Ambient
	Lighting.OutdoorAmbient = Color3.new(0, 0, 0)
	Lighting.FogColor = Color3.new(0, 0, 0)
	Lighting.FogStart = 6
	Lighting.FogEnd = def.FogEnd
	Lighting.ExposureCompensation = 0.1
	cc.Saturation = def.Theme == "Maw" and -0.05 or -0.3
	baseSat = cc.Saturation
	cc.Contrast = 0.18
	cc.TintColor = def.Theme == "Maw" and Color3.fromRGB(255, 225, 220) or Color3.fromRGB(235, 240, 255)
end

---------------------------------------------------------------------------
-- Schattengestalt (Halluzination, nur lokal)
---------------------------------------------------------------------------
local function shadowFigure()
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.3 then
		return
	end
	flat = flat.Unit
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character, cam }
	local origin = cam.CFrame.Position
	local hit = workspace:Raycast(origin, flat * 70, params)
	local dist = hit and (hit.Position - origin).Magnitude - 3 or 60
	if dist < 22 then
		return
	end
	local base = origin + flat * dist
	local floorHit = workspace:Raycast(base, Vector3.new(0, -20, 0), params)
	if not floorHit then
		return
	end
	local fig = Instance.new("Model")
	fig.Name = "Schatten"
	local cf = CFrame.new(floorHit.Position) * CFrame.Angles(0, math.atan2(flat.X, flat.Z), 0)
	local function p(size, offset)
		local part = Instance.new("Part")
		part.Size = size
		part.CFrame = cf * offset
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(0, 0, 0)
		part.CastShadow = false
		part.Parent = fig
		return part
	end
	p(Vector3.new(1.6, 5, 0.8), CFrame.new(0, 5.5, 0))
	p(Vector3.new(0.5, 3.5, 0.5), CFrame.new(-0.4, 1.75, 0))
	p(Vector3.new(0.5, 3.5, 0.5), CFrame.new(0.4, 1.75, 0))
	p(Vector3.new(0.35, 4.5, 0.35), CFrame.new(-1.1, 4.8, 0) * CFrame.Angles(0, 0, math.rad(-6)))
	p(Vector3.new(0.35, 4.5, 0.35), CFrame.new(1.1, 4.8, 0) * CFrame.Angles(0, 0, math.rad(6)))
	local head = p(Vector3.new(1.1, 1.4, 1.1), CFrame.new(0, 8.8, 0))
	for _, x in ipairs({ -0.22, 0.22 }) do
		local eye = p(Vector3.new(0.12, 0.08, 0.05), CFrame.new(x, 8.95, -0.56))
		eye.Material = Enum.Material.Neon
		eye.Color = Color3.fromRGB(255, 255, 240)
	end
	local _ = head
	fig.Parent = cam
	local born = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local d = (cam.CFrame.Position - cf.Position).Magnitude
		local dot = cam.CFrame.LookVector:Dot((cf.Position + Vector3.new(0, 6, 0) - cam.CFrame.Position).Unit)
		if d < 20 or os.clock() - born > 2.8 or (os.clock() - born > 0.8 and dot < 0.5) then
			conn:Disconnect()
			fig:Destroy()
		end
	end)
	Sounds.play("Whisper", workspace.CurrentCamera)
end

local function randomScare()
	local r = math.random()
	if r < 0.35 then
		shadowFigure()
	elseif r < 0.55 then
		burstNearbyLamp()
	elseif r < 0.75 then
		Sounds.play("Knock", workspace.CurrentCamera)
	else
		Sounds.play("Whisper", workspace.CurrentCamera)
	end
end

---------------------------------------------------------------------------
-- Monster-Nähe
---------------------------------------------------------------------------
local function nearestMonster()
	local cpos = workspace.CurrentCamera.CFrame.Position
	local best = math.huge
	local bestPos = nil
	for _, folder in ipairs(workspace:GetChildren()) do
		local mf = folder.Name:sub(1, 4) == "Run_" and folder:FindFirstChild("Monster")
		if mf then
			for _, m in ipairs(mf:GetChildren()) do
				local root = m.PrimaryPart
				if root then
					local d = (root.Position - cpos).Magnitude
					if d < best then
						best = d
						bestPos = root.Position
					end
				end
			end
		end
	end
	return best, bestPos
end

---------------------------------------------------------------------------
-- Öffentliche Funktionen
---------------------------------------------------------------------------
function Atmosphere.flickerWarn(duration)
	local t = os.clock()
	warnUntil = t + duration
	blackoutUntil = t + duration + 7
	Sounds.play("Rumble", workspace.CurrentCamera)
	UI.notify("Das Licht flackert ... VERSTECK DICH!", Color3.fromRGB(255, 60, 50), duration)
	task.spawn(function()
		while os.clock() < warnUntil do
			Controls.shake = 0.6
			task.wait(0.1)
		end
		Controls.shake = 0
	end)
end

function Atmosphere.setPhase(phase, info)
	if phase == "Lobby" then
		applyLobby()
		ambient.lobby = ambient.lobby or Sounds.make("AmbientLobby", workspace.CurrentCamera)
		if ambient.deep then
			ambient.deep:Stop()
		end
		if ambient.lobby then
			ambient.lobby:Play()
		end
	elseif phase == "Floor" and info and info.index then
		applyFloor(info.index)
	end
	if phase == "Floor" or phase == "Ride" then
		ambient.deep = ambient.deep or Sounds.make("AmbientDeep", workspace.CurrentCamera)
		if ambient.lobby then
			ambient.lobby:Stop()
		end
		if ambient.deep and not ambient.deep.IsPlaying then
			ambient.deep:Play()
		end
	end
	if phase == "Ride" then
		task.spawn(function()
			local t0 = os.clock()
			while player:GetAttribute("Phase") == "Ride" do
				local k = os.clock() - t0
				Controls.shake = 0.12 + (k < 1 and (1 - k) * 0.8 or 0) + (math.random() < 0.03 and 0.8 or 0)
				task.wait(0.05)
			end
			Controls.shake = 0
		end)
	end
end

function Atmosphere.start(ui, controls)
	UI, Controls = ui, controls
	cc = Lighting:FindFirstChild("Farbkorrektur") or Instance.new("ColorCorrectionEffect")
	cc.Name = "Farbkorrektur"
	cc.Parent = Lighting
	bloom = Lighting:FindFirstChild("Glühen") or Instance.new("BloomEffect")
	bloom.Name = "Glühen"
	bloom.Intensity = 0.7
	bloom.Size = 30
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
	applyLobby()

	-- Lampen finden
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Lamp") then
			registerLamp(d)
		end
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") and d:GetAttribute("Lamp") then
			task.defer(registerLamp, d)
		end
	end)

	heartbeat = Sounds.make("Heartbeat", workspace.CurrentCamera)
	if heartbeat then
		heartbeat:Play()
	end

	local nextScare = os.clock() + 50
	local nextThunder = os.clock() + 8
	local nextLobbyNoise = os.clock() + 6
	local nextLobbyFigure = os.clock() + 25
	local fearSmooth = 0
	local nextBeat = 0
	local nextNearWhisper = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		updateLamps(t)
		local phase = player:GetAttribute("Phase")

		-- Angst / Herzschlag
		local fear = 0
		monsterPos = nil
		if phase == "Floor" or phase == "Dead" then
			local d, pos = nearestMonster()
			monsterPos = pos
			fear = math.clamp(1 - (d - 12) / 70, 0, 1)
		end
		if t < warnUntil then
			fear = math.max(fear, 0.7)
		end
		fearSmooth += (fear - fearSmooth) * math.min(1, dt * 3)
		UI.fear(fearSmooth)
		-- Puls: je näher das Monster, desto schneller schlägt das Herz
		local bpm = 62 + fearSmooth * 118
		UI.pulse(fearSmooth, bpm)
		if fearSmooth > 0.1 and t >= nextBeat then
			nextBeat = t + 60 / bpm
			local vol = math.clamp(fearSmooth * 1.5, 0.15, 1.3)
			local lub = Sounds.play("HeartLub", workspace.CurrentCamera)
			if lub then
				lub.Volume = vol
			end
			task.delay(0.17, function()
				local dub = Sounds.play("HeartDub", workspace.CurrentCamera)
				if dub then
					dub.Volume = vol * 0.7
				end
			end)
			UI.beat(fearSmooth)
			if fearSmooth > 0.55 and Controls.shake < 0.2 then
				Controls.kick = (Controls.kick or 0) + fearSmooth * 0.5
			end
		end
		-- ganz nah: Flüstern direkt am Ohr
		if fearSmooth > 0.72 and t > nextNearWhisper then
			nextNearWhisper = t + math.random(6, 12)
			Sounds.play("Whisper", workspace.CurrentCamera)
		end
		-- Farben werden blasser, je größer die Angst
		cc.Saturation = baseSat - fearSmooth * 0.55
		cc.Contrast = 0.12 + fearSmooth * 0.2
		if heartbeat then
			heartbeat.Volume = fearSmooth * 1.2
			heartbeat.PlaybackSpeed = 0.9 + fearSmooth * 0.7
		end
		if phase == "Floor" and fearSmooth > 0.6 and Controls.shake < 0.05 then
			Controls.shake = 0
		end

		-- Zufällige Schrecken
		if phase == "Floor" and t > nextScare then
			nextScare = t + math.random(35, 80)
			task.spawn(randomScare)
		end

		-- Gewitter in der Lobby
		if phase == "Lobby" and t > nextThunder then
			nextThunder = t + math.random(14, 35)
			task.spawn(function()
				for _ = 1, math.random(1, 3) do
					Lighting.Ambient = Color3.fromRGB(150, 160, 190)
					Lighting.OutdoorAmbient = Color3.fromRGB(180, 190, 220)
					task.wait(0.05 + math.random() * 0.08)
					applyLobby()
					task.wait(0.06 + math.random() * 0.15)
				end
				task.wait(0.6 + math.random() * 1.2)
				Sounds.play("Thunder", workspace.CurrentCamera)
			end)
		end
		-- Schattengestalt am Ende der Lobby (nur du siehst sie ...)
		if phase == "Lobby" and t > nextLobbyFigure then
			nextLobbyFigure = t + math.random(40, 90)
			task.spawn(shadowFigure)
		end
		-- unheimliche Geräusche irgendwo in der Lobby (Klopfen, Flüstern)
		if phase == "Lobby" and t > nextLobbyNoise then
			nextLobbyNoise = t + math.random(9, 22)
			local cam = workspace.CurrentCamera
			local holder = Instance.new("Part")
			holder.Anchored = true
			holder.CanCollide = false
			holder.CanQuery = false
			holder.Transparency = 1
			local ang = math.random() * math.pi * 2
			holder.Position = cam.CFrame.Position + Vector3.new(math.cos(ang) * 25, 2, math.sin(ang) * 25)
			holder.Parent = workspace
			local kind = ({ "Knock", "Whisper", "Knock", "DoorBang" })[math.random(1, 4)]
			if kind == "Knock" then
				task.spawn(function()
					for _ = 1, math.random(2, 4) do
						Sounds.play("Knock", holder, { 5, 120 })
						task.wait(0.35 + math.random() * 0.2)
					end
				end)
			else
				Sounds.play(kind, holder, { 5, 120 })
			end
			task.delay(8, function()
				holder:Destroy()
			end)
		end
		local _ = currentFloor
	end)
end

return Atmosphere
end)

-- ---------------- Client/Controls ----------------
__VFS.define({"Client", "Controls"}, function(script, require)
-- Steuerung: Rennen (Shift), Schleichen (C), Taschenlampe (F),
-- Ego-Perspektive auf den Etagen, Kamerawackeln beim Gehen.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(__VFS.Shared.Config)
local Remotes = require(__VFS.Shared.Remotes)
local Sounds = require(__VFS.Shared.Sounds)

local Controls = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local stamina = Config.StaminaMax
local wantSprint = false
local crouching = false
local exhausted = false
local bobT = 0
Controls.locked = false -- z. B. während eines Jumpscares
Controls.shake = 0 -- zusätzliche Kamera-Erschütterung (0..1)
Controls.kick = 0 -- kurzer Stoß (z. B. Herzschlag)
Controls.zoomHoldUntil = 0

local lampPart, lampLight

local function phase()
	return player:GetAttribute("Phase") or "Lobby"
end

local function inRun()
	local p = phase()
	return p == "Floor" or p == "Ride"
end

local function humanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function ensureLamp()
	if lampPart and lampPart.Parent then
		return
	end
	lampPart = Instance.new("Part")
	lampPart.Name = "LokaleTaschenlampe"
	lampPart.Size = Vector3.new(0.2, 0.2, 0.2)
	lampPart.Transparency = 1
	lampPart.Anchored = true
	lampPart.CanCollide = false
	lampPart.CanQuery = false
	lampPart.CanTouch = false
	lampPart.CastShadow = false
	lampPart.Parent = camera
	lampLight = Instance.new("SpotLight")
	lampLight.Brightness = 3.4
	lampLight.Range = 60
	lampLight.Angle = 48
	lampLight.Color = Color3.fromRGB(255, 242, 220)
	lampLight.Shadows = true
	lampLight.Face = Enum.NormalId.Front
	lampLight.Parent = lampPart
	-- weiches Streulicht um den Kegel herum
	local spill = Instance.new("SpotLight")
	spill.Name = "Spill"
	spill.Brightness = 0.6
	spill.Range = 22
	spill.Angle = 110
	spill.Color = Color3.fromRGB(255, 235, 210)
	spill.Shadows = false
	spill.Parent = lampPart
end

function Controls.toggleFlashlight()
	local on = not player:GetAttribute("Flashlight")
	if on and (player:GetAttribute("Battery") or 0) <= 0 then
		return
	end
	Sounds.play("FlashlightClick", camera)
	Remotes.Flashlight:FireServer(on)
end

local function onAction(name, state)
	if state == Enum.UserInputState.Begin then
		if name == "Sprint" then
			wantSprint = true
		elseif name == "Crouch" then
			crouching = not crouching
		elseif name == "Flashlight" then
			Controls.toggleFlashlight()
		end
	elseif state == Enum.UserInputState.End and name == "Sprint" then
		wantSprint = false
	end
	return Enum.ContextActionResult.Sink
end

function Controls.getStamina()
	return stamina / Config.StaminaMax
end

function Controls.isCrouching()
	return crouching
end

function Controls.start()
	ensureLamp()
	ContextActionService:BindAction("Sprint", onAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:BindAction("Crouch", onAction, true, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
	ContextActionService:BindAction("Flashlight", onAction, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("Sprint", "Rennen")
	ContextActionService:SetTitle("Crouch", "Ducken")
	ContextActionService:SetTitle("Flashlight", "Lampe")

	local lookAcc = 0
	RunService.RenderStepped:Connect(function(dt)
		if workspace.CurrentCamera ~= camera then
			camera = workspace.CurrentCamera
			lampPart = nil
		end
		ensureLamp()
		local hum = humanoid()
		local run = inRun()

		-- Kamera-Modus
		-- frei zoombar (Mausrad / I und O): ganz nah = Ego-Sicht, weiter weg = Third Person
		player.CameraMode = Enum.CameraMode.Classic
		-- direkt nach dem Spawnen kurz etwas Abstand, damit man sich selbst sieht
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = run and 12 or 16

		-- Bewegung / Ausdauer
		local moving = hum and hum.MoveDirection.Magnitude > 0.1
		local sprinting = run and wantSprint and moving and not exhausted and not crouching and stamina > 0
		if sprinting then
			stamina = math.max(0, stamina - Config.StaminaDrain * dt)
			if stamina <= 0 then
				exhausted = true
			end
		else
			stamina = math.min(Config.StaminaMax, stamina + Config.StaminaRegen * dt * (moving and 0.6 or 1))
			if exhausted and stamina > Config.StaminaMax * 0.35 then
				exhausted = false
			end
		end
		if hum and not Controls.locked then
			if sprinting then
				hum.WalkSpeed = Config.SprintSpeed
			elseif crouching and run then
				hum.WalkSpeed = Config.CrouchSpeed
			else
				hum.WalkSpeed = Config.WalkSpeed
			end
			-- Kamera tiefer beim Schleichen, Wackeln beim Gehen
			local speed = hum.MoveDirection.Magnitude > 0.1 and hum.WalkSpeed or 0
			bobT += dt * speed * 0.75
			local amp = run and math.clamp(speed / 14, 0, 1.5) * 0.12 or 0
			local shake = Controls.shake + (Controls.kick or 0)
			local sx = (math.random() - 0.5) * shake * 0.5
			local sy = (math.random() - 0.5) * shake * 0.5
			local targetY = (crouching and run) and -1.6 or 0
			local cur = hum.CameraOffset
			local y = cur.Y + (targetY - cur.Y) * math.min(1, dt * 8)
			hum.CameraOffset = Vector3.new(math.sin(bobT) * amp * 0.6 + sx, y + math.abs(math.cos(bobT)) * amp + sy, 0)
		end
		Controls.kick = math.max(0, (Controls.kick or 0) - dt * 2.5)
		local fovTarget = (sprinting and 80 or 70) - (Controls.kick or 0) * 4
		camera.FieldOfView += (fovTarget - camera.FieldOfView) * math.min(1, dt * 5)

		-- Taschenlampe (lokal an der Kamera, mit etwas Trägheit)
		local on = player:GetAttribute("Flashlight") == true and not player:GetAttribute("Hidden") and not Controls.locked
		local battery = (player:GetAttribute("Battery") or 0) / Config.BatteryMax
		local target = camera.CFrame * CFrame.new(0.6, -0.5, 0.2)
		-- in der Third-Person-Ansicht leuchtet die Lampe vom Kopf aus in Blickrichtung
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head and (camera.CFrame.Position - head.Position).Magnitude > 2 then
			local from = head.Position + camera.CFrame.RightVector * 0.6 + Vector3.new(0, -0.2, 0)
			target = CFrame.lookAt(from, from + camera.CFrame.LookVector)
		end
		lampPart.CFrame = lampPart.CFrame:Lerp(target, math.min(1, dt * 18))
		local flicker = battery < 0.15 and math.random() < 0.08
		lampLight.Enabled = on and not flicker
		lampPart.Spill.Enabled = on and not flicker
		lampLight.Brightness = 1.6 + 1.8 * math.clamp(battery * 2, 0, 1)
		-- das Kopflicht sehen nur die anderen
		local head = player.Character and player.Character:FindFirstChild("Head")
		local att = head and head:FindFirstChild("FlashlightAttachment")
		local headLight = att and att:FindFirstChild("Flashlight")
		if headLight then
			headLight.Enabled = false
		end

		-- Blickrichtung an den Server (für Die Puppe)
		lookAcc += dt
		if lookAcc > 0.15 and phase() == "Floor" then
			lookAcc = 0
			Remotes.Look:FireServer(camera.CFrame.Position, camera.CFrame.LookVector)
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		wantSprint = false
	end)
end

return Controls
end)

-- ---------------- Client/Jumpscare ----------------
__VFS.define({"Client", "Jumpscare"}, function(script, require)
-- Jumpscare: Die Kamera wird direkt vor das Gesicht des Monsters gerissen,
-- wackelt, das Bild blitzt rot – dann Schwarz.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(__VFS.Shared.Sounds)

local Jumpscare = {}

local FACE = {
	Bleiche = { part = "Head", dist = 2.6, up = 0.2 },
	Puppe = { part = "Head", dist = 1.9, up = 0 },
	Lauscher = { part = "Throat", dist = 3.2, up = 0.4 },
	Flackern = { part = "Core", dist = 7, up = 0 },
}

function Jumpscare.play(kind, model, UI, Controls)
	local cam = workspace.CurrentCamera
	local info = FACE[kind] or { part = "Head", dist = 3, up = 0 }
	local face = model and model:FindFirstChild(info.part, true)
	Controls.locked = true
	Sounds.play("Sting", cam)
	local scream = ({ Bleiche = "BleicheScream", Lauscher = "LauscherShriek", Flackern = "BleicheScream", Puppe = "LauscherShriek" })[kind]
	if scream then
		Sounds.play(scream, cam)
	end
	UI.flash(Color3.fromRGB(180, 0, 0), 0.6, 0.1)
	local oldType = cam.CameraType
	cam.CameraType = Enum.CameraType.Scriptable
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = os.clock() - t0
		local shake = CFrame.Angles((math.random() - 0.5) * 0.12, (math.random() - 0.5) * 0.12, (math.random() - 0.5) * 0.2)
		if face and face.Parent then
			local root = model.PrimaryPart or face
			local fwd = root.CFrame.LookVector
			local target = face.Position + Vector3.new(0, info.up, 0)
			local dist = info.dist * (1 - math.min(k, 1) * 0.35)
			local pos = target + fwd * dist
			cam.CFrame = CFrame.new(pos, target) * shake
		else
			cam.CFrame = cam.CFrame * shake
		end
		cam.FieldOfView = 55 + math.sin(k * 40) * 3
	end)
	task.wait(1.25)
	conn:Disconnect()
	UI.flash(Color3.new(0, 0, 0), 1.2, 0)
	cam.CameraType = oldType == Enum.CameraType.Scriptable and Enum.CameraType.Custom or oldType
	cam.FieldOfView = 70
	Controls.locked = false
end

return Jumpscare
end)

-- ---------------- Client/Main ----------------
__VFS.define({"Client", "Main"}, function(script, require)
-- ABWÄRTS · Client-Start: verbindet UI, Steuerung, Atmosphäre und Server-Ereignisse.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = __VFS.Shared
local Config = require(Shared.Config)

-- zuerst den schwarzen Startbildschirm zeigen (noch bevor der Server bereit ist)
local UI = require(script.Parent.UI)
UI.init()
UI.setHUDVisible(false)
UI.welcome()

local Remotes = require(Shared.Remotes)
local Sounds = require(Shared.Sounds)
local Controls = require(script.Parent.Controls)
local Atmosphere = require(script.Parent.Atmosphere)
local Jumpscare = require(script.Parent.Jumpscare)
local MonsterAnimator = require(script.Parent.MonsterAnimator)

local player = Players.LocalPlayer

Controls.start()
Atmosphere.start(UI, Controls)
MonsterAnimator.start()
-- Version anzeigen
local function showVersion()
	UI.version(ReplicatedStorage:GetAttribute("AbwaertsBuild"))
end
showVersion()
ReplicatedStorage:GetAttributeChangedSignal("AbwaertsBuild"):Connect(showVersion)

-- Kamera sauber an die eigene Figur hängen (kein seltsames Bild beim Laden)
local firstSpawn = true
local function onCharacter(char)
	local hum = char:WaitForChild("Humanoid", 10)
	local hrp = char:WaitForChild("HumanoidRootPart", 10)
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	if hum then
		cam.CameraSubject = hum
	end
	-- Kamera fest HINTER die Figur setzen, Blick in Laufrichtung.
	-- (Roblox übernimmt danach genau diese Blickrichtung.)
	if hrp then
		for _ = 1, 4 do
			task.wait()
			if not hrp.Parent then
				break
			end
			local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.1 then
				look = Vector3.new(0, 0, -1)
			end
			look = look.Unit
			local head = hrp.Position + Vector3.new(0, 2, 0)
			cam.CFrame = CFrame.lookAt(head - look * 8 + Vector3.new(0, 2.2, 0), head + look * 6)
		end
	end
	if firstSpawn then
		firstSpawn = false
		task.wait(0.3)
		UI.reveal()
	end
end
player.CharacterAdded:Connect(function(char)
	task.spawn(onCharacter, char)
end)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
-- Start in der Lobby: Lobby-Stimmung und Sound sofort an
if (player:GetAttribute("Phase") or "Lobby") == "Lobby" then
	Atmosphere.setPhase("Lobby", {})
end

local members = {}
local spectateIndex = 1
local lastState = nil

local function spectate(step)
	local cam = workspace.CurrentCamera
	local alive = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and table.find(members, p.UserId) and p:GetAttribute("Phase") == "Floor" then
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				table.insert(alive, hum)
			end
		end
	end
	if #alive == 0 then
		return
	end
	spectateIndex = ((spectateIndex - 1 + step) % #alive) + 1
	cam.CameraSubject = alive[spectateIndex]
	player.CameraMode = Enum.CameraMode.Classic
end

local function objectiveText(s)
	if not s then
		return ""
	end
	local parts = {}
	for _, t in ipairs(s.tasks or {}) do
		local mark = t.done and "✓ " or "□ "
		table.insert(parts, mark .. t.text)
	end
	return table.concat(parts, "     ")
end

Remotes.Notify.OnClientEvent:Connect(function(text, color, duration)
	UI.notify(text, color, duration)
end)

Remotes.State.OnClientEvent:Connect(function(s)
	lastState = s
	members = s.members or members
	UI.setFloor(s.floor .. "  ·  " .. string.upper(s.name or ""))
	UI.setObjective(objectiveText(s))
	UI.setTeam(string.format("Lebend: %d / %d", s.alive or 0, s.total or 0))
	UI.setDepart(s.depart)
end)

-- Unsichtbare Wand an der Aufzugtür: wer drin ist, bleibt drin,
-- bis er auf AUSSTEIGEN drückt (nur für den eigenen Spieler)
local barrier = nil
local function setBarrier(cab)
	if not cab then
		if barrier then
			barrier:Destroy()
			barrier = nil
		end
		return
	end
	if barrier and barrier:GetAttribute("Cab") == cab:GetFullName() then
		return
	end
	if barrier then
		barrier:Destroy()
	end
	local zone = cab:FindFirstChild("Zone")
	if not zone then
		return
	end
	local b = Instance.new("Part")
	b.Name = "AufzugWand"
	b.Anchored = true
	b.CanQuery = false
	b.CanTouch = false
	b.Transparency = 1
	b.Size = Vector3.new(zone.Size.X + 2, 14, 0.6)
	b.CFrame = zone.CFrame * CFrame.new(0, 2, -zone.Size.Z / 2 - 0.6)
	b:SetAttribute("Cab", cab:GetFullName())
	b.Parent = workspace
	barrier = b
end

UI.onElevatorCmd = function(cmd, value)
	Sounds.play("UIClick", workspace.CurrentCamera)
	if cmd == "leave" then
		setBarrier(nil)
	end
	Remotes.ElevatorCmd:FireServer(cmd, value)
end

Remotes.ElevatorUI.OnClientEvent:Connect(function(data)
	local ok, err = pcall(setBarrier, data and data.cab or nil)
	if not ok then
		warn("Aufzug-Wand:", err)
	end
	UI.elevator(data)
end)

Remotes.ShowNote.OnClientEvent:Connect(function(title, text)
	Sounds.play("PageTurn", workspace.CurrentCamera)
	UI.showNote(title, text)
end)

Remotes.Hide.OnClientEvent:Connect(function(on)
	UI.closet(on)
end)

Remotes.FlickerWarn.OnClientEvent:Connect(function(duration)
	Atmosphere.flickerWarn(duration)
end)

Remotes.Alarm.OnClientEvent:Connect(function(kind)
	if kind == "Bleiche" then
		UI.notify("ER HAT DICH GESEHEN. LAUF!", Color3.fromRGB(255, 50, 40), 2.5)
	end
	UI.flash(Color3.fromRGB(120, 0, 0), 0.4, 0.6)
end)

Remotes.Jumpscare.OnClientEvent:Connect(function(kind, model)
	UI.setHUDVisible(false)
	Jumpscare.play(kind, model, UI, Controls)
end)

UI.onSpectate = function(step)
	spectate(step)
end

UI.onRunCmd = function(cmd)
	Sounds.play("UIClick", workspace.CurrentCamera)
	UI.deathMenu(false)
	Remotes.RunCmd:FireServer(cmd)
end

Remotes.Phase.OnClientEvent:Connect(function(phase, info)
	info = info or {}
	UI.spectateButtons(phase == "Dead")
	if phase ~= "Failed" then
		UI.deathMenu(false)
		if phase == "Ride" or phase == "Lobby" then
			UI.clearTitle(0.6)
		end
	end
	Atmosphere.setPhase(phase, info)
	local cam = workspace.CurrentCamera
	if phase ~= "Dead" and player.Character then
		local hum = player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
	if phase == "Lobby" then
		UI.setHUDVisible(false)
		UI.elevator(nil)
		UI.setDepart(nil)
		UI.closet(false)
	elseif phase == "Ride" then
		UI.setHUDVisible(true)
		UI.closet(false)
		UI.elevator(nil)
		if info.up then
			UI.title("▲  NACH OBEN", "Der Aufzug fährt hinauf ...", "", { color = Color3.fromRGB(150, 255, 160), font = Enum.Font.Antique, hold = 4 })
		else
			UI.title("▼  " .. tostring(info.to), "Der Aufzug fährt hinab ...", "", { font = Enum.Font.Antique, hold = 3 })
		end
	elseif phase == "Floor" then
		UI.setHUDVisible(true)
		local def = Config.Floors[info.index or 1]
		UI.title(info.id or "", string.upper(info.name or ""), def and ("Etage " .. info.index .. " von " .. info.total) or "", { hold = 4 })
	elseif phase == "Dead" then
		UI.setHUDVisible(false)
		task.delay(1.6, function()
			if player:GetAttribute("Phase") == "Dead" then
				UI.title("DU BIST TOT", "Geholt von " .. tostring(info.killer), (UserInputService.TouchEnabled and "◀ ▶: den anderen zuschauen" or "Q / E: den anderen zuschauen") .. "  ·  Wenn sie weiterfahren, bist du wieder dabei", { black = true, blackFrom = 0, blackTo = 0.55, hold = 5 })
				spectate(0)
			end
		end)
	elseif phase == "Escaped" then
		UI.setHUDVisible(false)
		UI.title("ENTKOMMEN", "Ihr habt alle " .. tostring(info.floors) .. " Etagen überlebt ... vorerst.", "Zurück in die Lobby ...", {
			black = true,
			blackFrom = 1,
			blackTo = 0,
			fadeIn = 3,
			color = Color3.fromRGB(150, 255, 160),
			font = Enum.Font.Antique,
		})
		task.delay(8.5, function()
			UI.clearTitle(1)
		end)
	elseif phase == "Failed" then
		UI.setHUDVisible(false)
		task.delay(1.4, function()
			if player:GetAttribute("Phase") ~= "Failed" then
				return
			end
			UI.title("IHR SEID TOT", "Das Hotel behält euch auf Etage " .. tostring(info.floor) .. " ...", "Willst du es nochmal versuchen?", { black = true, blackFrom = 0.6, blackTo = 0.15, fadeIn = 2 })
			UI.deathMenu(true, info.floor)
		end)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if UI.noteOpen() and (input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		UI.closeNote()
		return
	end
	if processed then
		return
	end
	if player:GetAttribute("Phase") == "Dead" then
		if input.KeyCode == Enum.KeyCode.Q then
			spectate(-1)
		elseif input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 then
			spectate(1)
		end
	end
end)

-- HUD-Balken + getragene Sicherungen
game:GetService("RunService").Heartbeat:Connect(function()
	UI.setBars(Controls.getStamina(), (player:GetAttribute("Battery") or 0) / Config.BatteryMax, player:GetAttribute("Flashlight") == true)
	UI.setCarry(player:GetAttribute("Fuses") or 0)
	local _ = lastState
end)
end)

-- ---------------- Client/MonsterAnimator ----------------
__VFS.define({"Client", "MonsterAnimator"}, function(script, require)
-- Animiert die Monster lokal (nur auf deinem Bildschirm, darum flüssig).
--
-- Bleiche und Lauscher haben ein echtes Skelett: jedes Gelenk (Motor6D)
-- trägt eine "Role" (HipL, KneeL, ShoulderR, Jaw ...). Hier entsteht daraus
-- ein Gang: Beine heben sich, Knie knicken ein, Arme pendeln, der Kopf zuckt.
-- Ältere Teile mit "SwingAxis" (Flackern) schwingen einfach hin und her.
-- Die Puppe bewegt sich nie sichtbar – nur ihr Kopf zuckt manchmal.

local MonsterAnimator = {}

local tracked = {} -- model -> Zustand

-- setzt ein Gelenk (in Tests/Vorschau austauschbar)
function MonsterAnimator.write(joint, cf)
	joint.Transform = cf
end

local ID = CFrame.identity
local rot = CFrame.Angles
local sin, cos, abs, max = math.sin, math.cos, math.abs, math.max

local function track(model)
	if tracked[model] then
		return
	end
	local joints, roles = {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			local role = d:GetAttribute("Role")
			if role then
				roles[role] = roles[role] or {}
				table.insert(roles[role], d)
			elseif d:GetAttribute("SwingAxis") then
				table.insert(joints, {
					joint = d,
					axis = d:GetAttribute("SwingAxis"),
					amp = d:GetAttribute("SwingAmp") or 0.3,
					phase = d:GetAttribute("SwingPhase") or 0,
					speed = d:GetAttribute("SwingSpeed") or 1,
				})
			end
		end
	end
	tracked[model] = {
		kind = model:GetAttribute("Monster"),
		joints = joints,
		roles = roles,
		t = math.random() * 10,
		p = math.random() * 6,
		w = 0,
		tw = ID,
		twTarget = ID,
		twEnd = 0,
		nextTwitch = os.clock() + math.random() * 2,
		lastPos = nil, -- wird im ersten Frame gesetzt
	}
end

local function set(s, role, cf)
	local list = s.roles[role]
	if list then
		for _, j in ipairs(list) do
			MonsterAnimator.write(j, cf)
		end
	end
end

-- Kopf zuckt ruckartig in seltsame Winkel und bleibt kurz so stehen
local function twitch(s, t, dt, strength)
	if t > s.nextTwitch then
		local function r(a)
			return (math.random() * 2 - 1) * a * strength
		end
		s.twTarget = rot(r(0.45), r(0.6), r(0.75))
		s.twEnd = t + 0.12 + math.random() * 0.5
		s.nextTwitch = t + 0.7 + math.random() * 3
	end
	local target = t < s.twEnd and s.twTarget or ID
	s.tw = s.tw:Lerp(target, math.min(1, dt * 28))
	return s.tw
end

local function animateBleiche(s, t, dt, speed)
	-- Schrittfrequenz passt zur Geschwindigkeit, damit die Füße nicht "rutschen"
	s.p += dt * (1.1 + speed * 0.34)
	local p, w = s.p, s.w
	local sp, cp = sin(p), cos(p)
	local breathe = sin(t * 1.15)

	-- Körper: wippt bei jedem Schritt, beugt sich beim Rennen weit vor
	set(s, "Body", CFrame.new(0, abs(cp) * 0.28 * w - 0.12 * w, 0) * rot(-0.16 * w + breathe * 0.02, sp * 0.08 * w, sp * 0.08 * w))
	set(s, "Spine", rot(breathe * 0.03 - 0.05 * w, -sp * 0.09 * w, 0))
	set(s, "Chest", rot(breathe * 0.05, -sp * 0.12 * w, -sp * 0.04 * w))

	for _, side in ipairs({ "L", "R" }) do
		local ph = side == "L" and 0 or math.pi
		local sn, cs = sin(p + ph), cos(p + ph)
		local swingUp = max(0, cs) -- Bein schwingt gerade nach vorn
		-- Beine
		set(s, "Hip" .. side, rot(sn * 0.62 * w, 0, 0))
		set(s, "Knee" .. side, rot(-(0.08 + swingUp * 1.05) * w, 0, 0))
		set(s, "Ankle" .. side, rot((swingUp * 0.45 - sn * 0.28) * w, 0, 0))
		-- Arme pendeln schlaff und gegengleich, im Stehen leichtes Zittern
		local dangle = sin(t * 0.9 + ph) * 0.05
		set(s, "Shoulder" .. side, rot(-sn * 0.5 * w + dangle, 0, (side == "L" and -1 or 1) * (0.04 + abs(sn) * 0.06 * w)))
		set(s, "Elbow" .. side, rot(0.12 + (0.2 + max(0, -sn) * 0.4) * w, 0, 0))
		set(s, "Wrist" .. side, rot(sin(p * 2 + ph) * 0.18 * w + sin(t * 1.7 + ph) * 0.05, 0, 0))
		-- Finger zucken ständig
		set(s, "Finger" .. side, rot(0.08 + sin(t * 9 + ph * 3) * 0.1 + (math.random() < 0.02 and 0.3 or 0), 0, 0))
	end

	-- Kopf: neigt sich zur Seite, zuckt ruckartig
	local tw = twitch(s, t, dt, 1)
	set(s, "Neck", rot(0, sp * 0.06 * w, sin(t * 0.6) * 0.12) * tw)
	set(s, "Head", rot(sin(t * 0.8) * 0.05, 0, sin(t * 0.45) * 0.18) * tw)
	-- Kiefer: hängt offen, klappt beim Rennen weit auf und zittert
	local open = 0.18 + (sin(t * 0.7) * 0.5 + 0.5) * 0.25 + w * 0.35 + (math.random() - 0.5) * 0.06
	set(s, "Jaw", rot(-open, 0, 0))
end

local function animateLauscher(s, t, dt, speed)
	s.p += dt * (1.6 + speed * 0.55)
	local p, w = s.p, s.w
	local sp, cp = sin(p), cos(p)
	-- Körper: tief am Boden, ruckelt bei jedem Schritt
	set(s, "Body", CFrame.new(0, abs(sp) * 0.18 * w + sin(t * 2.1) * 0.05, 0) * rot(sin(t * 1.7) * 0.03, sp * 0.06 * w, cp * 0.06 * w))
	-- Beine diagonal: FL+BR zusammen, FR+BL zusammen
	for _, l in ipairs({ { "FL", -1, 0 }, { "BR", 1, 0 }, { "FR", 1, math.pi }, { "BL", -1, math.pi } }) do
		local id, side, ph = l[1], l[2], l[3]
		local sn, cs = sin(p + ph), cos(p + ph)
		local lift = max(0, cs) * 0.5 * w
		local tremble = sin(t * 23 + ph * 2) * 0.015
		set(s, "Leg" .. id, rot(0, side * sn * 0.42 * w + tremble, side * lift))
		set(s, "Shin" .. id, rot(0, 0, -side * lift * 0.7))
	end
	-- Hals sucht hin und her (er ist blind und "lauscht")
	local tw = twitch(s, t, dt, 0.6)
	set(s, "Neck", rot(sin(t * 1.3) * 0.1, sin(t * 0.9) * 0.22, sin(t * 0.5) * 0.1) * tw)
	-- Kiefer klappern
	local open = 0.08 + abs(sin(t * (6 + w * 6))) * (0.18 + w * 0.25)
	set(s, "JawL", rot(0, open, 0))
	set(s, "JawR", rot(0, -open, 0))
end

-- Für die Vorschau: Pose zu einem Zeitpunkt berechnen
function MonsterAnimator.pose(model, phase, w, t)
	track(model)
	local s = tracked[model]
	s.p, s.w = phase, w
	s.nextTwitch = math.huge
	if s.kind == "Bleiche" then
		animateBleiche(s, t, 0, 0)
	elseif s.kind == "Lauscher" then
		animateLauscher(s, t, 0, 0)
	end
	tracked[model] = nil
end

function MonsterAnimator.start()
	local RunService = game:GetService("RunService")
	local function scan(inst)
		if inst:IsA("Model") and inst:GetAttribute("Monster") then
			task.defer(track, inst)
		end
	end
	for _, d in ipairs(workspace:GetDescendants()) do
		scan(d)
	end
	workspace.DescendantAdded:Connect(scan)

	RunService.Stepped:Connect(function(_, dt)
		local t = os.clock()
		for model, s in pairs(tracked) do
			if not model.Parent then
				tracked[model] = nil
			else
				local speed = model:GetAttribute("Speed") or 0
				-- tatsächliche Bewegung messen (falls das Attribut hinterherhinkt)
				local root = model.PrimaryPart
				if root and s.lastPos and dt > 0 then
					local moved = (root.Position - s.lastPos) * Vector3.new(1, 0, 1)
					speed = math.max(speed * 0.5, moved.Magnitude / dt)
				end
				s.lastPos = root and root.Position
				speed = math.min(speed, 40)
				local wTarget = math.clamp(speed / 7, 0, 1)
				s.w += (wTarget - s.w) * math.min(1, dt * 5)

				local ok, err = pcall(function()
					if s.kind == "Bleiche" then
						animateBleiche(s, t, dt, speed)
					elseif s.kind == "Lauscher" then
						animateLauscher(s, t, dt, speed)
					elseif s.kind == "Puppe" then
						set(s, "Head", twitch(s, t, dt, 1.3))
					end
				end)
				if not ok then
					tracked[model] = nil
					warn("MonsterAnimator:", err)
				end

				-- alte Schwing-Gelenke (Flackern)
				local gait = model:GetAttribute("Gait") or 0
				local moving = math.clamp(speed / 10, 0, 1.6)
				s.t += dt * (gait * (0.25 + moving))
				for _, j in ipairs(s.joints) do
					local a
					if gait <= 0 then
						a = sin(t * j.speed * 2 + j.phase) * j.amp
					else
						a = sin(s.t * j.speed + j.phase) * j.amp * (0.15 + moving)
					end
					if j.axis == "X" then
						j.joint.Transform = rot(a, 0, 0)
					elseif j.axis == "Y" then
						j.joint.Transform = rot(0, a, 0)
					else
						j.joint.Transform = rot(0, 0, a)
					end
				end
			end
		end
	end)
end

return MonsterAnimator
end)

-- ---------------- Client/UI ----------------
__VFS.define({"Client", "UI"}, function(script, require)
-- Benutzeroberfläche: HUD, Meldungen, Aufzug-Countdown, Notizen,
-- Todes-/Sieg-Bildschirme. Alles im Code gebaut, keine Bild-Assets nötig.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(__VFS.Shared.Config)

local UI = {}

local player = Players.LocalPlayer
local gui
local refs = {}

local RED = Color3.fromRGB(200, 30, 30)
local BONE = Color3.fromRGB(225, 214, 190)
local DIM = Color3.fromRGB(150, 140, 120)

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function label(parent, props)
	local base = {
		BackgroundTransparency = 1,
		TextColor3 = BONE,
		Font = Enum.Font.SpecialElite,
		TextScaled = true,
		Text = "",
	}
	for k, v in pairs(props) do
		base[k] = v
	end
	return new("TextLabel", base, parent)
end

local function tween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function bar(parent, name, pos, color, icon)
	local frame = new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(220, 14),
		Position = pos,
		BackgroundColor3 = Color3.fromRGB(10, 10, 10),
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, frame)
	new("UIStroke", { Color = Color3.fromRGB(60, 50, 40), Thickness = 1 }, frame)
	local fill = new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, frame)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, fill)
	label(frame, {
		Size = UDim2.new(0, 120, 1, 4),
		Position = UDim2.new(0, -128, 0, -2),
		Text = icon,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = DIM,
		Font = Enum.Font.Code,
	})
	return fill
end

function UI.init()
	gui = new("ScreenGui", {
		Name = "AbwaertsUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 5,
	}, player:WaitForChild("PlayerGui"))

	-- Vignette: weicher dunkler Rahmen aus vier Verläufen (ohne Bild-Asset),
	-- wird stärker, wenn ein Monster in der Nähe ist
	local edges = new("Frame", { Name = "Edges", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	local function edge(rot, size, pos)
		local f = new("Frame", {
			Size = size,
			Position = pos,
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
		}, edges)
		new("UIGradient", {
			Rotation = rot,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, f)
		return f
	end
	edge(0, UDim2.fromScale(0.28, 1), UDim2.fromScale(0, 0))
	edge(180, UDim2.fromScale(0.28, 1), UDim2.fromScale(0.72, 0))
	edge(90, UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0))
	edge(-90, UDim2.fromScale(1, 0.3), UDim2.fromScale(0, 0.7))
	refs.edges = edges
	local redTint = new("Frame", {
		Name = "RedTint",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(120, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, gui)
	refs.redTint = redTint

	-- HUD
	local hud = new("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
	refs.hud = hud
	refs.floor = label(hud, {
		Size = UDim2.fromOffset(420, 34),
		Position = UDim2.fromOffset(24, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Enum.Font.Antique,
		TextColor3 = Color3.fromRGB(220, 170, 90),
	})
	refs.objective = label(hud, {
		Size = UDim2.fromOffset(520, 22),
		Position = UDim2.fromOffset(24, 54),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = DIM,
	})
	refs.carry = label(hud, {
		Size = UDim2.fromOffset(520, 20),
		Position = UDim2.fromOffset(24, 78),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(255, 200, 80),
	})
	local bars = new("Frame", {
		Size = UDim2.fromOffset(360, 60),
		Position = UDim2.new(0, 20, 1, -78),
		BackgroundTransparency = 1,
	}, hud)
	refs.stamina = bar(bars, "Stamina", UDim2.fromOffset(130, 8), Color3.fromRGB(190, 180, 160), "AUSDAUER")
	refs.battery = bar(bars, "Battery", UDim2.fromOffset(130, 34), Color3.fromRGB(120, 220, 110), UserInputService.TouchEnabled and "AKKU" or "AKKU [F]")
	refs.crosshair = new("Frame", {
		Size = UDim2.fromOffset(4, 4),
		Position = UDim2.new(0.5, -2, 0.5, -2),
		BackgroundColor3 = BONE,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
	}, hud)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, refs.crosshair)
	refs.team = label(hud, {
		Size = UDim2.fromOffset(300, 20),
		Position = UDim2.new(1, -324, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = DIM,
	})
	refs.depart = label(hud, {
		Size = UDim2.new(0.6, 0, 0, 44),
		Position = UDim2.new(0.2, 0, 0, 110),
		TextColor3 = Color3.fromRGB(140, 255, 150),
		Font = Enum.Font.Antique,
		Visible = false,
	})

	-- Meldungen
	local notes = new("Frame", {
		Name = "Notify",
		Size = UDim2.new(0.6, 0, 0, 200),
		Position = UDim2.new(0.2, 0, 0.68, 0),
		BackgroundTransparency = 1,
	}, gui)
	new("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 4),
	}, notes)
	refs.notify = notes

	-- Aufzug: große Personenanzeige, Countdown und (für den Ersten) Auswahl
	local ele = new("Frame", {
		Name = "Elevator",
		Size = UDim2.fromOffset(460, 236),
		Position = UDim2.new(0.5, -230, 0, 30),
		BackgroundColor3 = Color3.fromRGB(16, 8, 6),
		BackgroundTransparency = 0.15,
		Visible = false,
	}, gui)
	new("UIStroke", { Color = Color3.fromRGB(196, 140, 60), Thickness = 3 }, ele)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, ele)
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(90, 16, 16), Color3.fromRGB(20, 6, 6)),
		Rotation = 90,
	}, ele)
	label(ele, { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 6), Font = Enum.Font.Antique, TextColor3 = Color3.fromRGB(220, 170, 90), Text = "▼  AUFZUG NACH UNTEN  ▼" })
	refs.eleCount = label(ele, {
		Size = UDim2.new(0, 200, 0, 66),
		Position = UDim2.fromOffset(14, 30),
		Font = Enum.Font.Creepster,
		TextColor3 = Color3.fromRGB(255, 200, 90),
		TextStrokeTransparency = 0.3,
		TextStrokeColor3 = Color3.fromRGB(140, 30, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	refs.eleTime = label(ele, {
		Size = UDim2.new(0, 220, 0, 66),
		Position = UDim2.new(1, -234, 0, 30),
		Font = Enum.Font.Creepster,
		TextColor3 = Color3.fromRGB(255, 90, 60),
		TextStrokeTransparency = 0.3,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	refs.eleNames = label(ele, { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 100), TextColor3 = BONE })
	refs.eleTitle = label(ele, { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 126), TextColor3 = Color3.fromRGB(220, 180, 100) })
	-- Knöpfe: Personenzahl 1–6 und STARTEN (nur für den Ersten im Aufzug)
	local row = new("Frame", { Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 150), BackgroundTransparency = 1 }, ele)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
	}, row)
	refs.eleButtons = {}
	for n = 1, 6 do
		local b = new("TextButton", {
			Name = "N" .. n,
			Size = UDim2.fromOffset(52, 40),
			BackgroundColor3 = Color3.fromRGB(40, 20, 14),
			Text = tostring(n),
			TextColor3 = Color3.fromRGB(255, 220, 160),
			Font = Enum.Font.Creepster,
			TextScaled = true,
			AutoButtonColor = true,
			LayoutOrder = n,
		}, row)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
		new("UIStroke", { Color = Color3.fromRGB(196, 140, 60), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		b.MouseButton1Click:Connect(function()
			if UI.onElevatorCmd then
				UI.onElevatorCmd("capacity", n)
			end
		end)
		refs.eleButtons[n] = b
	end
	refs.eleStart = new("TextButton", {
		Name = "Start",
		Size = UDim2.new(1, -20, 0, 34),
		Position = UDim2.fromOffset(10, 196),
		BackgroundColor3 = Color3.fromRGB(150, 24, 18),
		Text = "▶  STARTEN",
		TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.Creepster,
		TextScaled = true,
	}, ele)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, refs.eleStart)
	new("UIStroke", { Color = Color3.fromRGB(255, 120, 80), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, refs.eleStart)
	refs.eleStart.MouseButton1Click:Connect(function()
		if UI.onElevatorCmd then
			UI.onElevatorCmd("start")
		end
	end)
	refs.eleLeave = new("TextButton", {
		Name = "Leave",
		Size = UDim2.fromOffset(150, 30),
		Position = UDim2.new(0.5, -75, 1, 8),
		BackgroundColor3 = Color3.fromRGB(30, 30, 30),
		Text = "✖  AUSSTEIGEN",
		TextColor3 = Color3.fromRGB(235, 225, 200),
		Font = Enum.Font.Creepster,
		TextScaled = true,
	}, ele)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, refs.eleLeave)
	new("UIStroke", { Color = Color3.fromRGB(196, 140, 60), Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, refs.eleLeave)
	refs.eleLeave.MouseButton1Click:Connect(function()
		if UI.onElevatorCmd then
			UI.onElevatorCmd("leave")
		end
	end)
	refs.eleRow = row
	refs.ele = ele

	-- Notiz
	local note = new("Frame", {
		Name = "Note",
		Size = UDim2.fromOffset(520, 380),
		Position = UDim2.new(0.5, -260, 0.5, -190),
		BackgroundColor3 = Color3.fromRGB(196, 184, 150),
		Visible = false,
		Rotation = -1.5,
	}, gui)
	new("UIStroke", { Color = Color3.fromRGB(70, 50, 30), Thickness = 2 }, note)
	refs.noteTitle = label(note, { Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 16), TextColor3 = Color3.fromRGB(60, 20, 10) })
	refs.noteText = label(note, {
		Size = UDim2.new(1, -50, 1, -110),
		Position = UDim2.fromOffset(25, 64),
		TextColor3 = Color3.fromRGB(40, 30, 24),
		TextScaled = false,
		TextSize = 20,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
	label(note, { Size = UDim2.new(1, -40, 0, 22), Position = UDim2.new(0, 20, 1, -36), TextColor3 = Color3.fromRGB(90, 70, 50), Text = "[E] oder Klick zum Schließen" })
	refs.note = note

	refs.version = label(gui, {
		Size = UDim2.fromOffset(240, 16),
		Position = UDim2.new(1, -250, 1, -20),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(120, 100, 90),
		TextTransparency = 0.3,
		Font = Enum.Font.SourceSans,
	})

	-- Puls / Herz (unten links über den Balken)
	local heartFrame = new("Frame", {
		Name = "Puls",
		Size = UDim2.fromOffset(220, 44),
		Position = UDim2.new(0, 20, 1, -130),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local heart = label(heartFrame, {
		Size = UDim2.fromOffset(44, 44),
		Text = "♥",
		Font = Enum.Font.SourceSansBold,
		TextColor3 = Color3.fromRGB(220, 20, 20),
		TextStrokeTransparency = 0.4,
	})
	refs.heartScale = new("UIScale", {}, heart)
	refs.heartBpm = label(heartFrame, {
		Size = UDim2.fromOffset(170, 30),
		Position = UDim2.fromOffset(50, 7),
		Font = Enum.Font.Creepster,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(230, 150, 130),
	})
	refs.heartFrame = heartFrame

	-- Todes-Menü: nochmal oder zurück in die Lobby (man wird NICHT automatisch zurückgeschickt)
	local death = new("Frame", {
		Name = "Tod",
		Size = UDim2.fromOffset(460, 130),
		Position = UDim2.new(0.5, -230, 0.5, 110),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 20,
	}, gui)
	local function deathButton(text, y, color, cmd)
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, 54),
			Position = UDim2.fromOffset(0, y),
			BackgroundColor3 = color,
			Text = text,
			TextColor3 = Color3.new(1, 1, 1),
			Font = Enum.Font.Creepster,
			TextScaled = true,
			ZIndex = 21,
		}, death)
		new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
		new("UIStroke", { Color = Color3.fromRGB(255, 140, 90), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		b.MouseButton1Click:Connect(function()
			if UI.onRunCmd then
				UI.onRunCmd(cmd)
			end
		end)
		return b
	end
	refs.deathRetry = deathButton("▶  NOCHMAL", 0, Color3.fromRGB(140, 20, 16), "retry")
	deathButton("⌂  ZURÜCK ZUR LOBBY", 68, Color3.fromRGB(36, 30, 28), "lobby")
	refs.death = death

	-- Großer Zentraltext (Etage, Tod, Sieg ...)
	local center = new("Frame", {
		Name = "Center",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, gui)
	refs.center = center
	refs.bigTitle = label(center, {
		Size = UDim2.new(0.8, 0, 0, 130),
		Position = UDim2.new(0.1, 0, 0.5, -130),
		Font = Enum.Font.Creepster,
		TextColor3 = RED,
		TextTransparency = 1,
	})
	refs.subTitle = label(center, {
		Size = UDim2.new(0.7, 0, 0, 38),
		Position = UDim2.new(0.15, 0, 0.5, 8),
		TextColor3 = BONE,
		TextTransparency = 1,
	})
	refs.hint = label(center, {
		Size = UDim2.new(0.7, 0, 0, 26),
		Position = UDim2.new(0.15, 0, 0.5, 56),
		TextColor3 = DIM,
		TextTransparency = 1,
	})

	-- weicher dunkler Schatten nur hinter der Schrift (oben und unten ausgeblendet)
	refs.band = new("Frame", {
		Name = "Schatten",
		Size = UDim2.new(1, 0, 0, 340),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, -20),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 0,
	}, center)
	new("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.25),
			NumberSequenceKeypoint.new(0.7, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, refs.band)
	for _, l in ipairs({ refs.bigTitle, refs.subTitle, refs.hint }) do
		l.TextStrokeColor3 = Color3.new(0, 0, 0)
		l.TextStrokeTransparency = 1
		l.ZIndex = 2
	end

	-- Blitz (Jumpscare, Treffer)
	refs.flash = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10,
	}, gui)

	-- Schrank-Ansicht: dunkle Lamellen
	local closet = new("Frame", { Name = "Closet", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	for i = 0, 7 do
		new("Frame", {
			Size = UDim2.new(1, 0, 0.085, 0),
			Position = UDim2.new(0, 0, i * 0.125, 0),
			BackgroundColor3 = Color3.fromRGB(12, 8, 6),
			BorderSizePixel = 0,
		}, closet)
	end
	label(closet, {
		Size = UDim2.new(0.5, 0, 0, 26),
		Position = UDim2.new(0.25, 0, 0.9, 0),
		Text = UserInputService.TouchEnabled and "Du versteckst dich ...  Tippe auf „Rauskommen“" or "Du versteckst dich ...  [E] Rauskommen",
		TextColor3 = DIM,
		ZIndex = 2,
	})
	refs.closet = closet

	-- Zuschauen nach dem Tod: Pfeil-Knöpfe (für Handy, Tablet und Maus)
	local spec = new("Frame", {
		Name = "Zuschauen",
		Size = UDim2.fromOffset(300, 64),
		Position = UDim2.new(0.5, -150, 1, -150),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local function specButton(text, x, step)
		local b = new("TextButton", {
			Size = UDim2.fromOffset(110, 64),
			Position = UDim2.fromOffset(x, 0),
			BackgroundColor3 = Color3.fromRGB(30, 12, 10),
			BackgroundTransparency = 0.2,
			Text = text,
			TextColor3 = BONE,
			Font = Enum.Font.SourceSansBold,
			TextScaled = true,
		}, spec)
		new("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
		new("UIStroke", { Color = Color3.fromRGB(196, 140, 60), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		b.MouseButton1Click:Connect(function()
			if UI.onSpectate then
				UI.onSpectate(step)
			end
		end)
	end
	specButton("◀", 0, -1)
	specButton("▶", 190, 1)
	refs.spec = spec

	-- Alles an die Bildschirmgröße anpassen (Handy, Tablet, Laptop, großer Monitor)
	local function anchorize(o)
		local pos, size = o.Position, o.Size
		local ax, ay = 0, 0
		local ox, oy = pos.X.Offset, pos.Y.Offset
		if pos.X.Scale == 0.5 then
			ax, ox = 0.5, ox + size.X.Offset / 2
		elseif pos.X.Scale == 1 then
			ax, ox = 1, ox + size.X.Offset
		end
		if pos.Y.Scale == 0.5 then
			ay, oy = 0.5, oy + size.Y.Offset / 2
		elseif pos.Y.Scale == 1 then
			ay, oy = 1, oy + size.Y.Offset
		end
		o.AnchorPoint = Vector2.new(ax, ay)
		o.Position = UDim2.new(pos.X.Scale, ox, pos.Y.Scale, oy)
	end
	local scaled = {}
	local function scan(container)
		for _, o in ipairs(container:GetChildren()) do
			if o:IsA("GuiObject") and o.Size.X.Scale == 0 and o.Size.Y.Scale == 0 then
				anchorize(o)
				table.insert(scaled, { ui = new("UIScale", { Name = "AutoScale" }, o), o = o, pos = o.Position })
			end
		end
	end
	scan(gui)
	scan(refs.hud)
	local function rescale()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local sc = math.clamp(math.min(vp.X / 1280, vp.Y / 720) * 1.1, 0.55, 1.15)
		UI.scale = sc
		for _, e in ipairs(scaled) do
			e.ui.Scale = sc
			-- auch der Abstand zum Rand wird mitskaliert
			e.o.Position = UDim2.new(e.pos.X.Scale, e.pos.X.Offset * sc, e.pos.Y.Scale, e.pos.Y.Offset * sc)
		end
		-- großer Titel in der Mitte
		refs.bigTitle.Size = UDim2.new(0.9, 0, 0, 130 * sc)
		refs.bigTitle.Position = UDim2.new(0.05, 0, 0.5, -130 * sc)
		refs.subTitle.Size = UDim2.new(0.9, 0, 0, 38 * sc)
		refs.subTitle.Position = UDim2.new(0.05, 0, 0.5, 8 * sc)
		refs.hint.Size = UDim2.new(0.9, 0, 0, 26 * sc)
		refs.hint.Position = UDim2.new(0.05, 0, 0.5, 56 * sc)
		refs.band.Size = UDim2.new(1, 0, 0, 340 * sc)
		refs.band.Position = UDim2.new(0, 0, 0.5, -20 * sc)
	end
	rescale()
	local function hookCamera()
		local cam = workspace.CurrentCamera
		if cam then
			cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
		end
		rescale()
	end
	hookCamera()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hookCamera)
	return gui
end

function UI.spectateButtons(show)
	refs.spec.Visible = show
end

function UI.setHUDVisible(on)
	refs.hud.Visible = on
end

function UI.setFloor(text)
	refs.floor.Text = text
end

function UI.setObjective(text)
	refs.objective.Text = text
end

function UI.setCarry(n)
	refs.carry.Text = n > 0 and ("Du trägst " .. n .. (n == 1 and " Sicherung" or " Sicherungen") .. " – bring sie zum Kasten!") or ""
end

function UI.setTeam(text)
	refs.team.Text = text
end

function UI.setDepart(secs)
	refs.depart.Visible = secs ~= nil
	if secs then
		refs.depart.Text = "AUFZUG FÄHRT IN " .. secs .. "s – ALLE REIN!"
		refs.depart.TextColor3 = secs <= 5 and Color3.fromRGB(255, 90, 70) or Color3.fromRGB(140, 255, 150)
	end
end

function UI.setBars(stamina, battery, lampOn)
	refs.stamina.Size = UDim2.fromScale(math.clamp(stamina, 0, 1), 1)
	refs.battery.Size = UDim2.fromScale(math.clamp(battery, 0, 1), 1)
	refs.battery.BackgroundColor3 = battery < 0.2 and Color3.fromRGB(220, 70, 50) or (lampOn and Color3.fromRGB(150, 240, 130) or Color3.fromRGB(80, 130, 80))
end

function UI.notify(text, color, duration)
	if not text or text == "" then
		return
	end
	local l = label(refs.notify, {
		Size = UDim2.new(1, 0, 0, 26),
		Text = text,
		TextColor3 = color or BONE,
		TextTransparency = 1,
		TextStrokeTransparency = 0.4,
	})
	tween(l, 0.3, { TextTransparency = 0 })
	task.delay(duration or 3, function()
		tween(l, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.7)
		l:Destroy()
	end)
	local list = refs.notify:GetChildren()
	local count = 0
	for _, c in ipairs(list) do
		if c:IsA("TextLabel") then
			count += 1
		end
	end
	if count > 5 then
		for _, c in ipairs(list) do
			if c:IsA("TextLabel") then
				c:Destroy()
				break
			end
		end
	end
end

function UI.elevator(data)
	if not data then
		refs.ele.Visible = false
		return
	end
	refs.ele.Visible = true
	local cap = data.capacity
	refs.eleCount.Text = cap and string.format("%d / %d", data.count, cap) or string.format("%d / ?", data.count)
	local full = cap and data.count >= cap
	refs.eleCount.TextColor3 = full and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 200, 90)
	if data.seconds then
		refs.eleTime.Text = string.format("%02ds", data.seconds)
		refs.eleTime.TextColor3 = data.seconds <= 5 and Color3.fromRGB(255, 70, 50) or Color3.fromRGB(255, 170, 90)
	else
		refs.eleTime.Text = "--"
	end
	refs.eleNames.Text = table.concat(data.names or {}, "  ·  ")
	local host = data.isHost
	refs.eleRow.Visible = host
	refs.eleStart.Visible = host
	refs.ele.Size = UDim2.fromOffset(460, host and 236 or 152)
	if host then
		refs.eleTitle.Text = cap and "Alle da? Dann drück STARTEN!" or "Wie viele Leute sollen mitfahren?"
		for n, b in ipairs(refs.eleButtons) do
			local chosen = cap == n
			b.BackgroundColor3 = chosen and Color3.fromRGB(200, 140, 40) or Color3.fromRGB(40, 20, 14)
			b.TextColor3 = chosen and Color3.fromRGB(20, 8, 4) or Color3.fromRGB(255, 220, 160)
		end
	else
		refs.eleTitle.Text = cap and "Warte auf die anderen ..." or (tostring(data.host) .. " wählt die Personenzahl ...")
	end
end

function UI.showNote(title, text)
	refs.noteTitle.Text = title
	refs.noteText.Text = text
	refs.note.Visible = true
	refs.note.Rotation = math.random(-25, 25) / 10
end

function UI.noteOpen()
	return refs.note.Visible
end

function UI.closeNote()
	refs.note.Visible = false
end

function UI.closet(on)
	refs.closet.Visible = on
	refs.crosshair.Visible = not on
end

function UI.flash(color, duration, from)
	refs.flash.BackgroundColor3 = color or Color3.new(1, 1, 1)
	refs.flash.BackgroundTransparency = from or 0
	tween(refs.flash, duration or 0.5, { BackgroundTransparency = 1 })
end

-- Angst-Effekt (0..1)
function UI.fear(a)
	refs.edges.Visible = true
	for _, e in ipairs(refs.edges:GetChildren()) do
		e.BackgroundTransparency = 0.55 - a * 0.5
	end
	refs.redTint.BackgroundTransparency = 1 - a * 0.18
end

-- Großer Text in der Mitte
function UI.title(big, sub, hint, opts)
	opts = opts or {}
	refs.bigTitle.Text = big or ""
	refs.subTitle.Text = sub or ""
	refs.hint.Text = hint or ""
	refs.bigTitle.TextColor3 = opts.color or RED
	refs.bigTitle.Font = opts.font or Enum.Font.Creepster
	refs.subTitle.Font = opts.subFont or Enum.Font.SpecialElite
	refs.subTitle.TextColor3 = opts.subColor or BONE
	if opts.black then
		refs.center.BackgroundTransparency = opts.blackFrom or 0
		tween(refs.center, opts.fadeIn or 0.6, { BackgroundTransparency = opts.blackTo or 0 })
	end
	tween(refs.bigTitle, 0.8, { TextTransparency = 0, TextStrokeTransparency = 0.35 })
	tween(refs.subTitle, 1.2, { TextTransparency = 0, TextStrokeTransparency = 0.3 })
	tween(refs.hint, 1.6, { TextTransparency = 0, TextStrokeTransparency = 0.4 })
	tween(refs.band, 0.8, { BackgroundTransparency = 0 })
	if opts.hold then
		local token = {}
		refs.titleToken = token
		task.delay(opts.hold, function()
			if refs.titleToken == token then
				UI.clearTitle()
			end
		end)
	end
end

function UI.clearTitle(fade)
	refs.titleToken = nil
	tween(refs.bigTitle, fade or 1, { TextTransparency = 1, TextStrokeTransparency = 1 })
	tween(refs.subTitle, fade or 1, { TextTransparency = 1, TextStrokeTransparency = 1 })
	tween(refs.hint, fade or 1, { TextTransparency = 1, TextStrokeTransparency = 1 })
	tween(refs.band, fade or 1, { BackgroundTransparency = 1 })
	tween(refs.center, fade or 1, { BackgroundTransparency = 1 })
end

function UI.welcome()
	-- langsam aus dem Schwarz auftauchender Titel, bleibt lange stehen
	local scale = refs.bigTitle:FindFirstChildOfClass("UIScale") or new("UIScale", {}, refs.bigTitle)
	scale.Scale = 1.35
	UI.title(Config.GameTitle, Config.HotelName .. "  ·  SEIT 1987 GESCHLOSSEN", "Geht zusammen in einen Aufzug (bis zu " .. Config.MaxParty .. " Spieler). Er fährt nur nach unten ...", {
		black = true,
		blackFrom = 0,
		blackTo = 0, -- bleibt schwarz, bis deine Figur da ist (UI.reveal)
		hold = 11,
		subFont = Enum.Font.Antique,
		subColor = Color3.fromRGB(220, 175, 100),
	})
	tween(scale, 6, { Scale = 1 }, Enum.EasingStyle.Sine)
	-- der Titel "atmet" (leichtes Flackern)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < 10 do
			refs.bigTitle.TextTransparency = math.random() < 0.06 and 0.6 or 0
			task.wait(0.08)
		end
	end)
end

-- Figur ist geladen: Schwarz langsam aufziehen
function UI.reveal()
	-- Hintergrund ganz klar, die Schrift bleibt dank Umrandung und Schatten gut lesbar
	if refs.center.BackgroundTransparency < 1 then
		tween(refs.center, 2, { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	end
end

-- kleine Versionsanzeige unten rechts (damit man sieht, ob das Update drin ist)
function UI.version(text)
	refs.version.Text = text and ("Version " .. text) or ""
end

-- Puls-Anzeige (unten links): sichtbar, wenn ein Monster in der Nähe ist
function UI.pulse(fear, bpm)
	local show = fear > 0.1
	refs.heartFrame.Visible = show
	if show then
		refs.heartBpm.Text = string.format("PULS  %d", math.floor(bpm))
		refs.heartBpm.TextColor3 = fear > 0.6 and Color3.fromRGB(255, 60, 50) or Color3.fromRGB(230, 150, 130)
	end
end

-- ein Herzschlag: Herz springt, Bildrand blitzt rot
function UI.beat(fear)
	refs.heartScale.Scale = 1.45
	tween(refs.heartScale, 0.25, { Scale = 1 })
	refs.redTint.BackgroundTransparency = 1 - fear * 0.32
	tween(refs.redTint, 0.35, { BackgroundTransparency = 1 - fear * 0.12 })
end

-- Menü nach dem Tod aller Spieler
function UI.deathMenu(show, floorId)
	refs.death.Visible = show
	if show then
		refs.deathRetry.Text = "▶  NOCHMAL  (" .. tostring(floorId or "?") .. ")"
	end
end

return UI
end)

-- Start
local ok, err = xpcall(function()
	__VFS.require(__VFS.node({"Client", "Main"}))
end, function(e)
	return tostring(e) .. "\n" .. debug.traceback("", 2):sub(1, 400)
end)
if ok then
	__REPORT("ABWÄRTS CLIENT läuft ✓  (Version " .. __BUILD .. ")", false)
	-- grüne Statusanzeige nach ein paar Sekunden ausblenden
	task.delay(10, function()
		__REPORT("", false)
	end)
else
	__REPORT(err, true)
end
