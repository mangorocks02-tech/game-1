local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end
local UiTheme = require(ReplicatedStorage:WaitForChild("UiTheme"))

local theme = Config.Theme
local hud = Config.Hud
local inv = Config.InventoryHud
local player = Players.LocalPlayer
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.ResetOnSpawn = false
gui.Parent = playerGui

-- Day banner (top centre): sun / moon icon, then the Day count over the phase timer and the day gain per night
local frame = Instance.new("Frame")
frame.Name = "Panel"
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Position = UDim2.new(0.5, 0, 0, hud.TopOffset)
frame.Size = UDim2.fromOffset(hud.Width, hud.Height)
UiTheme.panel(frame)
frame.Parent = gui

local icon = UiTheme.icon("Sun", hud.IconSize)
icon.AnchorPoint = Vector2.new(0, 0.5)
icon.Position = UDim2.new(0, hud.Padding, 0.5, 0)
icon.Parent = frame

local textLeft = hud.Padding * 2 + hud.IconSize
local dayLabel = UiTheme.label({
	Name = "Day",
	Heading = true,
	TextSize = hud.DayTextSize,
	XAlign = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(textLeft, 6),
	Size = UDim2.new(1, -(textLeft + hud.Padding), 0, 28),
	Parent = frame,
})

local timeLabel = UiTheme.label({
	Name = "Time",
	TextSize = hud.InfoTextSize,
	XAlign = Enum.TextXAlignment.Left,
	Position = UDim2.fromOffset(textLeft, 34),
	Size = UDim2.new(1, -(textLeft + hud.Padding), 0, 22),
	Parent = frame,
})

local gainLabel = UiTheme.label({
	Name = "Gain",
	TextSize = hud.InfoTextSize,
	Color = theme.MutedText,
	XAlign = Enum.TextXAlignment.Right,
	Position = UDim2.fromOffset(textLeft, 34),
	Size = UDim2.new(1, -(textLeft + hud.Padding), 0, 22),
	Parent = frame,
})

-- Monster banner: dusk warning, then "hunting" through the night
local monsterHud = Config.MonsterHud
local monsterBanner = Instance.new("Frame")
monsterBanner.Name = "MonsterBanner"
monsterBanner.AnchorPoint = Vector2.new(0.5, 0)
monsterBanner.Position = UDim2.new(0.5, 0, 0, hud.TopOffset + hud.Height + monsterHud.Gap)
monsterBanner.Size = UDim2.fromOffset(monsterHud.Width, monsterHud.Height)
UiTheme.panel(monsterBanner)
UiTheme.setStroke(monsterBanner, theme.Danger)
monsterBanner.Visible = false
monsterBanner.Parent = gui

local monsterText = UiTheme.label({
	Name = "Text",
	Heading = true,
	MaxTextSize = 18,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -20, 1, -10),
	Parent = monsterBanner,
})

-- Notice banner: short messages from the server (e.g. a survivor was rescued), shown under the monster banner
local notice = Config.NoticeHud
local noticeBanner = Instance.new("Frame")
noticeBanner.Name = "NoticeBanner"
noticeBanner.AnchorPoint = Vector2.new(0.5, 0)
noticeBanner.Position = UDim2.new(0.5, 0, 0, hud.TopOffset + hud.Height + monsterHud.Gap + monsterHud.Height + notice.Gap)
noticeBanner.Size = UDim2.fromOffset(notice.Width, notice.Height)
UiTheme.panel(noticeBanner)
noticeBanner.Visible = false
noticeBanner.Parent = gui

local noticeText = UiTheme.label({
	Name = "Text",
	Heading = true,
	MaxTextSize = 18,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -20, 1, -10),
	Parent = noticeBanner,
})

local noticeToken = 0
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify").OnClientEvent:Connect(function(text)
	if type(text) ~= "string" then
		return
	end
	noticeToken += 1
	local token = noticeToken
	noticeText.Text = text
	noticeBanner.Visible = true
	task.delay(notice.Duration, function()
		if token == noticeToken then
			noticeBanner.Visible = false
		end
	end)
end)

-- Left stack: vitals (health, hunger, eat button). Bottom-left on desktop; on touch-only devices the thumbstick owns
-- the bottom-left, so the stack moves to the top-left and shrinks a little.
-- (Resource counts and bag fill live on the bag button / bag panel, tiers and beds on the crafting panel,
-- the campfire timer on the campfire gauge.)
local touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local leftStack = Instance.new("Frame")
leftStack.Name = "LeftStack"
leftStack.Size = UDim2.fromOffset(inv.Width, 0)
leftStack.AutomaticSize = Enum.AutomaticSize.Y
leftStack.BackgroundTransparency = 1
if touchOnly then
	leftStack.AnchorPoint = Vector2.new(0, 0)
	leftStack.Position = UDim2.fromOffset(inv.LeftOffset, inv.TouchTopOffset)
	local touchScale = Instance.new("UIScale")
	touchScale.Scale = inv.TouchScale
	touchScale.Parent = leftStack
else
	leftStack.AnchorPoint = Vector2.new(0, 1)
	leftStack.Position = UDim2.new(0, inv.LeftOffset, 1, -inv.BottomOffset)
end
leftStack.Parent = gui

-- Vitals: health (the current character's Humanoid) and hunger (the Hunger attribute), plus the eat button
local hungerCfg = Config.Hunger
local eatRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Eat")

local vitals = Instance.new("Frame")
vitals.Name = "Vitals"
vitals.LayoutOrder = 1
vitals.Size = UDim2.new(1, 0, 0, 0)
vitals.AutomaticSize = Enum.AutomaticSize.Y
vitals.BackgroundTransparency = 1
vitals.Parent = leftStack

local vitalsLayout = Instance.new("UIListLayout")
vitalsLayout.SortOrder = Enum.SortOrder.LayoutOrder
vitalsLayout.Padding = UDim.new(0, inv.VitalsGap)
vitalsLayout.Parent = vitals

local barLeft = inv.VitalsIconSize + inv.VitalsGap
local function vitalsRow(name, order, height, rightInset)
	local row = Instance.new("Frame")
	row.Name = name .. "Row"
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, height)
	row.BackgroundTransparency = 1
	row.Parent = vitals

	local rowIcon = UiTheme.icon(name, inv.VitalsIconSize)
	rowIcon.AnchorPoint = Vector2.new(0, 0.5)
	rowIcon.Position = UDim2.new(0, 0, 0.5, 0)
	rowIcon.Parent = row

	local bar = UiTheme.bar(name, UDim2.new(1, -(barLeft + rightInset), 0, inv.VitalsRowHeight))
	bar.Track.AnchorPoint = Vector2.new(0, 0.5)
	bar.Track.Position = UDim2.new(0, barLeft, 0.5, 0)
	bar.Track.Parent = row
	return row, rowIcon, bar
end

local _, _, healthBar = vitalsRow("Health", 1, inv.VitalsRowHeight, 0)
local hungerRow, hungerIcon, hungerBar = vitalsRow("Hunger", 2, inv.EatButtonSize, inv.VitalsGap + inv.EatButtonSize)

-- Eat button: Meat icon, meat count badge, key hint. The server validates the meal and answers through Notify.
local eatButton = UiTheme.button({ Name = "EatButton", Size = UDim2.fromOffset(inv.EatButtonSize, inv.EatButtonSize) })
eatButton.AnchorPoint = Vector2.new(1, 0.5)
eatButton.Position = UDim2.new(1, 0, 0.5, 0)
eatButton.Parent = hungerRow

local meatIcon = UiTheme.icon("Meat", inv.EatButtonSize - 14)
meatIcon.AnchorPoint = Vector2.new(0.5, 0.5)
meatIcon.Position = UDim2.fromScale(0.5, 0.5)
meatIcon.Parent = eatButton

local eatHint = UiTheme.label({
	Name = "KeyHint",
	Text = hungerCfg.EatKey.Name,
	Heading = true,
	TextSize = 11,
	Color = theme.MutedText,
	XAlign = Enum.TextXAlignment.Left,
	YAlign = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(4, 2),
	Size = UDim2.fromOffset(12, 12),
	Parent = eatButton,
})
eatHint.ZIndex = 2

local meatBadge = UiTheme.label({
	Name = "Count",
	Heading = true,
	TextSize = 11,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, 2, 1, 2),
	Size = UDim2.fromOffset(18, 14),
	Parent = eatButton,
})
meatBadge.BackgroundColor3 = theme.BarTrack
meatBadge.BackgroundTransparency = 0.15
meatBadge.ZIndex = 2
local badgeCorner = Instance.new("UICorner")
badgeCorner.CornerRadius = UDim.new(0.5, 0)
badgeCorner.Parent = meatBadge

eatButton.Activated:Connect(function()
	eatRemote:FireServer()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == hungerCfg.EatKey or input.KeyCode == hungerCfg.EatGamepadKey then
		eatRemote:FireServer()
	end
end)

local function updateHunger()
	local hunger = player:GetAttribute("Hunger") or hungerCfg.Max
	local low = hunger <= hungerCfg.LowThreshold
	hungerBar.set(hunger, hungerCfg.Max)
	hungerBar.setPulse(low)
	UiTheme.tintIcon(hungerIcon, low and theme.Danger or nil)
end

local function updateMeat()
	local meat = player:GetAttribute("Meat") or 0
	meatBadge.Text = tostring(meat)
	meatBadge.TextColor3 = meat > 0 and theme.Text or theme.MutedText
	UiTheme.fadeIcon(meatIcon, meat > 0 and 0 or 0.5)
end

player:GetAttributeChangedSignal("Hunger"):Connect(updateHunger)
player:GetAttributeChangedSignal("Meat"):Connect(updateMeat)
updateHunger()
updateMeat()

-- Health follows the current character's Humanoid (hooked again on every respawn / revive)
local healthConnections = {}
local function hookHealth(character)
	for _, connection in ipairs(healthConnections) do
		connection:Disconnect()
	end
	table.clear(healthConnections)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or player.Character ~= character then
		return
	end
	local function updateHealth()
		healthBar.set(math.max(0, humanoid.Health), humanoid.MaxHealth)
	end
	table.insert(healthConnections, humanoid:GetPropertyChangedSignal("Health"):Connect(updateHealth))
	table.insert(healthConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))
	updateHealth()
end
player.CharacterAdded:Connect(hookHealth)
if player.Character then
	task.spawn(hookHealth, player.Character)
end

-- Crafting panel (opened by the crafting table prompt, closes when you walk away)
local craft = Config.CraftHud
local craftRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Craft")

local craftFrame = Instance.new("Frame")
craftFrame.Name = "Crafting"
craftFrame.AnchorPoint = Vector2.new(0.5, 0.5)
craftFrame.Position = UDim2.fromScale(0.5, 0.5)
craftFrame.Size = UDim2.fromOffset(craft.Width, 0)
craftFrame.AutomaticSize = Enum.AutomaticSize.Y
UiTheme.panel(craftFrame)
craftFrame.Visible = false
craftFrame.Parent = gui

local craftPadding = Instance.new("UIPadding")
craftPadding.PaddingTop = UDim.new(0, craft.Padding)
craftPadding.PaddingBottom = UDim.new(0, craft.Padding)
craftPadding.PaddingLeft = UDim.new(0, craft.Padding)
craftPadding.PaddingRight = UDim.new(0, craft.Padding)
craftPadding.Parent = craftFrame

local craftLayout = Instance.new("UIListLayout")
craftLayout.SortOrder = Enum.SortOrder.LayoutOrder
craftLayout.Padding = UDim.new(0, craft.Gap)
craftLayout.Parent = craftFrame

UiTheme.label({
	Name = "Title",
	LayoutOrder = -1,
	Heading = true,
	TextSize = 20,
	Text = Config.CraftingTable.ObjectText,
	Size = UDim2.new(1, 0, 0, craft.RowHeight),
	Parent = craftFrame,
})

-- Info line under the title: equipment tiers (axe / bag / armor, icon + "T1") then beds held (placed / cap)
local craftInfo = Instance.new("Frame")
craftInfo.Name = "Info"
craftInfo.LayoutOrder = 0
craftInfo.Size = UDim2.new(1, 0, 0, inv.InfoHeight)
craftInfo.BackgroundTransparency = 1
craftInfo.Parent = craftFrame

local craftInfoLayout = Instance.new("UIListLayout")
craftInfoLayout.FillDirection = Enum.FillDirection.Horizontal
craftInfoLayout.SortOrder = Enum.SortOrder.LayoutOrder
craftInfoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
craftInfoLayout.VerticalAlignment = Enum.VerticalAlignment.Center
craftInfoLayout.Padding = UDim.new(0, inv.InfoGap)
craftInfoLayout.Parent = craftInfo

local infoLabels = {}
for i, key in ipairs({ "Axe", "Bag", "Armor", "Bed" }) do
	local pair = Instance.new("Frame")
	pair.Name = key
	pair.LayoutOrder = i
	pair.Size = UDim2.fromOffset(0, inv.InfoHeight)
	pair.AutomaticSize = Enum.AutomaticSize.X
	pair.BackgroundTransparency = 1
	pair.Parent = craftInfo

	local pairLayout = Instance.new("UIListLayout")
	pairLayout.FillDirection = Enum.FillDirection.Horizontal
	pairLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pairLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pairLayout.Padding = UDim.new(0, inv.InfoPairGap)
	pairLayout.Parent = pair

	local infoIcon = UiTheme.icon(key, inv.InfoIconSize)
	infoIcon.LayoutOrder = 1
	infoIcon.Parent = pair

	infoLabels[key] = UiTheme.label({
		Name = "Text",
		TextSize = inv.InfoTextSize,
		Color = theme.MutedText,
		XAlign = Enum.TextXAlignment.Left,
		Size = UDim2.fromOffset(0, inv.InfoHeight),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		Parent = pair,
	})
end

local craftButtons = {}
local craftLabels = {}
for i, name in ipairs({ "Axe", "Bag", "Armor", "Bed", "Close" }) do
	local button, label = UiTheme.button({ Name = name, Size = UDim2.new(1, 0, 0, craft.RowHeight), Text = "", TextSize = 15 })
	button.LayoutOrder = i
	button.Parent = craftFrame
	if name == "Close" then
		label.Text = "Close"
		button.MouseButton1Click:Connect(function()
			craftFrame.Visible = false
		end)
	else
		button.MouseButton1Click:Connect(function()
			craftRemote:FireServer(name)
		end)
		craftButtons[name] = button
		craftLabels[name] = label
	end
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CraftingTablePrompt" then
		craftFrame.Visible = not craftFrame.Visible
	end
end)

-- Right side. Desktop: build toggle top-right with the build bar under it; bag button bottom-right with the bag panel
-- right above it. Touch-only: the jump button and the round Sprint / Lock buttons own the bottom-right, so the build
-- toggle, the bag button and whichever panel is open stack from the top-right. layoutRight() places them and fits
-- the panels (scrolling contents) into the room left above the reserved bottom area.
local bagCfg = Config.Bag
local bagHud = Config.BagHud
local build = Config.Build
local buildHud = Config.BuildHud

-- Bag: a Tool the server keeps out of the Backpack. B / the bag button equips it (the server unequips any other tool) = pickup mode.
-- Click a dropped item to pick it up; Q drops the item that went in last. The button shows items held / capacity.
local bagRemotes = ReplicatedStorage:WaitForChild("Remotes")
local toggleBagRemote = bagRemotes:WaitForChild("ToggleBag")
local pickUpRemote = bagRemotes:WaitForChild("PickUp")
local dropItemRemote = bagRemotes:WaitForChild("DropItem")
local holdingBag = false
local wasBuilding = false
local hadTool = false

local bagButton, bagButtonLabel = UiTheme.button({
	Name = "BagButton",
	Size = UDim2.fromOffset(bagHud.ButtonWidth, bagHud.ButtonHeight),
	Icon = "Bag",
	IconSize = bagHud.IconSize,
	Text = "",
	Heading = true,
	TextSize = 18,
	RightInset = 30,
})
bagButton.Parent = gui

local bagKeyHint = UiTheme.label({
	Name = "KeyHint",
	Text = "(" .. bagCfg.ToggleKey.Name .. ")",
	TextSize = 13,
	Color = theme.MutedText,
	XAlign = Enum.TextXAlignment.Right,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(30, 20),
	Parent = bagButton,
})
-- Touch-only: compact button, icon + "Bag 7/20" and no key hint
bagKeyHint.Visible = not touchOnly
if touchOnly then
	bagButtonLabel.Size = UDim2.new(1, -(bagHud.IconSize + 22), 1, 0)
end

bagButton.Activated:Connect(function()
	toggleBagRemote:FireServer()
end)

-- Bag panel (pickup mode): title, a count per item type, the stack (next out first) and the drop button, in a scroller
local bagPanel = Instance.new("Frame")
bagPanel.Name = "BagPanel"
bagPanel.Size = UDim2.fromOffset(bagHud.PanelWidth, 0)
UiTheme.panel(bagPanel)
bagPanel.Visible = false
bagPanel.Parent = gui

local bagScroll, bagScrollLayout = UiTheme.scroll({ Name = "Content", Padding = bagHud.Padding, Gap = bagHud.PanelGap, Parent = bagPanel })

UiTheme.label({
	Name = "Title",
	LayoutOrder = 1,
	Text = "<b>" .. bagHud.PanelTitle .. "</b>",
	TextSize = bagHud.TextSize,
	XAlign = Enum.TextXAlignment.Left,
	YAlign = Enum.TextYAlignment.Top,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Wrapped = true,
	RichText = true,
	Parent = bagScroll,
})

local countGrid = Instance.new("Frame")
countGrid.Name = "Counts"
countGrid.LayoutOrder = 2
countGrid.Size = UDim2.new(1, 0, 0, 0)
countGrid.AutomaticSize = Enum.AutomaticSize.Y
countGrid.BackgroundTransparency = 1
countGrid.Parent = bagScroll

local countLayout = Instance.new("UIGridLayout")
countLayout.SortOrder = Enum.SortOrder.LayoutOrder
countLayout.CellSize = UDim2.new(0.5, -bagHud.PanelGap / 2, 0, bagHud.CountHeight)
countLayout.CellPadding = UDim2.fromOffset(bagHud.PanelGap, bagHud.PanelGap)
countLayout.Parent = countGrid

local countLabels = {}
for i, itemType in ipairs(bagCfg.ItemTypes) do
	local chip = Instance.new("Frame")
	chip.Name = itemType
	chip.LayoutOrder = i
	chip.BackgroundTransparency = 1
	chip.Parent = countGrid

	local chipIcon = UiTheme.icon(itemType, bagHud.CountIconSize)
	chipIcon.AnchorPoint = Vector2.new(0, 0.5)
	chipIcon.Position = UDim2.new(0, 0, 0.5, 0)
	chipIcon.Parent = chip

	countLabels[itemType] = UiTheme.label({
		Name = "Count",
		Heading = true,
		Text = "0",
		TextSize = bagHud.CountTextSize,
		XAlign = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(bagHud.CountIconSize + 6, 0),
		Size = UDim2.new(1, -(bagHud.CountIconSize + 6), 1, 0),
		Parent = chip,
	})
end

local bagDivider = Instance.new("Frame")
bagDivider.Name = "Divider"
bagDivider.LayoutOrder = 3
bagDivider.Size = UDim2.new(1, 0, 0, 1)
bagDivider.BackgroundColor3 = theme.Stroke
bagDivider.BorderSizePixel = 0
bagDivider.Parent = bagScroll

local bagText = UiTheme.label({
	Name = "Contents",
	LayoutOrder = 4,
	TextSize = bagHud.TextSize,
	XAlign = Enum.TextXAlignment.Left,
	YAlign = Enum.TextYAlignment.Top,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Wrapped = true,
	RichText = true,
	Parent = bagScroll,
})
local nextTag = '<font color="' .. UiTheme.hex(theme.Accent) .. '">' .. bagHud.NextTag .. "</font>"

local dropButton = UiTheme.button({
	Name = "Drop",
	Size = UDim2.new(1, 0, 0, bagHud.DropButtonHeight),
	Text = string.format(bagHud.DropText, bagCfg.DropKey.Name),
	TextSize = 15,
})
UiTheme.setBaseStroke(dropButton, theme.Danger)
dropButton.LayoutOrder = 5
dropButton.Parent = bagScroll

dropButton.Activated:Connect(function()
	dropItemRemote:FireServer()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == bagCfg.ToggleKey then
		toggleBagRemote:FireServer()
	elseif input.KeyCode == bagCfg.DropKey and holdingBag then
		dropItemRemote:FireServer()
	end
end)

-- Sprint: press Ctrl (PC) to toggle it; hold L3 (gamepad); tap the on-screen button to toggle it (touch). Heartbeat reports changes to the server.
local sprint = Config.Sprint
local sprintRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Sprint")
local sprintHeld, sprintToggled, sprinting = false, false, false

local sprintButton = UiTheme.roundButton({
	Name = "SprintButton",
	Icon = "Sprint",
	Text = sprint.Button.Text,
	Size = sprint.Button.Size,
	IconSize = sprint.Button.IconSize,
	TextSize = sprint.Button.TextSize,
})
sprintButton.AnchorPoint = Vector2.new(1, 1)
sprintButton.Position = UDim2.new(1, -sprint.Button.RightOffset, 1, -sprint.Button.BottomOffset)
sprintButton.Visible = UserInputService.TouchEnabled
sprintButton.Parent = gui

sprintButton.Activated:Connect(function()
	sprintToggled = not sprintToggled
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == sprint.Key then
		sprintToggled = not sprintToggled
	elseif input.KeyCode == sprint.GamepadKey then
		sprintHeld = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == sprint.GamepadKey then
		sprintHeld = false
	end
end)

-- A respawned character starts at walking speed
player.CharacterAdded:Connect(function()
	sprintToggled, sprinting = false, false
end)

-- Builder: Minecraft-style snapping with a ghost preview (green = valid, red = invalid). The server re-validates everything.
local grid = build.GridSize
local buildRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Build")
local groundFolder = workspace:WaitForChild("Ground")
local buildsFolder = workspace:WaitForChild("Builds")

local buildMode = false
local selectedPiece = build.PieceOrder[1]
local rotation = 0
local canPlace = false
local targetCenter = Vector3.zero

local ghost = Instance.new("Part")
ghost.Name = "BuildGhost"
ghost.Anchored = true
ghost.CanCollide = false
ghost.CanQuery = false
ghost.CanTouch = false
ghost.CastShadow = false
ghost.Material = Enum.Material.SmoothPlastic
ghost.Transparency = build.GhostTransparency

local buildRay = RaycastParams.new()
buildRay.FilterType = Enum.RaycastFilterType.Exclude
buildRay.RespectCanCollide = true

local blockParams = OverlapParams.new()
blockParams.FilterType = Enum.RaycastFilterType.Exclude
blockParams.FilterDescendantsInstances = { groundFolder, ghost }

local supportParams = OverlapParams.new()
supportParams.FilterType = Enum.RaycastFilterType.Include
supportParams.FilterDescendantsInstances = { buildsFolder }

-- Build toggle (top-right) and the piece bar under it while build mode is on
local toggleButton, toggleLabel = UiTheme.button({
	Name = "BuildToggle",
	Size = UDim2.fromOffset(buildHud.ToggleWidth, buildHud.ToggleHeight),
	Icon = "Build",
	IconSize = buildHud.ToggleIconSize,
	Text = "",
	Heading = true,
	TextSize = 15,
})
toggleButton.AnchorPoint = Vector2.new(1, 0)
toggleButton.Position = UDim2.new(1, -buildHud.RightOffset, 0, buildHud.TopOffset)
toggleButton.Parent = gui
toggleButton.MouseButton1Click:Connect(function()
	buildMode = not buildMode
end)

local buildBar = Instance.new("Frame")
buildBar.Name = "BuildBar"
buildBar.AnchorPoint = Vector2.new(1, 0)
buildBar.Size = UDim2.fromOffset(buildHud.Width, 0)
UiTheme.panel(buildBar)
buildBar.Visible = false
buildBar.Parent = gui

local buildScroll, buildScrollLayout = UiTheme.scroll({ Name = "Content", Padding = buildHud.Padding, Gap = buildHud.Gap, Parent = buildBar })

local barNames = table.clone(build.PieceOrder)
table.insert(barNames, "Rotate")

local buildButtons = { Toggle = toggleButton }
local buildLabels = { Toggle = toggleLabel }
for i, name in ipairs(barNames) do
	local def = build.Pieces[name]
	local button, label = UiTheme.button({ Name = name, Size = UDim2.new(1, 0, 0, buildHud.ButtonHeight), Text = "", TextSize = 14 })
	button.LayoutOrder = i
	button.Parent = buildScroll
	buildButtons[name] = button
	buildLabels[name] = label
	if def then
		label.Text = "[" .. i .. "] " .. def.DisplayName .. "\n" .. def.Cost.Amount .. " " .. (def.Cost.Label or def.Cost.Resource)
		button.MouseButton1Click:Connect(function()
			selectedPiece = name
		end)
	else
		label.Text = "Rotate (R)"
		button.MouseButton1Click:Connect(function()
			rotation = (rotation + 1) % 4
		end)
	end
end

-- Fit a scrolling panel: as tall as its contents, but never past the room it has (at least one row so it stays usable)
local function fitPanel(panel: Frame, layout: UIListLayout, padding: number, room: number, minRow: number, width: number)
	local content = layout.AbsoluteContentSize.Y + padding * 2
	local height = math.max(math.min(content, room), minRow + padding * 2)
	panel.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
end

-- Positions and fits the right-side elements for the HUD area (the viewport minus the top bar inset).
-- Keyboard only: bag button bottom-right with its panel right above it, the build bar under the build toggle.
-- Round Sprint / Lock buttons shown (any touch screen, touch laptops too): the panels open in a column left of the
-- round-button / jump zone, from TopOffset (below a visible monster / notice banner it would meet) down to
-- PanelBottomOffset above the bottom (above the death / carry banner when they share x), narrowed rather than reach
-- the left stack. Touch-only also gets compact build / bag buttons stacked top-right (touch laptops keep the keyboard ones).
local roundButtonsShown = UserInputService.TouchEnabled
local leftStackRight = inv.LeftOffset + inv.Width * (touchOnly and inv.TouchScale or 1)
local roundTopOffset = math.max(sprint.Button.BottomOffset + sprint.Button.Size, Config.ShiftLock.Button.BottomOffset + Config.ShiftLock.Button.Size)
local deathColumn = nil -- DeathClient's bottom-centre column (PlayerGui.DeathHud.Column), found below

local function overlapsX(obj: GuiObject, left: number, right: number): boolean
	return obj.AbsolutePosition.X < right and obj.AbsolutePosition.X + obj.AbsoluteSize.X > left
end

local function layoutRight()
	local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
	local stackTop = buildHud.TopOffset + buildHud.ToggleHeight + buildHud.Gap
	if not roundButtonsShown then
		toggleButton.Position = UDim2.new(1, -buildHud.RightOffset, 0, buildHud.TopOffset)
		bagButton.AnchorPoint = Vector2.new(1, 1)
		bagButton.Position = UDim2.new(1, -bagHud.RightOffset, 1, -bagHud.BottomOffset)
		local panelBottom = bagHud.BottomOffset + bagHud.ButtonHeight + bagHud.PanelGap
		bagPanel.AnchorPoint = Vector2.new(1, 1)
		bagPanel.Position = UDim2.new(1, -bagHud.RightOffset, 1, -panelBottom)
		buildBar.AnchorPoint = Vector2.new(1, 0)
		buildBar.Position = UDim2.new(1, -buildHud.RightOffset, 0, stackTop)
		fitPanel(buildBar, buildScrollLayout, buildHud.Padding, height - buildHud.DesktopBottomReserve - stackTop, buildHud.ButtonHeight, buildHud.Width)
		fitPanel(bagPanel, bagScrollLayout, bagHud.Padding, height - panelBottom - stackTop, bagHud.DropButtonHeight, bagHud.PanelWidth)
		return
	end

	if touchOnly then
		local buttonHeight = buildHud.TouchButtonHeight
		local stackHeight = buttonHeight * 2 + buildHud.TouchButtonGap
		-- Raised (never above 12) when a short screen would bring the stack onto the round buttons
		local top = math.max(12, math.min(buildHud.TopOffset, height - roundTopOffset - buildHud.PanelClearance - stackHeight))
		toggleButton.Size = UDim2.fromOffset(buildHud.ToggleWidth, buttonHeight)
		toggleButton.Position = UDim2.new(1, -buildHud.RightOffset, 0, top)
		bagButton.Size = UDim2.fromOffset(bagHud.ButtonWidth, buttonHeight)
		bagButton.AnchorPoint = Vector2.new(1, 0)
		bagButton.Position = UDim2.new(1, -bagHud.RightOffset, 0, top + buttonHeight + buildHud.TouchButtonGap)
	else
		toggleButton.Position = UDim2.new(1, -buildHud.RightOffset, 0, buildHud.TopOffset)
		bagButton.AnchorPoint = Vector2.new(1, 1)
		bagButton.Position = UDim2.new(1, -bagHud.RightOffset, 1, -bagHud.BottomOffset)
	end

	local panelRight = width - buildHud.PanelZoneRight
	local function place(panel: Frame, layout: UIListLayout, padding: number, minRow: number, baseWidth: number)
		local panelWidth = math.max(buildHud.PanelMinWidth, math.min(baseWidth, panelRight - (leftStackRight + buildHud.PanelClearance)))
		local left = panelRight - panelWidth
		local top = buildHud.TopOffset
		for _, banner in ipairs({ monsterBanner, noticeBanner }) do
			if banner.Visible and overlapsX(banner, left, panelRight) then
				top = math.max(top, banner.AbsolutePosition.Y + banner.AbsoluteSize.Y + buildHud.PanelClearance)
			end
		end
		local bottom = height - buildHud.PanelBottomOffset
		if deathColumn and deathColumn.AbsoluteSize.Y > 0 and overlapsX(deathColumn, left, panelRight) then
			bottom = math.min(bottom, deathColumn.AbsolutePosition.Y - buildHud.PanelClearance)
		end
		panel.AnchorPoint = Vector2.new(1, 0)
		panel.Position = UDim2.fromOffset(panelRight, top)
		fitPanel(panel, layout, padding, bottom - top, minRow, panelWidth)
	end
	place(buildBar, buildScrollLayout, buildHud.Padding, buildHud.ButtonHeight, buildHud.Width)
	place(bagPanel, bagScrollLayout, bagHud.Padding, bagHud.DropButtonHeight, bagHud.PanelWidth)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutRight)
buildScrollLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layoutRight)
bagScrollLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(layoutRight)
local viewportConnection
local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layoutRight)
	end
	layoutRight()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()
if roundButtonsShown then
	-- The touch panel column steps around the top banners and the death / carry banner
	monsterBanner:GetPropertyChangedSignal("Visible"):Connect(layoutRight)
	noticeBanner:GetPropertyChangedSignal("Visible"):Connect(layoutRight)
	task.spawn(function()
		deathColumn = playerGui:WaitForChild("DeathHud"):WaitForChild("Column")
		deathColumn:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutRight)
		deathColumn:GetPropertyChangedSignal("AbsolutePosition"):Connect(layoutRight)
		layoutRight()
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == build.ToggleKey then
		buildMode = not buildMode
	elseif buildMode then
		if input.KeyCode == build.RotateKey then
			rotation = (rotation + 1) % 4
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if canPlace then
				buildRemote:FireServer(selectedPiece, targetCenter, rotation)
			end
		elseif build.PieceOrder[input.KeyCode.Value - Enum.KeyCode.One.Value + 1] then
			selectedPiece = build.PieceOrder[input.KeyCode.Value - Enum.KeyCode.One.Value + 1]
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local def = build.Pieces[selectedPiece]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera

	buildLabels.Toggle.Text = touchOnly and "Build" or buildMode and ("Build: ON (" .. build.ToggleKey.Name .. ")") or ("Build (" .. build.ToggleKey.Name .. ")")
	UiTheme.setOn(buildButtons.Toggle, buildMode)
	buildBar.Visible = buildMode
	for _, name in ipairs(build.PieceOrder) do
		local piece = build.Pieces[name]
		local affordable = (player:GetAttribute(piece.Cost.Resource) or 0) >= piece.Cost.Amount
		UiTheme.setOn(buildButtons[name], name == selectedPiece)
		buildLabels[name].TextColor3 = affordable and theme.Text or theme.MutedText
	end

	canPlace = false
	local screen = UserInputService.MouseEnabled and UserInputService:GetMouseLocation() or camera.ViewportSize / 2
	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	buildRay.FilterDescendantsInstances = { ghost, player.Character }
	local result = buildMode and root and workspace:Raycast(ray.Origin, ray.Direction * Config.ClickRayLength, buildRay)
	if not result then
		ghost.Parent = nil
		return
	end

	-- Aim: next to a piece when pointing at one, otherwise on the ground under the cursor
	local turns = rotation % 4
	local cellsX, cellsY, cellsZ = def.Size.X, def.Size.Y, def.Size.Z
	if turns % 2 == 1 then
		cellsX, cellsZ = cellsZ, cellsX
	end
	local half = Vector3.new(cellsX, cellsY, cellsZ) * grid / 2
	local aim
	if CollectionService:HasTag(result.Instance, "BuildPiece") then
		aim = result.Position + Vector3.new(result.Normal.X * half.X, result.Normal.Y * half.Y, result.Normal.Z * half.Z)
	else
		aim = Vector3.new(result.Position.X, build.GroundY + half.Y, result.Position.Z)
	end

	-- Snap to the grid (same rule as the server)
	local center = Vector3.new(
		(math.floor(aim.X / grid - cellsX / 2 + 0.5) + cellsX / 2) * grid,
		(math.floor(aim.Y / grid - cellsY / 2 + 0.5) + cellsY / 2) * grid,
		(math.floor(aim.Z / grid - cellsZ / 2 + 0.5) + cellsZ / 2) * grid
	)
	local size = def.Size * grid
	local cf = CFrame.new(center) * CFrame.Angles(0, math.rad(turns * build.RotateStep), 0)
	local baseY = center.Y - size.Y / 2

	local offset = center - root.Position
	local valid = Vector3.new(offset.X, 0, offset.Z).Magnitude <= build.Reach
		and (player:GetAttribute(def.Cost.Resource) or 0) >= def.Cost.Amount
		and baseY >= build.GroundY - build.GroundEpsilon
	if valid then
		valid = #workspace:GetPartBoundsInBox(cf, size - Vector3.one * 2 * build.OverlapShrink, blockParams) == 0
	end
	if valid and baseY > build.GroundY + build.GroundEpsilon then
		valid = #workspace:GetPartBoundsInBox(cf, size + Vector3.one * 2 * build.SnapTolerance, supportParams) > 0
	end
	-- Capped pieces (beds) stop at their limit; camp-only pieces must be inside the camp radius (the server checks both too)
	if valid and def.CountAttribute then
		valid = (workspace:GetAttribute(def.CountAttribute) or 0) < def.MaxCount
	end
	if valid and def.CampOnly then
		local campPosition = workspace:GetAttribute("CampPosition")
		valid = campPosition ~= nil and Vector3.new(center.X - campPosition.X, 0, center.Z - campPosition.Z).Magnitude <= build.CampPlaceRadius
	end

	ghost.Size = size
	ghost.CFrame = cf
	ghost.Color = valid and build.ValidColor or build.InvalidColor
	ghost.Parent = workspace
	targetCenter = center
	canPlace = valid
end)

-- Click a tree or scrap pile to chop / collect (server validates everything)
local interactRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Interact")
local attackRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Attack")
local lastSwingClock = 0
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or buildMode or (input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch) then
		return
	end

	local ray = workspace.CurrentCamera:ScreenPointToRay(input.Position.X, input.Position.Y)
	rayParams.FilterDescendantsInstances = { player.Character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * Config.ClickRayLength, rayParams)

	local target = result and result.Instance
	while target and not CollectionService:HasTag(target, "Tree") and not CollectionService:HasTag(target, "ScrapPile") and not CollectionService:HasTag(target, "Cultist") and not CollectionService:HasTag(target, "DroppedItem") do
		target = target.Parent
	end
	-- Pickup mode (bag held): clicks only pick up dropped items. Otherwise clicks chop / collect / attack.
	if target and CollectionService:HasTag(target, "DroppedItem") then
		if holdingBag then
			pickUpRemote:FireServer(target)
		end
	elseif target and CollectionService:HasTag(target, "ScrapPile") then
		if holdingBag then
			interactRemote:FireServer(target)
		end
	elseif target and not holdingBag then
		if CollectionService:HasTag(target, "Cultist") then
			attackRemote:FireServer(target)
		else
			interactRemote:FireServer(target)
		end

		-- Axe swing: a "toolanim" StringValue makes the default Animate script play the tool slash (other players see it too).
		-- Only when the click can register (same cooldown as the server).
		local axeTool = player.Character and player.Character:FindFirstChild(Config.AxeToolName)
		if axeTool and os.clock() - lastSwingClock >= Config.AxeSwingCooldown[player:GetAttribute("AxeTier") or Config.StartAxeTier] then
			lastSwingClock = os.clock()
			local toolAnim = Instance.new("StringValue")
			toolAnim.Name = "toolanim"
			toolAnim.Value = "Slash"
			toolAnim.Parent = axeTool
		end
	end
end)

RunService.Heartbeat:Connect(function()
	local sprintHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local wantSprint = (sprintHeld or sprintToggled) and sprintHumanoid ~= nil and sprintHumanoid.Health > 0
	if wantSprint ~= sprinting then
		sprinting = wantSprint
		sprintRemote:FireServer(sprinting)
	end
	UiTheme.setOn(sprintButton, sprinting)

	local isNight = workspace:GetAttribute("IsNight") == true
	local remaining = math.max(0, math.ceil((workspace:GetAttribute("PhaseEndTime") or 0) - workspace:GetServerTimeNow()))

	UiTheme.setIcon(icon, isNight and "Moon" or "Sun")
	dayLabel.Text = "Day " .. (workspace:GetAttribute("Day") or Config.StartDay) .. " / " .. Config.WinDay
	timeLabel.Text = string.format("%d:%02d", remaining // 60, remaining % 60)
	gainLabel.Text = "+" .. (workspace:GetAttribute("DayGain") or Config.BaseDayGain) .. " / night"

	local activeMonster = workspace:GetAttribute("ActiveMonster")
	local monsterWarning = workspace:GetAttribute("MonsterWarning")
	monsterBanner.Visible = activeMonster ~= nil or monsterWarning ~= nil
	monsterText.Text = activeMonster and string.format(monsterHud.ActiveText, activeMonster) or monsterWarning or ""
	UiTheme.tint(monsterBanner, activeMonster and monsterHud.ActiveColor or monsterHud.WarningColor, 0.35)

	local material = player:GetAttribute("MonsterMaterial") or 0
	local bagTier = player:GetAttribute("BagTier") or Config.StartBagTier
	local used = Config.BagUsed(player)
	local capacity = Config.BagCapacity[bagTier]

	-- Bag button and pickup-mode panel. Pickup mode and build mode exclude each other.
	local nowHolding = player.Character ~= nil and player.Character:FindFirstChild(bagCfg.ToolName) ~= nil
	-- Any equipped tool (bag, axe, future tools) and build mode exclude each other:
	-- equipping a tool ends build mode, turning build mode on puts the tool away.
	local heldTool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local toolHumanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if heldTool and buildMode and not wasBuilding and toolHumanoid then
		toolHumanoid:UnequipTools()
	elseif heldTool and not hadTool then
		buildMode = false
	end
	wasBuilding = buildMode
	hadTool = heldTool ~= nil
	holdingBag = nowHolding

	bagButtonLabel.Text = touchOnly and ("Bag " .. used .. "/" .. capacity) or (used .. " / " .. capacity)
	bagButtonLabel.TextColor3 = used >= capacity and theme.Danger or theme.Text
	UiTheme.setOn(bagButton, holdingBag)
	bagPanel.Visible = holdingBag
	if holdingBag then
		for itemType, countLabel in pairs(countLabels) do
			local count = player:GetAttribute(itemType) or 0
			countLabel.Text = tostring(count)
			countLabel.TextColor3 = count > 0 and theme.Text or theme.MutedText
		end

		-- The stack as runs of the same item, newest (next out) first
		local order = string.split(player:GetAttribute("BagOrder") or "", ",")
		local lines = {}
		local runs = 0
		local i = #order
		while i >= 1 and order[i] ~= "" do
			local itemType = order[i]
			local run = 0
			while i >= 1 and order[i] == itemType do
				run += 1
				i -= 1
			end
			runs += 1
			if runs > bagHud.MaxRuns then
				table.insert(lines, bagHud.MoreText)
				break
			end
			table.insert(lines, bagCfg.Items[itemType].Name .. " x" .. run .. (runs == 1 and nextTag or ""))
		end
		if runs == 0 then
			table.insert(lines, bagHud.EmptyText)
		end
		bagText.Text = table.concat(lines, "\n")
	end

	-- Holding the bag: outline and name every dropped item nearby (green = close enough to pick up). The marks live on the items themselves.
	local bagRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local marked = CollectionService:GetTagged("DroppedItem")
	for _, pile in ipairs(CollectionService:GetTagged("ScrapPile")) do
		table.insert(marked, pile)
	end
	for _, item in ipairs(marked) do
		local isPile = CollectionService:HasTag(item, "ScrapPile")
		local distance = bagRoot and (item.Position - bagRoot.Position).Magnitude or math.huge
		local mark = item:FindFirstChild("PickupHighlight")
		if holdingBag and distance <= bagHud.HighlightRange then
			if not mark then
				mark = Instance.new("Highlight")
				mark.Name = "PickupHighlight"
				mark.Adornee = item
				mark.FillTransparency = bagHud.HighlightFillTransparency
				mark.OutlineTransparency = bagHud.HighlightOutlineTransparency
				mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				mark.Parent = item

				local tag = Instance.new("BillboardGui")
				tag.Name = "PickupName"
				tag.Adornee = item
				tag.AlwaysOnTop = true
				tag.Size = UDim2.fromOffset(bagHud.LabelWidth, bagHud.LabelHeight)
				tag.StudsOffset = bagHud.LabelOffset
				local tagLabel = Instance.new("TextLabel")
				tagLabel.Size = UDim2.fromScale(1, 1)
				tagLabel.BackgroundTransparency = 1
				tagLabel.TextScaled = true
				tagLabel.Font = Enum.Font.GothamBold
				tagLabel.TextColor3 = bagHud.LabelTextColor
				tagLabel.TextStrokeTransparency = 0.4
				tagLabel.Text = isPile and bagHud.ScrapPileLabel or item.Name
				tagLabel.Parent = tag
				tag.Parent = item
			end
			local color = distance <= (isPile and Config.InteractRange or bagCfg.PickUpRange) and bagHud.HighlightInRangeColor or bagHud.HighlightColor
			mark.FillColor = color
			mark.OutlineColor = color
		elseif mark then
			mark:Destroy()
			item.PickupName:Destroy()
		end
	end

	if craftFrame.Visible then
		local camp = workspace:FindFirstChild("Camp")
		local craftingTable = camp and camp:FindFirstChild("CraftingTable")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not craftingTable or not root or (craftingTable.Position - root.Position).Magnitude > Config.CraftingTable.CraftRange then
			craftFrame.Visible = false
		end

		infoLabels.Axe.Text = "T" .. (player:GetAttribute("AxeTier") or Config.StartAxeTier)
		infoLabels.Bag.Text = "T" .. bagTier
		infoLabels.Armor.Text = "T" .. (player:GetAttribute("ArmorTier") or Config.StartArmorTier)
		infoLabels.Bed.Text = string.format("%d (placed %d/%d)", player:GetAttribute("Beds") or 0, workspace:GetAttribute("BedsPlaced") or 0, Config.MaxBeds)

		local refinedWood = workspace:GetAttribute("RefinedWood") or 0
		local refinedScrap = workspace:GetAttribute("RefinedScrap") or 0
		for name, button in pairs(craftButtons) do
			local nextTier = (player:GetAttribute(name .. "Tier") or 1) + 1
			local cost = name == "Bed" and Config.Recipes.Bed or Config.Recipes[name][nextTier]
			-- A bed that could never be placed (placed + held already at the cap) is not craftable
			local bedsMaxed = name == "Bed" and (workspace:GetAttribute("BedsPlaced") or 0) + (player:GetAttribute("Beds") or 0) >= Config.MaxBeds
			if cost and not bedsMaxed then
				craftLabels[name].Text = name .. (name == "Bed" and "" or " T" .. nextTier) .. ": " .. cost.RefinedWood .. " RW, " .. cost.RefinedScrap .. " RS, " .. cost.MonsterMaterial .. " MM"
				local canAfford = refinedWood >= cost.RefinedWood and refinedScrap >= cost.RefinedScrap and material >= cost.MonsterMaterial
				UiTheme.setHighlight(button, canAfford)
				craftLabels[name].TextColor3 = canAfford and theme.Text or theme.MutedText
			else
				craftLabels[name].Text = name .. " (max)"
				UiTheme.setHighlight(button, false)
				craftLabels[name].TextColor3 = theme.MutedText
			end
		end

		-- Centred, unless that would run into an open right-side panel: then it ends CraftClearance before it
		local centerX = gui.AbsoluteSize.X / 2
		local halfWidth = craftFrame.AbsoluteSize.X / 2
		local sidePanel = (bagPanel.Visible and bagPanel) or (buildBar.Visible and buildBar) or nil
		if sidePanel then
			local limit = sidePanel.AbsolutePosition.X - bagHud.CraftClearance
			if centerX + halfWidth > limit then
				centerX = math.max(limit - halfWidth, halfWidth + 12)
			end
		end
		craftFrame.Position = UDim2.new(0, centerX, 0.5, 0)
	end
end)
