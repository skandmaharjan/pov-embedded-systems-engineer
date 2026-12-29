--!strict
-- Stars and ranks. Used by the player's screen and by the server that saves them.
local Ranks = {}
export type Stars = { [string]: number }

Ranks.LESSONS = { "blink", "button", "pwm", "sensor", "serial", "boards" }
Ranks.LIST = {
	{ stars = 0, name = "Intern" },
	{ stars = 2, name = "Junior engineer" },
	{ stars = 5, name = "Engineer" },
	{ stars = 9, name = "Senior engineer" },
	{ stars = 13, name = "Lead engineer" },
	{ stars = 18, name = "Chief engineer" },
}

-- Keeps only real lessons with 1 to 3 stars, whatever comes in.
function Ranks.clean(data: any): Stars
	local out: Stars = {}
	if type(data) == "table" then
		for _, id in Ranks.LESSONS do
			local n = data[id]
			if type(n) == "number" and n == n and n >= 1 then
				out[id] = math.min(math.floor(n), 3)
			end
		end
	end
	return out
end

-- The best of two records. Stars never go down.
function Ranks.best(a: any, b: any): Stars
	local out = Ranks.clean(a)
	for id, n in Ranks.clean(b) do
		out[id] = math.max(out[id] or 0, n)
	end
	return out
end

function Ranks.total(stars: Stars): number
	local sum = 0
	for _, n in stars do
		sum += n
	end
	return sum
end

-- Returns the rank, the next rank (nil at the top) and how far along you are (0 to 1).
function Ranks.of(total: number): (string, any, number)
	local at = 1
	for i, r in Ranks.LIST do
		if total >= r.stars then
			at = i
		end
	end
	local now, next_ = Ranks.LIST[at], Ranks.LIST[at + 1]
	return now.name, next_, if next_ then (total - now.stars) / (next_.stars - now.stars) else 1
end

-- Three stars with no wrong tries, two with one or two, otherwise one.
function Ranks.starsFor(wrong: number): number
	return if wrong == 0 then 3 elseif wrong <= 2 then 2 else 1
end

return Ranks
