--!strict
-- Small helpers for building the game's look: dark glass panels, electric blue and violet lights, clean text.
local TweenService = game:GetService("TweenService")

local Ui = {}

Ui.Colors = {
	panel = Color3.fromRGB(12, 17, 31),
	raised = Color3.fromRGB(27, 36, 61),
	line = Color3.fromRGB(66, 88, 138),
	text = Color3.fromRGB(242, 246, 255),
	soft = Color3.fromRGB(176, 190, 218),
	accent = Color3.fromRGB(70, 218, 255),
	violet = Color3.fromRGB(154, 118, 255),
	go = Color3.fromRGB(104, 240, 168),
	slot = Color3.fromRGB(255, 205, 84),
	bad = Color3.fromRGB(255, 122, 104),
	ink = Color3.fromRGB(6, 18, 32),
}
Ui.Wide = Font.fromEnum(Enum.Font.Michroma) -- big science-fiction titles
Ui.Sans = Font.fromEnum(Enum.Font.BuilderSans)
Ui.Bold = Font.fromEnum(Enum.Font.BuilderSansBold)
Ui.Mono = Font.fromEnum(Enum.Font.RobotoMono)

function Ui.new(class: string, props: { [string]: any }, children: { Instance }?): any
	local o = Instance.new(class) :: any
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	for k, v in props do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	o.Parent = props.Parent
	return o
end

function Ui.corner(px: number): Instance
	return Ui.new("UICorner", { CornerRadius = UDim.new(0, px) })
end

function Ui.stroke(color: Color3, thickness: number?): Instance
	return Ui.new("UIStroke", { Color = color, Thickness = thickness or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Ui.pad(x: number, y: number): Instance
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y),
	})
end

function Ui.list(gap: number, horizontal: boolean?): Instance
	return Ui.new("UIListLayout", {
		Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
	})
end

function Ui.text(text: string, size: number, props: { [string]: any }?): any
	local base: { [string]: any } = {
		BackgroundTransparency = 1, Text = text, TextSize = size, FontFace = Ui.Sans, TextColor3 = Ui.Colors.text,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y,
	}
	for k, v in props or {} do
		base[k] = v
	end
	return Ui.new("TextLabel", base)
end

-- Makes a title a little heavier. The outline fades and changes colour together with the words.
function Ui.heavy(label: any, gradient: any?): any
	local edge = Ui.new("UIStroke", { Color = label.TextColor3, Thickness = 0.8, Transparency = label.TextTransparency, Parent = label })
	if gradient then
		gradient:Clone().Parent = edge
	end
	label:GetPropertyChangedSignal("TextTransparency"):Connect(function()
		edge.Transparency = label.TextTransparency
	end)
	return label
end

-- main = true gives the bright blue button, otherwise a quiet outlined one
Ui.onHover = nil :: (() -> ())?
function Ui.button(text: string, main: boolean, onClick: () -> (), props: { [string]: any }?): any
	local base: { [string]: any } = {
		Text = text, TextSize = 20, FontFace = Ui.Bold, AutoButtonColor = true,
		BackgroundColor3 = if main then Color3.new(1, 1, 1) else Ui.Colors.raised,
		TextColor3 = if main then Ui.Colors.ink else Ui.Colors.text,
		Size = UDim2.fromOffset(0, 48), AutomaticSize = Enum.AutomaticSize.X,
	}
	for k, v in props or {} do
		base[k] = v
	end
	local b = Ui.new("TextButton", base, { Ui.corner(10), Ui.pad(22, 0) })
	if main then
		Ui.new("UIGradient", { Color = ColorSequence.new(Ui.Colors.accent, Color3.fromRGB(132, 158, 255)), Parent = b })
	else
		Ui.new("UIStroke", { Name = "Edge", Color = Ui.Colors.line, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.35, Parent = b })
	end
	b.MouseEnter:Connect(function()
		if Ui.onHover then
			Ui.onHover()
		end
	end)
	b.Activated:Connect(onClick)
	return b
end

function Ui.tween(o: Instance, t: number, goal: { [string]: any }, style: Enum.EasingStyle?): Tween
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

return Ui
