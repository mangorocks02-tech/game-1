local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local cfg = Config.Survivors
local half = Config.MapSize / 2
local notifyRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify")

local survivorsFolder = Instance.new("Folder")
survivorsFolder.Name = "Survivors"
survivorsFolder.Parent = workspace

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- WorldGen decides where the camp is; survivors are scattered away from it
while not workspace:GetAttribute("CampPosition") do
	task.wait(0.2)
end
local campPosition = workspace:GetAttribute("CampPosition")

local function campfirePosition()
	return campPosition + Config.Camp.CampfireOffset
end

local function characterParts(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root then
		return root
	end
	return nil
end

local function spawnSurvivor(position)
	local size = cfg.BodySize

	local model = Instance.new("Model")
	model.Name = "Survivor"

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = size
	root.Color = cfg.Color
	root.Material = Enum.Material.Fabric
	root.Anchored = true -- idle until recruited
	root.CFrame = CFrame.new(position.X, cfg.HipHeight + size.Y / 2, position.Z)
	root.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(cfg.HeadSize, cfg.HeadSize, cfg.HeadSize)
	head.Color = cfg.HeadColor
	head.CanCollide = false
	head.CFrame = root.CFrame * CFrame.new(0, size.Y / 2 + cfg.HeadSize / 2, 0)
	head.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = cfg.HipHeight
	humanoid.WalkSpeed = cfg.WalkSpeed
	humanoid.DisplayName = cfg.ObjectText
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	-- Visible from a distance so it can be found
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromOffset(120, 28)
	tag.StudsOffset = Vector3.new(0, 2.5, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = cfg.LabelDistance
	tag.Parent = head
	local tagText = Instance.new("TextLabel")
	tagText.Size = UDim2.fromScale(1, 1)
	tagText.BackgroundTransparency = 1
	tagText.TextScaled = true
	tagText.Font = Enum.Font.GothamBold
	tagText.TextColor3 = Color3.new(1, 1, 1)
	tagText.TextStrokeTransparency = 0.4
	tagText.Text = cfg.LabelText
	tagText.Parent = tag

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SurvivorPrompt"
	prompt.ObjectText = cfg.ObjectText
	prompt.ActionText = cfg.ActionText
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.HoldDuration = cfg.PromptHoldDuration
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	model.PrimaryPart = root
	model:SetAttribute("Rescued", false)
	CollectionService:AddTag(model, "Survivor")
	model.Parent = survivorsFolder

	local follower = nil
	local rescued = false

	-- Lost the follower (died, left): stand still where it is and wait for the next player
	local function release()
		follower = nil
		model:SetAttribute("Follower", nil)
		humanoid:Move(Vector3.zero)
		root.Anchored = true
		prompt.Enabled = true
	end

	-- Brought into the campfire radius: counts once, stays in camp
	local function rescue()
		rescued = true
		follower = nil
		model:SetAttribute("Follower", nil)
		model:SetAttribute("Rescued", true)
		humanoid:Move(Vector3.zero)
		root.Anchored = true
		prompt:Destroy()
		tagText.Text = cfg.SafeLabelText

		local count = (workspace:GetAttribute("SurvivorsRescued") or 0) + 1
		workspace:SetAttribute("SurvivorsRescued", count)
		notifyRemote:FireAllClients(string.format(cfg.RescuedText, Config.DayGain(count, workspace:GetAttribute("BedsPlaced") or 0)))
	end

	prompt.Triggered:Connect(function(player)
		local playerRoot = characterParts(player)
		if rescued or follower or not playerRoot or flatDistance(playerRoot.Position, root.Position) > Config.PromptDistance + 8 then
			return
		end
		follower = player
		model:SetAttribute("Follower", player.Name)
		prompt.Enabled = false
		root.Anchored = false
		root:SetNetworkOwner(nil)
	end)

	task.spawn(function()
		-- Walls are solid to survivors in the pathfinder; with no path it walks straight at the player (so open gates work)
		local path = PathfindingService:CreatePath({
			AgentRadius = cfg.AgentRadius,
			AgentHeight = cfg.AgentHeight,
			AgentCanJump = false,
			WaypointSpacing = cfg.WaypointSpacing,
			Costs = { [Config.MonsterAI.PieceLabel] = math.huge },
		})
		local waypoints, index, nextRepath = {}, 1, 0

		while model.Parent and not rescued do
			task.wait(cfg.FollowTick)
			if not follower then
				continue
			end

			local playerRoot = follower.Parent and characterParts(follower)
			if not playerRoot then
				release()
				continue
			end

			local origin = root.Position
			if flatDistance(origin, campfirePosition()) <= Config.Campfire.SafeRadius then
				rescue()
				break
			end

			local playerPosition = playerRoot.Position
			local distance = flatDistance(origin, playerPosition)
			if distance > cfg.TeleportDistance then
				-- Fell too far behind: catch up behind the player
				local behind = playerPosition - playerRoot.CFrame.LookVector * cfg.FollowDistance
				root.CFrame = CFrame.new(behind.X, origin.Y, behind.Z)
				waypoints, index = {}, 1
			elseif distance > cfg.FollowDistance then
				if os.clock() >= nextRepath then
					nextRepath = os.clock() + cfg.RepathInterval
					local ok = pcall(path.ComputeAsync, path, Vector3.new(origin.X, origin.Y - cfg.BodySize.Y / 2, origin.Z), playerPosition)
					if not model.Parent then
						break
					end
					if ok and path.Status == Enum.PathStatus.Success then
						waypoints = path:GetWaypoints()
						index = 2
					else
						waypoints, index = {}, 1
					end
					origin = root.Position
				end
				while waypoints[index] and flatDistance(waypoints[index].Position, origin) < cfg.WaypointReach do
					index += 1
				end
				humanoid:MoveTo(waypoints[index] and waypoints[index].Position or playerPosition)
			else
				humanoid:Move(Vector3.zero)
			end
		end
	end)

	return model
end

-- Scatter them across the map, away from camp and from each other (seeded, so a map seed gives the same survivors)
local rng = Random.new((workspace:GetAttribute("MapSeed") or os.time()) + 4242)
local limit = half - cfg.EdgeMargin
local placed = {}
for _ = 1, cfg.Count do
	for _ = 1, 60 do
		local candidate = Vector3.new(rng:NextNumber(-limit, limit), 0, rng:NextNumber(-limit, limit))
		local ok = flatDistance(candidate, campPosition) >= cfg.MinCampDistance
		for _, other in ipairs(placed) do
			if flatDistance(candidate, other) < cfg.MinSpacing then
				ok = false
				break
			end
		end
		if ok then
			table.insert(placed, candidate)
			spawnSurvivor(candidate)
			break
		end
	end
end
workspace:SetAttribute("SurvivorsTotal", #placed)
