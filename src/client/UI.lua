-- Benutzeroberfläche: HUD, Meldungen, Aufzug-Countdown, Notizen,
-- Todes-/Sieg-Bildschirme. Alles im Code gebaut, keine Bild-Assets nötig.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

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
