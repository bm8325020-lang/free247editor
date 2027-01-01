local p=game.Players.LocalPlayer task.wait(1) game.ReplicatedStorage.Remotes.Spawn:FireServer() task.wait(4) print(p.Name,"char",p.Character~=nil) 
