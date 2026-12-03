local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local cult = Config.Cultist
local half = Config.MapSize / 2
local attackRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Attack")
local random = Random.new()

local cultistsFolder = Instance.new("Folder")
cultistsFolder.Name = "Cultists"
cultistsFolder.Parent = workspace

-- Closed pieces block line of sight (aggro check)
local buildsFolder = workspace:WaitForChild("Builds") -- created by BuildServer
local pieceRay = RaycastParams.new()
pieceRay.FilterType = Enum.RaycastFilterType.Include
pieceRay.FilterDescendantsInstances = { buildsFolder }
pieceRay.RespectCanCollide = true

-- Keep out of the campfire's light: while it is lit, cultists stay outside its safe radius plus a margin
local avoidRadius = Config.Campfire.SafeRadius + cult.CampAvoidMargin

local states = {} -- model -> { attacker = Player }
local lastSwing = {}
Players.PlayerRemoving:Connect(function(player)
	lastSwing[player] = nil
end)

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- The lit campfire's position, or nil when there is nothing to avoid (no camp yet, or the fire is out)
local function litCampfire()
	local campPosition = workspace:GetAttribute("CampPosition")
	if campPosition and workspace:GetAttribute("CampfireLit") == true then
		return campPosition + Config.Camp.CampfireOffset
	end
	return nil
end

-- Same rule as the main monsters: alive and outside a lit campfire's radius (IsSafe); shelters give no immunity
local function isTargetable(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and character:FindFirstChild("HumanoidRootPart") ~= nil
		and not player:GetAttribute("IsSafe")
end

local function damagePlayer(player, amount)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local reduction = Config.ArmorDamageReduction[player:GetAttribute("ArmorTier") or Config.StartArmorTier] or 0
		humanoid:TakeDamage(amount * (1 - reduction))
	end
end

-- Loot drops where the cultist fell as pickups (bag pickup mode), for kills by a player
local spawnItemEvent = game:GetService("ServerStorage"):WaitForChild("SpawnItem") -- created by WorldGen
local function dropMaterial(killer, position)
	if not killer or not killer.Parent then
		return
	end
	for _ = 1, random:NextInteger(cult.MaterialDropMin, cult.MaterialDropMax) do
		spawnItemEvent:Fire("MonsterMaterial", position + Vector3.new(random:NextNumber(-1, 1), 2, random:NextNumber(-1, 1)))
	end
	-- Cultists are the meat source for hunger (Config.Hunger.MeatDropCount)
	for _ = 1, Config.Hunger.MeatDropCount do
		spawnItemEvent:Fire("Meat", position + Vector3.new(random:NextNumber(-1, 1), 2, random:NextNumber(-1, 1)))
	end
end

local function spawnCultist(position)
	local size = cult.BodySize
	local state = { attacker = nil }

	local model = Instance.new("Model")
	model.Name = cult.Name

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = size
	root.Color = cult.Color
	root.Material = Enum.Material.Fabric
	root.CFrame = CFrame.new(position.X, cult.HipHeight + size.Y / 2, position.Z)
	root.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(cult.HeadSize, cult.HeadSize, cult.HeadSize)
	head.Color = cult.HeadColor
	head.CanCollide = false
	head.CFrame = root.CFrame * CFrame.new(0, size.Y / 2 + cult.HeadSize / 2, 0)
	head.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.MaxHealth = cult.Health
	humanoid.Health = cult.Health
	humanoid.HipHeight = cult.HipHeight
	humanoid.WalkSpeed = cult.WanderSpeed
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayName = cult.Name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	humanoid.Parent = model

	model.PrimaryPart = root
	CollectionService:AddTag(model, "Cultist")
	states[model] = state
	model.Destroying:Connect(function()
		states[model] = nil
	end)
	model.Parent = cultistsFolder
	root:SetNetworkOwner(nil)

	-- Killed: drop Monster Material for whoever landed the last hit
	local dead = false
	humanoid.HealthChanged:Connect(function(health)
		if health <= 0 and not dead then
			dead = true
			dropMaterial(state.attacker, root.Position)
			model:Destroy()
		end
	end)

	task.spawn(function()
		-- Cultists cannot break walls, so pieces are impassable to them
		local path = PathfindingService:CreatePath({
			AgentRadius = cult.AgentRadius,
			AgentHeight = cult.AgentHeight,
			AgentCanJump = false,
			WaypointSpacing = cult.WaypointSpacing,
			Costs = { [Config.MonsterAI.PieceLabel] = math.huge },
		})
		local target, waypoints, index = nil, {}, 1
		local nextRetarget, nextRepath, nextWander, attackReady = 0, 0, 0, 0
		local wanderGoal, lastPos, lastMoved = nil, root.Position, os.clock()

		while model.Parent and humanoid.Parent do
			task.wait(cult.AiTick)
			local now = os.clock()
			local origin = root.Position
			local fire = litCampfire()

			-- Inside the firelight: walk straight back out
			if fire and flatDistance(origin, fire) < avoidRadius then
				local away = Vector3.new(origin.X - fire.X, 0, origin.Z - fire.Z)
				away = away.Magnitude > 0 and away.Unit or Vector3.xAxis
				humanoid.WalkSpeed = cult.WalkSpeed
				humanoid:MoveTo(fire + away * (avoidRadius + cult.CampAvoidMargin))
				wanderGoal = nil
				nextWander = now + random:NextNumber(cult.WanderMinWait, cult.WanderMaxWait)
				continue
			end

			-- Target: the nearest hunt-able player in aggro range that it can see (no closed piece in between) or walk to (a path exists)
			if not target or not isTargetable(target) or now >= nextRetarget then
				nextRetarget = now + cult.RetargetInterval
				target = nil
				local best = cult.AggroRange
				for _, player in ipairs(Players:GetPlayers()) do
					if isTargetable(player) then
						local playerPosition = player.Character.HumanoidRootPart.Position
						local d = (playerPosition - origin).Magnitude
						if d < best then
							local reachable = workspace:Raycast(origin, playerPosition - origin, pieceRay) == nil
							if not reachable then
								local ok = pcall(path.ComputeAsync, path, Vector3.new(origin.X, origin.Y - size.Y / 2, origin.Z), playerPosition)
								if not model.Parent then
									break
								end
								reachable = ok and path.Status == Enum.PathStatus.Success
								origin = root.Position
							end
							if reachable then
								target, best = player, d
							end
						end
					end
				end
				if not model.Parent then
					break
				end
			end

			if target and not isTargetable(target) then
				target = nil -- the target died or reached the campfire while paths were being computed
			end

			if target then
				wanderGoal = nil
				local targetPosition = target.Character.HumanoidRootPart.Position
				local distance = flatDistance(targetPosition, origin)

				if distance <= cult.AttackRange then
					humanoid:Move(Vector3.zero)
					if now >= attackReady and math.abs(targetPosition.Y - origin.Y) <= cult.HitHeight then
						-- Melee: face it, flash, then hit if it is still in reach
						root.CFrame = CFrame.lookAt(origin, Vector3.new(targetPosition.X, origin.Y, targetPosition.Z))
						root.Color = cult.WindUpColor
						task.wait(cult.WindUp)
						if model.Parent then
							root.Color = cult.Color
							local targetRoot = isTargetable(target) and target.Character.HumanoidRootPart
							if targetRoot and flatDistance(targetRoot.Position, root.Position) <= cult.AttackRange + 2 then
								damagePlayer(target, cult.Damage)
							end
						end
						attackReady = os.clock() + cult.Cooldown
					end
				else
					humanoid.WalkSpeed = cult.WalkSpeed
					if now >= nextRepath then
						nextRepath = now + cult.RepathInterval
						local ok = pcall(path.ComputeAsync, path, Vector3.new(origin.X, origin.Y - size.Y / 2, origin.Z), targetPosition)
						if not model.Parent then
							break
						end
						if ok and path.Status == Enum.PathStatus.Success then
							waypoints = path:GetWaypoints()
							index = 2
						else
							waypoints = {}
							index = 1
							nextRetarget = 0 -- re-check right away: with no line of sight either, it gives up the chase
						end
						origin = root.Position
					end
					while waypoints[index] and flatDistance(waypoints[index].Position, origin) < cult.WaypointReach do
						index += 1
					end
					-- No path (walled in) means it just waits; it never breaks through
					local goal = waypoints[index] and waypoints[index].Position
					if goal and not (fire and flatDistance(goal, fire) < avoidRadius) then
						humanoid:MoveTo(goal)
					else
						humanoid:Move(Vector3.zero)
					end
				end
			else
				-- Wander: walk to a random nearby point, rest, repeat
				humanoid.WalkSpeed = cult.WanderSpeed
				if (origin - lastPos).Magnitude >= cult.StuckDistance then
					lastPos, lastMoved = origin, now
				end
				if wanderGoal and (flatDistance(origin, wanderGoal) < 4 or now - lastMoved > cult.StuckCheckTime) then
					wanderGoal = nil
					nextWander = now + random:NextNumber(cult.WanderMinWait, cult.WanderMaxWait)
					humanoid:Move(Vector3.zero)
				end
				if not wanderGoal and now >= nextWander then
					local limit = half - cult.EdgeMargin
					for _ = 1, 6 do
						local angle = random:NextNumber(0, math.pi * 2)
						local radius = random:NextNumber(cult.WanderRadius * 0.4, cult.WanderRadius)
						local candidate = Vector3.new(origin.X + math.cos(angle) * radius, origin.Y, origin.Z + math.sin(angle) * radius)
						if math.abs(candidate.X) < limit and math.abs(candidate.Z) < limit and not (fire and flatDistance(candidate, fire) < avoidRadius + cult.CampAvoidMargin) then
							wanderGoal = candidate
							lastPos, lastMoved = origin, now
							break
						end
					end
				end
				if wanderGoal then
					humanoid:MoveTo(wanderGoal)
				end
			end
		end
	end)

	return model
end

-- Player attack: click a cultist with the axe. Server checks reach and the same swing cooldown as chopping.
attackRemote.OnServerEvent:Connect(function(player, target)
	if typeof(target) ~= "Instance" or not target:IsDescendantOf(cultistsFolder) or not CollectionService:HasTag(target, "Cultist") then
		return
	end
	local state = states[target]
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	local targetRoot = target:FindFirstChild("HumanoidRootPart")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local playerHumanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not state or not humanoid or not targetRoot or not root or not playerHumanoid or playerHumanoid.Health <= 0 or humanoid.Health <= 0 then
		return
	end
	if flatDistance(targetRoot.Position, root.Position) > Config.InteractRange then
		return
	end

	local axeTier = player:GetAttribute("AxeTier") or Config.StartAxeTier
	local now = os.clock()
	if now - (lastSwing[player] or 0) < Config.AxeSwingCooldown[axeTier] then
		return
	end
	lastSwing[player] = now

	state.attacker = player
	humanoid:TakeDamage(cult.AxeDamage[axeTier])
end)

-- Population: keep a few cultists roaming near each player, drop the ones left far behind
local function spawnPosition(playerPositions)
	local campPosition = workspace:GetAttribute("CampPosition")
	local limit = half - cult.EdgeMargin
	for _ = 1, 10 do
		local around = playerPositions[random:NextInteger(1, #playerPositions)]
		local angle = random:NextNumber(0, math.pi * 2)
		local distance = random:NextNumber(cult.SpawnMinDistance, cult.SpawnMaxDistance)
		local candidate = Vector3.new(around.X + math.cos(angle) * distance, 0, around.Z + math.sin(angle) * distance)
		if math.abs(candidate.X) < limit and math.abs(candidate.Z) < limit and (not campPosition or flatDistance(candidate, campPosition) > avoidRadius + 20) then
			return candidate
		end
	end
	return nil
end

while true do
	task.wait(cult.SpawnInterval)

	local positions = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(positions, root.Position)
		end
	end

	local alive = 0
	for _, model in ipairs(cultistsFolder:GetChildren()) do
		local root = model:FindFirstChild("HumanoidRootPart")
		local near = false
		if root then
			for _, position in ipairs(positions) do
				if flatDistance(root.Position, position) <= cult.DespawnDistance then
					near = true
					break
				end
			end
		end
		if near then
			alive += 1
		else
			model:Destroy()
		end
	end

	if #positions > 0 and alive < math.min(cult.MaxTotal, cult.MaxPerPlayer * #positions) then
		local position = spawnPosition(positions)
		if position then
			spawnCultist(position)
		end
	end
end
