--!strict
-- The 3D side: camera moves, glowing lights, the cable, buttons and sounds.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Scene = {}
local root = workspace:WaitForChild("Bench") :: Model
local K: number = root:GetAttribute("Scale") :: number
local O: Vector3 = root:GetAttribute("Origin") :: Vector3
local camera = workspace.CurrentCamera

function Scene.part(name: string): BasePart
	local p = root:FindFirstChild(name, true)
	assert(p and p:IsA("BasePart"), "Missing part " .. name)
	return p
end

-- turn a bench position (1 = 10 cm) into a world position
function Scene.at(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z) * K
end

-- CAMERA ---------------------------------------------------------------
local goal = Instance.new("CFrameValue")
local FOV = 36

-- how far back to stand so something w wide and h tall fits on this screen
local function fit(w: number, h: number): number
	local v = camera.ViewportSize
	local t = math.tan(math.rad(FOV / 2))
	return math.max(h / 2 / t, w / 2 / (t * v.X / math.max(v.Y, 1)))
end

local last = CFrame.identity -- where the camera is heading, so a menu can put it back
function Scene.getView(): CFrame
	return last
end
function Scene.setView(cf: CFrame, seconds: number)
	Scene.moveCamera(cf.Position, cf.Position + cf.LookVector * 10, seconds)
end

function Scene.moveCamera(from: Vector3, to: Vector3, seconds: number)
	last = CFrame.lookAt(from, to)
	TweenService:Create(goal, TweenInfo.new(seconds, Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut), { Value = CFrame.lookAt(from, to) }):Play()
end

function Scene.view(name: string, seconds: number?)
	local t = seconds or 1.4
	local function look(target: Vector3, dir: Vector3, w: number, h: number)
		Scene.moveCamera(target + dir.Unit * fit(w * K, h * K), target, t)
	end
	if name == "menu" then
		look(Scene.at(-0.95, 0.75, -0.7), Vector3.new(0.3, 0.42, 0.9), 6.2, 3.7)
	elseif name == "bench" then
		look(Scene.at(0, 1.1, -0.9), Vector3.new(0.12, 0.42, 0.9), 7.4, 4.6)
	elseif name == "board" then
		look(Scene.at(0, 0.09, 0.02), Vector3.new(0, 1, 0.42), 1.0, 1.28)
	elseif name == "cable" then
		look(Scene.at(-0.16, 0.1, -0.24), Vector3.new(-0.2, 0.88, 0.45), 1.08, 1.08)
	elseif name == "lights" then
		look(Scene.at(0, 0.1, 0.43), Vector3.new(0, 0.85, 0.7), 0.42, 0.42)
	elseif name == "screen" then
		look(Scene.part("MonitorScreen").Position, Vector3.new(0, 0, 1), 5.15, 2.95)
	end
end

function Scene.focus(position: Vector3, zoom: number)
	local target = position + Vector3.new(0, 0, 0.13 * zoom * K)
	Scene.moveCamera(target + Vector3.new(0.1, 0.8, 0.62).Unit * fit(zoom * K, zoom * K), target, 1)
end

-- Like focus, but the part sits in the free space to the right of a panel.
-- covered = how much of the screen the panel hides (0 to 1)
function Scene.focusBeside(position: Vector3, zoom: number, covered: number, seconds: number?)
	local v = camera.ViewportSize
	local half = math.tan(math.rad(FOV / 2))
	local aspect = v.X / math.max(v.Y, 1)
	local size = zoom * K
	local dist = math.max(size / 2 / half, size / 2 / (half * aspect * math.max(1 - covered, 0.12)))
	local cf = CFrame.lookAt(position + Vector3.new(0.1, 0.8, 0.62).Unit * dist, position)
	cf *= CFrame.new(-covered * dist * half * aspect, 0, 0)
	Scene.setView(cf, seconds or 1)
end

local sway = Vector2.zero
local drift = 0
-- a slow float for the menu, 0 = still
function Scene.setDrift(amount: number)
	drift = amount
end
local swayAmount = 1
function Scene.setSway(amount: number)
	swayAmount = amount
end

function Scene.start()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = FOV
	Scene.view("bench", 0)
	RunService:BindToRenderStep("BenchCamera", Enum.RenderPriority.Camera.Value, function(dt)
		camera.CameraType = Enum.CameraType.Scriptable
		local want = Vector2.zero
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			local m = UserInputService:GetMouseLocation()
			local v = camera.ViewportSize
			want = Vector2.new(math.clamp(m.X / v.X - 0.5, -0.5, 0.5), math.clamp(m.Y / v.Y - 0.5, -0.5, 0.5)) * swayAmount
		end
		sway = sway:Lerp(want, 1 - math.exp(-4 * dt))
		local now = os.clock()
		camera.CFrame = goal.Value * CFrame.new(math.sin(now * 0.23) * 0.9 * drift, math.sin(now * 0.31) * 0.35 * drift, 0) * CFrame.Angles(math.rad(-sway.Y * 1.6), math.rad(-sway.X * 2.2), 0)
	end)
end

-- LIGHTS ---------------------------------------------------------------
local OFF = Color3.fromRGB(138, 137, 130) -- a light that is off must not look lit
local glows: { [string]: PointLight } = {}
local halos: { [string]: SurfaceGui } = {}
local RINGS = 28

-- a soft pool of light lying on the board, made of faint circles stacked on each other
local function makeHalo(p: BasePart): SurfaceGui
	local top = Scene.part("PcbTop")
	local pad = Instance.new("Part")
	pad.Name = "Halo_" .. p.Name
	pad.Anchored, pad.CanCollide, pad.CanQuery, pad.CanTouch, pad.CastShadow = true, false, false, false, false
	pad.Transparency = 1
	pad.Size = Vector3.new(0.13 * K, 0.001, 0.13 * K)
	pad.CFrame = CFrame.new(p.Position.X, top.Position.Y + top.Size.Y / 2 + 0.006, p.Position.Z)
	pad.Parent = workspace
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Halo"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(400, 400)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.Adornee = pad
	for i = 1, RINGS do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		local size = (i / RINGS) ^ 1.5
		f.Size = UDim2.fromScale(size, size)
		f.BorderSizePixel = 0
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		f.Parent = gui
	end
	gui.Parent = pad
	return gui
end
function Scene.setLight(name: string, r: number, g: number, b: number)
	local p = Scene.part(name)
	local level = math.max(r, g, b)
	local glow = glows[name]
	if not glow then
		glow = Instance.new("PointLight")
		glow.Range = 0.22 * K
		glow.Shadows = false
		glow.Parent = p
		glows[name] = glow
	end
	local halo = halos[name]
	if not halo then
		halo = makeHalo(p)
		halos[name] = halo
	end
	halo.Enabled = level >= 0.02
	local under = halo.Adornee :: any -- boards can move, so the pool of light follows
	under.CFrame = CFrame.new(p.Position.X, under.Position.Y, p.Position.Z)
	if level < 0.02 then
		p.Material = Enum.Material.SmoothPlastic
		p.Color = OFF
		glow.Brightness = 0
		return
	end
	local colour = Color3.new(math.max(r / level, 0.12), math.max(g / level, 0.12), math.max(b / level, 0.12))
	p.Material = Enum.Material.Neon
	p.Color = OFF:Lerp(colour, 0.45 + 0.55 * level)
	glow.Color = colour
	glow.Brightness = 3.5 * level
	for _, f in halo:GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundColor3 = colour
			f.BackgroundTransparency = 1 - 0.045 * level
		end
	end
end

-- SIGNALS: little sparks that run along the board to the chip and back. 0 = off, 1 = full
Scene.signalParts = { "PcbTop", "Chip" } -- which board the sparks run on
local signals: { { any } } = {}
local signalLevel = 0
local signalLink: RBXScriptConnection? = nil
function Scene.setSignals(amount: number)
	signalLevel = amount
	if signalLink or amount <= 0 then
		return
	end
	local rng = Random.new(3)
	local top = Scene.part(Scene.signalParts[1])
	local y = top.Position.Y + top.Size.Y / 2 + 0.004 * K
	local chip = Scene.part(Scene.signalParts[2]).Position
	local size = top.CFrame:VectorToWorldSpace(top.Size)
	for i = 1, 22 do
		local p = Instance.new("Part")
		p.Name = "Signal"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.Neon
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * 0.009 * K
		p.Color = if i % 3 == 0 then Color3.fromRGB(176, 130, 255) else Color3.fromRGB(80, 224, 255)
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0, 0.0032 * K)
		a0.Parent = p
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 0, -0.0032 * K)
		a1.Parent = p
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.Lifetime = 0.35
		trail.FaceCamera = true
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Color = ColorSequence.new(p.Color)
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Parent = p
		p.Parent = workspace
		-- an L-shaped path, like a copper track
		local side = if i % 2 == 0 then 1 else -1
		local far = Vector3.new(top.Position.X + side * math.abs(size.X) * rng:NextNumber(0.2, 0.44), y, top.Position.Z + math.abs(size.Z) * rng:NextNumber(-0.42, 0.42))
		local corner = Vector3.new(far.X, y, chip.Z + rng:NextNumber(-0.05, 0.05) * K)
		local stop = Vector3.new(chip.X + side * 0.06 * K, y, corner.Z)
		table.insert(signals, { p, far, corner, stop, rng:NextNumber(0, 1), rng:NextNumber(0.35, 0.6), i % 4 == 0, trail })
	end
	signalLink = RunService.RenderStepped:Connect(function()
		for _, q in signals do
			local a = (os.clock() * q[6] + q[5]) % 1
			if q[7] then
				a = 1 - a
			end
			local d1, d2 = (q[3] - q[2]).Magnitude, (q[4] - q[3]).Magnitude
			local at = a * (d1 + d2)
			q[1].Position = if at < d1 then q[2]:Lerp(q[3], at / math.max(d1, 0.001)) else q[3]:Lerp(q[4], (at - d1) / math.max(d2, 0.001))
			local show = math.min(a, 1 - a) * 8
			q[1].Transparency = 1 - math.clamp(show, 0, 1) * signalLevel
			q[8].Enabled = show > 0.5 and signalLevel > 0.3
		end
		if signalLevel <= 0 then
			for _, q in signals do
				q[1]:Destroy()
			end
			table.clear(signals)
			if signalLink then
				signalLink:Disconnect()
				signalLink = nil
			end
		end
	end)
end

-- CABLE AND BUTTONS ----------------------------------------------------
local cable: { [BasePart]: CFrame } = {}
for _, p in root:GetDescendants() do
	if p:IsA("BasePart") and p.Name:match("^UsbCable") then
		cable[p] = p.CFrame
	end
end

function Scene.setPlugged(plugged: boolean, seconds: number)
	for p, home in cable do
		local to = if plugged then home else home + Vector3.new(0, 0, -0.13 * K)
		TweenService:Create(p, TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.In), { CFrame = to }):Play()
	end
end

function Scene.pressButton(name: string)
	local p = Scene.part(name)
	-- the real buttons are on the edges, so they press in sideways
	local into = if name == "ButtonS1" then Vector3.xAxis elseif name == "ButtonS2" then -Vector3.xAxis else Vector3.zAxis
	local home = p:GetAttribute("Home") or p.CFrame
	p:SetAttribute("Home", home)
	p.CFrame = home
	TweenService:Create(p, TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true), { CFrame = home + into * 0.007 * K }):Play()
end

-- keeps a button in while a finger is on it
function Scene.holdButton(name: string, down: boolean)
	local p = Scene.part(name)
	local home = p:GetAttribute("Home") or p.CFrame
	p:SetAttribute("Home", home)
	local into = if name == "ButtonS1" then Vector3.xAxis else -Vector3.xAxis
	TweenService:Create(p, TweenInfo.new(0.07, Enum.EasingStyle.Quad), { CFrame = if down then home + into * 0.009 * K else home }):Play()
end

-- a small black cap that drops over the light sensor. 0 = away, 1 = covering it
Scene.sensorPart = "LightSensor"
local cap: BasePart? = nil
function Scene.coverSensor(down: boolean)
	local at = Scene.part(Scene.sensorPart).Position
	local off = CFrame.new(at + Vector3.new(0.16, 0.2, 0.1) * K)
	local on = CFrame.new(at + Vector3.new(0, 0.022, 0) * K)
	local turn = CFrame.Angles(0, 0, math.pi / 2)
	if not cap then
		if not down then
			return
		end
		local p = Instance.new("Part")
		p.Name = "SensorCap"
		p.Shape = Enum.PartType.Cylinder
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Size = Vector3.new(0.05, 0.075, 0.075) * K
		p.Color = Color3.fromRGB(24, 26, 32)
		p.Material = Enum.Material.SmoothPlastic
		p.Transparency = 1
		p.CFrame = off * turn
		p.Parent = workspace
		cap = p
	end
	TweenService:Create(cap :: BasePart, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = (if down then on else off) * turn, Transparency = if down then 0 else 1 }):Play()
end

-- SOUND ----------------------------------------------------------------
-- Electronic, science-fiction style sounds. Every one is a licensed library sound
-- (Pro Sound Effects and APM Music). Effects go through a little echo so they feel like one machine.
local speaker = Instance.new("AudioDeviceOutput")
speaker.Parent = game:GetService("SoundService")
Scene.speaker = speaker
local echo = Instance.new("AudioReverb")
echo.Name = "Echo"
echo.DecayTime = 1.6
echo.WetLevel = -13
echo.DryLevel = 0
echo.Parent = speaker

local function wire(from: Instance, to: Instance)
	local w = Instance.new("Wire")
	w.SourceInstance = from
	w.TargetInstance = to
	w.Parent = from
end
wire(echo, speaker)

local TONE, CHIRP, LONG_TONE = 9120145497, 9120149994, 9120162271
local PULSE, BUZZ, SHIP, SWEEP = 9117963953, 9117960496, 9119418320, 9120120096
-- each layer = { sound, volume, speed, wait before it starts, speed it bends to, how long the bend takes, start time }
type Layer = { number }
local RECIPES: { [string]: { Layer } } = {
	hover = { { CHIRP, 0.35, 1.9, 0 } },
	tick = { { TONE, 0.5, 1.6, 0 } },
	click = { { TONE, 1.5, 1, 0 }, { PULSE, 0.22, 2.2, 0, 2.6, 0.4, 0.4 } },
	open = { { CHIRP, 1.1, 0.8, 0 }, { PULSE, 0.4, 1.2, 0, 1.7, 0.7, 0.3 } },
	plug = { { BUZZ, 1, 0.5, 0, 1.5, 1.5 } }, -- a power-up: the pitch climbs like something charging
	good = { { PULSE, 0.5, 1, 0, 1, 0, 0.3 }, { PULSE, 0.45, 1.26, 0.16, 1.26, 0, 0.3 }, { PULSE, 0.45, 1.5, 0.32, 1.5, 0, 0.3 }, { LONG_TONE, 0.6, 1.2, 0.1 } },
	bad = { { BUZZ, 0.9, 0.8, 0, 0.45, 0.8, 0.5 }, { TONE, 1, 0.5, 0 } },
	play = { { SHIP, 1.3, 0.8, 0, 1.1, 1.5, 0.8 }, { PULSE, 0.6, 0.75, 0, 1.5, 1.4, 0.2 } },
	whoosh = { { SHIP, 1.6, 1.15, 0, 1, 0, 1 }, { SWEEP, 0.35, 1.3, 0, 1, 0, 1 } },
	boot = { { PULSE, 0.5, 0.5, 0, 0.75, 2 }, { BUZZ, 0.35, 0.4, 0.2, 0.7, 2 } },
}

local function player(id: number): AudioPlayer
	local a = Instance.new("AudioPlayer")
	a.Asset = "rbxassetid://" .. id
	return a
end
-- two copies of every layer, so quick clicks don't cut each other off
local ready: { [string]: { { AudioPlayer } } } = {}
local turn: { [string]: number } = {}
for name, layers in RECIPES do
	ready[name] = {}
	for copy = 1, 2 do
		local set = {}
		for _, layer in layers do
			local a = player(layer[1])
			a.Name = name
			wire(a, echo)
			a.Parent = speaker
			table.insert(set, a)
		end
		ready[name][copy] = set
	end
end
function Scene.sound(name: string)
	local n = (turn[name] or 0) % 2 + 1
	turn[name] = n
	for i, layer in RECIPES[name] do
		local a = ready[name][n][i]
		task.delay(layer[4], function()
			a.Volume = layer[2]
			a.PlaybackSpeed = layer[3]
			a.TimePosition = layer[7] or 0
			a:Play()
			if (layer[6] or 0) > 0 then
				TweenService:Create(a, TweenInfo.new(layer[6], Enum.EasingStyle.Sine), { PlaybackSpeed = layer[5] }):Play()
			end
		end)
	end
end

-- MUSIC: one track that never stops. Two players take turns and overlap, so there is no gap when it repeats.
local MUSIC = 1836708245 -- "Sensory Stimulation": futuristic, space, discovery
local FADE, FROM, TO = 7, 19, 103 -- it repeats from second 19 to second 103
local filter = Instance.new("AudioFilter") -- softens the music while the player is reading or coding
filter.FilterType = Enum.AudioFilterType.Lowpass12dB
filter.Frequency = 16000
filter.Parent = speaker
local volume = Instance.new("AudioFader")
volume.Volume = 0
volume.Parent = speaker
wire(filter, volume)
wire(volume, speaker)
local decks = { player(MUSIC), player(MUSIC) }
for _, d in decks do
	d.Name = "Music"
	wire(d, filter)
	d.Parent = speaker
end
local level, muted, started = 0, false, false
local function applyMusic(seconds: number)
	TweenService:Create(volume, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = if muted then 0 else level }):Play()
end
-- how loud (0 to 1), how clear (true = bright, false = soft and far away), and how slowly it changes
function Scene.music(loud: number, bright: boolean, seconds: number)
	level = loud
	applyMusic(seconds)
	TweenService:Create(filter, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Frequency = if bright then 16000 else 1400 }):Play()
	if started then
		return
	end
	started = true
	task.spawn(function()
		local now = 1
		decks[1].Volume = 1
		decks[1]:Play()
		while true do
			local d = decks[now]
			if d.TimePosition >= TO or (d.IsReady and not d.IsPlaying) then
				local other = decks[3 - now]
				other.TimePosition = FROM
				other.Volume = 0
				other:Play()
				TweenService:Create(other, TweenInfo.new(FADE, Enum.EasingStyle.Sine), { Volume = 1 }):Play()
				TweenService:Create(d, TweenInfo.new(FADE, Enum.EasingStyle.Sine), { Volume = 0 }):Play()
				task.delay(FADE + 0.2, d.Stop, d)
				now = 3 - now
				task.wait(FADE + 1)
			end
			task.wait(0.25)
		end
	end)
end
function Scene.toggleMusic(): boolean
	muted = not muted
	applyMusic(0.4)
	return not muted
end
function Scene.musicOn(): boolean
	return not muted
end

return Scene
