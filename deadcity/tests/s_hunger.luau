local pl repeat task.wait(.2) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
for i=1,9 do task.wait(3) print("H",math.floor(pl:GetAttribute("Hunger")),math.floor(pl:GetAttribute("Thirst")),"hp",math.floor(pl.Character.Humanoid.Health)) end
pl.Character.Humanoid.Health=0 task.wait(1) for _,m in workspace.Dynamic:GetChildren() do if (m:GetPivot().Position-pl.Character:GetPivot().Position).Magnitude<12 then print("near corpse",m.Name) end end print("END")
