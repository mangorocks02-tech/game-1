local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Config = require(ReplicatedStorage:WaitForChild("Config"))
if Config.IsLobby then
	return
end

local seed = Config.SeedOverride ~= 0 and Config.SeedOverride or Random.new():NextInteger(1, Config.MaxSeed)
local rng = Random.new(seed)
local half = Config.MapSize / 2
local chunkSize = Config.ChunkSize
local mapChunks = math.floor(Config.MapSize / chunkSize)
local camp = Config.Camp

workspace:SetAttribute("MapSeed", seed)

-- Ground (static tiles so streaming handles them cleanly)
local groundFolder = Instance.new("Folder")
groundFolder.Name = "Ground"
local tiles = math.ceil(Config.MapSize / Config.GroundTileSize)
for i = 1, tiles do
	for j = 1, tiles do
		local tile = Instance.new("Part")
		tile.Name = "GroundTile"
		tile.Anchored = true
		tile.Size = Vector3.new(Config.GroundTileSize, Config.GroundThickness, Config.GroundTileSize)
		tile.Position = Vector3.new(
			-half + (i - 0.5) * Config.GroundTileSize,
			-Config.GroundThickness / 2,
			-half + (j - 0.5) * Config.GroundTileSize
		)
		tile.Color = Config.GroundColor
		tile.Material = Enum.Material.Grass
		tile.TopSurface = Enum.SurfaceType.Smooth
		tile.Parent = groundFolder
	end
end
groundFolder.Parent = workspace

-- Camp at one random far edge
local directions = {
	Vector3.new(1, 0, 0),
	Vector3.new(-1, 0, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(0, 0, -1),
}
local side = rng:NextInteger(1, #directions)
local campCenter = directions[side] * (half - camp.EdgeInset)
workspace:SetAttribute("CampPosition", campCenter)
workspace:SetAttribute("CampSide", side)

local campModel = Instance.new("Model")
campModel.Name = "Camp"
campModel.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

local clearing = Instance.new("Part")
clearing.Name = "Clearing"
clearing.Anchored = true
clearing.Shape = Enum.PartType.Cylinder
clearing.Size = Vector3.new(camp.ClearingThickness, camp.ClearingRadius * 2, camp.ClearingRadius * 2)
clearing.CFrame = CFrame.new(campCenter + Vector3.new(0, camp.ClearingThickness / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
clearing.Color = camp.ClearingColor
clearing.Material = Enum.Material.Ground
clearing.Parent = campModel

local placeholders = {
	{ "Campfire", camp.CampfireSize, camp.CampfireOffset, camp.CampfireColor },
}
for _, info in ipairs(placeholders) do
	local part = Instance.new("Part")
	part.Name = info[1]
	part.Anchored = true
	part.Size = info[2]
	part.Position = campCenter + info[3] + Vector3.new(0, info[2].Y / 2, 0)
	part.Color = info[4]
	part.Parent = campModel
end

-- Production line (Config.Camp): hopper/grinder -> chute -> intake bin -> crafting bench, all plain anchored parts except the two
-- motor-driven grinder drums. Every station frame looks at the camp-centre side of the line (its front); `at` flips local x so +x
-- always runs from the grinder toward the bench. `station` keeps what the behaviour under "Camp stations" needs.
local station = {}
do
	local Y = Vector3.yAxis
	local M = Enum.Material
	local grinderPos = campCenter + camp.GrinderOffset
	local benchPos = campCenter + camp.CraftingTableOffset
	local axis = Vector3.new(benchPos.X - grinderPos.X, 0, benchPos.Z - grinderPos.Z).Unit
	local front = Vector3.new(-axis.Z, 0, axis.X)
	if front:Dot(campCenter - (grinderPos + benchPos) / 2) < 0 then
		front = -front
	end
	local grinderFrame = CFrame.lookAt(grinderPos, grinderPos + front)
	local benchFrame = CFrame.lookAt(benchPos, benchPos + front)
	local alongSign = grinderFrame.RightVector:Dot(axis) > 0 and 1 or -1
	local function at(frame, x, y, z)
		return frame * CFrame.new(x * alongSign, y, z)
	end

	local function make(className, parent, name, size, cframe, color, material, props)
		local part = Instance.new(className)
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = cframe
		part.Color = color
		part.Material = material
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		for key, value in pairs(props or {}) do
			part[key] = value
		end
		part.Parent = parent
		return part
	end
	-- Trim nobody should bump into, click or build against
	local deco = { CanCollide = false, CanQuery = false, CanTouch = false }
	local hidden = { CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1 }
	local stone, wood, darkWood = camp.StationStoneColor, camp.StationWoodColor, camp.StationDarkWoodColor
	local iron, steel = camp.StationIronColor, camp.StationSteelColor

	-- Grinder: stone plinth, iron-banded base box, open plank funnel from the base top up to the rim, two drums in the throat
	local W, rim, D = camp.GrinderSize.X, camp.GrinderSize.Y, camp.GrinderSize.Z
	local baseH, inset = camp.GrinderBaseHeight, camp.GrinderThroatInset
	local R, F = grinderFrame.RightVector, grinderFrame.LookVector
	local grinder = Instance.new("Model")
	grinder.Name = "Grinder"
	make("Part", grinder, "Plinth", Vector3.new(W + 0.4, 0.5, D + 0.4), grinderFrame * CFrame.new(0, 0.25, 0), stone, M.Cobblestone)
	local base = make("Part", grinder, "Base", Vector3.new(W, baseH - 0.5, D), grinderFrame * CFrame.new(0, 0.5 + (baseH - 0.5) / 2, 0), stone, M.Slate)
	for _, y in ipairs({ 0.85, baseH - 0.3 }) do
		make("Part", grinder, "Band", Vector3.new(W + 0.12, 0.22, D + 0.12), grinderFrame * CFrame.new(0, y, 0), iron, M.Metal, deco)
	end
	make("Part", grinder, "Throat", Vector3.new(W - 2 * inset, 0.05, D - 2 * inset), grinderFrame * CFrame.new(0, baseH + 0.025, 0), Color3.fromRGB(16, 14, 12), M.SmoothPlastic, deco)

	-- Funnel: per side a sloped plank panel (rectangle + two wedges = a trapezoid) from the throat edge up to the rim, and an iron rim beam
	local rise = rim - baseH
	local slant = math.sqrt(inset * inset + rise * rise)
	for _, side in ipairs({ { F, D / 2, W }, { -F, D / 2, W }, { R, W / 2, D }, { -R, W / 2, D } }) do
		local h, reach, edge = side[1], side[2], side[3]
		local eu = Y:Cross(h) -- along the panel edge
		local ev = (h * inset + Y * rise).Unit -- up the slope
		local origin = grinderPos + Y * baseH + h * (reach - inset) -- middle of the panel's inner (bottom) edge
		local inner = edge - 2 * inset
		make("Part", grinder, "Funnel", Vector3.new(inner, slant, 0.25), CFrame.fromMatrix(origin + ev * slant / 2, eu, ev), wood, M.WoodPlanks)
		for _, s in ipairs({ 1, -1 }) do
			local vx = s == 1 and ev:Cross(eu) or eu:Cross(ev)
			make("WedgePart", grinder, "FunnelCorner", Vector3.new(0.25, slant, inset), CFrame.fromMatrix(origin + eu * s * (inner + inset) / 2 + ev * slant / 2, vx, -ev), wood, M.WoodPlanks)
		end
		make("Part", grinder, "Rim", Vector3.new(edge + 0.3, 0.3, 0.3), CFrame.fromMatrix(grinderPos + Y * (rim - 0.15) + h * reach, eu, Y), iron, M.Metal)
	end
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			make("Part", grinder, "Post", Vector3.new(0.4, rise + 0.45, 0.4), grinderFrame * CFrame.new(sx * W / 2, baseH - 0.1 + (rise + 0.45) / 2, sz * D / 2), darkWood, M.Wood)
		end
	end

	-- Drums: unanchored cylinders (with teeth so the spin shows) on motor hinges to the base; CanCollide off so items still rest on the base
	local drumRadius = camp.GrinderDrumRadius
	local drumLength = D - 2 * inset - 0.3
	station.Drums = {}
	for _, s in ipairs({ -1, 1 }) do
		local drumCFrame = CFrame.fromMatrix(grinderPos + Y * baseH + R * s * (drumRadius + 0.08), F, Y)
		local drum = make("Part", grinder, "Drum", Vector3.new(drumLength, drumRadius * 2, drumRadius * 2), drumCFrame, steel, M.DiamondPlate, {
			Shape = Enum.PartType.Cylinder, Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false,
		})
		for k = 0, 3 do
			local tooth = make("Part", drum, "Tooth", Vector3.new(drumLength - 0.1, 0.16, 0.24), drumCFrame * CFrame.Angles(k * math.pi / 2, 0, 0) * CFrame.new(0, drumRadius, 0), iron, M.Metal, {
				Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Massless = true,
			})
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = drum
			weld.Part1 = tooth
			weld.Parent = tooth
		end
		local axle = Instance.new("Attachment")
		axle.Name = "DrumAxle"
		axle.CFrame = base.CFrame:ToObjectSpace(drumCFrame)
		axle.Parent = base
		local hub = Instance.new("Attachment")
		hub.Name = "Hub"
		hub.Parent = drum
		local hinge = Instance.new("HingeConstraint")
		hinge.Attachment0 = axle
		hinge.Attachment1 = hub
		hinge.ActuatorType = Enum.ActuatorType.Motor
		hinge.MotorMaxTorque = math.huge
		hinge.Parent = drum
		table.insert(station.Drums, { Part = drum, Hinge = hinge, Sign = s })
	end

	-- Chip / spark particles from the throat (toggled with Enabled, which replicates; Emit() on the server would not)
	local fxAttachment = Instance.new("Attachment")
	fxAttachment.Name = "GrindFx"
	fxAttachment.CFrame = base.CFrame:ToObjectSpace(CFrame.new(grinderPos + Y * (baseH + 0.4)))
	fxAttachment.Parent = base
	local function emitter(name, color, light, size)
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Enabled = false
		e.Color = ColorSequence.new(color)
		e.LightEmission = light
		e.LightInfluence = 1 - light
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.3) })
		e.Lifetime = NumberRange.new(0.35, 0.7)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(35, 35)
		e.Acceleration = Vector3.new(0, -40, 0)
		e.Rate = 70
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-300, 300)
		e.Parent = fxAttachment
		return e
	end
	station.ChipFx = emitter("WoodChips", Config.Grinder.ChipColor, 0, 0.35)
	station.SparkFx = emitter("Sparks", Config.Grinder.SparkColor, 1, 0.2)

	-- Outlet on the bench side, where the chute starts
	local outletHeight = camp.GrinderOutletHeight
	make("Part", grinder, "Outlet", Vector3.new(0.1, 0.6, camp.ChuteWidth - 0.3), at(grinderFrame, W / 2 + 0.05, outletHeight, 0), Color3.fromRGB(12, 10, 9), M.SmoothPlastic, deco)
	make("Part", grinder, "OutletFrame", Vector3.new(0.12, 0.16, camp.ChuteWidth + 0.1), at(grinderFrame, W / 2 + 0.06, outletHeight + 0.38, 0), iron, M.Metal, deco)

	-- Chute: sloped plank trough with side rails from the outlet down into the intake bin
	local benchLen, benchH, benchDepth = camp.CraftingTableSize.X, camp.CraftingTableSize.Y, camp.CraftingTableSize.Z
	local binLen, binH, binDepth = camp.IntakeBinSize.X, camp.IntakeBinSize.Y, camp.IntakeBinSize.Z
	local binCenter = benchPos - axis * (benchLen / 2 + camp.IntakeBinGap + binLen / 2)
	local chuteStart = grinderPos + axis * (W / 2) + Y * (outletHeight - 0.3)
	local chuteEnd = binCenter - axis * (binLen / 2 - 0.6) + Y * camp.ChuteEndHeight
	local chuteLength = (chuteEnd - chuteStart).Magnitude
	local chuteFrame = CFrame.lookAt((chuteStart + chuteEnd) / 2, chuteEnd)
	local chuteWidth = camp.ChuteWidth
	local chute = Instance.new("Model")
	chute.Name = "Chute"
	make("Part", chute, "Trough", Vector3.new(chuteWidth, 0.15, chuteLength), chuteFrame * CFrame.new(0, -0.075, 0), wood, M.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		make("Part", chute, "Rail", Vector3.new(0.15, 0.45, chuteLength), chuteFrame * CFrame.new(s * (chuteWidth / 2 + 0.075), 0.15, 0), darkWood, M.Wood)
	end
	for _, t in ipairs({ -0.3, 0.3 }) do
		make("Part", chute, "Strap", Vector3.new(chuteWidth + 0.4, 0.08, 0.2), chuteFrame * CFrame.new(0, -0.19, t * chuteLength), iron, M.Metal, deco)
		for _, s in ipairs({ -1, 1 }) do
			make("Part", chute, "Strap", Vector3.new(0.06, 0.5, 0.2), chuteFrame * CFrame.new(s * (chuteWidth / 2 + 0.18), 0.1, t * chuteLength), iron, M.Metal, deco)
		end
	end
	for _, t in ipairs({ -0.15, 0.2 }) do
		local under = (chuteFrame * CFrame.new(0, -0.15, t * chuteLength)).Position
		local legHeight = under.Y - grinderPos.Y
		for _, s in ipairs({ -1, 1 }) do
			local foot = Vector3.new(under.X, grinderPos.Y + legHeight / 2, under.Z) + F * s * (chuteWidth / 2 - 0.15)
			make("Part", chute, "Leg", Vector3.new(0.25, legHeight, 0.25), CFrame.new(foot) * grinderFrame.Rotation, darkWood, M.Wood)
		end
	end
	local slideStart = CFrame.lookAt(chuteStart, chuteEnd)
	station.SlideStart = slideStart
	station.SlideEnd = slideStart.Rotation + chuteEnd
	station.BinDrop = slideStart.Rotation + binCenter - axis * (binLen / 2 - 0.6) + Y * 0.4

	-- Crafting bench: thick plank top (the "CraftingTable" part other scripts look up), four legs, shelf, iron straps, a vice on the
	-- front corner away from the grinder, and a tool rack / back board behind it that carries the display
	local bench = Instance.new("Model")
	bench.Name = "CraftingBench"
	station.Bench = make("Part", campModel, "CraftingTable", Vector3.new(benchLen, 0.5, benchDepth), benchFrame * CFrame.new(0, benchH - 0.25, 0), wood, M.WoodPlanks)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			make("Part", bench, "Leg", Vector3.new(0.5, benchH - 0.5, 0.5), benchFrame * CFrame.new(sx * (benchLen / 2 - 0.4), (benchH - 0.5) / 2, sz * (benchDepth / 2 - 0.4)), darkWood, M.Wood)
		end
		make("Part", bench, "Strap", Vector3.new(0.3, 0.56, benchDepth + 0.06), benchFrame * CFrame.new(sx * (benchLen / 2 - 1.2), benchH - 0.25, 0), iron, M.Metal, deco)
	end
	for _, sz in ipairs({ -1, 1 }) do
		make("Part", bench, "Apron", Vector3.new(benchLen - 1.3, 0.4, 0.12), benchFrame * CFrame.new(0, benchH - 0.7, sz * (benchDepth / 2 - 0.4)), darkWood, M.Wood, deco)
	end
	make("Part", bench, "Shelf", Vector3.new(benchLen - 0.8, 0.15, benchDepth - 0.8), benchFrame * CFrame.new(0, 0.7, 0), wood, M.WoodPlanks)

	local viceX, viceZ = benchLen / 2 - 0.7, -benchDepth / 2 + 0.55
	make("Part", bench, "ViceBase", Vector3.new(1, 0.3, 1.1), at(benchFrame, viceX, benchH + 0.15, viceZ), iron, M.Metal)
	make("Part", bench, "ViceJaw", Vector3.new(1, 0.55, 0.25), at(benchFrame, viceX, benchH + 0.575, viceZ + 0.35), steel, M.Metal)
	make("Part", bench, "ViceJaw", Vector3.new(1, 0.55, 0.25), at(benchFrame, viceX, benchH + 0.575, viceZ - 0.2), steel, M.Metal)
	make("Part", bench, "ViceScrew", Vector3.new(1.3, 0.16, 0.16), at(benchFrame, viceX, benchH + 0.5, viceZ - 0.85) * CFrame.Angles(0, math.pi / 2, 0), iron, M.Metal, {
		Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, CanTouch = false,
	})
	make("Part", bench, "ViceHandle", Vector3.new(0.9, 0.12, 0.12), at(benchFrame, viceX, benchH + 0.5, viceZ - 1.45), steel, M.Metal, {
		Shape = Enum.PartType.Cylinder, CanCollide = false, CanQuery = false, CanTouch = false,
	})

	local boardHeight = camp.BackBoardHeight
	local boardZ = benchDepth / 2 + 0.25
	local boardBottom = benchH + 0.1
	local boardMid = boardBottom + boardHeight / 2
	for _, sx in ipairs({ -1, 1 }) do
		make("Part", bench, "Post", Vector3.new(0.4, boardBottom + boardHeight + 0.2, 0.4), benchFrame * CFrame.new(sx * (benchLen / 2 - 0.2), (boardBottom + boardHeight + 0.2) / 2, boardZ), darkWood, M.Wood)
	end
	make("Part", bench, "BackBoard", Vector3.new(benchLen - 0.4, boardHeight, 0.25), benchFrame * CFrame.new(0, boardMid, boardZ), wood, M.WoodPlanks)
	for _, y in ipairs({ boardBottom + 0.12, boardBottom + boardHeight - 0.12 }) do
		make("Part", bench, "Band", Vector3.new(benchLen - 0.4, 0.2, 0.32), benchFrame * CFrame.new(0, y, boardZ), iron, M.Metal, deco)
	end
	-- Tools hanging beside the display: hammer on the bin side, saw on the vice side
	local toolX, toolZ = benchLen / 2 - 0.85, boardZ - 0.2
	make("Part", bench, "HammerHandle", Vector3.new(0.14, 1.1, 0.14), at(benchFrame, -toolX, boardMid - 0.2, toolZ), darkWood, M.Wood, deco)
	make("Part", bench, "HammerHead", Vector3.new(0.6, 0.24, 0.24), at(benchFrame, -toolX, boardMid + 0.45, toolZ), iron, M.Metal, deco)
	make("Part", bench, "SawBlade", Vector3.new(0.6, 1.3, 0.04), at(benchFrame, toolX, boardMid - 0.15, toolZ), steel, M.Metal, deco)
	make("Part", bench, "SawHandle", Vector3.new(0.5, 0.4, 0.14), at(benchFrame, toolX, boardMid + 0.7, toolZ), wood, M.Wood, deco)

	-- Display: Figma "Crafting Bench Display" as a server SurfaceGui on the board's camp-facing face (Config.CraftingTable.Display)
	local disp = Config.CraftingTable.Display
	local rowHeight = disp.RowIconSize + 2 * disp.RowPaddingY
	local canvasHeight = disp.PaddingTop + disp.HeaderIconSize + disp.Gap + 1 + disp.Gap + rowHeight * 2 + disp.RowGap + disp.Gap + disp.HintHeight + disp.PaddingBottom
	local display = make("Part", bench, "Display", Vector3.new(disp.DesignWidth / disp.PixelsPerStud, canvasHeight / disp.PixelsPerStud, 0.08), benchFrame * CFrame.new(0, boardMid, boardZ - 0.165), Color3.fromRGB(22, 19, 15), M.SmoothPlastic, deco)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "BenchDisplay"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = disp.PixelsPerStud
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.Parent = display

	local stroke = disp.StrokeThickness
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(stroke, stroke) -- the stroke is drawn outside the frame, so inset it to stay on the canvas
	panel.Size = UDim2.new(1, -2 * stroke, 1, -2 * stroke)
	panel.BackgroundColor3 = Color3.new(1, 1, 1)
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, disp.CornerRadius - stroke)
	panelCorner.Parent = panel
	local panelStroke = Instance.new("UIStroke")
	panelStroke.Thickness = stroke
	panelStroke.Color = disp.StrokeColor
	panelStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	panelStroke.Parent = panel
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(disp.GradientTop, disp.GradientBottom)
	gradient.Rotation = 90
	gradient.Parent = panel
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, disp.PaddingX - stroke)
	padding.PaddingRight = UDim.new(0, disp.PaddingX - stroke)
	padding.PaddingTop = UDim.new(0, disp.PaddingTop - stroke)
	padding.PaddingBottom = UDim.new(0, disp.PaddingBottom - stroke)
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, disp.Gap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel

	local function frame(parent, name, order, size)
		local f = Instance.new("Frame")
		f.Name = name
		f.LayoutOrder = order
		f.Size = size
		f.BackgroundTransparency = 1
		f.BorderSizePixel = 0
		f.Parent = parent
		return f
	end
	local function label(parent, name, text, fontFace, textSize, color, xAlign)
		local l = Instance.new("TextLabel")
		l.Name = name
		l.BackgroundTransparency = 1
		l.Text = text
		l.FontFace = fontFace
		l.TextSize = textSize
		l.TextColor3 = color
		l.TextXAlignment = xAlign
		l.TextYAlignment = Enum.TextYAlignment.Center
		l.Parent = parent
		return l
	end
	local function icon(parent, name, image, size)
		local i = Instance.new("ImageLabel")
		i.Name = name
		i.BackgroundTransparency = 1
		i.Image = image
		i.ScaleType = Enum.ScaleType.Fit
		i.Size = UDim2.fromOffset(size, size)
		i.Parent = parent
		return i
	end
	local bold = Font.fromEnum(Enum.Font.GothamBold)
	local medium = Font.fromEnum(Enum.Font.GothamMedium)
	local semibold = Font.new(medium.Family, Enum.FontWeight.SemiBold)
	local images = Config.Theme.Images

	local header = frame(panel, "Header", 1, UDim2.new(1, 0, 0, disp.HeaderIconSize))
	local headerList = Instance.new("UIListLayout")
	headerList.FillDirection = Enum.FillDirection.Horizontal
	headerList.VerticalAlignment = Enum.VerticalAlignment.Center
	headerList.Padding = UDim.new(0, disp.HeaderIconGap)
	headerList.SortOrder = Enum.SortOrder.LayoutOrder
	headerList.Parent = header
	icon(header, "Icon", images.Bench, disp.HeaderIconSize).LayoutOrder = 1
	local title = label(header, "Title", disp.HeaderText, bold, disp.HeaderTextSize, disp.HeaderColor, Enum.TextXAlignment.Left)
	title.LayoutOrder = 2
	title.Size = UDim2.new(1, -(disp.HeaderIconSize + disp.HeaderIconGap), 1, 0)

	local divider = frame(panel, "Divider", 2, UDim2.new(1, 0, 0, 1))
	divider.BackgroundTransparency = 0
	divider.BackgroundColor3 = disp.DividerColor

	local rows = frame(panel, "Rows", 3, UDim2.new(1, 0, 0, rowHeight * 2 + disp.RowGap))
	local rowList = Instance.new("UIListLayout")
	rowList.Padding = UDim.new(0, disp.RowGap)
	rowList.SortOrder = Enum.SortOrder.LayoutOrder
	rowList.Parent = rows
	station.Counts, station.CountScales = {}, {}
	for order, kind in ipairs({ "Wood", "Scrap" }) do
		local row = frame(rows, kind, order, UDim2.new(1, 0, 0, rowHeight))
		row.BackgroundTransparency = disp.RowTransparency
		row.BackgroundColor3 = disp.RowColor
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, disp.RowCornerRadius)
		rowCorner.Parent = row
		local rowPadding = Instance.new("UIPadding")
		rowPadding.PaddingLeft = UDim.new(0, disp.RowPaddingX)
		rowPadding.PaddingRight = UDim.new(0, disp.RowPaddingX)
		rowPadding.PaddingTop = UDim.new(0, disp.RowPaddingY)
		rowPadding.PaddingBottom = UDim.new(0, disp.RowPaddingY)
		rowPadding.Parent = row
		local rowIcon = icon(row, "Icon", images["Refined" .. kind], disp.RowIconSize)
		rowIcon.AnchorPoint = Vector2.new(0, 0.5)
		rowIcon.Position = UDim2.fromScale(0, 0.5)
		local name = label(row, "Label", kind == "Wood" and disp.WoodLabel or disp.ScrapLabel, semibold, disp.LabelTextSize, disp.LabelColor, Enum.TextXAlignment.Left)
		name.AnchorPoint = Vector2.new(0, 0.5)
		name.Position = UDim2.new(0, disp.RowIconSize + disp.RowIconGap, 0.5, 0)
		name.Size = UDim2.new(1, -(disp.RowIconSize + disp.RowIconGap + disp.CountWidth), 1, 0)
		local count = label(row, "Count", "0", bold, disp.CountTextSize, disp.CountColor, Enum.TextXAlignment.Right)
		count.AnchorPoint = Vector2.new(1, 0.5)
		count.Position = UDim2.fromScale(1, 0.5)
		count.Size = UDim2.new(0, disp.CountWidth, 1, 0)
		local scale = Instance.new("UIScale")
		scale.Parent = count
		station.Counts[kind] = count
		station.CountScales[kind] = scale
	end

	local hint = label(panel, "Hint", disp.HintText, medium, disp.HintTextSize, disp.HintColor, Enum.TextXAlignment.Left)
	hint.LayoutOrder = 4
	hint.Size = UDim2.new(1, 0, 0, disp.HintHeight)

	-- Intake bin on the bench end facing the grinder; stacks of planks (back half) and ingots (front half) show the refined pool
	local binFrame = CFrame.lookAt(binCenter, binCenter + front)
	make("Part", bench, "BinFloor", Vector3.new(binLen, 0.3, binDepth), binFrame * CFrame.new(0, 0.15, 0), darkWood, M.WoodPlanks)
	for _, s in ipairs({ -1, 1 }) do
		make("Part", bench, "BinWall", Vector3.new(binLen, binH, 0.2), binFrame * CFrame.new(0, binH / 2, s * (binDepth / 2 - 0.1)), wood, M.WoodPlanks)
		make("Part", bench, "BinWall", Vector3.new(0.2, binH, binDepth - 0.4), binFrame * CFrame.new(s * (binLen / 2 - 0.1), binH / 2, 0), wood, M.WoodPlanks)
		make("Part", bench, "BinBand", Vector3.new(binLen + 0.06, 0.12, 0.26), binFrame * CFrame.new(0, binH - 0.06, s * (binDepth / 2 - 0.1)), iron, M.Metal, deco)
		make("Part", bench, "BinBand", Vector3.new(0.26, 0.12, binDepth + 0.06), binFrame * CFrame.new(s * (binLen / 2 - 0.1), binH - 0.06, 0), iron, M.Metal, deco)
	end
	station.Stacks = { Wood = {}, Scrap = {} }
	local stackX = 0.3 -- toward the bench, clear of where the chute ends
	local ingotSpots = { { -0.45, 0 }, { 0, 0 }, { 0.45, 0 }, { -0.225, 1 }, { 0.225, 1 }, { 0, 2 } }
	for i = 1, Config.CraftingTable.StackMax do
		table.insert(station.Stacks.Wood, make("Part", bench, "Plank", Vector3.new(1.6, 0.14, 0.55),
			at(binFrame, stackX, 0.37 + (i - 1) * 0.14, binDepth / 4) * CFrame.Angles(0, math.rad(i % 2 == 0 and 4 or -3), 0), camp.PlankColor, M.WoodPlanks, hidden))
		local spot = ingotSpots[i] or { 0, i - 4 }
		table.insert(station.Stacks.Scrap, make("Part", bench, "Ingot", Vector3.new(0.4, 0.22, 0.8),
			at(binFrame, stackX + spot[1], 0.41 + spot[2] * 0.22, -binDepth / 4), camp.IngotColor, M.Metal, hidden))
	end

	grinder.Parent = campModel
	chute.Parent = campModel
	bench.Parent = campModel
	station.FxFolder = Instance.new("Folder")
	station.FxFolder.Name = "StationFx"
	station.FxFolder.Parent = campModel

	-- Catch volume: the grinder footprint from the base top (the throat floor) up to CatchHeight above the rim
	local catchHeight = rim + Config.Grinder.CatchHeight - baseH
	station.CatchCFrame = grinderFrame * CFrame.new(0, baseH + catchHeight / 2, 0)
	station.CatchSize = Vector3.new(W, catchHeight, D)
	station.GrinderPosition = grinderPos
	station.ThroatPosition = grinderPos + Y * baseH
	station.RimHeight = grinderPos.Y + rim
	station.Axis = axis
	station.Front = front
end

local spawn = Instance.new("SpawnLocation")
spawn.Name = "CampSpawn"
spawn.Anchored = true
spawn.Neutral = true
spawn.Duration = camp.SpawnDuration
spawn.Size = camp.SpawnSize
spawn.Position = campCenter + camp.SpawnOffset + Vector3.new(0, camp.SpawnSize.Y / 2, 0)
spawn.Transparency = camp.SpawnTransparency
spawn.Parent = campModel

campModel.Parent = workspace

-- Lazy chunks
local chunksFolder = Instance.new("Folder")
chunksFolder.Name = "Chunks"
chunksFolder.Parent = workspace

local chunks = {}
local tree = Config.Tree
local scrap = Config.Scrap
local seedCfg = Config.Seed
local plantRandom = Random.new()

-- Per-chunk session state, kept after the chunk unloads so a rebuilt chunk matches what players left behind:
--   removed[localId] = true -> generated tree "t<i>" / scrap pile "s<i>" was chopped / looted and is never generated again
--   planted[localId] = { Position, PlantedAt, Height, LeavesSize } -> a tree grown from a Seed ("p<n>"), rebuilt at its growth stage
-- Nothing respawns on a timer: chopping a tree or looting a pile removes it for the rest of the session.
local chunkState = {}
local function getChunkState(key)
	local state = chunkState[key]
	if not state then
		state = { removed = {}, planted = {}, nextPlant = 0 }
		chunkState[key] = state
	end
	return state
end

-- Chunk grid coordinates (clamped to the map) of a world position
local function chunkCoords(position)
	local cx = math.clamp(math.floor((position.X + half) / chunkSize), 0, mapChunks - 1)
	local cz = math.clamp(math.floor((position.Z + half) / chunkSize), 0, mapChunks - 1)
	return cx, cz
end

-- What the map seed generates in one chunk: trees and scrap piles with their generation index. Every index draws its random
-- numbers even when it is skipped (camp clearing, chopped, looted), so the call sequence never changes and nothing else moves.
local function chunkLayout(cx, cz)
	local center = Vector3.new(-half + (cx + 0.5) * chunkSize, 0, -half + (cz + 0.5) * chunkSize)
	local chunkRng = Random.new((seed + cx * 73856093 + cz * 19349663) % Config.MaxSeed)
	local trees, piles = {}, {}
	for i = 1, chunkRng:NextInteger(Config.TreesPerChunkMin, Config.TreesPerChunkMax) do
		local x = center.X + chunkRng:NextNumber(-chunkSize / 2, chunkSize / 2)
		local z = center.Z + chunkRng:NextNumber(-chunkSize / 2, chunkSize / 2)
		local height = chunkRng:NextNumber(tree.HeightMin, tree.HeightMax)
		local leavesSize = chunkRng:NextNumber(tree.LeavesSizeMin, tree.LeavesSizeMax)
		if (Vector3.new(x, 0, z) - campCenter).Magnitude > camp.ClearingRadius then
			table.insert(trees, { Id = "t" .. i, X = x, Z = z, Height = height, LeavesSize = leavesSize })
		end
	end
	for i = 1, chunkRng:NextInteger(Config.ScrapPerChunkMin, Config.ScrapPerChunkMax) do
		local x = center.X + chunkRng:NextNumber(-chunkSize / 2, chunkSize / 2)
		local z = center.Z + chunkRng:NextNumber(-chunkSize / 2, chunkSize / 2)
		local size = chunkRng:NextNumber(scrap.SizeMin, scrap.SizeMax)
		local yaw = chunkRng:NextNumber(0, math.pi * 2)
		if (Vector3.new(x, 0, z) - campCenter).Magnitude > camp.ClearingRadius then
			table.insert(piles, { Id = "s" .. i, X = x, Z = z, Size = size, Yaw = yaw })
		end
	end
	return trees, piles
end

-- Trunk and leaves of a tree standing on the ground at (x, z), at `scale` of its full size (1 = full-grown tree)
local function sizeTree(model, x, z, height, leavesSize, scale)
	local trunkHeight = height * scale
	local leavesWidth = leavesSize * scale
	model.Trunk.Size = Vector3.new(tree.TrunkWidth * scale, trunkHeight, tree.TrunkWidth * scale)
	model.Trunk.Position = Vector3.new(x, trunkHeight / 2, z)
	model.Leaves.Size = Vector3.new(leavesWidth, leavesWidth, leavesWidth)
	model.Leaves.Position = Vector3.new(x, trunkHeight + leavesWidth * 0.3, z)
end

-- An untagged tree model; the caller tags it "Tree" (choppable) once it is full-grown and parents it
local function buildTree(resourceId, x, z, height, leavesSize, scale)
	local model = Instance.new("Model")
	model.Name = "Tree"
	model:SetAttribute("ResourceId", resourceId)

	local trunk = Instance.new("Part")
	trunk.Name = "Trunk"
	trunk.Anchored = true
	trunk.Color = tree.TrunkColor
	trunk.Material = Enum.Material.Wood
	trunk.Parent = model

	local leaves = Instance.new("Part")
	leaves.Name = "Leaves"
	leaves.Anchored = true
	leaves.CanCollide = false
	leaves.Shape = Enum.PartType.Ball
	leaves.Color = tree.LeavesColor
	leaves.Material = Enum.Material.Grass
	leaves.Parent = model

	model.PrimaryPart = trunk
	sizeTree(model, x, z, height, leavesSize, scale)
	return model
end

-- Planted trees grow linearly from Seed.SaplingScale to full size over Seed.GrowTime
local function growthScale(record)
	local t = math.clamp((os.clock() - record.PlantedAt) / seedCfg.GrowTime, 0, 1)
	return seedCfg.SaplingScale + (1 - seedCfg.SaplingScale) * t, t >= 1
end

-- Loaded saplings still growing: model -> planted record. A sapling has no "Tree" tag, so it cannot be chopped until full-grown.
local growing = {}
local function spawnPlanted(folder, key, localId, record)
	local scale, grown = growthScale(record)
	local model = buildTree(key .. ":" .. localId, record.Position.X, record.Position.Z, record.Height, record.LeavesSize, scale)
	if grown then
		CollectionService:AddTag(model, "Tree")
	else
		model.Name = "Sapling"
		growing[model] = record
	end
	model.Parent = folder
end

task.spawn(function()
	while true do
		task.wait(seedCfg.GrowTick)
		for model, record in pairs(growing) do
			if not model.Parent then
				-- Its chunk unloaded; the record stays in the chunk state and the sapling is rebuilt with the chunk
				growing[model] = nil
			else
				local scale, grown = growthScale(record)
				sizeTree(model, record.Position.X, record.Position.Z, record.Height, record.LeavesSize, scale)
				if grown then
					growing[model] = nil
					model.Name = "Tree"
					CollectionService:AddTag(model, "Tree")
				end
			end
		end
	end
end)

-- True if a standing tree trunk (generated or planted, loaded or not) is within Seed.TreeSpacing of position (this chunk and its neighbours)
local function nearTree(position)
	local cx, cz = chunkCoords(position)
	local flat = Vector3.new(position.X, 0, position.Z)
	for nx = math.max(0, cx - 1), math.min(mapChunks - 1, cx + 1) do
		for nz = math.max(0, cz - 1), math.min(mapChunks - 1, cz + 1) do
			local state = chunkState[nx .. "," .. nz]
			for _, spec in ipairs((chunkLayout(nx, nz))) do
				if not (state and state.removed[spec.Id]) and (Vector3.new(spec.X, 0, spec.Z) - flat).Magnitude < seedCfg.TreeSpacing then
					return true
				end
			end
			if state then
				for _, record in pairs(state.planted) do
					if (record.Position - flat).Magnitude < seedCfg.TreeSpacing then
						return true
					end
				end
			end
		end
	end
	return false
end

-- A Seed item plants itself only if it has settled (anchored) on the world floor (a ground tile or terrain, so not a build piece,
-- a log or the camp clearing), outside the camp clearing radius and away from other trees. The planted tree is recorded in the
-- state of the chunk containing it, loaded or not; a loaded chunk shows the sapling at once.
local plantParams = RaycastParams.new()
plantParams.FilterType = Enum.RaycastFilterType.Exclude
local function tryPlant(item)
	if not item.Anchored then
		return false
	end
	local position = item.Position
	local flat = Vector3.new(position.X, 0, position.Z)
	if (flat - campCenter).Magnitude <= camp.ClearingRadius then
		return false
	end
	plantParams.FilterDescendantsInstances = { item }
	local hit = workspace:Raycast(position, Vector3.new(0, -seedCfg.GroundCheckDepth, 0), plantParams)
	if not hit or not (hit.Instance:IsDescendantOf(groundFolder) or hit.Instance == workspace.Terrain) then
		return false
	end
	if nearTree(flat) then
		return false
	end

	local cx, cz = chunkCoords(flat)
	local key = cx .. "," .. cz
	local state = getChunkState(key)
	state.nextPlant += 1
	local localId = "p" .. state.nextPlant
	local record = {
		Position = flat,
		PlantedAt = os.clock(),
		Height = plantRandom:NextNumber(tree.HeightMin, tree.HeightMax),
		LeavesSize = plantRandom:NextNumber(tree.LeavesSizeMin, tree.LeavesSizeMax),
	}
	state.planted[localId] = record
	item:Destroy()
	if chunks[key] then
		spawnPlanted(chunks[key], key, localId, record)
	end
	return true
end

-- Resource interaction (server-authoritative chop / collect; removals are permanent for the session, see chunkState)
local interactRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Interact")
local lastSwing = {}

-- Bag items: dropped logs / scrap / monster material / meat / seeds. bagOrder is each player's stack (last entry = next out). It follows the
-- item attributes, so anything that adds or spends items (loot, building, grinder, crafting) keeps the order in sync.
local bagCfg = Config.Bag
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local treeChopRemote = remotes:WaitForChild("TreeChop")
local itemsFolder = Instance.new("Folder")
itemsFolder.Name = "DroppedItems"
itemsFolder.Parent = workspace
local bagOrder = {}
local lastDrop = {}
local lastEat = {}
local random = Random.new()

-- A Seed on the ground tries to plant itself every Seed.PlantDelay seconds. Picking it up destroys the part and dropping it
-- spawns a new one, so the timer restarts whenever it is dropped / spawned again.
local function schedulePlant(item)
	task.delay(seedCfg.PlantDelay, function()
		if item.Parent == itemsFolder and not tryPlant(item) then
			schedulePlant(item)
		end
	end)
end

local function spawnItem(itemType, position, velocity)
	velocity = velocity or Vector3.new(0, bagCfg.DropUpSpeed, 0)
	local def = bagCfg.Items[itemType]
	local existing = itemsFolder:GetChildren()
	if #existing >= bagCfg.MaxDropped then
		existing[1]:Destroy()
	end
	local item = Instance.new("Part")
	item.Name = def.Name
	item.Size = def.Size
	item.Color = def.Color
	item.Material = def.Material
	item.CFrame = CFrame.new(position) * CFrame.Angles(0, random:NextNumber(0, math.pi * 2), 0)
	item.AssemblyLinearVelocity = velocity
	item:SetAttribute("ItemType", itemType)
	CollectionService:AddTag(item, "DroppedItem")
	item.Parent = itemsFolder
	task.delay(bagCfg.SettleTime, function()
		if item.Parent then
			item.Anchored = true
		end
	end)
	task.delay(bagCfg.ItemLifetime, function()
		item:Destroy()
	end)
	if itemType == "Seed" then
		schedulePlant(item)
	end
end

-- The one way to drop anything pickable: other scripts fire ServerStorage.SpawnItem(itemType, position[, velocity])
local spawnItemEvent = Instance.new("BindableEvent")
spawnItemEvent.Name = "SpawnItem"
spawnItemEvent.Parent = game:GetService("ServerStorage")
spawnItemEvent.Event:Connect(spawnItem)

local function setupBag(player)
	bagOrder[player] = {}
	for _, itemType in ipairs(bagCfg.ItemTypes) do
		player:GetAttributeChangedSignal(itemType):Connect(function()
			local list = bagOrder[player]
			if not list then
				return
			end
			local have = 0
			for _, entry in ipairs(list) do
				if entry == itemType then
					have += 1
				end
			end
			local want = player:GetAttribute(itemType) or 0
			while have > want do
				for i = #list, 1, -1 do
					if list[i] == itemType then
						table.remove(list, i)
						break
					end
				end
				have -= 1
			end
			while have < want do
				table.insert(list, itemType)
				have += 1
			end
			player:SetAttribute("BagOrder", table.concat(list, ","))
		end)
	end
end
Players.PlayerAdded:Connect(setupBag)
for _, player in ipairs(Players:GetPlayers()) do
	setupBag(player)
end

Players.PlayerRemoving:Connect(function(player)
	lastSwing[player] = nil
	bagOrder[player] = nil
	lastDrop[player] = nil
	lastEat[player] = nil
end)

-- Pickup mode (bag equipped): click a dropped item to put it in the bag
remotes:WaitForChild("PickUp").OnServerEvent:Connect(function(player, item)
	if typeof(item) ~= "Instance" or item.Parent ~= itemsFolder or not CollectionService:HasTag(item, "DroppedItem") then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not character:FindFirstChild(bagCfg.ToolName) or (item.Position - root.Position).Magnitude > bagCfg.PickUpRange then
		return
	end
	local itemType = item:GetAttribute("ItemType")
	if not table.find(bagCfg.ItemTypes, itemType) then
		return
	end
	if Config.BagUsed(player) >= Config.BagCapacity[player:GetAttribute("BagTier") or Config.StartBagTier] then
		remotes.Notify:FireClient(player, bagCfg.FullText)
		return
	end
	item:Destroy()
	player:SetAttribute(itemType, (player:GetAttribute(itemType) or 0) + 1)
end)

-- Q: drop the item that went into the bag last
remotes:WaitForChild("DropItem").OnServerEvent:Connect(function(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local list = bagOrder[player]
	local now = os.clock()
	if not root or not list or #list == 0 or not character:FindFirstChild(bagCfg.ToolName) or now - (lastDrop[player] or 0) < bagCfg.DropCooldown then
		return
	end
	lastDrop[player] = now
	local itemType = list[#list]
	player:SetAttribute(itemType, math.max(0, (player:GetAttribute(itemType) or 0) - 1))
	spawnItem(itemType, root.Position + root.CFrame.LookVector * bagCfg.DropDistance, Vector3.new(0, bagCfg.DropUpSpeed, 0))
end)

-- Eat (Remotes.Eat): one Meat out of the bag adds MeatRestore hunger (Config.Hunger). Lowering the Meat attribute makes setupBag take
-- the topmost Meat out of bagOrder, wherever it sits in the stack, so the bag count, BagOrder and the bag panel stay in sync.
local hungerCfg = Config.Hunger
remotes:WaitForChild("Eat").OnServerEvent:Connect(function(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if not humanoid or humanoid.Health <= 0 or player:GetAttribute("Down") == true or now - (lastEat[player] or 0) < hungerCfg.EatCooldown then
		return
	end
	lastEat[player] = now
	local hunger = player:GetAttribute("Hunger")
	if type(hunger) ~= "number" then
		return
	end
	if hunger >= hungerCfg.Max then
		remotes.Notify:FireClient(player, hungerCfg.FullText)
		return
	end
	local meat = player:GetAttribute("Meat") or 0
	if meat <= 0 then
		remotes.Notify:FireClient(player, hungerCfg.NoMeatText)
		return
	end
	player:SetAttribute("Meat", meat - 1)
	player:SetAttribute("Hunger", math.min(hungerCfg.Max, hunger + hungerCfg.MeatRestore))
end)

interactRemote.OnServerEvent:Connect(function(player, target)
	if typeof(target) ~= "Instance" or not target:IsDescendantOf(chunksFolder) then
		return
	end
	local isTree = CollectionService:HasTag(target, "Tree")
	if not isTree and not CollectionService:HasTag(target, "ScrapPile") then
		return
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local offset = target:GetPivot().Position - root.Position
	if Vector3.new(offset.X, 0, offset.Z).Magnitude > Config.InteractRange then
		return
	end

	-- Scrap piles are pickups themselves: only in pickup mode (bag held), straight into the bag, and the whole pile has to fit
	if not isTree then
		if not player.Character:FindFirstChild(bagCfg.ToolName) then
			return
		end
		if Config.BagCapacity[player:GetAttribute("BagTier") or Config.StartBagTier] - Config.BagUsed(player) < Config.ScrapPerPile then
			remotes.Notify:FireClient(player, bagCfg.FullText)
			return
		end
	end

	if isTree then
		local axeTier = player:GetAttribute("AxeTier") or Config.StartAxeTier
		local now = os.clock()
		if now - (lastSwing[player] or 0) < Config.AxeSwingCooldown[axeTier] then
			return
		end
		lastSwing[player] = now
		game:GetService("ServerStorage"):WaitForChild("Noise"):Fire(player, "Chop")

		local health = (target:GetAttribute("Health") or Config.TreeHealth) - Config.TreeHealth / Config.AxeHitsToChop[axeTier]
		if health > 0 then
			target:SetAttribute("Health", health)
			treeChopRemote:FireAllClients(target, root.Position, false)
			return
		end
		target:SetAttribute("Health", nil)
	end

	-- Felled trees drop logs on the ground (bag pickup mode), and with Seed.DropChance one Seed; a picked-up scrap pile goes straight into the bag
	if isTree then
		local base = target:GetPivot().Position
		local drops = {}
		for _ = 1, Config.WoodPerTree do
			table.insert(drops, "Wood")
		end
		if random:NextNumber() < seedCfg.DropChance then
			table.insert(drops, "Seed")
		end
		for _, itemType in ipairs(drops) do
			spawnItem(
				itemType,
				Vector3.new(base.X + random:NextNumber(-1, 1), bagCfg.ResourceSpawnHeight, base.Z + random:NextNumber(-1, 1)),
				Vector3.new(random:NextNumber(-1, 1) * bagCfg.ScatterSpeed, bagCfg.DropUpSpeed, random:NextNumber(-1, 1) * bagCfg.ScatterSpeed)
			)
		end
	else
		player:SetAttribute("Scrap", (player:GetAttribute("Scrap") or 0) + Config.ScrapPerPile)
	end

	-- Gone for the session: the chunk state skips a generated tree / pile when the chunk is rebuilt and forgets a planted tree.
	-- It is destroyed right away (nothing respawns), so there is no detached instance left to restore when its chunk unloads.
	local key, localId = string.match(target:GetAttribute("ResourceId"), "^(.+):(%w+)$")
	local state = getChunkState(key)
	if string.sub(localId, 1, 1) == "p" then
		state.planted[localId] = nil
	else
		state.removed[localId] = true
	end
	if isTree then
		-- Cosmetic fall on clients; fired before removal so they still have the instance
		treeChopRemote:FireAllClients(target, root.Position, true)
	end
	target:Destroy()
end)

-- Camp stations: campfire and crafting table prompts. The grinder has no prompt: it is a hopper (see below).
local TweenService = game:GetService("TweenService")
local craftRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Craft")
local fire = Config.Campfire
local prompts = {}

for _, info in ipairs({ { "Campfire", fire }, { "CraftingTable", Config.CraftingTable } }) do
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = info[1] .. "Prompt"
	prompt.ObjectText = info[2].ObjectText
	prompt.ActionText = info[2].ActionText
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.HoldDuration = Config.PromptHoldDuration
	prompt.RequiresLineOfSight = false
	prompt.Parent = campModel[info[1]]
	prompts[info[1]] = prompt
end

local fireLight = Instance.new("PointLight")
fireLight.Range = fire.LightRange
fireLight.Brightness = fire.LightBrightness
fireLight.Color = fire.LightColor
fireLight.Parent = campModel.Campfire

local fireFx = Instance.new("Fire")
fireFx.Size = fire.FireSize
fireFx.Heat = fire.FireHeat
fireFx.Color = fire.FireColor
fireFx.SecondaryColor = fire.FireSecondaryColor
fireFx.Parent = campModel.Campfire

fireLight.Enabled = workspace:GetAttribute("CampfireLit") == true
fireFx.Enabled = fireLight.Enabled
workspace:GetAttributeChangedSignal("CampfireLit"):Connect(function()
	fireLight.Enabled = workspace:GetAttribute("CampfireLit") == true
	fireFx.Enabled = fireLight.Enabled
end)

-- Grinder hopper: every CheckInterval the catch volume (station.CatchCFrame / CatchSize) is searched for dropped items. Wood / Scrap are
-- eaten (untagged so nobody can pick them up, shrunk into the throat, destroyed) and add refined resources to the shared camp pool;
-- the drums spin up, chips / sparks fly and a plank / ingot slides down the chute. Anything else is thrown back out, never toward the chute.
local grinderCfg = Config.Grinder
local refinedAttribute = { Wood = "RefinedWood", Scrap = "RefinedScrap" }
local refinedPerItem = { Wood = grinderCfg.RefinedWoodPerWood, Scrap = grinderCfg.RefinedScrapPerScrap }
local catchParams = OverlapParams.new()
catchParams.FilterType = Enum.RaycastFilterType.Include
catchParams.FilterDescendantsInstances = { itemsFolder }
local consuming = setmetatable({}, { __mode = "k" })
local rejectedAt = setmetatable({}, { __mode = "k" })

for _, drum in ipairs(station.Drums) do
	pcall(function()
		drum.Part:SetNetworkOwner(nil)
	end)
end
local function setDrumSpeed(speed)
	for _, drum in ipairs(station.Drums) do
		drum.Hinge.AngularVelocity = speed * drum.Sign
	end
end
setDrumSpeed(grinderCfg.IdleSpinSpeed)

local spinToken = 0
local fxTokens = {}
local function grindFx(itemType)
	spinToken += 1
	local token = spinToken
	setDrumSpeed(grinderCfg.GrindSpinSpeed)
	task.delay(grinderCfg.GrindSpinTime, function()
		if spinToken == token then
			setDrumSpeed(grinderCfg.IdleSpinSpeed)
		end
	end)

	local emitter = itemType == "Wood" and station.ChipFx or station.SparkFx
	fxTokens[emitter] = (fxTokens[emitter] or 0) + 1
	local fxToken = fxTokens[emitter]
	emitter.Enabled = true
	task.delay(grinderCfg.FxTime, function()
		if fxTokens[emitter] == fxToken then
			emitter.Enabled = false
		end
	end)

	local isWood = itemType == "Wood"
	local piece = Instance.new("Part")
	piece.Name = isWood and "Plank" or "Ingot"
	piece.Size = isWood and Vector3.new(0.5, 0.14, 1.2) or Vector3.new(0.45, 0.22, 0.8)
	piece.Color = isWood and Config.Camp.PlankColor or Config.Camp.IngotColor
	piece.Material = isWood and Enum.Material.WoodPlanks or Enum.Material.Metal
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	local lift = CFrame.new(0, piece.Size.Y / 2, 0)
	piece.CFrame = station.SlideStart * lift
	piece.Parent = station.FxFolder
	local slide = TweenService:Create(piece, TweenInfo.new(grinderCfg.SlideTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = station.SlideEnd * lift })
	slide.Completed:Connect(function()
		local drop = TweenService:Create(piece, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = station.BinDrop, Transparency = 1 })
		drop.Completed:Connect(function()
			piece:Destroy()
		end)
		drop:Play()
	end)
	slide:Play()
end

local function consume(item, itemType)
	consuming[item] = true
	CollectionService:RemoveTag(item, "DroppedItem")
	item.Anchored = true
	item.CanCollide = false
	item.CanQuery = false
	local attribute = refinedAttribute[itemType]
	workspace:SetAttribute(attribute, (workspace:GetAttribute(attribute) or 0) + refinedPerItem[itemType])
	local goal = CFrame.new(station.ThroatPosition - Vector3.new(0, grinderCfg.ConsumeSink, 0)) * item.CFrame.Rotation
	local tween = TweenService:Create(item, TweenInfo.new(grinderCfg.ConsumeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = goal, Size = item.Size * 0.1 })
	tween.Completed:Connect(function()
		item:Destroy()
	end)
	tween:Play()
	grindFx(itemType)
end

local function reject(item)
	rejectedAt[item] = os.clock()
	local position = item.Position
	local flat = Vector3.new(position.X - station.GrinderPosition.X, 0, position.Z - station.GrinderPosition.Z)
	local towardChute = flat:Dot(station.Axis)
	if towardChute > 0 then
		flat -= station.Axis * towardChute
	end
	local direction = flat.Magnitude > 0.3 and flat.Unit or station.Front
	item.Anchored = false
	item.CFrame = CFrame.new(position.X, station.RimHeight + 1, position.Z) * item.CFrame.Rotation
	pcall(function()
		item:SetNetworkOwner(nil)
	end)
	item.AssemblyLinearVelocity = direction * grinderCfg.RejectSpeed + Vector3.new(0, grinderCfg.RejectUpSpeed, 0)
	-- Settles (anchors) again like a fresh drop, so a seed can still plant itself where it lands
	task.delay(bagCfg.SettleTime, function()
		if item.Parent == itemsFolder and not consuming[item] then
			item.Anchored = true
		end
	end)
end

task.spawn(function()
	while true do
		task.wait(grinderCfg.CheckInterval)
		for _, item in ipairs(workspace:GetPartBoundsInBox(station.CatchCFrame, station.CatchSize, catchParams)) do
			if item.Parent == itemsFolder and not consuming[item] and CollectionService:HasTag(item, "DroppedItem") then
				local itemType = item:GetAttribute("ItemType")
				if refinedAttribute[itemType] then
					consume(item, itemType)
				elseif os.clock() - (rejectedAt[item] or -math.huge) >= grinderCfg.RejectRecheck then
					reject(item)
				end
			end
		end
	end
end)

-- Bench display and intake-bin stacks follow the shared refined pool
local benchCfg = Config.CraftingTable
local function refreshBench(kind)
	local value = workspace:GetAttribute("Refined" .. kind) or 0
	local count = station.Counts[kind]
	local text = tostring(value)
	if count.Text ~= text then
		count.Text = text
		local scale = station.CountScales[kind]
		scale.Scale = benchCfg.Display.BumpScale
		TweenService:Create(scale, TweenInfo.new(benchCfg.Display.BumpTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	local shown = math.min(benchCfg.StackMax, math.ceil(value / benchCfg.StackPerPart))
	for i, part in ipairs(station.Stacks[kind]) do
		part.Transparency = i <= shown and 0 or 1
	end
end
for _, kind in ipairs({ "Wood", "Scrap" }) do
	workspace:GetAttributeChangedSignal("Refined" .. kind):Connect(function()
		refreshBench(kind)
	end)
	refreshBench(kind)
end

-- Campfire: wood becomes burn time (GameManager burns it down and keeps CampfireLit in sync)
prompts.Campfire.Triggered:Connect(function(player)
	local wood = player:GetAttribute("Wood") or 0
	local fuel = workspace:GetAttribute("CampfireFuel") or 0
	local added = fire.WoodPerAdd * fire.FuelPerWood
	if wood < fire.WoodPerAdd or fuel + added > fire.MaxFuel then
		return
	end
	player:SetAttribute("Wood", wood - fire.WoodPerAdd)
	workspace:SetAttribute("CampfireFuel", fuel + added)
	workspace:SetAttribute("CampfireLit", true)
end)

-- Crafting table: tier upgrades (next tier only) and beds
craftRemote.OnServerEvent:Connect(function(player, recipeName)
	if type(recipeName) ~= "string" or not Config.Recipes[recipeName] then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (campModel.CraftingTable.Position - root.Position).Magnitude > Config.CraftingTable.CraftRange then
		return
	end

	local isBed = recipeName == "Bed"
	local tierAttr = recipeName .. "Tier"
	local nextTier = (player:GetAttribute(tierAttr) or 0) + 1
	local cost = isBed and Config.Recipes.Bed or Config.Recipes[recipeName][nextTier]
	if not cost then
		return
	end

	-- No point crafting a bed that could never be placed: placed beds plus beds held by players may not exceed MaxBeds
	if isBed then
		local held = 0
		for _, other in ipairs(Players:GetPlayers()) do
			held += other:GetAttribute("Beds") or 0
		end
		if (workspace:GetAttribute("BedsPlaced") or 0) + held >= Config.MaxBeds then
			return
		end
	end

	local refinedWood = workspace:GetAttribute("RefinedWood") or 0
	local refinedScrap = workspace:GetAttribute("RefinedScrap") or 0
	local material = player:GetAttribute("MonsterMaterial") or 0
	if refinedWood < cost.RefinedWood or refinedScrap < cost.RefinedScrap or material < cost.MonsterMaterial then
		return
	end

	workspace:SetAttribute("RefinedWood", refinedWood - cost.RefinedWood)
	workspace:SetAttribute("RefinedScrap", refinedScrap - cost.RefinedScrap)
	player:SetAttribute("MonsterMaterial", material - cost.MonsterMaterial)
	if isBed then
		player:SetAttribute("Beds", (player:GetAttribute("Beds") or 0) + 1)
	else
		player:SetAttribute(tierAttr, nextTier)
	end
end)

while true do
	local positions = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(positions, Vector3.new(root.Position.X, 0, root.Position.Z))
		end
	end

	-- Despawn chunks far from every player
	for key, chunk in pairs(chunks) do
		local center = chunk:GetAttribute("Center")
		local keep = false
		for _, pos in ipairs(positions) do
			if (pos - center).Magnitude <= Config.UnloadRadius then
				keep = true
				break
			end
		end
		if not keep then
			chunk:Destroy()
			chunks[key] = nil
		end
	end

	-- Spawn chunks near players
	local budget = Config.ChunksPerTick
	for _, pos in ipairs(positions) do
		local minX = math.max(0, math.floor((pos.X - Config.LoadRadius + half) / chunkSize))
		local maxX = math.min(mapChunks - 1, math.floor((pos.X + Config.LoadRadius + half) / chunkSize))
		local minZ = math.max(0, math.floor((pos.Z - Config.LoadRadius + half) / chunkSize))
		local maxZ = math.min(mapChunks - 1, math.floor((pos.Z + Config.LoadRadius + half) / chunkSize))

		for cx = minX, maxX do
			for cz = minZ, maxZ do
				local key = cx .. "," .. cz
				local center = Vector3.new(-half + (cx + 0.5) * chunkSize, 0, -half + (cz + 0.5) * chunkSize)
				if not chunks[key] and budget > 0 and (center - pos).Magnitude <= Config.LoadRadius then
					budget -= 1

					local folder = Instance.new("Folder")
					folder.Name = key
					folder:SetAttribute("Center", center)

					-- Rebuilt from the seed every time it loads, minus what was chopped / looted, plus the trees planted from seeds
					local state = getChunkState(key)
					local trees, piles = chunkLayout(cx, cz)
					for _, spec in ipairs(trees) do
						if not state.removed[spec.Id] then
							local model = buildTree(key .. ":" .. spec.Id, spec.X, spec.Z, spec.Height, spec.LeavesSize, 1)
							CollectionService:AddTag(model, "Tree")
							model.Parent = folder
						end
					end

					for _, spec in ipairs(piles) do
						if not state.removed[spec.Id] then
							local pile = Instance.new("Part")
							pile.Name = "ScrapPile"
							pile:SetAttribute("ResourceId", key .. ":" .. spec.Id)
							pile.Anchored = true
							pile.Size = Vector3.new(spec.Size, spec.Size * 0.6, spec.Size)
							pile.CFrame = CFrame.new(spec.X, spec.Size * 0.3, spec.Z) * CFrame.Angles(0, spec.Yaw, 0)
							pile.Color = scrap.Color
							pile.Material = Enum.Material.CorrodedMetal
							CollectionService:AddTag(pile, "ScrapPile")
							pile.Parent = folder
						end
					end

					for localId, record in pairs(state.planted) do
						spawnPlanted(folder, key, localId, record)
					end

					folder.Parent = chunksFolder
					chunks[key] = folder
				end
			end
		end
	end

	task.wait(Config.WorldTickRate)
end
