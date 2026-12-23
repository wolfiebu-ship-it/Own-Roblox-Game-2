-- Jumpscare: Die Kamera wird direkt vor das Gesicht des Monsters gerissen,
-- wackelt, das Bild blitzt rot – dann Schwarz.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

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
