-- UiTheme: the dark-survival HUD look, built from Config.Theme. Every HUD script styles its pieces through these helpers.
-- Config.Theme is read when each piece is made, so filling in Theme.Images later needs no code change
-- (an icon whose image is "" shows the Theme.Fallback emoji instead).
--
--   panel(obj, radius?)            panel look on a Frame / text-less button; returns its UIStroke
--   tint(obj, color, alpha)        panel background blended toward a colour (e.g. the death banner's red)
--   setStroke(obj, color)          recolour a panel's border
--   label(props)                   TextLabel in the theme fonts / colours
--   icon(key, size)                icon holder Frame (image or emoji); setIcon / tintIcon / fadeIcon change it
--   button(props)                  styled TextButton (+ optional icon and label); setOn / setHighlight / setBaseStroke
--   roundButton(props)             circular touch button: icon with a tiny label under it
--   bar(kind, size)                Health / Hunger bar: { Track, Fill, Value, set(current, max), setPulse(on) }
--   scroll(props)                  ScrollingFrame list filling a panel (thin themed scrollbar); returns it and its UIListLayout
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local UiTheme = {}

local WHITE = Color3.new(1, 1, 1)
local BAR_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local PULSE_TWEEN = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local PULSE_TRANSPARENCY = 0.45
local BAR_RADIUS = UDim.new(0, 6)
local SCROLL_INSET = 2 -- px of a scrolling panel's padding kept inside the canvas so child strokes are not clipped
local SCROLL_IMAGE = "rbxasset://textures/ui/Scroll/scroll-middle.png" -- plain bar for all three scrollbar parts

local function radiusOf(radius: UDim?): UDim
	return radius or UDim.new(0, Config.Theme.CornerRadius)
end

-- A UIGradient multiplies the background colour, so panels use PanelLight as the background and the gradient
-- darkens it to Panel at the bottom. A gradient only shades the object it sits on, never its children
-- (which is why styled buttons carry their text in a child label).
local function shadeSequence(): ColorSequence
	local t = Config.Theme
	local function ratio(dark: number, light: number): number
		return light > 0 and math.clamp(dark / light, 0, 1) or 1
	end
	local bottom = Color3.new(ratio(t.Panel.R, t.PanelLight.R), ratio(t.Panel.G, t.PanelLight.G), ratio(t.Panel.B, t.PanelLight.B))
	return ColorSequence.new(WHITE, bottom)
end

local function ensure(parent: Instance, className: string): any
	local existing = parent:FindFirstChildOfClass(className)
	if existing then
		return existing
	end
	local created = Instance.new(className)
	created.Parent = parent
	return created
end

function UiTheme.panel(obj: GuiObject, radius: UDim?): UIStroke
	local t = Config.Theme
	obj.BackgroundColor3 = t.PanelLight
	obj.BackgroundTransparency = t.PanelTransparency
	obj.BorderSizePixel = 0
	ensure(obj, "UICorner").CornerRadius = radiusOf(radius)
	local stroke = ensure(obj, "UIStroke")
	stroke.Color = t.Stroke
	stroke.Transparency = t.StrokeTransparency
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	if not obj:IsA("TextLabel") and not obj:IsA("TextBox") then
		local gradient = ensure(obj, "UIGradient")
		gradient.Rotation = 90
		gradient.Color = shadeSequence()
	end
	return stroke
end

function UiTheme.tint(obj: GuiObject, color: Color3, alpha: number)
	obj.BackgroundColor3 = Config.Theme.PanelLight:Lerp(color, alpha)
end

function UiTheme.setStroke(obj: GuiObject, color: Color3)
	local stroke = obj:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color
	end
end

function UiTheme.hex(color: Color3): string
	return "#" .. color:ToHex()
end

-- props: Name, Text, Heading (Theme.Font instead of BodyFont), TextSize, Color, MaxTextSize (scaled heading),
-- Size, Position, AnchorPoint, XAlign, YAlign, AutomaticSize, Wrapped, RichText, LayoutOrder, Parent
function UiTheme.label(props): TextLabel
	local t = Config.Theme
	local label = Instance.new("TextLabel")
	label.Name = props.Name or "Label"
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = props.Heading and t.Font or t.BodyFont
	label.TextColor3 = props.Color or t.Text
	label.Text = props.Text or ""
	label.Size = props.Size or UDim2.fromScale(1, 1)
	label.Position = props.Position or UDim2.new()
	label.AnchorPoint = props.AnchorPoint or Vector2.zero
	label.TextXAlignment = props.XAlign or Enum.TextXAlignment.Center
	label.TextYAlignment = props.YAlign or Enum.TextYAlignment.Center
	label.TextWrapped = props.Wrapped == true
	label.RichText = props.RichText == true
	if props.AutomaticSize then
		label.AutomaticSize = props.AutomaticSize
	end
	if props.LayoutOrder then
		label.LayoutOrder = props.LayoutOrder
	end
	if props.MaxTextSize then
		label.TextScaled = true
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize = props.MaxTextSize
		constraint.Parent = label
	else
		label.TextSize = props.TextSize or 15
	end
	if props.Parent then
		label.Parent = props.Parent
	end
	return label
end

-- Icons: a transparent holder Frame (attribute IconKey) with one child, an ImageLabel "Image" or an emoji TextLabel "Emoji".
-- Attributes IconTint (Color3 override) and IconFade (transparency) survive setIcon.
local function paintIcon(holder: Frame)
	local t = Config.Theme
	local key = holder:GetAttribute("IconKey")
	local tint = holder:GetAttribute("IconTint")
	local fade = holder:GetAttribute("IconFade") or 0
	local image = holder:FindFirstChild("Image")
	if image then
		image.ImageColor3 = tint or t.ImageTint[key] or WHITE
		image.ImageTransparency = fade
	end
	local emoji = holder:FindFirstChild("Emoji")
	if emoji then
		emoji.TextColor3 = tint or t.Text
		emoji.TextTransparency = fade
	end
end

local function buildIcon(holder: Frame)
	local t = Config.Theme
	local key = holder:GetAttribute("IconKey")
	for _, child in ipairs(holder:GetChildren()) do
		child:Destroy()
	end
	local imageId = t.Images[key]
	if imageId and imageId ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Image"
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.Image = imageId
		image.ScaleType = Enum.ScaleType.Fit
		image.Parent = holder
	else
		local emoji = Instance.new("TextLabel")
		emoji.Name = "Emoji"
		emoji.Size = UDim2.fromScale(1, 1)
		emoji.BackgroundTransparency = 1
		emoji.Font = t.Font
		emoji.TextScaled = true
		emoji.Text = t.Fallback[key] or "?"
		emoji.Parent = holder
	end
	paintIcon(holder)
end

function UiTheme.icon(key: string, size: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder:SetAttribute("IconKey", key)
	buildIcon(holder)
	return holder
end

function UiTheme.setIcon(holder: Frame, key: string)
	if holder:GetAttribute("IconKey") == key then
		return
	end
	holder:SetAttribute("IconKey", key)
	buildIcon(holder)
end

-- color nil = back to the theme tint
function UiTheme.tintIcon(holder: Frame, color: Color3?)
	if holder:GetAttribute("IconTint") == color then
		return
	end
	holder:SetAttribute("IconTint", color)
	paintIcon(holder)
end

function UiTheme.fadeIcon(holder: Frame, transparency: number)
	if (holder:GetAttribute("IconFade") or 0) == transparency then
		return
	end
	holder:SetAttribute("IconFade", transparency)
	paintIcon(holder)
end

-- Buttons: state lives in attributes (UiOn, UiHover, UiPressed, UiHighlight, UiBaseStroke) and refresh() derives the look.
local function refreshButton(button: GuiButton)
	local t = Config.Theme
	local on = button:GetAttribute("UiOn") == true
	local accent = on or button:GetAttribute("UiHover") == true or button:GetAttribute("UiPressed") == true or button:GetAttribute("UiHighlight") == true
	button.BackgroundColor3 = on and t.AccentDark or t.PanelLight
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = accent and t.Accent or (button:GetAttribute("UiBaseStroke") or t.Stroke)
		stroke.Transparency = accent and 0 or t.StrokeTransparency
	end
end

local function setFlag(button: GuiButton, attribute: string, value: boolean)
	if (button:GetAttribute(attribute) == true) == value then
		return
	end
	button:SetAttribute(attribute, value)
	refreshButton(button)
end

function UiTheme.setOn(button: GuiButton, on: boolean)
	setFlag(button, "UiOn", on)
end

function UiTheme.setHighlight(button: GuiButton, on: boolean)
	setFlag(button, "UiHighlight", on)
end

function UiTheme.setBaseStroke(button: GuiButton, color: Color3?)
	button:SetAttribute("UiBaseStroke", color)
	refreshButton(button)
end

-- props: Name, Size, CornerRadius, Icon (key), IconSize, Text (nil = no label), Heading, TextSize, XAlign, Padding, RightInset
-- Returns the button, its label (if Text was given) and its icon holder (if Icon was given).
function UiTheme.button(props): (TextButton, TextLabel?, Frame?)
	local button = Instance.new("TextButton")
	button.Name = props.Name or "Button"
	button.Text = ""
	button.AutoButtonColor = false
	button.Size = props.Size or UDim2.fromOffset(120, 40)
	UiTheme.panel(button, props.CornerRadius)

	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			setFlag(button, "UiHover", true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			setFlag(button, "UiPressed", true)
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			setFlag(button, "UiHover", false)
			setFlag(button, "UiPressed", false)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			setFlag(button, "UiPressed", false)
		end
	end)

	local pad = props.Padding or 8
	local iconHolder
	local textLeft = pad
	if props.Icon then
		local iconSize = props.IconSize or 24
		iconHolder = UiTheme.icon(props.Icon, iconSize)
		iconHolder.AnchorPoint = Vector2.new(0, 0.5)
		iconHolder.Position = UDim2.new(0, pad, 0.5, 0)
		iconHolder.Parent = button
		textLeft = pad + iconSize + 6
	end
	local label
	if props.Text then
		label = UiTheme.label({
			Name = "Label",
			Text = props.Text,
			Heading = props.Heading,
			TextSize = props.TextSize or 15,
			Position = UDim2.fromOffset(textLeft, 0),
			Size = UDim2.new(1, -(textLeft + pad + (props.RightInset or 0)), 1, 0),
			XAlign = props.XAlign or (props.Icon and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center),
			Parent = button,
		})
	end
	refreshButton(button)
	return button, label, iconHolder
end

-- props: Name, Icon, Text, Size (diameter), IconSize, TextSize
function UiTheme.roundButton(props): (TextButton, TextLabel, Frame)
	local size = props.Size or 72
	local button = UiTheme.button({ Name = props.Name, Size = UDim2.fromOffset(size, size), CornerRadius = UDim.new(0.5, 0) })
	local textSize = props.TextSize or 11
	local iconHolder = UiTheme.icon(props.Icon, props.IconSize or 38)
	iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	iconHolder.Position = UDim2.new(0.5, 0, 0.5, -math.ceil(textSize / 2) - 1)
	iconHolder.Parent = button
	local label = UiTheme.label({
		Name = "Label",
		Text = props.Text,
		TextSize = textSize,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -math.floor(size * 0.1)),
		Size = UDim2.new(0.8, 0, 0, textSize + 2),
		Parent = button,
	})
	return button, label, iconHolder
end

-- props: Name, Padding (the panel's inner padding), Gap (list spacing), Parent (the panel)
-- A ScrollingFrame filling the panel: vertical list, AutomaticCanvasSize Y, thin themed scrollbar. The panel padding is
-- split so SCROLL_INSET px of it sit inside the canvas, which keeps the children's border strokes from being clipped.
-- Content height of the panel = layout.AbsoluteContentSize.Y + 2 * Padding. Returns the ScrollingFrame and its UIListLayout.
function UiTheme.scroll(props): (ScrollingFrame, UIListLayout)
	local t = Config.Theme
	local padding = props.Padding or 8
	local inset = math.min(SCROLL_INSET, padding)

	local outer = Instance.new("UIPadding")
	outer.PaddingTop = UDim.new(0, padding - inset)
	outer.PaddingBottom = UDim.new(0, padding - inset)
	outer.PaddingLeft = UDim.new(0, padding - inset)
	outer.PaddingRight = UDim.new(0, padding - inset)
	outer.Parent = props.Parent

	local scroller = Instance.new("ScrollingFrame")
	scroller.Name = props.Name or "Scroll"
	scroller.Size = UDim2.fromScale(1, 1)
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.CanvasSize = UDim2.new()
	scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.ScrollBarThickness = t.ScrollBarThickness
	scroller.ScrollBarImageColor3 = t.Stroke
	scroller.ScrollBarImageTransparency = 0
	scroller.TopImage = SCROLL_IMAGE
	scroller.MidImage = SCROLL_IMAGE
	scroller.BottomImage = SCROLL_IMAGE
	scroller.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroller.Parent = props.Parent

	local inner = Instance.new("UIPadding")
	inner.PaddingTop = UDim.new(0, inset)
	inner.PaddingBottom = UDim.new(0, inset)
	inner.PaddingLeft = UDim.new(0, inset)
	inner.PaddingRight = UDim.new(0, inset)
	inner.Parent = scroller

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, props.Gap or 6)
	layout.Parent = scroller
	return scroller, layout
end

-- kind: "Health" or "Hunger" (the Theme gradient of the same name)
function UiTheme.bar(kind: string, size: UDim2)
	local t = Config.Theme
	local track = Instance.new("Frame")
	track.Name = kind .. "Bar"
	track.Size = size
	track.BackgroundColor3 = t.BarTrack
	track.BorderSizePixel = 0
	ensure(track, "UICorner").CornerRadius = BAR_RADIUS
	local stroke = ensure(track, "UIStroke")
	stroke.Color = t.Stroke
	stroke.Transparency = t.StrokeTransparency
	stroke.Thickness = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = WHITE
	fill.BorderSizePixel = 0
	ensure(fill, "UICorner").CornerRadius = BAR_RADIUS
	local gradient = ensure(fill, "UIGradient")
	gradient.Color = ColorSequence.new(t[kind][1], t[kind][2])
	fill.Parent = track

	local value = UiTheme.label({ Name = "Value", Heading = true, TextSize = 13 })
	value.TextStrokeTransparency = 0.5
	value.ZIndex = 2
	value.Parent = track

	local bar = { Track = track, Fill = fill, Value = value }
	local ratio = 1
	local sizeTween, pulseTween

	function bar.set(current: number, max: number)
		value.Text = string.format("%d / %d", math.floor(current + 0.5), math.floor(max + 0.5))
		local newRatio = max > 0 and math.clamp(current / max, 0, 1) or 0
		if newRatio == ratio then
			return
		end
		ratio = newRatio
		if sizeTween then
			sizeTween:Cancel()
		end
		sizeTween = TweenService:Create(fill, BAR_TWEEN, { Size = UDim2.fromScale(ratio, 1) })
		sizeTween:Play()
	end

	function bar.setPulse(on: boolean)
		if (pulseTween ~= nil) == on then
			return
		end
		if on then
			fill.BackgroundTransparency = 0
			pulseTween = TweenService:Create(fill, PULSE_TWEEN, { BackgroundTransparency = PULSE_TRANSPARENCY })
			pulseTween:Play()
		else
			pulseTween:Cancel()
			pulseTween = nil
			fill.BackgroundTransparency = 0
		end
	end

	return bar
end

return UiTheme
