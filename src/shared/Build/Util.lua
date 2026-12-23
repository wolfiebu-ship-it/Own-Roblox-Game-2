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
