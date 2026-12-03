local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

-- Runs on the lobby too (so the Best Day column shows there), but only a game server records new Days
local cfg = Config.Save
local store = DataStoreService:GetDataStore(cfg.StoreName)
local best = {} -- [player] = best Day known this session
local dirty = {} -- [player] = true when best has not been saved yet

local function attempt(callback)
	for _ = 1, cfg.Retries do
		local ok, result = pcall(callback)
		if ok then
			return true, result
		end
		task.wait(cfg.RetryDelay)
	end
	return false
end

-- Saved with UpdateAsync + max, so a lower number can never overwrite a higher one
local function save(player)
	if not dirty[player] then
		return
	end
	dirty[player] = nil
	local value = best[player]
	local ok = attempt(function()
		return store:UpdateAsync(cfg.KeyPrefix .. player.UserId, function(old)
			return math.max(old or 0, value)
		end)
	end)
	if not ok then
		dirty[player] = true
	end
end

local function record(player, day)
	if day <= (best[player] or 0) then
		return
	end
	best[player] = day
	dirty[player] = true
	player:SetAttribute("BestDay", day)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(cfg.StatName)
	if stat then
		stat.Value = day
	end
end

local function setupPlayer(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local stat = Instance.new("IntValue")
	stat.Name = cfg.StatName
	stat.Parent = leaderstats
	leaderstats.Parent = player

	local ok, stored = attempt(function()
		return store:GetAsync(cfg.KeyPrefix .. player.UserId)
	end)
	if player.Parent ~= Players then
		return
	end
	best[player] = math.max(best[player] or 0, ok and stored or 0)
	stat.Value = best[player]
	player:SetAttribute("BestDay", best[player])

	if not Config.IsLobby then
		record(player, workspace:GetAttribute("Day") or Config.StartDay)
	end
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end

-- Each time the Day changes (once per night) everyone's best is updated and saved
if not Config.IsLobby then
	workspace:GetAttributeChangedSignal("Day"):Connect(function()
		local day = workspace:GetAttribute("Day")
		for _, player in ipairs(Players:GetPlayers()) do
			record(player, day)
			task.spawn(save, player)
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	save(player)
	best[player] = nil
	dirty[player] = nil
end)

game:BindToClose(function()
	local pending = 0
	for _, player in ipairs(Players:GetPlayers()) do
		if dirty[player] then
			pending += 1
			task.spawn(function()
				save(player)
				pending -= 1
			end)
		end
	end
	while pending > 0 do
		task.wait()
	end
end)
