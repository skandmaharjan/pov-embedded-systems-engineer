--!strict
-- The five places in the intro: launch pad, tunnel, sunset sea, factory and your bench.
-- Every scene is built once, ahead of time. make(folder) returns update(t), which moves everything
-- to where it should be at second t and returns the camera, the zoom, the shake and the live data.
local Lighting = game:GetService("Lighting")
local Lab = script.Parent
local Scene = require(Lab.Scene)
local Models = Lab:WaitForChild("IntroModels")
local V, CF, rad = Vector3.new, CFrame.new, math.rad
local rgb = Color3.fromRGB
local M = Enum.Material

export type Update = (number) -> (CFrame, number, number, { string })
export type Shot = { [string]: any }

-- HELPERS ----------------------------------------------------------------
local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- While a scene is built in the background, it takes a short break whenever it has used 3 ms of a
-- frame. That keeps the rocket smooth while the other places are being put together.
local gentle: thread? = nil
local slice = 0
local function breathe()
	if gentle and coroutine.running() == gentle and os.clock() - slice > 0.003 then
		task.wait()
		slice = os.clock()
	end
end

-- Copies a model. The parts are placed with set(part, frame), measured in metres.
-- Moving parts don't cast shadows: that keeps the lighting quick on phones and older computers.
local function build(name: string, parent: Instance)
	breathe()
	local m = Models:WaitForChild(name):Clone()
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and not (p.Name == "ArmBase" or p.Name == "WorkPiece" or name == "Rocket") then
			p.CastShadow = false
		end
	end
	local k = m:GetAttribute("Scale") :: number
	local offset: { [BasePart]: CFrame } = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			offset[p] = CF((p:GetAttribute("Center") :: Vector3) * k) * CFrame.Angles(0, math.pi, 0)
		end
	end
	m.Parent = parent
	return {
		k = k,
		model = m,
		offset = offset,
		part = function(n: string): BasePart
			return m:FindFirstChild(n) :: BasePart
		end,
		set = function(p: BasePart, frame: CFrame)
			p.CFrame = frame * offset[p]
		end,
		all = function(frame: CFrame)
			for p, o in offset do
				p.CFrame = frame * o
			end
		end,
	}
end

local function block(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, props: { [string]: any }?): BasePart
	breathe()
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color = size, cf, color
	p.Material = material or M.SmoothPlastic
	for key, v in props or {} do
		(p :: any)[key] = v
	end
	p.Parent = parent
	return p
end
local CYL = { Shape = Enum.PartType.Cylinder }
local BALL = { Shape = Enum.PartType.Ball }
-- a standing cylinder
local function post(parent: Instance, r: number, h: number, cf: CFrame, color: Color3, material: Enum.Material?): BasePart
	return block(parent, V(h, r * 2, r * 2), cf * CFrame.Angles(0, 0, math.pi / 2), color, material, CYL)
end
-- a stretched ball, for hills and tanks
local function blob(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): BasePart
	local p = block(parent, size, cf, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end
local function light(class: string, parent: Instance, props: { [string]: any }): any
	local l = Instance.new(class) :: any
	for key, v in props do
		l[key] = v
	end
	l.Parent = parent
	return l
end
local function hidden(parent: Instance, cf: CFrame, size: Vector3?): BasePart
	return block(parent, size or V(1, 1, 1), cf, rgb(0, 0, 0), nil, { Transparency = 1 })
end
-- writing on a flat side of a part
local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3, back: Color3?, pixels: number?): TextLabel
	local g = light("SurfaceGui", p, { Face = face, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = pixels or 40, LightInfluence = 0, Brightness = 1.6 })
	return light("TextLabel", g, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = if back then 0 else 1, BackgroundColor3 = back or rgb(0, 0, 0), BorderSizePixel = 0, Text = text, TextColor3 = color, TextScaled = true, FontFace = Font.fromEnum(Enum.Font.BuilderSansBold) }) :: TextLabel
end

local function keys(...: number): NumberSequence
	local a = { ... }
	local out = {}
	for i = 1, #a, 2 do
		table.insert(out, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(out)
end
local function colors(...: any): ColorSequence
	local a = { ... }
	local out = {}
	for i = 1, #a, 2 do
		table.insert(out, ColorSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return ColorSequence.new(out)
end

-- Turns a whole scene so that the camera direction (look) faces the sun, plus a few degrees to the side.
local function facingSun(at: Vector3, clock: number, look: Vector3, side: number): CFrame
	local was = Lighting.ClockTime
	Lighting.ClockTime = clock
	local s = Lighting:GetSunDirection()
	Lighting.ClockTime = was
	return CF(at) * CFrame.Angles(0, math.atan2(-s.X, -s.Z) - math.atan2(-look.X, -look.Z) + rad(side), 0)
end

-- An 18-wheeler. Returns place(frame, rolled): rolled is how far it has driven.
local function makeTruck(folder: Folder): (CFrame, number) -> ()
	local truck = build("Truck", folder)
	local k = truck.k
	local wheels: { { any } } = {}
	for _, a in { { "TruckWheel", 5.0, 1.03 }, { "TruckDual", 0.95, 0.92 }, { "TruckDual", -0.38, 0.92 }, { "TruckDual", -4.55, 0.92 }, { "TruckDual", -5.85, 0.92 } } do
		for _, side in { -1, 1 } do
			local p = truck.part(a[1] :: string):Clone()
			p.Parent = folder
			table.insert(wheels, { p, CF(V(a[2] :: number, 0.52, (a[3] :: number) * side) * k) })
		end
	end
	for _, n in { "TruckWheel", "TruckDual" } do
		local p = truck.part(n)
		truck.offset[p] = nil
		p:Destroy()
	end
	return function(frame, rolled)
		truck.all(frame)
		for _, w in wheels do
			w[1].CFrame = frame * w[2] * CFrame.Angles(0, 0, -rolled / (0.52 * k))
		end
	end
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

-- 1. LAUNCH PAD AT SUNRISE ---------------------------------------------------
local function rocketShot(folder: Folder): Update
	local O = facingSun(V(0, 200, -6000), 6.22, V(-54, 0, -165), -24)
	local r = build("Rocket", folder)
	r.all(O)
	local flying = { r.part("RocketBody"), r.part("RocketTop"), r.part("RocketEngines") }
	-- a solid core just inside the shell. If a model is slow to arrive, the nose is still there
	local WHITE = rgb(226, 228, 230)
	local core1: { { any } } = {
		{ blob(folder, V(13.6, 48.6, 13.6), O, WHITE), 138.6 },
		{ post(folder, 7, 30, O, WHITE), 123.4 },
		{ post(folder, 5.4, 12, O, WHITE), 103.5 },
		{ post(folder, 5.62, 10.2, O, rgb(24, 25, 28)), 92.7 },
	}
	for _, q in core1 do
		q[3] = if q[1].Shape == Enum.PartType.Cylinder then CFrame.Angles(0, 0, math.pi / 2) else CFrame.identity
	end
	-- The sky lights the rocket evenly from fins to tip. Lamps can't follow something this fast, so
	-- the ones on the pad are soft and only reach the bottom.
	local lamps: { any } = {}
	block(folder, V(2040, 2, 2040), O * CF(0, -1.4, -600), rgb(40, 41, 42), M.Ground)
	-- far hills, each row paler than the one in front
	for i = 0, 8 do
		blob(folder, V(420, 90 + 50 * (i % 3), 160), O * CF(-900 + i * 215, -6, -1080 - 40 * (i % 2)), rgb(74, 72, 92))
		blob(folder, V(360, 60 + 24 * (i % 2), 130), O * CF(-860 + i * 220, -8, -860), rgb(48, 50, 62))
	end
	-- the road from the hangar to the pad, with lamps on both sides
	block(folder, V(26, 0.2, 560), O * CF(-95, -0.25, -300) * CFrame.Angles(0, rad(17), 0), rgb(66, 67, 70), M.Asphalt)
	for i = 0, 11 do
		for _, s in { -1, 1 } do
			local at = O * CF(-95, 0, -300) * CFrame.Angles(0, rad(17), 0) * CF(s * 17, 0, 250 - i * 46)
			post(folder, 0.25, 13, at * CF(0, 6.5, 0), rgb(60, 62, 66))
			block(folder, V(2.4, 0.5, 1), at * CF(-s * 1, 13, 0), rgb(255, 214, 150), M.Neon)
		end
	end
	-- the hangar where rockets are put together
	local H = O * CF(-190, 0, -520) * CFrame.Angles(0, rad(20), 0)
	block(folder, V(120, 150, 100), H * CF(0, 75, 0), rgb(196, 200, 206), M.Metal)
	block(folder, V(121, 14, 101), H * CF(0, 128, 0), rgb(36, 74, 140))
	block(folder, V(70, 70, 90), H * CF(94, 35, 4), rgb(170, 174, 182), M.Metal)
	block(folder, V(34, 118, 1), H * CF(-16, 59, 50.4), rgb(46, 50, 58), M.Metal)
	block(folder, V(34, 40, 1.2), H * CF(-16, 20, 50.6), rgb(255, 226, 170), M.Neon)
	for i = 0, 9 do
		block(folder, V(34, 0.8, 1.4), H * CF(-16, 44 + i * 8, 50.6), rgb(90, 96, 106))
	end
	for row = 0, 5 do
		for col = 0, 6 do
			if (row * 7 + col * 5) % 4 ~= 0 then
				block(folder, V(5, 3.4, 0.6), H * CF(66 + col * 9, 10 + row * 10, 49.4), rgb(255, 222, 160), M.Neon)
			end
		end
	end
	-- fuel tanks and pipes
	for i = 0, 2 do
		local at = O * CF(118 + i * 40, 0, -150 - i * 26)
		blob(folder, V(32, 32, 32), at * CF(0, 22, 0), rgb(226, 230, 234))
		for a = 0, 5 do
			post(folder, 0.7, 20, at * CFrame.Angles(0, a * math.pi / 3, 0) * CF(12, 9, 0), rgb(120, 124, 130), M.Metal)
		end
		block(folder, V(1.4, 1.4, 40), at * CF(-20, 5, 10) * CFrame.Angles(0, rad(-52), 0), rgb(180, 184, 190), M.Metal)
	end
	-- water tower
	local W = O * CF(-128, 0, -128)
	blob(folder, V(38, 26, 38), W * CF(0, 74, 0), rgb(214, 219, 226))
	post(folder, 3, 66, W * CF(0, 33, 0), rgb(150, 154, 162), M.Metal)
	for a = 0, 5 do
		post(folder, 0.8, 68, W * CFrame.Angles(0, a * math.pi / 3, 0) * CF(12, 33, 0), rgb(150, 154, 162), M.Metal)
	end
	-- trucks waiting at a safe distance
	local beacons: { BasePart } = {}
	for i, q in { V(-84, 0, -44), V(84, 0, -64) } do
		local at = O * CF(q) * CFrame.Angles(0, rad(40 * i), 0)
		makeTruck(folder)(at * CF(0, -0.4, 0), 0)
		table.insert(beacons, block(folder, V(0.8, 0.8, 3), at * CF(9.4, 13.2, 0), rgb(255, 170, 40), M.Neon))
	end
	-- a second launch pad far away
	local P2 = O * CF(230, 0, -640)
	for i = 0, 7 do
		block(folder, V(14, 1.4, 14), P2 * CF(0, 14 + i * 20, 0), rgb(96, 70, 66), M.Metal)
	end
	for _, q in { V(-6, 0, -6), V(6, 0, -6), V(-6, 0, 6), V(6, 0, 6) } do
		block(folder, V(1.4, 160, 1.4), P2 * CF(q + V(0, 80, 0)), rgb(110, 78, 72), M.Metal)
	end
	local far = block(folder, V(4, 4, 4), P2 * CF(0, 166, 0), rgb(255, 60, 44), M.Neon, BALL)
	-- searchlights sweeping the sky
	local rays: { { any } } = {}
	for i, q in { V(-190, 2, -230), V(215, 2, -260) } do
		local base = hidden(folder, O * CF(q))
		local a0 = light("Attachment", base, {})
		local a1 = light("Attachment", base, {})
		light("Beam", base, { Attachment0 = a0, Attachment1 = a1, FaceCamera = true, Width0 = 3, Width1 = 42, Color = ColorSequence.new(rgb(190, 214, 255)), LightEmission = 1, LightInfluence = 0, Transparency = keys(0, 0.72, 0.5, 0.9, 1, 1), Segments = 1, Brightness = 1 })
		table.insert(rays, { a1, i })
	end
	-- floodlights on the masts
	for _, p in { V(57, 54, 57), V(-60, 54, 54), V(57, 54, -57) } do
		local m = hidden(folder, O * CFrame.lookAt(p, V(0, 22, 0)))
		table.insert(lamps, { light("SpotLight", m, { Face = Enum.NormalId.Front, Angle = 75, Range = 60, Brightness = 0, Color = rgb(226, 236, 255), Shadows = false }), 3 })
	end
	table.insert(lamps, { light("PointLight", hidden(folder, O * CF(16, 30, 26)), { Range = 60, Brightness = 0, Color = rgb(214, 228, 255), Shadows = false }), 0.8 })
	-- cold vapour drifting off the rocket while it waits
	local vent = hidden(folder, O * CF(5, 88, 4), V(5, 1, 5))
	local mist = light("ParticleEmitter", vent, { Texture = SMOKE, Rate = 18, Lifetime = NumberRange.new(2, 3.4), Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(30, 30), Acceleration = V(3, -5, 0), Size = keys(0, 2, 1, 12), Transparency = keys(0, 1, 0.15, 0.9, 1, 1), Color = ColorSequence.new(rgb(196, 200, 214)), LightInfluence = 0, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), Enabled = false })
	-- fire
	local jet = hidden(folder, O * CF(0, 11, 0), V(7, 1, 7))
	local flame = light("ParticleEmitter", jet, { Texture = "rbxasset://textures/particles/fire_main.dds", EmissionDirection = Enum.NormalId.Bottom, Rate = 260, Lifetime = NumberRange.new(0.28, 0.5), Speed = NumberRange.new(130, 185), SpreadAngle = Vector2.new(4, 4), Size = keys(0, 10, 0.35, 15, 1, 4), Transparency = keys(0, 0.1, 0.6, 0.35, 1, 1), Color = colors(0, rgb(255, 246, 214), 0.35, rgb(255, 190, 90), 1, rgb(255, 92, 30)), LightEmission = 1, LightInfluence = 0, Brightness = 4, Rotation = NumberRange.new(0, 360), Enabled = false })
	local core = blob(folder, V(4.6, 30, 4.6), O * CF(0, -4, 0), rgb(255, 226, 170), M.Neon)
	core.Transparency = 1
	local glow = light("PointLight", jet, { Range = 60, Brightness = 0, Color = rgb(255, 170, 90) })
	local groundGlow = light("PointLight", hidden(folder, O * CF(0, 14, 22)), { Range = 60, Brightness = 0, Color = rgb(255, 150, 70) })
	-- big rolling smoke
	local clouds: { any } = {}
	for i = 0, 5 do
		local a = i * math.pi / 3 + 0.4
		local d = V(math.cos(a), 0.12, math.sin(a))
		local m = hidden(folder, O * CFrame.lookAt(d * 16 + V(0, 5, 0), d * 60), V(10, 6, 2))
		table.insert(clouds, light("ParticleEmitter", m, { Texture = SMOKE, EmissionDirection = Enum.NormalId.Front, Rate = 20, Lifetime = NumberRange.new(2.6, 4), Speed = NumberRange.new(50, 90), Drag = 1.6, SpreadAngle = Vector2.new(14, 10), Acceleration = V(0, 2, 0), Size = keys(0, 7, 0.3, 17, 1, 28), Transparency = keys(0, 0.35, 0.4, 0.62, 1, 1), Color = colors(0, rgb(255, 196, 130), 0.12, rgb(214, 196, 184), 1, rgb(150, 152, 162)), LightInfluence = 0.35, LightEmission = 0.05, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-14, 14), Enabled = false }))
	end
	local IGNITE, LIFT = 2.1, 3.3
	-- waited = seconds since the picture appeared. The camera glides in while the game loads.
	return function(t, waited: number?)
		local up = math.max(0, t - LIFT)
		local h = 9 * up ^ 2
		mist.Enabled = (t > 0 or (waited or 0) > 0) and t < IGNITE
		flame.Enabled = t > IGNITE
		for _, c in clouds do
			c.Enabled = t > IGNITE and t < LIFT + 1
		end
		for _, p in flying do
			r.set(p, O * CF(0, h, 0))
		end
		for _, q in core1 do
			q[1].CFrame = O * CF(0, q[2] + h, 0) * q[3]
		end
		-- the floodlights come up softly instead of popping on
		local bright = if waited then ease((waited - 0.6) / 3) else 1
		for _, q in lamps do
			q[1].Brightness = q[2] * bright
		end
		for _, q in rays do
			local a = (waited or t) * 0.35 + q[2] * 2.1
			q[1].Position = V(math.sin(a) * 170, 420, math.cos(a * 0.8) * 90)
		end
		for i, b in beacons do
			b.Transparency = if ((waited or t) * 2 + i * 0.3) % 1 < 0.5 then 0 else 0.8
		end
		far.Transparency = if (waited or t) % 1.4 < 0.7 then 0 else 0.8
		local on = math.clamp((t - IGNITE) / 0.5, 0, 1)
		local flick = 0.85 + 0.15 * math.noise(t * 22, 3)
		jet.CFrame = O * CF(0, 11 + h, 0)
		core.Size = V(4.4 * flick, 34 * flick, 4.4 * flick)
		core.CFrame = O * CF(0, 11 + h - 14 * flick, 0)
		core.Transparency = 1 - 0.8 * on
		glow.Brightness = 12 * on * flick
		groundGlow.Brightness = 10 * on * flick * math.clamp(1 - h / 120, 0, 1)
		local data = { if up > 0 then `HEIGHT  {math.floor(h / 3)} m` else `LAUNCH IN  {math.ceil(LIFT - t)}`, `SPEED  {math.floor(18 * up / 3 * 3.6)} km/h`, if t < IGNITE then "ENGINES  ready" elseif t < LIFT then "ENGINES  starting" else "ENGINES  full power" }
		-- One long move without a cut: from the front, around the pad, then up together with the rocket.
		-- The whole rocket stays in the picture, fins to nose.
		local a = ease(t / 2.6)
		local eye1, aim1 = V(70 - 10 * a, 34, 236 - 22 * a), V(-4, 80, 0)
		if waited then
			eye1 += V(26, -10, 46) * math.exp(-waited / 2.4)
		end
		local c = math.max(0, t - IGNITE - 0.35)
		local eye2 = V(-34 - c * 2, 24 + h * 0.35, 205 + c * 14)
		local aim2 = V(0, 80 - 16 * ease(up / 2) + h * 0.93, 0)
		local b = ease((t - 1.2) / 3.4)
		local shake = if up > 0 then 1.9 + 2.6 * math.exp(-up * 0.6) else on * (2.4 + 2 * ease(c / 0.8))
		return O * CFrame.lookAt(eye1:Lerp(eye2, b), aim1:Lerp(aim2, b)), 50 + 4 * b, shake, data
	end
end

-- 2. CITY TUNNEL --------------------------------------------------------------
local function carShot(folder: Folder): Update
	local O = CF(0, 200, -9000)
	local L, N, SPEED = 28, 14, 135
	-- everything that rushes past: { part, which piece it belongs to, where it sits in that piece }
	local parts: { BasePart } = {}
	local home: { { any } } = {}
	local frames: { CFrame } = table.create(400)
	local function ride(p: BasePart, piece: number, cf: CFrame)
		table.insert(parts, p)
		table.insert(home, { piece, cf })
	end
	for i = 1, N do
		local s = build("Tunnel", folder)
		for p, o in s.offset do
			ride(p, i, o)
		end
		-- light strips along both walls: blue on one side, violet on the other
		for _, z in { -1, 1 } do
			ride(block(folder, V(19, 0.28, 0.2), O, if z > 0 then rgb(60, 190, 255) else rgb(170, 90, 255), M.Neon), i, CF(0, 4.6, z * 16.6))
			ride(block(folder, V(1.1, 0.14, 0.5), O, rgb(255, 180, 60), M.Neon), i, CF(9, 0.3, z * 15.9))
		end
		-- the truck is 13.6 high, so everything over its lane hangs above 14.4
		if i % 2 == 0 then -- big air fans under the roof
			for _, z in { -5.6, 5.6 } do
				ride(block(folder, V(9, 3.4, 3.4), O, rgb(96, 100, 108), M.Metal, CYL), i, CF(6, 16.5, z))
				ride(block(folder, V(9.2, 2.6, 2.6), O, rgb(16, 17, 20), nil, CYL), i, CF(6, 16.5, z))
			end
		end
		if i % 3 == 0 then -- way out
			for _, z in { -1, 1 } do
				ride(block(folder, V(4, 7.4, 0.3), O, rgb(30, 120, 78)), i, CF(-6, 4, z * 16.5))
				local e = block(folder, V(4.4, 1.6, 0.3), O, rgb(20, 160, 90), M.Neon)
				sign(e, if z > 0 then Enum.NormalId.Front else Enum.NormalId.Back, "EXIT", rgb(255, 255, 255), rgb(12, 130, 72))
				ride(e, i, CF(-6, 8.8, z * 16.4))
			end
		end
		if i % 5 == 1 then -- road signs over the lanes
			ride(block(folder, V(0.5, 0.5, 25), O, rgb(88, 92, 100), M.Metal), i, CF(-10, 17.1, 0))
			for q, words in { "CITY  ↑", "AIRPORT  ↑", "HARBOR  ↗" } do
				local b = block(folder, V(0.4, 2.2, 8), O, rgb(20, 70, 160))
				for _, f in { Enum.NormalId.Left, Enum.NormalId.Right } do
					sign(b, f, words, rgb(255, 255, 255), rgb(18, 68, 160))
				end
				ride(b, i, CF(-10, 15.7, (q - 2) * 9.6))
			end
		end
	end
	-- a dark shell so no sky shows through the gaps
	for _, b in { { V(400, 1, 46), V(0, 21.4, 0) }, { V(400, 26, 1), V(0, 9, 20.6) }, { V(400, 26, 1), V(0, 9, -20.6) }, { V(1, 26, 46), V(196, 9, 0) }, { V(1, 26, 46), V(-196, 9, 0) } } do
		block(folder, b[1], O * CF(b[2]), rgb(16, 15, 15))
	end
	-- The sun lights this scene through the roof: it works straight away, while lamps need a few
	-- seconds after the camera jumps. One lamp sweeps over the car so it feels fast
	local sweep = hidden(folder, O)
	light("SpotLight", sweep, { Face = Enum.NormalId.Bottom, Angle = 80, Range = 24, Brightness = 2, Color = rgb(255, 236, 212), Shadows = false })

	local function makeCar(): (CFrame, number) -> ()
		local car = build("Car", folder)
		local wheel = car.part("Wheel")
		local wheels = {}
		for _, w in { { 1.36, 0.345, 0.85 }, { 1.36, 0.345, -0.85 }, { -1.36, 0.36, 0.85 }, { -1.36, 0.36, -0.85 } } do
			local p = wheel:Clone()
			p.Size *= w[2] / 0.35
			p.Parent = folder
			table.insert(wheels, { p = p, at = CF(V(w[1], w[2], w[3]) * car.k) })
		end
		car.offset[wheel] = nil
		wheel:Destroy()
		return function(body: CFrame, rolled: number)
			car.all(body)
			for _, w in wheels do
				w.p.CFrame = body * w.at * CFrame.Angles(0, 0, -rolled / 1.25)
			end
		end
	end
	local hero, other = makeCar(), makeCar()
	local truck = makeTruck(folder)

	local beam = hidden(folder, O)
	light("SpotLight", beam, { Face = Enum.NormalId.Front, Angle = 70, Range = 60, Brightness = 7, Color = rgb(225, 236, 255), Shadows = false })
	local tail = hidden(folder, O)
	light("PointLight", tail, { Range = 11, Brightness = 2.5, Color = rgb(255, 30, 20) })
	return function(t)
		local gone = t * SPEED
		for i, h in home do
			local x = ((h[1] * L - gone) % (N * L)) - N * L / 2
			frames[i] = O * CF(x, 0, 0) * h[2]
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		sweep.CFrame = O * CF(L / 2 - gone % L, 16, 0)
		local yaw = 1.1 * math.cos(t * 0.9)
		local body = O * CF(0, 0.05 * math.noise(t * 7, 1), 0.7 * math.sin(t * 0.9)) * CFrame.Angles(0, rad(yaw), rad(0.25 * math.noise(t * 5, 8)))
		hero(body, gone)
		-- slower traffic: one car on the left lane, then the truck on the right
		other(O * CF(26 - t * 30, 0, -10), t * 105)
		truck(O * CF(196 - t * 36, 0, 10), t * (SPEED - 36))
		beam.CFrame = body * CFrame.lookAt(V(7.6, 2.1, 0), V(40, 0.4, 0))
		tail.CFrame = body * CF(-8.6, 2.6, 0)
		local data = { "SPEED  139 km/h", "WHEELS  1,023 turns/min", string.format("STEERING  %+.1f°", -yaw * 8) }
		if t < 2.9 then
			local a = ease(t / 2.9)
			return O * CFrame.lookAt(V(20 - 5 * a, 2.3 + 1.4 * a, 10.5 - 4 * a), V(2.5, 2.2, 0.4)), 48, 0.12, data
		end
		local a = ease((t - 2.9) / 3)
		return O * CFrame.lookAt(V(-17 + 7 * a, 5.6 - 2.4 * a, -8 - 4.5 * a), V(1 + 2 * a, 2.3, 0)), 56, 0.12, data
	end
end

-- 3. SUNSET OVER THE SEA --------------------------------------------------------
local SUNSET = 17.66
local function droneShot(folder: Folder): Update
	local O = facingSun(V(0, 1200, -12000), SUNSET, V(0, 0, -1), 0) -- the sun is straight ahead, at -Z
	local SEA = -24
	local d = build("Drone", folder)
	local k = d.k
	local prop = d.part("Prop")
	local props = {}
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local p = prop:Clone()
			p.Parent = folder
			table.insert(props, { p = p, at = CF(V(x * 0.2, 0.067, z * 0.235) * k), dir = x * z })
		end
	end
	d.offset[prop] = nil
	prop:Destroy()
	for x = -1, 1 do
		for z = -1, 1 do
			block(folder, V(2040, 2, 2040), O * CF(x * 2040, SEA, z * 2040), rgb(74, 62, 92), nil, { Reflectance = 0.45 })
		end
	end
	local rng = Random.new(7)
	-- the sun's light lying on the water: soft layers, wider and brighter towards the horizon
	local path = hidden(folder, O * CF(0, SEA + 1.05, 0))
	for i = 1, 12 do
		local flat = CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.pi / 2, 0, 0)
		local a0 = light("Attachment", path, { CFrame = CF(0, i * 0.01, 10) * flat })
		local a1 = light("Attachment", path, { CFrame = CF(0, i * 0.01, -1010) * flat })
		light("Beam", path, { Attachment0 = a0, Attachment1 = a1, CurveSize0 = 0, CurveSize1 = 0, Width0 = i * 3, Width1 = i * 45, Color = ColorSequence.new(rgb(255, 130, 70)), LightEmission = 0.4, LightInfluence = 0, Transparency = keys(0, 0.985, 1, 0.9) })
	end
	-- lines of small waves
	for _ = 1, 130 do
		local z = -10 - 700 * rng:NextNumber() ^ 2
		block(folder, V(rng:NextNumber(8, 34) * (1 - z / 260), 0.06, rng:NextNumber(0.25, 0.6) * (1 - z / 70)), O * CF(rng:NextNumber(-1, 1) * (40 - z * 1.1), SEA + 1.02, z), if rng:NextNumber() < 0.5 then rgb(122, 88, 118) else rgb(56, 46, 78))
	end
	-- islands, the far ones paler
	for i = 1, 26 do
		local far = i % 3
		local side = if i % 2 == 0 then 1 else -1
		local z = -520 - far * 330 - rng:NextNumber(0, 120)
		local x = side * rng:NextNumber(0.2, 1.05) * -z
		local tall = rng:NextNumber(26, 62) * (0.7 + far * 0.45)
		blob(folder, V(rng:NextNumber(180, 380), tall * 2, 150), O * CF(x, SEA - 8, z), rgb(58, 40, 66):Lerp(rgb(150, 92, 104), far / 2.4), M.Slate)
	end
	-- a city on the shore, with its windows on
	for i = 0, 17 do
		local h = rng:NextNumber(26, 96) * (1 - math.abs(i - 9) / 16)
		local at = O * CF(170 + i * 15, SEA + h / 2, -430 - (i % 3) * 18)
		block(folder, V(11, h, 11), at, rgb(44, 34, 58))
		for w = 1, math.floor(h / 8) do
			block(folder, V(rng:NextNumber(4, 9), 1, 0.4), at * CF(0, h / 2 - w * 7, 5.7), if rng:NextNumber() < 0.75 then rgb(255, 206, 130) else rgb(140, 220, 255), M.Neon)
		end
	end
	block(folder, V(330, 5, 60), O * CF(296, SEA + 2, -440), rgb(40, 30, 50), M.Slate)
	-- wind turbines
	local rotors: { { any } } = {}
	for i = 0, 4 do
		local at = O * CF(-190 - i * 62, SEA, -330 - i * 40)
		post(folder, 1.5, 84, at * CF(0, 42, 0), rgb(226, 214, 220))
		block(folder, V(4, 4, 9), at * CF(0, 84, 0), rgb(226, 214, 220))
		for b = 0, 2 do
			table.insert(rotors, { block(folder, V(2.4, 40, 0.7), at, rgb(232, 222, 226)), at * CF(0, 84, 5.4), b * math.pi * 2 / 3 + i })
		end
		table.insert(rotors, { block(folder, V(1.6, 1.6, 1.6), at * CF(0, 87, 0), rgb(255, 60, 50), M.Neon, BALL), nil, i })
	end
	-- a lighthouse on a rocky island, with the keeper's house beside it
	local LH = O * CF(66, SEA, -205)
	for _, q in { { 58, 15, 40, 0, 0, 0, 12 }, { 34, 17, 26, -13, 1, 6, 50 }, { 30, 14, 22, 15, 1, -5, -25 }, { 20, 11, 16, -26, 0, -4, 80 }, { 18, 9, 14, 28, 0, 5, 20 }, { 12, 8, 9, 6, 0, 18, 65 }, { 10, 6, 8, -34, 0, 6, 10 } } do
		blob(folder, V(q[1], q[2], q[3]), LH * CF(q[4], q[5], q[6]) * CFrame.Angles(rad(q[7] % 7), rad(q[7]), rad(q[7] % 9 - 4)), rgb(62, 50, 60), M.Slate)
	end
	for i = 0, 25 do -- broken rock and white water along the edge
		local a = i / 26 * math.pi * 2
		local edge = LH * CF(math.cos(a) * rng:NextNumber(27, 31), 1, math.sin(a) * rng:NextNumber(18, 21))
		block(folder, V(rng:NextNumber(2, 5), rng:NextNumber(2, 5), rng:NextNumber(2, 5)), edge * CFrame.Angles(a * 3, a * 5, a), rgb(52, 42, 54), M.Slate)
		blob(folder, V(rng:NextNumber(5, 9), 0.5, rng:NextNumber(2, 3)), edge * CF(math.cos(a) * 2, 0.2, math.sin(a) * 2), rgb(236, 206, 204))
	end
	blob(folder, V(34, 6, 24), LH * CF(1, 6.4, 0), rgb(74, 78, 58), M.Grass)
	-- the tower: many thin rings, wide at the foot and curving in towards the top
	local FOOT, TALL = 8.6, 46
	local function wide(y: number): number
		return 3.1 + 2.3 * (1 - y / TALL) ^ 1.7
	end
	post(folder, 6.3, 1.6, LH * CF(0, FOOT - 0.4, 0), rgb(150, 142, 142), M.Concrete)
	for y = 0, TALL - 1 do
		local red = (y // 9.2) % 2 == 1
		post(folder, wide(y + 0.5), 1.04, LH * CF(0, FOOT + y + 0.5, 0), if red then rgb(168, 42, 40) else rgb(236, 230, 226), M.Plaster)
	end
	-- a door with steps, and small windows that follow the stairs inside
	local face = LH * CFrame.Angles(0, rad(14), 0)
	block(folder, V(2.8, 4.6, 0.8), face * CF(0, FOOT + 2.6, wide(2) - 0.1), rgb(222, 216, 212), M.Concrete)
	block(folder, V(1.9, 3.8, 0.9), face * CF(0, FOOT + 2.3, wide(2)), rgb(56, 74, 92), M.Wood)
	for i = 0, 2 do
		block(folder, V(3.4 + i, 0.5, 1.2), face * CF(0, FOOT + 0.4 - i * 0.5, wide(0) + 0.8 + i), rgb(140, 134, 134), M.Concrete)
	end
	for i, y in { 11, 20, 29, 38 } do
		local f = LH * CFrame.Angles(0, rad(-34 + i * 22), 0) * CF(0, FOOT + y, wide(y))
		block(folder, V(1.7, 2.7, 0.5), f, rgb(210, 204, 202), M.Concrete)
		block(folder, V(1.1, 2, 0.7), f, rgb(255, 206, 128), M.Neon)
	end
	-- the walkway around the top with its railing
	local deck = FOOT + TALL
	post(folder, 3.7, 0.7, LH * CF(0, deck - 0.5, 0), rgb(222, 216, 212), M.Concrete)
	post(folder, 4.3, 0.6, LH * CF(0, deck + 0.1, 0), rgb(222, 216, 212), M.Concrete)
	post(folder, 5, 0.5, LH * CF(0, deck + 0.6, 0), rgb(46, 44, 52), M.Metal)
	for i = 0, 17 do
		local at = LH * CFrame.Angles(0, i * math.pi / 9, 0)
		block(folder, V(0.14, 2, 0.14), at * CF(0, deck + 1.8, 4.7), rgb(40, 38, 46), M.Metal)
		for _, y in { 1.4, 2.1, 2.8 } do
			block(folder, V(1.68, 0.12, 0.12), at * CFrame.Angles(0, math.pi / 18, 0) * CF(0, deck + y, 4.64), rgb(40, 38, 46), M.Metal)
		end
	end
	-- the lamp room: low wall, glass with metal bars, and a copper roof
	post(folder, 2.7, 1.5, LH * CF(0, deck + 1.5, 0), rgb(168, 42, 40), M.Metal)
	local glass = post(folder, 2.5, 4.6, LH * CF(0, deck + 4.5, 0), rgb(255, 226, 176), M.Glass)
	glass.Transparency = 0.72
	for i = 0, 9 do
		block(folder, V(0.2, 4.6, 0.2), LH * CFrame.Angles(0, i * math.pi / 5, 0) * CF(0, deck + 4.5, 2.52), rgb(40, 38, 46), M.Metal)
	end
	post(folder, 2.62, 0.2, LH * CF(0, deck + 4.5, 0), rgb(40, 38, 46), M.Metal).Transparency = 0.5
	for i = 0, 9 do -- the round roof
		local q = i / 10
		post(folder, 3.15 * math.sqrt(1 - q * q), 0.26, LH * CF(0, deck + 6.9 + i * 0.24, 0), rgb(66, 88, 84), M.Metal)
	end
	block(folder, V(0.9, 0.9, 0.9), LH * CF(0, deck + 9.6, 0), rgb(66, 88, 84), M.Metal, BALL)
	block(folder, V(0.14, 3, 0.14), LH * CF(0, deck + 11, 0), rgb(40, 38, 46), M.Metal)
	-- the keeper's house
	local home = LH * CF(-13, FOOT - 0.4, 3) * CFrame.Angles(0, rad(16), 0)
	block(folder, V(12, 6, 8), home * CF(0, 3, 0), rgb(232, 224, 220), M.Plaster)
	for _, side in { -1, 1 } do
		local half = Instance.new("WedgePart")
		half.Anchored, half.CanCollide, half.CanQuery, half.CanTouch, half.CastShadow = true, false, false, false, false
		half.Size, half.Color, half.Material = V(12.8, 3.8, 4.7), rgb(132, 52, 46), M.Slate
		half.CFrame = home * CF(0, 7.9, side * 2.35) * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
		half.Parent = folder
	end
	block(folder, V(1.4, 3.4, 1.4), home * CF(3.8, 9.6, -1.2), rgb(126, 92, 84), M.Brick)
	block(folder, V(1.8, 3.8, 0.3), home * CF(0, 2, 4), rgb(56, 74, 92), M.Wood)
	for _, x in { -3.7, 3.7 } do
		block(folder, V(2.3, 2.3, 0.2), home * CF(x, 3.3, 4), rgb(210, 204, 202), M.Wood)
		block(folder, V(1.8, 1.8, 0.4), home * CF(x, 3.3, 4), rgb(255, 206, 128), M.Neon)
		block(folder, V(0.16, 1.9, 0.5), home * CF(x, 3.3, 4), rgb(210, 204, 202))
	end
	-- a small wooden pier
	for i = 0, 6 do
		block(folder, V(4, 0.4, 2.7), LH * CF(17, 3.4, 15 + i * 2.8), rgb(104, 78, 66), M.WoodPlanks)
		if i % 2 == 0 then
			for _, x in { -1.8, 1.8 } do
				post(folder, 0.3, 7, LH * CF(17 + x, 1.4, 15 + i * 2.8), rgb(78, 58, 52), M.Wood)
			end
		end
	end
	-- the light itself: a bright lens with one beam on each side, turning together
	local lamp = block(folder, V(2.2, 2.2, 2.2), LH * CF(0, deck + 4.6, 0), rgb(255, 236, 186), M.Neon, BALL)
	light("PointLight", lamp, { Range = 24, Brightness = 2, Color = rgb(255, 222, 160), Shadows = false })
	local ends: { Attachment } = {}
	local l0 = light("Attachment", lamp, {})
	for i = 1, 2 do
		ends[i] = light("Attachment", lamp, {})
		for _, b in { { 1.6, 26, 0.55 }, { 0.8, 9, 0.35 } } do -- a wide soft beam with a bright middle
			light("Beam", lamp, { Attachment0 = l0, Attachment1 = ends[i], FaceCamera = true, Width0 = b[1], Width1 = b[2], Color = ColorSequence.new(rgb(255, 228, 176)), LightEmission = 1, LightInfluence = 0, Transparency = keys(0, b[3], 0.35, 0.82, 1, 1), Segments = 1 })
		end
	end
	-- sailing boats
	local boats: { { any } } = {}
	for i, q in { V(-52, 0, -170), V(-96, 0, -270), V(30, 0, -330) } do
		local hull = block(folder, V(13, 2.4, 4), O, rgb(240, 232, 230))
		local sail = Instance.new("WedgePart")
		sail.Anchored, sail.CanCollide, sail.CanQuery, sail.CanTouch, sail.CastShadow = true, false, false, false, false
		sail.Size, sail.Color, sail.Material = V(0.3, 19, 9), rgb(255, 238, 226), M.Fabric
		sail.Parent = folder
		table.insert(boats, { hull, sail, q, i })
	end
	-- a flock of crows: each wing bends at the shoulder and again at the wrist
	local crows: { { any } } = {}
	for i = 0, 10 do
		local near = i >= 8
		table.insert(crows, {
			body = build("Crow", folder),
			at = if near then V(-34 - (i - 8) * 9, 13 + (i - 8) * 3.2, -34 - (i - 8) * 9) else V(-46 + (i + 1) // 2 * (if i % 2 == 0 then 9 else -9), 30 + rng:NextNumber(-3, 3), -100 - (i + 1) // 2 * 6),
			speed = if near then 13 else 9,
			beat = i * 1.7,
		})
	end
	-- the golden path the sun paints on the water: hundreds of glints that twinkle
	local glints: { BasePart } = {}
	for i = 1, 190 do
		local z = -14 - 820 * (i / 190) ^ 2
		local w = 7 + -z * 0.055
		table.insert(glints, block(folder, V(rng:NextNumber(1.2, 4) * (1 - z / 210), 0.1, rng:NextNumber(0.3, 0.7) * (1 - z / 90)), O * CF(rng:NextNumber(-w, w), SEA + 1.1, z), rgb(255, 150 + rng:NextInteger(0, 60), 90), M.Neon))
	end
	local key = hidden(folder, O)
	light("PointLight", key, { Range = 40, Brightness = 2.2, Color = rgb(255, 206, 160) })
	-- it crosses in front of the sun, then comes round close to the camera
	local function where(t: number): Vector3
		local a = t / 7
		return V(-46 + 74 * a ^ 1.1, 4 + 3 * math.sin(a * 5.4) + 3 * a, -44 + 38 * a ^ 1.6 + 4 * math.sin(a * 5))
	end
	return function(t)
		local p = where(t)
		local v = (where(t + 0.05) - p) / 0.05
		local yaw = math.atan2(-v.Z, v.X)
		local bank = 14 * math.sin(t * 1.6)
		local pitch = -9 + 2 * math.noise(t * 3, 4)
		local f = O * CF(p) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(rad(bank), 0, rad(pitch))
		d.all(f)
		for i, q in props do
			q.p.CFrame = f * q.at * CFrame.Angles(0, q.dir * t * 47 + i, 0)
		end
		key.CFrame = O * CF(p + V(10, 9, 12))
		d.part("DroneLedR").Transparency = if (t * 1.6) % 1 < 0.5 then 0 else 0.6
		for _, q in rotors do
			if q[2] then
				q[1].CFrame = q[2] * CFrame.Angles(0, 0, t * 0.9 + q[3]) * CF(0, 21, 0)
			else
				q[1].Transparency = if (t + q[3] * 0.2) % 1.5 < 0.5 then 0 else 1
			end
		end
		for i, e in ends do
			local a = t * 0.8 + i * math.pi + 0.5
			e.Position = V(math.cos(a) * 180, -4, math.sin(a) * 180)
		end
		for _, b in boats do
			local at = O * CF(b[3] + V(t * 1.5, SEA + 1.8 + 0.3 * math.sin(t * 1.4 + b[4]), 0)) * CFrame.Angles(rad(3 * math.sin(t + b[4])), 0, rad(2 * math.sin(t * 1.3 + b[4])))
			b[1].CFrame = at
			b[2].CFrame = at * CF(0.6, 11, 0) * CFrame.Angles(0, -math.pi / 2, 0)
		end
		for _, c in crows :: { any } do
			local b, q = c.body, t * 8 + c.beat
			local ck = b.k
			local at = O * CF(c.at + V(t * c.speed, 0.9 * math.sin(t * 1.3 + c.beat) - 0.4 * math.sin(q), t * 1.5)) * CFrame.Angles(0, rad(-8), 0) * CFrame.Angles(rad(10 * math.sin(t * 0.9 + c.beat)), 0, rad(4))
			b.set(b.part("BirdBody"), at)
			for _, side in { -1, 1 } do
				local n = if side < 0 then "L" else "R"
				local inner = at * CF(V(0.02, 0.018, side * 0.045) * ck) * CFrame.Angles(-side * (0.12 + 0.52 * math.sin(q)), 0, 0)
				b.set(b.part("WingIn" .. n), inner)
				b.set(b.part("WingOut" .. n), inner * CF(V(0.065, 0, side * 0.2) * ck) * CFrame.Angles(-side * (-0.1 + 0.55 * math.sin(q - 0.9)), 0, 0))
			end
		end
		for i, g in glints do
			g.Transparency = math.clamp(0.42 + 1.1 * math.noise(i * 7.3, t * 1.7), 0.02, 1)
		end
		local eye = V(3 + 2 * ease(t / 7), 1 + 2 * ease(t / 7), 24)
		local aim = V(0, 9, -120):Lerp(p, 0.12)
		return O * CFrame.lookAt(eye, aim), 52 - 5 * ease(t / 7), 0.1, { string.format("LEAN  %+d°", math.round(bank)), `HEIGHT  {math.floor((p.Y - SEA) / 24 * 10) / 10} m`, `HEADING  {math.round(math.deg(yaw)) % 360}°` }
	end
end

-- 4. ROBOT FACTORY -----------------------------------------------------------
local function armShot(folder: Folder): Update
	local O = CF(0, 200, -15000)
	local L1, L2 = 1.15, 1.07
	-- poses an arm from its three joint angles and returns where the tool tip is
	local function pose(a: any, base: CFrame, yaw: number, lean: number, drop: number, tool: number): Vector3
		local k = a.k
		a.set(a.part("ArmBase"), base)
		local turn = base * CF(0, 0.4 * k, 0) * CFrame.Angles(0, yaw, 0)
		local upper = turn * CF(0.15 * k, 0.45 * k, 0) * CFrame.Angles(0, 0, -lean)
		local fore = upper * CF(0, L1 * k, 0) * CFrame.Angles(0, 0, -(drop - lean))
		local wrist = fore * CF(L2 * k, 0, 0) * CFrame.Angles(0, 0, -(tool - drop))
		a.set(a.part("ArmTurn"), turn)
		a.set(a.part("ArmUpper"), upper)
		a.set(a.part("ArmFore"), fore)
		a.set(a.part("ArmWrist"), wrist)
		return (wrist * CF(V(0.52, -0.185, 0) * k)).Position
	end
	local a = build("Arm", folder)
	local k = a.k
	a.set(a.part("WorkPiece"), O * CF(V(1.75, 0, 0) * k))
	block(folder, V(300, 1, 300), O * CF(0, -0.5, 0), rgb(62, 66, 73), M.Concrete, { Reflectance = 0.06 })
	-- the hall: walls, steel posts, windows high up, strips of light
	block(folder, V(300, 90, 1), O * CF(0, 40, -70), rgb(64, 78, 104))
	block(folder, V(1, 90, 300), O * CF(-90, 40, 0), rgb(64, 78, 104))
	for i = -3, 3 do
		block(folder, V(2.4, 80, 3), O * CF(i * 22, 38, -67), rgb(58, 66, 82), M.Metal)
		block(folder, V(14, 0.5, 0.5), O * CF(i * 22 + 11, 24, -66), rgb(90, 190, 255), M.Neon)
		block(folder, V(14, 6, 0.5), O * CF(i * 22 + 11, 32, -68), rgb(70, 110, 170), M.Neon)
		block(folder, V(1, 1, 120), O * CF(i * 22, 30, -8), rgb(50, 56, 68), M.Metal)
		block(folder, V(11, 0.4, 1.6), O * CF(i * 22 + 11, 27, -20), rgb(226, 240, 255), M.Neon)
		block(folder, V(11, 0.4, 1.6), O * CF(i * 22 + 11, 27, -44), rgb(226, 240, 255), M.Neon)
	end
	for i, y in { 20, 21.6, 18.4 } do
		block(folder, V(300, 1.1, 1.1), O * CF(0, y, -62 + i), if i == 1 then rgb(190, 70, 50) elseif i == 2 then rgb(70, 130, 190) else rgb(120, 126, 136), M.Metal, CYL)
	end
	-- painted floor lines and a yellow safety fence
	block(folder, V(300, 0.05, 0.7), O * CF(0, 0.03, 9.5), rgb(224, 168, 32))
	block(folder, V(300, 0.05, 0.7), O * CF(0, 0.03, -11), rgb(224, 168, 32))
	for i = -8, 12 do
		block(folder, V(0.4, 6, 0.4), O * CF(i * 6 - 12, 3, -12), rgb(236, 180, 30), M.Metal)
		block(folder, V(6, 0.25, 0.2), O * CF(i * 6 - 9, 5.8, -12), rgb(236, 180, 30), M.Metal)
		block(folder, V(6, 5, 0.05), O * CF(i * 6 - 9, 3, -12), rgb(150, 164, 184), M.DiamondPlate, { Transparency = 0.82 })
	end
	-- the car line behind: bodies glide past while other arms weld them
	block(folder, V(300, 1.6, 9), O * CF(0, 1, -27), rgb(44, 48, 56), M.Metal)
	for _, z in { -22.4, -31.6 } do
		block(folder, V(300, 0.3, 0.3), O * CF(0, 1.9, z), rgb(80, 220, 190), M.Neon)
	end
	local bodies: { { any } } = {}
	local car = Models:WaitForChild("Car")
	for i = 0, 5 do
		for _, n in { "CarBody", if i % 2 == 0 then "CarTrim" else "" } do
			local src = car:FindFirstChild(n) :: MeshPart?
			if src then
				local p = src:Clone()
				p.CastShadow = false
				p.Parent = folder
				table.insert(bodies, { p, i, CF((src:GetAttribute("Center") :: Vector3) * 3.5) * CFrame.Angles(0, math.pi, 0) })
			end
		end
	end
	local helpers: { { any } } = {}
	for i, q in { { V(-22, 0, -17), 90 }, { V(2, 0, -17), 90 }, { V(-10, 0, -38), -90 }, { V(16, 0, -38), -90 } } do
		local h = build("Arm", folder)
		h.part("WorkPiece"):Destroy()
		for p in h.offset do
			if p.Parent == nil then
				h.offset[p] = nil
			end
		end
		local s = block(folder, V(0.7, 0.7, 0.7), O, rgb(190, 224, 255), M.Neon, BALL)
		local e = light("ParticleEmitter", s, { Texture = "rbxasset://textures/particles/SquareParticle.png", Rate = 45, Lifetime = NumberRange.new(0.3, 0.8), Speed = NumberRange.new(8, 20), SpreadAngle = Vector2.new(80, 80), Acceleration = V(0, -44, 0), Size = keys(0, 0.16, 1, 0.05), Color = colors(0, rgb(255, 246, 214), 1, rgb(255, 130, 40)), LightEmission = 1, LightInfluence = 0, Brightness = 5, Enabled = false })
		table.insert(helpers, { h, O * CF(q[1]) * CFrame.Angles(0, rad(q[2]), 0), s, e, i })
	end
	-- control desk with moving graphs, crates, and a board on the wall
	local desk = O * CF(-15, 0, -7) * CFrame.Angles(0, rad(34), 0)
	block(folder, V(7, 4, 3), desk * CF(0, 2, 0), rgb(196, 202, 212), M.Metal)
	local screen = block(folder, V(6.4, 3.8, 0.3), desk * CF(0, 6.2, 0) * CFrame.Angles(rad(-10), 0, 0), rgb(10, 16, 28))
	local g = light("SurfaceGui", screen, { Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = 40, LightInfluence = 0, Brightness = 2 })
	light("Frame", g, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(8, 18, 34), BorderSizePixel = 0 })
	local bars: { Frame } = {}
	for i = 1, 14 do
		table.insert(bars, light("Frame", g, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0.04 + (i - 1) * 0.067, 0.94), Size = UDim2.fromScale(0.045, 0.3), BackgroundColor3 = if i % 4 == 0 then rgb(255, 196, 70) else rgb(70, 218, 255), BorderSizePixel = 0 }))
	end
	local wall = block(folder, V(26, 5, 0.5), O * CF(-34, 14.5, -56), rgb(8, 14, 26))
	sign(wall, Enum.NormalId.Back, "LINE 2  RUNNING", rgb(104, 240, 168), rgb(8, 16, 28), 16)
	for i, q in { V(-28, 0, -5), V(-33, 0, -5), V(-30, 4, -5), V(24, 0, -8.4), V(29, 0, -8.2) } do
		block(folder, V(4.4, 4, 4.4), O * CF(q + V(0, 2, 0)) * CFrame.Angles(0, rad(i * 9), 0), rgb(150, 104, 58), M.WoodPlanks)
	end
	-- robots that carry parts across the floor by themselves
	local carts: { { any } } = {}
	for i = 0, 1 do
		local c1 = block(folder, V(6, 1.4, 4), O, rgb(230, 234, 240))
		local c2 = block(folder, V(6.1, 0.3, 4.1), O, rgb(70, 218, 255), M.Neon)
		local c3 = block(folder, V(3.6, 2.6, 3), O, rgb(120, 128, 140), M.Metal)
		table.insert(carts, { c1, c2, c3, i })
	end
	local tip = block(folder, V(0.2, 0.2, 0.2), O, rgb(225, 240, 255), M.Neon, BALL)
	local flash = light("PointLight", tip, { Range = 18, Brightness = 0, Color = rgb(170, 205, 255), Shadows = false })
	local sparks = light("ParticleEmitter", tip, { Texture = "rbxasset://textures/particles/SquareParticle.png", Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NumberSequence.new(1.8), Rate = 150, Lifetime = NumberRange.new(0.3, 0.9), Speed = NumberRange.new(10, 26), SpreadAngle = Vector2.new(75, 75), Acceleration = V(0, -46, 0), Size = keys(0, 0.13, 1, 0.04), Color = colors(0, rgb(255, 250, 225), 0.4, rgb(255, 196, 92), 1, rgb(255, 104, 30)), LightEmission = 1, LightInfluence = 0, Brightness = 6, EmissionDirection = Enum.NormalId.Top, Enabled = false })
	local fume = light("ParticleEmitter", tip, { Texture = SMOKE, Rate = 9, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(2, 4), Size = keys(0, 0.5, 1, 4), Transparency = keys(0, 0.8, 1, 1), Color = ColorSequence.new(rgb(170, 185, 205)), Enabled = false })
	local TOOL = 44
	return function(t)
		-- extra soft light until the real lights have warmed up
		Lighting.Ambient = rgb(128, 134, 152):Lerp(rgb(78, 88, 114), ease((t - 0.6) / 2.4))
		-- the weld runs along a line; between passes the arm lifts and swings back
		local lift = math.clamp(1 - math.abs(t - 0.2) / 1.0, 0, 1)
		local z = -0.3 + 0.62 * math.clamp((t - 1) / 4.8, 0, 1)
		z -= 0.5 * ease(lift)
		local target = V(1.62, 0.875 + 0.42 * ease(lift), z)
		local reach = math.sqrt(target.X ^ 2 + target.Z ^ 2)
		local yaw = math.atan2(-target.Z, target.X)
		local c, s = math.cos(rad(TOOL)), math.sin(rad(TOOL))
		local dx = reach - (0.52 * c - 0.185 * s) - 0.15
		local dy = target.Y + (0.52 * s + 0.185 * c) - 0.85
		local D = math.min(math.sqrt(dx * dx + dy * dy), L1 + L2 - 0.001)
		local up = math.atan2(dy, dx) + math.acos((L1 * L1 + D * D - L2 * L2) / (2 * L1 * D))
		local lean = math.pi / 2 - up
		local drop = -math.atan2(dy - L1 * math.sin(up), dx - L1 * math.cos(up))
		tip.CFrame = CF(pose(a, O, yaw, lean, drop, rad(TOOL)))
		local welding = t > 1.25
		sparks.Enabled = welding
		fume.Enabled = welding
		local flick = if welding then 0.5 + 0.5 * math.random() else 0
		flash.Brightness = 1.5 * flick
		tip.Transparency = if welding then 0.1 + 0.4 * math.random() else 1
		-- the line behind
		for _, b in bodies do
			local x = ((b[2] * 27 + t * 5.5) % 162) - 90
			b[1].CFrame = O * CF(x, 2.3, -27) * b[3]
		end
		for _, h in helpers do
			local q = t * 1.3 + h[5] * 1.7
			local at = pose(h[1], h[2], 0.5 * math.sin(q * 0.8), rad(14 + 7 * math.sin(q)), rad(26 + 8 * math.sin(q * 1.3)), rad(52))
			h[3].CFrame = CF(at)
			local on = t > 0 and math.sin(q * 1.9) > -0.2
			h[4].Enabled = on
			h[3].Transparency = if on then 0.5 * math.random() else 1
		end
		for _, q in carts do
			local at = O * CF(((q[4] * 60 + t * 8) % 120) - 62, 0.9, -9 + q[4] * 1.2)
			q[1].CFrame, q[2].CFrame, q[3].CFrame = at, at * CF(0, -0.5, 0), at * CF(0, 1.9, 0)
		end
		for i, b in bars do
			b.Size = UDim2.fromScale(0.045, 0.25 + 0.6 * math.abs(math.noise(i * 0.4, t * 1.1)) + 0.1)
		end
		local q = ease(t / 6)
		local ang = rad(62 - 34 * q)
		local far = 18.5 - 5 * q
		return O * CFrame.lookAt(V(5.2 + math.cos(ang) * far, 7.4 - 0.8 * q, math.sin(ang) * far), V(5.2 + 1.3 * q, 5.8 - 0.7 * q, 0)), 48, 0.05, { string.format("SHOULDER  %.1f°", math.deg(lean)), string.format("ELBOW  %.1f°", math.deg(drop - lean)), if welding then "WELDER  on" else "WELDER  moving" }
	end
end

-- 5. YOUR BENCH ---------------------------------------------------------------
local function chipShot(): Update
	local chip = Scene.part("Chip").Position
	local ambient, exposure = Lighting.Ambient, Lighting.ExposureCompensation
	return function(t)
		-- extra soft light until the bench lamps have warmed up
		local warm = ease((t - 1.2) / 3.4)
		Lighting.Ambient = rgb(255, 246, 232):Lerp(ambient, warm)
		Lighting.ExposureCompensation = exposure + 1.1 * (1 - warm)
		Scene.setSignals(ease((t - 1.2) / 1.5))
		local a = ease(t / 5.6)
		local from, to = Scene.at(1.5, 2.5, 3.6), chip + V(0.35, 2.3, 1.7)
		local eye = from:Lerp(to, 1 - (1 - a) ^ 2.2)
		local target = Scene.at(0, 0.5, -0.6):Lerp(chip, ease(math.min(a * 1.8, 1)))
		return CFrame.lookAt(eye, target), 40 - 8 * a, 0, { "SPEED  up to 80 MHz", "CODE SPACE  128 KB", "WAITING FOR  you" }
	end
end

-- look = lighting, sky = sun and stars, haze = air, clouds = moving clouds
local shots: { Shot } = {
	{ seconds = 7.6, kicker = "EMBEDDED SYSTEM 01", title = "ROCKET", accent = rgb(255, 158, 84), loading = "Fueling the rocket",
		body = "It feels every wobble and steers its engines to stay straight.", sound = "rocket", soundAt = 2.0, make = rocketShot,
		tint = rgb(255, 238, 224), look = { ClockTime = 6.22, Brightness = 2.6, Ambient = rgb(246, 232, 236), OutdoorAmbient = rgb(246, 232, 236), ExposureCompensation = 0.2, EnvironmentDiffuseScale = 0.7, EnvironmentSpecularScale = 0.8 },
		sky = { SunAngularSize = 9, StarCount = 3000 }, clouds = { Cover = 0.56, Density = 0.32, Color = rgb(255, 196, 170) },
		haze = { Density = 0.31, Offset = 0.16, Color = rgb(196, 150, 156), Decay = rgb(255, 136, 82), Glare = 0.6, Haze = 2 } },
	{ seconds = 5.9, kicker = "EMBEDDED SYSTEM 02", title = "SPORTS CAR", accent = rgb(96, 200, 255), loading = "Starting the car",
		body = "Around 100 small computers can share one car. Engine, brakes, airbags, lights.", sound = "car", make = carShot,
		tint = rgb(255, 240, 224), look = { ClockTime = 13.5, Brightness = 3, Ambient = rgb(104, 100, 112), OutdoorAmbient = rgb(104, 100, 112), ExposureCompensation = 0.15, EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.5, FogColor = rgb(26, 24, 34), FogStart = 70, FogEnd = 200 } },
	{ seconds = 7, kicker = "EMBEDDED SYSTEM 03", title = "DRONE", accent = rgb(255, 140, 120), loading = "Charging the drone",
		body = "It checks which way is up, then corrects four motors. Over and over.", sound = "drone", make = droneShot,
		tint = rgb(255, 228, 204), look = { ClockTime = SUNSET, Brightness = 2.6, Ambient = rgb(150, 124, 142), OutdoorAmbient = rgb(176, 142, 152), ExposureCompensation = 0.15, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 1 },
		sky = { SunAngularSize = 26, StarCount = 0 }, clouds = { Cover = 0.6, Density = 0.22, Color = rgb(255, 170, 140) },
		haze = { Density = 0.33, Offset = 0.35, Color = rgb(255, 150, 96), Decay = rgb(255, 92, 50), Glare = 2.2, Haze = 2.7 } },
	{ seconds = 6.2, kicker = "EMBEDDED SYSTEM 04", title = "ROBOT ARM", accent = rgb(255, 205, 84), loading = "Waking up the robots",
		body = "Every joint goes exactly where the code tells it.", sound = "weld", soundAt = 1.2, make = armShot,
		look = { ClockTime = 13, Brightness = 1.5, Ambient = rgb(60, 70, 96), OutdoorAmbient = rgb(60, 70, 96), ExposureCompensation = 0.4, EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.35, FogColor = rgb(20, 28, 44), FogStart = 34, FogEnd = 150 } },
	{ seconds = 6.6, kicker = "WHAT RUNS THEM ALL?", title = "A TINY COMPUTER", accent = rgb(70, 218, 255), loading = "Powering up your bench",
		body = "It's called a microcontroller. Today, you write its code.", make = chipShot, late = true, lead = 1.2, look = {} },
}

-- PLACES YOU HELP -------------------------------------------------------------
-- After a job works, the camera visits the place that uses it. update(t, lamp): lamp is how bright
-- your own code makes the light right now, from 0 to 1.
-- For a colour job lamp is the colour itself. chip is the player's running chip: a place can shine
-- light on its sensor or send it a message.
export type Visit = (number, any, any) -> (CFrame, number, number?)

-- a lamp that follows the player's code
local function codeLamp(part: BasePart, color: Color3, range: number): (any) -> ()
	local l = light("PointLight", part, { Range = range, Brightness = 0, Color = color, Shadows = false })
	local dark = color:Lerp(rgb(0, 0, 0), 0.82)
	return function(level: any)
		if typeof(level) == "Color3" then
			part.Color, part.Material, l.Color, l.Brightness = level, M.Neon, level, 1.6
			return
		end
		part.Color = dark:Lerp(color, level)
		part.Material = if level > 0.5 then M.Neon else M.Glass
		l.Brightness = 1.6 * level
	end
end

local function robotVisit(folder: Folder): Visit
	local update = armShot(folder)
	-- a signal tower beside the robot
	local at = CF(0, 200, -15000) * CF(14.5, 0, -2)
	post(folder, 0.9, 0.3, at * CF(0, 0.15, 0), rgb(40, 44, 52), M.Metal)
	post(folder, 0.18, 6.4, at * CF(0, 3.2, 0), rgb(190, 196, 206), M.Metal)
	post(folder, 0.62, 0.9, at * CF(0, 6.75, 0), rgb(54, 18, 18), M.Glass)
	post(folder, 0.62, 0.9, at * CF(0, 7.7, 0), rgb(58, 44, 14), M.Glass)
	local set = codeLamp(post(folder, 0.66, 1.1, at * CF(0, 8.75, 0), rgb(30, 210, 40)), rgb(30, 210, 40), 12)
	post(folder, 0.66, 0.14, at * CF(0, 9.38, 0), rgb(40, 44, 52), M.Metal)
	return function(t, lamp)
		update(3.4 - 1.9 * math.cos(t * 0.6)) -- back and forth along the weld
		Lighting.Ambient = rgb(132, 138, 158)
		set(lamp)
		local a = ease(t / 7)
		return CF(0, 200, -15000) * CFrame.lookAt(V(20 - 2 * a, 8.4, 15 - 1.5 * a), V(8, 5.6, 0)), 50
	end
end

-- the same robot, but it freezes while the red stop light is on
local function stopVisit(folder: Folder): Visit
	local update = armShot(folder)
	local O = CF(0, 200, -15000)
	local at = O * CF(14.5, 0, -2)
	post(folder, 0.9, 0.3, at * CF(0, 0.15, 0), rgb(40, 44, 52), M.Metal)
	post(folder, 0.18, 6.4, at * CF(0, 3.2, 0), rgb(190, 196, 206), M.Metal)
	local red = codeLamp(post(folder, 0.66, 1.1, at * CF(0, 6.9, 0), rgb(255, 40, 30)), rgb(255, 40, 30), 14)
	post(folder, 0.62, 0.9, at * CF(0, 7.95, 0), rgb(58, 44, 14), M.Glass)
	local green = codeLamp(post(folder, 0.66, 1.1, at * CF(0, 9, 0), rgb(30, 210, 40)), rgb(30, 210, 40), 12)
	post(folder, 0.66, 0.14, at * CF(0, 9.62, 0), rgb(40, 44, 52), M.Metal)
	local clock, before, speed = 0, 0, 1
	local words: any = nil
	for _, d in folder:GetDescendants() do
		if d:IsA("TextLabel") and d.Text:find("RUNNING") then
			words = d
		end
	end
	return function(t, lamp)
		if words then
			words.Text = if lamp > 0.5 then "LINE 2  STOPPED" else "LINE 2  RUNNING"
			words.TextColor3 = if lamp > 0.5 then rgb(255, 84, 72) else rgb(104, 240, 168)
		end
		local dt = t - before
		before = t
		-- it brakes hard and gets going again softly
		speed += ((if lamp > 0.5 then 0 else 1) - speed) * (1 - math.exp(-(if lamp > 0.5 then 22 else 4) * dt))
		clock += dt * speed
		update(3.4 - 1.9 * math.cos(clock * 0.6))
		if lamp > 0.5 then -- no welding while it is stopped
			for _, d in folder:GetDescendants() do
				if d:IsA("ParticleEmitter") then
					d.Enabled = false
				end
			end
		end
		Lighting.Ambient = rgb(132, 138, 158):Lerp(rgb(150, 104, 112), lamp)
		red(lamp)
		green(1 - lamp)
		local a = ease(t / 7)
		return O * CFrame.lookAt(V(20 - 2 * a, 8.4, 15 - 1.5 * a), V(8, 5.6, 0)), 50
	end
end

-- the drone hangs in the air and only wobbles a little
local function droneVisit(folder: Folder): Visit
	local update = droneShot(folder)
	local props = {}
	for _, p in folder:GetDescendants() do
		if p.Name == "Prop" then
			table.insert(props, p)
		end
	end
	return function(t)
		local at = 4.75 + 0.22 * math.sin(t * 0.7)
		local cf, zoom = update(at)
		for i, p in props do
			(p :: BasePart).CFrame *= CFrame.Angles(0, (t - at) * 47 * (if i % 2 == 0 then 1 else -1), 0)
		end
		return cf, zoom - 7 * ease(t / 6)
	end
end

-- a drive through dark and bright stretches. The tunnel shines on the chip's light sensor.
local function carVisit(folder: Folder): Visit
	local update = carShot(folder)
	local beam: SpotLight? = nil
	for _, d in folder:GetDescendants() do
		if d:IsA("SpotLight") and d.Brightness == 7 then
			beam = d
		end
	end
	local O = CF(0, 200, -9000)
	local shown = 0
	return function(t, lamp, chip)
		update(t)
		local dark = ease(math.clamp(0.5 - 0.9 * math.cos(t * 1.15), 0, 1))
		chip.light = 3000 - 2400 * dark
		Lighting.Ambient = rgb(196, 190, 196):Lerp(rgb(14, 14, 22), dark)
		Lighting.OutdoorAmbient = Lighting.Ambient
		Lighting.Brightness = 3 * (1 - dark)
		shown += (lamp - shown) * 0.35
		if beam then
			beam.Brightness = 26 * shown
			beam.Angle = 58
		end
		local a = ease(t / 8)
		return O * CFrame.lookAt(V(-15 + 2 * a, 7.4 - a, -8 + 1.5 * a), V(9, 1.6, 0.5)), 58
	end
end

-- the rocket waits for the player's green light
local function launchVisit(folder: Folder): Visit
	local update = rocketShot(folder)
	local clock, before, sent, last = 0, 0, false, CFrame.identity
	return function(t, lamp, chip)
		local dt = t - before
		before = t
		if t > 2.4 and not sent then
			sent = true
			chip:sendTo(9600, "K")
		end
		if lamp > 0.5 or clock > 1.85 then
			clock = math.max(clock, 1.6) + dt
		else
			clock = math.min(clock + dt, 1.6)
		end
		local cf, zoom, shake = update(clock)
		if clock < 8.4 then
			last = cf
		end
		-- at the end the camera stays and the rocket flies out of the picture
		return last, zoom, shake * math.clamp((11 - clock) / 3, 0.1, 1)
	end
end

-- high above the Earth: a ship flies up to the door that your light is marking
local function stationVisit(folder: Folder): Visit
	local O = CF(0, 3000, -18000)
	local st = build("Station", folder)
	st.all(O)
	local k = st.k
	local earth = build("Earth", folder)
	local ground = O * CF(-150, -700, -420)
	-- thin blue air: soft rings behind the planet, so only the edge glows
	local sheet = hidden(folder, ground, V(1900, 1900, 1))
	local air = light("SurfaceGui", sheet, { Face = Enum.NormalId.Front, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(1900, 1900), LightInfluence = 0, Brightness = 1.4 })
	local rings: { Frame } = {}
	for i = 1, 8 do
		rings[i] = light("Frame", air, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = rgb(80, 165, 255), BackgroundTransparency = 0.84, BorderSizePixel = 0 })
		light("UICorner", rings[i], { CornerRadius = UDim.new(0.5, 0) })
	end
	local rng = Random.new(5)
	for _ = 1, 140 do
		local d = (V(-0.8, rng:NextNumber(-0.1, 0.6), -0.6) + rng:NextUnitVector() * 0.75).Unit
		block(folder, Vector3.one * rng:NextNumber(0.8, 2.4), O * CF(d * 950), rgb(255, 255, 255):Lerp(rgb(150, 190, 255), rng:NextNumber()), M.Neon, BALL)
	end
	-- the station's name
	local plate = block(folder, V(0.4, 4.2, 25), O * CF(0.6, 11.8, 14), rgb(20, 34, 72), M.Metal)
	sign(plate, Enum.NormalId.Right, "RoSPACE STATION", rgb(235, 244, 255), rgb(18, 40, 96), 24)
	local lamps = {}
	for _, z in { -1, 1 } do
		local p = V(8.55, 1.15, z * 1.35) * k
		block(folder, V(0.8, 1.9, 1.9), O * CF(p - V(0.6, 0, 0)), rgb(40, 44, 52), M.Metal, CYL)
		table.insert(lamps, codeLamp(block(folder, V(1.7, 1.7, 1.7), O * CF(p), rgb(255, 40, 30), nil, BALL), rgb(255, 40, 30), 13))
	end
	-- the ship is the top of your rocket
	local ship = (Models:WaitForChild("Rocket"):FindFirstChild("RocketTop") :: MeshPart):Clone()
	ship.Size *= 0.42
	ship.CastShadow = false
	ship.Parent = folder
	local puff = hidden(folder, O)
	local jet = light("ParticleEmitter", puff, { Texture = SMOKE, EmissionDirection = Enum.NormalId.Front, Rate = 14, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(9, 14), SpreadAngle = Vector2.new(8, 8), Size = keys(0, 0.4, 1, 3), Transparency = keys(0, 0.5, 1, 1), LightInfluence = 0, Color = ColorSequence.new(rgb(225, 236, 255)) })
	return function(t, lamp)
		for _, set in lamps do
			set(lamp)
		end
		earth.all(ground * CFrame.Angles(rad(-57), 0, 0) * CFrame.Angles(0, rad(t * 0.5), 0))
		local x = 45 + 62 * (1 - ease(t / 15)) ^ 1.3
		local roll = 0.5 * (1 - ease(t / 12))
		local at = O * CF(x, 0, 0) * CFrame.Angles(roll, 0, 0) * CFrame.Angles(0, 0, math.pi / 2)
		ship.CFrame = at
		puff.CFrame = O * CFrame.lookAt(V(x - 6, 2.6, 2), V(x - 14, 5, 6))
		jet.Enabled = t < 13 and t % 1.6 < 0.5
		local a = ease(t / 12)
		local eye = O * CFrame.lookAt(V(66 - 8 * a, 17 - 3 * a, 48 - 6 * a), V(26, -1, -4))
		-- the rings face the camera and fit how big the planet looks from here
		sheet.CFrame = CFrame.lookAt(ground.Position, eye.Position)
		local d = (eye.Position - ground.Position).Magnitude
		local edge = d * math.tan(math.asin(600 / d)) * 2 / 1900
		for i, ring in rings do
			ring.Size = UDim2.fromScale(edge * (1 + i * 0.0045), edge * (1 + i * 0.0045))
		end
		return eye, 52
	end
end

local visits: { [string]: any } = {
	station = { make = stationVisit, sky = { StarCount = 5000, SunAngularSize = 0 },
		look = { ClockTime = 0, Brightness = 5, Ambient = rgb(120, 126, 146), OutdoorAmbient = rgb(120, 126, 146), ExposureCompensation = 0.2, EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0.3 } },
	robot = { look = shots[4].look, make = robotVisit },
	stop = { look = shots[4].look, make = stopVisit },
	drone = { look = shots[3].look, sky = shots[3].sky, clouds = shots[3].clouds, haze = shots[3].haze, tint = shots[3].tint, make = droneVisit, sound = "drone", soundNow = true },
	car = { look = shots[2].look, tint = shots[2].tint, make = carVisit, sound = "car", soundNow = true },
	launch = { look = shots[1].look, sky = shots[1].sky, clouds = shots[1].clouds, haze = shots[1].haze, tint = shots[1].tint, make = launchVisit, sound = "rocket" },
}
visits.orange = visits.station
return {
	intro = shots,
	visits = visits,
	-- the thread that builds in the background, or nil when it's done
	gentle = function(t: thread?)
		gentle = t
		slice = os.clock()
	end,
}
