local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if not Config.IsLobby then
	return
end

local hud = Config.PartyHud
local cfg = Config.Party
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local actionRemote = remotes:WaitForChild("PartyAction")
local updateRemote = remotes:WaitForChild("PartyUpdate")

local gui = Instance.new("ScreenGui")
gui.Name = "PartyHud"
gui.ResetOnSpawn = false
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
title.TextColor3 = hud.TextColor
title.Text = hud.TitleText
title.Parent = frame

local status = Instance.new("TextLabel")
status.Name = "Status"
status.LayoutOrder = 2
status.Size = UDim2.new(1, 0, 0, hud.RowHeight)
status.BackgroundTransparency = 1
status.TextScaled = true
status.Font = Enum.Font.Gotham
status.TextColor3 = hud.TextColor
status.Text = string.format(hud.IdleText, cfg.MaxSize)
status.Parent = frame

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.LayoutOrder = 3
list.Size = UDim2.new(1, 0, 0, hud.ListHeight)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollBarThickness = 6
list.Parent = frame

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Padding = UDim.new(0, hud.Gap)
listLayout.Parent = list

local emptyLabel = Instance.new("TextLabel")
emptyLabel.Name = "Empty"
emptyLabel.Size = UDim2.new(1, 0, 0, hud.RowHeight)
emptyLabel.BackgroundTransparency = 1
emptyLabel.TextScaled = true
emptyLabel.Font = Enum.Font.Gotham
emptyLabel.TextColor3 = hud.TextColor
emptyLabel.Text = hud.EmptyText
emptyLabel.Parent = list

local buttons = {}
for i, definition in ipairs({
	{ Name = "Create", Text = hud.CreateText, Color = hud.ButtonColor, Action = "Create" },
	{ Name = "Leave", Text = hud.LeaveText, Color = hud.LeaveColor, Action = "Leave" },
	{ Name = "Start", Text = hud.StartText, Color = hud.StartColor, Action = "Start" },
}) do
	local button = Instance.new("TextButton")
	button.Name = definition.Name
	button.LayoutOrder = 3 + i
	button.Size = UDim2.new(1, 0, 0, hud.ButtonHeight)
	button.BackgroundColor3 = definition.Color
	button.BorderSizePixel = 0
	button.TextScaled = true
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = hud.TextColor
	button.Text = definition.Text
	button.Parent = frame

	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, hud.CornerRadius)
	buttonCorner.Parent = button

	button.Activated:Connect(function()
		actionRemote:FireServer(definition.Action)
	end)
	buttons[definition.Name] = button
end

local rows = {}
updateRemote.OnClientEvent:Connect(function(parties, myId, message)
	for _, row in ipairs(rows) do
		row:Destroy()
	end
	rows = {}

	local mine = nil
	for _, entry in ipairs(parties) do
		if entry.Id == myId then
			mine = entry
		end

		local row = Instance.new("Frame")
		row.Name = "Party_" .. entry.Id
		row.LayoutOrder = entry.Id
		row.Size = UDim2.new(1, 0, 0, hud.RowHeight)
		row.BackgroundTransparency = 1
		row.Parent = list
		table.insert(rows, row)

		local rowLabel = Instance.new("TextLabel")
		rowLabel.Size = UDim2.new(1, -(hud.JoinWidth + hud.Gap), 1, 0)
		rowLabel.BackgroundTransparency = 1
		rowLabel.TextScaled = true
		rowLabel.Font = Enum.Font.Gotham
		rowLabel.TextXAlignment = Enum.TextXAlignment.Left
		rowLabel.TextColor3 = hud.TextColor
		rowLabel.Text = string.format(hud.RowText, entry.Leader, entry.Count, cfg.MaxSize)
		rowLabel.Parent = row

		if not myId and entry.Count < cfg.MaxSize then
			local joinButton = Instance.new("TextButton")
			joinButton.AnchorPoint = Vector2.new(1, 0)
			joinButton.Position = UDim2.fromScale(1, 0)
			joinButton.Size = UDim2.new(0, hud.JoinWidth, 1, 0)
			joinButton.BackgroundColor3 = hud.ButtonColor
			joinButton.BorderSizePixel = 0
			joinButton.TextScaled = true
			joinButton.Font = Enum.Font.GothamBold
			joinButton.TextColor3 = hud.TextColor
			joinButton.Text = hud.JoinText
			joinButton.Parent = row

			local joinCorner = Instance.new("UICorner")
			joinCorner.CornerRadius = UDim.new(0, hud.CornerRadius)
			joinCorner.Parent = joinButton

			joinButton.Activated:Connect(function()
				actionRemote:FireServer("Join", entry.Id)
			end)
		end
	end

	emptyLabel.Visible = #parties == 0
	buttons.Create.Visible = mine == nil
	buttons.Leave.Visible = mine ~= nil
	buttons.Start.Visible = mine ~= nil and mine.LeaderId == player.UserId and mine.Count >= cfg.MinSize

	status.Text = message or (mine and string.format(hud.PartyText, mine.Leader, mine.Count, cfg.MaxSize) or string.format(hud.IdleText, cfg.MaxSize))
end)

actionRemote:FireServer("Refresh")
