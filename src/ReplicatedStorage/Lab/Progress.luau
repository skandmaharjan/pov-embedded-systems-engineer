--!strict
-- The player's stars on this screen. The server keeps them for next time.
local Ranks = require(script.Parent.Ranks)
local Remotes = game:GetService("ReplicatedStorage"):WaitForChild("Remotes")

local Progress = {}
local stars: Ranks.Stars = {}

-- Asks the server for saved stars. Never holds the game up for long.
function Progress.load()
	local done = false
	task.spawn(function()
		local ok, data = pcall(function()
			return (Remotes:WaitForChild("GetProgress") :: RemoteFunction):InvokeServer()
		end)
		if ok then
			stars = Ranks.best(stars, data)
		end
		done = true
	end)
	local began = os.clock()
	while not done and os.clock() - began < 6 do
		task.wait()
	end
end
function Progress.stars(id: string): number
	return stars[id] or 0
end
function Progress.total(): number
	return Ranks.total(stars)
end
-- true when the lesson before it is finished
function Progress.isOpen(index: number): boolean
	return index <= 1 or Progress.stars(Ranks.LESSONS[index - 1]) > 0
end
-- the first lesson that isn't finished, or nil when all are
function Progress.next(): number?
	for i, id in Ranks.LESSONS do
		if Progress.stars(id) == 0 then
			return i
		end
	end
	return nil
end
function Progress.finish(id: string, n: number)
	stars = Ranks.best(stars, { [id] = n });
	(Remotes:WaitForChild("LessonDone") :: RemoteEvent):FireServer(id, n)
end
return Progress
