--!strict
-- The code editor shown on the bench monitor. The player fills the yellow boxes.
-- What it shows comes from the job (see Lessons).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lab = script.Parent
local Ui = require(Lab.Ui)
local Scene = require(Lab.Scene)
local C = Ui.Colors

local CodeScreen = {}
CodeScreen.values = {} :: { [string]: any }
local picked: string? = nil
local showReal = false
local onDone: ((string) -> ())? = nil
local job: any = nil

local screen = Scene.part("MonitorScreen")
local glass = Instance.new("Part")
glass.Name = "ScreenGlass"
glass.Anchored, glass.CanCollide, glass.CastShadow = true, false, false
glass.Transparency = 1
glass.Size = Vector3.new(screen.Size.X, screen.Size.Y, 0.05)
glass.CFrame = CFrame.new(screen.Position + Vector3.new(0, 0, 0.08))
glass.Parent = workspace

local gui = Ui.new("SurfaceGui", {
	Name = "CodeScreen", Adornee = glass, Face = Enum.NormalId.Back, SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
	CanvasSize = Vector2.new(1280, 720), LightInfluence = 0, Brightness = 1.1, ResetOnSpawn = false, ClipsDescendants = true,
	Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
})
local page = Ui.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.panel, Parent = gui })

-- COLOURS IN THE CODE -----------------------------------------------------------
local KEY, FN, NOTE, NUM, TEXT = "#c792ea", "#82aaff", "#7d8ca3", "#f7b267", "#a5e88f"
local WORDS = {}
for _, w in { "int", "char", "void", "while", "if", "else", "for", "const", "uint8_t", "#include" } do
	WORDS[w] = true
end
local function paint(color: string, s: string): string
	return `<font color="{color}">{s}</font>`
end
local function safe(s: string): string
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end
local function highlight(s: string): string
	local out, i = "", 1
	while i <= #s do
		local note = s:match("^//.*", i)
		local quoted = s:match('^"[^"]*"', i) or s:match("^'[^']*'", i)
		local word = s:match("^#?[%a_][%w_]*", i)
		local number = s:match("^%d+", i)
		if note then
			out ..= paint(NOTE, safe(note))
			i += #note
		elseif quoted then
			out ..= paint(TEXT, safe(quoted))
			i += #quoted
		elseif word then
			local isCall = s:sub(i + #word, i + #word) == "("
			out ..= if WORDS[word] then paint(KEY, word) elseif isCall then paint(FN, word) else word
			i += #word
		elseif number then
			out ..= paint(NUM, number)
			i += #number
		else
			out ..= safe(s:sub(i, i))
			i += 1
		end
	end
	return out
end

local function shown(key: string): string
	local v = CodeScreen.values[key]
	if v == nil then
		return "tap me"
	end
	local q = job.quote and job.quote[key] or ""
	return q .. tostring(v) .. q
end

local render: (string?) -> ()

-- Draws the lines. Everything shrinks a little when the program is long.
local function drawCode(lines: { string }, changed: string?)
	local most = 0
	for _, l in lines do
		local n = #l:gsub("\t", "   "):gsub("%[%a+%]", "[-------]")
		most = math.max(most, n)
	end
	local high = math.min(48, 532 / #lines)
	local size = math.floor(math.min(26, high * 0.62, 745 / (most * 0.602)))
	local box = Ui.new("Frame", { Name = "Code", Position = UDim2.fromOffset(16, 78), Size = UDim2.fromOffset(816, 540), BackgroundTransparency = 1, Parent = page }, { Ui.list(0) })
	for i, line in lines do
		local tabs = #(line:match("^\t*") or "")
		local here = picked ~= nil and line:find(`[{picked}]`, 1, true) ~= nil
		local row = Ui.new("Frame", { Name = "Line" .. i, LayoutOrder = i, BackgroundColor3 = C.accent, BackgroundTransparency = if here then 0.9 else 1, Size = UDim2.new(1, 0, 0, high), Parent = box }, { Ui.corner(6) })
		Ui.text(tostring(i), size - 4, { Size = UDim2.new(0, 34, 1, 0), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, TextColor3 = if here then C.accent else C.line, TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
		local words = Ui.new("Frame", { Position = UDim2.fromOffset(52 + tabs * size * 1.7, 0), Size = UDim2.new(1, -52, 1, 0), BackgroundTransparency = 1, Parent = row }, {
			Ui.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 3) }),
		})
		local order = 0
		local function word(s: string)
			if s ~= "" then
				order += 1
				Ui.text(highlight(s), size, { LayoutOrder = order, FontFace = Ui.Mono, RichText = true, TextWrapped = false, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, Parent = words })
			end
		end
		local rest = line:sub(tabs + 1)
		while true do
			local a, b, key = rest:find("%[(%a+)%]")
			if not a or not b or not key then
				word(rest)
				break
			end
			word(rest:sub(1, a - 1))
			order += 1
			local on = picked == key
			local s = Ui.button(shown(key), false, function()
				picked = key
				Scene.sound("click")
				render()
			end, {
				Name = "Slot_" .. key, LayoutOrder = order, FontFace = Ui.Mono, TextSize = size, Size = UDim2.fromOffset(0, high - 6),
				BackgroundColor3 = if on then C.slot else Color3.fromRGB(74, 62, 30), TextColor3 = if on then C.ink else C.slot, Parent = words,
			})
			s.UIPadding.PaddingLeft, s.UIPadding.PaddingRight = UDim.new(0, 14), UDim.new(0, 14)
			local edge = Ui.stroke(C.slot, 2)
			edge.Parent = s
			if changed == key then
				-- a new answer lands with a small pop
				local k = Ui.new("UIScale", { Scale = 1.22, Parent = s })
				Ui.tween(k, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			elseif CodeScreen.values[key] == nil and not on then
				-- empty boxes glow softly, so it's clear where to tap
				TweenService:Create(edge, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.75 }):Play()
			end
			rest = rest:sub(b + 1)
		end
	end
end

local function full(): boolean
	for _, k in job.order do
		if CodeScreen.values[k] == nil then
			return false
		end
	end
	return true
end

-- changed = the box that just got an answer
function render(changed: string?)
	page:ClearAllChildren()
	local bar = Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = C.raised, Parent = page })
	if not job then
		Ui.text("VoltPad connected. Waiting for code...", 34, { Position = UDim2.fromScale(0, 0.45), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.accent, FontFace = Ui.Mono, Parent = page })
		return
	end
	-- the open file, like a tab in a real editor
	local tab = Ui.new("Frame", { Size = UDim2.fromOffset(210, 58), BackgroundColor3 = C.panel, Parent = bar })
	Ui.new("Frame", { Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = C.accent, Parent = tab })
	Ui.text(job.file, 23, { Position = UDim2.fromOffset(26, 0), Size = UDim2.new(1, -26, 1, 0), AutomaticSize = Enum.AutomaticSize.None, FontFace = Ui.Mono, Parent = tab })
	-- kept left of the Handbook button, which covers the top right corner
	Ui.text(job.name, 24, { Position = UDim2.fromOffset(240, 0), Size = UDim2.new(0, 640, 1, 0), AutomaticSize = Enum.AutomaticSize.None, TextColor3 = C.soft, TextTruncate = Enum.TextTruncate.AtEnd, Parent = bar })

	drawCode(if showReal then job.real(CodeScreen.values) else job.code, changed)

	local side = Ui.new("Frame", { Name = "Side", Position = UDim2.fromOffset(850, 82), Size = UDim2.fromOffset(394, 510), BackgroundColor3 = C.raised, ClipsDescendants = true, Parent = page }, { Ui.corner(14), Ui.stroke(C.line) })
	local inner = Ui.new("Frame", { Position = UDim2.fromOffset(22, 0), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = side }, { Ui.pad(24, 22), Ui.list(14) })
	Ui.tween(inner, 0.25, { Position = UDim2.fromOffset(0, 0) })
	if showReal then
		Ui.text("On a real board", 28, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.go, Parent = inner })
		Ui.text(job.realNote, 24, { LayoutOrder = 2, TextColor3 = C.soft, Parent = inner })
	elseif picked then
		local key = picked :: string
		Ui.text(job.help[key], 25, { LayoutOrder = 1, Parent = inner })
		local choices = job.slots[key]
		Ui.new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, math.ceil(#choices / 2) * 76), BackgroundTransparency = 1, Parent = inner }, {
			Ui.new("UIGridLayout", { CellSize = UDim2.new(0.5, -7, 0, 62), CellPadding = UDim2.fromOffset(14, 14), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		local grid = inner:FindFirstChildWhichIsA("Frame") :: Frame
		for i, v in choices do
			local on = CodeScreen.values[key] == v
			local b = Ui.button(tostring(v), on, function()
				CodeScreen.values[key] = v
				Scene.sound("click")
				-- move on to the next empty box
				for _, k in job.order do
					if CodeScreen.values[k] == nil then
						picked = k
						break
					end
				end
				render(key)
			end, { Name = "Pick_" .. tostring(v), LayoutOrder = i, FontFace = Ui.Mono, TextSize = if #tostring(v) > 8 then 21 else 26, AutomaticSize = Enum.AutomaticSize.None, Parent = grid })
			b.UIPadding.PaddingLeft, b.UIPadding.PaddingRight = UDim.new(0, 6), UDim.new(0, 6)
			if not on then
				b.BackgroundColor3 = C.line
			end
		end
	else
		Ui.text(if job.lab then "Free lab" else "Your job", 22, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.accent, Parent = inner })
		Ui.text(job.brief, 25, { LayoutOrder = 2, Parent = inner })
	end

	local foot = Ui.new("Frame", { Name = "Foot", Position = UDim2.new(0, 36, 1, -92), Size = UDim2.new(1, -72, 0, 64), BackgroundTransparency = 1, Parent = page })
	local left = Ui.new("Frame", { Size = UDim2.fromScale(0.7, 1), BackgroundTransparency = 1, Parent = foot }, { Ui.list(12, true) })
	local function small(name: string, label: string, order: number, onClick: () -> ())
		Ui.button(label, false, function()
			Scene.sound("click")
			onClick()
		end, { Name = name, LayoutOrder = order, TextSize = 22, Size = UDim2.fromOffset(0, 58), Parent = left })
	end
	small("Real", if showReal then "Back to my code" else "See the real version", 1, function()
		showReal = not showReal
		render()
	end)
	if not showReal then
		if picked and job.brief then
			small("Brief", "Read the job", 2, function()
				picked = nil
				render()
			end)
		end
		if job.look then
			small("Look", "Look at the signal", 3, function()
				if onDone then
					local f = onDone
					onDone = nil
					f("look")
				end
			end)
		end
		if full() then
			local run = Ui.button("Run it on the board", true, function()
				if onDone then
					local f = onDone
					onDone = nil
					Scene.sound("play")
					f("run")
				end
			end, { Name = "Run", TextSize = 27, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(0, 60), Parent = foot })
			if changed then
				local k = Ui.new("UIScale", { Scale = 0.85, Parent = run })
				Ui.tween(k, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		else
			local left_ = 0
			for _, k in job.order do
				left_ += if CodeScreen.values[k] == nil then 1 else 0
			end
			Ui.text(if left_ == 1 then "1 yellow box to go" else `{left_} yellow boxes to go`, 24, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 380, 1, 0), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.slot, Parent = foot })
		end
	end
end

function CodeScreen.setOn(on: boolean)
	gui.Enabled = on
	render()
end

-- between lessons: an empty editor again
function CodeScreen.clear()
	job, picked = nil, nil
	table.clear(CodeScreen.values)
	render()
end

-- Shows the editor for a job and waits. Returns "run", or "look" when the player wants to see the signal again.
function CodeScreen.edit(theJob: any): string
	if job ~= theJob then
		picked = nil
		if not theJob.keep then
			table.clear(CodeScreen.values)
		end
	end
	job = theJob
	showReal = false
	local thread = coroutine.running()
	onDone = function(what: string)
		task.spawn(thread, what)
	end
	render()
	return coroutine.yield()
end

gui.Enabled = false
return CodeScreen
