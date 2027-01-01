-- a beginner on a phone: waits, taps ATACAR when told, faces the zombie, keeps hitting, then walks to the marker on foot
local p=game.Players.LocalPlayer local RS=game.ReplicatedStorage local PFS=game:GetService("PathfindingService")
repeat task.wait(.2) until p.Character and p.PlayerGui.Hud.Enabled
local st RS.Remotes.Objective.OnClientEvent:Connect(function(s) st=s end)
RS.Remotes.Notify.OnClientEvent:Connect(function(t) print("N note",t) end)
local t0=os.clock() local low=100
local function log(w) local c=p.Character print(string.format("N %.0fs %s scene=%s hp=%d low=%d kills=%s holding=%s scrap=%s pos=%d,%d",os.clock()-t0,w,tostring(p:GetAttribute("Scene")),c.Humanoid.Health,low,tostring(p:GetAttribute("Kills")),tostring(p:GetAttribute("Equipped")),tostring(p:GetAttribute("Scrap")),c.PrimaryPart.Position.X,c.PrimaryPart.Position.Z)) end
p.Character.Humanoid.HealthChanged:Connect(function(h) low=math.min(low,h) if h<=0 then log("DIED") end end)
p:GetAttributeChangedSignal("Scene"):Connect(function() log("scene") end)
local function near(r) local b,d=nil,r for _,z in workspace.Zombies:GetChildren() do if z:GetAttribute("State")~="Dead" and z.PrimaryPart then local q=(z.PrimaryPart.Position-p.Character.PrimaryPart.Position).Magnitude if q<d then b,d=z,q end end end return b,d end
local function hit() local z=near(9) local r=p.Character.PrimaryPart if z then local a=z.PrimaryPart.Position r.CFrame=CFrame.lookAt(r.Position,Vector3.new(a.X,r.Position.Y,a.Z)) end RS.Remotes.Melee:FireServer() end
task.wait(6) hit() log("first swing")
while p:GetAttribute("Scene")~="inside" and os.clock()-t0<45 do task.wait(.3) end
while (p:GetAttribute("Kills") or 0)<1 and os.clock()-t0<70 and p.Character.Humanoid.Health>0 do if near(8) then hit() end task.wait(.85) end
log("first kill") task.wait(6)
if p.Character.Humanoid.Health<60 then RS.Remotes.UseItem:FireServer("Bandage") task.wait(2.6) end
local h=p.Character.Humanoid
while p:GetAttribute("Stage")~="main" and os.clock()-t0<(_G.LIM or 100) and h.Health>0 do
 local from=p.Character.PrimaryPart.Position local camp=game:GetService("CollectionService"):GetTagged("Camp")[1].Position
 local path=PFS:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true,WaypointSpacing=8}) path:ComputeAsync(from,camp+Vector3.new(4,1,-26))
 if path.Status~=Enum.PathStatus.Success then log("no path "..path.Status.Name) task.wait(1) continue end
 for i,w in path:GetWaypoints() do if i>1 then if near(7) then for _=1,4 do if near(8) then hit() task.wait(.8) end end break end h:MoveTo(w.Position) local t=os.clock() while os.clock()-t<2 and (p.Character.PrimaryPart.Position-w.Position)*Vector3.new(1,0,1)~=Vector3.zero and ((p.Character.PrimaryPart.Position-w.Position)*Vector3.new(1,0,1)).Magnitude>2.5 do task.wait(.05) end if i%6==0 and h.Health<=0 then break end end end
end log("end stage="..tostring(p:GetAttribute("Stage")))
