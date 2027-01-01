-- plays the finale with loot picked up in the world. MODE: hold (inside the room) | kite (circles in the yard)
local MODE="@MODE@"
local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer local R=RS.Remotes local CS=game:GetService("CollectionService")
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
local ph,left R.Objective.OnClientEvent:Connect(function(s) if s.phase~=ph then ph=s.phase print("PHASE",ph) end left=s.timeLeft end)
R.Victory.OnClientEvent:Connect(function() print("VICTORY") end)
local hum=p.Character.Humanoid local minhp=100 local died=false hum.HealthChanged:Connect(function(h) minhp=math.min(minhp,h) end)
hum.Died:Connect(function() died=true print("DIED in",ph,"timeLeft",left,"kills",p:GetAttribute("Kills")) end)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.45) end
local function take(name,n) local got=0 for _,m in workspace.Dynamic:GetChildren() do if got<n and m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) if q then go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.25) q:InputHoldEnd() task.wait(.2) got+=1 end end end return name..got.." " end
print("loot",take("Pistol",1),take("PistolAmmo",4),take("Shotgun",1),take("Shells",3),take("Machete",1),take("Medkit",1),take("Bandage",2),take("Battery",1),take("Antenna",1),take("Fuse",1))
for _,w in {"Shotgun","Pistol"} do R.Equip:FireServer(w) task.wait(.4) R.Reload:FireServer() task.wait(w=="Shotgun" and 4 or 2) end
local r=CS:GetTagged("Radio")[1] go(r.Position+Vector3.new(0,1,4)) local q=r:FindFirstChildWhichIsA("ProximityPrompt",true) q:InputHoldBegin() task.wait(1.4) q:InputHoldEnd() task.wait(1) if MODE=="kite" then go(r.Position+Vector3.new(0,0,38)) end
local home=r.Position local cur="Pistol" local empty={} local nextHeal=0 local ang=0 local lastRep=os.clock() local rng=Random.new()
local rp=RaycastParams.new() rp.FilterDescendantsInstances={workspace.Map} rp.FilterType=Enum.RaycastFilterType.Include
local function equip(w) if cur~=w then cur=w R.Equip:FireServer(w) task.wait(.35) end end
while ph=="siege" and not died do
 local me=p.Character.HumanoidRootPart local z,zd=nil,90
 for _,m in workspace.Zombies:GetChildren() do local hd=m:FindFirstChild("Head") if hd and m:GetAttribute("State")~="Dead" and m.Humanoid.Health>0 then local d=(hd.Position-me.Position).Magnitude if d<zd and not workspace:Raycast(p.Character.Head.Position,hd.Position-p.Character.Head.Position,rp) then z,zd=m,d end end end
 if MODE=="kite" then -- back away from whoever is close, drift around the yard otherwise
  local push,n=Vector3.zero,0 for _,m in workspace.Zombies:GetChildren() do if m:GetAttribute("State")~="Dead" then local d=me.Position-m:GetPivot().Position d=Vector3.new(d.X,0,d.Z) if d.Magnitude<20 and d.Magnitude>.1 then push+=d.Unit*(20-d.Magnitude) n+=1 end end end
  local c=Vector3.new(me.Position.X-home.X,0,me.Position.Z-home.Z) local dir=if n>0 then push.Unit else Vector3.new(-c.Z,0,c.X).Unit if c.Magnitude>52 then dir=(dir-c.Unit*1.2).Unit elseif c.Magnitude<28 then dir=(dir+c.Unit*1.2).Unit end
  hum.WalkSpeed=if n>0 then 17 else 11 hum:MoveTo(me.Position+dir*14) end
 if hum.Health<45 and os.clock()>nextHeal then nextHeal=os.clock()+6 R.UseItem:FireServer("Medkit") R.UseItem:FireServer("Bandage") end
 if z then
  local w=if zd<20 and not empty.Shotgun then "Shotgun" elseif not empty.Pistol then "Pistol" elseif not empty.Shotgun then "Shotgun" else "Machete" equip(w)
  me.CFrame=CFrame.lookAt(me.Position,Vector3.new(z.Head.Position.X,me.Position.Y,z.Head.Position.Z))
  if w=="Machete" then if zd<7 then R.Melee:FireServer() end task.wait(.8)
  else
   local mag=p:GetAttribute("Mag") or 0
   if mag<=0 then R.Reload:FireServer() task.wait(w=="Shotgun" and 1.8 or 1.8) if (p:GetAttribute("Mag") or 0)<=0 then empty[w]=true print("out of",w,"left",left) end
   else local o=p.Character.Head.Position local pel={} for k=1,(w=="Shotgun" and 8 or 1) do local part=rng:NextNumber()<.25 and z.Head or z.UpperTorso local hit=rng:NextNumber()<(w=="Shotgun" and .7 or .75) pel[k]={point=part.Position+(hit and Vector3.zero or Vector3.new(0,3,0)),part=hit and part or nil} end
    R.Fire:FireServer((z.UpperTorso.Position-o).Unit,pel) task.wait(w=="Shotgun" and 1.05 or .42) end
  end
 else if (p:GetAttribute("Mag") or 9)<3 then R.Reload:FireServer() end task.wait(.15) end
 if os.clock()-lastRep>12 then lastRep=os.clock() print("t",left,"hp",math.floor(hum.Health),"kills",p:GetAttribute("Kills"),"near",zd and math.floor(zd),cur,p:GetAttribute("Mag")) end
end
print("RESULT",MODE,died and "DIED" or "SURVIVED","minhp",math.floor(minhp),"hp",math.floor(hum.Health),"kills",p:GetAttribute("Kills")) print("END")
