local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Cấu hình bám dính
local STICK_ENABLED = true
local STICK_OFFSET_Y = 0          -- lệch dọc nếu muốn (pixel/scale)
local SNAP_HOOK_TO_FISH = true    -- kéo Hook dính theo Fish
local SNAP_GREEN_TO_FISH = true   -- kéo vùng Green bám theo Fish
local DEBUG_STATUS = true

local function getMinigameNodes()
	local sg = playerGui:FindFirstChild("FishingMinigame")
	if not sg or not sg:IsA("SurfaceGui") then return nil end

	local root = sg:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	local track = bar and bar:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	local green = bar and bar:FindFirstChild("Green")

	if not (fish and hook and track) then return nil end
	return {
		sg = sg,
		root = root,
		bar = bar,
		track = track,
		fish = fish,
		hook = hook,
		green = green,
	}
end

local function syncGuiObjectToY(target, targetCenterY, parentGui)
	if not target or not parentGui then return end
	local parentHeight = math.max(1, parentGui.AbsoluteSize.Y)
	local targetHeight = target.AbsoluteSize.Y

	-- Giữ nguyên AnchorPoint nếu có, quy đổi về Offset/Scale an toàn
	local desiredTop = math.clamp(targetCenterY - (targetHeight * 0.5), 0, math.max(0, parentHeight - targetHeight))
	local anchorOffset = target.AnchorPoint.Y * targetHeight
	local finalY = desiredTop + anchorOffset

	target.Position = UDim2.new(
		target.Position.X.Scale,
		target.Position.X.Offset,
		0,
		finalY
	)
end

local lastPrint = 0
local conn
conn = RunService.RenderStepped:Connect(function()
	if not STICK_ENABLED then return end

	local nodes = getMinigameNodes()
	if not nodes then return end

	local fish = nodes.fish
	local hook = nodes.hook
	local green = nodes.green
	local track = nodes.track

	-- Tính tâm Y của Fish trong hệ tọa độ của Track
	local fishCenterY = (fish.AbsolutePosition.Y - track.AbsolutePosition.Y) + (fish.AbsoluteSize.Y * 0.5) + STICK_OFFSET_Y

	if SNAP_HOOK_TO_FISH then
		syncGuiObjectToY(hook, fishCenterY, track)
	end

	if SNAP_GREEN_TO_FISH and green and nodes.bar then
		local greenCenterYInBar = (fish.AbsolutePosition.Y - nodes.bar.AbsolutePosition.Y) + (fish.AbsoluteSize.Y * 0.5) + STICK_OFFSET_Y
		syncGuiObjectToY(green, greenCenterYInBar, nodes.bar)
	end

	if DEBUG_STATUS and (os.clock() - lastPrint > 2) then
		lastPrint = os.clock()
		local fill = nodes.root
			and nodes.root:FindFirstChild("Progress")
			and nodes.root.Progress:FindFirstChild("Frame")
			and nodes.root.Progress.Frame:FindFirstChild("Fill")
		local fillPct = fill and math.floor(fill.Size.Y.Scale * 100) or -1
		print(string.format("[FishStick] Synced Y=%.1f | Fill=%d%%", fishCenterY, fillPct))
	end
end)

-- Gợi ý tắt/bật nhanh qua _G nếu cần
getgenv().ToggleFishStick = function(state)
	if state == nil then
		STICK_ENABLED = not STICK_ENABLED
	else
		STICK_ENABLED = state
	end
	print("[FishStick] Enabled =", STICK_ENABLED)
end
