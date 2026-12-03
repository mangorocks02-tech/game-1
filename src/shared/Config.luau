local Config = {}

-- Cycle
Config.DayLength = 180
Config.NightLength = 90
Config.WinDay = 99 -- reaching this Day triggers the military rescue ending (play can continue past it)
Config.MaxPlayers = 5
Config.MonsterRotationNights = 2
Config.StartDay = 1
Config.ClockTickRate = 0.25

-- Day gain per night
Config.BaseDayGain = 1
Config.DayGainPerSurvivor = 1
Config.DayGainPerBed = 1
Config.MaxBeds = 4

-- Phase 0 formula: base + survivors * perSurvivor + beds * perBed (used by GameManager and the rescue message)
function Config.DayGain(survivors, beds)
	return Config.BaseDayGain + survivors * Config.DayGainPerSurvivor + beds * Config.DayGainPerBed
end

-- Death: a dead player leaves a body. Another player can revive it where it lies (long hold, partial health) or pick it up
-- (needs CarryBagSpace free in their bag) and carry it into the camp, where it revives at full health.
-- Players.RespawnTime is set absurdly high so nobody respawns on their own; only a revive brings a player back.
Config.Death = {
	NoRespawnTime = 100000,
	CorpseTime = 1.5, -- seconds the fallen character stays before it is removed (the body marker appears at once)
	BodySize = Vector3.new(5, 1.5, 2),
	BodyColor = Color3.fromRGB(110, 70, 70),
	LabelText = "%s (down)",
	LabelWidth = 160,
	LabelHeight = 28,
	LabelOffset = Vector3.new(0, 3, 0),
	LabelDistance = 200,
	LabelTextColor = Color3.fromRGB(255, 220, 220),
	LabelStrokeTransparency = 0.4,
	ReviveKey = Enum.KeyCode.E,
	ReviveObjectText = "Fallen player",
	ReviveActionText = "Revive",
	FieldReviveHold = 8, -- seconds to hold the prompt when reviving away from camp
	FieldReviveHealth = 0.4, -- fraction of max health after a field revive
	PickUpKey = Enum.KeyCode.F,
	PickUpGamepadKey = Enum.KeyCode.ButtonR1, -- the revive prompt keeps the default gamepad button, so pick-up needs its own
	PickUpPromptOffset = 70, -- pixels the pick-up prompt sits below the revive prompt so they do not overlap
	PickUpActionText = "Pick up",
	PickUpHold = 1,
	CarryBagSpace = 10, -- free bag capacity needed to carry a body
	CarrySpeedMultiplier = 0.6, -- of the normal walk speed; carrying overrides sprinting
	CarryOffset = CFrame.new(0, 0, 1.6) * CFrame.Angles(0, 0, math.rad(90)), -- the body rides upright on the carrier's back
	CarryTick = 0.25,
	DropKey = Enum.KeyCode.G,
	DropGamepadKey = Enum.KeyCode.ButtonY,
	DropDistance = 4,
	CampReviveHealth = 1,
	ReviveHeight = 3, -- spawn this far above the revive point
	GameOverDelay = 8, -- everyone down: seconds before the party is sent back to the lobby
	RevivedText = "%s was revived.",
	NoBagSpaceText = "Not enough bag space to carry a body (need %d free).",
	AlreadyCarryingText = "You are already carrying someone.",
}

Config.DeathHud = {
	Width = 560,
	Height = 44,
	BottomOffset = 24,
	Gap = 8,
	CornerRadius = 10,
	TextSize = 18,
	PaddingX = 10,
	PaddingY = 5,
	SideMargin = 24, -- banner width = min(Width, screen width - 2 * (BagHud.PanelWidth + SideMargin)); Height is its minimum
	TextColor = Color3.fromRGB(240, 240, 240),
	DeadColor = Color3.fromRGB(120, 25, 25),
	CarryColor = Color3.fromRGB(150, 100, 30),
	DeadText = "You fell. Stay down until a teammate revives you or carries you to camp.",
	CarryText = "Carrying a fallen player. Reach the camp to revive them.",
	GameOverText = "Everyone fell. Returning to the lobby...",
	DropButtonText = "Drop body (G)",
	DropButtonWidth = 190,
	DropButtonHeight = 40,
	DropButtonColor = Color3.fromRGB(70, 70, 76),
}

-- Win: reaching Config.WinDay calls the military. A helicopter flies in over the camp and a screen offers to keep playing or leave.
Config.Win = {
	Title = "Rescued!",
	Text = "The military found your camp on Day %d.\nBest Day: %d",
	KeepPlayingText = "Keep playing",
	LeaveText = "Return to lobby",
	HelicopterSize = Vector3.new(14, 6, 24),
	HelicopterColor = Color3.fromRGB(70, 85, 60),
	HelicopterStartHeight = 400,
	HelicopterHoverHeight = 45,
	HelicopterArriveTime = 12,
}

Config.WinHud = {
	Width = 460,
	Padding = 16,
	Gap = 10,
	TitleHeight = 56,
	TextHeight = 72,
	ButtonHeight = 42,
	CornerRadius = 14,
	BackgroundColor = Color3.fromRGB(24, 34, 28),
	BackgroundTransparency = 0.1,
	TitleColor = Color3.fromRGB(255, 226, 120),
	TextColor = Color3.fromRGB(240, 245, 240),
	KeepColor = Color3.fromRGB(70, 130, 80),
	LeaveColor = Color3.fromRGB(60, 110, 160),
	ButtonTextColor = Color3.fromRGB(255, 255, 255),
}

-- Persistent stat: the best Day each player has reached (DataStore, one number per player)
Config.Save = {
	StoreName = "BestDay_v1",
	KeyPrefix = "Player_",
	StatName = "Best Day", -- leaderboard column
	Retries = 3,
	RetryDelay = 2,
}

-- Lobby and party. The lobby is an ordinary (non-reserved) server of this place and runs only the party scripts.
-- A started party is teleported to its own reserved server, which runs the game scripts. A place id of 0 means "this place".
-- LobbyInStudio makes Studio playtests show the lobby instead of the game (teleports never work inside Studio).
Config.Party = {
	GamePlaceId = 0,
	LobbyPlaceId = 0,
	LobbyInStudio = false,
	MinSize = 1,
	MaxSize = Config.MaxPlayers,
	TeleportRetries = 3,
	TeleportRetryDelay = 2,
	StartFailedText = "Could not start the game. Try again in a moment.",
	LeaveFailedText = "Could not return to the lobby right now.",
	LobbyPlatformSize = Vector3.new(120, 2, 120),
	LobbyPlatformColor = Color3.fromRGB(86, 110, 58),
	LobbySpawnSize = Vector3.new(12, 1, 12),
}

-- True on the lobby server: every game script and the game HUD stand down there
Config.IsLobby = game.PrivateServerId == "" and (Config.Party.LobbyInStudio or not game:GetService("RunService"):IsStudio())

Config.PartyHud = {
	Width = 420,
	Padding = 14,
	Gap = 8,
	RowHeight = 38,
	ButtonHeight = 40,
	CornerRadius = 12,
	BackgroundColor = Color3.fromRGB(24, 24, 28),
	BackgroundTransparency = 0.15,
	TextColor = Color3.fromRGB(240, 240, 240),
	ButtonColor = Color3.fromRGB(70, 120, 70),
	LeaveColor = Color3.fromRGB(150, 70, 70),
	StartColor = Color3.fromRGB(60, 150, 210),
	TitleText = "Forest Survival - Lobby",
	TitleHeight = 36,
	EmptyText = "No parties yet. Create one!",
	IdleText = "Create a party or join one (1-%d players).",
	PartyText = "Your party: %s (%d/%d)",
	RowText = "%s's party (%d/%d)",
	CreateText = "Create party",
	LeaveText = "Leave party",
	StartText = "Start game",
	JoinText = "Join",
	JoinWidth = 70,
	ListHeight = 220,
}

-- Lighting
Config.DayStartClock = 6
Config.DayEndClock = 18
Config.NightStartClock = 18
Config.NightEndClock = 30
Config.DayBrightness = 3
Config.NightBrightness = 0.4

-- World
Config.MapSize = 2048
Config.ChunkSize = 64
Config.GroundTileSize = 256
Config.GroundThickness = 4
Config.GroundColor = Color3.fromRGB(86, 110, 58)
Config.SeedOverride = 0
Config.MaxSeed = 2147483647
Config.LoadRadius = 256
Config.UnloadRadius = 320
Config.ChunksPerTick = 6
Config.WorldTickRate = 0.5
Config.TreesPerChunkMin = 2
Config.TreesPerChunkMax = 5
Config.ScrapPerChunkMin = 0
Config.ScrapPerChunkMax = 2

Config.Tree = {
	TrunkWidth = 2,
	HeightMin = 10,
	HeightMax = 18,
	LeavesSizeMin = 8,
	LeavesSizeMax = 12,
	TrunkColor = Color3.fromRGB(92, 64, 40),
	LeavesColor = Color3.fromRGB(46, 120, 52),
}

-- Seeds (WorldGen). Chopped trees and looted scrap piles never come back on their own (chunks remember them for the session):
-- new trees only come from seeds. A felled tree drops one Seed item (Config.Bag) with DropChance. A Seed lying untouched for
-- PlantDelay seconds plants itself if it rests on the world floor (not on a build piece or anything else), outside the camp
-- clearing (Camp.ClearingRadius) and at least TreeSpacing from every other tree; otherwise it stays an item and tries again
-- after another PlantDelay. The sapling grows linearly from SaplingScale to a full tree over GrowTime and can only be chopped
-- once fully grown; then it is an ordinary tree (same health, logs and seed chance).
Config.Seed = {
	DropChance = 0.3, -- chance a felled tree also drops one Seed
	PlantDelay = 60, -- seconds on the ground before a Seed plants itself; restarts whenever it is dropped / spawned again
	GrowTime = 180, -- seconds from sapling to full-size tree
	SaplingScale = 0.15, -- start size relative to a full tree
	TreeSpacing = 4, -- studs (horizontal) a seed must be from any tree trunk to plant; must stay below Config.ChunkSize
	GroundCheckDepth = 2, -- the floor must be within this many studs below the seed's centre
	GrowTick = 0.5, -- seconds between sapling growth updates
}

-- Client-only chop visuals (TreeChopFX): shake per hit, fall when felled. Angles in degrees, times in seconds.
Config.TreeChopAnim = {
	ShakeAngle = 5,
	ShakeTime = 0.4,
	ChipCount = 10,
	ChipColor = Config.Tree.TrunkColor,
	LeafBurstCount = 25,
	FallAngle = 85,
	FallTime = 1.1,
	BounceAngle = 4,
	FadeDelay = 0.8,
	FadeTime = 0.6,
}

Config.Scrap = {
	SizeMin = 2,
	SizeMax = 3.5,
	Color = Color3.fromRGB(130, 130, 138),
}

Config.Camp = {
	EdgeInset = 96,
	ClearingRadius = 48,
	ClearingThickness = 0.2,
	ClearingColor = Color3.fromRGB(120, 100, 70),
	CampfireSize = Vector3.new(3, 1.5, 3),
	CampfireOffset = Vector3.new(0, 0, 0),
	CampfireColor = Color3.fromRGB(230, 110, 40),
	-- Production line: hopper/grinder -> chute -> intake bin -> crafting bench, built by WorldGen from plain parts.
	-- Offsets are from the camp centre (world axes). The line runs from the grinder to the bench; every station's front
	-- (and the bench display) faces the camp-centre side of that line. Keep it clear of the campfire and the spawn.
	GrinderOffset = Vector3.new(18, 0, -9), -- centre of the grinder footprint on the ground
	GrinderSize = Vector3.new(6, 3, 6), -- footprint (X/Z) and hopper rim height (Y). The rim must stay below a dropped
	-- item's spawn height (the HumanoidRootPart, ~3.2 above the clearing) so the drop key lands items inside the hopper.
	GrinderBaseHeight = 2.2, -- stone/iron base box; the funnel runs from its top up to the rim, the drums sit on it
	GrinderThroatInset = 1.2, -- the funnel narrows by this much per side from the rim down to the base top
	GrinderDrumRadius = 0.55,
	GrinderOutletHeight = 1.85, -- centre height of the outlet on the bench side, where the chute starts
	CraftingTableOffset = Vector3.new(18, 0, 4), -- centre of the bench footprint
	CraftingTableSize = Vector3.new(8, 3.2, 4), -- length along the line, top height, depth (front to back)
	BackBoardHeight = 3.9, -- tool rack / back board standing on the bench's far side; it carries the display
	IntakeBinSize = Vector3.new(3, 0.7, 3), -- open bin on the bench end facing the grinder (along, height, depth)
	IntakeBinGap = 0.4, -- studs between the bench end and the bin
	ChuteWidth = 1.6, -- plank trough from the grinder outlet down into the bin
	ChuteEndHeight = 0.85, -- trough floor height where it ends over the bin
	StationStoneColor = Color3.fromRGB(88, 92, 98),
	StationWoodColor = Color3.fromRGB(86, 60, 40), -- weathered planks
	StationDarkWoodColor = Color3.fromRGB(52, 38, 27), -- legs, posts, frames
	StationIronColor = Color3.fromRGB(34, 34, 38), -- bands, straps, vice
	StationSteelColor = Color3.fromRGB(70, 72, 80), -- drums, vice jaws
	PlankColor = Color3.fromRGB(156, 112, 66), -- refined wood pieces (bin stacks, chute)
	IngotColor = Color3.fromRGB(150, 152, 160), -- refined scrap pieces (bin stacks, chute)
	SpawnSize = Vector3.new(16, 1, 16),
	SpawnOffset = Vector3.new(0, 0, 24),
	SpawnTransparency = 1,
	SpawnDuration = 0,
}

-- HUD
Config.Hud = {
	Width = 300,
	Height = 64,
	TopOffset = 12,
	Padding = 12,
	IconSize = 44,
	DayTextSize = 24,
	InfoTextSize = 16,
	CornerRadius = 12,
	BackgroundTransparency = 0.35,
	DayBackground = Color3.fromRGB(255, 214, 102),
	NightBackground = Color3.fromRGB(28, 34, 72),
	DayText = Color3.fromRGB(40, 30, 10),
	NightText = Color3.fromRGB(235, 240, 255),
	DayIcon = "☀️",
	NightIcon = "🌙",
}

-- Resources & tiers
Config.StartAxeTier = 1
Config.StartBagTier = 1
Config.StartArmorTier = 1
Config.AxeHitsToChop = { 6, 4, 3 }
Config.TreeHealth = 12 -- must divide evenly by every AxeHitsToChop value
Config.AxeSwingCooldown = { 0.8, 0.6, 0.45 }
Config.AxeToolName = "Axe" -- the Tool in StarterPack; clicking a tree or cultist while holding it plays the tool slash animation
Config.BagCapacity = { 20, 40, 80 }
Config.ArmorDamageReduction = { 0.1, 0.25, 0.4 }
Config.InteractRange = 12
Config.ClickRayLength = 64
Config.WoodPerTree = 3
Config.ScrapPerPile = 2

Config.InventoryHud = {
	-- Left stack: vitals (health / hunger bars and the eat button). The old inventory panel is gone: resource counts and
	-- bag fill are on the bag button / bag panel, tiers and beds on the crafting panel, the campfire timer on the campfire gauge.
	Width = 240,
	VitalsRowHeight = 24,
	VitalsIconSize = 26,
	VitalsGap = 6,
	EatButtonSize = 40,
	LeftOffset = 12,
	BottomOffset = 12,
	-- Touch-only devices: the thumbstick owns the bottom-left, so the stack sits top-left, scaled down
	TouchTopOffset = 12,
	TouchScale = 0.85,
	-- Info line at the top of the crafting panel: tier icon + "T1" pairs (axe / bag / armor), then bed icon + beds text
	InfoHeight = 22,
	InfoIconSize = 20,
	InfoTextSize = 15,
	InfoGap = 14,
	InfoPairGap = 4,
}

-- Bag: a Tool the server keeps out of the Backpack. ToggleKey / the bag button equips it (any other tool is unequipped) = pickup mode:
-- click a dropped item to put it in the bag. DropKey drops the item that went in last (last in, first out).
-- This is the ONLY way to pick things up: trees and cultists drop items on the ground, and scrap piles are picked up directly while holding the bag.
-- To add a new droppable: add its attribute name to ItemTypes, add an entry in Items, add "Name: 0" to the player setup in GameManager,
-- and fire ServerStorage.SpawnItem:Fire(itemType, position[, velocity]) from the script that drops it. Bag contents are the Player attributes in ItemTypes.
Config.Bag = {
	ToolName = "Bag",
	ToggleKey = Enum.KeyCode.B,
	DropKey = Enum.KeyCode.Q,
	ItemTypes = { "Wood", "Scrap", "MonsterMaterial", "Meat", "Seed" },
	PickUpRange = 14,
	DropDistance = 4,
	DropUpSpeed = 10,
	ScatterSpeed = 8, -- sideways speed of logs flying out of a felled tree
	ResourceSpawnHeight = 3, -- where logs / scrap appear above a felled tree or scrap pile
	DropCooldown = 0.15,
	SettleTime = 3, -- seconds before a dropped item is anchored where it landed
	ItemLifetime = 300,
	MaxDropped = 300, -- the oldest dropped item disappears past this many
	FullText = "Your bag is full.",
	HandleSize = Vector3.new(1.4, 1.6, 0.8),
	HandleColor = Color3.fromRGB(120, 85, 50),
	Items = {
		Wood = { Name = "Log", Size = Vector3.new(0.8, 0.8, 3), Color = Color3.fromRGB(110, 78, 48), Material = Enum.Material.Wood },
		Scrap = { Name = "Scrap", Size = Vector3.new(1.4, 0.8, 1.4), Color = Color3.fromRGB(130, 130, 138), Material = Enum.Material.CorrodedMetal },
		MonsterMaterial = { Name = "Monster Material", Size = Vector3.new(1, 1, 1), Color = Color3.fromRGB(110, 60, 130), Material = Enum.Material.Slate },
		Meat = { Name = "Meat", Size = Vector3.new(1.2, 0.8, 1.6), Color = Color3.fromRGB(170, 60, 60), Material = Enum.Material.SmoothPlastic },
		Seed = { Name = "Seed", Size = Vector3.new(0.6, 0.6, 0.6), Color = Color3.fromRGB(110, 115, 50), Material = Enum.Material.SmoothPlastic },
	},
}

-- Total items a player carries (counts toward BagCapacity)
function Config.BagUsed(player)
	local used = 0
	for _, itemType in ipairs(Config.Bag.ItemTypes) do
		used += player:GetAttribute(itemType) or 0
	end
	return used
end

Config.BagHud = {
	RightOffset = 12,
	BottomOffset = 12,
	ButtonWidth = 150,
	ButtonHeight = 44,
	IconSize = 26,
	PanelWidth = 230,
	PanelGap = 6,
	Padding = 8,
	TextSize = 15,
	MaxRuns = 8,
	DropButtonHeight = 34,
	CountHeight = 28, -- bag panel: one count chip (icon + number) per item type
	CountIconSize = 24,
	CountTextSize = 18,
	CraftClearance = 12, -- an open crafting panel moves left so it ends this far before an open right-side panel
	CornerRadius = 10,
	OffColor = Color3.fromRGB(90, 90, 98),
	OnColor = Color3.fromRGB(200, 140, 40),
	DropColor = Color3.fromRGB(150, 70, 70),
	PanelColor = Color3.fromRGB(24, 24, 28),
	PanelTransparency = 0.2,
	TextColor = Color3.fromRGB(240, 240, 240),
	FullColor = Color3.fromRGB(255, 110, 110),
	ButtonText = "Bag (%s)  %d / %d",
	PanelTitle = "Pickup mode: click a dropped item",
	NextTag = "  (next out)",
	EmptyText = "Empty",
	MoreText = "...",
	DropText = "Drop last item (%s)",
	ScrapPileLabel = "Scrap Pile",
	HighlightRange = 30, -- while holding the bag, dropped items this close get an outline and a name
	HighlightColor = Color3.fromRGB(255, 255, 255),
	HighlightInRangeColor = Color3.fromRGB(120, 255, 140), -- close enough to pick up (Config.Bag.PickUpRange)
	HighlightFillTransparency = 0.7,
	HighlightOutlineTransparency = 0,
	LabelWidth = 130,
	LabelHeight = 24,
	LabelOffset = Vector3.new(0, 2, 0),
	LabelTextColor = Color3.fromRGB(255, 255, 255),
}

-- Camp stations
Config.PromptDistance = 12
Config.PromptHoldDuration = 0

-- Grinder: no prompt. It is a hopper: a dropped item (Config.Bag) whose bounds touch the catch volume (the footprint, from the base
-- top up to CatchHeight above the rim) is checked every CheckInterval. Wood / Scrap are eaten and add refined resources to the shared
-- camp pool; anything else is thrown back out of the hopper (never toward the chute) and stays an item.
Config.Grinder = {
	RefinedWoodPerWood = 1,
	RefinedScrapPerScrap = 1,
	CatchHeight = 8, -- studs above the rim
	CheckInterval = 0.2, -- seconds between catch-volume checks (5 Hz)
	ConsumeTime = 0.3, -- eaten items shrink and sink into the hopper this long before they are destroyed
	ConsumeSink = 1.2,
	IdleSpinSpeed = 1.2, -- drum speed, radians per second
	GrindSpinSpeed = 14,
	GrindSpinTime = 1, -- seconds of fast spin after each grind
	FxTime = 0.5, -- seconds the chip / spark particles run after each grind
	ChipColor = Color3.fromRGB(150, 104, 60), -- ground wood
	SparkColor = Color3.fromRGB(255, 150, 50), -- ground scrap
	SlideTime = 0.6, -- a plank / ingot slides down the chute into the bin
	RejectSpeed = 16, -- sideways speed of a rejected item
	RejectUpSpeed = 28,
	RejectRecheck = 1, -- seconds before a thrown-out item can be checked again
}

Config.Campfire = {
	ObjectText = "Campfire",
	ActionText = "Add Wood",
	FuelPerWood = 90, -- seconds of burn time per wood
	MaxFuel = 900, -- seconds, cap on stored fuel
	StartFuel = 180,
	WoodPerAdd = 1,
	SafeRadius = 40,
	LightRange = 60,
	LightBrightness = 3,
	LightColor = Color3.fromRGB(255, 160, 70),
	FireSize = 8,
	FireHeat = 10,
	FireColor = Color3.fromRGB(255, 140, 40),
	FireSecondaryColor = Color3.fromRGB(255, 70, 20),
}

Config.CraftingTable = {
	ObjectText = "Crafting Table",
	ActionText = "Craft",
	CraftRange = 16,
	StackPerPart = 5, -- the intake bin shows one plank / ingot per this many refined wood / scrap (rounded up)
	StackMax = 6, -- per stack
	-- Server SurfaceGui on the back board's camp-facing face (Figma "Crafting Bench Display", 300 design px wide).
	-- The board is DesignWidth / PixelsPerStud studs wide; its height follows the layout below.
	Display = {
		DesignWidth = 300,
		PixelsPerStud = 60,
		CornerRadius = 12,
		StrokeThickness = 2,
		StrokeColor = Color3.fromHex("5C3C24"),
		GradientTop = Color3.fromHex("26201A"),
		GradientBottom = Color3.fromHex("16130F"),
		PaddingX = 16,
		PaddingTop = 12,
		PaddingBottom = 14,
		Gap = 10,
		HeaderIconSize = 18,
		HeaderIconGap = 8,
		HeaderText = "CRAFTING BENCH",
		HeaderTextSize = 13,
		HeaderColor = Color3.fromHex("E8792B"),
		DividerColor = Color3.fromHex("5C3C24"),
		RowGap = 8,
		RowColor = Color3.fromHex("0C0A08"),
		RowTransparency = 0.3, -- 70% opacity
		RowCornerRadius = 8,
		RowPaddingX = 10,
		RowPaddingY = 8,
		RowIconSize = 32,
		RowIconGap = 10,
		LabelTextSize = 11,
		LabelColor = Color3.fromHex("A89584"),
		CountWidth = 90,
		CountTextSize = 24,
		CountColor = Color3.fromHex("F2E6D8"),
		WoodLabel = "REFINED WOOD",
		ScrapLabel = "REFINED SCRAP",
		HintText = "Drop wood & scrap into the grinder",
		HintTextSize = 11,
		HintHeight = 14,
		HintColor = Color3.fromHex("A89584"),
		BumpScale = 1.15, -- the count pops to this scale and eases back to 1 when it changes
		BumpTime = 0.25,
	},
}

-- Costs: RefinedWood / RefinedScrap come from the shared camp pool, MonsterMaterial from the crafter's bag.
-- Axe/Bag/Armor are keyed by the tier they upgrade TO.
Config.Recipes = {
	Axe = {
		[2] = { RefinedWood = 6, RefinedScrap = 3, MonsterMaterial = 0 },
		[3] = { RefinedWood = 14, RefinedScrap = 8, MonsterMaterial = 3 },
	},
	Bag = {
		[2] = { RefinedWood = 8, RefinedScrap = 2, MonsterMaterial = 0 },
		[3] = { RefinedWood = 16, RefinedScrap = 6, MonsterMaterial = 3 },
	},
	Armor = {
		[2] = { RefinedWood = 4, RefinedScrap = 8, MonsterMaterial = 1 },
		[3] = { RefinedWood = 10, RefinedScrap = 16, MonsterMaterial = 4 },
	},
	Bed = { RefinedWood = 10, RefinedScrap = 5, MonsterMaterial = 0 },
}

Config.CraftHud = {
	Width = 360,
	RowHeight = 32,
	Padding = 8,
	Gap = 6,
	CornerRadius = 12,
	BackgroundColor = Color3.fromRGB(24, 24, 28),
	BackgroundTransparency = 0.2,
	TextColor = Color3.fromRGB(240, 240, 240),
	ButtonColor = Color3.fromRGB(70, 120, 70),
	DisabledColor = Color3.fromRGB(70, 70, 76),
}

-- Monsters. One main monster is active per night, chosen from this list and rotating every MonsterRotationNights.
-- Damage defaults to MonsterDamage (before armor). Slash is each monster's "normal attack" and sizes build health below.
Config.MonsterDamage = 40

Config.MonsterAI = {
	AiTick = 0.1,
	RepathInterval = 0.6,
	WaypointSpacing = 4,
	WaypointReach = 4,
	PieceLabel = "BuildPiece", -- pathfinding label for building pieces (passable at a cost, so monsters break through)
	PieceNavCost = 40, -- a path through a piece costs this much per stud, so monsters walk around when they can
	SpawnDistance = 160,
	SpawnSpread = 70, -- degrees either side of straight toward the map centre
	SpawnEdgeMargin = 64,
	ProbeDepth = 3, -- how far in front of its body a monster looks for a piece in its way
	ProbeHeightScale = 0.8,
	DashStep = 0.05,
	StuckCheckTime = 0.4,
	StuckDistance = 1,
	HitHeight = 10,
	DuskWarningTime = 25, -- seconds before nightfall
	WarningCheckRate = 0.5,
	NewMonsterText = "%s is coming tonight. Something new walks the forest.",
	ReturnMonsterText = "%s returns at nightfall.",
}

Config.Monsters = {
	{
		Name = "Moder",
		BodySize = Vector3.new(5, 9, 4),
		HeadSize = 3.5,
		HipHeight = 1,
		Color = Color3.fromRGB(70, 45, 45),
		WindUpColor = Color3.fromRGB(210, 40, 40),
		WalkSpeed = 15,
		AgentRadius = 3,
		AgentHeight = 9,
		-- Personality
		DetectRange = 700,
		RetargetInterval = 1.5,
		BreaksWalls = true,
		ChargeChance = 0.6, -- chance, each roll, that it wants to charge when a target is in charge range
		ChargeRollInterval = 2,
		Slash = { Range = 8, ArcDegrees = 120, WindUp = 0.6, Cooldown = 1.6, PieceDamageMultiplier = 1 },
		Charge = {
			MinRange = 14,
			MaxRange = 50,
			WindUp = 1.2,
			AimLockTime = 0.3, -- it stops tracking you this long before it dashes
			DashSpeed = 55,
			DashDistance = 60,
			HitRadius = 4,
			Cooldown = 7,
			RecoverTime = 1.5,
			WallStunTime = 3,
			PieceDamageMultiplier = 4,
		},
	},
}

-- Noise: what players do that the Skeletal Wendigo can hear. Chopping and building are reported by WorldGen / BuildServer;
-- jumping and sprinting are read from the Humanoid by MonsterManager.
Config.Noise = {
	CheckRate = 0.1,
	SprintSpeed = 18, -- running on the ground faster than this (studs/s) counts as sprinting
	SprintInterval = 0.6, -- seconds between sprint noises while running
	-- Fraction of a listener's hearing radius that each noise carries
	Loudness = { Sprint = 0.6, Jump = 0.5, Chop = 1, Build = 0.8 },
}

-- Sprint: press Key (PC) to toggle it, hold GamepadKey (console), or tap the on-screen button (touch, toggles). The server applies the speed.
-- SprintSpeed must stay above Config.Noise.SprintSpeed so sprinting makes noise.
Config.Sprint = {
	Key = Enum.KeyCode.LeftControl,
	GamepadKey = Enum.KeyCode.ButtonL3,
	WalkSpeed = 16,
	SprintSpeed = 24,
	Button = {
		Text = "Sprint",
		Size = 72,
		IconSize = 38,
		TextSize = 11,
		RightOffset = 40,
		BottomOffset = 190,
	},
}

-- Shift lock: Keys (PC) or the on-screen button (touch) toggle it. While on, the mouse locks to the centre of the screen,
-- the camera sits over the shoulder (CameraOffset) and the character turns to face where the camera looks.
-- StarterPlayer.EnableMouseLockOption is off so Roblox's built-in shift lock does not fight this one.
Config.ShiftLock = {
	Keys = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
	CameraOffset = Vector3.new(1.75, 0, 0),
	Button = {
		Text = "Lock",
		Size = 72,
		IconSize = 38,
		TextSize = 11,
		RightOffset = 124, -- just left of the Sprint button
		BottomOffset = 190,
	},
}

-- Skeletal Wendigo: blind, it only reacts to noise. It is not part of the nightly Config.Monsters rotation:
-- now and then, at night, one appears near a random player and walks to whatever it hears.
Config.Wendigo = {
	Name = "Skeletal Wendigo",
	BodySize = Vector3.new(4, 11, 3),
	HeadSize = 3,
	HipHeight = 1,
	Color = Color3.fromRGB(215, 210, 195),
	WindUpColor = Color3.fromRGB(190, 40, 40),
	WalkSpeed = 26, -- faster than the Moder
	AgentRadius = 3,
	AgentHeight = 11,
	Blind = true,
	BreaksWalls = true,
	-- Hearing
	HearingRadius = 140, -- a noise of loudness 1 is heard from this far away
	ArriveDistance = 6, -- counts as having reached the noise this close to it
	LingerTime = 4, -- seconds it stays at the spot before forgetting the noise
	NoiseMemory = 25, -- it forgets a noise after this long even if it never got there
	Slash = { Range = 14, ArcDegrees = 150, WindUp = 0.35, Cooldown = 1.1, PieceDamageMultiplier = 1.5 },
	-- Spawning
	SpawnInterval = 45, -- seconds between spawn rolls at night
	SpawnChance = 0.4, -- chance each roll (never more than one at a time)
	SpawnMinDistance = 70, -- from the chosen player
	SpawnMaxDistance = 130,
	SpawnCampMargin = 20, -- keeps spawns this far outside the campfire's safe radius
	SpawnTries = 10,
}

-- Cultists: weak roamers. Unlike the main monsters they can be killed (click with the axe) and they drop Monster Material.
-- While the campfire is lit they keep out of its light. They only exist near players, like the world chunks.
Config.Cultist = {
	Name = "Cultist",
	BodySize = Vector3.new(2, 4, 1.5),
	HeadSize = 1.6,
	HipHeight = 1,
	Color = Color3.fromRGB(70, 40, 85),
	HeadColor = Color3.fromRGB(215, 190, 170),
	WindUpColor = Color3.fromRGB(200, 60, 60),
	Health = 30,
	WalkSpeed = 12, -- chasing
	WanderSpeed = 7,
	AgentRadius = 2,
	AgentHeight = 5,
	-- Population
	MaxTotal = 12,
	MaxPerPlayer = 3,
	SpawnInterval = 4,
	SpawnMinDistance = 90,
	SpawnMaxDistance = 200,
	DespawnDistance = 320,
	EdgeMargin = 64,
	-- Behaviour
	AiTick = 0.15,
	AggroRange = 55,
	RetargetInterval = 1,
	RepathInterval = 0.8,
	WaypointReach = 3,
	WaypointSpacing = 4,
	WanderRadius = 40,
	WanderMinWait = 3,
	WanderMaxWait = 8,
	StuckCheckTime = 1.5,
	StuckDistance = 1,
	CampAvoidMargin = 6, -- stays this far outside the lit campfire's safe radius
	-- Melee
	AttackRange = 5,
	WindUp = 0.5,
	Cooldown = 1.4,
	Damage = 10, -- before armor
	HitHeight = 6,
	-- Player axe hit (the same swing cooldown as chopping trees) and loot
	AxeDamage = { 10, 15, 30 },
	MaterialDropMin = 1,
	MaterialDropMax = 2,
}

-- Survivors: placed once at random map locations, recruited with a prompt, they follow the player to camp
Config.Survivors = {
	Count = 6,
	MinCampDistance = 300,
	MinSpacing = 150,
	EdgeMargin = 120,
	BodySize = Vector3.new(2, 4, 1.5),
	HeadSize = 1.6,
	HipHeight = 1,
	Color = Color3.fromRGB(70, 120, 160),
	HeadColor = Color3.fromRGB(235, 205, 180),
	WalkSpeed = 20,
	AgentRadius = 2,
	AgentHeight = 5,
	ObjectText = "Survivor",
	ActionText = "Follow me",
	PromptHoldDuration = 0.5,
	FollowDistance = 8,
	TeleportDistance = 80,
	FollowTick = 0.25,
	RepathInterval = 1,
	WaypointReach = 3,
	WaypointSpacing = 4,
	LabelDistance = 150,
	LabelText = "Survivor",
	SafeLabelText = "Rescued",
	RescuedText = "A survivor has been rescued: +%d days per night",
}

-- Building. Piece Size is in grid cells as (width, height, thickness): the "3x1x3" pieces are 3 wide, 3 tall, 1 thick.
-- Cost.Resource is a player attribute: wood pieces use Wood, metal pieces use Scrap (there is no separate metal resource yet).
local worstMonsterDps = 0
for _, monster in ipairs(Config.Monsters) do
	local slash = monster.Slash
	worstMonsterDps = math.max(worstMonsterDps, (slash.Damage or Config.MonsterDamage) * slash.PieceDamageMultiplier / (slash.WindUp + slash.Cooldown))
end

Config.Build = {
	GridSize = 2, -- studs per cell
	GroundY = 0,
	GroundEpsilon = 0.05,
	Reach = 30, -- max horizontal distance from the player to a placed piece
	PlaceCooldown = 0.2,
	MaxPieces = 600,
	OverlapShrink = 0.3, -- must exceed Camp.ClearingThickness so pieces can sit on the camp clearing
	SnapTolerance = 0.5, -- how close a piece must touch another piece to count as supported
	RotateStep = 90,
	OpenTransparency = 0.7,
	OpenText = "Open",
	CloseText = "Close",
	NightSurvivalMargin = 1.25,
	GateHealthMultiplier = 0.75,
	MetalHealthMultiplier = 3,
	EnclosureMaxCells = 2500, -- a flood fill larger than this counts as open ground
	HiddenCheckRate = 0.5,
	CampPlaceRadius = Config.Camp.ClearingRadius, -- CampOnly pieces (beds) must be centred inside this radius of the camp
	BedHealthMultiplier = 0.5,
	ToggleKey = Enum.KeyCode.V, -- B is the bag
	RotateKey = Enum.KeyCode.R,
	ValidColor = Color3.fromRGB(80, 255, 120),
	InvalidColor = Color3.fromRGB(255, 70, 70),
	GhostTransparency = 0.5,
}

-- Wood wall health = worst single-monster damage over one full night, plus a margin
local woodWallHealth = math.ceil(worstMonsterDps * Config.NightLength * Config.Build.NightSurvivalMargin)

Config.Build.PieceOrder = { "WoodWall", "WoodGate", "MetalWall", "MetalDoor", "Bed" }
Config.Build.Pieces = {
	WoodWall = {
		DisplayName = "Wood Wall",
		Size = Vector3.new(3, 3, 1),
		Cost = { Resource = "Wood", Amount = 3 },
		Health = woodWallHealth,
		Openable = false,
		Color = Color3.fromRGB(150, 105, 60),
		Material = Enum.Material.Wood,
	},
	WoodGate = {
		DisplayName = "Wood Gate",
		Size = Vector3.new(3, 3, 1),
		Cost = { Resource = "Wood", Amount = 5 },
		Health = math.ceil(woodWallHealth * Config.Build.GateHealthMultiplier),
		Openable = true,
		Color = Color3.fromRGB(120, 80, 40),
		Material = Enum.Material.WoodPlanks,
	},
	MetalWall = {
		DisplayName = "Metal Wall",
		Size = Vector3.new(3, 3, 1),
		Cost = { Resource = "Scrap", Amount = 3 },
		Health = woodWallHealth * Config.Build.MetalHealthMultiplier,
		Openable = false,
		Color = Color3.fromRGB(140, 145, 155),
		Material = Enum.Material.Metal,
	},
	MetalDoor = {
		DisplayName = "Metal Door",
		Size = Vector3.new(3, 3, 1),
		Cost = { Resource = "Scrap", Amount = 5 },
		Health = math.ceil(woodWallHealth * Config.Build.MetalHealthMultiplier * Config.Build.GateHealthMultiplier),
		Openable = true,
		Color = Color3.fromRGB(95, 100, 110),
		Material = Enum.Material.DiamondPlate,
	},
	-- Beds cost one crafted bed from the player's inventory (the Beds attribute), only go inside the camp radius,
	-- and each placed one raises BedsPlaced (capped at MaxBeds). Destroyed beds lower it again and refund nothing.
	Bed = {
		DisplayName = "Bed",
		Size = Vector3.new(2, 1, 3),
		Cost = { Resource = "Beds", Amount = 1, Label = "Bed" },
		Health = math.ceil(woodWallHealth * Config.Build.BedHealthMultiplier),
		Openable = false,
		Seals = false, -- a bed does not wall anything off for the shelter check
		CampOnly = true,
		CountAttribute = "BedsPlaced",
		MaxCount = Config.MaxBeds,
		Color = Color3.fromRGB(170, 70, 80),
		Material = Enum.Material.Fabric,
	},
}

Config.BuildHud = {
	Width = 190,
	ButtonHeight = 40,
	Gap = 6,
	Padding = 8,
	RightOffset = 12,
	TopOffset = 84, -- the build toggle sits top-right; the build bar (on touch: the bag button, then the open panel) stacks under it
	DesktopBottomReserve = 70, -- right-side panels end this far above the HUD bottom (bag button)
	-- Round Sprint / Lock buttons shown (any touch screen): the build bar and bag panel open in a column left of the
	-- round-button / jump zone, from TopOffset down to PanelBottomOffset above the bottom, scrolling when needed
	PanelZoneRight = 210, -- the column's right edge is this far from the screen's right edge
	PanelBottomOffset = 12,
	PanelMinWidth = 180, -- panels narrow (down to this) rather than reach the left stack
	PanelClearance = 8, -- kept between the panel column and the left stack / top banners / death banner, and above the round buttons
	-- Touch-only: compact build / bag buttons (icon + short label) stacked top-right at TopOffset and TopOffset + 60
	-- (raised, never above 12, when a short screen would bring them onto the round buttons)
	TouchButtonHeight = 52,
	TouchButtonGap = 8,
	ToggleWidth = 170,
	ToggleHeight = 48,
	ToggleIconSize = 28,
	TextColor = Color3.fromRGB(240, 240, 240),
	NormalColor = Color3.fromRGB(70, 120, 70),
	SelectedColor = Color3.fromRGB(60, 150, 210),
	DisabledColor = Color3.fromRGB(70, 70, 76),
	ToggleOffColor = Color3.fromRGB(90, 90, 98),
	ToggleOnColor = Color3.fromRGB(200, 140, 40),
}

Config.MonsterHud = {
	Width = 420,
	Height = 40,
	Gap = 8,
	CornerRadius = 10,
	TextColor = Color3.fromRGB(255, 240, 230),
	WarningColor = Color3.fromRGB(170, 90, 30),
	ActiveColor = Color3.fromRGB(120, 25, 25),
	ActiveText = "%s is hunting. Stay in the firelight or behind walls.",
}

-- Short messages under the monster banner (e.g. a survivor was rescued)
Config.NoticeHud = {
	Width = 420,
	Height = 40,
	Gap = 8,
	CornerRadius = 10,
	Duration = 5,
	TextColor = Color3.fromRGB(235, 255, 235),
	BackgroundColor = Color3.fromRGB(40, 110, 60),
}

-- Hunger: a player attribute "Hunger" (0..Max) the server drains every Tick while the player is alive (not in the lobby).
-- Sprinting drains SprintDrainMultiplier times faster. At 0 the player loses StarveDamagePerSecond health.
-- Eating: EatKey / EatGamepadKey / the Eat button fires Remotes.Eat; the server takes one Meat out of the player's bag
-- (wherever it sits in the bag stack) and adds MeatRestore. Cultists drop MeatDropCount Meat when killed.
Config.Hunger = {
	Max = 100,
	Start = 100,
	DrainPerSecond = 100 / 480, -- a full bar lasts 8 minutes of walking
	SprintDrainMultiplier = 2,
	StarveDamagePerSecond = 2,
	Tick = 1,
	MeatRestore = 35,
	EatCooldown = 1,
	ReviveHunger = 50, -- hunger after any revive
	LowThreshold = 25, -- the bar pulses red at or below this
	EatKey = Enum.KeyCode.H,
	EatGamepadKey = Enum.KeyCode.ButtonX,
	MeatDropCount = 1,
	NoMeatText = "No meat in your bag.",
	FullText = "You're not hungry.",
}

-- Theme: the dark-survival look every HUD script uses. Images are ForgeGUI-generated Roblox image assets.
Config.Theme = {
	Font = Enum.Font.GothamBold,
	BodyFont = Enum.Font.GothamMedium,
	Text = Color3.fromRGB(242, 230, 216),
	MutedText = Color3.fromRGB(168, 149, 132),
	Panel = Color3.fromRGB(22, 19, 15),
	PanelTransparency = 0.12,
	PanelLight = Color3.fromRGB(38, 32, 26),
	Stroke = Color3.fromRGB(92, 60, 36),
	StrokeTransparency = 0.2,
	Accent = Color3.fromRGB(232, 121, 43), -- ember orange: "on" states, highlights
	AccentDark = Color3.fromRGB(150, 70, 22),
	Danger = Color3.fromRGB(214, 69, 65),
	Good = Color3.fromRGB(111, 191, 115),
	Health = { Color3.fromRGB(214, 69, 65), Color3.fromRGB(150, 36, 36) }, -- gradient left -> right
	Hunger = { Color3.fromRGB(236, 172, 60), Color3.fromRGB(196, 112, 34) },
	BarTrack = Color3.fromRGB(12, 10, 8),
	CornerRadius = 10,
	ScrollBarThickness = 4, -- scrolling panels (build bar, bag panel); the bar uses the Stroke colour
	-- Campfire gauge fill: burning (stops 0 / 0.55 / 1) and low fuel
	CampfireFuel = { Color3.fromRGB(255, 192, 74), Color3.fromRGB(232, 121, 43), Color3.fromRGB(184, 70, 26) },
	CampfireLow = { Color3.fromRGB(232, 121, 43), Color3.fromRGB(214, 69, 65) },
	-- Icon art. Wood / Scrap / MonsterMaterial / Meat / Hunger are ForgeGUI-painted ;
	-- the rest are free Creator Store images. "" = no image yet: the HUD shows the Fallback emoji instead.
	Images = {
		Wood = "rbxassetid://80905730948791",
		Scrap = "rbxassetid://134019837074259",
		MonsterMaterial = "rbxassetid://118726464653332",
		Meat = "rbxassetid://86141703274382",
		Hunger = "rbxassetid://110663753396310",
		Health = "rbxassetid://18728304229",
		Bag = "rbxassetid://17824303745",
		Build = "rbxassetid://9448811718",
		Sprint = "rbxassetid://9525535512",
		ShiftLock = "rbxassetid://4830959937",
		Sun = "rbxassetid://5012125430",
		Moon = "rbxassetid://130210005937854",
		Bed = "rbxassetid://124023920104939",
		Axe = "rbxassetid://8560289436",
		Armor = "rbxassetid://83338292605311",
		Campfire = "rbxassetid://82348955370883", -- Figma (Survival Game UI file)
		RefinedWood = "rbxassetid://73383027529319", -- Figma
		RefinedScrap = "rbxassetid://140440206630833", -- Figma
		Bench = "rbxassetid://72347300637509", -- Figma hammer
	},
	-- White silhouette icons get tinted (ImageColor3) so the mixed sources read as one set. Icons not listed stay untinted (white).
	ImageTint = {
		Bag = Color3.fromRGB(214, 170, 120),
		Sprint = Color3.fromRGB(242, 230, 216),
		ShiftLock = Color3.fromRGB(242, 230, 216),
		Moon = Color3.fromRGB(170, 200, 255),
		Bed = Color3.fromRGB(214, 170, 120),
	},
	Fallback = {
		Wood = "🌲", Scrap = "⚙️", MonsterMaterial = "💎", Meat = "🥩", Hunger = "🍖", Health = "❤️", Bag = "🎒",
		Build = "🔨", Sprint = "👟", ShiftLock = "🔒", Sun = "☀️", Moon = "🌙", Campfire = "🔥", RefinedWood = "🪵", RefinedScrap = "🔩", Bench = "🔨", Bed = "🛏️", Axe = "🪓", Armor = "🛡️", Seed = "🌱",
	},
}

return Config
