--!nocheck
-- Lädt die Roblox-Module aus src/ in Lune, mit einem nachgebauten
-- `script`/`require`, damit `require(script.Parent.X)` funktioniert.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Loader = {}
Loader.extra = {} -- zusätzliche Globals (z. B. game) für Tests

local cache = {}
local nodeMeta = {}

local function makeNode(path)
	return setmetatable({ __path = path }, nodeMeta)
end

local function dirname(path)
	return string.match(path, "^(.*)/[^/]+$") or ""
end

nodeMeta.__index = function(self, key)
	local path = rawget(self, "__path")
	if key == "Parent" then
		return makeNode(dirname(path))
	elseif key == "Name" then
		return string.match(path, "([^/]+)$")
	end
	return makeNode(path .. "/" .. key)
end

local globals = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	UDim2 = roblox.UDim2,
	UDim = roblox.UDim,
	Enum = roblox.Enum,
	NumberSequence = roblox.NumberSequence,
	ColorSequence = roblox.ColorSequence,
	NumberRange = roblox.NumberRange,
	Font = roblox.Font,
	BrickColor = roblox.BrickColor,
}

local function resolveFile(path)
	for _, ext in ipairs({ ".lua", ".luau", "/init.lua", "/init.luau" }) do
		if fs.isFile(path .. ext) then
			return path .. ext
		end
	end
	error("Modul nicht gefunden: " .. path)
end

local function requireNode(node)
	local path = rawget(node, "__path")
	if path == nil then
		error("require ohne gültigen Knoten")
	end
	if cache[path] ~= nil then
		return cache[path]
	end
	local file = resolveFile(path)
	local source = fs.readFile(file)
	if Loader.transform then
		source = Loader.transform(source)
	end
	-- Lune übernimmt nur echte Felder der Umgebung, daher alles direkt eintragen
	local env = {}
	for k, v in pairs(globals) do
		env[k] = v
	end
	for k, v in pairs(Loader.extra) do
		env[k] = v
	end
	env.script = makeNode(string.gsub(file, "%.luau?$", ""))
	env.require = requireNode
	local fn = luau.load(source, { debugName = file, environment = env })
	local result = fn()
	cache[path] = result
	return result
end

function Loader.require(path)
	return requireNode(makeNode(path))
end

Loader.roblox = roblox
Loader.node = makeNode
return Loader
