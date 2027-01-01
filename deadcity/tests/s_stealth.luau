-- time to be noticed: standing vs crouching behind/in front, for a walker; and noise radius for Listener
local pl repeat task.wait(.2) pl=game.Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local PFS=game:GetService("PathfindingService") local CS=game:GetService("CollectionService")
-- upper floors reachable?
for _,i in CS:GetTagged("Interior") do if i.Size.Y>20 and i.Parent.Name:find("House") then
 local top,base for _,z in CS:GetTagged("ZombieSpawn") do local o=i.CFrame:PointToObjectSpace(z.Position) if math.abs(o.X)<i.Size.X/2 and math.abs(o.Z)<i.Size.Z/2 then if z.Position.Y>9 then top=z.Position else base=z.Position end end end
 if top then local p=PFS:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=false,Costs={Door=6}}) p:ComputeAsync(Vector3.new(i.Position.X,1,i.Position.Z+(i.Position.Z%230<115 and 34 or -34)),top) print("upstairs",i.Parent.Name,p.Status.Name,top) end end end
local function trial(kind,stance,dist)
 local z for _,m in workspace.Zombies:GetChildren() do if m:GetAttribute("Kind")==kind and m:GetAttribute("State")=="Wander" then z=m break end end if not z then return print("no",kind) end
 local f=z.HumanoidRootPart.CFrame*CFrame.new(0,0,-dist) pl.Character:PivotTo(CFrame.new(f.Position)) local t=0 repeat task.wait(.1) t+=.1 until z:GetAttribute("State")=="Chase" or t>7 print(kind,stance,dist,"noticed after",z:GetAttribute("State")=="Chase" and string.format("%.1f",t) or "never(7s)","d",math.floor((z:GetPivot().Position-pl.Character:GetPivot().Position).Magnitude)) pl.Character:PivotTo(CFrame.new(0,4,40)) task.wait(1) end
pl.Character.Humanoid.MaxHealth=9999 pl.Character.Humanoid.Health=9999 pl.Character:PivotTo(CFrame.new(0,4,20)) task.wait(13)
print("casting",(function() local n=0 for _,d in workspace.Map:GetDescendants() do if d:IsA("BasePart") and d.CastShadow then n+=1 end end return n end)())
for i=1,3 do trial("Listener",pl:GetAttribute("Stance"),12) trial("Walker",pl:GetAttribute("Stance"),35) end
