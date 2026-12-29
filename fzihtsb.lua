local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end) and game:GetService("VirtualInputManager") or nil

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ENABLED = true
local BIND_NAME = "FishStickBind"
local USE_BIND_TO_RENDER_STEP = true
local HOLD_INPUT_WHEN_NEEDED = true
local FALLBACK_BOOST_FILL_VISUAL = false -- Chỉ bật nếu muốn test giao diện Fill, không đảm bảo tính cá

local holdingInput = false
local lastLog = 0

local function setHoldInput(state)
	if state == holdingInput then return end
	holdingInput = state
	if VirtualInputManager then
		pcall(function()
			VirtualInputManager:SendMouseButtonEvent(0, 0, 0, state, game, 0)
		end)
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
	local progress = root and root:FindFirstChild("Progress")
	local fill = progress and progress:FindFirstChild("Frame") and progress.Frame:FindFirstChild("Fill")

	if not (fish and hook and track) then return nil end
	return { bar = bar, track = track, fish = fish, hook = hook, green = green, fill = fill }
end

local function stickToCenterY(obj, container, centerYInContainer)
	if not obj or not container then return end
	local h = obj.AbsoluteSize.Y
	local ch = math.max(1, container.AbsoluteSize.Y)
	local top = math.clamp(centerYInContainer - h * 0.5, 0, math.max(0, ch - h))
	local yOffset = top + obj.AnchorPoint.Y * h
	obj.Position = UDim2.new(obj.Position.X.Scale, obj.Position.X.Offset, 0, yOffset)
end

local function stepFishStick(dt)
	if not ENABLED then
		setHoldInput(false)
		return
	end

	local n = getNodes()
	if not n then
		setHoldInput(false)
		return
	end

	local fishCenterTrack = (n.fish.AbsolutePosition.Y - n.track.AbsolutePosition.Y) + n.fish.AbsoluteSize.Y * 0.5
	stickToCenterY(n.hook, n.track, fishCenterTrack)

	if n.green and n.bar then
		local fishCenterBar = (n.fish.AbsolutePosition.Y - n.bar.AbsolutePosition.Y) + n.fish.AbsoluteSize.Y * 0.5
		stickToCenterY(n.green, n.bar, fishCenterBar)
	end

	local hookCenter = n.hook.AbsolutePosition.Y + n.hook.AbsoluteSize.Y * 0.5
	local fishCenter = n.fish.AbsolutePosition.Y + n.fish.AbsoluteSize.Y * 0.5
	local delta = fishCenter - hookCenter

	if HOLD_INPUT_WHEN_NEEDED then
		-- Nếu cá đang ở trên lưỡi câu thì giữ, lệch xuống nhiều thì thả nhẹ
		setHoldInput(delta < 14)
	end

	if FALLBACK_BOOST_FILL_VISUAL and n.fill then
		local s = n.fill.Size
		local nextScale = math.clamp(s.Y.Scale + dt * 0.18, 0, 1)
		n.fill.Size = UDim2.new(s.X.Scale, s.X.Offset, nextScale, s.Y.Offset)
	end

	if os.clock() - lastLog > 2 then
		lastLog = os.clock()
		local pct = n.fill and math.floor(n.fill.Size.Y.Scale * 100) or -1
		print(string.format("[FishStick] delta=%.1f | Fill=%d%% | hold=%s", delta, pct, tostring(holdingInput)))
	end
end

pcall(function() RunService:UnbindFromRenderStep(BIND_NAME) end)

if USE_BIND_TO_RENDER_STEP then
	RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Last.Value, stepFishStick)
else
	RunService.Heartbeat:Connect(stepFishStick)
end

getgenv().StopFishStick = function()
	ENABLED = false
	setHoldInput(false)
	pcall(function() RunService:UnbindFromRenderStep(BIND_NAME) end)
end
