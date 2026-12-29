--!strict
-- The test bench: a working oscilloscope, a serial monitor and the controls for the button and
-- the light sensor. Everything drawn here is measured from the pretend chip, nothing is faked.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Lab = script.Parent
local Ui = require(Lab.Ui)
local Scene = require(Lab.Scene)
local ChipSim = require(Lab.ChipSim)
local Boards = require(Lab.Boards)
local C = Ui.Colors
local camera = workspace.CurrentCamera
local context = game:GetService("ReplicatedStorage"):WaitForChild("Inputs"):WaitForChild("BenchContext") :: InputContext
local useAction = context:WaitForChild("Use") :: InputAction
local touchBinding = useAction:WaitForChild("TouchBinding") :: InputBinding

local Bench = {}
local SQUARES = 8 -- across the oscilloscope screen
local DIVS = { 0.0001, 0.0002, 0.0005, 0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1 }
local DAY, NIGHT = 3000, 600
local INKS = { C.slot, C.accent }

local function short(): boolean
	return camera.ViewportSize.Y < 500 -- phones
end
local function timeText(s: number): string
	return if s >= 1 then `{s} s` elseif s >= 0.001 then `{math.round(s * 1000)} ms` else `{math.round(s * 1e6)} µs`
end

-- THE HOLD BUTTON --------------------------------------------------------------------
-- A big button at the bottom right. Works with a finger, the mouse, the E key and X on a controller.
-- onChange(true) when it goes down. Returns a function that removes it.
function Bench.control(gui: Instance, scaled: () -> UIScale, label: string, onChange: (boolean) -> ()): () -> ()
	local box = Ui.new("Frame", { Name = "Control", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, 40), Size = UDim2.fromOffset(230, 72), BackgroundTransparency = 1, ZIndex = 47, Parent = gui }, { scaled() })
	local b = Ui.new("TextButton", { Name = "Hold", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.raised, Parent = box }, { Ui.corner(18) })
	local edge = Ui.stroke(C.slot, 2) :: UIStroke
	edge.Parent = b
	local press = Ui.new("UIScale", { Parent = b })
	Ui.text(label, 24, { Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -84, 1, 0), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Bold, Parent = b })
	local key = Ui.text("", 20, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(42, 42), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Center, FontFace = Ui.Mono, BackgroundTransparency = 0, BackgroundColor3 = C.panel, TextColor3 = C.slot, Parent = b })
	Ui.corner(10).Parent = key
	local function hint()
		local input = UserInputService.PreferredInput
		key.Visible = input ~= Enum.PreferredInput.Touch
		key.Text = if input == Enum.PreferredInput.Gamepad then "X" else "E"
	end
	hint()
	local down = false
	local function set(on: boolean)
		if on == down then
			return
		end
		down = on
		Ui.tween(press, if on then 0.06 else 0.18, { Scale = if on then 0.93 else 1 }, if on then nil else Enum.EasingStyle.Back)
		Ui.tween(b, 0.08, { BackgroundColor3 = if on then Color3.fromRGB(96, 78, 30) else C.raised })
		Scene.sound("tick")
		onChange(on)
	end
	local links = {
		useAction.StateChanged:Connect(set),
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(hint),
		-- if the window loses focus the release never arrives
		UserInputService.WindowFocusReleased:Connect(function()
			set(false)
		end),
	}
	touchBinding.UIButton = b
	context.Enabled = true
	Ui.tween(box, 0.35, { Position = UDim2.new(1, -24, 1, -24) }, Enum.EasingStyle.Back)
	return function()
		for _, l in links do
			l:Disconnect()
		end
		set(false)
		context.Enabled = false
		touchBinding.UIButton = nil
		box:Destroy()
	end
end

-- THE OSCILLOSCOPE --------------------------------------------------------------------
type Scope = { panel: any, update: () -> (), close: () -> () }

local function makeScope(gui: Instance, scaled: () -> UIScale, chip: any, job: any, values: any): Scope
	local small = short()
	local high = if small then 124 else 176
	local div = table.find(DIVS, job.scope.div) or 10
	local panel = Ui.new("Frame", { Name = "Scope", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, -520, 1, -24), Size = UDim2.fromOffset(464, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.panel, BackgroundTransparency = 0.04, Parent = gui }, { Ui.corner(14), Ui.stroke(C.line), Ui.pad(16, if small then 10 else 14), Ui.list(if small then 6 else 10), scaled() })
	local head = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, Parent = panel })
	Ui.text("OSCILLOSCOPE", 15, { Size = UDim2.fromScale(0.6, 1), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Bold, TextColor3 = C.soft, Parent = head })
	local lamp = Ui.new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = C.go, Parent = head }, { Ui.corner(5) })
	local state = Ui.text("", 14, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.fromScale(0.4, 1), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Right, Parent = head })

	local glass = Ui.new("Frame", { Name = "Glass", LayoutOrder = 2, Size = UDim2.new(1, 0, 0, high), BackgroundColor3 = Color3.fromRGB(5, 14, 20), ClipsDescendants = true, Parent = panel }, { Ui.corner(8), Ui.stroke(C.line) })
	for i = 1, SQUARES - 1 do
		Ui.new("Frame", { Position = UDim2.fromScale(i / SQUARES, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.line, BackgroundTransparency = 0.72, Parent = glass })
	end
	for i = 1, 3 do
		Ui.new("Frame", { Position = UDim2.fromScale(0, i / 4), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.line, BackgroundTransparency = 0.72, Parent = glass })
	end

	local count = #job.scope.ch
	local board = Boards.info[job.board or "volt"]
	local analogFirst = count == 2 and job.scope.ch[1][1] == "ADC" -- the sensor gets the bigger half
	local channels: { any } = {}
	for i, ch in job.scope.ch do
		local lane = if analogFirst then (if i == 1 then 0.64 else 0.36) else 1 / count
		local y0 = if i == 1 then 0 else 1 - lane
		local ink = INKS[i]
		local top, tall = y0 + lane * (if ch[1] == "ADC" then 0.24 elseif analogFirst then 0.48 else 0.34), lane * (if ch[1] == "ADC" then 0.72 elseif analogFirst then 0.38 else 0.5)
		local path = Ui.new("Path2D", { Color3 = ink, Thickness = 2.5, ZIndex = 4, Parent = glass })
		-- a wide faint line under the sharp one looks like the glow of a real screen
		local glow = Ui.new("Path2D", { Color3 = ink:Lerp(Color3.fromRGB(5, 14, 20), 0.68), Thickness = 8, ZIndex = 3, Parent = glass })
		local band = Ui.new("Frame", { Position = UDim2.fromScale(0, top), Size = UDim2.fromScale(1, tall), BackgroundColor3 = ink, BackgroundTransparency = 0.65, Visible = false, ZIndex = 3, Parent = glass })
		local label = Ui.text("", 14, { Position = UDim2.new(0, 8, y0, 5), Size = UDim2.new(1, -16, 0, 18), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = ink, ZIndex = 5, Parent = glass })
		channels[i] = { pin = ch[1], name = ch[2], path = path, glow = glow, band = band, label = label, top = top, tall = tall }
		if ch[1] == "ADC" then
			for _, key in job.scope.lines or {} do
				local v = values[key]
				if type(v) == "number" and v <= board.full then
					local y = top + tall * (1 - v / board.full)
					Ui.new("Frame", { Position = UDim2.new(0, 0, y, 0), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = C.bad, BackgroundTransparency = 0.25, ZIndex = 2, Parent = glass })
					Ui.text(tostring(v), 13, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, y, 0), Size = UDim2.fromOffset(60, 15), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = C.bad, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5, Parent = glass })
				end
			end
		end
	end
	local digits: { TextLabel } = {}
	if job.scope.bits then
		for i = 0, 9 do
			digits[i] = Ui.text("", 17, { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(40, 20), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = if i == 0 or i == 9 then C.line else C.text, Visible = false, ZIndex = 6, Parent = glass })
		end
	end

	local foot = Ui.new("Frame", { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Parent = panel }, { Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local held: number? = nil
	local per: any
	local function zoom(by: number)
		div = math.clamp(div + by, 1, #DIVS)
		held = nil
		per.Text = timeText(DIVS[div]) .. " / square"
	end
	for i, d in { { "-", 1, "ZoomOut" }, { "+", -1, "ZoomIn" } } do
		local b = Ui.button(d[1] :: string, false, function()
			Scene.sound("tick")
			zoom(d[2] :: number)
		end, { Name = d[3], LayoutOrder = i * 2 - 1, TextSize = 22, AutomaticSize = Enum.AutomaticSize.None, Size = UDim2.fromOffset(44, 36), Parent = foot })
		b.UIPadding.PaddingLeft, b.UIPadding.PaddingRight = UDim.new(0, 0), UDim.new(0, 0)
	end
	per = Ui.text("", 15, { LayoutOrder = 2, Size = UDim2.fromOffset(128, 30), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextXAlignment = Enum.TextXAlignment.Center, Parent = foot })
	local info = Ui.text("", 15, { LayoutOrder = 9, Size = UDim2.fromOffset(186, 34), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.soft, Parent = foot })
	zoom(0)

	local analog: { ChipSim.Edge } = {}
	local point = Path2DControlPoint.new
	local function draw(ch: any, list: { ChipSim.Edge }, from: number, span: number, steps: boolean)
		local pts = {}
		local before: number? = nil
		local function add(x: number, v: number)
			table.insert(pts, point(UDim2.fromScale(math.clamp(x, 0, 1), ch.top + ch.tall * (1 - v))))
		end
		for _, e in list do
			local x = (e.t - from) / span
			if steps and before then
				add(x, before)
			end
			add(x, e.v)
			before = e.v
		end
		if before then
			-- the line stops at the present moment
			add(if steps then math.min((chip.time - from) / span, 1) else (list[#list].t - from) / span, before)
		end
		if #pts >= 2 then
			ch.path:SetControlPoints(pts)
			ch.glow:SetControlPoints(pts)
		end
		ch.path.Visible, ch.glow.Visible = #pts >= 2, #pts >= 2
	end

	local function update()
		local now = chip.time
		table.insert(analog, { t = now, v = chip:sensor(now) / 4095 })
		if #analog > 900 then
			analog = table.move(analog, 300, #analog, 1, {})
		end
		local span = DIVS[div] * SQUARES
		local from = now - span
		local trig = job.scope.trigger
		-- a pin at 0% or 100% never changes, so trigger on another one
		if trig and chip.pwms[trig[1]] then
			for _, ch in channels do
				local w = chip.pwms[ch.pin]
				if w and w.duty > 0 and w.duty < 1 then
					trig = { ch.pin, trig[2] }
					break
				end
			end
			local w = chip.pwms[trig[1]]
			if w.duty <= 0 or w.duty >= 1 then
				trig = nil
			end
		end
		if trig and span < 0.8 then
			-- wait for the edge, then hold that picture until the next one
			if chip.pwms[trig[1]] then
				held = chip:lastEdge(trig[1], trig[2], now - span * 0.88)
			else
				local new = chip:nextEdge(trig[1], trig[2], math.max((held or -1) + math.max(span, 0.25), now - 3))
				if new then
					held = new
				end
			end
			from = if held then held - span * 0.12 else now - span
			state.Text = if held then "CAUGHT IT" else "WAITING"
			lamp.BackgroundColor3 = if held then C.go else C.slot
		else
			held = nil
			state.Text = "LIVE"
			lamp.BackgroundColor3 = C.go
			lamp.BackgroundTransparency = if os.clock() % 1 < 0.5 then 0 else 0.6
		end
		for _, ch in channels do
			if ch.pin == "ADC" then
				local keep = {}
				local skip = math.max(1, math.ceil(span * 60 / 90))
				for i = 1, #analog do
					if analog[i].t >= from and i % skip == 0 then
						table.insert(keep, analog[i])
					end
				end
				if #keep > 95 then
					keep = table.move(keep, #keep - 94, #keep, 1, {})
				end
				draw(ch, keep, from, span, false)
				local v = analog[#analog].v
				ch.label.Text = string.format("%s  %d  (%.2f V)", ch.name, v * board.full, v * board.volts)
			else
				local list = if trig and span < 0.8 and not held then { { t = from, v = if chip.pull[ch.pin] or ch.pin:sub(1, 3) == "PA1" then 1 else 0 } } else chip:trace(ch.pin, from, math.min(now, from + span), 46)
				ch.band.Visible = list == nil
				if list then
					draw(ch, list, from, span, true)
				else
					ch.path.Visible, ch.glow.Visible = false, false
				end
				ch.label.Text = `{ch.name}  {ch.pin}` .. (if list then "" else "   too fast to draw, zoom in with +")
			end
		end
		if job.scope.bits then
			for i = 0, 9 do
				local d = digits[i] :: any
				d.Visible = held ~= nil and now - (held or 0) > 10 / job.scope.bits
				if d.Visible and held then
					local t = held + (i + 0.5) / job.scope.bits
					local x = (t - from) / span
					d.Visible = x < 0.98 and 1 / job.scope.bits / span > 0.03
					d.Position = UDim2.new(x, 0, channels[1].top + channels[1].tall, 3)
					local seen = chip:trace(channels[1].pin, t, t + 1e-7, 4)
					d.Text = if i == 0 then "start" elseif i == 9 then "stop" elseif seen and seen[1].v == 1 then "1" else "0"
					d.TextSize = if i == 0 or i == 9 then 12 else 18
				end
			end
		end
		-- measure the first channel, the way a real one does
		local pin = channels[1].pin
		if pin ~= "ADC" and not job.scope.bits and pin ~= "PA10" then
			local w = chip.pwms[pin]
			local hz, duty
			if w then
				hz, duty = w.hz, w.duty
			else
				local r1 = chip:lastEdge(pin, 1, now)
				local f = r1 and chip:lastEdge(pin, 0, r1)
				local r0 = f and chip:lastEdge(pin, 1, f)
				if r1 and f and r0 and r1 > r0 and now - r1 < 3 and pin ~= "PB21" then
					hz, duty = 1 / (r1 - r0), (f - r0) / (r1 - r0)
				end
			end
			info.Text = if hz then string.format("%s Hz\nduty %d%%", if hz >= 10 then tostring(math.round(hz)) else string.format("%.1f", hz), math.round(duty * 100)) else ""
		end
	end
	Ui.tween(panel, 0.4, { Position = UDim2.new(0, 24, 1, -24) }, Enum.EasingStyle.Back)
	return {
		panel = panel, update = update,
		close = function()
			Ui.tween(panel, 0.25, { Position = UDim2.new(0, -panel.AbsoluteSize.X - 40, 1, -24) })
			task.delay(0.3, panel.Destroy, panel)
		end,
	}
end

-- SERIAL MONITOR --------------------------------------------------------------------
-- What the computer at the other end reads. It really decodes the wire at its own speed.
local LISTEN = 9600
local function makeTerminal(panel: Instance, chip: any): () -> ()
	local box = Ui.new("Frame", { Name = "Terminal", LayoutOrder = 4, Size = UDim2.new(1, 0, 0, if short() then 62 else 92), BackgroundColor3 = C.ink, ClipsDescendants = true, Parent = panel }, { Ui.corner(8), Ui.stroke(C.line), Ui.pad(12, 8) })
	Ui.text(`MISSION CONTROL  {LISTEN} baud`, 13, { FontFace = Ui.Bold, TextColor3 = C.soft, Parent = box })
	local words = Ui.text("", 19, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), FontFace = Ui.Mono, TextColor3 = C.go, TextWrapped = false, Parent = box })
	local lines: { string } = {}
	local done = 0
	return function()
		for _, m in chip.printed do
			local length = #m[3] * 10 / m[2]
			if m[1] > done and chip.time > m[1] + length + 0.02 then
				done = m[1]
				local raw = ChipSim.decode(chip.edges.PA10 or {}, LISTEN, m[1] - 1e-5, m[1] + length + 0.002)
				local clean = raw:gsub("[^\32-\126]", "?")
				table.insert(lines, "> " .. (if clean == "" then "?" else clean))
				while #lines > (if short() then 1 else 2) do
					table.remove(lines, 1)
				end
				words.Text = table.concat(lines, "\n")
				words.MaxVisibleGraphemes = math.max(0, #words.Text - #clean - 2)
				Ui.tween(words, 0.35, { MaxVisibleGraphemes = #words.Text }, Enum.EasingStyle.Linear)
				Scene.sound("tick")
			end
		end
	end
end

local current: (() -> ())? = nil
-- puts everything away without finishing the test (the player left the lesson)
function Bench.stop()
	if current then
		current()
	end
end

-- RUNNING A TEST ----------------------------------------------------------------------
-- Shows the tools for a job and waits until the test is over.
-- mode: "test" ends by itself, "look" ends with a button, "lab" has buttons for changing the code or leaving.
-- Returns "done", "code" or "leave".
function Bench.run(gui: ScreenGui, scaled: () -> UIScale, rescale: () -> (), chip: any, job: any, values: any, mode: string): string
	local thread = coroutine.running()
	local kind = if mode == "look" then "launch" else job.test
	local scope = makeScope(gui, scaled, chip, job, values)
	local terminal = if kind == "serial" then makeTerminal(scope.panel, chip) else nil
	chip.light = DAY

	-- counts, and how far the test is
	local box = Ui.new("Frame", { Name = "Status", LayoutOrder = 5, Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Parent = scope.panel })
	local words = Ui.text("", 17, { Size = UDim2.fromScale(1, 1), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Bold, TextColor3 = C.text, Parent = box })
	local rail = Ui.new("Frame", { LayoutOrder = 6, Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = C.raised, Visible = mode == "test", Parent = scope.panel }, { Ui.corner(3) })
	local fill = Ui.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.go, Parent = rail }, { Ui.corner(3) })

	local presses, down, since, longest = 0, false, 0, 0
	local closeControl: (() -> ())? = nil
	local covering = kind == "cover" or (mode == "lab" and kind == "evening")
	if kind == "press" or covering then
		closeControl = Bench.control(gui, scaled, if covering then "Cover sensor" elseif job.count then "Press S2" else "Hold S2", function(on)
			down = on
			since = os.clock()
			if covering then
				Scene.coverSensor(on)
				presses += if on then 0 else 1
			else
				chip:setButton(on)
				Scene.holdButton("ButtonS2", on)
				presses += if on then 0 else 1
			end
		end)
	end
	local ended = false
	local link: RBXScriptConnection
	local extra: any = nil
	local function tidy()
		ended = true
		current = nil
		link:Disconnect()
		if closeControl then
			closeControl()
		end
		if extra then
			extra:Destroy()
		end
		if covering then
			Scene.coverSensor(false)
		end
		scope.close()
	end
	local function finish(what: string)
		if not ended then
			tidy()
			task.spawn(thread, what)
		end
	end
	current = tidy
	if mode ~= "test" then
		extra = Ui.new("Frame", { Name = "Extra", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, if closeControl then (if short() then -92 else -112) else -24), Size = UDim2.fromOffset(420, 54), BackgroundTransparency = 1, Parent = gui }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }), scaled(),
		})
		if mode == "lab" then
			Ui.button("Leave", false, function()
				Scene.sound("click")
				finish("leave")
			end, { Name = "Leave", LayoutOrder = 1, Parent = extra })
		end
		local main = Ui.button(if mode == "lab" then "Change the code" else "I've got it", true, function()
			Scene.sound("click")
			finish("code")
		end, { Name = "Code", LayoutOrder = 2, Parent = extra })
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = main
		end
	end

	-- when the light flips, count it
	local lampPin = job.lamp
	local flips, counted = 0, 0
	local start, sent = chip.time, 0
	rescale()
	link = RunService.RenderStepped:Connect(function(dt)
		if ended then
			return
		end
		local t = chip.time - start
		if down then
			longest = math.max(longest, os.clock() - since)
		end
		if kind == "evening" and mode == "test" then
			chip.light = ChipSim.evening(t)
		else
			chip.light += ((if down and covering then NIGHT else DAY) - chip.light) * (1 - math.exp(-9 * dt))
		end
		if kind == "launch" and t > 0.8 + sent * 2.2 then
			sent += 1
			chip:sendTo(9600, job.send)
			Scene.sound("tick")
		end
		scope.update()
		if terminal then
			terminal()
		end
		local list = chip.edges[lampPin or ""]
		if list and job.count then
			for _, e in list do
				if e.t > counted and e.t > 0 then
					counted = e.t
					flips += 1
				end
			end
		end
		-- the words at the bottom, and is it over?
		local part = 0
		if kind == "press" then
			local n = math.min(presses, job.presses)
			words.Text = if job.count then `Your presses: {presses}      Light flips: {flips}` else `Presses: {presses}`
			part = n / job.presses
			if mode == "test" and presses >= job.presses and not down and os.clock() - since > 1.3 then
				finish("done")
			end
		elseif kind == "cover" then
			words.Text = if down then "Dark" else "Daylight"
			part = if longest > 0.7 then 1 else longest / 0.7
			if mode == "test" and not down and longest > 0.7 and os.clock() - since > 1.5 then
				finish("done")
			end
		elseif kind == "evening" and mode == "test" then
			words.Text = `{if t < 1.4 then "Afternoon" elseif t < 4.6 then "Sunset" elseif t < 6.2 then "Night" elseif t < 9.4 then "Sunrise" else "Morning"}      Light flips: {flips}`
			part = t / 10.6
			if t > 10.8 then
				finish("done")
			end
		else
			local long = if kind == "launch" then 5.2 elseif kind == "serial" then 4.6 else 5
			words.Text = if mode == "look" then `Letter caught. One bit lasts {math.round(1e6 / 9600)} µs.` elseif mode == "lab" then "Running" else "Testing..."
			if mode == "look" and sent == 0 then
				words.Text = "Waiting for the rocket..."
			end
			part = t / long
			if mode == "test" and t > long then
				finish("done")
			end
		end
		fill.Size = fill.Size:Lerp(UDim2.fromScale(math.clamp(part, 0, 1), 1), 1 - math.exp(-14 * dt))
	end)
	return coroutine.yield()
end

return Bench
