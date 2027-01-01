game.Lighting.ClockTime=22.5
local pl repeat task.wait(.2) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
task.wait(1.5) pl.Character:PivotTo(CFrame.new(-118,4,52)) task.wait(6)
local n=0 for _,m in workspace.Zombies:GetChildren() do if n<3 then n+=1 m:PivotTo(CFrame.new(-126+n*7,4.5,24-n*2)*CFrame.Angles(0,math.pi,0)) end end
task.wait(9) pl.Character.Humanoid.Health=0
