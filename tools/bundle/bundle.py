"""Packt alle Module in EIN Script (Server) und EIN LocalScript (Client) zum Kopieren."""
import os, sys, time, hashlib

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")

def collect(top):
    out = []
    base = os.path.join(ROOT, "src", top)
    for r, _, fs in os.walk(base):
        for f in sorted(fs):
            if f.endswith(".lua"):
                p = os.path.join(r, f)
                rel = os.path.relpath(p, os.path.join(ROOT, "src")).split(os.sep)
                name = rel[-1]
                for suf in (".server.lua", ".client.lua", ".lua"):
                    if name.endswith(suf):
                        name = name[: -len(suf)]
                        break
                vroot = {"shared": "Shared", "server": "Server", "client": "Client"}[rel[0]]
                out.append(([vroot] + rel[1:-1] + [name], open(p, encoding="utf-8").read()))
    return sorted(out)

def rewrite(src):
    src = src.replace('ReplicatedStorage:WaitForChild("Shared")', "__VFS.Shared")
    src = src.replace("ReplicatedStorage.Shared", "__VFS.Shared")
    return src

PRELUDE = r'''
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
'''

def build_id():
    h = hashlib.sha1()
    for top in ("shared", "server", "client"):
        for path, src in collect(top):
            h.update("/".join(path).encode()); h.update(src.encode())
    return time.strftime("%d.%m. %H:%M", time.gmtime()) + " #" + h.hexdigest()[:6]

BUILD = None

def build(kind):
    mods = collect("shared") + collect(kind)
    entry = None
    lines = []
    title = "SERVER-Script" if kind == "server" else "CLIENT-LocalScript"
    where = ("ServerScriptService  ›  Script (normales Script)" if kind == "server"
             else "StarterPlayer › StarterPlayerScripts  ›  LocalScript")
    lines.append(f"""-- ================================================================
-- ABWÄRTS – Hotel Morgenrot  ·  {title}
-- Version: {BUILD}
-- Gehört nach:  {where}
-- Den GANZEN Text hineinkopieren (alten Inhalt vorher löschen).
-- ================================================================
""")
    lines.append(f'local __BUILD = "{BUILD}"\n')
    lines.append(PRELUDE)
    if kind == "server":
        lines.append('game:GetService("ReplicatedStorage"):SetAttribute("AbwaertsBuild", __BUILD)\n')
    else:
        lines.append(r'''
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
''')
    if kind == "server":
        lines.append(r'''
-- Spiel-Einstellungen (werden beim Start gesetzt)
do
	local Players = game:GetService("Players")
	Players.CharacterAutoLoads = false
	pcall(function() Players.RespawnTime = 3 end)
	local SP = game:GetService("StarterPlayer")
	pcall(function()
		SP.CameraMaxZoomDistance = 14
		SP.CharacterWalkSpeed = 12
		SP.CharacterUseJumpPower = true
		SP.CharacterJumpPower = 36
	end)
	local L = game:GetService("Lighting")
	pcall(function() L.Technology = Enum.Technology.Future end)
	pcall(function()
		L.ClockTime = 0
		L.Brightness = 0
		L.Ambient = Color3.new(0.03, 0.03, 0.04)
		L.OutdoorAmbient = Color3.new(0.02, 0.02, 0.03)
		L.GlobalShadows = true
		L.EnvironmentDiffuseScale = 0
		L.EnvironmentSpecularScale = 0.4
		L.FogColor = Color3.new(0, 0, 0)
		L.FogEnd = 400
	end)
	for _, n in ipairs({ "Sky", "Atmosphere", "Clouds" }) do
		for _, o in ipairs(L:GetChildren()) do
			if o.ClassName == n then o:Destroy() end
		end
	end
	pcall(function() game:GetService("SoundService").AmbientReverb = Enum.ReverbType.Hallway end)
	-- Standard-Baseplate und Spawn entfernen (das Spiel baut seine eigene Welt)
	for _, n in ipairs({ "Baseplate", "SpawnLocation" }) do
		local o = workspace:FindFirstChild(n)
		if o then o:Destroy() end
	end
	local function zoom(p)
		p.CameraMaxZoomDistance = 14
	end
	Players.PlayerAdded:Connect(zoom)
	for _, p in ipairs(Players:GetPlayers()) do zoom(p) end
end
''')
    for path, src in mods:
        pl = "{" + ", ".join(f'"{x}"' for x in path) + "}"
        body = rewrite(src).rstrip()
        is_entry = path[-1] == "Main" and len(path) == 2
        if is_entry:
            entry = path
        lines.append(f"\n-- ---------------- {'/'.join(path)} ----------------\n")
        lines.append(f"__VFS.define({pl}, function(script, require)\n{body}\nend)\n")
    node = ", ".join(chr(34)+x+chr(34) for x in entry)
    side = "SERVER" if kind == "server" else "CLIENT"
    lines.append(f'''
-- Start
local ok, err = xpcall(function()
	__VFS.require(__VFS.node({{{node}}}))
end, function(e)
	return tostring(e) .. "\\n" .. debug.traceback("", 2):sub(1, 400)
end)
if ok then
	__REPORT("ABWÄRTS {side} läuft ✓  (Version " .. __BUILD .. ")", false)
	-- grüne Statusanzeige nach ein paar Sekunden ausblenden
	task.delay(10, function()
		__REPORT("", false)
	end)
else
	__REPORT(err, true)
end
''')
    return "".join(lines)

BUILD = build_id()
outdir = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "download")
os.makedirs(outdir, exist_ok=True)
for kind, fname in (("server", "1_SERVER_Script.lua"), ("client", "2_CLIENT_LocalScript.lua")):
    with open(os.path.join(outdir, fname), "w", encoding="utf-8") as f:
        f.write(build(kind))
    print(fname, "ok")
