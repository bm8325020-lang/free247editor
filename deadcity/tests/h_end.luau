-- test only: the bot stays alive and kills what reaches it at the pace of a decent player (34 damage every 0.75 s)
workspace:GetAttributeChangedSignal("ServerReady"):Wait()
local S=game.ServerScriptService.Server.Services local Z=require(S.Zombies) local P=require(S.PlayerData)
local O=require(S.Objective) local V=require(S.Survivors)
task.spawn(function() while task.wait(4) do for _,pl in game.Players:GetPlayers() do local c=pl.Character if c and c.PrimaryPart then local s={} for _,b in Z.all() do if b.siege then s[#s+1]=string.format("%s%d/%s",b.kindName:sub(1,1),(b.root.Position-c.PrimaryPart.Position).Magnitude,b.state:sub(1,4)) end end if #s>0 then print("  wave",O.phase,table.concat(s," ")) end end end end end)
game.ReplicatedStorage.Remotes.Craft.OnServerEvent:Connect(function(pl,w) if w=="TestDie" then pl.Character.Humanoid.Health=0 elseif w=="TestParts" then for _,i in {"Battery","Antenna","Fuse","Machete"} do P.add(pl,i,1) end require(S.Combat).equip(pl,"Machete") elseif w=="Short" then local K=require(game.ReplicatedStorage.Shared.Config) K.Objective.SiegeDuration=12 elseif w=="Night" then game.Lighting.ClockTime=21 end end)
while task.wait(1.6) do for _,pl in game.Players:GetPlayers() do local c=pl.Character local h=c and c:FindFirstChild("Humanoid") if h and h.Health>0 then
 if pl:GetAttribute("TestDie") then pl:SetAttribute("TestDie",nil) h.Health=0 continue end
 if pl:GetAttribute("TestScrap") then P.addScrap(pl,pl:GetAttribute("TestScrap")) pl:SetAttribute("TestScrap",nil) end
 h.Health=h.MaxHealth local best,d=nil,9 for _,b in Z.all() do local q=(b.root.Position-c.PrimaryPart.Position).Magnitude if q<d then best,d=b,q end end if best then Z.damage(best,34,pl,Vector3.zAxis,5) end end end end
