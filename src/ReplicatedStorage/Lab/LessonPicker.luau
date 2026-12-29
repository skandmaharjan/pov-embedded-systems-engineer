--!strict
-- The lesson map, the free lab list and the stars at the end of a lesson.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Lab = script.Parent
local Ui = require(Lab.Ui)
local Scene = require(Lab.Scene)
local Lessons = require(Lab.Lessons)
local Progress = require(Lab.Progress)
local Ranks = require(Lab.Ranks)
local C = Ui.Colors
local camera = workspace.CurrentCamera

local Picker = {}

-- A star made of two crossed shapes would look cheap, so it's the font's own star.
local function starRow(parent: Instance, n: number, size: number, order: number): { TextLabel }
	local row = Ui.new("Frame", { Name = "Stars", LayoutOrder = order, Size = UDim2.new(1, 0, 0, size + 4), BackgroundTransparency = 1, Parent = parent }, { Ui.list(4, true) })
	local out = {}
	for i = 1, 3 do
		out[i] = Ui.text(if i <= n then "★" else "☆", size, { LayoutOrder = i, Size = UDim2.fromOffset(size + 2, size + 4), AutomaticSize = Enum.AutomaticSize.None, TextWrapped = false, TextColor3 = if i <= n then C.slot else C.line, Parent = row })
	end
	return out
end

-- your rank and how far it is to the next one
local function rankBar(parent: Instance, order: number, before: number?): Frame
	local total = Progress.total()
	local name, next_, part = Ranks.of(total)
	local box = Ui.new("Frame", { Name = "Rank", LayoutOrder = order, Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Parent = parent })
	Ui.text(name, 22, { Size = UDim2.new(0.6, 0, 0, 28), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Bold, Parent = box })
	Ui.text(if next_ then `{total} of {next_.stars} stars to {next_.name}` else `All {total} stars. Top of the class.`, 17, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 4), Size = UDim2.new(0.6, 0, 0, 24), AutomaticSize = Enum.AutomaticSize.None, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Right, Parent = box })
	local rail = Ui.new("Frame", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = C.raised, Parent = box }, { Ui.corner(4) })
	local _, _, old = Ranks.of(before or total)
	local rose = before ~= nil and Ranks.of(before) ~= name
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(if rose then 0 else old, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = rail }, { Ui.corner(4), Ui.new("UIGradient", { Color = ColorSequence.new(C.accent, C.violet) }) })
	task.delay(if before then 1.5 else 0.25, function()
		if fill.Parent then
			Ui.tween(fill, 0.8, { Size = UDim2.fromScale(part, 1) }, Enum.EasingStyle.Cubic)
		end
	end)
	return box
end

local function shell(gui: Instance, scaled: () -> UIScale, title: string, wide: number): (any, any, any)
	local back = Ui.new("TextButton", { Name = "Picker", Text = "", AutoButtonColor = false, Selectable = false, Position = UDim2.fromOffset(-150, -80), Size = UDim2.new(1, 300, 1, 160), BackgroundColor3 = Color3.fromRGB(5, 8, 20), BackgroundTransparency = 1, ZIndex = 12, Parent = gui })
	Ui.tween(back, 0.3, { BackgroundTransparency = 0.28 })
	local panel = Ui.new("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 40), Size = UDim2.fromOffset(wide, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Active = true, Parent = back }, { Ui.list(if camera.ViewportSize.Y < 500 then 8 else 16), scaled() })
	Ui.tween(panel, 0.4, { Position = UDim2.fromScale(0.5, 0.5) }, Enum.EasingStyle.Back)
	local top = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Parent = panel })
	Ui.heavy(Ui.text(title, 28, { Size = UDim2.fromScale(0.7, 1), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Wide, Parent = top }))
	return back, panel, top
end

-- Shows all lessons as cards. Returns the number of the chosen lesson, or nil for back.
function Picker.lessons(gui: Instance, scaled: () -> UIScale, rescale: () -> ()): number?
	local thread = coroutine.running()
	local short = camera.ViewportSize.Y < 500
	local back, panel, top = shell(gui, scaled, "LESSONS", if short then 880 else 1040)
	local done = false
	local function finish(n: number?)
		if not done then
			done = true
			back:Destroy()
			task.spawn(thread, n)
		end
	end
	Ui.button("Back", false, function()
		Scene.sound("click")
		finish(nil)
	end, { Name = "Back", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Parent = top })
	if not short then
		rankBar(panel, 2)
	end
	local tall = if short then 250 else 318
	local row = Ui.new("ScrollingFrame", { Name = "Cards", LayoutOrder = 3, Size = UDim2.new(1, 0, 0, tall + 16), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, ScrollingDirection = Enum.ScrollingDirection.X, ScrollBarThickness = 5, ScrollBarImageColor3 = C.line, Parent = panel }, { Ui.list(15, true) })
	local coming = Progress.next()
	for i, l in Lessons do
		local open = Progress.isOpen(i)
		local n = Progress.stars(l.id)
		local isNext = i == coming
		local card = Ui.new("TextButton", { Name = "Lesson" .. i, LayoutOrder = i, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(if short then 193 else 159, tall), BackgroundColor3 = if isNext then Color3.fromRGB(20, 42, 70) else C.panel, BackgroundTransparency = if open then 0.02 else 0.35, Parent = row }, { Ui.corner(14), Ui.pad(if short then 18 else 14, if short then 12 else 18), Ui.list(if short then 5 else 9) })
		local edge = Ui.stroke(if isNext then C.accent else C.line, if isNext then 2 else 1) :: UIStroke
		edge.Parent = card
		local pop = Ui.new("UIScale", { Scale = 0.9, Parent = card })
		task.delay(0.05 * i, function()
			if pop.Parent then
				Ui.tween(pop, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end)
		local ink = if open then C.text else C.line
		Ui.text(tostring(i), if short then 26 else 40, { LayoutOrder = 1, FontFace = Ui.Wide, TextColor3 = if open then C.accent else C.line, Parent = card })
		Ui.text(l.title, if short then 24 else 21, { LayoutOrder = 2, FontFace = Ui.Bold, TextColor3 = ink, Parent = card })
		Ui.text(l.about, 16, { LayoutOrder = 3, TextColor3 = if open then C.soft else C.line, LineHeight = 1.08, Parent = card })
		if not short then
			Ui.text(table.concat(l.skills, "\n"), 14, { LayoutOrder = 4, FontFace = Ui.Mono, TextColor3 = if open then C.go else C.line, Parent = card })
		end
		if open then
			starRow(card, n, 24, 5)
		end
		Ui.text(if not open then `Finish lesson {i - 1} first` elseif n > 0 then "Play again" else "Start", 17, { LayoutOrder = 6, FontFace = Ui.Bold, TextColor3 = if open then C.accent else C.line, Parent = card })
		card.Activated:Connect(function()
			if open then
				Scene.sound("play")
				finish(i)
			else
				Scene.sound("bad")
				-- a little "no" shake
				for q = 1, 4 do
					task.delay((q - 1) * 0.05, function()
						if pop.Parent then
							Ui.tween(pop, 0.05, { Scale = if q % 2 == 1 then 0.97 else 1 })
						end
					end)
				end
			end
		end)
		card.MouseEnter:Connect(function()
			if open then
				Ui.tween(pop, 0.15, { Scale = 1.03 })
				Ui.tween(edge, 0.15, { Color = C.accent })
				Scene.sound("hover")
			end
		end)
		card.MouseLeave:Connect(function()
			Ui.tween(pop, 0.2, { Scale = 1 })
			Ui.tween(edge, 0.2, { Color = if isNext then C.accent else C.line })
		end)
		if isNext and short then
			-- small screens can't fit every card, so slide to the one that's next
			task.delay(0.35, function()
				if card.Parent then
					local x = card.AbsolutePosition.X - row.AbsolutePosition.X + row.CanvasPosition.X
					Ui.tween(row, 0.6, { CanvasPosition = Vector2.new(math.max(x - card.AbsoluteSize.X * 1.5, 0), 0) })
				end
			end)
		end
		if (isNext or (not coming and i == 1)) and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = card
		end
	end
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingTop = UDim.new(0, 5), PaddingRight = UDim.new(0, 4), Parent = row })
	rescale()
	return coroutine.yield()
end

-- The free lab: pick any program from any lesson and change whatever you like.
function Picker.lab(gui: Instance, scaled: () -> UIScale, rescale: () -> ()): any
	local thread = coroutine.running()
	local back, panel, top = shell(gui, scaled, "FREE LAB", if camera.ViewportSize.Y < 500 then 860 else 760)
	local done = false
	local function finish(job: any)
		if not done then
			done = true
			back:Destroy()
			task.spawn(thread, job)
		end
	end
	Ui.button("Back", false, function()
		Scene.sound("click")
		finish(nil)
	end, { Name = "Back", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Parent = top })
	Ui.text("No jobs, no right answers. Pick a program, change anything and watch what the oscilloscope says.", 20, { LayoutOrder = 2, TextColor3 = C.soft, Parent = panel })
	local grid = Ui.new("Frame", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = panel }, {
		Ui.new("UIGridLayout", { CellSize = if camera.ViewportSize.Y < 500 then UDim2.new(1 / 3, -10, 0, 70) else UDim2.new(0.5, -7, 0, 84), CellPadding = UDim2.fromOffset(14, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	-- the last part gives more choices than the lesson has
	local LIGHTS = { "PA0", "PB26", "PB27", "PB22" }
	local PERCENT = { 0, 10, 20, 50, 80, 100 }
	local LIMITS = { 600, 1200, 1500, 1800, 2100, 2700 }
	-- the Volt Air blink with its two waits open as well
	local beacon = table.clone(Lessons[6].jobs[2])
	beacon.code = table.clone(beacon.code)
	beacon.code[8], beacon.code[10] = "\t\tdelay_ms([short]);", "\t\tdelay_ms([long]);"
	beacon.order = { "on", "short", "off", "long" }
	beacon.help = table.clone(beacon.help)
	beacon.help.short = "How long the first part lasts, in milliseconds."
	beacon.help.long = "How long the second part lasts, in milliseconds."
	beacon.run = function(v: any)
		return function(chip: any)
			chip:output("IO8")
			while true do
				chip:write("IO8", v.on == 1)
				chip:wait(v.short)
				chip:write("IO8", v.off == 1)
				chip:wait(v.long)
			end
		end
	end
	beacon.real = function(v: any)
		local lines = Lessons[6].jobs[2].real(v)
		for i, line in lines do
			lines[i] = line:gsub("TICKS%(100%)", `TICKS({v.short or 100})`):gsub("TICKS%(1900%)", `TICKS({v.long or 1900})`)
		end
		return lines
	end
	local WAITS = { 5, 20, 100, 500, 1000, 1900 }
	local rows: { { any } } = {
		{ "Blink", "Any light, any speed", Lessons[1].jobs[1], { setup = LIGHTS, toggle = LIGHTS, ms = { 5, 10, 50, 100, 500, 2000 } } },
		{ "Button", "Play with pull-ups and levels", Lessons[2].jobs[1], {} },
		{ "Bounce", "Watch the metal bounce", Lessons[2].jobs[2], { settle = { 0, 1, 5, 20, 200, 2000 } } },
		{ "Dimmer", "Change the speed and the duty", Lessons[3].jobs[1], { hz = { 2, 10, 50, 200, 1000, 20000 }, duty = { 5, 10, 30, 60, 90, 100 } } },
		{ "Colour mixer", "216 colours from three lights", Lessons[3].jobs[2], { r = PERCENT, g = PERCENT, b = PERCENT } },
		{ "Light sensor", "Two limits and a wobbly signal", Lessons[4].jobs[2], { low = LIMITS, high = LIMITS } },
		{ "Volt Classic", "Blink on the 8-bit board", Lessons[6].jobs[1], { pin = { "D7", "D13" }, ms = { 10, 50, 100, 500, 1000, 2000 } } },
		{ "Volt Air", "The board where low means on", beacon, { short = WAITS, long = WAITS } },
		{ "Classic sensor", "Same sensor, only 1023 steps", Lessons[6].jobs[3], { limit = { 45, 150, 300, 450, 600, 1800 } } },
		{ "Serial", "Send messages at any speed", Lessons[5].jobs[1], { baud = { 1200, 4800, 9600, 19200, 57600, 115200 }, text = { "HELLO", "GO ROCKET", "ALL GOOD", "123" } } },
	}
	for i, r in rows do
		local b = Ui.button("", false, function()
			Scene.sound("play")
			local job = table.clone(r[3])
			job.name = "Free lab: " .. r[1]
			job.slots = table.clone(job.slots)
			for k, v in r[4] do
				job.slots[k] = v
			end
			job.brief = "There's no right answer here. Fill the boxes any way you like and see what happens. Then change one thing and try again."
			job.keep = false
			job.lab = true
			finish(job)
		end, { Name = "Lab" .. i, LayoutOrder = i, AutomaticSize = Enum.AutomaticSize.None, BackgroundColor3 = C.panel, Parent = grid })
		Ui.text(r[1] :: string, 21, { Position = UDim2.new(0, 0, 0.5, -26), Size = UDim2.new(1, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Bold, Parent = b })
		Ui.text(r[2] :: string, 16, { Position = UDim2.new(0, 0, 0.5, 2), Size = UDim2.new(1, 0, 0, 22), AutomaticSize = Enum.AutomaticSize.None, TextColor3 = C.soft, Parent = b })
		if i == 1 and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = b
		end
	end
	rescale()
	return coroutine.yield()
end

-- The end of a lesson: stars land one by one, then the rank bar fills up.
-- Returns "next", "again" or "menu".
function Picker.result(gui: Instance, scaled: () -> UIScale, rescale: () -> (), index: number, stars: number, before: number): string
	local thread = coroutine.running()
	local lesson = Lessons[index]
	local back, panel, top = shell(gui, scaled, "LESSON " .. index .. " COMPLETE", 640)
	back.BackgroundTransparency = 1
	top.Size = UDim2.new(1, 0, 0, 40)
	local box = Ui.new("Frame", { LayoutOrder = 2, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.03, Parent = panel }, { Ui.corner(16), Ui.stroke(C.line), Ui.pad(28, if camera.ViewportSize.Y < 500 then 14 else 24), Ui.list(if camera.ViewportSize.Y < 500 then 8 else 14) })
	local row = starRow(box, 0, 58, 1)
	for i = 1, stars do
		task.delay(0.35 + i * 0.32, function()
			local s = row[i] :: any
			if not s.Parent then
				return
			end
			s.Text = "★"
			s.TextColor3 = C.slot
			local k = Ui.new("UIScale", { Scale = 1.9, Parent = s })
			Ui.tween(k, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			Scene.sound(if i == stars then "good" else "tick")
		end)
	end
	Ui.text(if stars == 3 then "Everything right on the first try." elseif stars == 2 then "Nice work. No wrong tries next time gives you three stars." else "You got there, and that's what counts. Play it again for more stars.", 20, { LayoutOrder = 2, TextColor3 = C.soft, Parent = box })
	Ui.text("You can now use:  " .. table.concat(lesson.skills, ",  "), 20, { LayoutOrder = 3, FontFace = Ui.Bold, TextColor3 = C.go, Parent = box })
	rankBar(box, 4, before)
	local was, now = Ranks.of(before), Ranks.of(Progress.total())
	if was ~= now then
		local up = Ui.text(`New rank: {now}`, 26, { LayoutOrder = 5, FontFace = Ui.Bold, TextColor3 = C.accent, TextTransparency = 1, Parent = box })
		task.delay(2.2, function()
			if up.Parent then
				Ui.tween(up, 0.4, { TextTransparency = 0 })
				Scene.sound("good")
			end
		end)
	end
	local buttons = Ui.new("Frame", { LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, Parent = box }, {
		Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local done = false
	local list = { { "Main menu", "menu" }, { "Play again", "again" }, { if index < #Lessons then "Next lesson" else "Free lab", "next" } }
	for i, q in list do
		local b = Ui.button(q[1], i == #list, function()
			if not done then
				done = true
				Scene.sound("click")
				back:Destroy()
				task.spawn(thread, q[2])
			end
		end, { Name = "Result" .. i, LayoutOrder = i, Parent = buttons })
		if i == #list and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = b
		end
	end
	Ui.tween(back, 0.3, { BackgroundTransparency = 0.45 })
	rescale()
	return coroutine.yield()
end

return Picker
