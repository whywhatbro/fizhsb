local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local logs = {}
local MAX_LOGS = 120
local lastPrint = 0
local paused = false

local function copyText(str)
	if typeof(setclipboard) == "function" then
		pcall(setclipboard, str)
		return true
	end
	print(str)
	return false
end

local function findFishingGui()
	for _, inst in ipairs(playerGui:GetDescendants()) do
		if inst.Name == "FishingMinigame" then
			return inst
		end
	end
	return nil
end

-- Xóa GUI cũ nếu chạy lại
local old = playerGui:FindFirstChild("FishDebugCopyGUI")
if old then old:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = "FishDebugCopyGUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 10000
sg.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 420, 0, 250)
panel.Position = UDim2.new(0, 14, 0, 96)
panel.BackgroundColor3 = Color3.fromRGB(18, 21, 29)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = sg
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 38)
topBar.BackgroundColor3 = Color3.fromRGB(28, 33, 45)
topBar.BorderSizePixel = 0
topBar.Active = true
topBar.Parent = panel
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

local function makeBtn(txt, x, w, col)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, 26)
	b.Position = UDim2.new(0, x, 0, 6)
	b.Text = txt
	b.TextSize = 11
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = col
	b.BorderSizePixel = 0
	b.Parent = topBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local copyAllBtn = makeBtn("Copy All", 8, 74, Color3.fromRGB(45, 130, 225))
local clearBtn   = makeBtn("Xóa", 88, 48, Color3.fromRGB(165, 95, 40))
local pauseBtn   = makeBtn("Dừng", 142, 54, Color3.fromRGB(70, 78, 98))
local miniBtn    = makeBtn("Thu", 202, 46, Color3.fromRGB(58, 66, 86))
local countLbl   = makeBtn("0 dòng", 254, 62, Color3.fromRGB(34, 40, 54))
local toastLbl   = makeBtn("Chạm dòng để copy", 322, 92, Color3.fromRGB(30, 70, 55))

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -12, 1, -48)
scroll.Position = UDim2.new(0, 6, 0, 42)
scroll.BackgroundColor3 = Color3.fromRGB(12, 14, 20)
scroll.BorderSizePixel = 0
scroll.ScrollBarThickness = 6
scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroll.Parent = panel
Instance.new("UICorner", scroll).CornerRadius = UDim.new(0, 8)

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = scroll

local pad = Instance.new("UIPadding", scroll)
pad.PaddingTop = UDim.new(0, 5)
pad.PaddingBottom = UDim.new(0, 5)
pad.PaddingLeft = UDim.new(0, 5)
pad.PaddingRight = UDim.new(0, 5)

-- Kéo thả bảng qua thanh trên
local dragging, dragInput, dragStart, startPos = false, nil, Vector2.zero, UDim2.new()
topBar.InputBegan:Connect(function(input)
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

local function setToast(txt)
	toastLbl.Text = txt
	task.delay(1.2, function()
		if toastLbl and toastLbl.Parent then
			toastLbl.Text = "Chạm dòng để copy"
		end
	end)
end

local function rebuildList()
	for _, c in ipairs(scroll:GetChildren()) do
		if c:IsA("TextButton") then c:Destroy() end
	end

	for i = #logs, 1, -1 do
		local line = logs[i]
		local row = Instance.new("TextButton")
		row.LayoutOrder = (#logs - i) + 1
		row.Size = UDim2.new(1, -4, 0, 0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		row.BackgroundColor3 = string.find(line, "KHÔNG tìm thấy", 1, true)
			and Color3.fromRGB(58, 28, 32)
			or Color3.fromRGB(24, 29, 41)
		row.TextColor3 = Color3.fromRGB(232, 239, 252)
		row.Font = Enum.Font.Code
		row.TextSize = 11
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextWrapped = true
		row.Text = string.format("[%d] %s", i, line)
		row.Parent = scroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

		local rp = Instance.new("UIPadding", row)
		rp.PaddingTop = UDim.new(0, 5)
		rp.PaddingBottom = UDim.new(0, 5)
		rp.PaddingLeft = UDim.new(0, 7)
		rp.PaddingRight = UDim.new(0, 7)

		row.MouseButton1Click:Connect(function()
			local ok = copyText(line)
			setToast(ok and ("Đã copy #" .. i) or ("Output #" .. i))
		end)
	end

	countLbl.Text = #logs .. " dòng"
end

local function pushLog(line)
	table.insert(logs, line)
	if #logs > MAX_LOGS then
		table.remove(logs, 1)
	end
	rebuildList()
end

copyAllBtn.MouseButton1Click:Connect(function()
	if #logs == 0 then
		setToast("Bảng trống!")
		return
	end
	local ok = copyText(table.concat(logs, "\n"))
	setToast(ok and "Đã copy hết!" or "Đã in Output!")
end)

clearBtn.MouseButton1Click:Connect(function()
	table.clear(logs)
	rebuildList()
	setToast("Đã xóa")
end)

pauseBtn.MouseButton1Click:Connect(function()
	paused = not paused
	pauseBtn.Text = paused and "Tiếp" or "Dừng"
end)

local minimized = false
miniBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	scroll.Visible = not minimized
	panel.Size = minimized and UDim2.new(0, 420, 0, 38) or UDim2.new(0, 420, 0, 250)
	miniBtn.Text = minimized and "Mở" or "Thu"
end)

local env = (type(getgenv) == "function" and getgenv()) or _G
if env._FishDebugConn then env._FishDebugConn:Disconnect() end

env._FishDebugConn = RunService.Heartbeat:Connect(function()
	if paused or os.clock() - lastPrint < 1.5 then return end
	lastPrint = os.clock()

	local sg = findFishingGui()
	if not sg then
		pushLog("[FishDebug] KHÔNG tìm thấy FishingMinigame")
		return
	end

	local root = sg:FindFirstChild("Root")
	local barObj = root and root:FindFirstChild("Bar")
	local track = barObj and barObj:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	local green = barObj and barObj:FindFirstChild("Green")

	pushLog(string.format(
		"[FishDebug] Class=%s Adornee=%s Root=%s Bar=%s Track=%s Fish=%s Hook=%s Green=%s",
		sg.ClassName,
		tostring(sg:IsA("LayerCollector") and sg.Adornee or "N/A"),
		tostring(root ~= nil), tostring(barObj ~= nil), tostring(track ~= nil),
		tostring(fish ~= nil), tostring(hook ~= nil), tostring(green ~= nil)
	))

	if fish and hook then
		pushLog(string.format(
			"[FishDebug] Fish=(%.2f,%d) %.0fx%.0f | Hook=(%.2f,%d) %.0fx%.0f",
			fish.Position.Y.Scale, fish.Position.Y.Offset, fish.AbsoluteSize.X, fish.AbsoluteSize.Y,
			hook.Position.Y.Scale, hook.Position.Y.Offset, hook.AbsoluteSize.X, hook.AbsoluteSize.Y
		))
	end
end)
