--!strict
-- The main menu and How to Play, shown over the real bench.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lab = script.Parent
local Ui = require(Lab.Ui)
local Scene = require(Lab.Scene)
local Handbook = require(Lab.Handbook)
local Lessons = require(Lab.Lessons)
local Progress = require(Lab.Progress)
local Ranks = require(Lab.Ranks)
local C = Ui.Colors

local Menu = {}
type Ask = (string, string, { string }, Color3?) -> number

local function howToPlay(ask: Ask)
	local pick = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then "Tap" elseif UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then "Pick" else "Click"
	local steps = {
		{ "1. Meet the board", `This is your board. {pick} a label to zoom in and learn what each part does.`, "board" },
		{ "2. Give it power", "Plug in the USB cable. A green light means the board is awake.", "cable" },
		{ "3. Write the code", `Your code shows up on this monitor. {pick} a yellow box, then pick what goes in it.`, "screen" },
		{ "4. Test it", "Send your code to the board. Watch the lights and the oscilloscope, press the button, cover the sensor. Not right? Change it and try again. You can't break anything.", "lights" },
		{ "5. Move up", "Every lesson gives up to three stars. Fewer wrong tries, more stars. Collect them to go from intern to chief engineer.", "bench" },
		{ "Your controls", table.concat(Handbook.controls(), ". ") .. ". Stuck on a word? Open the handbook at any time.", "bench" },
	}
	local i = 1
	while i >= 1 and i <= #steps do
		local s = steps[i]
		local here = i
		Scene.view(s[3], 1.2)
		local showing = true
		if s[3] == "lights" then
			task.spawn(function()
				local on = false
				while showing do
					on = not on
					Scene.setLight("Led1", if on then 1 else 0, 0, 0)
					task.wait(0.5)
				end
				Scene.setLight("Led1", 0, 0, 0)
			end)
		end
		local answer = ask(s[1], s[2], if here == 1 then { "Menu", "Next" } elseif here == #steps then { "Back", "Got it" } else { "Back", "Next" })
		showing = false
		i += if answer == 2 then 1 else -1
	end
	Scene.setLight("Led1", 0, 0, 0)
end

-- All of these are explained in the handbook
local FACTS = {
	"A modern car can have around 100 small computers inside.",
	"The chip on your bench can take up to 80 million steps every second.",
	"The chip forgets its numbers when the power goes off. It never forgets its program.",
	"One phone photo is many times bigger than all the memory in this chip.",
	"Spacecraft carry a watchdog: a timer that restarts the computer if it freezes.",
	"Drone motors, computer fans and screens can all use the same trick: switching on and off very fast.",
}

local CODE = {
	'<font color="#7d8ca3">// every light, motor and robot starts like this</font>',
	'<font color="#c792ea">int</font> <font color="#82aaff">main</font>(void)',
	"{",
	'    <font color="#82aaff">board_init</font>();',
	'    <font color="#82aaff">pin_output</font>(LED1);',
	"",
	'    <font color="#c792ea">while</font> (1)',
	"    {",
	'        <font color="#82aaff">pin_toggle</font>(LED1);',
	'        <font color="#82aaff">delay_ms</font>(500);',
	"    }",
	"}",
}

-- Code that types itself on the bench monitor, with a moving signal below it
local function monitor(): () -> ()
	-- The menu needs its own glass: if two screens share one part, removing the first stops clicks on the second.
	local glass = workspace:WaitForChild("ScreenGlass"):Clone() :: BasePart
	glass.Name = "MenuGlass"
	glass.CanQuery = false
	glass.CFrame += Vector3.new(0, 0, 0.03)
	glass.Parent = workspace
	local gui = Ui.new("SurfaceGui", { Name = "MenuScreen", Adornee = glass, Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize, CanvasSize = Vector2.new(1280, 720), LightInfluence = 0, Brightness = 1.1, ZOffset = 2, ResetOnSpawn = false, ClipsDescendants = true, Active = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
	local page = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.panel, Parent = gui })
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 54), BackgroundColor3 = C.raised, Parent = page }, { Ui.text("blink.c", 24, { Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -28, 1, 0), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = C.accent }) })
	local lines: { TextLabel } = {}
	for i, l in CODE do
		Ui.text(tostring(i), 24, { Position = UDim2.fromOffset(20, 34 + i * 35), Size = UDim2.fromOffset(40, 34), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = C.line, TextXAlignment = Enum.TextXAlignment.Right, Parent = page })
		lines[i] = Ui.text(l, 26, { Position = UDim2.fromOffset(84, 34 + i * 35), Size = UDim2.fromOffset(1100, 34), AutomaticSize = Enum.AutomaticSize.None, RichText = true, FontFace = Ui.Mono, MaxVisibleGraphemes = 0, Parent = page })
	end
	local scope = Ui.new("Frame", { Position = UDim2.fromOffset(28, 520), Size = UDim2.new(1, -56, 0, 176), BackgroundColor3 = C.ink, ClipsDescendants = true, Parent = page }, { Ui.corner(10), Ui.stroke(C.line) })
	Ui.text("LED1", 20, { Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(120, 26), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = C.go, Parent = scope })
	local wave = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = scope })
	for i = 0, 11 do
		local x, y = i * 130, if i % 2 == 0 then 48 else 140
		Ui.new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(134, 4), BackgroundColor3 = C.go, Parent = wave })
		Ui.new("Frame", { Position = UDim2.fromOffset(x, 48), Size = UDim2.fromOffset(4, 96), BackgroundColor3 = C.go, Parent = wave })
	end
	local began = os.clock()
	local link = RunService.RenderStepped:Connect(function()
		local typed = ((os.clock() - began) % 26) * 26
		for _, l in lines do
			local n = #l.ContentText
			l.MaxVisibleGraphemes = math.clamp(math.floor(typed), 0, n)
			typed -= n + 4
		end
		wave.Position = UDim2.fromOffset(-(os.clock() * 130) % 260 - 260, 0)
	end)
	return function()
		link:Disconnect()
		gui:Destroy()
		glass:Destroy()
	end
end

-- Shows the menu. Returns "play", "lessons" or "lab".
function Menu.show(gui: ScreenGui, scaled: () -> UIScale, rescale: () -> (), ask: Ask, watchIntro: () -> ()): string
	local first = true
	local closeMonitor = monitor()
	while true do
		Scene.setSway(1)
		Scene.setDrift(1)
		Scene.setSignals(1)
		Scene.view("menu", if first then 0 else 1.2)
		first = false
		local thread = coroutine.running()
		local view = workspace.CurrentCamera.ViewportSize
		local short = view.Y < 500 -- phones
		local root = Ui.new("Frame", { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = gui })
		-- a soft blue shadow on the left so the words are easy to read
		Ui.new("Frame", { Position = UDim2.fromOffset(-150, -80), Size = UDim2.new(0.74, 150, 1, 160), BackgroundColor3 = Color3.new(1, 1, 1), Parent = root }, {
			Ui.new("UIGradient", { Rotation = 8, Color = ColorSequence.new(Color3.fromRGB(8, 12, 30), Color3.fromRGB(16, 14, 44)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.04), NumberSequenceKeypoint.new(0.5, 0.22), NumberSequenceKeypoint.new(1, 1) }) }),
		})
		local restY = if short then 0.55 else 0.53
		local box = Ui.new("Frame", { Name = "Box", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.05, -40, restY, 0), Size = UDim2.fromOffset(500, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = root }, { Ui.list(if short then 7 else 10), scaled() })
		local head = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = box }, { Ui.list(if short then 2 else 6) })
		local tag = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, Parent = head })
		Ui.heavy(Ui.text("POV", 20, { Size = UDim2.new(0, 80, 1, 0), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Wide, TextColor3 = C.accent, Parent = tag }))
		local dot = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 92, 0.5, 0), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = C.go, Parent = tag }, { Ui.corner(5) })
		local rank = Ranks.of(Progress.total())
		Ui.text(`{rank:upper()}  {Progress.total()} ★`, 15, { Position = UDim2.fromOffset(110, 0), Size = UDim2.new(0, 340, 1, 0), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = C.go, Parent = tag })
		local title = Ui.text("EMBEDDED SYSTEMS\nENGINEER", if short then 27 else 34, { LayoutOrder = 2, FontFace = Ui.Wide, LineHeight = 1.12, TextColor3 = Color3.new(1, 1, 1), Parent = head })
		Ui.heavy(title, Ui.new("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.45, Color3.fromRGB(150, 232, 255)), ColorSequenceKeypoint.new(1, C.violet) }), Parent = title }))
		if not short then
			Ui.text("Write real code. Bring machines to life.", 21, { LayoutOrder = 3, TextColor3 = C.soft, Parent = head })
		end
		Ui.new("UIPadding", { PaddingBottom = UDim.new(0, if short then 2 else 12), Parent = head })
		local chosen = false
		local coming = Progress.next()
		local rows = {
			{ if Progress.total() == 0 then "Play" elseif coming then "Continue" else "Play again", if coming then `Lesson {coming}: {Lessons[coming].title}` else "You finished every lesson", C.accent },
			{ "Lessons", `Six lessons, three boards, {#Lessons * 3} stars`, C.go },
			{ "Free lab", "Build whatever you want", C.violet },
			{ "Handbook", "How the tiny computers work", C.slot },
			{ "How to play", "", C.line },
			{ "Watch the intro", "", C.line },
		}
		-- the last two share one line
		local pair = Ui.new("Frame", { LayoutOrder = 9, Size = UDim2.fromOffset(360, if short then 40 else 44), BackgroundTransparency = 1, Parent = box }, { Ui.list(10, true) })
		for i, r in rows do
			if i > 4 then
				local b = Ui.button(r[1], false, function()
					if not chosen then
						chosen = true
						Scene.sound("click")
						task.spawn(thread, i)
					end
				end, { Name = "Menu" .. i, LayoutOrder = i, TextSize = 17, Size = UDim2.new(0.5, -5, 1, 0), AutomaticSize = Enum.AutomaticSize.None, BackgroundTransparency = 0.3, Parent = pair })
				b.UIPadding.PaddingLeft, b.UIPadding.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
				continue
			end
			local b = Ui.button("", i == 1, function()
				if not chosen then
					chosen = true
					Scene.sound(if i == 1 then "play" elseif i == 4 then "open" else "click")
					task.spawn(thread, i)
				end
			end, { Name = "Menu" .. i, LayoutOrder = i + 1, Size = UDim2.fromOffset(360, if short then 44 else 60), AutomaticSize = Enum.AutomaticSize.None, BackgroundTransparency = if i == 1 then 0 else 0.15, Parent = box })
			local ink = i == 1
			Ui.new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, -12, 0.5, 0), Size = UDim2.new(0, 4, 1, -20), BackgroundColor3 = if ink then C.ink else r[3], Parent = b }, { Ui.corner(2) })
			Ui.text(r[1], 21, { Position = UDim2.fromOffset(4, if short then 0 else 9), Size = if short then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 0, 24), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Bold, TextColor3 = if ink then C.ink else C.text, Parent = b })
			if not short then
				Ui.text(r[2], 16, { Position = UDim2.fromOffset(4, 33), Size = UDim2.new(1, 0, 0, 20), AutomaticSize = Enum.AutomaticSize.None, TextColor3 = if ink then Color3.fromRGB(14, 40, 66) else C.soft, Parent = b })
			end
			b.MouseEnter:Connect(function()
				Ui.tween(b, 0.15, { Size = UDim2.fromOffset(384, if short then 44 else 60) })
			end)
			b.MouseLeave:Connect(function()
				Ui.tween(b, 0.2, { Size = UDim2.fromOffset(360, if short then 44 else 60) })
			end)
			if i == 1 and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
				GuiService.SelectedObject = b
			end
		end
		-- music on or off
		local corner = Ui.new("Frame", { Name = "MusicBox", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 24), Size = UDim2.fromOffset(150, 44), BackgroundTransparency = 1, Parent = root }, { scaled() })
		local music: any
		music = Ui.button(if Scene.musicOn() then "Music: on" else "Music: off", false, function()
			music.Text = if Scene.toggleMusic() then "Music: on" else "Music: off"
			Scene.sound("tick")
		end, { Name = "Music", TextSize = 17, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(0, 44), BackgroundTransparency = 0.25, Parent = corner })
		-- a new fact every few seconds, where there is room
		local fact: any = nil
		if not short and view.X > 1000 then
			local card = Ui.new("Frame", { Name = "Fact", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -28), Size = UDim2.fromOffset(350, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.12, Parent = root }, { Ui.corner(12), Ui.stroke(C.line), Ui.pad(20, 16), Ui.list(6), scaled() })
			Ui.text("DID YOU KNOW?", 15, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.slot, Parent = card })
			fact = Ui.text(FACTS[1], 19, { LayoutOrder = 2, LineHeight = 1.12, Parent = card })
		end
		task.spawn(function()
			local n, t = 1, 0
			while root.Parent do
				Ui.tween(dot, 0.7, { BackgroundTransparency = if t % 2 == 0 then 0.75 else 0 })
				t += 1
				task.wait(0.75)
				if fact and t % 9 == 0 then
					n = n % #FACTS + 1
					Ui.tween(fact, 0.25, { TextTransparency = 1 }).Completed:Wait()
					fact.Text = FACTS[n]
					Ui.tween(fact, 0.35, { TextTransparency = 0 })
				end
			end
		end)
		rescale()
		Ui.tween(box, 0.6, { Position = UDim2.fromScale(0.05, restY) })
		local choice = coroutine.yield()
		root:Destroy()
		Scene.setDrift(0)
		if choice <= 3 then
			Scene.setSignals(0)
			closeMonitor()
			return if choice == 1 then "play" elseif choice == 2 then "lessons" else "lab"
		elseif choice == 5 then
			howToPlay(ask)
		elseif choice == 4 then
			Scene.setSway(0.4)
			Handbook.open(gui, true)
		else
			Scene.setSignals(0)
			watchIntro()
			first = true
		end
	end
end

return Menu
