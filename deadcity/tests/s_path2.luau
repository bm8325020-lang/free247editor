local PFS=game:GetService("PathfindingService") local CS=game:GetService("CollectionService") task.wait(4)
local function try(a,b) local p=PFS:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=false,WaypointSpacing=6,Costs={Door=6}}) p:ComputeAsync(a,b) return p.Status.Name,p:GetWaypoints() end
local a=Vector3.new(-410,3,-112)
for _,b in {Vector3.new(-396,4.5,-147),Vector3.new(-400,4,-150),Vector3.new(-405,4,-140),Vector3.new(-395,4,-138),Vector3.new(-410,4,-160)} do
 local h=workspace:Raycast(b+Vector3.new(0,2,0),Vector3.new(0,-10,0)) local s,w=try(a,b) print(b,"floor",h and h.Instance.Name,h and h.Position.Y,s,#w) if s=="Success" then local l="" for _,q in w do l..=string.format("(%.0f,%.1f,%.0f)",q.Position.X,q.Position.Y,q.Position.Z) end print(l) end end
-- all interiors: route from nearest street to each loot container front
local ok,bad=0,{} local n=0
for _,c in CS:GetTagged("ZombieSpawn") do if c:IsA("BasePart") then n+=1 if c.Position.Y<8 and n%5==0 then local s=try(Vector3.new(0,1,0),c.Position) if s=="Success" then ok+=1 else table.insert(bad,tostring(c.Position)) end end end end
print("spawn reachable",ok,"bad",#bad,table.concat(bad," | ")) print("END")
