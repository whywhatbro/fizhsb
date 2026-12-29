local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local logs = {}
local MAX_LOGS = 150
local runningTest = false
local testThread = nil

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

local function fmtUDim2(u)
	return string.format("(%.2f,%d, %.2f,%d)", u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset)
end

-- Xóa GUI cũ nếu chạy lại
local old = playerGui:FindFirstChild("FishVerifyGUI")
if old then old:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = "FishVerifyGUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 10001
sg.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 460, 0, 270)
panel.Position = UDim2.new(0, 14, 0, 96)
panel.BackgroundColor3 = Color3.fromRGB(16, 19, 27)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = sg
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 38)
topBar.BackgroundColor3 = Color3.fromRGB(26, 31, 44)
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

local runBtn     = makeBtn("Test 1 lần", 6, 76, Color3.fromRGB(40, 160, 95))
local autoBtn    = makeBtn("Auto 5s", 88, 68, Color3.fromRGB(215, 125, 30))
local copyAllBtn = makeBtn("Copy All", 162, 74, Color3.fromRGB(45, 130, 225))
local clearBtn   = makeBtn("Xóa", 242, 48, Color3.fromRGB(160, 90, 40))
local closeBtn   = makeBtn("Đóng", 296, 52, Color3.fromRGB(185, 55, 65))
local toastLbl   = makeBtn("Chạm dòng", 354, 100, Color3.fromRGB(30, 68, 54))

local scroll = Instance.new("ScrollingFrame")
scroll.Size = UDim2.new(1, -12, 1, -48)
scroll.Position = UDim2.new(0, 6, 0, 42)
scroll.BackgroundColor3 = Color3.fromRGB(11, 13, 19)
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

-- Kéo thả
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
			toastLbl.Text = "Chạm dòng"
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
		row.BackgroundColor3 = string.find(line, "FIGHT_BACK", 1, true) and Color3.fromRGB(65, 28, 32)
			or string.find(line, "STUCK_OR_SERVER", 1, true) and Color3.fromRGB(62, 48, 22)
			or Color3.fromRGB(23, 28, 40)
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
			setToast(ok and ("Copy #" .. i) or ("Out #" .. i))
		end)
	end
end

local function pushLog(line)
	table.insert(logs, line)
	if #logs > MAX_LOGS then
		table.remove(logs, 1)
	end
	rebuildList()
	print(line)
end

local function runSingleCheck()
	local sg = findFishingGui()
	if not sg then
		pushLog("[CHECK] Không thấy FishingMinigame (hãy bấm khi đang câu)")
		return
	end

	local root = sg:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	local track = bar and bar:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	local green = bar and bar:FindFirstChild("Green")
	local fill = root and root:FindFirstChild("Progress")
		and root.Progress:FindFirstChild("Frame")
		and root.Progress.Frame:FindFirstChild("Fill")

	if not (fish and hook) then
		pushLog("[CHECK] Thiếu Fish hoặc Hook")
		return
	end

	local beforeHook = hook.Position
	local fishScaleY = fish.Position.Y.Scale
	local fillBefore = fill and fill.Size.Y.Scale or -1

	-- Ép Hook bám Fish theo Scale Y
	hook.Position = UDim2.new(hook.Position.X.Scale, hook.Position.X.Offset, fishScaleY, 0)
	if green then
		green.Position = UDim2.new(green.Position.X.Scale, green.Position.X.Offset, fishScaleY, 0)
	end

	RunService.Heartbeat:Wait()
	local after1 = hook.Position
	task.wait(0.25)
	local after2 = hook.Position
	local fillAfter = fill and fill.Size.Y.Scale or -1

	local foughtBack = math.abs(after2.Y.Scale - fishScaleY) > 0.08
	local fillChanged = (fillBefore >= 0 and fillAfter >= 0) and (math.abs(fillAfter - fillBefore) > 0.005)

	local tag = foughtBack and "FIGHT_BACK" or (not fillChanged and "STUCK_OR_SERVER" or "OK")
	pushLog(string.format(
		"[%s] FishY=%.2f | Before=%s | +1f=%s | +0.25s=%s | Fill=%.2f->%.2f",
		tag,
		fishScaleY,
		fmtUDim2(beforeHook),
		fmtUDim2(after1),
		fmtUDim2(after2),
		fillBefore,
		fillAfter
	))
end

runBtn.MouseButton1Click:Connect(function()
	task.spawn(runSingleCheck)
end)

autoBtn.MouseButton1Click:Connect(function()
	if runningTest then
		runningTest = false
		autoBtn.Text = "Auto 5s"
		return
	end
	runningTest = true
	autoBtn.Text = "Đang test..."
	testThread = task.spawn(function()
		local tEnd = os.clock() + 5
		while runningTest and os.clock() < tEnd do
			runSingleCheck()
			task.wait(0.6)
		end
		runningTest = false
		if autoBtn and autoBtn.Parent then
			autoBtn.Text = "Auto 5s"
		end
	end)
end)

copyAllBtn.MouseButton1Click:Connect(function()
	if #logs == 0 then
		setToast("Trống!")
		return
	end
	local ok = copyText(table.concat(logs, "\n"))
	setToast(ok and "Đã copy hết!" or "Đã in Out!")
end)

clearBtn.MouseButton1Click:Connect(function()
	table.clear(logs)
	rebuildList()
	setToast("Đã xóa")
end)

closeBtn.MouseButton1Click:Connect(function()
	runningTest = false
	sg:Destroy()
end)

pushLog("[READY] Mở FishingMinigame rồi bấm 'Test 1 lần' hoặc 'Auto 5s'")
