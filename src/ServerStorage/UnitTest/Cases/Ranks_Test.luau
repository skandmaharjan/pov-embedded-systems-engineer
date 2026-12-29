-- Stars and ranks: only sensible data gets in, and stars never go down.
return function(t)
	local Ranks = require(game:GetService("ReplicatedStorage").Lab.Ranks)
	local expect = t.expect
	t.test("nonsense becomes an empty record", function()
		for _, bad in { "x", 5, { blink = "3" }, { blink = -1 }, { blink = 0 / 0 }, { other = 3 } } do expect.equal(Ranks.total(Ranks.clean(bad)), 0) end
		expect.equal(Ranks.total(Ranks.clean(nil)), 0)
	end)
	t.test("never more than three stars", function() expect.equal(Ranks.clean({ blink = 99 }).blink, 3) end)
	t.test("the best result is kept", function()
		local b = Ranks.best({ blink = 3, pwm = 1 }, { blink = 1, pwm = 2 })
		expect.equal(b.blink, 3) expect.equal(b.pwm, 2)
	end)
	t.test("ranks go from intern to chief", function()
		expect.equal((Ranks.of(0)), "Intern")
		local name, next_, part = Ranks.of(18)
		expect.equal(name, "Chief engineer") expect.equal(next_, nil) expect.equal(part, 1)
	end)
	t.test("fewer wrong tries, more stars", function() expect.equal(Ranks.starsFor(0), 3) expect.equal(Ranks.starsFor(2), 2) expect.equal(Ranks.starsFor(9), 1) end)
end
