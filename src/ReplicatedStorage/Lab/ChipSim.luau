--!strict
-- The pretend chip. A program is a function that gets the chip and runs forever, the same way real
-- code sits in main(). Time only moves when the program waits or reads something, so everything
-- here (blinks, button bounce, PWM, serial messages) happens at the true speed.
--
-- chip:output(pin)  chip:input(pin, pull)  chip:write(pin, on)  chip:toggle(pin)  chip:wait(ms)
-- chip:read(pin)  chip:adc()  chip:pwm(pin, hz, percent)  chip:print(baud, text)  chip:receive(baud)

local ChipSim = {}
ChipSim.__index = ChipSim

export type Edge = { t: number, v: number }
export type Pwm = { hz: number, duty: number, from: number }

-- What each pin is wired to on the VoltPad M0
ChipSim.Pins = {
	PA0 = { kind = "led", name = "LED1 (red)" },
	PB26 = { kind = "led", name = "the red part of the RGB light" },
	PB27 = { kind = "led", name = "the green part of the RGB light" },
	PB22 = { kind = "led", name = "the blue part of the RGB light" },
	PA18 = { kind = "button", name = "button S1" },
	PB21 = { kind = "button", name = "button S2" },
	PA22 = { kind = "sensor", name = "the light sensor" },
	PA10 = { kind = "wire", name = "the serial wire to the computer" },
	PA11 = { kind = "wire", name = "the serial wire from the computer" },
}

local READ = 0.0005 -- seconds one trip round a checking loop takes
local MAX_STEPS = 600 -- per frame, so a loop with no wait can't freeze the game
local KEEP = 12 -- seconds of history for the oscilloscope
local MAX_EDGES = 3000

-- A real button is two bits of springy metal. For a few thousandths of a second they bounce:
-- { seconds after the press, pressed or not }
local BOUNCE = { { 0, true }, { 0.0009, false }, { 0.0016, true }, { 0.0029, false }, { 0.0034, true }, { 0.0051, false }, { 0.0058, true } }
ChipSim.BounceTime = 0.0058

function ChipSim.new(program: (any) -> ())
	local self = setmetatable({}, ChipSim)
	self.time = 0
	self.isOutput = {}
	self.pull = {} :: { [string]: string }
	self.level = {} :: { [string]: boolean }
	self.pwms = {} :: { [string]: Pwm }
	self.edges = {} :: { [string]: { Edge } }
	self.waiting = 0
	self.light = 3000 -- what the light sensor sees, 0 to 4095
	self.pressed = false
	self.presses = {} :: { { any } } -- upcoming moves of the button's metal
	self.printed = {} :: { { any } } -- { start, baud, text }
	self.incoming = {} :: { { any } } -- { start, baud, text }
	self.taken = 0
	self.steps = 0
	self.toggles = 0
	self.stopped = false
	self.thread = coroutine.create(function()
		program(self)
	end)
	return self
end

function ChipSim._record(self: any, pin: string, at: number, v: number)
	local list = self.edges[pin]
	if not list then
		list = {}
		self.edges[pin] = list
	end
	local n = #list
	if n > 0 and list[n].v == v then
		return
	end
	table.insert(list, { t = at, v = v })
	if n > MAX_EDGES then
		self.edges[pin] = table.move(list, n - MAX_EDGES // 2, n + 1, 1, {})
	end
end

-- PROGRAM SIDE ----------------------------------------------------------------
function ChipSim.output(self: any, pin: string)
	self.isOutput[pin] = true
	self.level[pin] = false
	self:_record(pin, self.time, 0)
end
-- pull = "PULL_UP" (rests at 1), "PULL_DOWN" (rests at 0) or "NO_PULL" (rests at nothing: it floats)
function ChipSim.input(self: any, pin: string, pull: string)
	self.pull[pin] = pull
	self:_record(pin, self.time, if pull == "PULL_UP" then 1 else 0)
end
function ChipSim.write(self: any, pin: string, on: boolean)
	-- a pin that was never set up does nothing, same as the real thing
	if self.isOutput[pin] and self.level[pin] ~= on then
		self.level[pin] = on
		self:_record(pin, self.time, if on then 1 else 0)
	end
end
function ChipSim.toggle(self: any, pin: string)
	if self.isOutput[pin] then
		self.toggles += 1
		self:write(pin, not self.level[pin])
	end
end
function ChipSim.pwm(self: any, pin: string, hz: number, percent: number)
	self.isOutput[pin] = true
	self.pwms[pin] = { hz = hz, duty = math.clamp(percent / 100, 0, 1), from = self.time }
end
function ChipSim.wait(self: any, ms: number)
	coroutine.yield(math.max(ms, 0) / 1000)
end
-- S2 joins its pin to ground. With the pull-up on it reads 1 at rest and 0 when pressed.
function ChipSim.read(self: any, pin: string): number
	coroutine.yield(READ)
	if pin == "PB21" then
		local v = if self.pressed or self.pull[pin] == "PULL_DOWN" then 0 else 1
		if not self.pressed and self.pull[pin] == "NO_PULL" then
			v = if math.noise(self.time * 9, 2) > 0 then 1 else 0 -- a floating pin picks up noise from the air
		end
		self:_record(pin, self.time, v)
		return v
	end
	return if self.level[pin] then 1 else 0
end
-- bits = how fine the ADC is: 12 bits count to 4095, 10 bits only to 1023
function ChipSim.adc(self: any, bits: number?): number
	coroutine.yield(READ)
	return self:sensor(self.time) // 2 ^ (12 - (bits or 12))
end
-- One byte = a start bit, eight data bits (smallest first) and a stop bit
function ChipSim.print(self: any, baud: number, text: string)
	table.insert(self.printed, { self.time, baud, text })
	if #self.printed > 40 then
		table.remove(self.printed, 1)
	end
	self:_send("PA10", self.time, baud, text)
	coroutine.yield(#text * 10 / baud)
end
function ChipSim._send(self: any, pin: string, at: number, baud: number, text: string)
	self:_record(pin, at - 1e-6, 1)
	for i = 1, #text do
		local byte = text:byte(i)
		self:_record(pin, at, 0)
		for bit = 0, 7 do
			self:_record(pin, at + (bit + 1) / baud, bit32.extract(byte, bit))
		end
		self:_record(pin, at + 9 / baud, 1)
		at += 10 / baud
	end
end
-- waits for one byte from outside
function ChipSim.receive(self: any, baud: number): string
	while true do
		coroutine.yield(READ)
		for i, m in self.incoming do
			if i > self.taken and self.time >= m[1] + 10 / m[2] then
				self.taken = i
				return ChipSim.decode(self.edges.PA11 or {}, baud, m[1] - 0.0001, m[1] + 0.02):sub(1, 1)
			end
		end
	end
end

-- OUTSIDE WORLD -----------------------------------------------------------------
function ChipSim.setButton(self: any, down: boolean)
	if self.want == down then
		return
	end
	self.want = down
	for _, b in BOUNCE do
		table.insert(self.presses, { self.time + b[1], if b[2] then down else not down })
	end
end
-- somebody else sends the chip a byte
function ChipSim.sendTo(self: any, baud: number, text: string)
	table.insert(self.incoming, { self.time, baud, text })
	self:_send("PA11", self.time, baud, text)
end
-- light is never perfectly steady, so neither is the reading
function ChipSim.sensor(self: any, t: number): number
	return math.clamp(math.floor(self.light + 75 * math.noise(t * 9, 5) + 95 * math.noise(t * 61, 9)), 0, 4095)
end

-- how a whole night goes by in ten seconds: { second, light }. Sunset and sunrise are slow.
local EVENING = { { 0, 3000 }, { 0.8, 3000 }, { 1.4, 2300 }, { 4.6, 1300 }, { 5, 600 }, { 5.8, 600 }, { 6.2, 1300 }, { 9.4, 2300 }, { 10, 3000 } }
function ChipSim.evening(t: number): number
	for i = 2, #EVENING do
		local a, b = EVENING[i - 1], EVENING[i]
		if t < b[1] then
			return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1])
		end
	end
	return 3000
end

function ChipSim._settle(self: any, now: number)
	while self.presses[1] and self.presses[1][1] <= now do
		local p = table.remove(self.presses, 1)
		self.pressed = p[2]
		if self.pull.PB21 == "PULL_UP" then
			self:_record("PB21", p[1], if p[2] then 0 else 1)
		end
	end
end

-- Runs for dt seconds. Returns how much of that time each output pin was on (0 to 1).
-- That is why a very fast blink looks like a steady, dimmer light.
function ChipSim.advance(self: any, dt: number): { [string]: number }
	local onTime: { [string]: number } = {}
	local left, steps = dt, 0
	while left > 1e-9 do
		if self.waiting > 0 or self.stopped then
			local t = if self.stopped then left else math.min(self.waiting, left)
			-- a bouncing button is watched closely, even in the middle of a wait
			if self.presses[1] then
				t = math.min(t, math.max(self.presses[1][1] - self.time, 0))
			end
			for pin in self.isOutput do
				local w = self.pwms[pin]
				onTime[pin] = (onTime[pin] or 0) + (if w then ChipSim.pwmOn(w, self.time, self.time + t) elseif self.level[pin] then t else 0)
			end
			self.time += t
			self.waiting = math.max(self.waiting - t, 0)
			if self.waiting < 1e-9 then
				self.waiting = 0
			end
			left -= t
			self:_settle(self.time + 1e-9)
		else
			steps += 1
			self.steps += 1
			if steps > MAX_STEPS then
				self.waiting = left -- too busy: let the rest of this moment pass
				continue
			end
			local ok, seconds = coroutine.resume(self.thread)
			if not ok then
				warn("Chip program stopped: " .. tostring(seconds))
			end
			if coroutine.status(self.thread) == "dead" then
				self.stopped = true
			else
				self.waiting = seconds
			end
		end
	end
	for pin, t in onTime do
		onTime[pin] = math.clamp(t / dt, 0, 1)
	end
	for _, list in self.edges do
		-- forget what the oscilloscope can no longer show, but keep one so the level is known
		if #list > 400 and list[200].t < self.time - KEEP then
			table.move(list, 200, #list, 1)
			for _ = 1, 199 do
				table.remove(list)
			end
		end
	end
	return onTime
end

-- seconds a PWM pin is on between two moments
function ChipSim.pwmOn(w: Pwm, t0: number, t1: number): number
	local function upTo(t: number): number
		local n = (t - w.from) * w.hz
		local whole = math.floor(n)
		return (whole * w.duty + math.min(n - whole, w.duty)) / w.hz
	end
	return upTo(t1) - upTo(t0)
end

-- MEASURING ------------------------------------------------------------------------
-- The shape of a pin between two moments: { { t, v }, ... }. Returns nil if it changes too often to draw.
function ChipSim.trace(self: any, pin: string, t0: number, t1: number, most: number): { Edge }?
	local w = self.pwms[pin]
	local out: { Edge } = {}
	if w then
		if (t1 - t0) * w.hz * 2 > most then
			return nil
		end
		if w.duty <= 0 or w.duty >= 1 then
			return { { t = t0, v = w.duty } }
		end
		local n = math.floor((t0 - w.from) * w.hz)
		table.insert(out, { t = t0, v = if (t0 - w.from) * w.hz - n < w.duty then 1 else 0 })
		while true do
			local rise = w.from + n / w.hz
			for _, e in { { t = rise, v = 1 }, { t = rise + w.duty / w.hz, v = 0 } } do
				if e.t > t0 and e.t < t1 then
					table.insert(out, e)
				end
			end
			n += 1
			if w.from + n / w.hz >= t1 then
				break
			end
		end
		return out
	end
	local list = self.edges[pin]
	if not list or #list == 0 then
		return { { t = t0, v = 0 } }
	end
	-- find the last edge before t0 (halving, the list can be long)
	local lo, hi = 0, #list
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if list[mid].t <= t0 then
			lo = mid
		else
			hi = mid - 1
		end
	end
	table.insert(out, { t = t0, v = if lo > 0 then list[lo].v else list[1].v })
	for i = lo + 1, #list do
		if list[i].t >= t1 then
			break
		end
		table.insert(out, list[i])
		if #out > most then
			return nil
		end
	end
	return out
end

-- The newest moment before `before` where the pin went to v (1 = up, 0 = down)
function ChipSim.lastEdge(self: any, pin: string, v: number, before: number): number?
	local w = self.pwms[pin]
	if w then
		if w.duty <= 0 or w.duty >= 1 then
			return nil
		end
		local shift = if v == 1 then 0 else w.duty
		return w.from + (math.floor((before - w.from) * w.hz - shift) + shift) / w.hz
	end
	local list = self.edges[pin] or {}
	for i = #list, 2, -1 do
		if list[i].t <= before and list[i].v == v then
			return list[i].t
		end
	end
	return nil
end

-- The first moment after `after` where the pin went to v
function ChipSim.nextEdge(self: any, pin: string, v: number, after: number): number?
	local list = self.edges[pin] or {}
	local found: number? = nil
	for i = #list, 2, -1 do
		if list[i].t <= after then
			break
		elseif list[i].v == v then
			found = list[i].t
		end
	end
	return found
end

-- What a receiver listening at this speed would read off the wire. It does what real hardware
-- does: wait for the line to drop, then look at the middle of every bit.
function ChipSim.decode(edges: { Edge }, baud: number, t0: number, t1: number): string
	local out = {}
	local i, level = 1, 1
	local function at(t: number): number
		while edges[i] and edges[i].t <= t do
			level = edges[i].v
			i += 1
		end
		return level
	end
	at(t0)
	while true do
		-- wait for the start bit
		if level == 1 then
			while edges[i] and edges[i].v == 1 do
				i += 1
			end
			if not edges[i] or edges[i].t >= t1 then
				break
			end
		end
		local start = if level == 1 then edges[i].t else t0
		local byte = 0
		for bit = 0, 7 do
			byte += at(start + (bit + 1.5) / baud) * 2 ^ bit
		end
		local stop = at(start + 9.5 / baud)
		t0 = start + 9.5 / baud
		table.insert(out, if stop == 0 then "\255" else string.char(byte))
		if stop == 0 then -- lost: wait until the line rests again
			while edges[i] and edges[i].v == 0 do
				i += 1
			end
			if not edges[i] then
				break
			end
			t0 = edges[i].t
			at(t0)
		end
	end
	return table.concat(out)
end

return ChipSim
