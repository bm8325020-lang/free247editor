-- test only: fair kit for the siege, nothing else. The bot can die.
workspace:GetAttributeChangedSignal("ServerReady"):Wait() local S=game.ServerScriptService.Server.Services local P=require(S.PlayerData) local D=require(S.Doors)
game.ReplicatedStorage.Remotes.Craft.OnServerEvent:Connect(function(pl,w) if w=="Kit" then for i,n in {Battery=1,Antenna=1,Fuse=1,Pipe=1,Pistol=1,PistolAmmo=24,Bandage=3} do P.add(pl,i,n) end end end)
