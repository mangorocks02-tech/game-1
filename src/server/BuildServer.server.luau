local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local build = Config.Build
local grid = build.GridSize

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local buildRemote = remotes:FindFirstChild("Build")
if not buildRemote then
	buildRemote = Instance.new("RemoteEvent")
	buildRemote.Name = "Build"
	buildRemote.Parent = remotes
end

local groundFolder = workspace:WaitForChild("Ground")
local buildsFolder = Instance.new("Folder")
buildsFolder.Name = "Builds"
buildsFolder.Parent = workspace

-- Every grid cell blocked by a closed piece ("ix,iy,iz" -> piece); drives the enclosure check
local occupied = {}
local buildVersion = 0 -- bumps whenever occupancy changes, invalidating cached enclosure results
local lastPlace = {}
local lastCheck = {}

-- Anything solid except the ground blocks a placement
local overlapParams = OverlapParams.new()
overlapParams.FilterType = Enum.RaycastFilterType.Exclude
overlapParams.FilterDescendantsInstances = { groundFolder }

-- A piece above the ground must touch another piece
local supportParams = OverlapParams.new()
supportParams.FilterType = Enum.RaycastFilterType.Include
supportParams.FilterDescendantsInstances = { buildsFolder }

-- Used to stop a door closing on a player
local characterParams = OverlapParams.new()
characterParams.FilterType = Enum.RaycastFilterType.Include

Players.PlayerRemoving:Connect(function(player)
	lastPlace[player] = nil
	lastCheck[player] = nil
end)

-- Needed by placement, door toggling and destruction alike, so it is a helper
local function setBlocked(piece, blocked)
	local size = piece.CFrame:VectorToWorldSpace(piece.Size)
	local sx, sy, sz = math.abs(size.X), math.abs(size.Y), math.abs(size.Z)
	local min = piece.Position - Vector3.new(sx, sy, sz) / 2
	local ix, iy, iz = math.round(min.X / grid), math.round(min.Y / grid), math.round(min.Z / grid)
	for dx = 0, math.round(sx / grid) - 1 do
		for dy = 0, math.round(sy / grid) - 1 do
			for dz = 0, math.round(sz / grid) - 1 do
				occupied[(ix + dx) .. "," .. (iy + dy) .. "," .. (iz + dz)] = blocked and piece or nil
			end
		end
	end
end

buildRemote.OnServerEvent:Connect(function(player, pieceName, position, rotation)
	local def = type(pieceName) == "string" and build.Pieces[pieceName]
	if not def or typeof(position) ~= "Vector3" or not (position.Magnitude < math.huge) or type(rotation) ~= "number" or rotation % 1 ~= 0 then
		return
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local now = os.clock()
	if not root or now - (lastPlace[player] or 0) < build.PlaceCooldown or #buildsFolder:GetChildren() >= build.MaxPieces then
		return
	end
	lastPlace[player] = now

	local cost = def.Cost
	if (player:GetAttribute(cost.Resource) or 0) < cost.Amount then
		return
	end

	-- Snap to the grid; cell counts swap on quarter turns so odd and even footprints stay aligned
	local turns = rotation % 4
	local cellsX, cellsY, cellsZ = def.Size.X, def.Size.Y, def.Size.Z
	if turns % 2 == 1 then
		cellsX, cellsZ = cellsZ, cellsX
	end
	local center = Vector3.new(
		(math.floor(position.X / grid - cellsX / 2 + 0.5) + cellsX / 2) * grid,
		(math.floor(position.Y / grid - cellsY / 2 + 0.5) + cellsY / 2) * grid,
		(math.floor(position.Z / grid - cellsZ / 2 + 0.5) + cellsZ / 2) * grid
	)

	local offset = center - root.Position
	if Vector3.new(offset.X, 0, offset.Z).Magnitude > build.Reach then
		return
	end

	-- Pieces with a cap (beds) stop at their limit; CampOnly pieces must sit inside the camp radius
	if def.CountAttribute and (workspace:GetAttribute(def.CountAttribute) or 0) >= def.MaxCount then
		return
	end
	if def.CampOnly then
		local campPosition = workspace:GetAttribute("CampPosition")
		if not campPosition or Vector3.new(center.X - campPosition.X, 0, center.Z - campPosition.Z).Magnitude > build.CampPlaceRadius then
			return
		end
	end

	local size = def.Size * grid
	local cf = CFrame.new(center) * CFrame.Angles(0, math.rad(turns * build.RotateStep), 0)
	local baseY = center.Y - size.Y / 2
	if baseY < build.GroundY - build.GroundEpsilon then
		return
	end
	if #workspace:GetPartBoundsInBox(cf, size - Vector3.one * 2 * build.OverlapShrink, overlapParams) > 0 then
		return
	end
	if baseY > build.GroundY + build.GroundEpsilon and #workspace:GetPartBoundsInBox(cf, size + Vector3.one * 2 * build.SnapTolerance, supportParams) == 0 then
		return
	end

	player:SetAttribute(cost.Resource, (player:GetAttribute(cost.Resource) or 0) - cost.Amount)
	game:GetService("ServerStorage"):WaitForChild("Noise"):Fire(player, "Build")

	local part = Instance.new("Part")
	part.Name = pieceName
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = def.Color
	part.Material = def.Material
	part:SetAttribute("Piece", pieceName)
	part:SetAttribute("Health", def.Health)
	part:SetAttribute("MaxHealth", def.Health)
	CollectionService:AddTag(part, "BuildPiece")

	-- Damage is just a Health attribute change (monsters will do this); at 0 the piece is destroyed
	part:GetAttributeChangedSignal("Health"):Connect(function()
		if (part:GetAttribute("Health") or 0) <= 0 then
			part:Destroy()
		end
	end)
	part.Destroying:Connect(function()
		setBlocked(part, false)
		buildVersion += 1
		-- A destroyed bed takes its day gain with it (nothing is refunded)
		if def.CountAttribute then
			workspace:SetAttribute(def.CountAttribute, math.max(0, (workspace:GetAttribute(def.CountAttribute) or 0) - 1))
		end
	end)

	if def.Openable then
		part:SetAttribute("Open", false)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = def.DisplayName
		prompt.ActionText = build.OpenText
		prompt.MaxActivationDistance = Config.PromptDistance
		prompt.HoldDuration = Config.PromptHoldDuration
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(function()
			local open = part:GetAttribute("Open") == true
			if open then
				local characters = {}
				for _, other in ipairs(Players:GetPlayers()) do
					if other.Character then
						table.insert(characters, other.Character)
					end
				end
				characterParams.FilterDescendantsInstances = characters
				if #workspace:GetPartBoundsInBox(part.CFrame, part.Size - Vector3.one * 2 * build.OverlapShrink, characterParams) > 0 then
					return
				end
			end
			open = not open
			part:SetAttribute("Open", open)
			part.CanCollide = not open
			part.Transparency = open and build.OpenTransparency or 0
			prompt.ActionText = open and build.CloseText or build.OpenText
			setBlocked(part, not open)
			buildVersion += 1
		end)
	end

	part.Parent = buildsFolder
	if def.Seals ~= false then
		setBlocked(part, true)
	end
	if def.CountAttribute then
		workspace:SetAttribute(def.CountAttribute, (workspace:GetAttribute(def.CountAttribute) or 0) + 1)
	end
	buildVersion += 1
end)

-- Shelter: a player is hidden (IsHidden attribute) when the open floor around them, on their own layer,
-- is sealed off by closed pieces. A flood fill that grows past EnclosureMaxCells means the player is exposed.
while true do
	task.wait(build.HiddenCheckRate)
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then
			player:SetAttribute("IsHidden", false)
			lastCheck[player] = nil
		else
			local ix, iy, iz = math.floor(root.Position.X / grid), math.floor(root.Position.Y / grid), math.floor(root.Position.Z / grid)
			local startKey = ix .. "," .. iy .. "," .. iz
			local cache = lastCheck[player]
			if not cache or cache.key ~= startKey or cache.version ~= buildVersion then
				local hidden = false
				if next(occupied) ~= nil and not occupied[startKey] then
					hidden = true
					local visited = { [startKey] = true }
					local qx, qz, head, count = { ix }, { iz }, 1, 1
					while head <= count and hidden do
						local x, z = qx[head], qz[head]
						head += 1
						for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
							local nx, nz = x + d[1], z + d[2]
							local key = nx .. "," .. iy .. "," .. nz
							if not visited[key] and not occupied[key] then
								visited[key] = true
								count += 1
								if count > build.EnclosureMaxCells then
									hidden = false
									break
								end
								qx[count], qz[count] = nx, nz
							end
						end
					end
				end
				lastCheck[player] = { key = startKey, version = buildVersion }
				player:SetAttribute("IsHidden", hidden)
			end
		end
	end
end