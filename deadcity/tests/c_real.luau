-- siege with real health: average player with a pipe, a pistol, 24 rounds and 3 bandages; keeps moving, misses 4 shots in 10
local p=game.Players.LocalPlayer repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled
local R=game.ReplicatedStorage.Remotes local V=Vector3.new local r=game:GetService("CollectionService"):GetTagged("Radio")[1] local st R.Objective.OnClientEvent:Connect(function(s) st=s end)
local function use(q) q:InputHoldBegin() task.wait(q.HoldDuration+.3) q:InputHoldEnd() task.wait(.8) end
p.Character:PivotTo(CFrame.new(-334,4,386)) task.wait(2) R.Craft:FireServer("Kit") task.wait(1) R.Equip:FireServer("Pistol") task.wait(.5) R.Reload:FireServer() task.wait(2)
p.Character:PivotTo(CFrame.new(r.Position+V(0,1,4))) task.wait(1) use(r.ProximityPrompt) use(r.ProximityPrompt) local center=r.Position+V(18,0,34) p.Character:PivotTo(CFrame.new(center.X,4,center.Z))
local t0=os.clock() local h=p.Character.Humanoid local m=p.Character.PrimaryPart local head=p.Character.Head local hits,last=0,h.Health local lastShot,lastSwing,healUntil,heals=0,0,0,0 local eq="Pistol"
h.HealthChanged:Connect(function(x) if x<last-3 then hits+=last-x end last=x end)
local prm=RaycastParams.new() prm.FilterDescendantsInstances={p.Character,workspace.Zombies}
local function want(w) if eq~=w then eq=w R.Equip:FireServer(w) end end
while h.Health>0 and os.clock()-t0<99 do task.wait(.12) if os.clock()-(LG or 0)>12 then LG=os.clock() print(string.format("R %.0fs hp %d bandages %d kills %s zombies %d mag %s",LG-t0,h.Health,heals,tostring(p:GetAttribute("Kills")),#workspace.Zombies:GetChildren(),tostring(p:GetAttribute("Mag")))) end local now=os.clock() local zs,b,d={},nil,999
 for _,z in workspace.Zombies:GetChildren() do if z:GetAttribute("State")~="Dead" and z.PrimaryPart then local o=z.PrimaryPart.Position zs[#zs+1]=o local k=(o-m.Position).Magnitude if k<d then b,d=z,k end end end
 local best,score=nil,-1e9 for i=0,11 do local dir=V(math.cos(i*math.pi/6),0,math.sin(i*math.pi/6)) local to=m.Position+dir*9 local s=0 for _,o in zs do s-=260/math.max(4,(o-to).Magnitude)^1.3 end if workspace:Raycast(m.Position,dir*9,prm) then s-=60 end s-=math.max(0,(to-center).Magnitude-34)*3 if s>score then best,score=dir,s end end
 if d<22 or now<healUntil then h:MoveTo(m.Position+best*9) else h:MoveTo(m.Position) end
 if now>healUntil then
  if h.Health<55 and d>11 and heals<3 then heals+=1 R.UseItem:FireServer("Bandage") healUntil=now+2.4
  elseif b and d<6.5 then want("Pipe") if now-lastSwing>.85 then lastSwing=now local a=b.PrimaryPart.Position m.CFrame=CFrame.lookAt(m.Position,V(a.X,m.Position.Y,a.Z)) R.Melee:FireServer() end
  elseif b and d<45 and (p:GetAttribute("Ammo") or 99)>=0 then want("Pistol") if now-lastShot>.7 then lastShot=now if math.random()<.6 then local t=b.UpperTorso.Position R.Fire:FireServer(t-head.Position,{{point=t,part=b.UpperTorso}}) else R.Fire:FireServer(V(0,1,0),{{point=head.Position+V(0,20,0)}}) end if (p:GetAttribute("Mag") or 1)==0 then R.Reload:FireServer() end end end end
end
print(string.format("R end %.0fs hp %d phase %s kills %s damage taken %d bandages %d mag %s",os.clock()-t0,h.Health,st and tostring(st.title) or "-",tostring(p:GetAttribute("Kills")),hits,heals,tostring(p:GetAttribute("Mag"))))
