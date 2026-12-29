--!strict
-- Every lesson in the game: the words, the code on screen, the answers and what each program does.
-- Change words here without touching the rest.
--
-- code   = what is on the monitor. A tab is one step in. [name] is a yellow box.
-- slots  = what can go in each box, in the order they are filled in.
-- run    = the same program for the pretend chip.
-- scope  = what the oscilloscope shows: pins, seconds per square, and what makes it start drawing.
-- test   = what the player does on the bench before the result: watch, press, cover, evening, serial, launch
-- check  = right or wrong, and why. Returns ok, title, explanation.
-- real   = the program as it looks for a real chip.
local ChipSim = require(script.Parent.ChipSim)
local Pins = ChipSim.Pins

local function gpio(pin: string): string
	return `GPIO{pin:sub(2, 2)}, DL_GPIO_PIN_{pin:sub(3)}`
end
local START = { '#include "ti_msp_dl_config.h"', "int main(void)", "{", "\tSYSCFG_DL_init();" }
local function real(lines: { string }): { string }
	local out = table.clone(START)
	for _, l in lines do
		table.insert(out, "\t" .. l)
	end
	table.insert(out, "}")
	return out
end

-- LESSON 1 ------------------------------------------------------------------------
local function blinkCheck(goal: { pin: string, ms: number })
	return function(v: any): (boolean, string, string)
		if v.setup ~= v.toggle then
			return false, "Nothing blinks", `You set up {v.setup}, but the loop flips {v.toggle}. A pin has to be set as an output before the chip can switch it. Use the same pin in both places.`
		end
		if Pins[v.toggle].kind == "button" then
			return false, "Nothing blinks", `{v.toggle} goes to {Pins[v.toggle].name}, not a light. Look at the white writing on the board, next to the light you want.`
		end
		if v.toggle ~= goal.pin then
			return false, "It runs, but it's the wrong light", `Your code works! But {v.toggle} is {Pins[v.toggle].name}. This job needs {Pins[goal.pin].name}.`
		end
		if v.ms == goal.ms then
			return true, "It works!", ""
		end
		if v.ms < 20 then
			return false, "It looks stuck on", `It is blinking, but {v.ms} ms is too fast for your eyes, so you see a dim, steady light. The oscilloscope can still see it. Try a longer wait.`
		end
		return false, if v.ms > goal.ms then "Too slow" else "Too fast", `The light flips every {v.ms} ms. There are 1000 ms in one second. This job needs a {if v.ms > goal.ms then "shorter" else "longer"} wait.`
	end
end
local BLINK = {
	file = "blink.c",
	code = {
		"int main(void)",
		"{",
		"\tboard_init();  // wake the chip up",
		"\tpin_output([setup]);  // control this pin",
		"\twhile (1)  // repeat forever",
		"\t{",
		"\t\tpin_toggle([toggle]);  // flip it on or off",
		"\t\tdelay_ms([ms]);  // wait",
		"\t}",
		"}",
	},
	order = { "setup", "toggle", "ms" },
	slots = { setup = { "PA0", "PA18", "PB26", "PB27" }, toggle = { "PA0", "PA18", "PB26", "PB27" }, ms = { 10, 100, 500, 5000 } },
	help = {
		setup = "Which pin should be an output? LED1 is on PA0. The RGB light uses PB26 for red and PB27 for green.",
		toggle = "Which pin should flip on and off? A pin only works if you set it up first.",
		ms = "How long to wait, in milliseconds. 1000 ms is one second.",
	},
	run = function(v: any)
		return function(chip: any)
			chip:output(v.setup)
			while true do
				chip:toggle(v.toggle)
				chip:wait(v.ms)
			end
		end
	end,
	real = function(v: any)
		return real({ "while (1) {", `\tDL_GPIO_togglePins({gpio(v.toggle or "PA0")});`, `\tdelay_cycles({(v.ms or 500) * 32000});`, "}" })
	end,
	realNote = "This is the same program for a real chip. A setup file makes the pin an output. The wait is counted in clock ticks: 32,000 ticks is 1 ms on a chip running at 32 MHz.",
	test = "watch",
}
local function with(base: any, extra: any): any
	local out = table.clone(base)
	for k, v in extra do
		out[k] = v
	end
	return out
end

local Lesson1 = {
	id = "blink", title = "Blink", about = "Make a light flash. It's the first program engineers run on every new board.",
	skills = { "Outputs", "Loops", "Timing" },
	intro = {
		title = "Your first job",
		body = "RoSpace Station needs a docking light, so arriving ships can find the door. After that, a robot factory needs you too. You'll build both with this little computer, called a development board. First, let's get to know it.",
	},
	-- The tour. part = the piece the dot sits on. zoom = how close the camera goes.
	tour = {
		{ part = "Chip", label = "Main chip", zoom = 0.5, title = "The microcontroller", body = "This is the brain: a tiny computer in one chip. It can do up to 80 million steps every second, and it remembers your program even with the power off." },
		{ part = "Usb", label = "USB port", zoom = 0.55, title = "USB port", body = "One cable does two jobs. It gives the board power, and it carries your code from the computer." },
		{ part = "DebugChip", label = "Debug chip", zoom = 0.5, title = "Debug probe", body = "A helper chip. It takes your code from the USB cable and writes it into the main chip. It can also pause your code so you can find mistakes." },
		{ part = "Jumper_SWDIO", label = "Jumpers", zoom = 0.5, title = "Jumpers", body = "Little caps that join two pins, like a bridge. These connect the helper chip to the main chip. Pull one off and that connection is cut." },
		{ part = "Led1", label = "LED1", nudge = Vector3.new(0.02, 0, 0), zoom = 0.24, title = "LED1", body = "A small red light. Look at the whole board and you'll see PA0 printed above it. That means it is wired to pin PA0 of the chip. Remember that name!" },
		{ part = "LedRgb", label = "RGB", left = true, nudge = Vector3.new(-0.02, 0, 0), zoom = 0.24, title = "RGB light", body = "Three lights in one: red is pin PB26, green is PB27 and blue is PB22. Mix them to make other colours." },
		{ part = "ButtonS2", label = "Buttons", zoom = 0.4, title = "Buttons S1 and S2", body = "They sit on the side edges, S1 on the left and S2 on the right. Your code can check if they are pressed. A button is an input: it tells the chip something. A light is an output: the chip controls it." },
		{ part = "Headers", offset = Vector3.new(0.2145, 0.04, 0), label = "Pins", zoom = 0.6, title = "Header pins", body = "Each pin joins to one leg of the chip, or to power. This is where you connect wires for motors, sensors and screens. The name of each one is printed beside it." },
	},
	plug = {
		title = "Give it power",
		body = "Tap the USB cable to plug it in. Watch for the green PWR light.",
		done = "The green light means the board has power. Now the computer can talk to it.",
	},
	jobs = {
		with(BLINK, {
			name = "RoSpace Station: docking light",
			brief = "A ship is on its way! Make LED1 flip every half second to test the docking light. Tap each yellow box and pick what goes in it.",
			check = blinkCheck({ pin = "PA0", ms = 500 }),
			lamp = "PA0",
			scope = { ch = { { "PA0", "LED1" } }, div = 0.5 },
			watch = "The oscilloscope draws your pin over time. Up is on, down is off.",
			visit = "station", visitTitle = "Your code is running the docking light",
			winTitle = "The ship can see the door!",
			win = "That's a real embedded program: set up a pin, then flip it and wait, forever. The crew says thanks. One more job, and this time you're on your own.",
		}),
		with(BLINK, {
			name = "Volt Robotics: warning light",
			keep = true,
			brief = "A factory robot needs a fast green light that tells people it is moving. Flip the green light every tenth of a second. Change your code.",
			check = blinkCheck({ pin = "PB27", ms = 100 }),
			lamp = "PB27",
			scope = { ch = { { "PB27", "GREEN" } }, div = 0.1 },
			watch = "One square on the oscilloscope is now a tenth of a second.",
			visit = "robot", visitTitle = "Your code is running the robot's light",
			winTitle = "The robot is safe to walk past",
			win = "You changed a program by yourself! You now know outputs, pins, loops and delays. Engineers call this first program \"Blink\".",
		}),
	},
}

-- LESSON 2 ------------------------------------------------------------------------
local Lesson2 = {
	id = "button", title = "Buttons", about = "Read a real button, and find out why one press can count as five.",
	skills = { "Inputs", "Pull-ups", "Debouncing" },
	intro = { title = "Now the chip listens", body = "So far your chip only talked. This time it has to notice the world. Volt Robotics wants a stop button on their robot arm, and it has to work every single time." },
	teach = {
		{ part = "ButtonS2", zoom = 0.4, title = "Button S2", body = "S2 is wired to pin PB21. When you press it, it joins that pin to ground, which is 0 volts. So a press reads as 0. Yes, it feels backwards. A lot of real buttons work this way." },
		{ part = "Chip", zoom = 0.5, title = "The pull-up", body = "But what does the pin read when nobody presses? Nothing is connected, so it drifts around at random. Engineers say it floats. A pull-up is a tiny resistor inside the chip that gently holds the pin at 1 until the button pulls it down." },
	},
	jobs = {
		{
			name = "Volt Robotics: stop button", file = "stop.c",
			brief = "Make the red light come on while S2 is held down. The robot arm is wired to that light: when it's on, the arm must freeze.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tpin_input(PB21, [pull]);  // button S2",
				"\tpin_output(PB26);  // red light",
				"\twhile (1)",
				"\t{",
				"\t\tif (pin_read(PB21) == [level])  // pressed?",
				"\t\t\tpin_write([lamp], 1);  // on",
				"\t\telse",
				"\t\t\tpin_write([lamp], 0);  // off",
				"\t}",
				"}",
			},
			order = { "pull", "level", "lamp" },
			slots = { pull = { "PULL_UP", "PULL_DOWN", "NO_PULL" }, level = { 0, 1 }, lamp = { "PB26", "PB27", "PA18" } },
			help = {
				pull = "S2 joins the pin to ground. What should hold the pin when nobody is pressing it?",
				level = "What does the pin read while S2 is pressed? Remember, the button joins it to ground.",
				lamp = "The stop light is red. Which pin did the code set up as an output?",
			},
			run = function(v: any)
				return function(chip: any)
					chip:input("PB21", v.pull)
					chip:output("PB26")
					while true do
						chip:write(v.lamp, chip:read("PB21") == v.level)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.pull == "NO_PULL" then
					return false, "It flickers by itself", "With nothing holding the pin, it floats. It picks up noise from the air and reads 0 or 1 at random. A stop button like that is dangerous. Give the pin something that holds it at 1."
				elseif v.pull == "PULL_DOWN" then
					return false, "The button does nothing", "A pull-down holds the pin at 0. But S2 also pulls it to 0, so pressing changes nothing. This button needs a pull that holds the pin the other way."
				elseif v.lamp ~= "PB26" then
					return false, "No red light", `{v.lamp} is {Pins[v.lamp].name}. The code only set up PB26 as an output, and that is the red light.`
				elseif v.level == 1 then
					return false, "It's upside down", "The light is on when nobody presses, and goes off when you do. S2 joins the pin to ground, so pressed means 0."
				end
				return true, "It works!", ""
			end,
			real = function(v: any)
				local lamp = v.lamp or "PB26"
				return real({ "while (1) {", `\tif (DL_GPIO_readPins(GPIOB, DL_GPIO_PIN_21) == 0)`, `\t\tDL_GPIO_setPins({gpio(lamp)});`, "\telse", `\t\tDL_GPIO_clearPins({gpio(lamp)});`, "}" })
			end,
			realNote = "The pull-up is switched on in the setup file. A stop button on a real machine also cuts the power with its own wiring, because code can have bugs.",
			lamp = "PB26", test = "press", presses = 2,
			scope = { ch = { { "PB21", "S2" }, { "PB26", "RED" } }, div = 0.5 },
			watch = "Hold S2 and let go, twice. Watch both lines.",
			visit = "stop", visitTitle = "Hold S2 to stop the robot arm",
			winTitle = "The robot stops for you",
			win = "Your chip checks that pin about two thousand times a second here, so it reacts faster than you can blink. Checking over and over in a loop is called polling.",
		},
		{
			name = "RoSpace: one press, one flip", file = "switch.c",
			brief = "The station wants a light switch: press once for on, press again for off. But the astronauts say it goes crazy. Metal bounces when it hits metal, so one press looks like many. Fix it.",
			code = {
				"while (1)",
				"{",
				"\tif (pin_read(PB21) == 0)  // pressed",
				"\t{",
				"\t\tpin_toggle(PB27);  // green on or off",
				"\t\tdelay_ms([settle]);  // let the metal settle",
				"\t\twhile (pin_read(PB21) == [hold])",
				"\t\t{ }  // stay here until S2 is let go",
				"\t\tdelay_ms([settle]);",
				"\t}",
				"}",
			},
			order = { "settle", "hold" },
			slots = { settle = { 0, 1, 20, 2000 }, hold = { 0, 1 } },
			help = {
				settle = "The bouncing lasts about 6 ms. Wait long enough for it to stop, but not so long that you miss the next press.",
				hold = "What does the pin read while a finger is still on S2?",
			},
			run = function(v: any)
				return function(chip: any)
					chip:input("PB21", "PULL_UP")
					chip:output("PB27")
					while true do
						if chip:read("PB21") == 0 then
							chip:toggle("PB27")
							chip:wait(v.settle)
							while chip:read("PB21") == v.hold do
							end
							chip:wait(v.settle)
						end
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.hold == 1 then
					return false, "It flips over and over", "Your code doesn't wait for the finger to leave. While S2 is held the pin reads 0, so that is what the waiting loop has to look for."
				elseif v.settle < 6 then
					return false, "One press, many flips", `The metal bounces for about 6 ms, and {v.settle} ms isn't long enough. Your code saw the bounces as new presses. Wait a little longer.`
				elseif v.settle > 200 then
					return false, "It misses presses", "After each press your chip sleeps for two whole seconds, twice. Press again in that time and nothing happens. Pick something longer than the bounce but too short to notice."
				end
				return true, "It works!", ""
			end,
			real = function(v: any)
				return real({ "while (1) {", "\tif (DL_GPIO_readPins(GPIOB, DL_GPIO_PIN_21) == 0) {", "\t\tDL_GPIO_togglePins(GPIOB, DL_GPIO_PIN_27);", `\t\tdelay_cycles({(v.settle or 20) * 32000});`, "\t\twhile (DL_GPIO_readPins(GPIOB, DL_GPIO_PIN_21) == 0);", `\t\tdelay_cycles({(v.settle or 20) * 32000});`, "\t}", "}" })
			end,
			realNote = "This trick is called debouncing. Every keyboard, game controller and doorbell does it.",
			lamp = "PB27", test = "press", presses = 3, count = true,
			scope = { ch = { { "PB21", "S2" }, { "PB27", "GREEN" } }, div = 0.001, trigger = { "PB21", 0 } },
			watch = "Press S2 three times. One square is 1 ms, so you can see the metal bounce.",
			winTitle = "Three presses, three flips",
			win = "You just fixed a bug that has fooled engineers for as long as buttons have existed. And you saw it with your own eyes on the oscilloscope.",
		},
	},
}

-- LESSON 3 ------------------------------------------------------------------------
local MIX: { [string]: string } = {
	["100,100,100"] = "white", ["100,0,0"] = "red", ["0,100,0"] = "green", ["0,0,100"] = "blue",
	["100,100,0"] = "yellow", ["100,0,100"] = "pink", ["0,100,100"] = "light blue", ["0,0,0"] = "nothing at all",
}
local Lesson3 = {
	id = "pwm", title = "Power control", about = "Set the speed of a motor and mix any colour with a pin that can only be on or off.",
	skills = { "Timers", "PWM", "Duty cycle" },
	intro = { title = "Half on isn't a thing", body = "A pin can be on or off. Nothing in between. So how does a drone run its motors at 60% power? By switching so fast that the motor only feels the average." },
	teach = {
		{ part = "Chip", zoom = 0.5, title = "The timer", body = "Inside the chip is a timer, a counter that never gets tired. It can switch a pin on and off by itself while your code does something else. This is called PWM, pulse-width modulation." },
		{ part = "LedRgb", zoom = 0.3, title = "Duty cycle", body = "Duty is how much of the time the pin is on. 25% means on for a quarter of the time. Same voltage, same pin, but the light looks dimmer and a motor turns slower." },
	},
	jobs = {
		{
			name = "Sky Drones: motor power", file = "motor.c",
			brief = "This drone floats in place at 60% power. The motor also needs smooth power, so switch it at least 1000 times a second. The red light shows you what the motor gets.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tpwm_speed([hz]);  // switches per second",
				"\tpwm_start(PB26, [duty]);  // % of time on",
				"\twhile (1)",
				"\t{",
				"\t\t// nothing to do: the timer works alone",
				"\t}",
				"}",
			},
			order = { "hz", "duty" },
			slots = { hz = { 2, 10, 1000 }, duty = { 10, 30, 60, 100 } },
			help = {
				hz = "How many times a second should it switch? Too slow and the motor shakes with every pulse. Hz means times per second.",
				duty = "How much of the time is the pin on? 100 is full power and the drone would shoot up. The job says how much it needs.",
			},
			run = function(v: any)
				return function(chip: any)
					chip:pwm("PB26", v.hz, v.duty)
					while true do
						chip:wait(1000)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.hz < 1000 then
					return false, "The motor shakes", `{v.hz} times a second is so slow you can see it. The motor gets kicked again and again instead of turning smoothly. Switch much faster.`
				elseif v.duty < 60 then
					return false, "The drone sinks", `The pin is only on {v.duty}% of the time. That isn't enough to hold the drone up.`
				elseif v.duty > 60 then
					return false, "The drone shoots up", "100% means the pin never switches off, so the motor runs at full power. Hovering needs less."
				end
				return true, "It works!", ""
			end,
			real = function(_v: any)
				return real({ "DL_TimerG_startCounter(PWM_0_INST);", "while (1) {", "\t__WFI();  // sleep, the timer keeps going", "}" })
			end,
			realNote = "On a real chip you choose the speed and the duty in the setup file, then start the timer. The motor gets its power from a driver circuit, because a pin alone is far too weak.",
			lamp = "PB26", test = "watch",
			scope = { ch = { { "PB26", "MOTOR" } }, div = 0.0005, trigger = { "PB26", 1 }, measure = true },
			watch = "One square is half a millisecond. Look at how much of the time the line is up.",
			visit = "drone", visitTitle = "Your PWM is holding the drone up",
			winTitle = "It floats",
			win = "Real drones change this number hundreds of times a second, a little different for each motor. That's all steering is.",
		},
		{
			name = "RoSpace: orange means wait", file = "colour.c",
			brief = "The station door is busy, so the docking lights should turn orange. Orange is lots of red, a little green and no blue. Mix it.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tpwm_speed(1000);",
				"\tpwm_start(PB26, [r]);  // red",
				"\tpwm_start(PB27, [g]);  // green",
				"\tpwm_start(PB22, [b]);  // blue",
				"\twhile (1) { }",
				"}",
			},
			order = { "r", "g", "b" },
			slots = { r = { 0, 20, 100 }, g = { 0, 20, 100 }, b = { 0, 20, 100 } },
			help = {
				r = "How much red? This is the percent of the time the red light is on.",
				g = "How much green? Red and green together make yellow. Less green pushes it towards orange.",
				b = "How much blue? Blue would make it pink or white.",
			},
			run = function(v: any)
				return function(chip: any)
					chip:pwm("PB26", 1000, v.r)
					chip:pwm("PB27", 1000, v.g)
					chip:pwm("PB22", 1000, v.b)
					while true do
						chip:wait(1000)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.r == 100 and v.g == 20 and v.b == 0 then
					return true, "That's orange!", ""
				end
				local made = MIX[`{v.r},{v.g},{v.b}`]
				local tip = if v.b > 0 then "Orange has no blue in it." elseif v.r < 100 then "Orange needs a lot more red." elseif v.g == 0 then "Add a little green." else "That's too much green for orange."
				return false, "Not orange yet", (if made then `You mixed {made}. ` else "") .. tip
			end,
			real = function(_v: any)
				return real({ "DL_TimerA_startCounter(PWM_RGB_INST);", "while (1) {", "\t__WFI();", "}" })
			end,
			realNote = "One timer can drive several pins, each with its own duty. Your phone and TV mix every colour from red, green and blue in the same way.",
			lamp = "PB26", test = "watch", colour = true,
			scope = { ch = { { "PB26", "RED" }, { "PB27", "GREEN" } }, div = 0.0005, trigger = { "PB26", 1 } },
			watch = "Two pins, same speed, different duty.",
			visit = "orange", visitTitle = "Your colour is on the docking lights",
			winTitle = "Message received",
			win = "With just on and off you made 60% power and a brand new colour. PWM is one of the most used tricks in all of electronics.",
		},
	},
}

-- LESSON 4 ------------------------------------------------------------------------
local Lesson4 = {
	id = "sensor", title = "Sensors", about = "Measure light with a real sensor and build headlights that think for themselves.",
	skills = { "ADC", "Thresholds", "Hysteresis" },
	intro = { title = "The world isn't on or off", body = "Light, heat and sound change smoothly. To use them, the chip has to measure. A car company wants headlights that switch on by themselves in a tunnel." },
	teach = {
		{ part = "LightSensor", zoom = 0.3, title = "The light sensor", body = "More light makes a higher voltage on pin PA22. It never sits perfectly still. There is always a bit of wobble, and engineers call that noise." },
		{ part = "Chip", zoom = 0.5, title = "The ADC", body = "This part of the chip turns a voltage into a number, from 0 to 4095. ADC stands for analog-to-digital converter. 0 volts gives 0, and 3.3 volts gives 4095." },
	},
	jobs = {
		{
			name = "Nova Cars: tunnel headlights", file = "lights.c",
			brief = "In daylight the sensor reads about 3000. In a tunnel it reads about 600. Turn LED1 on when it gets dark. Pick a limit safely between the two.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tadc_init(PA22);  // light sensor",
				"\tpin_output(PA0);  // headlights",
				"\twhile (1)",
				"\t{",
				"\t\tint light = adc_read(PA22);  // 0 to 4095",
				"\t\tif (light [cmp] [limit])",
				"\t\t\tpin_write(PA0, 1);",
				"\t\telse",
				"\t\t\tpin_write(PA0, 0);",
				"\t}",
				"}",
			},
			order = { "cmp", "limit" },
			slots = { cmp = { "<", ">" }, limit = { 100, 1800, 4000 } },
			help = {
				cmp = "The lights go on when it's dark. Is the number small or big when it's dark?  < means smaller than, > means bigger than.",
				limit = "Daylight is about 3000 and the tunnel is about 600. The limit has to sit between them.",
			},
			run = function(v: any)
				return function(chip: any)
					chip:output("PA0")
					while true do
						local light = chip:adc()
						chip:write("PA0", if v.cmp == "<" then light < v.limit else light > v.limit)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.limit == 100 then
					return false, "Nothing changes", "Even in the tunnel the sensor reads about 600. It never gets down to 100, so your code never sees a difference."
				elseif v.limit == 4000 then
					return false, "Nothing changes", "Even bright daylight only reads about 3000. A limit of 4000 is above everything, so your code never sees a difference."
				elseif v.cmp == ">" then
					return false, "Headlights at noon", "Your lights are on in the sun and off in the tunnel. A dark place gives a small number, so check for smaller than."
				end
				return true, "It works!", ""
			end,
			real = function(v: any)
				return real({ "while (1) {", "\tDL_ADC12_startConversion(ADC12_0_INST);", "\tdelay_cycles(1000);  // let it measure", "\tint light = DL_ADC12_getMemResult(", "\t\tADC12_0_INST, DL_ADC12_MEM_IDX_0);", `\tif (light < {v.limit or 1800}) DL_GPIO_setPins(LED_PORT, LED_PIN);`, "\telse DL_GPIO_clearPins(LED_PORT, LED_PIN);", "\tDL_ADC12_enableConversions(ADC12_0_INST);", "}" })
			end,
			realNote = "Real code usually waits for a signal that the measurement is done instead of guessing a delay. The light sensor's signal is tiny, so an amplifier inside the chip makes it bigger first.",
			lamp = "PA0", test = "cover", presses = 1,
			scope = { ch = { { "ADC", "SENSOR" }, { "PA0", "LED1" } }, div = 0.5, lines = { "limit" } },
			watch = "Cover the sensor to make it dark, then let go.",
			visit = "car", visitTitle = "Your code is switching the headlights",
			winTitle = "Lights on, right on time",
			win = "The number your code compares with is called a threshold. Phones, street lamps and automatic doors all have one.",
		},
		{
			name = "Nova Cars: stop the flicker", file = "lights2.c",
			brief = "A customer says the lights flicker at sunset. The sensor wobbles around 1800, right at the limit. Use two limits with a gap: one to switch on, a higher one to switch off.",
			code = {
				"while (1)",
				"{",
				"\tint light = adc_read(PA22);",
				"\tif (light < [low])  // properly dark",
				"\t\tpin_write(PA0, 1);",
				"\tif (light > [high])  // properly bright",
				"\t\tpin_write(PA0, 0);",
				"\t// in between: leave it alone",
				"}",
			},
			order = { "low", "high" },
			slots = { low = { 1500, 1800, 2100 }, high = { 1500, 1800, 2100 } },
			help = {
				low = "Below this number the lights go on. The wobble is about 100 up and down.",
				high = "Above this number the lights go off. Leave a gap that is bigger than the wobble.",
			},
			run = function(v: any)
				return function(chip: any)
					chip:output("PA0")
					while true do
						local light = chip:adc()
						if light < v.low then
							chip:write("PA0", true)
						end
						if light > v.high then
							chip:write("PA0", false)
						end
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.high < v.low then
					return false, "The limits are swapped", `Between {v.high} and {v.low} your code says on and off at the same time. The limit for switching off has to be the higher one.`
				elseif v.high == v.low then
					return false, "It still flickers", "Both limits are the same, so there is no gap. Every little wobble crosses the line and flips the lights."
				end
				return true, "No more flicker!", ""
			end,
			real = function(v: any)
				return real({ "while (1) {", "\tint light = read_light_sensor();", `\tif (light < {v.low or 1500})`, "\t\tDL_GPIO_setPins(LED_PORT, LED_PIN);", `\tif (light > {v.high or 2100})`, "\t\tDL_GPIO_clearPins(LED_PORT, LED_PIN);", "}" })
			end,
			realNote = "The gap has a name: hysteresis. The heating in a house uses it too, or it would switch on and off all day. read_light_sensor() is a small function you write yourself with the ADC code from the last job.",
			lamp = "PA0", test = "evening", count = true,
			scope = { ch = { { "ADC", "SENSOR" }, { "PA0", "LED1" } }, div = 1, lines = { "low", "high" } },
			watch = "One whole night in ten seconds. The lights should flip twice: on at dusk, off at dawn.",
			winTitle = "A quiet night",
			win = "Two flips in a whole night, no flicker. You built hysteresis, and that word will impress people at a job interview.",
		},
	},
}

-- LESSON 5 ------------------------------------------------------------------------
local Lesson5 = {
	id = "serial", title = "Serial", about = "Make two machines talk over one wire. Then read a secret letter straight off the signal.",
	skills = { "UART", "Baud rate", "Binary" },
	intro = { title = "Machines that talk", body = "There's a rocket on the pad and it's waiting for your computer. They talk over a single wire, one bit at a time. It's called UART, and it's in almost everything." },
	teach = {
		{ part = "DebugChip", zoom = 0.5, title = "One wire, one bit at a time", body = "The wire rests high. To send a letter, the chip pulls it low for one beat, which means \"listen now\". Then it sends eight bits, and goes high again to finish." },
		{ part = "Chip", zoom = 0.5, title = "Same speed, or nonsense", body = "There is no clock on the wire, so both sides must agree how long one beat lasts. That's the baud rate. 9600 baud means 9600 beats per second. If one side is wrong, it reads the bits in the wrong places." },
	},
	jobs = {
		{
			name = "Mission control: first contact", file = "hello.c",
			brief = "Mission control's computer listens at 9600 baud. Send it a message every second. If the speeds don't match, you'll see what nonsense looks like.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tuart_init([baud]);  // bits per second",
				"\twhile (1)",
				"\t{",
				"\t\tuart_print([text]);",
				"\t\tdelay_ms(1000);",
				"\t}",
				"}",
			},
			order = { "baud", "text" },
			slots = { baud = { 4800, 9600, 19200, 115200 }, text = { "HELLO", "GO ROCKET", "ALL GOOD" } },
			quote = { text = '"' },
			help = {
				baud = "Both sides have to use the same speed. What does mission control listen at?",
				text = "Say anything you like. They're all fine.",
			},
			run = function(v: any)
				return function(chip: any)
					chip:wait(300)
					while true do
						chip:print(v.baud, v.text)
						chip:wait(1000)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.baud ~= 9600 then
					return false, "Mission control reads nonsense", `You send at {v.baud} baud and they listen at 9600. They look at the wire at the wrong moments, so every letter comes out wrong. This happens to every engineer at least once.`
				end
				return true, "They can read you!", ""
			end,
			real = function(v: any)
				return real({ `const char text[] = "{v.text or "HELLO"}\\r\\n";`, "while (1) {", "\tfor (int i = 0; text[i] != 0; i++)", "\t\tDL_UART_Main_transmitDataBlocking(", "\t\t\tUART_0_INST, text[i]);", "\tdelay_cycles(32000000);  // one second", "}" })
			end,
			realNote = "Engineers print messages like this all day long. It's the easiest way to see what a chip is thinking, because it has no screen. The two extra characters at the end start a new line.",
			test = "serial",
			scope = { ch = { { "PA10", "TX WIRE" } }, div = 0.0002, trigger = { "PA10", 0 } },
			watch = "The oscilloscope shows the first letter on the wire. Below it is what mission control reads.",
			winTitle = "Contact!",
			win = "Your chip can talk now. GPS receivers, Bluetooth modules and satellites use the same simple wire.",
		},
		{
			name = "Launch: read the signal", file = "launch.c",
			brief = "The rocket sends one letter when it's ready. Only you saw the signal, so your code needs to know which letter to wait for.",
			look = "The rocket is sending one letter. The scope wrote the bits under the wave for you. The smallest bit comes first, so read them from right to left and write them down!",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tuart_init(9600);",
				"\tpin_output(PB27);  // launch signal",
				"\twhile (1)",
				"\t{",
				"\t\tchar c = uart_read();  // wait for a letter",
				"\t\tif (c == [letter])",
				"\t\t\tpin_write(PB27, 1);  // go!",
				"\t}",
				"}",
			},
			order = { "letter" },
			slots = { letter = { "C", "K", "R", "S" } },
			quote = { letter = "'" },
			help = {
				letter = "Read the bits from right to left, then find them here:\nC = 0100 0011\nK = 0100 1011\nR = 0101 0010\nS = 0101 0011",
			},
			send = "K",
			run = function(v: any)
				return function(chip: any)
					chip:output("PB27")
					while true do
						if chip:receive(9600) == v.letter then
							chip:write("PB27", true)
						end
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.letter ~= "K" then
					return false, "The rocket is still waiting", `Your code waits for {v.letter}, but that letter never comes. Look at the bits again. The first one on the left is the smallest, so read from right to left.`
				end
				return true, "That's the one!", ""
			end,
			real = function(v: any)
				return real({ "while (1) {", "\tuint8_t c = DL_UART_Main_receiveDataBlocking(", "\t\tUART_0_INST);", `\tif (c == '{v.letter or "K"}')`, "\t\tDL_GPIO_setPins(GPIOB, DL_GPIO_PIN_27);", "}" })
			end,
			realNote = "Every letter has a number. K is 75, and 75 in binary is 0100 1011. The list is called ASCII and it's from the 1960s. Your keyboard still uses it.",
			lamp = "PB27", test = "launch",
			scope = { ch = { { "PA11", "RX WIRE" }, { "PB27", "GREEN" } }, div = 0.0002, trigger = { "PA11", 0 }, bits = 9600 },
			watch = "The rocket sends its letter again. Will your code know it?",
			visit = "launch", visitTitle = "Your code gave the launch signal",
			winTitle = "Lift-off!",
			win = "You read a letter straight off a wire, bit by bit. Engineers do exactly this when two chips refuse to talk to each other.",
		},
	},
}

-- LESSON 6 ------------------------------------------------------------------------
-- board = which board is plugged in for a job. Without it, it's the VoltPad.
local Lesson6 = {
	id = "boards", title = "New boards", about = "Move your code to two other boards. Same ideas, different pins and a few surprises.",
	skills = { "Porting", "Pin maps", "Active low" },
	intro = { title = "Two new boards", body = "Engineers don't use one board forever. Some jobs need a cheap one, some need Wi-Fi. Moving a program to a new board is called porting, and today you'll do it twice." },
	teach = {
		{ part = "ClassicChip", zoom = 0.75, title = "Volt Classic", body = "A simple 8-bit board, the kind many people learn on. It runs at 16 MHz and 5 volts. Your VoltPad does 80 MHz, but a blinking light doesn't need speed." },
		{ part = "AirChip", zoom = 0.6, title = "Volt Air", body = "About as long as your thumb, with Wi-Fi and Bluetooth inside. The gold zigzag at the bottom is the antenna. It has 32 bits, runs at 160 MHz and uses 3.3 volts." },
	},
	jobs = {
		{
			board = "classic",
			name = "Volt Classic: hello again", file = "classic.c",
			brief = "Make the Classic's light flip every half second, like your first job. But the pins have other names here. Find the light on the board: its pin is printed next to it.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tpin_output([pin]);  // the light",
				"\twhile (1)",
				"\t{",
				"\t\tpin_toggle([pin]);",
				"\t\tdelay_ms([ms]);",
				"\t}",
				"}",
			},
			order = { "pin", "ms" },
			slots = { pin = { "PA0", "D7", "D13" }, ms = { 100, 500 } },
			help = {
				pin = "The light on the Classic has D13 printed next to it. Pin names change from board to board.",
				ms = "Milliseconds are the same everywhere. How long is half a second?",
			},
			run = function(v: any)
				return function(chip: any)
					chip:output(v.pin)
					while true do
						chip:toggle(v.pin)
						chip:wait(v.ms)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.pin == "PA0" then
					return false, "There is no PA0 here", "That was the light on your VoltPad. This board has never heard of it. On a real computer you'd get an error before the code even runs."
				elseif v.pin == "D7" then
					return false, "Nothing blinks", "D7 is a real pin and it is switching right now, but nothing is connected to it. Look for the light and read what's printed next to it."
				elseif v.ms ~= 500 then
					return false, "Too fast", "The light flips every tenth of a second. This job needs half a second, and there are 1000 ms in one second."
				end
				return true, "It works!", ""
			end,
			real = function(v: any)
				return { "#include <avr/io.h>", "#include <util/delay.h>", "int main(void)", "{", "\tDDRB |= (1 << PB5);  // D13 is PB5 inside", "\twhile (1) {", "\t\tPORTB ^= (1 << PB5);", `\t\t_delay_ms({v.ms or 500});`, "\t}", "}" }
			end,
			realNote = "This is how it looks on a popular 8-bit chip. There are no friendly names, you switch single bits in the chip's registers. D13 is just the name printed on the board. The chip itself calls that pin PB5.",
			lamp = "D13", test = "watch",
			scope = { ch = { { "D13", "LIGHT" } }, div = 0.5 },
			watch = "New board, same square wave. That's the nice thing about embedded.",
			winTitle = "Your first port",
			win = "You changed one name and the program runs on a completely different chip. That's why engineers write the pin once at the top of the file.",
		},
		{
			board = "air",
			name = "Volt Air: save the battery", file = "beacon.c",
			brief = "This board runs on a tiny battery, so the light should only flash for 100 ms and then stay off for 1900 ms. Careful: on this board the light is wired the other way round.",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tpin_output(IO8);  // the light",
				"\twhile (1)",
				"\t{",
				"\t\tpin_write(IO8, [on]);  // light on",
				"\t\tdelay_ms(100);",
				"\t\tpin_write(IO8, [off]);  // light off",
				"\t\tdelay_ms(1900);",
				"\t}",
				"}",
			},
			order = { "on", "off" },
			slots = { on = { 0, 1 }, off = { 0, 1 } },
			help = {
				on = "The light sits between 3.3 volts and the pin. Electricity only flows when the pin goes down to 0 volts. This is called active low.",
				off = "The opposite of on. With 3.3 volts on both sides of the light, nothing flows.",
			},
			run = function(v: any)
				return function(chip: any)
					chip:output("IO8")
					while true do
						chip:write("IO8", v.on == 1)
						chip:wait(100)
						chip:write("IO8", v.off == 1)
						chip:wait(1900)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.on == v.off then
					return false, "It never changes", `You write {v.on} both times, so the light stays {if v.on == 0 then "on" else "off"}. On and off have to be different.`
				elseif v.on == 1 then
					return false, "Inside out", "The light is on nearly all the time and only blinks off for a moment. It's wired to 3.3 volts, so a 1 turns it off. Swap your two numbers."
				end
				return true, "It works!", ""
			end,
			real = function(v: any)
				return { '#include "driver/gpio.h"', '#include "freertos/FreeRTOS.h"', '#include "freertos/task.h"', "void app_main(void)", "{", "\tgpio_set_direction(GPIO_NUM_8, GPIO_MODE_OUTPUT);", "\twhile (1) {", `\t\tgpio_set_level(GPIO_NUM_8, {v.on or 0});  // on`, "\t\tvTaskDelay(pdMS_TO_TICKS(100));", `\t\tgpio_set_level(GPIO_NUM_8, {v.off or 1});  // off`, "\t\tvTaskDelay(pdMS_TO_TICKS(1900));", "\t}", "}" }
			end,
			realNote = "Many Wi-Fi chips run a small operating system called FreeRTOS. vTaskDelay doesn't just wait, it lets the Wi-Fi part work in the meantime. Many small boards really have their light wired this way.",
			lamp = "IO8", low = true, test = "watch",
			scope = { ch = { { "IO8", "LIGHT PIN" } }, div = 0.5 },
			watch = "Compare the line with the light. When the line drops, the light comes on.",
			winTitle = "Down means on",
			win = "The light is on for only 5% of the time, so it uses about 5% of the energy. That's why the light on a smoke alarm only blinks for a moment.",
		},
		{
			board = "classic",
			name = "Volt Classic: headlights again", file = "lights.c",
			brief = "Nova Cars wants your headlights on the cheaper Classic. Its ADC only counts to 1023, not 4095. On the VoltPad your limit was 1800. What is that here?",
			code = {
				"int main(void)",
				"{",
				"\tboard_init();",
				"\tadc_init(A0);  // light sensor",
				"\tpin_output(D13);  // headlights",
				"\twhile (1)",
				"\t{",
				"\t\tint light = adc_read(A0);  // 0 to 1023",
				"\t\tif (light < [limit])",
				"\t\t\tpin_write(D13, 1);",
				"\t\telse",
				"\t\t\tpin_write(D13, 0);",
				"\t}",
				"}",
			},
			order = { "limit" },
			slots = { limit = { 45, 450, 1800 } },
			help = { limit = "4096 steps became 1024 steps. That's four times fewer, so every reading is four times smaller too." },
			run = function(v: any)
				return function(chip: any)
					chip:output("D13")
					while true do
						chip:write("D13", chip:adc(10) < v.limit)
					end
				end
			end,
			check = function(v: any): (boolean, string, string)
				if v.limit == 1800 then
					return false, "Always on", "This ADC can't count past 1023, so every reading is below 1800. It's a classic porting bug: the code runs, but the old number makes no sense here."
				elseif v.limit == 45 then
					return false, "Always off", "Even the dark tunnel reads about 150 here. It never gets below 45. Divide your old limit by four."
				end
				return true, "It works!", ""
			end,
			real = function(v: any)
				return { "DDRB |= (1 << PB5);", "ADMUX = (1 << REFS0);  // pin A0, 5 V is the top", "ADCSRA = (1 << ADEN) | 7;  // switch the ADC on", "while (1) {", "\tADCSRA |= (1 << ADSC);  // start measuring", "\twhile (ADCSRA & (1 << ADSC)) { }", `\tif (ADC < {v.limit or 450}) PORTB |= (1 << PB5);`, "\telse PORTB &= ~(1 << PB5);", "}" }
			end,
			realNote = "A 10-bit ADC has 1024 steps and a 12-bit one has 4096. Good engineers write the limit as a percentage and let the code work out the number, so it fits every board.",
			lamp = "D13", test = "cover", presses = 1,
			scope = { ch = { { "ADC", "SENSOR" }, { "D13", "LIGHT" } }, div = 0.5, lines = { "limit" } },
			watch = "Cover the sensor, then let go. Compare the numbers with your old ones.",
			visit = "car", visitTitle = "Same car, cheaper board",
			winTitle = "Three boards, one engineer",
			win = "Pins, voltage and ADC steps: those are the first things to check on any new board. Now you can pick up almost any board and get going.",
		},
	},
}

return { Lesson1, Lesson2, Lesson3, Lesson4, Lesson5, Lesson6 } :: { any }
