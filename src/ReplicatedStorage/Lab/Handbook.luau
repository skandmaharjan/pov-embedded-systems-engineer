--!strict
-- The handbook: contents down the side, the page next to it, and the real 3D part on the right.
-- The words live in HandbookPages.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Lab = script.Parent
local Ui = require(Lab.Ui)
local Scene = require(Lab.Scene)
local Groups = require(Lab.HandbookPages) :: { any }
local C = Ui.Colors
local camera = workspace.CurrentCamera

local Handbook = {}
local pages: { any } = {}
for _, g in Groups do
	for _, p in g.pages do
		table.insert(pages, p)
	end
end
local read: { [string]: boolean } = {}
local current = 1
local SIDE = 236

function Handbook.controls(): { string }
	local input = UserInputService.PreferredInput
	if input == Enum.PreferredInput.Touch then
		return { "Tap labels, buttons and yellow boxes", "Swipe up and down to read a page" }
	elseif input == Enum.PreferredInput.Gamepad then
		return { "Move between buttons with the D-pad", "Press A to choose", "Scroll with the right stick" }
	end
	return { "Click labels, buttons and yellow boxes", "Move the mouse to look around a little", "Use the mouse wheel to scroll a page" }
end

local function row(parent: Instance, order: number, gap: number): any
	return Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = parent }, { Ui.list(gap, true) })
end

local function drawWave(parent: Instance, wave: { number })
	parent:ClearAllChildren()
	local total = 0
	for i = 2, #wave, 2 do
		total += wave[i]
	end
	local x, before = 0, nil :: number?
	for i = 1, #wave, 2 do
		local level, w = wave[i], wave[i + 1] / total
		if w > 0 then
			Ui.new("Frame", { Position = UDim2.new(x, 0, 1 - level, if level == 1 then 0 else -3), Size = UDim2.new(w, 3, 0, 3), BackgroundColor3 = C.accent, Parent = parent })
			if before and before ~= level then
				Ui.new("Frame", { Position = UDim2.fromScale(x, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = C.accent, Parent = parent })
			end
			before = level
		end
		x += w
	end
end
local function waveBox(parent: Instance, order: number, wave: { number }, note: string): (any, any)
	local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.ink, Parent = parent }, { Ui.corner(10), Ui.pad(18, 16), Ui.list(12) })
	local line = Ui.new("Frame", { LayoutOrder = 1, Size = UDim2.new(1, -3, 0, 44), BackgroundTransparency = 1, Parent = box })
	drawWave(line, wave)
	local words = Ui.text(note, 17, { LayoutOrder = 2, TextColor3 = C.soft, Parent = box })
	return line, words
end

-- live = the board can be seen, so the demos really light it up
local function demo(parent: Instance, order: number, kind: string, live: boolean)
	local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.raised, Parent = parent }, { Ui.corner(12), Ui.pad(18, 16), Ui.list(12) })
	Ui.text(if live then "Try it on the board" else "Try it", 20, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.accent, Parent = box })
	local line, words
	local options = if kind == "pin" then { 1, 0 } else { 0.05, 0.25, 0.5, 1 }
	local buttons = row(box, 2, 10)
	local made = {}
	local function set(v: number)
		if kind == "pin" then
			drawWave(line, { 1 - v, 1, v, 4 })
			words.Text = if v == 1 then "PA0 is high: about 3.3 volts. The light is on." else "PA0 is low: 0 volts. The light is off."
		else
			local wave = {}
			for _ = 1, 5 do
				table.insert(wave, 1)
				table.insert(wave, v)
				table.insert(wave, 0)
				table.insert(wave, 1 - v)
			end
			drawWave(line, wave)
			words.Text = if v == 1 then "100% duty: always on, full brightness." else `{math.round(v * 100)}% duty: on for {math.round(v * 100)}% of the time.`
		end
		if live then
			Scene.setLight("Led1", v ^ 0.6, 0, 0)
		end
		for value, b in made do
			b.BackgroundColor3 = if value == v then C.accent else C.line
			b.TextColor3 = if value == v then C.ink else C.text
		end
	end
	for i, v in options do
		made[v] = Ui.button(if kind == "pin" then (if v == 1 then "Set high" else "Set low") else `{math.round(v * 100)}%`, false, function()
			Scene.sound("click")
			set(v)
		end, { Name = "Demo" .. i, LayoutOrder = i, TextSize = 18, Size = UDim2.fromOffset(0, 46), Parent = buttons })
		made[v].UIPadding.PaddingLeft, made[v].UIPadding.PaddingRight = UDim.new(0, 16), UDim.new(0, 16)
	end
	line, words = waveBox(box, 3, { 0, 1 }, "")
	set(if kind == "pin" then 1 else 0.5)
end

local function quiz(parent: Instance, order: number, q: any)
	local box = Ui.new("Frame", { Name = "Quiz", LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.raised, Parent = parent }, { Ui.corner(12), Ui.pad(18, 18), Ui.list(10) })
	Ui.text("Quick check", 18, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.accent, Parent = box })
	Ui.text(q.ask, 21, { LayoutOrder = 2, FontFace = Ui.Bold, Parent = box })
	local answer = Ui.text("", 19, { LayoutOrder = 20, Visible = false, Parent = box })
	for i, o in q.options do
		local b
		b = Ui.button(o, false, function()
			local ok = i == q.right
			Scene.sound(if ok then "good" else "bad")
			b.BackgroundColor3 = if ok then C.go else C.line
			b.TextColor3 = if ok then C.ink else C.bad
			answer.Visible = true
			answer.TextColor3 = if ok then C.text else C.bad
			answer.Text = if ok then "Correct! " .. q.why else "Not quite. Try another one."
		end, { Name = "Option" .. i, LayoutOrder = 2 + i, TextSize = 19, FontFace = Ui.Sans, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Size = UDim2.new(1, 0, 0, 46), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.line, Parent = box })
		b.UIPadding.PaddingTop, b.UIPadding.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
	end
end

local function drawBlock(parent: Instance, order: number, b: any, live: boolean)
	if b.p then
		Ui.text(b.p, 20, { LayoutOrder = order, TextColor3 = Color3.fromRGB(208, 216, 228), LineHeight = 1.15, Parent = parent })
	elseif b.h then
		Ui.new("UIPadding", { PaddingTop = UDim.new(0, 8), Parent = Ui.text(b.h, 24, { LayoutOrder = order, FontFace = Ui.Bold, Parent = parent }) })
	elseif b.list or b.controls then
		local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = parent }, { Ui.list(8) })
		for i, s in b.list or Handbook.controls() do
			local line = Ui.new("Frame", { LayoutOrder = i, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = box })
			Ui.new("Frame", { Position = UDim2.fromOffset(4, 9), Size = UDim2.fromOffset(7, 7), BackgroundColor3 = C.accent, Parent = line }, { Ui.corner(4) })
			Ui.text(s, 20, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -24, 0, 0), TextColor3 = Color3.fromRGB(208, 216, 228), LineHeight = 1.1, Parent = line })
		end
	elseif b.code then
		local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.ink, Parent = parent }, { Ui.corner(10), Ui.pad(18, 16) })
		Ui.text(b.code, 17, { FontFace = Ui.Mono, LineHeight = 1.2, TextWrapped = false, Parent = box })
	elseif b.real then
		local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(22, 50, 54), Parent = parent }, { Ui.corner(12), Ui.pad(18, 16), Ui.list(4) })
		Ui.text("In real life", 18, { LayoutOrder = 1, FontFace = Ui.Bold, TextColor3 = C.accent, Parent = box })
		Ui.text(b.real, 20, { LayoutOrder = 2, LineHeight = 1.1, Parent = box })
	elseif b.wave then
		waveBox(parent, order, b.wave, b.note)
	elseif b.demo then
		demo(parent, order, b.demo, live)
	elseif b.rows then
		local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.raised, BackgroundTransparency = 0.4, Parent = parent }, { Ui.corner(10), Ui.pad(16, 10), Ui.list(0) })
		for i, r in b.rows do
			local line = row(box, i, 0)
			for c, s in r do
				local cell = Ui.text(s, 18, { LayoutOrder = c, Size = UDim2.fromScale(if c == 1 then 0.26 else 0.37, 0), FontFace = if i == 1 or c == 1 then Ui.Bold else Ui.Sans, TextColor3 = if i == 1 then C.accent elseif c == 1 then C.text else C.soft, Parent = line })
				Ui.new("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingRight = UDim.new(0, 10), Parent = cell })
			end
		end
	elseif b.words then
		local box = Ui.new("Frame", { LayoutOrder = order, Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = parent }, { Ui.list(14) })
		for i, w in b.words do
			local line = row(box, i, 0)
			Ui.text(w[1], 20, { LayoutOrder = 1, Size = UDim2.fromScale(0.3, 0), FontFace = Ui.Bold, TextColor3 = C.accent, Parent = line })
			Ui.text(w[2], 20, { LayoutOrder = 2, Size = UDim2.fromScale(0.7, 0), TextColor3 = Color3.fromRGB(208, 216, 228), Parent = line })
		end
	end
end

local function scroller(props: { [string]: any }): any
	local base: { [string]: any } = { BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 5, ScrollBarImageColor3 = C.line, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable }
	for k, v in props do
		base[k] = v
	end
	return Ui.new("ScrollingFrame", base)
end

local isOpen = false
function Handbook.isOpen(): boolean
	return isOpen
end

-- Opens the handbook and waits until it is closed.
-- live = true moves the camera to the part each page is about (used from the menu)
function Handbook.open(gui: ScreenGui, live: boolean)
	if isOpen then
		return
	end
	isOpen = true
	local thread = coroutine.running()
	local root = Ui.new("TextButton", { Name = "Handbook", Text = "", AutoButtonColor = false, Selectable = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = if live then 1 else 0.45, ZIndex = 30, Parent = gui })
	local scale = Instance.new("UIScale")
	local panel = Ui.new("Frame", { Name = "Panel", BackgroundColor3 = C.panel, BackgroundTransparency = 0.04, Active = true, Parent = root }, { scale })

	-- fills the strip beside a phone's camera notch
	Ui.new("Frame", { Position = UDim2.new(0, -200, 0, -80), Size = UDim2.new(0, 200, 1, 160), BackgroundColor3 = C.ink, Parent = panel })

	-- contents
	local side = Ui.new("Frame", { Name = "Side", Size = UDim2.new(0, SIDE, 1, 0), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, Parent = panel })
	local top = Ui.new("Frame", { Position = UDim2.fromOffset(20, 66), Size = UDim2.new(1, -40, 0, 52), BackgroundTransparency = 1, Parent = side }, { Ui.list(6) })
	Ui.text("Handbook", 26, { LayoutOrder = 1, FontFace = Ui.Bold, Parent = top })
	local progress = Ui.text("", 16, { LayoutOrder = 2, TextColor3 = C.soft, Parent = top })
	local menu = scroller({ Name = "Contents", Position = UDim2.fromOffset(10, 126), Size = UDim2.new(1, -14, 1, -132), Parent = side })
	Ui.list(3).Parent = menu
	Ui.new("UIPadding", { PaddingBottom = UDim.new(0, 16), PaddingRight = UDim.new(0, 8), Parent = menu })

	-- the page
	local main = Ui.new("Frame", { Name = "Main", Position = UDim2.fromOffset(SIDE, 0), Size = UDim2.new(1, -SIDE, 1, 0), BackgroundTransparency = 1, Parent = panel })
	local page = scroller({ Name = "Page", Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, -6, 1, -136), Parent = main })
	local foot = Ui.new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 28, 1, -12), Size = UDim2.new(1, -56, 0, 48), BackgroundTransparency = 1, Parent = main })
	local where = Ui.text("", 16, { Position = UDim2.fromOffset(28, 0), Size = UDim2.new(1, -160, 0, 66), AutomaticSize = Enum.AutomaticSize.None, TextColor3 = C.soft, Parent = main })
	local ring = if live then Ui.new("Highlight", { OutlineColor = C.accent, OutlineTransparency = 0.1, FillTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded, Parent = root }) else nil

	local function covered(): number
		return (panel.AbsolutePosition.X + panel.AbsoluteSize.X) / math.max(camera.ViewportSize.X, 1)
	end
	local function look(seconds: number)
		if not live then
			return
		end
		local p = pages[current]
		if p.part == "MonitorScreen" then
			Scene.focusBeside(Scene.part("MonitorScreen").Position, 4.2, covered(), seconds)
		else
			Scene.focusBeside(if p.offset then Scene.at(p.offset.X, 0.15, 0) else Scene.part(p.part).Position, p.zoom, covered(), seconds)
		end
	end
	local function layout()
		local v = root.AbsoluteSize
		local k = math.clamp(math.min(v.X / 1180, v.Y / 720), 0.72, 1.7)
		k = math.min(k, v.X / 640)
		scale.Scale = k
		-- stay below Roblox's own buttons, which don't shrink with the window
		local y = math.max(60 / k, 60)
		top.Position = UDim2.fromOffset(20, y)
		menu.Position = UDim2.fromOffset(10, y + 60)
		menu.Size = UDim2.new(1, -14, 1, -y - 66)
		local w = v.X / k
		panel.Size = UDim2.fromOffset(math.min(w, SIDE + math.clamp(w * 0.64 - SIDE, 404, 620)), v.Y / k)
	end

	local items: { [number]: any } = {}
	local show: (number) -> ()
	local order, n = 0, 0
	for _, g in Groups do
		order += 1
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingTop = UDim.new(0, if order == 1 then 4 else 16), PaddingBottom = UDim.new(0, 4), Parent = Ui.text(g.group, 16, { LayoutOrder = order, FontFace = Ui.Bold, TextColor3 = C.accent, Parent = menu }) })
		for _, p in g.pages do
			order += 1
			n += 1
			local i = n
			local b = Ui.new("TextButton", { Name = "Topic_" .. p.id, LayoutOrder = order, Text = "", Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.line, BackgroundTransparency = 1, Parent = menu }, { Ui.corner(8) })
			local label = Ui.text(p.title, 17, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -30, 1, 0), AutomaticSize = Enum.AutomaticSize.None, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
			local tick = Ui.text("✓", 16, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0, 16, 1, 0), AutomaticSize = Enum.AutomaticSize.None, TextColor3 = C.accent, FontFace = Ui.Bold, Parent = b })
			b.Activated:Connect(function()
				Scene.sound("click")
				show(i)
			end)
			items[i] = { b = b, label = label, tick = tick }
		end
	end

	function show(i: number)
		current = i
		local p = pages[i]
		read[p.id] = true
		local count = 0
		for j, it in items do
			it.b.BackgroundTransparency = if j == i then 0.25 else 1
			it.label.TextColor3 = if j == i then C.text else C.soft
			it.label.FontFace = if j == i then Ui.Bold else Ui.Sans
			it.tick.Visible = read[pages[j].id] == true
			count += if read[pages[j].id] then 1 else 0
		end
		progress.Text = `{count} of {#pages} pages read`
		where.Text = `Page {i} of {#pages}`
		page:ClearAllChildren()
		page.CanvasPosition = Vector2.zero
		Ui.list(14).Parent = page
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 28), PaddingRight = UDim.new(0, 22), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 24), Parent = page })
		Ui.text(p.title, 34, { LayoutOrder = 0, FontFace = Ui.Bold, Parent = page })
		if live then
			Scene.setLight("Led1", 0, 0, 0)
		end
		for o, b in p.blocks do
			drawBlock(page, o, b, live)
		end
		if p.quiz then
			quiz(page, 99, p.quiz)
		end
		foot:ClearAllChildren()
		if i > 1 then
			Ui.button("Back", false, function()
				Scene.sound("click")
				show(i - 1)
			end, { Name = "Back", Parent = foot })
		end
		local nextButton = Ui.button(if i < #pages then "Next page" else "Back to the start", true, function()
			Scene.sound("click")
			show(if i < #pages then i + 1 else 1)
		end, { Name = "Next", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Parent = foot })
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = nextButton
		end
		-- keep the chosen topic in sight
		task.defer(function()
			if not menu.Parent then
				return
			end
			local b = items[i].b
			local y = b.AbsolutePosition.Y - menu.AbsolutePosition.Y
			if y < 0 or y + b.AbsoluteSize.Y > menu.AbsoluteSize.Y then
				menu.CanvasPosition += Vector2.new(0, y - menu.AbsoluteSize.Y / 2)
			end
		end)
		if ring then
			local part = Scene.part(p.part)
			ring.Adornee = if p.part == "PcbTop" or p.part == "MonitorScreen" or p.part == "Tools" or p.part == "Led1" or p.part == "Headers" then nil else part
		end
		look(1)
	end

	local resized = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		layout()
		look(0.2)
	end)
	Ui.button("Close", false, function()
		if not isOpen then
			return
		end
		isOpen = false
		Scene.sound("click")
		resized:Disconnect()
		root:Destroy()
		if live then
			Scene.setLight("Led1", 0, 0, 0)
		end
		task.spawn(thread)
	end, { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -22, 0, 11), Size = UDim2.fromOffset(0, 44), Parent = main })
	layout()
	show(current)
	coroutine.yield()
end

return Handbook
