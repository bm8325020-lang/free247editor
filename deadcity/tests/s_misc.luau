local pl repeat task.wait(.2) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
task.wait(16) pl:SetAttribute("Hunger",0) pl:SetAttribute("Thirst",0) local h=pl.Character.Humanoid task.wait(5) print("S starving hp",h.Health,"hunger attr",pl:GetAttribute("Hunger")) h.Health=0
