local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if not Config.IsLobby then
	return
end

local cfg = Config.Party

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

local actionRemote = Instance.new("RemoteEvent")
actionRemote.Name = "PartyAction"
actionRemote.Parent = remotes

local updateRemote = Instance.new("RemoteEvent")
updateRemote.Name = "PartyUpdate"
updateRemote.Parent = remotes

-- The lobby: a platform and a spawn
local platform = Instance.new("Part")
platform.Name = "LobbyPlatform"
platform.Anchored = true
platform.Size = cfg.LobbyPlatformSize
platform.Color = cfg.LobbyPlatformColor
platform.Position = Vector3.new(0, -cfg.LobbyPlatformSize.Y / 2, 0)
platform.Parent = workspace

local lobbySpawn = Instance.new("SpawnLocation")
lobbySpawn.Name = "LobbySpawn"
lobbySpawn.Anchored = true
lobbySpawn.Neutral = true
lobbySpawn.Duration = 0
lobbySpawn.Size = cfg.LobbySpawnSize
lobbySpawn.Position = Vector3.new(0, cfg.LobbySpawnSize.Y / 2, 0)
lobbySpawn.Parent = workspace

-- Parties live on this lobby server only: a party is a leader plus up to MaxSize members
local parties = {} -- [id] = { Id, Leader, Members, Starting }
local partyOf = {} -- [player] = party
local nextId = 1

-- Sends everyone the party list; messageParty's members also get a message line
local function broadcast(messageParty, message)
	local list = {}
	for id, party in pairs(parties) do
		table.insert(list, { Id = id, Leader = party.Leader.DisplayName, LeaderId = party.Leader.UserId, Count = #party.Members })
	end
	table.sort(list, function(a, b)
		return a.Id < b.Id
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		local party = partyOf[player]
		updateRemote:FireClient(player, list, party and party.Id or nil, party ~= nil and party == messageParty and message or nil)
	end
end

local function leaveParty(player)
	local party = partyOf[player]
	if not party then
		return
	end
	partyOf[player] = nil
	table.remove(party.Members, table.find(party.Members, player))
	if #party.Members == 0 then
		parties[party.Id] = nil
	elseif party.Leader == player then
		party.Leader = party.Members[1]
	end
end

-- The party gets its own reserved server of the game place
local function startParty(party)
	party.Starting = true
	local placeId = cfg.GamePlaceId ~= 0 and cfg.GamePlaceId or game.PlaceId
	for _ = 1, cfg.TeleportRetries do
		local members = table.clone(party.Members)
		if #members == 0 then
			return
		end
		local ok = pcall(function()
			local options = Instance.new("TeleportOptions")
			options.ReservedServerAccessCode = TeleportService:ReserveServer(placeId)
			TeleportService:TeleportAsync(placeId, members, options)
		end)
		if ok then
			return
		end
		task.wait(cfg.TeleportRetryDelay)
	end
	party.Starting = nil
	broadcast(party, cfg.StartFailedText)
end

actionRemote.OnServerEvent:Connect(function(player, action, id)
	local party = partyOf[player]
	if action == "Create" and not party then
		local created = { Id = nextId, Leader = player, Members = { player } }
		parties[nextId] = created
		partyOf[player] = created
		nextId += 1
	elseif action == "Join" and not party and type(id) == "number" then
		local target = parties[id]
		if target and not target.Starting and #target.Members < cfg.MaxSize then
			table.insert(target.Members, player)
			partyOf[player] = target
		end
	elseif action == "Leave" and party and not party.Starting then
		leaveParty(player)
	elseif action == "Start" and party and party.Leader == player and not party.Starting and #party.Members >= cfg.MinSize then
		task.spawn(startParty, party)
	end
	broadcast()
end)

-- A teleport that fails after it began: the party can try again
TeleportService.TeleportInitFailed:Connect(function(player)
	local party = partyOf[player]
	if party then
		party.Starting = nil
		broadcast(party, cfg.StartFailedText)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	leaveParty(player)
	broadcast()
end)
