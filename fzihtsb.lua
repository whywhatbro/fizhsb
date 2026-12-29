local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ENABLED = true
local LOCK_GREEN_SCALE_Y = true -- thử bật/tắt nếu game dùng Green làm vùng bắt

local function getFishingNodes()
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
	local half = (sizeScaleY or 0) * 0.5
	return math.clamp(scaleY, half, math.max(half, 1 - half))
end

local function applyStick()
	if not ENABLED then return end
	local n = getFishingNodes()
	if not n then return end

	local fishScaleY = n.fish.Position.Y.Scale
	local fishOffsetY = n.fish.Position.Y.Offset

	-- Ép Hook bám tâm Fish theo Scale Y, giữ nguyên Size & Offset
	local hookSizeScaleY = n.hook.Size.Y.Scale
	local hookTargetY = clampScaleY(fishScaleY, hookSizeScaleY)
	n.hook.Position = UDim2.new(
		n.hook.Position.X.Scale,
		n.hook.Position.X.Offset,
		hookTargetY,
		fishOffsetY
	)

	if LOCK_GREEN_SCALE_Y and n.green then
		local greenSizeScaleY = n.green.Size.Y.Scale
		local greenTargetY = clampScaleY(fishScaleY, greenSizeScaleY)
		n.green.Position = UDim2.new(
			n.green.Position.X.Scale,
			n.green.Position.X.Offset,
			greenTargetY,
			fishOffsetY
		)
	end
end

local env = (type(getgenv) == "function" and getgenv()) or _G
if env._FishStickStep then
	pcall(function() RunService:UnbindFromRenderStep("FishStickExact") end)
end
if env._FishStickHB then
	env._FishStickHB:Disconnect()
end

-- Chạy cả RenderStepped (cuối frame) lẫn Heartbeat để thắng script game nếu có thể
pcall(function()
	RunService:BindToRenderStep("FishStickExact", Enum.RenderPriority.Last.Value, applyStick)
	env._FishStickStep = true
end)
env._FishStickHB = RunService.Heartbeat:Connect(applyStick)

print("[FishStickExact] Đã bật — vào câu cá để kiểm tra Hook có bám Fish & Progress có tăng không")
