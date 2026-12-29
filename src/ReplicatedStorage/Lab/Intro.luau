--!strict
-- The animated opening. It starts right on the launch pad. While the rocket waits there, the rest of
-- the game loads in the background. Then the rocket takes off and the other scenes follow.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lab = script.Parent
local Ui = require(Lab.Ui)
local Scene = require(Lab.Scene)
local scenes = require(Lab:WaitForChild("IntroScenes"))
local shots = scenes.intro
local C = Ui.Colors
local camera = workspace.CurrentCamera

local Intro = {}
type Built = { folder: Folder, update: (number, number?) -> (CFrame, number, number, { string }) }

-- LIGHT, SKY AND AIR -----------------------------------------------------------
local LOOK = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "FogColor", "FogStart", "FogEnd" }
local SKY = { "SunAngularSize", "StarCount" }
local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local sky = Lighting:FindFirstChildOfClass("Sky")
local saved: { [string]: any } = {}
local air: { Instance } = {}
local warmUp: Tween? = nil
local function remember()
	saved.fov = camera.FieldOfView
	if saved.ClockTime then
		return -- the normal light only has to be noted once
	end
	for _, key in LOOK do
		saved[key] = (Lighting :: any)[key]
	end
	for _, key in SKY do
		saved[key] = if sky then (sky :: any)[key] else 0
	end
	saved.saturation = if grade then grade.Saturation else 0
	saved.tint = if grade then grade.TintColor else Color3.new(1, 1, 1)
end
local function clearAir()
	for _, a in air do
		a:Destroy()
	end
	table.clear(air)
end
local function restore()
	if warmUp then
		warmUp:Cancel()
		warmUp = nil
	end
	clearAir()
	for _, key in LOOK do
		(Lighting :: any)[key] = saved[key]
	end
	if sky then
		for _, key in SKY do
			(sky :: any)[key] = saved[key]
		end
	end
	if grade then
		grade.Saturation, grade.TintColor = saved.saturation, saved.tint
	end
	camera.FieldOfView = saved.fov
end
-- the bench lamps need a moment after the camera jumps back, so help with soft light
local function softLight()
	Lighting.Ambient = Color3.fromRGB(235, 228, 216)
	Lighting.ExposureCompensation = saved.ExposureCompensation + 0.8
	-- stays on for three seconds, then fades
	local fade = TweenService:Create(Lighting, TweenInfo.new(4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, 3), { Ambient = saved.Ambient, ExposureCompensation = saved.ExposureCompensation })
	fade:Play()
	warmUp = fade
end
local function apply(shot: any)
	restore()
	for key, v in shot.look do
		(Lighting :: any)[key] = v
	end
	if sky then
		for key, v in shot.sky or {} do
			(sky :: any)[key] = v
		end
	end
	if grade and shot.tint then
		grade.TintColor = shot.tint
	end
	if grade and next(shot.look) then
		grade.Saturation = 0.1
	end
	if shot.haze then
		table.insert(air, Ui.new("Atmosphere", shot.haze))
		air[#air].Parent = Lighting
	end
	if shot.clouds then
		table.insert(air, Ui.new("Clouds", shot.clouds))
		air[#air].Parent = workspace.Terrain
	end
end

-- SOUND -------------------------------------------------------------------------
-- { sound, volume, speed, start time, wait, speed it bends to, how long the bend takes }
local SOUNDS: { [string]: { { number } } } = {
	rocket = { { 9117963953, 0.9, 0.5, 0.2, 0, 0.9, 1.6 }, { 9125970740, 1.6, 0.6, 0, 0, 1.25, 5 }, { 9114362135, 0.65, 0.75, 0, 0.1 } },
	car = { { 9116386858, 1.5, 1.5, 1, 0, 1.75, 5 }, { 9125773492, 0.9, 1, 0.5, 0 }, { 9125773659, 0.7, 1, 0, 2.8 } },
	drone = { { 9116386858, 0.8, 2.4, 4, 0, 2.7, 6 }, { 9114265349, 0.16, 2.3, 1, 0 }, { 9120120096, 0.7, 1.1, 0.6, 2 } },
	weld = { { 9118377325, 0.8, 0.8, 0, 0 }, { 9114235945, 1.3, 1.1, 5, 1.2 }, { 9119005702, 0.6, 0.9, 0, 3 } },
}
local soundFolder = Ui.new("Folder", { Name = "IntroSounds", Parent = Scene.speaker })
local kit: { [string]: { AudioPlayer } } = {}
for name, layers in SOUNDS do
	kit[name] = {}
	for _, s in layers do
		local a = Ui.new("AudioPlayer", { Name = name, Asset = "rbxassetid://" .. s[1], Parent = soundFolder })
		Ui.new("Wire", { SourceInstance = a, TargetInstance = Scene.speaker, Parent = a })
		table.insert(kit[name], a)
	end
end
local playing = 0
local function startSound(name: string)
	playing += 1
	local mine = playing
	for i, s in SOUNDS[name] do
		task.delay(s[5], function()
			if mine ~= playing then
				return
			end
			local a = kit[name][i]
			a.Volume, a.PlaybackSpeed, a.TimePosition = s[2], s[3], s[4]
			a:Play()
			if s[7] then
				Ui.tween(a, s[7], { PlaybackSpeed = s[6] })
			end
		end)
	end
end
local function stopSound(seconds: number)
	playing += 1
	local mine = playing
	for _, list in kit do
		for _, a in list do
			if a.IsPlaying then
				Ui.tween(a, seconds, { Volume = 0 })
				task.delay(seconds + 0.05, function()
					if mine == playing then
						a:Stop()
					end
				end)
			end
		end
	end
end

-- GETTING READY --------------------------------------------------------------------
local built: { [number]: Built } = {}
local downloaded = false

local function cameraAt(cf: CFrame, zoom: number)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = zoom
	camera.CFrame = cf
end

-- Downloads the models and sounds in list. onStep(done, total) reports how far along it is.
local function download(list: { Instance }, onStep: (number, number) -> ())
	local done, busy = 0, 0
	-- six at a time: faster than one by one, and the bar moves smoothly
	for _, item in list do
		while busy >= 6 do
			task.wait()
		end
		busy += 1
		task.spawn(function()
			-- if something doesn't arrive, ask for it again, up to three times
			for try = 1, 3 do
				local missing = false
				pcall(ContentProvider.PreloadAsync, ContentProvider, { item }, function(_, status: Enum.AssetFetchStatus)
					missing = missing or status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut
				end)
				if not missing then
					break
				end
				task.wait(0.4 * try)
			end
			busy -= 1
			done += 1
			onStep(done, #list)
		end)
	end
	while busy > 0 do
		task.wait()
	end
end
local RACE = { Rocket = true, Truck = true } -- what the launch pad needs, so it comes first
local function pick(launchPad: boolean): { Instance }
	local list: { Instance } = {}
	for _, m in Lab.IntroModels:GetChildren() do
		if (RACE[m.Name] == true) == launchPad then
			for _, p in m:GetDescendants() do
				if p:IsA("MeshPart") or p:IsA("SurfaceAppearance") then
					table.insert(list, p)
				end
			end
		end
	end
	if not launchPad then
		for _, a in Scene.speaker:GetDescendants() do
			if a:IsA("AudioPlayer") then
				table.insert(list, a)
			end
		end
	end
	return list
end

local making: Folder? = nil
local function makeScene(i: number)
	local folder = Ui.new("Folder", { Name = "IntroScene" .. i, Parent = workspace })
	making = folder
	local update = shots[i].make(folder)
	for _, e in folder:GetDescendants() do
		if e:IsA("ParticleEmitter") then
			e.Enabled = false
		end
	end
	-- put everything in its place without touching the light of the scene that is playing
	local ambient, exposure = Lighting.Ambient, Lighting.ExposureCompensation
	update(0)
	Lighting.Ambient, Lighting.ExposureCompensation = ambient, exposure
	built[i] = { folder = folder, update = update }
	making = nil
end

local function cover(gui: ScreenGui, z: number): Frame
	return Ui.new("Frame", { Position = UDim2.fromOffset(-150, -80), Size = UDim2.new(1, 300, 1, 160), BackgroundColor3 = Color3.fromRGB(3, 6, 13), ZIndex = z, Active = true, Parent = gui })
end

-- PLAY ----------------------------------------------------------------------------
-- Runs the whole intro and returns when it is over or skipped. The screen is dark at the end.
-- first is only there when the game has just started: the rocket then waits until everything is
-- loaded. It is called when the first picture is ready to be seen.
function Intro.play(gui: ScreenGui, scaled: () -> UIScale, rescale: () -> (), first: (() -> ())?)
	local top = Ui.new("Frame", { Name = "Intro", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 40, Active = true, Parent = gui })
	local black = cover(top :: any, 1)
	black.Name = "Black"
	for _, y in { 0, 1 } do
		Ui.new("Frame", { AnchorPoint = Vector2.new(0, y), Position = UDim2.new(0, -150, y, if y == 0 then -80 else 80), Size = UDim2.new(1, 300, 0.085, 80), BackgroundColor3 = Color3.fromRGB(3, 6, 13), ZIndex = 2, Parent = top })
	end
	-- a dark fade behind the words so they are always easy to read
	Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -150, 0.92, 0), Size = UDim2.new(1, 300, 0.46, 0), BackgroundColor3 = Color3.fromRGB(3, 6, 16), BackgroundTransparency = 0.25, ZIndex = 1, Parent = top }, {
		Ui.new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0) }),
	})
	local words = Ui.new("Frame", { Name = "Words", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.05, 0, 0.88, 0), Size = UDim2.fromOffset(660, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, ZIndex = 3, Parent = top }, { Ui.list(7), scaled() })
	local kicker = Ui.text("", 17, { LayoutOrder = 1, FontFace = Ui.Mono, TextTransparency = 1, Parent = words })
	local title = Ui.text("", 44, { LayoutOrder = 2, FontFace = Ui.Wide, TextColor3 = Color3.new(1, 1, 1), TextTransparency = 1, Parent = words })
	local shine = Ui.new("UIGradient", { Parent = title })
	Ui.heavy(title, shine)
	local shine2 = title.UIStroke.UIGradient
	local line = Ui.new("Frame", { LayoutOrder = 3, Size = UDim2.fromOffset(0, 4), Parent = words }, { Ui.corner(2) })
	local body = Ui.text("", 25, { LayoutOrder = 4, TextTransparency = 1, Parent = words })

	-- live data from the scene, top right
	local live = Ui.new("CanvasGroup", { Name = "Live", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0.085, 18), Size = UDim2.fromOffset(286, 112), BackgroundColor3 = C.panel, BackgroundTransparency = 0.15, GroupTransparency = 1, ZIndex = 3, Parent = top }, { Ui.corner(8), Ui.list(5), Ui.pad(16, 12), scaled() })
	local liveHead = Ui.text("LIVE DATA", 14, { LayoutOrder = 1, FontFace = Ui.Bold, Parent = live })
	local rows: { TextLabel } = {}
	for i = 1, 3 do
		rows[i] = Ui.text("", 17, { LayoutOrder = i + 1, FontFace = Ui.Mono, TextWrapped = false, Parent = live })
	end
	-- five small bars show which scene is playing
	local steps = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.957), Size = UDim2.fromOffset(300, 4), BackgroundTransparency = 1, ZIndex = 4, Parent = top }, { Ui.list(8, true), scaled() })
	local fills: { Frame } = {}
	for i, shot in shots do
		local b = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(53, 4), BackgroundColor3 = C.line, Parent = steps }, { Ui.corner(2) })
		fills[i] = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = shot.accent, Parent = b }, { Ui.corner(2) })
	end
	local skipped = false
	local skipBox = Ui.new("Frame", { Name = "SkipBox", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 0.88, 0), Size = UDim2.fromOffset(150, 48), BackgroundTransparency = 1, ZIndex = 5, Parent = top }, { scaled() })
	local skip = Ui.button("Skip intro", false, function()
		if not skipped then
			skipped = true
			Scene.sound("click")
		end
	end, { Name = "Skip", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), BackgroundTransparency = 0.25, Parent = skipBox })
	if game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Gamepad then
		game:GetService("GuiService").SelectedObject = skip
	end
	rescale()

	remember()
	Scene.music(0.42, true, if first then 3 else 1.5)
	if first then
		local got = false
		task.spawn(function()
			download(pick(true), function() end)
			got = true
		end)
		local began = os.clock()
		while not got and os.clock() - began < 15 do
			task.wait()
		end
	end
	makeScene(1)
	-- everything else gets ready while the rocket is on screen
	local progress, ready = 0.06, false
	local worker = task.spawn(function()
		if not downloaded then
			download(pick(false), function(done, total)
				progress = 0.06 + 0.7 * done / total
			end)
			downloaded = true
		end
		scenes.gentle(coroutine.running())
		for i, shot in shots do
			if i > 1 and not shot.late then
				makeScene(i)
				progress = math.max(progress, 0.76 + 0.24 * (i - 1) / (#shots - 2))
			end
		end
		scenes.gentle(nil)
		progress, ready = 1, true
	end)

	-- types in the words of a scene
	local function say(shot: any)
		kicker.Text, title.Text, body.Text = shot.kicker, shot.title, shot.body
		kicker.TextColor3, line.BackgroundColor3, liveHead.TextColor3 = shot.accent, shot.accent, shot.accent
		shine.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(1, shot.accent) })
		shine2.Color = shine.Color
		Ui.tween(kicker, 0.25, { TextTransparency = 0 })
		title.MaxVisibleGraphemes, title.TextTransparency = 0, 0
		Ui.tween(title, 0.5, { MaxVisibleGraphemes = #shot.title }, Enum.EasingStyle.Linear)
		Ui.tween(line, 0.6, { Size = UDim2.fromOffset(150, 4) })
		task.delay(0.35, Ui.tween, body, 0.4, { TextTransparency = 0 })
		Scene.sound("whoosh")
	end
	-- the name of the game and how far the loading is, while the rocket waits on the pad
	local rail: Frame? = nil
	local fill: Frame? = nil
	local function welcome()
		kicker.Text, title.Text, body.Text = "POV", "EMBEDDED SYSTEMS\nENGINEER", ""
		kicker.TextColor3, body.TextColor3 = C.accent, C.soft
		title.MaxVisibleGraphemes = -1
		shine.Color = ColorSequence.new(Color3.new(1, 1, 1), C.accent)
		shine2.Color = shine.Color
		line.Visible = false
		rail = Ui.new("Frame", { LayoutOrder = 3, Size = UDim2.new(0, 420, 0, 5), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Parent = words }, { Ui.corner(3) })
		fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Parent = rail }, { Ui.corner(3), Ui.new("UIGradient", { Color = ColorSequence.new(C.accent, C.violet) }) })
		Ui.tween(rail, 1, { BackgroundTransparency = 0.8 })
		Ui.tween(fill, 1, { BackgroundTransparency = 0 })
		for _, l in { kicker, title, body } do
			Ui.tween(l, 1, { TextTransparency = 0 })
		end
	end
	local function goodbye()
		for _, l in { kicker, title, body } do
			Ui.tween(l, 0.4, { TextTransparency = 1 })
		end
		if rail and fill then
			Ui.tween(rail, 0.4, { BackgroundTransparency = 1 })
			Ui.tween(fill, 0.4, { BackgroundTransparency = 1 })
		end
		task.delay(0.55, function()
			if rail then
				rail:Destroy()
			end
			line.Visible = true
			body.TextColor3 = C.text
			if not skipped then
				say(shots[1])
			end
		end)
	end

	for i, shot in shots do
		if shot.late and not skipped then
			restore()
			makeScene(i)
		end
		-- only on a very slow connection: wait a little longer behind the dark screen
		local since = os.clock()
		while not built[i] and not skipped and os.clock() - since < 25 do
			task.wait()
		end
		local b = built[i]
		if skipped or not b then
			continue
		end
		apply(shot)
		local t, nextData = 0, 0
		local open, seen, go = false, 0, i > 1 or not first
		-- One short beat behind the dark screen while the light settles, and longer only if the
		-- computer is struggling, so the scene never starts half drawn.
		local lead, smooth, waited = shot.lead or 0.4, 0, 0
		RunService:BindToRenderStep("IntroCamera", Enum.RenderPriority.Camera.Value + 5, function(dt)
			waited += dt
			smooth = if dt < 0.07 then smooth + 1 else 0
			if waited > lead and (smooth >= 5 or waited > 4) then
				open = true
			end
			if open then
				seen += math.min(dt, 0.1)
				if go then
					t += math.min(dt, 0.1)
				end
			end
			local cf, zoom, shake, data = b.update(t, seen)
			-- people who turned on Reduce Motion get almost no shake
			if GuiService.ReducedMotionEnabled then
				shake = math.min(shake, 1) * 0.3
			end
			local s = shake * 0.01
			local hard = math.max(0, shake - 1) * 0.006 -- the fast rattle of a big engine
			cameraAt(cf * CFrame.Angles(math.noise(t * 9, 1) * s + math.noise(t * 23, 4) * hard, math.noise(t * 9, 2) * s + math.noise(t * 23, 5) * hard, math.noise(t * 7, 3) * s), zoom)
			-- the words shake a little too
			words.Position = UDim2.new(0.05, math.noise(t * 21, 6) * hard * 700, 0.88, math.noise(t * 21, 7) * hard * 700)
			fills[i].Size = UDim2.fromScale(math.clamp(t / shot.seconds, 0, 1), 1)
			if os.clock() > nextData then
				nextData = os.clock() + 0.09
				for n, r in rows do
					r.Text = data[n] or ""
				end
			end
		end)
		if i > 1 then
			say(shot)
		end
		local shown, heard, leaving, bar = false, false, false, 0
		while t < shot.seconds and not skipped do
			if not heard and shot.sound and t > 0 and t >= (shot.soundAt or 0) then
				heard = true
				startSound(shot.sound)
			end
			if not shown and open then
				shown = true
				if first and i == 1 then
					first()
				end
				Ui.tween(black, if i == 1 then 1.2 else 0.45, { BackgroundTransparency = 1 })
				if go then
					Ui.tween(live, 0.6, { GroupTransparency = 0 })
					if i == 1 then
						say(shot)
					end
				else
					welcome()
				end
			end
			if shown and not go then
				bar += (progress - bar) * (1 - math.exp(-5 * RunService.RenderStepped:Wait()))
				if fill then
					fill.Size = UDim2.fromScale(bar, 1)
				end
				body.Text = if bar > 0.985 then "Ready for launch" else `Fueling the rocket  {math.floor(bar * 100)}%`
				if seen > 2.4 and (bar > 0.985 or seen > 16) then
					go = true
					goodbye()
					Ui.tween(live, 0.8, { GroupTransparency = 0 })
				end
			end
			if not leaving and t > shot.seconds - 0.4 then
				leaving = true
				Ui.tween(black, 0.36, { BackgroundTransparency = 0 })
				Ui.tween(line, 0.3, { Size = UDim2.fromOffset(0, 4) })
				Ui.tween(live, 0.3, { GroupTransparency = 1 })
				for _, l in { kicker, title, body } do
					Ui.tween(l, 0.3, { TextTransparency = 1 })
				end
				stopSound(0.7)
			end
			RunService.RenderStepped:Wait()
		end
		black.BackgroundTransparency = 0
		fills[i].Size = UDim2.fromScale(1, 1)
		RunService:UnbindFromRenderStep("IntroCamera")
		b.folder:Destroy()
		built[i] = nil :: any
	end
	stopSound(0.4)
	if not ready then -- skipped while it was still loading
		pcall(task.cancel, worker)
		scenes.gentle(nil)
		if making then
			making:Destroy()
			making = nil
		end
	end
	if first and skipped then
		first()
	end
	for i, b in built do
		b.folder:Destroy()
		built[i] = nil :: any
	end
	restore()
	Scene.setSignals(0)
	if skipped then
		softLight()
	end
	-- hand the dark screen over so there is no flash before the menu
	local last = cover(gui, 45)
	last.Name = "Cover"
	top:Destroy()
	Ui.tween(last, 1, { BackgroundTransparency = 1 })
	task.delay(1.05, last.Destroy, last)
end

-- VISIT ---------------------------------------------------------------------------
-- Shows the place that uses the player's code. lamp() tells how bright their light is right now
-- (or its colour), and chip is their running chip.
-- Returns a function that brings the camera back to the bench.
function Intro.visit(gui: ScreenGui, name: string, lamp: () -> any, chip: any): () -> ()
	local shot = scenes.visits[name]
	if not shot then
		return function() end
	end
	local function fade(to: number, seconds: number)
		local black = cover(gui, 45)
		black.BackgroundTransparency = 1 - to
		Ui.tween(black, seconds, { BackgroundTransparency = to })
		task.wait(seconds)
		return black
	end
	local black = fade(0, 0.35)
	remember()
	local folder = Ui.new("Folder", { Name = "Visit" })
	restore()
	local update = shot.make(folder)
	folder.Parent = workspace
	apply(shot)
	local t, heard = 0, false
	RunService:BindToRenderStep("VisitCamera", Enum.RenderPriority.Camera.Value + 5, function(dt)
		t += math.min(dt, 0.1)
		local level = lamp()
		if shot.sound and not heard and (if shot.soundNow then t > 0.8 else level > 0.5) then
			heard = true
			startSound(shot.sound)
		end
		local cf, zoom, shake = update(t, level, chip)
		if shake then
			if GuiService.ReducedMotionEnabled then
				shake = math.min(shake, 1) * 0.3
			end
			local s, hard = shake * 0.01, math.max(0, shake - 1) * 0.006
			cf *= CFrame.Angles(math.noise(t * 9, 1) * s + math.noise(t * 23, 4) * hard, math.noise(t * 9, 2) * s + math.noise(t * 23, 5) * hard, math.noise(t * 7, 3) * s)
		end
		cameraAt(cf, zoom)
	end)
	task.wait(0.7) -- the light settles behind the dark screen
	Ui.tween(black, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.55, black.Destroy, black)
	Scene.sound("whoosh")
	return function()
		stopSound(0.5)
		local dark = fade(0, 0.3)
		RunService:UnbindFromRenderStep("VisitCamera")
		folder:Destroy()
		restore()
		softLight()
		Ui.tween(dark, 0.6, { BackgroundTransparency = 1 })
		task.delay(0.65, dark.Destroy, dark)
	end
end

return Intro
