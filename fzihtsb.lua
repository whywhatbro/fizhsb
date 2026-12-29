local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ENABLED = true
local lastDiag = 0
local lastHookPosY = nil
local fightBackCount = 0

local function getNodes()
	local sg = playerGui:FindFirstChild("FishingMinigame")
	if not sg or not sg:IsA("SurfaceGui") then return nil end
	local root = sg:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("Bar")
	local track = bar and bar:FindFirstChild("Track")
	local fish = track and track:FindFirstChild("Fish")
	local hook = track and track:FindFirstChild("Hook")
	local green = bar and bar:FindFirstChild("Green")
	if not (fish and hook and track) then return nil end
	return { sg = sg, root = root, bar = bar, track = track, fish = fish, hook = hook, green = green }
end

local function setPosScaleAndOffset(obj, container, centerYInContainer)
	local ch = container.AbsoluteSize.Y
	local h = obj.AbsoluteSize.Y
	if ch <= 2 then
		-- Fallback khi SurfaceGui báo size 0: copy trực tiếp Y.Scale của Fish
		return
	end
	local top = math.clamp(centerYInContainer - h * 0.5, 0, math.max(0, ch - h))
	local yOffset = top + obj.AnchorPoint.Y * h
	local yScale = yOffset / ch
	obj.Position = UDim2.new(obj.Position.X.Scale, obj.Position.X.Offset, yScale, 0)
end

local function syncOnce()
	if not ENABLED then return end
	local n = getNodes()
	if not n then return end

	local fish, hook, green, track, bar = n.fish, n.hook, n.green, n.track, n.bar
	local trackH = track.AbsoluteSize.Y
	local fishH = fish.AbsoluteSize.Y

	if trackH > 2 and fishH > 2 then
		local fishCenterTrack = (fish.AbsolutePosition.Y - track.AbsolutePosition.Y) + fishH * 0.5
		setPosScaleAndOffset(hook, track, fishCenterTrack)

		if green and bar and bar.AbsoluteSize.Y > 2 then
			local fishCenterBar = (fish.AbsolutePosition.Y - bar.AbsolutePosition.Y) + fishH * 0.5
			setPosScaleAndOffset(green, bar, fishCenterBar)
		end
	else
		-- Fallback: copy thẳng UDim2 Y.Scale của Fish
		hook.Position = UDim2.new(hook.Position.X.Scale, hook.Position.X.Offset, fish.Position.Y.Scale, fish.Position.Y.Offset)
		if green then
			green.Position = UDim2.new(green.Position.X.Scale, green.Position.X.Offset, fish.Position.Y.Scale, fish.Position.Y.Offset)
		end
	end

	-- Phát hiện game có kéo Hook ngược lại không
	local curY = hook.AbsolutePosition.Y
	if lastHookPosY and math.abs(curY - lastHookPosY) > 25 then
		fightBackCount += 1
	end
	lastHookPosY = curY

	if os.clock() - lastDiag > 2 then
		lastDiag = os.clock()
		print(string.format(
			"[FishDiag] Adornee=%s | TrackH=%.0f | Fish(sz=%.0f,pos=%.0f,sc=%.2f) | Hook(sz=%.0f,pos=%.0f,sc=%.2f) | FightBack=%d",
			tostring(n.sg.Adornee),
			trackH,
			fishH, fish.AbsolutePosition.Y, fish.Position.Y.Scale,
			hook.AbsoluteSize.Y, hook.AbsolutePosition.Y, hook.Position.Y.Scale,
			fightBackCount
		))
	end
end

if getgenv().FishStickLoopConn then
	getgenv().FishStickLoopConn:Disconnect()
end
getgenv().FishStickLoopConn = RunService.Heartbeat:Connect(syncOnce)
