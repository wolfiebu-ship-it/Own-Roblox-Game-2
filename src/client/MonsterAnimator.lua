-- Animiert die Monster lokal: Gelenke (Motor6D) mit "Swing"-Attributen
-- schwingen abhängig von der Geschwindigkeit. Die Puppe bewegt sich nie
-- sichtbar – sie ist einfach plötzlich woanders.

local RunService = game:GetService("RunService")

local MonsterAnimator = {}

local tracked = {} -- model -> { joints = {}, t = 0 }

local function track(model)
	if tracked[model] then
		return
	end
	local joints = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") and d:GetAttribute("SwingAxis") then
			table.insert(joints, {
				joint = d,
				axis = d:GetAttribute("SwingAxis"),
				amp = d:GetAttribute("SwingAmp") or 0.3,
				phase = d:GetAttribute("SwingPhase") or 0,
				speed = d:GetAttribute("SwingSpeed") or 1,
			})
		end
	end
	tracked[model] = { joints = joints, t = math.random() * 10 }
end

function MonsterAnimator.start()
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
		for model, s in pairs(tracked) do
			if not model.Parent then
				tracked[model] = nil
			else
				local speed = model:GetAttribute("Speed") or 0
				local gait = model:GetAttribute("Gait") or 0
				local moving = math.clamp(speed / 10, 0, 1.6)
				s.t += dt * (gait * (0.25 + moving))
				local idle = os.clock()
				for _, j in ipairs(s.joints) do
					local a
					if gait <= 0 then
						a = math.sin(idle * j.speed * 2 + j.phase) * j.amp
					else
						a = math.sin(s.t * j.speed + j.phase) * j.amp * (0.15 + moving)
					end
					if j.axis == "X" then
						j.joint.Transform = CFrame.Angles(a, 0, 0)
					elseif j.axis == "Y" then
						j.joint.Transform = CFrame.Angles(0, a, 0)
					else
						j.joint.Transform = CFrame.Angles(0, 0, a)
					end
				end
			end
		end
	end)
end

return MonsterAnimator
