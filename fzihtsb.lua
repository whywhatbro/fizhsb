local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local VIM = (function()
	local ok, s = pcall(function() return game:GetService("VirtualInputManager") end)
	return ok and s or nil
end)()

local mouseDownFn = (type(mouse1press) == "function") and mouse1press or nil
local mouseUpFn   = (type(mouse1release) == "function") and mouse1release or nil

local enabled = false
local reverseAxis = false
local holding = false
local lockedSg = nil
local lastError = 0
local lastTime = os.clock()
local integral = 0
local manualOverrideUntil = 0
local lastHoldChange = 0

local MAX_ADORNE_DIST = 14 -- Siết chặt hơn để tránh bắt nhầm người đứng gần
local MIN_HOLD_INTERVAL = 0.035 -- Chống spam nhả/giữ làm kẹt VIM
local KP, KD, KI = 1.05, 0.42, 0.03
local DEADZONE = 0.015
local targetBias = -0.012

local function restoreTouchUi()
	local touchGui = playerGui:FindFirstChild("TouchGui")
	if touchGui and touchGui:IsA("ScreenGui") then
		touchGui.Enabled = true
	end
end

-- Mô phỏng nhấn/nhả chuột trái (ưu tiên VIM, fallback mouse1press/release)
local function sendMouseHold(state, force)
	local now = os.clock()
	if not force then
		if state == holding then return end
		if (now - lastHoldChange) < MIN_HOLD_INTERVAL then return end
	end

	holding = state
	lastHoldChange = now

	local usedVim = false
	if VIM then
		usedVim = pcall(function()
			local cam = workspace.CurrentCamera
			local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
			-- Điểm nhấn trung lập tránh đè góc nút Touch nếu có
			local x = math.clamp(math.floor(vp.X * 0.55), 1, math.max(1, vp.X - 1))
			local y = math.clamp(math.floor(vp.Y * 0.55), 1, math.max(1, vp.Y - 1))
			VIM:SendMouseButtonEvent(x, y, 0, state, game, 0)
		end)
	end

	if not usedVim then
		pcall(function()
			if state and mouseDownFn then
				mouseDownFn()
			elseif (not state) and mouseUpFn then
				mouseUpFn()
			end
		end)
	end

	if not state then
		restoreTouchUi()
	end
end

local function getCharRootPos()
	local c = player.Character
	if not c then return nil end
	local hrp = c:FindFirstChild("HumanoidRootPart") or c:FindFirstChildWhichIsA("BasePart")
	return hrp and hrp.Position or nil
end

local function getAdorneePos(adornee)
	if not adornee then return nil end
	if adornee:IsA("BasePart") then return adornee.Position end
	if adornee:IsA("Model") then return adornee:GetPivot().Position end
	if adornee:IsA("Attachment") then return adornee.WorldPosition end
	return nil
end

local function isOwnedByOtherPlayer(inst)
	local cur = inst
	while cur and cur ~= game do
		if cur:IsA("Model") then
			local plr = Players:GetPlayerFromCharacter(cur)
			if plr and plr ~= player then
				return true
			end
		end
		cur = cur.Parent
	end
	return false
end

local function isAdorneeMine(adornee)
	if not adornee then return false end
	local c = player.Character
	if c and adornee:IsDescendantOf(c) then
		return true
	end
	local bp = player:FindFirstChild("Backpack")
	if bp and adornee:IsDescendantOf(bp) then
		return true
	end
	-- Nếu adornee là phao/mô hình có attribute gắn UserId của người khác
	local ownerAttr = adornee:GetAttribute("OwnerUserId") or adornee:GetAttribute("UserId") or adornee:GetAttribute("PlayerId")
	if ownerAttr ~= nil and tonumber(ownerAttr) ~= player.UserId then
		return false
	end
	return not isOwnedByOtherPlayer(adornee)
end

local function isVisibleChain(inst)
	local cur = inst
	while cur and cur ~= playerGui do
		if cur:IsA("GuiObject") and not cur.Visible then return false end
		cur = cur.Parent
	end
	return true
end

local function isMyFishingGui(sg)
	if not (sg and sg.Parent and sg:IsA("SurfaceGui") and sg.Enabled) then return false end

	-- 1. Kiểm tra attribute chủ sở hữu nếu game có gắn
	for _, attr in ipairs({ "OwnerUserId", "UserId", "PlayerId", "OwnerId" }) do
		local v = sg:GetAttribute(attr)
		if v ~= nil and tonumber(v) ~= player.UserId then
			return false
		end
	end

	-- 2. Kiểm tra Adornee không thuộc nhân vật/đồ của người khác
	local adornee = sg.Adornee
	if isOwnedByOtherPlayer(adornee) then return false end

	local cPos = getCharRootPos()
	local aPos = getAdorneePos(adornee)

	-- Nếu có vị trí adornee, bắt buộc nằm trong tầm gần của bạn
	if cPos and aPos then
		if (aPos - cPos).Magnitude > MAX_ADORNE_DIST then
			return false
		end
	elseif not isAdorneeMine(adornee) then
		-- Không xác định được vị trí gần thì loại để tránh bắt nhầm
		return false
	end

	-- 3. Kiểm tra cấu trúc UI minigame
	local root = sg:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	local track = bar and bar:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	if not (root and bar and track and fish and hook) then return false end
	if not isVisibleChain(root) or not isVisibleChain(fish) or not isVisibleChain(hook) then return false end
	if track.AbsoluteSize.Y <= 10 or fish.AbsoluteSize.Y <= 2 then return false end

	return true
end

local function findFishingGui()
	if lockedSg then
		if isMyFishingGui(lockedSg) then
			local cPos, aPos = getCharRootPos(), getAdorneePos(lockedSg.Adornee)
			return lockedSg, (cPos and aPos) and (aPos - cPos).Magnitude or 0
		end
		lockedSg = nil
	end

	local cPos = getCharRootPos()
	local best, bestScore = nil, math.huge
	local bestDist = 0

	for _, inst in ipairs(playerGui:GetDescendants()) do
		if inst.Name == "FishingMinigame" and isMyFishingGui(inst) then
			local aPos = getAdorneePos(inst.Adornee)
			local d = (cPos and aPos) and (aPos - cPos).Magnitude or 999
			local mineBonus = isAdorneeMine(inst.Adornee) and -100 or 0
			local score = d + mineBonus
			if score < bestScore then
				bestScore = score
				best = inst
				bestDist = (aPos and cPos) and d or 0
			end
		end
	end

	-- Tự khóa khi đã tìm thấy GUI hợp lệ để không nhảy sang GUI khác giữa chừng
	if best then
		lockedSg = best
	end
	return best, bestDist
end

local function getCenterScaleY(guiObj)
	local s = guiObj.Size.Y.Scale
	local ap = guiObj.AnchorPoint.Y
	return guiObj.Position.Y.Scale + (0.5 - ap) * s
end

UserInputService.TouchStarted:Connect(function(_, processed)
	if enabled and not processed then
		manualOverrideUntil = os.clock() + 1.2
		sendMouseHold(false, true)
	end
end)

local old = playerGui:FindFirstChild("FishMouseSimGUI")
if old then old:Destroy() end

local sg = Instance.new("ScreenGui")
sg.Name = "FishMouseSimGUI"
sg.ResetOnSpawn = false
sg.DisplayOrder = 10006
sg.Parent = playerGui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 386, 0, 96)
panel.Position = UDim2.new(0, 14, 0, 96)
panel.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
panel.BorderSizePixel = 0
panel.Active = true
panel.Parent = sg
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 10)

local top = Instance.new("Frame")
top.Size = UDim2.new(1, 0, 0, 32)
top.BackgroundColor3 = Color3.fromRGB(28, 35, 48)
top.BorderSizePixel = 0
top.Active = true
top.Parent = panel
Instance.new("UICorner", top).CornerRadius = UDim.new(0, 10)

local function makeBtn(txt, x, w, col)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, w, 0, 22)
	b.Position = UDim2.new(0, x, 0.5, -11)
	b.Text = txt
	b.TextSize = 10
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.new(1, 1, 1)
	b.BackgroundColor3 = col
	b.BorderSizePixel = 0
	b.Parent = top
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local lockBtn   = makeBtn("Khóa:OFF", 8,   64, Color3.fromRGB(55, 65, 86))
local revBtn    = makeBtn("Đảo:OFF",  76,  60, Color3.fromRGB(55, 65, 86))
local minusBtn  = makeBtn("-Tâm",     140, 44, Color3.fromRGB(70, 82, 104))
local plusBtn   = makeBtn("+Tâm",     188, 44, Color3.fromRGB(70, 82, 104))
local toggleBtn = makeBtn("OFF",      236, 62, Color3.fromRGB(65, 74, 94))
local closeBtn  = makeBtn("X",        346, 32, Color3.fromRGB(190, 58, 68))

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 0, 52)
statusLbl.Position = UDim2.new(0, 8, 0, 38)
statusLbl.BackgroundColor3 = Color3.fromRGB(12, 15, 22)
statusLbl.TextColor3 = Color3.fromRGB(195, 215, 242)
statusLbl.Font = Enum.Font.Code
statusLbl.TextSize = 11
statusLbl.TextWrapped = true
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Text = (VIM or mouseDownFn) and "Sẵn sàng mô phỏng chuột (lọc chủ sở hữu)" or "Thiếu VIM & mouse1press"
statusLbl.Parent = panel
Instance.new("UICorner", statusLbl).CornerRadius = UDim.new(0, 7)

-- Kéo thả
local dragging, dragInput, dragStart, startPos = false, nil, Vector2.zero, UDim2.new()
top.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging, dragInput = true, input
		dragStart, startPos = Vector2.new(input.Position.X, input.Position.Y), panel.Position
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

local function syncLockBtn()
	if lockedSg then
		lockBtn.Text, lockBtn.BackgroundColor3 = "Khóa:ON", Color3.fromRGB(45, 125, 210)
	else
		lockBtn.Text, lockBtn.BackgroundColor3 = "Khóa:OFF", Color3.fromRGB(55, 65, 86)
	end
end

lockBtn.MouseButton1Click:Connect(function()
	if lockedSg then
		lockedSg = nil
		syncLockBtn()
	else
		findFishingGui()
		syncLockBtn()
	end
end)

revBtn.MouseButton1Click:Connect(function()
	reverseAxis = not reverseAxis
	revBtn.Text = reverseAxis and "Đảo:ON" or "Đảo:OFF"
	revBtn.BackgroundColor3 = reverseAxis and Color3.fromRGB(185, 115, 35) or Color3.fromRGB(55, 65, 86)
end)

minusBtn.MouseButton1Click:Connect(function()
	targetBias = math.clamp(targetBias - 0.01, -0.15, 0.15)
	integral = 0
end)

plusBtn.MouseButton1Click:Connect(function()
	targetBias = math.clamp(targetBias + 0.01, -0.15, 0.15)
	integral = 0
end)

toggleBtn.MouseButton1Click:Connect(function()
	enabled = not enabled
	toggleBtn.Text = enabled and "ON" or "OFF"
	toggleBtn.BackgroundColor3 = enabled and Color3.fromRGB(36, 155, 92) or Color3.fromRGB(65, 74, 94)
	integral, lastError = 0, 0
	if not enabled then
		lockedSg = nil
		syncLockBtn()
		sendMouseHold(false, true)
	end
end)

local env = (type(getgenv) == "function" and getgenv()) or _G
if env._FishMouseConn then env._FishMouseConn:Disconnect() end

closeBtn.MouseButton1Click:Connect(function()
	enabled = false
	lockedSg = nil
	sendMouseHold(false, true)
	if env._FishMouseConn then env._FishMouseConn:Disconnect() end
	sg:Destroy()
end)

env._FishMouseConn = RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local dt = math.clamp(now - lastTime, 0.005, 0.1)
	lastTime = now
	if not enabled then return end

	if now < manualOverrideUntil then
		sendMouseHold(false, true)
		statusLbl.Text = string.format("Tạm nhả để xoay cam/bấm nút (%.1fs)", manualOverrideUntil - now)
		return
	end

	local gui, dist = findFishingGui()
	syncLockBtn()
	if not gui then
		sendMouseHold(false, true)
		statusLbl.Text = "Chờ FishingMinigame của bạn..."
		return
	end

	local track = gui.Root.Bar.Track
	local fish, hook = track.Fish, track.Hook
	local fill = gui.Root:FindFirstChild("Progress")
		and gui.Root.Progress:FindFirstChild("Frame")
		and gui.Root.Progress.Frame:FindFirstChild("Fill")

	local fishCenter = getCenterScaleY(fish) + targetBias
	local hookCenter = getCenterScaleY(hook)
	local errY = reverseAxis and (fishCenter - hookCenter) or (hookCenter - fishCenter)

	local deriv = (errY - lastError) / dt
	integral = math.clamp(integral + errY * dt, -0.35, 0.35)
	lastError = errY

	local ctrl = KP * errY + KD * deriv + KI * integral
	local wantHold
	if math.abs(errY) <= DEADZONE then
		wantHold = (ctrl > 0.005) and (math.abs(deriv) < 0.8)
	else
		wantHold = ctrl > 0
	end
	sendMouseHold(wantHold, false)

	statusLbl.Text = string.format(
		"d=%.1fm Tâm=%+.2f err=%+.2f | %s | Fill=%.0f%%",
		dist, targetBias, errY,
		holding and "HOLD" or "REL",
		fill and math.max(0, fill.Size.Y.Scale * 100) or 0
	)
end)
