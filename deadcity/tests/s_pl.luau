local P=game.Players local p repeat task.wait(.2) p=P:GetPlayers()[1] until p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") task.wait(1)
task.spawn(function() while true do for _,z in workspace.Zombies:GetChildren() do if z.PrimaryPart then z.PrimaryPart.Anchored=true z:PivotTo(CFrame.new(-150,4,300)) end end task.wait(.3) end end)
p.Character:PivotTo(CFrame.new(-345,5,4)) workspace:SetAttribute("Film",true)
task.wait(20) p.Character.Humanoid.Health=14
