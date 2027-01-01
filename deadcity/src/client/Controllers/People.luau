--!strict
-- Survivors breathe, shift their weight and look at whoever comes close. Cheap: only the ones nearby are moved.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local People = {}

function People.start()
	local joints: { [Instance]: { [string]: Motor6D } } = {}
	RunService.Stepped:Connect(function(now)
		local character = Players.LocalPlayer.Character
		local me = character and character.PrimaryPart
		if not me then
			return
		end
		for _, model in CollectionService:GetTagged("Survivor") do
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or (root.Position - me.Position).Magnitude > 70 then
				continue
			end
			local set = joints[model]
			if not set then
				set = {}
				for _, item in model:GetDescendants() do
					if item:IsA("Motor6D") then
						set[item.Name] = item
					end
				end
				joints[model] = set
				model.Destroying:Connect(function()
					joints[model] = nil
				end)
			end
			local seed = root.Position.X
			local breath = math.sin(now * 1.7 + seed) * 0.03
			local offset = root.CFrame:PointToObjectSpace(me.Position)
			local near = offset.Magnitude < 22
			local yaw = if near then math.clamp(math.atan2(-offset.X, -offset.Z), -1.1, 1.1) else math.sin(now * 0.4 + seed) * 0.5
			local scared = not model:GetAttribute("Home")
			local function pose(name: string, x: number, y: number, z: number)
				local joint = set[name]
				if joint then
					joint.Transform = joint.Transform:Lerp(CFrame.Angles(x, y, z), 0.12)
				end
			end
			pose("Neck", breath + (if scared then 0.12 else 0), yaw, 0)
			pose("Waist", breath * 0.6, yaw * 0.25, 0)
			if scared then -- hands half up, ready to run
				pose("RightShoulder", 0.9 + breath, 0, -0.15)
				pose("LeftShoulder", 0.9 - breath, 0, 0.15)
				pose("RightElbow", 1.5, 0, 0)
				pose("LeftElbow", 1.5, 0, 0)
			else
				pose("RightShoulder", 0.25 + breath, 0, 0.1)
				pose("LeftShoulder", 0.1 - breath, 0, -0.1)
				pose("RightElbow", 0.5, 0, 0)
				pose("LeftElbow", 0.25, 0, 0)
			end
		end
	end)
end

return People
