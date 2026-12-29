--!strict
-- The three boards on the desk: which one is plugged in, how it slides into place, and its lights.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Scene = require(script.Parent.Scene)
local models = workspace:WaitForChild("Bench"):WaitForChild("Boards")

local Boards = { current = "volt" }

type Board = { parts: { BasePart }, homes: { CFrame }, park: Vector3, at: Vector3 }
-- park = where it waits on the mat, counted from its place at the end of the cable
local all: { [string]: Board } = {}
local function add(id: string, parts: { any }, park: Vector3, now: Vector3)
	local list, homes = {}, {}
	for _, p in parts do
		if p:IsA("BasePart") then
			table.insert(list, p)
			table.insert(homes, p.CFrame - now)
		end
	end
	all[id] = { parts = list, homes = homes, park = park, at = now }
end
add("volt", CollectionService:GetTagged("VoltPad"), Vector3.new(-9, 0, 0), Vector3.zero)
add("classic", models:WaitForChild("Classic"):GetDescendants(), Vector3.new(9, 0, 0), Vector3.new(9, 0, 0))
add("air", models:WaitForChild("Air"):GetDescendants(), Vector3.new(15, 0, 0), Vector3.new(15, 0, 0))

-- what the ADC of each board counts to, its voltage and the light sensor it uses
Boards.info = {
	volt = { top = "PcbTop", chip = "Chip", sensor = "LightSensor", full = 4095, volts = 3.3, view = Vector3.new(0.03, 0.1, 0.2), zoom = 0.78 },
	classic = { top = "ClassicTop", chip = "ClassicChip", sensor = "ClassicSensor", full = 1023, volts = 5, view = Vector3.new(-0.04, 0.1, -0.15), zoom = 0.8 },
	air = { top = "AirTop", chip = "AirChip", sensor = "LightSensor", full = 4095, volts = 3.3, view = Vector3.new(-0.175, 0.1, -0.25), zoom = 0.62 },
} :: { [string]: any }

local function place(b: Board, at: Vector3)
	b.at = at
	local to = table.create(#b.parts)
	for i, home in b.homes do
		to[i] = home + at
	end
	workspace:BulkMoveTo(b.parts, to, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Puts a board at the end of the cable. The others go back to their spots on the mat.
-- With seconds above 0 they lift up and glide over; this waits until they have landed.
function Boards.use(id: string, seconds: number)
	Boards.current = id
	local from = {}
	for name, b in all do
		from[name] = b.at
	end
	local began = os.clock()
	while seconds > 0 do
		local a = (os.clock() - began) / seconds
		if a >= 1 then
			break
		end
		for name, b in all do
			local to = if name == id then Vector3.zero else b.park
			if (to - from[name]).Magnitude > 0.01 then
				-- the old board leaves first, the new one lands last
				local late = if name == id then 0.22 else 0
				local e = TweenService:GetValue(math.clamp((a - late) / (1 - 0.22), 0, 1), Enum.EasingStyle.Cubic, Enum.EasingDirection.InOut)
				place(b, from[name]:Lerp(to, e) + Vector3.new(0, math.sin(e * math.pi) * (if name == id then 3.2 else 1.7), 0))
			end
		end
		RunService.RenderStepped:Wait()
	end
	for name, b in all do
		place(b, if name == id then Vector3.zero else b.park)
	end
	Scene.signalParts = { Boards.info[id].top, Boards.info[id].chip }
	Scene.sensorPart = Boards.info[id].sensor
end

-- The small light that says the board has power
function Boards.power(on: boolean)
	local id = Boards.current
	local v = if on then 1 else 0
	Scene.setLight("LedPower", 0, if id == "volt" then v else 0, if id == "volt" then v * 0.25 else 0)
	Scene.setLight("ClassicPower", 0, if id == "classic" then v else 0, if id == "classic" then v * 0.2 else 0)
	Scene.setLight("AirPower", if id == "air" then v else 0, 0, 0)
end

-- Shows how much of the time each pin is on (0 to 1) with the lights on the board
function Boards.show(on: { [string]: number })
	-- eyes see half the light as much more than half as bright
	local function seen(pin: string): number
		return (on[pin] or 0) ^ 0.6
	end
	Scene.setLight("Led1", seen("PA0"), 0, 0)
	Scene.setLight("LedRgb", seen("PB26"), seen("PB27"), seen("PB22"))
	local y = seen("D13")
	Scene.setLight("ClassicLed", y, y * 0.55, 0)
	-- the light on the Volt Air sits between the pin and 3.3 volts, so it shines when the pin is LOW
	local b = if on.IO8 then (1 - on.IO8) ^ 0.6 else 0
	Scene.setLight("AirLed", b * 0.12, b * 0.4, b)
end

return Boards
