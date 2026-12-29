--!strict
-- Remembers each player's stars. If saving isn't possible the game still works, it just forgets.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Ranks = require(RS:WaitForChild("Lab"):WaitForChild("Ranks"))
local Remotes = RS:WaitForChild("Remotes")

type Record = { stars: Ranks.Stars, loaded: boolean, changed: boolean, saving: boolean }
local records: { [Player]: Record } = {}

local gotStore, store = pcall(function()
	return DataStoreService:GetDataStore("PlayerData")
end)

-- tries a few times, waiting a little longer each time
local function try(f: () -> any): (boolean, any)
	local ok, result = false, nil :: any
	for i = 1, 4 do
		ok, result = pcall(f)
		if ok then
			return true, result
		end
		if i < 4 then
			task.wait(2 ^ (i - 1) + math.random())
		end
	end
	return ok, result
end

local function save(player: Player)
	local r = records[player]
	if not r or not r.changed or r.saving or not gotStore then
		return
	end
	r.saving = true
	r.changed = false
	local ok, why = try(function()
		return (store :: DataStore):UpdateAsync("User_" .. player.UserId, function(old: any)
			-- merge, so an older save can never take stars away
			local stars = Ranks.best(if type(old) == "table" then old.stars else nil, r.stars)
			return { stars = stars }, { player.UserId }
		end)
	end)
	r.saving = false
	if not ok then
		r.changed = true
		warn("Could not save progress: " .. tostring(why))
	end
end

local function join(player: Player)
	if records[player] then
		return
	end
	local r: Record = { stars = {}, loaded = false, changed = false, saving = false }
	records[player] = r
	if gotStore then
		local ok, data = try(function()
			return (store :: DataStore):GetAsync("User_" .. player.UserId)
		end)
		if ok and type(data) == "table" then
			r.stars = Ranks.best(r.stars, data.stars)
		end
	end
	r.loaded = true
end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do
	task.spawn(join, p)
end

(Remotes:WaitForChild("GetProgress") :: RemoteFunction).OnServerInvoke = function(player: Player)
	local began = os.clock()
	while not (records[player] and records[player].loaded) and os.clock() - began < 5 do
		task.wait(0.1)
	end
	return if records[player] then records[player].stars else {}
end

(Remotes:WaitForChild("LessonDone") :: RemoteEvent).OnServerEvent:Connect(function(player: Player, id: any, n: any)
	local r = records[player]
	if not r or type(id) ~= "string" then
		return
	end
	local before = r.stars[id] or 0
	r.stars = Ranks.best(r.stars, { [id] = n })
	if (r.stars[id] or 0) > before then
		r.changed = true
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	save(player)
	records[player] = nil
end)
game:BindToClose(function()
	local left = 0
	for player in records do
		left += 1
		task.spawn(function()
			save(player)
			left -= 1
		end)
	end
	local began = os.clock()
	local function busy(): boolean
		for _, r in records do
			if r.saving then
				return true
			end
		end
		return left > 0
	end
	while busy() and os.clock() - began < 25 do
		task.wait()
	end
end)
-- and every minute, each player at their own moment
while true do
	task.wait(60 + math.random() * 10)
	for player in table.clone(records) do
		task.spawn(save, player)
		task.wait(0.3)
	end
end
