local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer
local R=RS.Remotes
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.5) end
local function take(name) for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.3) q:InputHoldEnd() task.wait(.3) return true end end print("no pickup",name) end
take("Pistol") take("PistolAmmo") take("Shotgun") take("Shells")
R.Equip:FireServer("Shotgun") task.wait(.4) R.Reload:FireServer() task.wait(4) R.Equip:FireServer("Pistol") task.wait(.4) R.Reload:FireServer() task.wait(2)
print("mag",p:GetAttribute("Mag"))
go(Vector3.new(0,4.3,-90)) task.wait(5)
local head=p.Character.Head
for _,w in {"Shotgun","Pistol"} do
 R.Equip:FireServer(w) task.wait(.5)
 local z for _,m in workspace.Zombies:GetChildren() do local q=m:GetPivot().Position if m:FindFirstChild("Head") and m:GetAttribute("State")~="Dead" and (math.abs(q.X)<25 or math.abs(q.Z)<22 or math.abs(q.Z+230)<18) then z=m break end end
 print("target",z and z:GetAttribute("Kind"))
 if z then
  local spot=z.HumanoidRootPart.CFrame*CFrame.new(0,0,14) go(Vector3.new(spot.X,4.3,spot.Z))
  for i=1,7 do if z.Humanoid.Health<=0 then break end local h0=z.Humanoid.Health local t=z.Head.Position local pel={} for k=1,(w=="Shotgun" and 8 or 1) do pel[k]={point=t,part=(k%2==1) and z.Head or z.UpperTorso} end R.Fire:FireServer(t-head.Position,pel) task.wait(.5) print("G",w,"hp",h0,"->",z.Humanoid.Health,"mag",p:GetAttribute("Mag"),z:GetAttribute("State")) task.wait(.5) end
  task.wait(1) print("dead state",z:GetAttribute("State"),"kills",p:GetAttribute("Kills"))
 end
end
-- spam test: 30 shots in one frame must not exceed the fire rate
local before=p:GetAttribute("Mag") for i=1,30 do R.Fire:FireServer(Vector3.zAxis,{{point=head.Position+Vector3.zAxis*20}}) end task.wait(.5) print("rate limit mag",before,"->",p:GetAttribute("Mag"))
print("threat",p:GetAttribute("Threat"),"hp",p.Character.Humanoid.Health) print("END")
