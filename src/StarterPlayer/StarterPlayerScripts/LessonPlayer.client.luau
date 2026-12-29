--!strict
-- Runs the game: the intro, the main menu, the lessons and the free lab. The words live in ReplicatedStorage.Lab.Lessons.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Lab = game:GetService("ReplicatedStorage"):WaitForChild("Lab")
local Ui = require(Lab:WaitForChild("Ui"))
local Scene = require(Lab:WaitForChild("Scene"))
local ChipSim = require(Lab:WaitForChild("ChipSim"))
local Lessons = require(Lab:WaitForChild("Lessons"))
local Bench = require(Lab:WaitForChild("Bench"))
local Boards = require(Lab:WaitForChild("Boards"))
local Picker = require(Lab:WaitForChild("LessonPicker"))
local Progress = require(Lab:WaitForChild("Progress"))
local Ranks = require(Lab:WaitForChild("Ranks"))
local CodeScreen = require(Lab:WaitForChild("CodeScreen"))
local Intro = require(Lab:WaitForChild("Intro"))
local Handbook = require(Lab:WaitForChild("Handbook"))
local Menu = require(Lab:WaitForChild("Menu"))
local C = Ui.Colors
local camera = workspace.CurrentCamera
Ui.onHover = function()
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		Scene.sound("hover")
	end
end

StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)

local gui = Ui.new("ScreenGui", { Name = "Lesson", IgnoreGuiInset = true, ClipToDeviceSafeArea = false, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
local dotLayer = Ui.new("Frame", { Name = "Dots", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })

-- Everything grows and shrinks with the window, but never too small to read or tap
local scales: { UIScale } = {}
local function scaled(): UIScale
	local s = Instance.new("UIScale")
	table.insert(scales, s)
	return s
end
local uiSize = 1
local function rescale()
	local v = camera.ViewportSize
	local k = math.clamp(math.min(v.X / 1100, v.Y / 720), 0.8, 1.7)
	k = math.min(k, (v.X - 24) / 640)
	uiSize = k
	for _, s in scales do
		-- name tags are a bit smaller on phones so they don't cover each other
		s.Scale = if k < 0.95 and s:IsDescendantOf(dotLayer) then k * 0.8 else k
	end
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

-- TASK BOX (top left) ---------------------------------------------------
local task_ = Ui.new("Frame", { Name = "Task", Position = UDim2.fromOffset(24, 68), Size = UDim2.fromOffset(330, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.12, Visible = false, Parent = gui }, {
	Ui.corner(12), Ui.stroke(C.line), Ui.pad(18, 14), Ui.list(4), scaled(),
})
local taskText = Ui.text("", 21, { LayoutOrder = 2, Parent = task_ })
local taskTitle = Ui.text("", 15, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.accent, Parent = task_ })
local function setTask(s: string?)
	if s and s ~= taskText.Text then
		-- slides in from the side when it changes
		task_.Position = UDim2.fromOffset(0, 68)
		Ui.tween(task_, 0.3, { Position = UDim2.fromOffset(24, 68) })
	end
	task_.Visible = s ~= nil
	taskText.Text = s or ""
end

-- CARD (bottom middle) ----------------------------------------------------
local card: any = nil
local function closeCard()
	if card then
		card:Destroy()
		card = nil
	end
end

-- Shows a card and waits. Returns the number of the button that was pressed.
local function ask(title: string, body: string, buttons: { string }, titleColor: Color3?): number
	closeCard()
	local thread = coroutine.running()
	local done = false
	local s = scaled()
	card = Ui.new("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 20), Size = UDim2.fromOffset(620, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.05, Parent = gui }, {
		Ui.corner(16), Ui.stroke(C.line), Ui.pad(28, 22), Ui.list(10), s,
	})
	rescale()
	Ui.text(title, 28, { Name = "Title", LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = titleColor or C.text, Parent = card })
	Ui.text(body, 21, { Name = "Body", LayoutOrder = 2, TextColor3 = C.soft, LineHeight = 1.15, Parent = card })
	local row = Ui.new("Frame", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 54), BackgroundTransparency = 1, Parent = card }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	for i, label in buttons do
		local b = Ui.button(label, i == #buttons, function()
			if done then
				return
			end
			done = true
			Scene.sound("click")
			closeCard()
			task.spawn(thread, i)
		end, { Name = "Button" .. i, LayoutOrder = i, Parent = row })
		if i == #buttons and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = b
		end
	end
	Ui.tween(card, 0.3, { Position = UDim2.new(0.5, 0, 1, -28) }, Enum.EasingStyle.Back)
	local answer = coroutine.yield()
	table.remove(scales, table.find(scales, s) or #scales + 1)
	return answer
end

-- DOTS over things you can tap ----------------------------------------------
type Dot = { frame: any, position: () -> Vector3 }
local dots: { [any]: Dot } = {}
local function addDot(key: any, position: () -> Vector3, label: string, onTap: () -> (), seen: boolean?, left: boolean?)
	local s = scaled()
	local f = Ui.new("TextButton", { Name = "Dot_" .. label, Text = "", AnchorPoint = Vector2.new(if left then 1 else 0, 0.5), BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X, Parent = dotLayer }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }), s,
	})
	local ring = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.fromOffset(26, 26), BackgroundColor3 = if seen then C.line else C.accent, BackgroundTransparency = 0.1, Parent = f }, { Ui.corner(13), Ui.stroke(Color3.new(1, 1, 1), 2) })
	Ui.text(if seen then "✓" else "", 18, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Bold, Parent = ring })
	Ui.text(label, 18, { LayoutOrder = if left then 0 else 2, TextWrapped = false, Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, FontFace = Ui.Bold, BackgroundTransparency = 0.2, BackgroundColor3 = C.panel, Parent = f }, nil)
	local tag = f:FindFirstChildWhichIsA("TextLabel")
	if tag then
		Ui.corner(8).Parent = tag
		Ui.pad(10, 0).Parent = tag
	end
	f.Activated:Connect(onTap)
	dots[key] = { frame = f, position = position }
	rescale()
end
local function clearDots()
	dotLayer:ClearAllChildren()
	table.clear(dots)
	-- forget the scales of anything that is gone
	for i = #scales, 1, -1 do
		if not scales[i]:IsDescendantOf(gui) then
			table.remove(scales, i)
		end
	end
end

-- THE CHIP runs every frame -----------------------------------------------
local chip: any = nil
local pins: { [string]: number } = {} -- how bright each pin's light is right now
local function showPins(on: { [string]: number })
	pins = on
	Boards.show(on)
end
RunService.RenderStepped:Connect(function(dt)
	if chip then
		showPins(chip:advance(math.min(dt, 0.25)))
	end
	for _, d in dots do
		local p, visible = camera:WorldToViewportPoint(d.position())
		d.frame.Position = UDim2.fromOffset(p.X + (if d.frame.AnchorPoint.X == 1 then 13 else -13) * d.frame.UIScale.Scale, p.Y)
		d.frame.Visible = visible
	end
end)

-- THE LESSON ---------------------------------------------------------------
local helpBox: any = nil
local leaveVisit: (() -> ())? = nil

local function tour(lesson: any)
	local seen: { [number]: boolean } = {}
	local count = 0
	while count < #lesson.tour do
		Scene.view("board", 1.1)
		setTask(`Meet the board: tap each part ({count}/{#lesson.tour})`)
		local thread = coroutine.running()
		local picked = false
		for i, item in lesson.tour :: { any } do
			addDot(i, function()
				return if item.offset then Scene.at(item.offset.X, 0.088 + 0.09, item.offset.Z + 0.06) else Scene.part(item.part).Position + (item.nudge or Vector3.zero) * 8
			end, item.label, function()
				if not picked then
					picked = true
					task.spawn(thread, i)
				end
			end, seen[i], item.left)
		end
		local i = coroutine.yield()
		clearDots()
		Scene.sound("click")
		local item = (lesson.tour :: { any })[i]
		Scene.focus(if item.offset then Scene.at(item.offset.X, 0.15, 0.06) else Scene.part(item.part).Position, item.zoom)
		ask(item.title, item.body, { "Got it" })
		if not seen[i] then
			seen[i] = true
			count += 1
		end
	end
end

local function power(on: boolean)
	Scene.setPlugged(on, 0)
	Boards.power(on)
	CodeScreen.setOn(on)
end

-- Unplugs the board on the desk and plugs in another one
local function swapTo(id: string?)
	local want = id or "volt"
	if Boards.current == want then
		return
	end
	setTask("Changing boards")
	chip = nil
	showPins({})
	Scene.setSway(1)
	Scene.moveCamera(Scene.at(0.55, 2.5, 1.75), Scene.at(0.35, 0.1, -0.1), 1.2)
	task.wait(1)
	Boards.power(false)
	Scene.setPlugged(false, 0.35)
	Scene.sound("click")
	task.wait(0.35)
	Scene.sound("whoosh")
	Boards.use(want, 1.5)
	Scene.setPlugged(true, 0.4)
	task.wait(0.3)
	Scene.sound("plug")
	task.wait(0.35)
	Boards.power(true)
	task.wait(0.9)
end

local function plugIn(lesson: any)
	setTask("Plug in the USB cable")
	Scene.view("cable")
	task.wait(0.9)
	local thread = coroutine.running()
	local tapped = false
	addDot("cable", function()
		return Scene.at(-0.179, 0.13, -0.8)
	end, "Plug me in", function()
		if not tapped then
			tapped = true
			task.spawn(thread)
		end
	end)
	coroutine.yield()
	clearDots()
	Scene.setPlugged(true, 0.5)
	task.wait(0.35)
	Scene.sound("plug")
	task.wait(0.9)
	Scene.setLight("LedPower", 0, 1, 0.25)
	CodeScreen.setOn(true)
	Scene.sound("good")
	task.wait(1.8) -- time to see the green light before the card covers it on phones
	ask("Power is on", lesson.plug.done, { "Write some code" })
end

local sending: any = nil
local function sendToBoard()
	Scene.setSway(1)
	Scene.view("cable", 1.2)
	local s = scaled()
	local box = Ui.new("Frame", { Name = "Sending", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 20), Size = UDim2.fromOffset(460, 92), BackgroundColor3 = C.panel, BackgroundTransparency = 0.05, Parent = gui }, { Ui.corner(14), Ui.stroke(C.line), Ui.pad(24, 18), Ui.list(14), s })
	sending = box
	local words = Ui.text("", 21, { LayoutOrder = 1, Parent = box })
	local track = Ui.new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = C.raised, Parent = box }, { Ui.corner(5) })
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = track }, { Ui.corner(5), Ui.new("UIGradient", { Color = ColorSequence.new(C.accent, C.violet) }) })
	rescale()
	Ui.tween(box, 0.3, { Position = UDim2.new(0.5, 0, 1, -40) }, Enum.EasingStyle.Back)
	chip = nil
	showPins({})
	-- sparks run along the board while the code arrives
	Scene.setSignals(1)
	for i, w in { "Turning your code into chip language...", "Sending it down the USB cable...", "Writing it into the chip...", "Restarting the chip..." } do
		words.Text = w
		Scene.sound("tick")
		Ui.tween(fill, 0.6, { Size = UDim2.fromScale(i / 4, 1) })
		task.wait(0.7)
	end
	Scene.setSignals(0)
	box:Destroy()
	sending = nil
end

-- The board next to the tools: the lights, S2 and the light sensor all in the picture
local function benchView(seconds: number)
	local covered = math.min((24 + 464 * uiSize) / camera.ViewportSize.X, 0.62)
	local info = Boards.info[Boards.current]
	local v = info.view
	Scene.focusBeside(Scene.at(v.X, v.Y, v.Z + (if camera.ViewportSize.Y < 500 then 0.04 else 0)), info.zoom, covered, seconds)
end

local function lampOf(job: any): () -> any
	return function()
		if job.colour then
			return Color3.new((pins.PB26 or 0) ^ 0.6, (pins.PB27 or 0) ^ 0.6, (pins.PB22 or 0) ^ 0.6)
		end
		local level = pins[job.lamp] or 0
		return if job.low then 1 - level else level
	end
end

-- listen to a signal before writing the code
local function look(job: any)
	setTask(job.look)
	Scene.setSway(0.5)
	benchView(1)
	chip = ChipSim.new(function(c)
		while true do
			c:wait(1000)
		end
	end)
	Bench.run(gui, scaled, rescale, chip, job, {}, "look")
	chip = nil
	showPins({})
end

local function edit(job: any)
	while true do
		setTask(nil)
		Scene.setSway(0.25)
		Scene.view("screen")
		if CodeScreen.edit(job) == "run" then
			return
		end
		look(job)
	end
end

-- Plays one job until it is right. Returns how many wrong tries it took.
local function doJob(job: any): number
	local wrong = 0
	swapTo(job.board)
	if job.look then
		look(job)
	end
	while true do
		edit(job)
		local v = CodeScreen.values
		setTask(job.name)
		sendToBoard()
		chip = ChipSim.new(job.run(table.clone(v)))
		benchView(1)
		setTask(job.watch)
		Scene.setSway(0.5)
		Bench.run(gui, scaled, rescale, chip, job, v, "test")
		local ok, title, why = job.check(v)
		if ok then
			Scene.sound("good")
			if job.visit then
				-- go and see it working for real
				helpBox.Visible = false
				if job.test == "launch" then
					chip = ChipSim.new(job.run(table.clone(v))) -- the rocket calls again
				end
				leaveVisit = Intro.visit(gui, job.visit, lampOf(job), chip)
				setTask(job.visitTitle)
				local closeControl = if job.visit == "stop" then Bench.control(gui, scaled, "Hold S2", function(on)
					chip:setButton(on)
				end) else nil
				rescale()
				task.wait(if job.visit == "launch" then 10.5 elseif closeControl then 9 elseif job.visit == "car" then 8 else 5)
				if closeControl then
					closeControl()
				end
				ask(job.winTitle, job.win, { "Next" }, C.go)
				if leaveVisit then
					leaveVisit()
					leaveVisit = nil
				end
				helpBox.Visible = true
			else
				ask(job.winTitle, job.win, { "Next" }, C.go)
			end
			return wrong
		end
		wrong += 1
		Scene.sound("bad")
		ask(title, why, { "Fix my code" }, C.slot)
	end
end

-- Plays a whole lesson. Returns "next", "again" or "menu".
local function playLesson(index: number): string
	local lesson = Lessons[index]
	taskTitle.Text = `LESSON {index}: {lesson.title:upper()}`
	chip = nil
	showPins({})
	Boards.power(false)
	Boards.use("volt", 0)
	CodeScreen.clear()
	Scene.setSway(1)
	Scene.view("bench", 1.4)
	if lesson.tour then
		power(false)
		local known = Progress.stars(lesson.id) > 0
		local answer = ask(lesson.intro.title, lesson.intro.body, if known then { "Show me the board", "Straight to the code" } else { "Let's go" })
		if known and answer == 2 then
			power(true)
		else
			tour(lesson)
			setTask("You know every part now")
			Scene.view("board")
			ask(lesson.plug.title, lesson.plug.body, { "OK" })
			plugIn(lesson)
		end
	else
		power(true)
		ask(lesson.intro.title, lesson.intro.body, { "Let's go" })
		setTask("New things to know")
		for i, item in lesson.teach :: { any } do
			Scene.focus(Scene.part(item.part).Position, item.zoom)
			ask(item.title, item.body, { if i < #lesson.teach then "Next" else "Got it" })
		end
	end
	local wrong = 0
	for _, job in lesson.jobs do
		wrong += doJob(job)
	end
	setTask(nil)
	Scene.view("menu", 1.6)
	local stars, before = Ranks.starsFor(wrong), Progress.total()
	Progress.finish(lesson.id, stars)
	return Picker.result(gui, scaled, rescale, index, stars, before)
end

-- The free lab: change the code and watch, as long as you like.
local function playLab(job: any): string
	taskTitle.Text = "FREE LAB"
	CodeScreen.clear()
	power(true)
	swapTo(job.board)
	while true do
		edit(job)
		local v = CodeScreen.values
		sendToBoard()
		chip = ChipSim.new(job.run(table.clone(v)))
		benchView(1)
		setTask(job.name)
		Scene.setSway(0.5)
		if Bench.run(gui, scaled, rescale, chip, job, v, "lab") == "leave" then
			return "menu"
		end
	end
end

-- LEAVING -----------------------------------------------------------------------
-- Lessons and the lab run in their own thread, so the Menu button can stop them at any moment.
local active: thread? = nil
local waiting: thread? = nil
local function run(f: () -> string): string
	waiting = coroutine.running()
	active = task.spawn(function()
		local result = f()
		active = nil
		task.defer(waiting :: thread, result)
	end)
	return coroutine.yield()
end
local function stop()
	if active then
		task.cancel(active)
		active = nil
		Bench.stop()
		closeCard()
		clearDots()
		if sending then
			sending:Destroy()
			sending = nil
		end
		task.defer(waiting :: thread, "menu")
	end
end

helpBox = Ui.new("Frame", { Name = "Help", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 24), Size = UDim2.fromOffset(280, 48), BackgroundTransparency = 1, Visible = false, Parent = gui }, {
	scaled(), Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
Ui.button("Menu", false, function()
	if not active or gui:FindFirstChild("Leave") then
		return
	end
	Scene.sound("click")
	local shade = Ui.new("TextButton", { Name = "Leave", Text = "", AutoButtonColor = false, Selectable = false, Position = UDim2.fromOffset(-150, -80), Size = UDim2.new(1, 300, 1, 160), BackgroundColor3 = Color3.fromRGB(5, 8, 20), BackgroundTransparency = 1, ZIndex = 60, Parent = gui })
	Ui.tween(shade, 0.2, { BackgroundTransparency = 0.4 })
	local s = scaled()
	local box = Ui.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 24), Size = UDim2.fromOffset(480, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, Parent = shade }, { Ui.corner(16), Ui.stroke(C.line), Ui.pad(26, 22), Ui.list(12), s })
	Ui.tween(box, 0.3, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
	Ui.text("Back to the main menu?", 26, { LayoutOrder = 1, FontFace = Ui.Bold, Parent = box })
	Ui.text("Your stars are safe. If you're in the middle of a lesson, it starts from the beginning next time.", 20, { LayoutOrder = 2, TextColor3 = C.soft, Parent = box })
	local row = Ui.new("Frame", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Parent = box }, { Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }) })
	Ui.button("Go to the menu", false, function()
		Scene.sound("click")
		shade:Destroy()
		stop()
	end, { Name = "Go", LayoutOrder = 1, Parent = row })
	local stay = Ui.button("Keep playing", true, function()
		Scene.sound("click")
		shade:Destroy()
	end, { Name = "Stay", LayoutOrder = 2, Parent = row })
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = stay
	end
	rescale()
end, { Name = "OpenMenu", LayoutOrder = 1, Parent = helpBox })
-- the handbook can be opened during a job too
Ui.button("Handbook", false, function()
	Scene.sound("click")
	Handbook.open(gui, false)
end, { Name = "OpenHandbook", LayoutOrder = 2, Parent = helpBox })

local function mainMenu(): string
	chip = nil
	showPins({})
	setTask(nil)
	helpBox.Visible = false
	Scene.coverSensor(false)
	Boards.power(false)
	Boards.use("volt", 0)
	Scene.setPlugged(true, 0)
	Boards.power(true)
	Scene.setSignals(0)
	CodeScreen.setOn(false)
	Scene.music(0.34, true, 2)
	return Menu.show(gui, scaled, rescale, ask, function()
		Intro.play(gui, scaled, rescale)
	end)
end

local function begin()
	local black = Ui.new("Frame", { Position = UDim2.fromOffset(-150, -80), Size = UDim2.new(1, 300, 1, 160), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 50, Parent = gui })
	Scene.start()
	Boards.use("volt", 0)
	power(false)
	showPins({})
	rescale()
	task.spawn(Progress.load)
	-- the dark cover from ReplicatedFirst stays until the rocket can be seen
	task.defer(black.Destroy, black)
	Intro.play(gui, scaled, rescale, function()
		local cover = Players.LocalPlayer:WaitForChild("PlayerGui"):FindFirstChild("FirstCover")
		if cover then
			cover:Destroy()
		end
	end)

	while true do
		local what = mainMenu()
		local index: number? = nil
		if what == "play" then
			index = Progress.next()
		end
		if what == "lessons" or (what == "play" and not index) then
			index = Picker.lessons(gui, scaled, rescale)
		end
		Scene.music(0.13, false, 3) -- soft and far away while you work
		while index do
			helpBox.Visible = true
			local here = index
			local result = run(function()
				return playLesson(here)
			end)
			helpBox.Visible = false
			if result == "next" then
				index = if here < #Lessons then here + 1 else nil
				what = if here < #Lessons then what else "lab"
			elseif result == "menu" then
				index = nil
			end
		end
		if what == "lab" then
			local job = Picker.lab(gui, scaled, rescale)
			if job then
				helpBox.Visible = true
				run(function()
					return playLab(job)
				end)
			end
		end
	end
end

begin()
