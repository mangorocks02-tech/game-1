local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

-- Purely cosmetic chop feedback: the server fires TreeChop(tree, chopperPosition, felled); nothing here touches gameplay
local anim = Config.TreeChopAnim
local treeChopRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("TreeChop")

local SHAKE_CYCLES = 2
local SHAKE_DECAY = 4
local BOUNCE_TIME = 0.25
local CHIP_SIZE = NumberRange.new(0.2, 0.35)
local CHIP_SPEED = NumberRange.new(8, 14)
local CHIP_LIFETIME = NumberRange.new(0.4, 0.7)
local CHIP_SPREAD = Vector2.new(35, 35)
local CHIP_GRAVITY = Vector3.new(0, -40, 0)
local LEAF_SIZE = NumberRange.new(0.3, 0.6)
local LEAF_SPEED = NumberRange.new(6, 12)
local LEAF_LIFETIME = NumberRange.new(0.8, 1.4)
local LEAF_SPREAD = Vector2.new(80, 80)
local LEAF_GRAVITY = Vector3.new(0, -15, 0)
local LEAF_DRAG = 2
local FX_CLEANUP_PADDING = 0.3

local random = Random.new()
local fxFolder = workspace:FindFirstChild("TreeFX") or Instance.new("Folder")
fxFolder.Name = "TreeFX"
fxFolder.Parent = workspace

-- Per-tree shake state: original pivot + a token so a newer hit cancels the older shake
local originals = setmetatable({}, { __mode = "k" })
local shakeTokens = setmetatable({}, { __mode = "k" })

-- Trunk bottom centre, trunk width and height (bounding box fallback if there is no Trunk)
local function trunkInfo(model)
	local trunk = model:FindFirstChild("Trunk")
	if trunk and trunk:IsA("BasePart") then
		return (trunk.CFrame * CFrame.new(0, -trunk.Size.Y / 2, 0)).Position, math.min(trunk.Size.X, trunk.Size.Z), trunk.Size.Y
	end
	local cf, size = model:GetBoundingBox()
	return cf.Position - Vector3.new(0, size.Y / 2, 0), math.min(size.X, size.Z), size.Y
end

-- Flat unit direction from the chopper to the tree (random if they overlap)
local function awayDirection(hinge, chopperPos)
	local flat = Vector3.new(hinge.X - chopperPos.X, 0, hinge.Z - chopperPos.Z)
	if flat.Magnitude < 1e-3 then
		local a = random:NextNumber(0, math.pi * 2)
		return Vector3.new(math.cos(a), 0, math.sin(a))
	end
	return flat.Unit
end

-- Positive angle tilts the top along `away` (axis = up x away)
local function tilted(original, hinge, axis, degrees)
	return CFrame.new(hinge) * CFrame.fromAxisAngle(axis, math.rad(degrees)) * CFrame.new(-hinge) * original
end

local function burst(position, direction, color, count, size, speed, lifetime, spread, acceleration, drag)
	local holder = Instance.new("Part")
	holder.Name = "ChopFX"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.lookAt(position, position + direction)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = ""
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(random:NextNumber(size.Min, size.Max))
	emitter.Speed = speed
	emitter.Lifetime = lifetime
	emitter.SpreadAngle = spread
	emitter.Acceleration = acceleration
	emitter.Drag = drag or 0
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-360, 360)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rate = 0
	emitter.Parent = holder
	holder.Parent = fxFolder
	emitter:Emit(count)
	Debris:AddItem(holder, lifetime.Max + FX_CLEANUP_PADDING)
end

local function chips(position, direction, count)
	burst(position, direction, anim.ChipColor, count, CHIP_SIZE, CHIP_SPEED, CHIP_LIFETIME, CHIP_SPREAD, CHIP_GRAVITY)
end

local function stopShake(model)
	shakeTokens[model] = nil
	local original = originals[model]
	if original then
		originals[model] = nil
		model:PivotTo(original)
	end
end

local function onHit(model, chopperPos)
	local original = originals[model] or model:GetPivot()
	stopShake(model)
	originals[model] = original
	local token = {}
	shakeTokens[model] = token

	local hinge, width, height = trunkInfo(model)
	local away = awayDirection(hinge, chopperPos)
	local axis = Vector3.yAxis:Cross(away)

	-- Chips fly off the trunk face toward the chopper, at about their height
	local chipY = math.clamp(chopperPos.Y, hinge.Y, hinge.Y + height)
	chips(Vector3.new(hinge.X, chipY, hinge.Z) - away * (width / 2), -away, anim.ChipCount)

	task.spawn(function()
		local elapsed = 0
		while elapsed < anim.ShakeTime do
			elapsed += RunService.Heartbeat:Wait()
			if shakeTokens[model] ~= token then
				return
			end
			local t = math.min(elapsed / anim.ShakeTime, 1)
			local angle = anim.ShakeAngle * math.exp(-SHAKE_DECAY * t) * math.sin(2 * math.pi * SHAKE_CYCLES * t)
			model:PivotTo(tilted(original, hinge, axis, angle))
		end
		if shakeTokens[model] == token then
			stopShake(model)
		end
	end)
end

local function onFell(model, chopperPos)
	local original = originals[model] or model:GetPivot()
	stopShake(model)

	local wasArchivable = model.Archivable
	model.Archivable = true
	local clone = model:Clone()
	model.Archivable = wasArchivable
	if not clone then
		return
	end
	clone:PivotTo(original)
	for _, inst in ipairs(clone:GetDescendants()) do
		for _, tag in ipairs(CollectionService:GetTags(inst)) do
			CollectionService:RemoveTag(inst, tag)
		end
	end
	for _, tag in ipairs(CollectionService:GetTags(clone)) do
		CollectionService:RemoveTag(clone, tag)
	end
	local parts = {}
	for _, part in ipairs(clone:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			table.insert(parts, part)
		end
	end
	clone.Parent = fxFolder

	local hinge, width = trunkInfo(clone)
	local away = awayDirection(hinge, chopperPos)
	local axis = Vector3.yAxis:Cross(away)

	task.spawn(function()
		-- Accelerating fall
		local elapsed = 0
		while elapsed < anim.FallTime do
			elapsed += RunService.Heartbeat:Wait()
			local alpha = TweenService:GetValue(math.min(elapsed / anim.FallTime, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			clone:PivotTo(tilted(original, hinge, axis, anim.FallAngle * alpha))
		end
		clone:PivotTo(tilted(original, hinge, axis, anim.FallAngle))

		-- Impact: leaf burst where the crown lands, a few chips at the base
		local leaves = clone:FindFirstChild("Leaves")
		local crown = leaves and leaves:IsA("BasePart") and leaves.Position or clone:GetBoundingBox().Position
		burst(crown, Vector3.yAxis, Config.Tree.LeavesColor, anim.LeafBurstCount, LEAF_SIZE, LEAF_SPEED, LEAF_LIFETIME, LEAF_SPREAD, LEAF_GRAVITY, LEAF_DRAG)
		chips(hinge + away * (width / 2), Vector3.yAxis, math.ceil(anim.ChipCount / 2))

		-- Small bounce
		elapsed = 0
		while elapsed < BOUNCE_TIME do
			elapsed += RunService.Heartbeat:Wait()
			local t = math.min(elapsed / BOUNCE_TIME, 1)
			clone:PivotTo(tilted(original, hinge, axis, anim.FallAngle - anim.BounceAngle * math.sin(math.pi * t)))
		end
		clone:PivotTo(tilted(original, hinge, axis, anim.FallAngle))

		-- Fade out, then remove
		task.wait(anim.FadeDelay)
		local info = TweenInfo.new(anim.FadeTime)
		for _, part in ipairs(parts) do
			TweenService:Create(part, info, { Transparency = 1 }):Play()
		end
		task.wait(anim.FadeTime)
		clone:Destroy()
	end)
end

treeChopRemote.OnClientEvent:Connect(function(model, chopperPos, felled)
	if typeof(model) ~= "Instance" or not model:IsA("Model") or not model:IsDescendantOf(workspace) or typeof(chopperPos) ~= "Vector3" then
		return
	end
	if felled then
		onFell(model, chopperPos)
	else
		onHit(model, chopperPos)
	end
end)
