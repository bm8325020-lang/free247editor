repeat task.wait(.1) until workspace:GetAttribute("Film") local p=game.Players.LocalPlayer p.PlayerGui.Hud.Enabled=false
game:GetService("RunService"):BindToRenderStep("film",3000,function() local r=p.Character and p.Character:FindFirstChild("HumanoidRootPart") if not r then return end local o=r.CFrame:VectorToWorldSpace(Vector3.new(6,1,-5.5)) workspace.CurrentCamera.CFrame=CFrame.lookAt(r.Position+o,r.Position-Vector3.new(0,.3,0)) workspace.CurrentCamera.FieldOfView=50 game.Lighting.ExposureCompensation=.5 end)
task.wait(12.5) game.ReplicatedStorage.Remotes.UseItem:FireServer("Bandage")
