-- Campfire gauge: a billboard over the camp's campfire showing the fuel left (workspace attributes CampfireFuel, in seconds,
-- and CampfireLit). Three looks: burning, low (below LOW_FRACTION of Config.Campfire.MaxFuel) and out.
-- Between server updates the shown time counts down locally every TICK seconds so it does not jump.
-- Layout follows the "Campfire Gauge" component of the Figma file "Survival Game UI".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end
local UiTheme = require(ReplicatedStorage:WaitForChild("UiTheme"))

local theme = Config.Theme
local campfireCfg = Config.Campfire
local player = Players.LocalPlayer

local WIDTH, HEIGHT = 260, 80
local PAD_X, PAD_Y = 12, 10
local GAP = 12
local BADGE_SIZE = 48
local FLAME_SIZE = 28
local COLUMN_GAP = 6
local TOP_ROW_HEIGHT = 20
local BAR_HEIGHT = 12
local STATUS_HEIGHT = 14
local LOW_FRACTION = 0.25
local OUT_FLAME_TRANSPARENCY = 0.65
local PULSE_TRANSPARENCY = 0.4
local TICK = 0.2
local SEMIBOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.SemiBold)
local FILL_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PULSE_TWEEN = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local WHITE = Color3.new(1, 1, 1)

local BURNING_GRADIENT = ColorSequence.new({
	ColorSequenceKeypoint.new(0, theme.CampfireFuel[1]),
	ColorSequenceKeypoint.new(0.55, theme.CampfireFuel[2]),
	ColorSequenceKeypoint.new(1, theme.CampfireFuel[3]),
})
local LOW_GRADIENT = ColorSequence.new(theme.CampfireLow[1], theme.CampfireLow[2])

local billboard = Instance.new("BillboardGui")
billboard.Name = "CampfireGauge"
billboard.Size = UDim2.fromOffset(WIDTH, HEIGHT)
billboard.StudsOffset = Vector3.new(0, 4.5, 0)
billboard.AlwaysOnTop = false
billboard.LightInfluence = 0
billboard.MaxDistance = 140
billboard.ResetOnSpawn = false
billboard.Enabled = false

-- Panel: horizontal, badge then the text / bar column, items centred vertically
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromScale(1, 1)
UiTheme.panel(panel, UDim.new(0, 12))
panel.Parent = billboard

local panelPadding = Instance.new("UIPadding")
panelPadding.PaddingLeft = UDim.new(0, PAD_X)
panelPadding.PaddingRight = UDim.new(0, PAD_X)
panelPadding.PaddingTop = UDim.new(0, PAD_Y)
panelPadding.PaddingBottom = UDim.new(0, PAD_Y)
panelPadding.Parent = panel

local panelLayout = Instance.new("UIListLayout")
panelLayout.FillDirection = Enum.FillDirection.Horizontal
panelLayout.SortOrder = Enum.SortOrder.LayoutOrder
panelLayout.VerticalAlignment = Enum.VerticalAlignment.Center
panelLayout.Padding = UDim.new(0, GAP)
panelLayout.Parent = panel

-- Badge: dark circle with the flame; its ring shows the state
local badge = Instance.new("Frame")
badge.Name = "Badge"
badge.LayoutOrder = 1
badge.Size = UDim2.fromOffset(BADGE_SIZE, BADGE_SIZE)
badge.BackgroundColor3 = theme.BarTrack
badge.BorderSizePixel = 0
badge.Parent = panel

local badgeCorner = Instance.new("UICorner")
badgeCorner.CornerRadius = UDim.new(0.5, 0)
badgeCorner.Parent = badge

local badgeStroke = Instance.new("UIStroke")
badgeStroke.Thickness = 2
badgeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
badgeStroke.Color = theme.Accent
badgeStroke.Parent = badge

local flame = UiTheme.icon("Campfire", FLAME_SIZE)
flame.AnchorPoint = Vector2.new(0.5, 0.5)
flame.Position = UDim2.fromScale(0.5, 0.5)
flame.Parent = badge

-- Right column: title + time, the fuel bar, the status line
local column = Instance.new("Frame")
column.Name = "Info"
column.LayoutOrder = 2
column.Size = UDim2.new(1, -(BADGE_SIZE + GAP), 1, 0)
column.BackgroundTransparency = 1
column.Parent = panel

local columnLayout = Instance.new("UIListLayout")
columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
columnLayout.VerticalAlignment = Enum.VerticalAlignment.Center
columnLayout.Padding = UDim.new(0, COLUMN_GAP)
columnLayout.Parent = column

local topRow = Instance.new("Frame")
topRow.Name = "Top"
topRow.LayoutOrder = 1
topRow.Size = UDim2.new(1, 0, 0, TOP_ROW_HEIGHT)
topRow.BackgroundTransparency = 1
topRow.Parent = column

local title = UiTheme.label({
	Name = "Title",
	Text = "CAMPFIRE",
	TextSize = 11,
	Color = theme.MutedText,
	XAlign = Enum.TextXAlignment.Left,
	Parent = topRow,
})
title.FontFace = SEMIBOLD

local timeLabel = UiTheme.label({
	Name = "Time",
	Heading = true,
	TextSize = 18,
	XAlign = Enum.TextXAlignment.Right,
	Parent = topRow,
})

local track = Instance.new("Frame")
track.Name = "Bar"
track.LayoutOrder = 2
track.Size = UDim2.new(1, 0, 0, BAR_HEIGHT)
track.BackgroundColor3 = theme.BarTrack
track.BorderSizePixel = 0
track.Parent = column

local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(0, 6)
trackCorner.Parent = track

local trackStroke = Instance.new("UIStroke")
trackStroke.Thickness = 1
trackStroke.Color = theme.Stroke
trackStroke.Transparency = theme.StrokeTransparency
trackStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
trackStroke.Parent = track

local fill = Instance.new("Frame")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = WHITE
fill.BorderSizePixel = 0
fill.Parent = track

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0, 6)
fillCorner.Parent = fill

local fillGradient = Instance.new("UIGradient")
fillGradient.Color = BURNING_GRADIENT
fillGradient.Parent = fill

local status = UiTheme.label({
	Name = "Status",
	LayoutOrder = 3,
	TextSize = 11,
	XAlign = Enum.TextXAlignment.Left,
	Size = UDim2.new(1, 0, 0, STATUS_HEIGHT),
	Parent = column,
})

-- State
local serverFuel = workspace:GetAttribute("CampfireFuel") or 0
local serverClock = os.clock()
local shownRatio = -1
local shownState
local sizeTween, pulseTween

local function setPulse(on: boolean)
	if (pulseTween ~= nil) == on then
		return
	end
	if pulseTween then
		pulseTween:Cancel()
		pulseTween = nil
	end
	fill.BackgroundTransparency = 0
	if on then
		pulseTween = TweenService:Create(fill, PULSE_TWEEN, { BackgroundTransparency = PULSE_TRANSPARENCY })
		pulseTween:Play()
	end
end

local function render()
	local lit = workspace:GetAttribute("CampfireLit") == true
	local fuel = serverFuel
	if lit then
		fuel = math.max(0, serverFuel - (os.clock() - serverClock))
	end
	local out = not lit or fuel <= 0
	local state = out and "Out" or (fuel < campfireCfg.MaxFuel * LOW_FRACTION and "Low" or "Burning")

	if out then
		timeLabel.Text = "OUT"
		timeLabel.TextColor3 = theme.Danger
	else
		local seconds = math.ceil(fuel)
		timeLabel.Text = string.format("%d:%02d", seconds // 60, seconds % 60)
		timeLabel.TextColor3 = theme.Text
	end

	if state ~= shownState then
		shownState = state
		badgeStroke.Color = state == "Burning" and theme.Accent or (state == "Low" and theme.Danger or theme.Stroke)
		UiTheme.fadeIcon(flame, out and OUT_FLAME_TRANSPARENCY or 0)
		fillGradient.Color = state == "Low" and LOW_GRADIENT or BURNING_GRADIENT
		fill.Visible = not out
		setPulse(state == "Low")
		status.Text = state == "Burning" and "Safe zone lit" or (state == "Low" and "Add wood soon!" or "Add wood to relight")
		status.TextColor3 = state == "Burning" and theme.Good or theme.Danger
	end

	local ratio = out and 0 or math.clamp(fuel / campfireCfg.MaxFuel, 0, 1)
	if math.abs(ratio - shownRatio) > 1e-4 then
		shownRatio = ratio
		if sizeTween then
			sizeTween:Cancel()
		end
		sizeTween = TweenService:Create(fill, FILL_TWEEN, { Size = UDim2.fromScale(ratio, 1) })
		sizeTween:Play()
	end
end

workspace:GetAttributeChangedSignal("CampfireFuel"):Connect(function()
	serverFuel = workspace:GetAttribute("CampfireFuel") or 0
	serverClock = os.clock()
	render()
end)
workspace:GetAttributeChangedSignal("CampfireLit"):Connect(function()
	serverClock = os.clock()
	render()
end)

billboard.Parent = player:WaitForChild("PlayerGui")

-- The camp (and its Campfire part) is built by the server at runtime: keep the billboard on it, also if it is rebuilt
local function findCampfire(): BasePart?
	local camp = workspace:FindFirstChild("Camp")
	local campfire = camp and camp:FindFirstChild("Campfire")
	return if campfire and campfire:IsA("BasePart") then campfire else nil
end

while true do
	local adornee = billboard.Adornee
	if not adornee or not adornee:IsDescendantOf(workspace) then
		local campfire = findCampfire()
		billboard.Adornee = campfire
		billboard.Enabled = campfire ~= nil
	end
	render()
	task.wait(TICK)
end
