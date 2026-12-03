local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PathfindingService = game:GetService("PathfindingService")
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local ai = Config.MonsterAI
local half = Config.MapSize / 2

local monstersFolder = Instance.new("Folder")
monstersFolder.Name = "Monsters"
monstersFolder.Parent = workspace

-- Noise: WorldGen (chopping) and BuildServer (building) fire this with the player who made the sound; jumping and sprinting are read further down
local noiseEvent = Instance.new("BindableEvent")
noiseEvent.Name = "Noise"
noiseEvent.Parent = ServerStorage

local buildsFolder = workspace:WaitForChild("Builds") -- created by BuildServer

-- Line of sight against closed pieces
local pieceRay = RaycastParams.new()
pieceRay.FilterType = Enum.RaycastFilterType.Include
pieceRay.FilterDescendantsInstances = { buildsFolder }
pieceRay.RespectCanCollide = true

-- Box probes against closed pieces (what is in front of the monster)
local probeParams = OverlapParams.new()
probeParams.FilterType = Enum.RaycastFilterType.Include
probeParams.FilterDescendantsInstances = { buildsFolder }
probeParams.RespectCanCollide = true

-- Pieces become passable-at-a-cost for pathfinding, so a path can run through a wall and the monster breaks it on the way
local function markPiece(piece)
	local modifier = Instance.new("PathfindingModifier")
	modifier.Label = ai.PieceLabel
	modifier.PassThrough = true
	modifier.Parent = piece
end
CollectionService:GetInstanceAddedSignal("BuildPiece"):Connect(markPiece)
for _, piece in ipairs(CollectionService:GetTagged("BuildPiece")) do
	markPiece(piece)
end

-- Monsters only hunt players who are alive and outside a lit campfire's radius (IsSafe); shelters give no immunity, their walls just get in the way
local function isTargetable(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil
		and humanoid.Health > 0
		and character:FindFirstChild("HumanoidRootPart") ~= nil
		and not player:GetAttribute("IsSafe")
end

-- Damage is reduced by the player's armor tier
local function damagePlayer(player, amount)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local reduction = Config.ArmorDamageReduction[player:GetAttribute("ArmorTier") or Config.StartArmorTier] or 0
		humanoid:TakeDamage(amount * (1 - reduction))
	end
end

-- Wind-up flash
local function tint(model, color)
	for _, part in ipairs(model:GetChildren()) do
		if part:IsA("BasePart") then
			part.Color = color
		end
	end
end

local function spawnMonster(def, nearPlayer)
	local size = def.BodySize
	local reach = math.max(size.X, size.Z) / 2
	local slash, charge = def.Slash, def.Charge

	-- Spawn a long way from camp, in the direction of the map centre
	local campPosition = workspace:GetAttribute("CampPosition") or Vector3.new(0, 0, -1)
	local toCenter = Vector3.new(-campPosition.X, 0, -campPosition.Z)
	toCenter = toCenter.Magnitude > 0 and toCenter.Unit or Vector3.new(0, 0, 1)
	local offset = CFrame.Angles(0, math.rad(math.random(-ai.SpawnSpread, ai.SpawnSpread)), 0):VectorToWorldSpace(toCenter) * ai.SpawnDistance
	local limit = half - ai.SpawnEdgeMargin
	local spawnPosition = Vector3.new(
		math.clamp(campPosition.X + offset.X, -limit, limit),
		def.HipHeight + size.Y / 2,
		math.clamp(campPosition.Z + offset.Z, -limit, limit)
	)

	-- Skeletal Wendigo: appears at a random spot around a player (outside the campfire's light) instead of at the map edge
	if nearPlayer then
		local playerPosition = nearPlayer.Character.HumanoidRootPart.Position
		for _ = 1, def.SpawnTries do
			local angle = math.random() * math.pi * 2
			local spawnDistance = def.SpawnMinDistance + math.random() * (def.SpawnMaxDistance - def.SpawnMinDistance)
			spawnPosition = Vector3.new(
				math.clamp(playerPosition.X + math.cos(angle) * spawnDistance, -limit, limit),
				spawnPosition.Y,
				math.clamp(playerPosition.Z + math.sin(angle) * spawnDistance, -limit, limit)
			)
			if Vector3.new(spawnPosition.X - campPosition.X, 0, spawnPosition.Z - campPosition.Z).Magnitude > Config.Campfire.SafeRadius + def.SpawnCampMargin then
				break
			end
		end
	end

	-- Placeholder body: a block with a head, driven by a Humanoid that can never die
	local model = Instance.new("Model")
	model.Name = def.Name

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = size
	root.Color = def.Color
	root.Material = Enum.Material.Slate
	root.CFrame = CFrame.new(spawnPosition)
	root.Parent = model

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(def.HeadSize, def.HeadSize, def.HeadSize)
	head.Color = def.Color
	head.Material = Enum.Material.Slate
	head.CanCollide = false
	head.CFrame = root.CFrame * CFrame.new(0, size.Y / 2 + def.HeadSize / 2, 0)
	head.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = head
	weld.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge
	humanoid.HipHeight = def.HipHeight
	humanoid.WalkSpeed = def.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.Parent = model

	model.PrimaryPart = root
	model:SetAttribute("MonsterName", def.Name)
	CollectionService:AddTag(model, "Monster")
	model.Parent = monstersFolder
	root:SetNetworkOwner(nil)

	-- Blind monsters have no target player: they walk to the last noise they heard (from a player who is alive, in the open and within earshot)
	local heardPosition, heardTime, arrivedAt = nil, 0, nil
	if def.Blind then
		local noiseConnection = noiseEvent.Event:Connect(function(player, kind)
			local noiseRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not noiseRoot or not isTargetable(player) then
				return
			end
			local delta = noiseRoot.Position - root.Position
			if Vector3.new(delta.X, 0, delta.Z).Magnitude <= def.HearingRadius * (Config.Noise.Loudness[kind] or 1) then
				heardPosition, heardTime, arrivedAt = noiseRoot.Position, os.clock(), nil
			end
		end)
		model.Destroying:Connect(function()
			noiseConnection:Disconnect()
		end)
	end

	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = def.AgentRadius,
			AgentHeight = def.AgentHeight,
			AgentCanJump = false,
			WaypointSpacing = ai.WaypointSpacing,
			Costs = { [ai.PieceLabel] = ai.PieceNavCost },
		})
		local target, waypoints, index = nil, {}, 1
		local nextRetarget, nextRepath, nextRoll = 0, 0, 0
		local slashReady, chargeReady = 0, 0
		local prefersCharge = false

		while model.Parent and humanoid.Parent do
			task.wait(ai.AiTick)
			local now = os.clock()
			local origin = root.Position

			-- Target: the nearest hunt-able player within detect range (blind monsters have none, they only go to the last noise they heard)
			if not def.Blind and (not target or not isTargetable(target) or now >= nextRetarget) then
				nextRetarget = now + def.RetargetInterval
				target = nil
				local bestDistance = def.DetectRange
				for _, player in ipairs(Players:GetPlayers()) do
					if isTargetable(player) then
						local distance = (player.Character.HumanoidRootPart.Position - origin).Magnitude
						if distance < bestDistance then
							target, bestDistance = player, distance
						end
					end
				end
			end
			if not target and not heardPosition then
				humanoid:Move(Vector3.zero)
				continue
			end

			local targetPosition = def.Blind and heardPosition or target.Character.HumanoidRootPart.Position
			local toTarget = targetPosition - origin
			local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
			local distance = flat.Magnitude
			local lineBlocked = workspace:Raycast(origin, toTarget, pieceRay) ~= nil

			-- Blind: a noise is forgotten NoiseMemory seconds after it was heard, or LingerTime seconds after the monster reached the spot
			if def.Blind then
				arrivedAt = distance <= def.ArriveDistance and (arrivedAt or now) or nil
				if now - heardTime >= def.NoiseMemory or (arrivedAt and now - arrivedAt >= def.LingerTime) then
					heardPosition, arrivedAt = nil, nil
					humanoid:Move(Vector3.zero)
					continue
				end
			end

			if charge and now >= nextRoll then
				nextRoll = now + def.ChargeRollInterval
				prefersCharge = math.random() < def.ChargeChance
			end

			-- Path to the target; if none exists, walk straight at it
			if now >= nextRepath then
				nextRepath = now + ai.RepathInterval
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
				end
				origin = root.Position
			end

			while waypoints[index] and Vector3.new(waypoints[index].Position.X - origin.X, 0, waypoints[index].Position.Z - origin.Z).Magnitude < ai.WaypointReach do
				index += 1
			end
			local goal = waypoints[index] and waypoints[index].Position or targetPosition
			local goalDirection = Vector3.new(goal.X - origin.X, 0, goal.Z - origin.Z)
			goalDirection = goalDirection.Magnitude > 0 and goalDirection.Unit or root.CFrame.LookVector

			-- A closed piece right in front of us on the way to the next waypoint
			local blockingPiece = nil
			if def.BreaksWalls then
				local probe = CFrame.lookAt(origin, origin + goalDirection) * CFrame.new(0, 0, -(reach + ai.ProbeDepth / 2))
				local nearest = math.huge
				for _, part in ipairs(workspace:GetPartBoundsInBox(probe, Vector3.new(size.X, size.Y * ai.ProbeHeightScale, ai.ProbeDepth), probeParams)) do
					local d = (part.Position - origin).Magnitude
					if d < nearest then
						nearest, blockingPiece = d, part
					end
				end
			end

			local action = nil
			if blockingPiece then
				action = now >= slashReady and "Slash" or nil
			elseif not lineBlocked and prefersCharge and now >= chargeReady and distance >= charge.MinRange and distance <= charge.MaxRange then
				action = "Charge"
			elseif not lineBlocked and distance <= slash.Range and now >= slashReady then
				action = "Slash"
			end

			if action == "Slash" then
				-- Slash: stop, face it, flash, then hit everything hunt-able in the arc (and the piece in the way)
				humanoid:Move(Vector3.zero)
				local faceDirection = blockingPiece and goalDirection or (distance > 0 and flat.Unit or goalDirection)
				root.CFrame = CFrame.lookAt(origin, origin + faceDirection)
				tint(model, def.WindUpColor)
				task.wait(slash.WindUp)
				tint(model, def.Color)
				if model.Parent then
					local forward = root.CFrame.LookVector
					for _, player in ipairs(Players:GetPlayers()) do
						if isTargetable(player) then
							local delta = player.Character.HumanoidRootPart.Position - root.Position
							local flatDelta = Vector3.new(delta.X, 0, delta.Z)
							if flatDelta.Magnitude > 0 and flatDelta.Magnitude <= slash.Range and flatDelta.Unit:Dot(forward) >= math.cos(math.rad(slash.ArcDegrees / 2)) then
								damagePlayer(player, slash.Damage or Config.MonsterDamage)
							end
						end
					end
					if blockingPiece and blockingPiece.Parent then
						blockingPiece:SetAttribute("Health", (blockingPiece:GetAttribute("Health") or 0) - (slash.Damage or Config.MonsterDamage) * slash.PieceDamageMultiplier)
					end
				end
				slashReady = os.clock() + slash.Cooldown
				nextRepath = 0

			elseif action == "Charge" then
				-- Charge: wind-up (aim, then lock aim), dash in a straight line, hit the first player or piece in the way
				humanoid:Move(Vector3.zero)
				root.CFrame = CFrame.lookAt(origin, origin + flat.Unit)
				tint(model, def.WindUpColor)
				task.wait(charge.WindUp - charge.AimLockTime)
				local aimRoot = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
				if aimRoot and model.Parent then
					local aim = Vector3.new(aimRoot.Position.X - root.Position.X, 0, aimRoot.Position.Z - root.Position.Z)
					if aim.Magnitude > 0 then
						root.CFrame = CFrame.lookAt(root.Position, root.Position + aim.Unit)
					end
				end
				task.wait(charge.AimLockTime)

				if model.Parent then
					local dashDirection = root.CFrame.LookVector
					local dashStart = root.Position
					local stun = charge.RecoverTime
					local lastProgress, lastProgressTime = dashStart, os.clock()
					humanoid.WalkSpeed = charge.DashSpeed

					while model.Parent do
						humanoid:Move(dashDirection, false)
						task.wait(ai.DashStep)
						local position = root.Position
						local hit = false

						for _, player in ipairs(Players:GetPlayers()) do
							if isTargetable(player) then
								local playerPosition = player.Character.HumanoidRootPart.Position
								local flatDelta = Vector3.new(playerPosition.X - position.X, 0, playerPosition.Z - position.Z)
								if flatDelta.Magnitude <= charge.HitRadius + reach and math.abs(playerPosition.Y - position.Y) <= ai.HitHeight then
									damagePlayer(player, charge.Damage or Config.MonsterDamage)
									hit = true
								end
							end
						end

						local probe = root.CFrame * CFrame.new(0, 0, -(reach + ai.ProbeDepth / 2))
						local nearest, piece = math.huge, nil
						for _, part in ipairs(workspace:GetPartBoundsInBox(probe, Vector3.new(size.X, size.Y * ai.ProbeHeightScale, ai.ProbeDepth), probeParams)) do
							local d = (part.Position - position).Magnitude
							if d < nearest then
								nearest, piece = d, part
							end
						end
						if piece then
							piece:SetAttribute("Health", (piece:GetAttribute("Health") or 0) - (charge.Damage or Config.MonsterDamage) * charge.PieceDamageMultiplier)
							stun = charge.WallStunTime
							hit = true
						end

						if hit or Vector3.new(position.X - dashStart.X, 0, position.Z - dashStart.Z).Magnitude >= charge.DashDistance then
							break
						end
						if os.clock() - lastProgressTime >= ai.StuckCheckTime then
							if (position - lastProgress).Magnitude < ai.StuckDistance then
								break
							end
							lastProgress, lastProgressTime = position, os.clock()
						end
					end

					humanoid:Move(Vector3.zero)
					humanoid.WalkSpeed = def.WalkSpeed
					tint(model, def.Color)
					chargeReady = os.clock() + charge.Cooldown
					nextRepath = 0
					task.wait(stun)
				end

			elseif blockingPiece then
				humanoid:Move(Vector3.zero) -- waiting for the slash to come off cooldown
			else
				humanoid:MoveTo(goal)
			end
		end
	end)

	return model
end

-- Night: spawn tonight's monster. Dawn: it vanishes. Monsters rotate every MonsterRotationNights nights.
local active = nil
local wendigo = nil
workspace:GetAttributeChangedSignal("IsNight"):Connect(function()
	if workspace:GetAttribute("IsNight") == true then
		local def = Config.Monsters[math.floor(((workspace:GetAttribute("Night") or 1) - 1) / Config.MonsterRotationNights) % #Config.Monsters + 1]
		active = spawnMonster(def)
		workspace:SetAttribute("ActiveMonster", def.Name)
	else
		if active then
			active:Destroy()
			active = nil
		end
		if wendigo then
			wendigo:Destroy()
			wendigo = nil
		end
		workspace:SetAttribute("ActiveMonster", nil)
	end
end)

-- Skeletal Wendigo: at night, every SpawnInterval seconds there is a chance one appears near a random hunt-able player (one at a time)
task.spawn(function()
	while true do
		task.wait(Config.Wendigo.SpawnInterval)
		if workspace:GetAttribute("IsNight") == true and not (wendigo and wendigo.Parent) and math.random() < Config.Wendigo.SpawnChance then
			local candidates = {}
			for _, player in ipairs(Players:GetPlayers()) do
				if isTargetable(player) then
					table.insert(candidates, player)
				end
			end
			if #candidates > 0 then
				wendigo = spawnMonster(Config.Wendigo, candidates[math.random(#candidates)])
			end
		end
	end
end)

-- Noise read from the Humanoid: a jump is a noise, and so is running on the ground faster than a walk (sprinting)
local lastState = setmetatable({}, { __mode = "k" })
local nextSprintNoise = setmetatable({}, { __mode = "k" })
task.spawn(function()
	while true do
		task.wait(Config.Noise.CheckRate)
		local now = os.clock()
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local playerRoot = character and character:FindFirstChild("HumanoidRootPart")
			if humanoid and playerRoot and humanoid.Health > 0 then
				local state = humanoid:GetState()
				if state == Enum.HumanoidStateType.Jumping and lastState[player] ~= state then
					noiseEvent:Fire(player, "Jump")
				end
				lastState[player] = state

				local velocity = playerRoot.AssemblyLinearVelocity
				if humanoid.FloorMaterial ~= Enum.Material.Air and Vector3.new(velocity.X, 0, velocity.Z).Magnitude > Config.Noise.SprintSpeed and now >= (nextSprintNoise[player] or 0) then
					nextSprintNoise[player] = now + Config.Noise.SprintInterval
					noiseEvent:Fire(player, "Sprint")
				end
			end
		end
	end
end)

-- Dusk warning: shortly before nightfall, announce tonight's monster (and whether it is a new one)
while true do
	task.wait(ai.WarningCheckRate)
	local untilNight = (workspace:GetAttribute("PhaseEndTime") or 0) - workspace:GetServerTimeNow()
	if workspace:GetAttribute("IsNight") ~= true and untilNight <= ai.DuskWarningTime then
		local night = workspace:GetAttribute("Night") or 1
		local def = Config.Monsters[math.floor((night - 1) / Config.MonsterRotationNights) % #Config.Monsters + 1]
		local previous = Config.Monsters[math.floor((night - 2) / Config.MonsterRotationNights) % #Config.Monsters + 1]
		workspace:SetAttribute("NextMonster", def.Name)
		workspace:SetAttribute("MonsterWarning", string.format(night > 1 and previous == def and ai.ReturnMonsterText or ai.NewMonsterText, def.Name))
	else
		workspace:SetAttribute("NextMonster", nil)
		workspace:SetAttribute("MonsterWarning", nil)
	end
end