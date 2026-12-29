local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local state = {
	stickHook = false,
	stickGreen = false,
	bigHook = false,
	bigGreen = false,
	bigFish = false,
}

local orig = {}
local function saveOrig(inst)
	if not inst or orig[inst] then return end
	orig[inst] = {
		Size = inst.Size,
		Position = inst.Position,
	}
end

local function restoreAll()
	for inst, data in pairs(orig) do
		if inst and inst.Parent then
			pcall(function()
				inst.Size = data.Size
				inst.Position = data.Position
			end)
		end
	end
end

local function getNodes()
	local sg = playerGui:FindFirstChild("FishingMinigame")
	if not sg or not sg:IsA("SurfaceGui") then return nil end

	local root = sg:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	local track = bar and bar:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	local green = bar and bar:FindFirstChild("Green")

	if not (fish and hook) then return nil end
	return { sg = sg, root = root, bar = bar, track = track, fish = fish, hook = hook, green = green }
end

local function clampScaleY(scaleY, sizeScaleY)
	local half = math.clamp((sizeScaleY or 0) * 0.5, 0, 0.49)
	return math.clamp(scaleY, half, 1 - half)
end

local function applyVisualMods()
	local n = getNodes()
	if not n then return end

	local fish, hook, green = n.fish, n.hook, n.green
	saveOrig(fish)
	saveOrig(hook)
	if green then saveOrig(green) end

	-- 1. Phóng to theo yêu cầu
	if state.bigFish then
		fish.Size = UDim2.new(fish.Size.X.Scale, fish.Size.X.Offset, 0.35, 0)
	elseif orig[fish] then
		fish.Size = orig[fish].Size
	end

	if state.bigHook then
		hook.Size = UDim2.new(hook.Size.X.Scale, hook.Size.X.Offset, 0.92, 0)
	elseif orig[hook] then
		hook.Size = orig[hook].Size
	end

	if green then
		if state.bigGreen then
			green.Size = UDim2.new(green.Size.X.Scale, green.Size.X.Offset, 0.92, 0)
		elseif orig[green] then
			green.Size = orig[green].Size
		end
	end

	-- 2. Bám dính theo Fish (Scale Y)
	local fishY = fish.Position.Y.Scale
	if state.stickHook then
		local hScale = hook.Size.Y.Scale
		hook.Position = UDim2.new(hook.Position.X.Scale, hook.Position.X.Offset, clampScaleY(fishY, hScale), 0)
	end

	if green and state.stickGreen then
		local gScale = green.Size.Y.Scale
		green.Position = UDim2.new(green.Position.X.Scale, green.Position.X.Offset, clampScaleY(fishY, gScale), 0)
	end
end

-- Xóa GUI cũ nếu chạy lại
local old = playerGui:FindFirstChild("FishVisualModGUI")
if old then old:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = "FishVisualModGUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 10002
sg.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 390, 0, 118)
panel.Position = UDim2.new(0, 14, 0, 96)
panel.BackgroundColor3 = Color3.fromRGB(18, 21, 30)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = sg
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local barTop = Instance.new("Frame")
barTop.Size = UDim2.new(1, 0, 0, 32)
barTop.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
barTop.BorderSizePixel = 0
barTop.Active = true
barTop.Parent = panel
Instance.new("UICorner", barTop).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -90, 1, 0)
title.Position = UDim2.new(0, 10, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Fish Visual Mod (No Fill)"
title.TextColor3 = Color3.fromRGB(235, 242, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = barTop

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(0, 44, 0, 22)
resetBtn.Position = UDim2.new(1, -82, 0.5, -11)
resetBtn.Text = "Reset"
resetBtn.TextSize = 10
resetBtn.Font = Enum.Font.GothamBold
resetBtn.TextColor3 = Color3.new(1, 1, 1)
resetBtn.BackgroundColor3 = Color3.fromRGB(145, 95, 40)
resetBtn.Parent = barTop
Instance.new("UICorner", resetBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 32, 0, 22)
closeBtn.Position = UDim2.new(1, -36, 0.5, -11)
closeBtn.Text = "X"
closeBtn.TextSize = 11
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.BackgroundColor3 = Color3.fromRGB(190, 58, 68)
closeBtn.Parent = barTop
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

-- Kéo thả
local dragging, dragInput, dragStart, startPos = false, nil, Vector2.zero, UDim2.new()
barTop.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragInput = input
		dragStart = Vector2.new(input.Position.X, input.Position.Y)
		startPos = panel.Position
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if dragging and input == dragInput then
		local d = Vector2.new(input.Position.X, input.Position.Y) - dragStart
		panel.Position = UDim2.new(0, math.max(0, startPos.X.Offset + d.X), 0, math.max(0, startPos.Y.Offset + d.Y))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input == dragInput then dragging = false end
end)

local grid = Instance.new("Frame")
grid.Size = UDim2.new(1, -16, 1, -42)
grid.Position = UDim2.new(0, 8, 0, 38)
grid.BackgroundTransparency = 1
grid.Parent = panel

local function makeToggle(key, label, x, y, w)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, 31)
	b.Position = UDim2.new(0, x, 0, y)
	b.Text = label .. ": OFF"
	b.TextSize = 11
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = Color3.fromRGB(48, 56, 74)
	b.Parent = grid
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)

	b.MouseButton1Click:Connect(function()
		state[key] = not state[key]
		b.Text = label .. (state[key] and ": ON" or ": OFF")
		b.BackgroundColor3 = state[key] and Color3.fromRGB(36, 150, 92) or Color3.fromRGB(48, 56, 74)
	end)
end

makeToggle("stickHook",  "Dính Hook",  0,   0, 120)
makeToggle("stickGreen", "Dính Green", 127, 0, 120)
makeToggle("bigFish",    "Cá to",      254, 0, 120)
makeToggle("bigHook",    "Hook to",    0,   38, 180)
makeToggle("bigGreen",   "Green to",   194, 38, 180)

resetBtn.MouseButton1Click:Connect(function()
	for k in pairs(state) do state[k] = false end
	for _, c in ipairs(grid:GetChildren()) do
		if c:IsA("TextButton") then
			c.Text = c.Text:gsub(": ON$", ": OFF")
			c.BackgroundColor3 = Color3.fromRGB(48, 56, 74)
		end
	end
	restoreAll()
end)

local env = (type(getgenv) == "function" and getgenv()) or _G
if env._FishVisualHB then env._FishVisualHB:Disconnect() end
pcall(function() RunService:UnbindFromRenderStep("FishVisualModStep") end)

closeBtn.MouseButton1Click:Connect(function()
	if env._FishVisualHB then env._FishVisualHB:Disconnect() end
	pcall(function() RunService:UnbindFromRenderStep("FishVisualModStep") end)
	restoreAll()
	sg:Destroy()
end)

pcall(function()
	RunService:BindToRenderStep("FishVisualModStep", Enum.RenderPriority.Last.Value, applyVisualMods)
end)
env._FishVisualHB = RunService.Heartbeat:Connect(applyVisualMods)
