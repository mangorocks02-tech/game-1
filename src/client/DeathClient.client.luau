local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end
local UiTheme = require(ReplicatedStorage:WaitForChild("UiTheme"))

local theme = Config.Theme
local hud = Config.DeathHud
local cfg = Config.Death
local player = Players.LocalPlayer
local dropRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DropBody")

local gui = Instance.new("ScreenGui")
gui.Name = "DeathHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Bottom-centre column: the drop button over the banner. Its width keeps clear of the right-side panels
-- (and mirrors that margin on the left): min(Width, screen width - 2 * (BagHud.PanelWidth + SideMargin)).
local column = Instance.new("Frame")
column.Name = "Column"
column.AnchorPoint = Vector2.new(0.5, 1)
column.Position = UDim2.new(0.5, 0, 1, -hud.BottomOffset)
column.Size = UDim2.fromOffset(hud.Width, 0)
column.AutomaticSize = Enum.AutomaticSize.Y
column.BackgroundTransparency = 1
column.Parent = gui

local columnLayout = Instance.new("UIListLayout")
columnLayout.SortOrder = Enum.SortOrder.LayoutOrder
columnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
columnLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
columnLayout.Padding = UDim.new(0, hud.Gap)
columnLayout.Parent = column

-- Banner: down / carrying / everyone down. A dark panel tinted toward DeadColor / CarryColor.
-- At least Height tall; the text wraps and the banner grows to fit it.
local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.LayoutOrder = 2
banner.Size = UDim2.new(1, 0, 0, hud.Height)
banner.AutomaticSize = Enum.AutomaticSize.Y
UiTheme.panel(banner, UDim.new(0, hud.CornerRadius))
banner.Visible = false
banner.Parent = column

local bannerPadding = Instance.new("UIPadding")
bannerPadding.PaddingLeft = UDim.new(0, hud.PaddingX)
bannerPadding.PaddingRight = UDim.new(0, hud.PaddingX)
bannerPadding.PaddingTop = UDim.new(0, hud.PaddingY)
bannerPadding.PaddingBottom = UDim.new(0, hud.PaddingY)
bannerPadding.Parent = banner

local bannerLayout = Instance.new("UIListLayout")
bannerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
bannerLayout.Parent = banner

local bannerText = UiTheme.label({
	Name = "Text",
	Heading = true,
	TextSize = hud.TextSize,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	Wrapped = true,
	Parent = banner,
})

-- Drop button (also reachable by key / gamepad button)
local dropButton = UiTheme.button({
	Name = "DropButton",
	Size = UDim2.fromOffset(hud.DropButtonWidth, hud.DropButtonHeight),
	Text = hud.DropButtonText,
	Heading = true,
	TextSize = 16,
})
dropButton.LayoutOrder = 1
dropButton.Visible = false
dropButton.Parent = column

dropButton.Activated:Connect(function()
	dropRemote:FireServer()
end)

-- Banner width follows the screen width (never narrower than the drop button)
local function fitWidth()
	local width = math.min(hud.Width, gui.AbsoluteSize.X - 2 * (Config.BagHud.PanelWidth + hud.SideMargin))
	column.Size = UDim2.fromOffset(math.max(width, hud.DropButtonWidth), 0)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitWidth)
local viewportConnection
local function watchCamera()
	if viewportConnection then
		viewportConnection:Disconnect()
		viewportConnection = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		viewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitWidth)
	end
	fitWidth()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if (input.KeyCode == cfg.DropKey or input.KeyCode == cfg.DropGamepadKey) and player:GetAttribute("CarryingBody") ~= nil then
		dropRemote:FireServer()
	end
end)

RunService.RenderStepped:Connect(function()
	local down = player:GetAttribute("Down") == true
	local carrying = player:GetAttribute("CarryingBody") ~= nil
	local gameOver = workspace:GetAttribute("GameOver") == true

	banner.Visible = down or carrying or gameOver
	bannerText.Text = gameOver and hud.GameOverText or (down and hud.DeadText or hud.CarryText)
	local dead = gameOver or down
	UiTheme.tint(banner, dead and hud.DeadColor or hud.CarryColor, 0.45)
	UiTheme.setStroke(banner, dead and theme.Danger or theme.Accent)
	dropButton.Visible = carrying and not down

	-- While down, the camera watches over the body
	if down then
		local bodies = workspace:FindFirstChild("Bodies")
		local body = bodies and bodies:FindFirstChild("Body_" .. player.UserId)
		local camera = workspace.CurrentCamera
		if body and camera.CameraSubject ~= body then
			camera.CameraSubject = body
		end
	end
end)

-- A revived character gets the camera back
player.CharacterAdded:Connect(function(character)
	workspace.CurrentCamera.CameraSubject = character:WaitForChild("Humanoid")
end)
