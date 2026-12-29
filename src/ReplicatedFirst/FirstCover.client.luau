--!strict
-- Runs before anything else. It swaps Roblox's own loading picture for a plain dark screen, so the
-- first thing you see is the rocket. A thin line shows up if that takes more than two seconds.
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local gui = Instance.new("ScreenGui")
gui.Name = "FirstCover"
gui.IgnoreGuiInset = true
gui.ClipToDeviceSafeArea = false
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
local dark = Instance.new("Frame")
dark.Position = UDim2.fromOffset(-150, -80)
dark.Size = UDim2.new(1, 300, 1, 160)
dark.BackgroundColor3 = Color3.fromRGB(3, 6, 13)
dark.BorderSizePixel = 0
dark.Parent = gui
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

task.wait(2)
if gui.Parent then
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, 0.9)
	line.Size = UDim2.fromOffset(40, 3)
	line.BackgroundColor3 = Color3.fromRGB(70, 218, 255)
	line.BackgroundTransparency = 0.8
	line.BorderSizePixel = 0
	line.Parent = gui
	TweenService:Create(line, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(180, 3), BackgroundTransparency = 0.2 }):Play()
end
-- if something goes wrong, never leave the player in the dark
task.wait(40)
gui:Destroy()
