local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local win = Config.Win
local hud = Config.WinHud
local player = Players.LocalPlayer
local leaveRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("LeaveGame")

local gui = Instance.new("ScreenGui")
gui.Name = "WinHud"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Name = "Panel"
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Position = UDim2.fromScale(0.5, 0.5)
frame.Size = UDim2.fromOffset(hud.Width, 0)
frame.AutomaticSize = Enum.AutomaticSize.Y
frame.BackgroundColor3 = hud.BackgroundColor
frame.BackgroundTransparency = hud.BackgroundTransparency
frame.BorderSizePixel = 0
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, hud.CornerRadius)
corner.Parent = frame

local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, hud.Padding)
padding.PaddingBottom = UDim.new(0, hud.Padding)
padding.PaddingLeft = UDim.new(0, hud.Padding)
padding.PaddingRight = UDim.new(0, hud.Padding)
padding.Parent = frame

local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, hud.Gap)
layout.Parent = frame

local title = Instance.new("TextLabel")
title.Name = "Title"
title.LayoutOrder = 1
title.Size = UDim2.new(1, 0, 0, hud.TitleHeight)
title.BackgroundTransparency = 1
title.TextScaled = true
title.Font = Enum.Font.GothamBold
title.TextColor3 = hud.TitleColor
title.Text = win.Title
title.Parent = frame

local text = Instance.new("TextLabel")
text.Name = "Text"
text.LayoutOrder = 2
text.Size = UDim2.new(1, 0, 0, hud.TextHeight)
text.BackgroundTransparency = 1
text.TextScaled = true
text.Font = Enum.Font.Gotham
text.TextColor3 = hud.TextColor
text.Parent = frame

local keepButton = Instance.new("TextButton")
keepButton.Name = "KeepPlaying"
keepButton.LayoutOrder = 3
keepButton.Size = UDim2.new(1, 0, 0, hud.ButtonHeight)
keepButton.BackgroundColor3 = hud.KeepColor
keepButton.BorderSizePixel = 0
keepButton.TextScaled = true
keepButton.Font = Enum.Font.GothamBold
keepButton.TextColor3 = hud.ButtonTextColor
keepButton.Text = win.KeepPlayingText
keepButton.Parent = frame

local leaveButton = Instance.new("TextButton")
leaveButton.Name = "Leave"
leaveButton.LayoutOrder = 4
leaveButton.Size = UDim2.new(1, 0, 0, hud.ButtonHeight)
leaveButton.BackgroundColor3 = hud.LeaveColor
leaveButton.BorderSizePixel = 0
leaveButton.TextScaled = true
leaveButton.Font = Enum.Font.GothamBold
leaveButton.TextColor3 = hud.ButtonTextColor
leaveButton.Text = win.LeaveText
leaveButton.Parent = frame

for _, button in ipairs({ keepButton, leaveButton }) do
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, hud.CornerRadius)
	buttonCorner.Parent = button
end

keepButton.Activated:Connect(function()
	gui.Enabled = false
end)

leaveButton.Activated:Connect(function()
	leaveRemote:FireServer()
end)

-- The helicopter flies in first, then the rescue screen offers to keep playing or leave
local shown = false
local function onWon()
	if shown or workspace:GetAttribute("Won") ~= true then
		return
	end
	shown = true
	task.wait(win.HelicopterArriveTime)
	local day = workspace:GetAttribute("Day") or Config.WinDay
	text.Text = string.format(win.Text, day, math.max(player:GetAttribute("BestDay") or 0, day))
	gui.Enabled = true
end
workspace:GetAttributeChangedSignal("Won"):Connect(onWon)
task.spawn(onWon)
