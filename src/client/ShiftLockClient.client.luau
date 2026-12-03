-- Shift lock: press Shift (PC) or tap the on-screen button (touch) to toggle it.
-- While on: the mouse locks to the centre (PC), the camera sits over the shoulder and the character faces where the camera looks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local UiTheme = require(ReplicatedStorage:WaitForChild("UiTheme"))

local cfg = Config.ShiftLock
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local enabled = false

local gui = Instance.new("ScreenGui")
gui.Name = "ShiftLockGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local button = UiTheme.roundButton({
	Name = "ShiftLockButton",
	Icon = "ShiftLock",
	Text = cfg.Button.Text,
	Size = cfg.Button.Size,
	IconSize = cfg.Button.IconSize,
	TextSize = cfg.Button.TextSize,
})
button.AnchorPoint = Vector2.new(1, 1)
button.Position = UDim2.new(1, -cfg.Button.RightOffset, 1, -cfg.Button.BottomOffset)
button.Visible = UserInputService.TouchEnabled
button.Parent = gui

local function getHumanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function apply()
	UiTheme.setOn(button, enabled)
	local humanoid = getHumanoid()
	if humanoid then
		humanoid.AutoRotate = not enabled
		humanoid.CameraOffset = enabled and cfg.CameraOffset or Vector3.zero
	end
	if not enabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

local function toggle()
	enabled = not enabled
	apply()
end

button.Activated:Connect(toggle)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if table.find(cfg.Keys, input.KeyCode) then
		toggle()
	end
end)

player.CharacterAdded:Connect(function(character)
	character:WaitForChild("Humanoid")
	apply()
end)
apply()

-- Runs right after the camera scripts each frame, so the mouse lock and facing win over them.
RunService:BindToRenderStep("ShiftLock", Enum.RenderPriority.Camera.Value + 1, function()
	if not enabled then
		return
	end
	if UserInputService.MouseEnabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = getHumanoid()
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (camera and humanoid and root and root:IsA("BasePart")) then
		return
	end
	if humanoid.Health <= 0 or humanoid.Sit or camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local look = camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
end)
