-- stage: the real models without a brain, driven by attributes, in rows on the street
local P=game.Players local p repeat task.wait(.2) p=P:GetPlayers()[1] until p and p.Character
local M=require(game.StarterPlayer.StarterPlayerScripts:FindFirstChild("Motion",true))
local src repeat task.wait(.2) src=workspace.Zombies:GetChildren()[1] until src
p.Character.Humanoid.MaxHealth=1e6 p.Character.Humanoid.Health=1e6
task.spawn(function() while true do for _,q in workspace.Zombies:GetChildren() do if q.PrimaryPart then q.PrimaryPart.Anchored=true q:PivotTo(CFrame.new(-150,4,300)) end end task.wait(1) end end)
local function seed(kind,key,val) for i=1,4000 do local s=i*.37 if M.style(kind,s)[key]==val then return s end end error(val) end
local out=Instance.new("Folder") out.Name="Stage" out.Parent=workspace
local g=workspace:Raycast(Vector3.new(-340,20,0),Vector3.new(0,-40,0)).Position.Y
local function actor(kind,name,sd,state,x,z) local m=game.ServerStorage.Zombies[kind][name]:Clone() m.Name="Actor" m:SetAttribute("Kind",kind) m:SetAttribute("Seed",sd) m:SetAttribute("State",state)
 m:PivotTo(CFrame.new(x,g+m.Humanoid.HipHeight+m.PrimaryPart.Size.Y/2+.05,z)*CFrame.Angles(0,math.pi,0)) m:AddTag("Zombie") m.Parent=out pcall(function() m.PrimaryPart:SetNetworkOwner(nil) end) return m end
local R,AT,i={}, {},0
-- A: portrait row (z 6)
for _,e in {{"Walker","Neighbor"},{"Walker","Mechanic"},{"Walker","Executive"},{"Walker","Clerk"},{"Walker","RoadWorker"},{"Walker","Cook"},{"Walker","Officer"},{"Walker","Farmer"},{"Runner","Jogger"},{"Runner","Courier"},{"Runner","Student"},{"Listener","Patient"},{"Brute","Butcher"},{"Brute","Riot"}} do i+=1
 actor(e[1],e[2],seed(e[1],"rest","stand"),"Wander",-362+((i-1)%7)*3.4,if i>7 then 12 else 6) end
i=0 for _,e in {{"Neighbor","limpR"},{"Officer","dragL"},{"Cook","lurch"},{"Farmer","hunch"},{"Clerk","deadArm"},{"Mechanic","stiff"}} do i+=1 local z=actor("Walker",e[1],seed("Walker","gait",e[2]),"Wander",-337+i*4,-12) z.Humanoid.WalkSpeed=5 R[#R+1]=z end
i=0 for _,e in {{"Jogger","flail"},{"Courier","sprint"},{"Student","hunch"}} do i+=1 local z=actor("Runner",e[1],seed("Runner","gait",e[2]),"Chase",-312+i*4.5,-14) z.Humanoid.WalkSpeed=17 R[#R+1]=z end
local z=actor("Brute","Butcher",1,"Chase",-292,-14) z.Humanoid.WalkSpeed=9 R[#R+1]=z
i=0 for _,e in {{"Executive","kneel"},{"RoadWorker","slump"},{"Farmer","bow"}} do i+=1 actor("Walker",e[1],seed("Walker","rest",e[2]),"Dormant",-337+i*4,7) end
for n=1,4 do AT[n]=actor("Walker",({"Neighbor","Cook","Officer","Mechanic"})[n],n*.1+20,"Attack",-322+n*4,7) AT[n]:SetAttribute("AttackId",0) end
workspace:SetAttribute("Stage",true)
task.spawn(function() while true do for _,a in AT do a:SetAttribute("AttackId",a:GetAttribute("AttackId")+5) end task.wait(.95) end end)
while true do for _,z in R do local q=z.PrimaryPart.Position if q.Z>2 then z:PivotTo(z:GetPivot()-Vector3.new(0,0,q.Z+14)) end z.Humanoid:Move(Vector3.new(0,0,1)) end task.wait(.1) end
