-- fights with the real client controllers: same path as a click or the Q key
local p=game.Players.LocalPlayer local C=p.PlayerScripts:WaitForChild("Client",5) or p.PlayerScripts:GetChildren()[1]
repeat task.wait(.2) until p.Character and p.PlayerGui:FindFirstChild("Hud") and p.PlayerGui.Hud.Enabled
local Weapon for _,d in p.PlayerScripts:GetDescendants() do if d.Name=="Weapon" and d:IsA("ModuleScript") then Weapon=require(d) end end
local hum=p.Character.Humanoid local root=hum.RootPart local hits=0
game.ReplicatedStorage.Remotes.Effect.OnClientEvent:Connect(function(k,d) if k=="flesh" then hits+=1 print("hit",d.lethal and "LETHAL" or "",d.heavy and "heavy" or "") elseif k=="weaponbreak" then print("weapon broke") elseif k=="shove" and d.hit then print("shove hit") end end)
local shoveAt=0
while hum.Health>0 do task.wait(.05) local z,zd=nil,9 for _,m in workspace.Zombies:GetChildren() do if m:GetAttribute("State")~="Dead" then local d=(m:GetPivot().Position-root.Position).Magnitude if d<zd then z,zd=m,d end end end
 if z then local o=z:GetPivot().Position root.CFrame=CFrame.lookAt(root.Position,Vector3.new(o.X,root.Position.Y,o.Z)) if os.clock()>shoveAt and zd<5 then shoveAt=os.clock()+3.5 Weapon.shove() else Weapon.setHeld(true) task.wait(.03) Weapon.setHeld(false) end end end
