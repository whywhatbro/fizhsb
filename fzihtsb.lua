local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function safeService(name)
	local ok, svc = pcall(function() return game:GetService(name) end)
	return ok and svc or nil
end

local VIM = safeService("VirtualInputManager")

local enabled = false
local holding = false
local lastError = 0
local lastTime = os.clock()
local integral = 0
local lastStatus = "Sẵn sàng"

-- Tham số PD/PID (chỉnh nhẹ nếu bị vọt quá đà)
local KP = 1.35
local KD = 0.32
local KI = 0.08
local DEADZONE = 0.035 -- vùng chấp nhận khớp (theo Scale Y)

local function setHold(state)
	if state == holding then return end
	holding = state

	if VIM then
		pcall(function()
			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(640, 360)
			local x, y = math.floor(vp.X * 0.5), math.floor(vp.Y * 0.5)
			VIM:SendMouseButtonEvent(x, y, 0, state, game, 0)
		end)
	end
end

local function getFishingState()
	local sg = playerGui:FindFirstChild("FishingMinigame")
	if not sg then return nil end

	local root = sg:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	local track = bar and bar:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	local fill = root and root:FindFirstChild("Progress")
		and root.Progress:FindFirstChild("Frame")
		and root.Progress.Frame:FindFirstChild("Fill")

	if not (fish and hook) then return nil end
	return {
		fishY = fish.Position.Y.Scale,
		hookY = hook.Position.Y.Scale,
		fillY = fill and fill.Size.Y.Scale or -1,
	}
end

-- Dọn GUI cũ nếu chạy lại
local old = playerGui:FindFirstChild("FishAIPilotGUI")
if old then old:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = "FishAIPilotGUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 10005
sg.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 320, 0, 96)
panel.Position = UDim2.new(0, 14, 0, 96)
panel.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = sg
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local top = Instance.new("Frame")
top.Size = UDim2.new(1, 0, 0, 34)
top.BackgroundColor3 = Color3.fromRGB(28, 35, 48)
top.BorderSizePixel = 0
top.Active = true
top.Parent = panel
Instance.new("UICorner", top).CornerRadius = UDim.new(0, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -130, 1, 0)
title.Position = UDim2.new(0, 10, 0, 0)
title.BackgroundTransparency = 1
title.Text = "Fish AI Pilot (PD)"
title.TextColor3 = Color3.fromRGB(235, 244, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = top

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(0, 74, 0, 24)
toggleBtn.Position = UDim2.new(1, -116, 0.5, -12)
toggleBtn.Text = "OFF"
toggleBtn.TextSize = 11
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextColor3 = Color3.new(1, 1, 1)
toggleBtn.BackgroundColor3 = Color3.fromRGB(65, 74, 94)
toggleBtn.Parent = top
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 32, 0, 24)
closeBtn.Position = UDim2.new(1, -36, 0.5, -12)
closeBtn.Text = "X"
closeBtn.TextSize = 11
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.BackgroundColor3 = Color3.fromRGB(190, 58, 68)
closeBtn.Parent = top
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 0, 48)
statusLbl.Position = UDim2.new(0, 8, 0, 40)
statusLbl.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
statusLbl.TextColor3 = Color3.fromRGB(195, 215, 242)
statusLbl.Font = Enum.Font.Code
statusLbl.TextSize = 11
statusLbl.TextWrapped = true
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Text = VIM and "VIM: OK | Bật AI rồi vào câu" or "VIM: KHÔNG có | Chỉ đọc trạng thái"
statusLbl.Parent = panel
Instance.new("UICorner", statusLbl).CornerRadius = UDim.new(0, 7)

-- Kéo thả
local dragging, dragInput, dragStart, startPos = false, nil, Vector2.zero, UDim2.new()
top.InputBegan:Connect(function(input)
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

local env = (type(getgenv) == "function" and getgenv()) or _G
if env._FishAIConn then env._FishAIConn:Disconnect() end

toggleBtn.MouseButton1Click:Connect(function()
	enabled = not enabled
	toggleBtn.Text = enabled and "ON" or "OFF"
	toggleBtn.BackgroundColor3 = enabled and Color3.fromRGB(36, 155, 92) or Color3.fromRGB(65, 74, 94)
	integral = 0
	lastError = 0
	if not enabled then setHold(false) end
end)

closeBtn.MouseButton1Click:Connect(function()
	enabled = false
	setHold(false)
	if env._FishAIConn then env._FishAIConn:Disconnect() end
	sg:Destroy()
end)

env._FishAIConn = RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local dt = math.clamp(now - lastTime, 0.005, 0.1)
	lastTime = now

	if not enabled then return end

	local st = getFishingState()
	if not st then
		setHold(false)
		statusLbl.Text = "Chờ FishingMinigame mở..."
		return
	end

	-- Quy ước trục Y của Scale: nhỏ hơn thường ở trên, lớn hơn ở dưới
	local errorY = st.hookY - st.fishY
	local deriv = (errorY - lastError) / dt
	integral = math.clamp(integral + errorY * dt, -0.5, 0.5)
	lastError = errorY

	local control = (KP * errorY) + (KD * deriv) + (KI * integral)

	if math.abs(errorY) <= DEADZONE then
		-- Giữ nhịp nhẹ nếu đang gần tâm
		setHold(control > 0.02)
	else
		setHold(control > 0)
	end

	lastStatus = string.format(
		"Fish=%.2f Hook=%.2f err=%+.2f | %s | Fill=%.0f%%",
		st.fishY, st.hookY, errorY, holding and "HOLD" or "RELEASE", math.max(0, st.fillY * 100)
	)
	statusLbl.Text = lastStatus
end)
