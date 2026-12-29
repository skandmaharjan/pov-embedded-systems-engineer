-- Runs every possible answer of every job on the pretend chip and compares what really happens
-- with what the lesson tells the player. Also checks that each program is complete.
return function(t)
	local Lab = game:GetService("ReplicatedStorage").Lab
	local Lessons = require(Lab.Lessons)
	local ChipSim = require(Lab.ChipSim)
	local expect = t.expect

	local function combos(job)
		local out = { {} }
		for _, k in job.order do
			local more = {}
			for _, base in out do
				for _, v in job.slots[k] do
					local c = table.clone(base)
					c[k] = v
					table.insert(more, c)
				end
			end
			out = more
		end
		return out
	end
	local function play(chip, seconds, each)
		for i = 1, math.ceil(seconds * 60) do
			local on = chip:advance(1 / 60)
			if each then each(i / 60, on) end
		end
	end
	local function flips(chip, pin)
		local n = 0
		for _, e in chip.edges[pin] or {} do if e.t > 0 then n += 1 end end
		return n
	end
	local function hold(chip, seconds)
		chip:setButton(true) play(chip, seconds) chip:setButton(false) play(chip, seconds)
	end
	local function describe(v) local o = {} for k, x in v do table.insert(o, k .. "=" .. tostring(x)) end return table.concat(o, " ") end
	-- what "working" means for each job, measured on the chip
	local works = {
		["blink1"] = function(chip) play(chip, 4.2) return flips(chip, "PA0") >= 8 and flips(chip, "PA0") <= 9 end,
		["blink2"] = function(chip) play(chip, 2.05) local n = flips(chip, "PB27") return n >= 20 and n <= 21 end,
		["button1"] = function(chip)
			local good = true
			play(chip, 0.5, function(_, on) if (on.PB26 or 0) > 0 then good = false end end)
			chip:setButton(true) play(chip, 0.1) play(chip, 0.4, function(_, on) if (on.PB26 or 0) < 1 then good = false end end)
			chip:setButton(false) play(chip, 0.1) play(chip, 0.4, function(_, on) if (on.PB26 or 0) > 0 then good = false end end)
			return good
		end,
		["button2"] = function(chip) play(chip, 0.2) for _ = 1, 3 do hold(chip, 0.25) end return flips(chip, "PB27") == 3 end,
		["pwm1"] = function(chip) local on play(chip, 1, function(_, o) on = o end) return chip.pwms.PB26.hz >= 1000 and math.abs(on.PB26 - 0.6) < 0.03 end,
		["pwm2"] = function(chip) local on play(chip, 1, function(_, o) on = o end) return math.abs(on.PB26 - 1) < 0.03 and math.abs(on.PB27 - 0.2) < 0.03 and on.PB22 < 0.01 end,
		["sensor1"] = function(chip) local a, b chip.light = 3000 play(chip, 0.5, function(_, o) a = o.PA0 end) chip.light = 600 play(chip, 0.5, function(_, o) b = o.PA0 end) return a == 0 and b == 1 end,
		["sensor2"] = function(chip)
			for i = 1, 650 do chip.light = ChipSim.evening(i / 60) chip:advance(1 / 60) end
			return flips(chip, "PA0") == 2
		end,
		["serial1"] = function(chip, v)
			play(chip, 2)
			local m = chip.printed[1]
			return ChipSim.decode(chip.edges.PA10, 9600, m[1] - 1e-5, m[1] + #m[3] * 10 / m[2] + 0.002) == v.text
		end,
		["boards1"] = function(chip) play(chip, 4.2) local n = flips(chip, "D13") return n >= 8 and n <= 9 end,
		["boards2"] = function(chip) local lit = 0 play(chip, 10, function(_, o) lit += (1 - o.IO8) / 600 end) return lit > 0.03 and lit < 0.07 end,
		["boards3"] = function(chip) local a, b chip.light = 3000 play(chip, 0.5, function(_, o) a = o.D13 end) chip.light = 600 play(chip, 0.5, function(_, o) b = o.D13 end) return a == 0 and b == 1 end,
		["serial2"] = function(chip) play(chip, 0.5) chip:sendTo(9600, "K") local on play(chip, 0.5, function(_, o) on = o end) return on.PB27 == 1 end,
	}
	t.test("sunset is fair whenever it starts", function()
		local job = Lessons[4].jobs[2]
		for start = 0, 3, 0.21 do
			for _, v in combos(job) do
				local chip = ChipSim.new(job.run(v))
				play(chip, start)
				local before = flips(chip, "PA0")
				for i = 1, 650 do chip.light = ChipSim.evening(i / 60) chip:advance(1 / 60) end
				local n = flips(chip, "PA0") - before
				if (n == 2) ~= (job.check(v)) then error(`{describe(v)} start {start}: {n} flips`) end
			end
		end
	end)
	for _, lesson in Lessons do
		for j, job in lesson.jobs do
			t.test(`{lesson.id} job {j}: every answer behaves as the lesson says`, function()
				local right = 0
				for _, v in combos(job) do
					local ok, title, why = job.check(v)
					local really = works[lesson.id .. j](ChipSim.new(job.run(v)), v)
					if ok ~= really then error(`{describe(v)}: lesson says {ok}, chip says {really}`) end
					if not ok then expect.truthy(#title > 0 and #why > 0) end
					if ok then right += 1 end
				end
				expect.truthy(right >= 1)
			end)
			t.test(`{lesson.id} job {j}: every box has choices, help and a place in the code`, function()
				local code = table.concat(job.code, "\n")
				for _, k in job.order do
					expect.truthy(job.slots[k] and job.help[k])
					expect.truthy(code:find("[" .. k .. "]", 1, true))
				end
				for name in code:gmatch("%[(%a+)%]") do expect.truthy(table.find(job.order, name)) end
				expect.truthy(#job.real({}) > 4)
			end)
		end
	end
end
