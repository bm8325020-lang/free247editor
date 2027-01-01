local pl repeat task.wait(.1) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local hum=pl.Character.Humanoid hum.HealthChanged:Connect(function(h) if h<100 then hum.Health=100 end end) task.wait(1)
pcall(function() require(game.ServerScriptService:FindFirstChild("Zombies",true)).clear() end)
local function at(p,l,c) game.Lighting.ClockTime=c pl.Character:PivotTo(CFrame.lookAt(p,l)) end
for _,s in {{Vector3.new(-328,4,22),Vector3.new(-310,4,-6),16.6},{Vector3.new(-328,4,22),Vector3.new(-310,4,-6),18.2},{Vector3.new(-328,4,22),Vector3.new(-310,4,-6),21}} do at(table.unpack(s)) task.wait(7) end
