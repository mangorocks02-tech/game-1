local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
end

for _, name in ipairs({ "Interact", "Craft", "Attack", "Notify", "Sprint", "DropBody", "LeaveGame", "ToggleBag", "PickUp", "DropItem", "TreeChop", "Eat" }) do
	if not remotes:FindFirstChild(name) then
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotes
	end
end

-- Walk speed is decided only here: carrying a body slows you down and overrides sprinting
local function applySpeed(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if player:GetAttribute("CarryingBody") ~= nil then
		humanoid.WalkSpeed = Config.Sprint.WalkSpeed * Config.Death.CarrySpeedMultiplier
	else
		humanoid.WalkSpeed = player:GetAttribute("Sprinting") and Config.Sprint.SprintSpeed or Config.Sprint.WalkSpeed
	end
end

-- Sprint: the client reports whether it wants to sprint; the server sets the speed
remotes.Sprint.OnServerEvent:Connect(function(player, sprinting)
	if type(sprinting) == "boolean" then
		player:SetAttribute("Sprinting", sprinting)
		applySpeed(player)
	end
end)

-- Bag: the Tool is stashed on the Player (never in the Backpack). Toggling unequips any other tool, then equips the bag (pickup mode), or puts it away.
remotes.ToggleBag.OnServerEvent:Connect(function(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local heldBag = character:FindFirstChild(Config.Bag.ToolName)
	humanoid:UnequipTools()
	local stashed = player:FindFirstChild(Config.Bag.ToolName)
	if not heldBag and stashed then
		humanoid:EquipTool(stashed)
	end
end)

-- Sends players back to the lobby (a normal server of the lobby place)
local function returnToLobby(players)
	local placeId = Config.Party.LobbyPlaceId ~= 0 and Config.Party.LobbyPlaceId or game.PlaceId
	for _ = 1, Config.Party.TeleportRetries do
		if pcall(TeleportService.TeleportAsync, TeleportService, placeId, players) then
			return
		end
		task.wait(Config.Party.TeleportRetryDelay)
	end
	for _, player in ipairs(players) do
		remotes.Notify:FireClient(player, Config.Party.LeaveFailedText)
	end
end
remotes.LeaveGame.OnServerEvent:Connect(function(player)
	returnToLobby({ player })
end)

-- Everyone is down (DeathManager sets GameOver): after a short pause the party goes back to the lobby
workspace:GetAttributeChangedSignal("GameOver"):Connect(function()
	if workspace:GetAttribute("GameOver") == true then
		task.delay(Config.Death.GameOverDelay, function()
			returnToLobby(Players:GetPlayers())
		end)
	end
end)

-- Per-player inventory and tiers (attributes are written by the server only and replicate to the owner)
local function setupPlayer(player)
	player:SetAttribute("Wood", 0)
	player:SetAttribute("Scrap", 0)
	player:SetAttribute("MonsterMaterial", 0)
	player:SetAttribute("Meat", 0)
	player:SetAttribute("Seed", 0)
	player:SetAttribute("AxeTier", Config.StartAxeTier)
	player:SetAttribute("BagTier", Config.StartBagTier)
	player:SetAttribute("ArmorTier", Config.StartArmorTier)
	player:SetAttribute("Beds", 0)
	player:SetAttribute("IsSafe", false)
	player:SetAttribute("Sprinting", false)
	player:SetAttribute("Hunger", Config.Hunger.Start)
	player:GetAttributeChangedSignal("CarryingBody"):Connect(function()
		applySpeed(player)
	end)
	local function onCharacter()
		player:SetAttribute("Sprinting", false)
		applySpeed(player)

		-- A fresh bag Tool per character, stashed on the Player; it goes back there whenever it is unequipped
		local old = player:FindFirstChild(Config.Bag.ToolName)
		if old then
			old:Destroy()
		end
		local bag = Instance.new("Tool")
		bag.Name = Config.Bag.ToolName
		bag.CanBeDropped = false
		local handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Size = Config.Bag.HandleSize
		handle.Color = Config.Bag.HandleColor
		handle.Material = Enum.Material.Fabric
		handle.CanCollide = false
		handle.Massless = true
		handle.Parent = bag
		bag.Unequipped:Connect(function()
			task.defer(function()
				local backpack = player:FindFirstChildOfClass("Backpack")
				if backpack and bag.Parent == backpack then
					bag.Parent = player
				end
			end)
		end)
		bag.Parent = player

		-- Equipping any other tool (axe, future tools) puts the bag away, which ends pickup mode
		local character = player.Character
		character.ChildAdded:Connect(function(child)
			local heldBag = character:FindFirstChild(Config.Bag.ToolName)
			if child:IsA("Tool") and child.Name ~= Config.Bag.ToolName and heldBag then
				heldBag.Parent = player
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter()
	end
end
Players.PlayerAdded:Connect(setupPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	setupPlayer(player)
end

-- Hunger: drains every Tick while the player is alive and not down (DeathManager's "Down"), SprintDrainMultiplier times faster while
-- sprinting. At 0 the player starves through Humanoid:TakeDamage, so reaching 0 health goes through the normal Died -> downed flow.
local hungerCfg = Config.Hunger
task.spawn(function()
	while true do
		task.wait(hungerCfg.Tick)
		for _, player in ipairs(Players:GetPlayers()) do
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local hunger = player:GetAttribute("Hunger")
			if humanoid and humanoid.Health > 0 and player:GetAttribute("Down") ~= true and type(hunger) == "number" then
				local drain = hungerCfg.DrainPerSecond * hungerCfg.Tick
				if player:GetAttribute("Sprinting") then
					drain *= hungerCfg.SprintDrainMultiplier
				end
				hunger = math.max(0, hunger - drain)
				player:SetAttribute("Hunger", hunger)
				if hunger <= 0 then
					humanoid:TakeDamage(hungerCfg.StarveDamagePerSecond * hungerCfg.Tick)
				end
			end
		end
	end
end)

-- True when the player stands inside the radius of a lit campfire (reads workspace attributes only)
local function IsPlayerSafe(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local campPosition = workspace:GetAttribute("CampPosition")
	if not root or not campPosition or workspace:GetAttribute("CampfireLit") ~= true then
		return false
	end
	local offset = root.Position - (campPosition + Config.Camp.CampfireOffset)
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.Campfire.SafeRadius
end

local day = Config.StartDay
local nightsPlayed = 0

workspace:SetAttribute("Day", day)
workspace:SetAttribute("NightsPlayed", nightsPlayed)
workspace:SetAttribute("Night", nightsPlayed + 1)
workspace:SetAttribute("IsNight", false)
workspace:SetAttribute("SurvivorsRescued", workspace:GetAttribute("SurvivorsRescued") or 0)
workspace:SetAttribute("BedsPlaced", workspace:GetAttribute("BedsPlaced") or 0)
workspace:SetAttribute("RefinedWood", workspace:GetAttribute("RefinedWood") or 0)
workspace:SetAttribute("RefinedScrap", workspace:GetAttribute("RefinedScrap") or 0)
workspace:SetAttribute("CampfireFuel", Config.Campfire.StartFuel)
workspace:SetAttribute("CampfireLit", Config.Campfire.StartFuel > 0)

-- Day gain per night (Phase 0 formula). Republished the instant a survivor is rescued or a bed is placed / destroyed.
local function currentGain()
	return Config.DayGain(workspace:GetAttribute("SurvivorsRescued") or 0, workspace:GetAttribute("BedsPlaced") or 0)
end
local function publishGain()
	workspace:SetAttribute("DayGain", currentGain())
end
workspace:GetAttributeChangedSignal("SurvivorsRescued"):Connect(publishGain)
workspace:GetAttributeChangedSignal("BedsPlaced"):Connect(publishGain)
publishGain()

local isNight = false
local won = false
local lastBurn = workspace:GetServerTimeNow()

while true do
	local length = isNight and Config.NightLength or Config.DayLength
	local startTime = workspace:GetServerTimeNow()
	local gain = Config.BaseDayGain

	workspace:SetAttribute("IsNight", isNight)
	workspace:SetAttribute("PhaseEndTime", startTime + length)

	while true do
		local elapsed = workspace:GetServerTimeNow() - startTime

		gain = currentGain()
		workspace:SetAttribute("DayGain", gain)

		local burnNow = workspace:GetServerTimeNow()
		local fuel = workspace:GetAttribute("CampfireFuel") or 0
		if fuel > 0 then
			fuel = math.max(0, fuel - (burnNow - lastBurn))
			workspace:SetAttribute("CampfireFuel", fuel)
			workspace:SetAttribute("CampfireLit", fuel > 0)
		end
		lastBurn = burnNow

		for _, player in ipairs(Players:GetPlayers()) do
			player:SetAttribute("IsSafe", IsPlayerSafe(player))
		end

		if elapsed >= length then
			break
		end

		local progress = elapsed / length
		if isNight then
			Lighting.ClockTime = (Config.NightStartClock + (Config.NightEndClock - Config.NightStartClock) * progress) % 24
			Lighting.Brightness = Config.NightBrightness
		else
			Lighting.ClockTime = Config.DayStartClock + (Config.DayEndClock - Config.DayStartClock) * progress
			Lighting.Brightness = Config.NightBrightness + (Config.DayBrightness - Config.NightBrightness) * math.sin(progress * math.pi)
		end

		task.wait(Config.ClockTickRate)
	end

	if isNight then
		nightsPlayed += 1
		day += gain
		workspace:SetAttribute("NightsPlayed", nightsPlayed)
		workspace:SetAttribute("Night", nightsPlayed + 1)
		workspace:SetAttribute("Day", day)

		-- Win: the military finds the camp (once). The game keeps running so players can choose to play on.
		if not won and day >= Config.WinDay then
			won = true
			workspace:SetAttribute("Won", true)
			local campPosition = workspace:GetAttribute("CampPosition") or Vector3.zero
			local helicopter = Instance.new("Part")
			helicopter.Name = "MilitaryHelicopter"
			helicopter.Anchored = true
			helicopter.CanCollide = false
			helicopter.Size = Config.Win.HelicopterSize
			helicopter.Color = Config.Win.HelicopterColor
			helicopter.Position = campPosition + Vector3.new(0, Config.Win.HelicopterStartHeight, 0)
			helicopter.Parent = workspace
			TweenService:Create(helicopter, TweenInfo.new(Config.Win.HelicopterArriveTime, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = campPosition + Vector3.new(0, Config.Win.HelicopterHoverHeight, 0),
			}):Play()
		end
	end

	isNight = not isNight
end
