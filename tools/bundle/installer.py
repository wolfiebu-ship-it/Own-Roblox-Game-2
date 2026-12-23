"""Erzeugt EINEN Code für die Studio-Befehlsleiste, der alle Skripte anlegt."""
import os, time, hashlib

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
ROOTS = {"shared": ("ReplicatedStorage", "Shared"), "server": ("ServerScriptService", "Server"), "client": ("StarterPlayerScripts", "Client")}

files = []
for r, _, fs in os.walk(os.path.join(ROOT, "src")):
    for f in fs:
        if f.endswith(".lua"):
            files.append(os.path.join(r, f))
files.sort()
allsrc = "".join(open(p, encoding="utf-8").read() for p in files)
lvl = next(n for n in range(3, 20) if "]" + "=" * n + "]" not in allsrc)
eq = "=" * lvl
ver = time.strftime("%d.%m. %H:%M", time.gmtime()) + " #" + hashlib.sha1(allsrc.encode()).hexdigest()[:6]

out = [f'''-- ============================================================
-- ABWÄRTS – Hotel Morgenrot  ·  INSTALLER (ein einziger Code)
-- Version: {ver}
--
-- 1. Studio: Spiel STOPPEN (nicht im Play-Modus!)
-- 2. Ansicht › Befehlsleiste (View › Command Bar)
-- 3. Diesen GANZEN Code in die Befehlsleiste einfügen
-- 4. Auf "Ausführen" klicken (oder Strg + Enter)
-- 5. Play drücken
-- ============================================================
local SSS = game:GetService("ServerScriptService")
local RS = game:GetService("ReplicatedStorage")
local SP = game:GetService("StarterPlayer")
local SPS = SP:FindFirstChildOfClass("StarterPlayerScripts")
if not SPS then
	SPS = Instance.new("StarterPlayerScripts")
	SPS.Parent = SP
end
local CONTAINERS = {{ ReplicatedStorage = RS, ServerScriptService = SSS, StarterPlayerScripts = SPS }}

-- Alte Versionen entfernen (auch von Hand kopierte Skripte)
local removed = 0
for _, pair in ipairs({{ {{ RS, "Shared" }}, {{ SSS, "Server" }}, {{ SPS, "Client" }} }}) do
	local old = pair[1]:FindFirstChild(pair[2])
	if old then
		old:Destroy()
	end
end
for _, where in ipairs({{ SSS, SPS, SP, game:GetService("Workspace"), game:GetService("StarterGui"), RS }}) do
	for _, d in ipairs(where:GetDescendants()) do
		if d:IsA("LuaSourceContainer") then
			local ok, src = pcall(function() return d.Source end)
			if ok and type(src) == "string" and (src:find("ABWÄRTS", 1, true) or src:find("Hello world", 1, true)) then
				d:Destroy()
				removed += 1
			end
		end
	end
end

local function folderAt(container, path)
	local cur = container
	for _, name in ipairs(path) do
		local f = cur:FindFirstChild(name)
		if not f then
			f = Instance.new("Folder")
			f.Name = name
			f.Parent = cur
		end
		cur = f
	end
	return cur
end

local count = 0
local function add(containerName, path, name, className, source)
	local parent = folderAt(CONTAINERS[containerName], path)
	local s = Instance.new(className)
	s.Name = name
	s.Source = source
	s.Parent = parent
	count += 1
end

-- Einstellungen
RS:SetAttribute("AbwaertsBuild", "{ver}")
local Players = game:GetService("Players")
Players.CharacterAutoLoads = false
Players.RespawnTime = 3
SP.CameraMaxZoomDistance = 14
SP.CharacterWalkSpeed = 12
pcall(function()
	SP.CharacterUseJumpPower = true
	SP.CharacterJumpPower = 36
end)
local L = game:GetService("Lighting")
pcall(function() L.Technology = Enum.Technology.Future end)
L.ClockTime = 0
L.Brightness = 0
L.Ambient = Color3.new(0.03, 0.03, 0.04)
L.OutdoorAmbient = Color3.new(0.02, 0.02, 0.03)
L.GlobalShadows = true
L.EnvironmentDiffuseScale = 0
L.EnvironmentSpecularScale = 0.4
L.FogColor = Color3.new(0, 0, 0)
L.FogEnd = 400
pcall(function() game:GetService("SoundService").AmbientReverb = Enum.ReverbType.Hallway end)
for _, n in ipairs({{ "Baseplate", "SpawnLocation" }}) do
	local o = workspace:FindFirstChild(n)
	if o then o:Destroy() end
end

''']
for p in files:
    rel = os.path.relpath(p, os.path.join(ROOT, "src")).split(os.sep)
    cont, top = ROOTS[rel[0]]
    path = [top] + rel[1:-1]
    n = rel[-1]
    if n.endswith(".server.lua"):
        cls, n = "Script", n[:-11]
    elif n.endswith(".client.lua"):
        cls, n = "LocalScript", n[:-11]
    else:
        cls, n = "ModuleScript", n[:-4]
    src = open(p, encoding="utf-8").read()
    pl = "{" + ", ".join('"%s"' % x for x in path) + "}"
    out.append(f'add("{cont}", {pl}, "{n}", "{cls}", [{eq}[\n{src}]{eq}])\n')
out.append(f'\nprint(string.format("ABWÄRTS installiert (Version {ver}): %d Skripte angelegt, %d alte entfernt. Jetzt auf Play drücken!", count, removed))\n')
with open(os.path.join(ROOT, "download", "ABWAERTS_EIN_CODE.lua"), "w", encoding="utf-8") as f:
    f.write("".join(out))
print("ok", ver)
