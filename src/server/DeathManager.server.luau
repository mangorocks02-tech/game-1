local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local cfg = Config.Death
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local dropRemote = remotes:WaitForChild("DropBody")
local notifyRemote = remotes:WaitForChild("Notify")

-- Nobody respawns on their own: only a revive brings a fallen player back
Players.RespawnTime = cfg.NoRespawnTime

local bodiesFolder = Instance.new("Folder")
bodiesFolder.Name = "Bodies"
bodiesFolder.Parent = workspace

local states = {} -- [fallen player] = { Body, RevivePrompt, PickUpPrompt, Carrier }
local carrying = {} -- [carrier] = fallen player

local function flatDistance(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- A living character's root part, or nil
local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and humanoid.Health > 0 and root then
		return root
	end
	return nil
end

local function inCamp(position)
	local campPosition = workspace:GetAttribute("CampPosition")
	return campPosition ~= nil and flatDistance(position, campPosition) <= Config.Camp.ClearingRadius
end

-- Puts a body down on the (flat) ground and turns its prompts back on. Reviving inside the camp is quick and full health.
local function restBody(victim, position)
	local state = states[victim]
	state.Body.Anchored = true
	state.Body.CFrame = CFrame.new(position.X, Config.Build.GroundY + Config.Camp.ClearingThickness + cfg.BodySize.Y / 2, position.Z)
	state.RevivePrompt.HoldDuration = inCamp(position) and Config.PromptHoldDuration or cfg.FieldReviveHold
	state.RevivePrompt.Enabled = true
	state.PickUpPrompt.Enabled = true
end

-- Brings a fallen player back at the given position
local function revive(victim, position, fraction)
	local state = states[victim]
	if not state or not state.Body or workspace:GetAttribute("GameOver") == true then
		return
	end
	if state.Carrier then
		carrying[state.Carrier] = nil
		state.Carrier:SetAttribute("CarryingBody", nil)
		state.Carrier = nil
	end
	state.Body:Destroy()
	state.Body = nil
	victim:SetAttribute("Down", false)
	-- Every revive (field, camp prompt or carried into camp) comes back with ReviveHunger, set before the new character exists
	-- so a starving player never takes hunger damage on the fresh character
	victim:SetAttribute("Hunger", Config.Hunger.ReviveHunger)

	victim:LoadCharacter()
	local character = victim.Character or victim.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")
	character:WaitForChild("HumanoidRootPart")
	character:PivotTo(CFrame.new(position + Vector3.new(0, cfg.ReviveHeight, 0)))
	humanoid.Health = humanoid.MaxHealth * fraction
	notifyRemote:FireAllClients(string.format(cfg.RevivedText, victim.DisplayName))
end

-- The carrier sets the body down (drop key, leaving, or dying)
local function dropBody(carrier, position)
	local victim = carrying[carrier]
	local state = victim and states[victim]
	carrying[carrier] = nil
	carrier:SetAttribute("CarryingBody", nil)
	if not state or not state.Body then
		return
	end
	state.Carrier = nil
	local weld = state.Body:FindFirstChildOfClass("WeldConstraint")
	if weld then
		weld:Destroy()
	end
	restBody(victim, position)
end

-- Everyone left in the server is down: GameManager sends the party back to the lobby
local function checkGameOver(leaving)
	local total = 0
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= leaving then
			total += 1
			if not other:GetAttribute("Down") then
				return
			end
		end
	end
	if total > 0 then
		workspace:SetAttribute("GameOver", true)
	end
end

-- The marker a fallen player leaves behind: revive prompt, pick-up prompt and a name label
local function makeBody(player, position)
	local state = states[player]

	local body = Instance.new("Part")
	body.Name = "Body_" .. player.UserId
	body.Size = cfg.BodySize
	body.Color = cfg.BodyColor
	body.Material = Enum.Material.SmoothPlastic
	body.CanCollide = false
	body.CanQuery = false
	body.CanTouch = false
	body.Massless = true

	local label = Instance.new("BillboardGui")
	label.Size = UDim2.fromOffset(cfg.LabelWidth, cfg.LabelHeight)
	label.StudsOffset = cfg.LabelOffset
	label.AlwaysOnTop = true
	label.MaxDistance = cfg.LabelDistance
	label.Parent = body

	local labelText = Instance.new("TextLabel")
	labelText.Size = UDim2.fromScale(1, 1)
	labelText.BackgroundTransparency = 1
	labelText.TextScaled = true
	labelText.Font = Enum.Font.GothamBold
	labelText.TextColor3 = cfg.LabelTextColor
	labelText.TextStrokeTransparency = cfg.LabelStrokeTransparency
	labelText.Text = string.format(cfg.LabelText, player.DisplayName)
	labelText.Parent = label

	local revivePrompt = Instance.new("ProximityPrompt")
	revivePrompt.Name = "RevivePrompt"
	revivePrompt.ObjectText = cfg.ReviveObjectText
	revivePrompt.ActionText = cfg.ReviveActionText
	revivePrompt.KeyboardKeyCode = cfg.ReviveKey
	revivePrompt.MaxActivationDistance = Config.PromptDistance
	revivePrompt.RequiresLineOfSight = false
	revivePrompt.Parent = body

	local pickUpPrompt = Instance.new("ProximityPrompt")
	pickUpPrompt.Name = "PickUpPrompt"
	pickUpPrompt.ObjectText = cfg.ReviveObjectText
	pickUpPrompt.ActionText = cfg.PickUpActionText
	pickUpPrompt.KeyboardKeyCode = cfg.PickUpKey
	pickUpPrompt.GamepadKeyCode = cfg.PickUpGamepadKey
	pickUpPrompt.HoldDuration = cfg.PickUpHold
	pickUpPrompt.UIOffset = Vector2.new(0, cfg.PickUpPromptOffset)
	pickUpPrompt.MaxActivationDistance = Config.PromptDistance
	pickUpPrompt.RequiresLineOfSight = false
	pickUpPrompt.Parent = body

	state.Body = body
	state.RevivePrompt = revivePrompt
	state.PickUpPrompt = pickUpPrompt
	restBody(player, position)
	body.Parent = bodiesFolder
	player:SetAttribute("Down", true)

	-- Revive where it lies: long hold and partial health in the field, quick and full health inside the camp
	revivePrompt.Triggered:Connect(function(reviver)
		local reviverRoot = rootOf(reviver)
		if not reviverRoot or state.Carrier or flatDistance(reviverRoot.Position, body.Position) > Config.PromptDistance + 8 then
			return
		end
		revive(player, body.Position, inCamp(body.Position) and cfg.CampReviveHealth or cfg.FieldReviveHealth)
	end)

	-- Pick up and carry: needs free bag space, one body at a time
	pickUpPrompt.Triggered:Connect(function(carrier)
		local carrierRoot = rootOf(carrier)
		if not carrierRoot or state.Carrier or workspace:GetAttribute("GameOver") == true or flatDistance(carrierRoot.Position, body.Position) > Config.PromptDistance + 8 then
			return
		end
		if carrying[carrier] then
			notifyRemote:FireClient(carrier, cfg.AlreadyCarryingText)
			return
		end
		local free = Config.BagCapacity[carrier:GetAttribute("BagTier") or Config.StartBagTier] - Config.BagUsed(carrier)
		if free < cfg.CarryBagSpace then
			notifyRemote:FireClient(carrier, string.format(cfg.NoBagSpaceText, cfg.CarryBagSpace))
			return
		end

		state.Carrier = carrier
		carrying[carrier] = player
		revivePrompt.Enabled = false
		pickUpPrompt.Enabled = false
		body.Anchored = false
		body.CFrame = carrierRoot.CFrame * cfg.CarryOffset
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = carrierRoot
		weld.Part1 = body
		weld.Parent = body
		carrier:SetAttribute("CarryingBody", player.Name)
	end)
end

local function setupPlayer(player)
	states[player] = {}
	player:SetAttribute("Down", false)

	local function watch(character)
		local humanoid = character:WaitForChild("Humanoid")
		humanoid.Died:Connect(function()
			local state = states[player]
			if not state or state.Body then
				return
			end
			local root = character:FindFirstChild("HumanoidRootPart")
			local position = root and root.Position or workspace:GetAttribute("CampPosition") or Vector3.zero
			if carrying[player] then
				dropBody(player, position)
			end
			makeBody(player, position)
			task.delay(cfg.CorpseTime, function()
				character:Destroy()
			end)
			checkGameOver()
		end)
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	setupPlayer(player)
end

Players.PlayerRemoving:Connect(function(player)
	local state = states[player]
	if carrying[player] then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		dropBody(player, root and root.Position or workspace:GetAttribute("CampPosition") or Vector3.zero)
	end
	if state and state.Body then
		if state.Carrier then
			carrying[state.Carrier] = nil
			state.Carrier:SetAttribute("CarryingBody", nil)
		end
		state.Body:Destroy()
	end
	states[player] = nil
	checkGameOver(player)
end)

dropRemote.OnServerEvent:Connect(function(player)
	local root = rootOf(player)
	if root and carrying[player] then
		dropBody(player, root.Position + root.CFrame.LookVector * cfg.DropDistance)
	end
end)

-- Carrying a body into the camp revives it at full health
while true do
	task.wait(cfg.CarryTick)
	for carrier, victim in pairs(carrying) do
		local root = rootOf(carrier)
		if root and inCamp(root.Position) then
			task.spawn(revive, victim, root.Position, cfg.CampReviveHealth)
		end
	end
end
