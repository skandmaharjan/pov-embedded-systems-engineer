-- RunUnitTest: discovers and runs unit test cases under ServerStorage.UnitTest.Cases.
-- Usage: require(ServerStorage.UnitTest.RunUnitTest)(filter, timeout)
local ServerStorage = game:GetService("ServerStorage")
local function fmt(v) return if type(v) == "string" then string.format("%q", v) else tostring(v) end
local expect = {}
function expect.equal(a, b) if a ~= b then error(`expected {fmt(b)}, got {fmt(a)}`, 2) end end
function expect.truthy(v) if not v then error(`expected truthy, got {fmt(v)}`, 2) end end
function expect.falsy(v) if v then error(`expected falsy, got {fmt(v)}`, 2) end end
function expect.near(a, b, t) if type(a) ~= "number" or math.abs(a - b) > (t or 1e-6) then error(`expected {fmt(a)} within {t} of {fmt(b)}`, 2) end end
local function runOne(fn, timeout)
	local done, ok, err = false, false, nil
	local start = os.clock()
	task.spawn(function() ok, err = pcall(fn) done = true end)
	while not done and os.clock() - start < timeout do task.wait() end
	if not done then return "timeout", os.clock() - start, "too slow" end
	return if ok then "pass" else "fail", os.clock() - start, err
end
return function(filter, timeout)
	local totals = { run = 0, passed = 0, failed = 0, problems = {} }
	for _, module in ServerStorage.UnitTest.Cases:GetDescendants() do
		if module:IsA("ModuleScript") and (filter == nil or string.find(module.Name, filter, 1, true)) then
			local t = { expect = expect }
			function t.test(name, fn)
				totals.run += 1
				local status, elapsed, message = runOne(fn, timeout or 5)
				if status == "pass" then
					totals.passed += 1
					print(string.format("[PASS] %s > %s (%.3fs)", module.Name, name, elapsed))
				else
					totals.failed += 1
					table.insert(totals.problems, `{module.Name} > {name}: {message}`)
					warn(string.format("[%s] %s > %s | %s", string.upper(status), module.Name, name, tostring(message)))
				end
			end
			require(module)(t)
		end
	end
	print(string.format("[SUMMARY] %d run, %d passed, %d failed", totals.run, totals.passed, totals.failed))
	return totals
end
