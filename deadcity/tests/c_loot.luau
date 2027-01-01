-- loot, equip, melee, gun, reload, use, craft, drop
local RS=game:GetService("ReplicatedStorage") local p=game.Players.LocalPlayer
local R=RS.Remotes local CS=game:GetService("CollectionService")
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled task.wait(1)
local inv R.Inventory.OnClientEvent:Connect(function(i) inv=i end)
R.Notify.OnClientEvent:Connect(function(t,k) print("  notify",t,k) end)
local function items() local s="" for _,x in (inv and inv.slots or {}) do s..=x.id.."x"..x.n.." " end return s end
local function go(v) p.Character:PivotTo(CFrame.new(v)) task.wait(.5) end
local function take(name) for _,m in workspace.Dynamic:GetChildren() do if m.Name==name then local q=m:FindFirstChildWhichIsA("ProximityPrompt",true) go(m:GetPivot().Position+Vector3.new(0,3,2)) q:InputHoldBegin() task.wait(.3) q:InputHoldEnd() task.wait(.4) return true end end print("no pickup",name) end
take("Pipe") print("L1",items())
local cont for _,c in CS:GetTagged("Container") do if c:GetAttribute("Label")=="Geladeira" then cont=c break end end
go(cont:GetAttribute("PromptAt")+Vector3.new(0,1,0)) local q=cont:FindFirstChildWhichIsA("ProximityPrompt",true) print("L2 prompt",q.Enabled,q.ActionText) q:InputHoldBegin() task.wait(1.7) q:InputHoldEnd() task.wait(.4) print("L2",items(),"enabled after",q.Enabled)
R.Equip:FireServer("Pipe") task.wait(.4) print("L3 equipped",p:GetAttribute("Equipped"),p.Character:FindFirstChild("HeldWeapon"))
R.Equip:FireServer("Shotgun") task.wait(.3) print("L4 cheat equip blocked",p:GetAttribute("Equipped"))
take("Pistol") take("PistolAmmo") R.Equip:FireServer("Pistol") task.wait(.4) R.Reload:FireServer() task.wait(2) print("L5 mag",p:GetAttribute("Mag"),"reserve",p:GetAttribute("Reserve"),items())
take("Shotgun") take("Shells") R.Equip:FireServer("Shotgun") task.wait(.4) R.Reload:FireServer() task.wait(4.2) print("L6 mag",p:GetAttribute("Mag"),"reserve",p:GetAttribute("Reserve"))
-- find a zombie and shoot it using the real weapon path (mouse held is covered elsewhere)
go(Vector3.new(0,4,20)) task.wait(4)
local head=p.Character.Head
for _,w in {"Shotgun","Pistol"} do
 R.Equip:FireServer(w) task.wait(.5)
 local z for _,m in workspace.Zombies:GetChildren() do if m:FindFirstChild("Head") and m:GetAttribute("State")~="Dead" and (math.abs(m:GetPivot().Position.X)<28 or math.abs(m:GetPivot().Position.Z)<25) then z=m break end end
 if z then
  local spot=z.HumanoidRootPart.CFrame*CFrame.new(0,0,14) go(Vector3.new(spot.X,4.3,spot.Z))
  local h0=z.Humanoid.Health
  for i=1,5 do if z.Humanoid.Health<=0 then break end local t=z.UpperTorso.Position local pel={} for k=1,(w=="Shotgun" and 8 or 1) do pel[k]={point=t,part=z.UpperTorso} end R.Fire:FireServer(t-head.Position,pel) task.wait(1) print("G",w,z:GetAttribute("Kind"),"hp",h0,"->",z.Humanoid.Health,"mag",p:GetAttribute("Mag")) end
 end
end
R.Equip:FireServer("Pipe") task.wait(.4)
local z local best=1e9 for _,m in workspace.Zombies:GetChildren() do local d=m:FindFirstChild("Head") and m:GetAttribute("State")~="Dead" and (m:GetPivot().Position-p.Character:GetPivot().Position).Magnitude if d and d<best and m:GetAttribute("Kind")=="Walker" then z,best=m,d end end
if z then for i=1,6 do if z.Humanoid.Health<=0 then break end local b=z:GetPivot().Position p.Character:PivotTo(CFrame.lookAt(b+Vector3.new(0,0,3.5),b)) task.wait(.25) local h0=z.Humanoid.Health R.Melee:FireServer() task.wait(.8) print("M hp",h0,"->",z.Humanoid.Health,"stamina",p:GetAttribute("Stamina")) end end
print("K kills",p:GetAttribute("Kills"),"hp",p.Character.Humanoid.Health)
R.UseItem:FireServer("Water") task.wait(2) print("U thirst",p:GetAttribute("Thirst"),items())
R.DropItem:FireServer(1) task.wait(.5) print("D",items())
print("END")
