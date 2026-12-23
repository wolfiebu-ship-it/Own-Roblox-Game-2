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
