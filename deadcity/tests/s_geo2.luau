task.wait(3) local CS=game:GetService("CollectionService") local R=CS:GetTagged("Radio")[1].Position
local PFS=game:GetService("PathfindingService")
HIT={} local function try(a,b,r,costs) local p=PFS:CreatePath({AgentRadius=r,AgentHeight=5,AgentCanJump=false,WaypointSpacing=6,Costs=costs}) p:ComputeAsync(R+a,R+b) local L,c=0,0 local w=p:GetWaypoints() for i=2,#w do L+=(w[i].Position-w[i-1].Position).Magnitude local x=workspace:Raycast(w[i-1].Position+Vector3.new(0,2,0),w[i].Position-w[i-1].Position) if x and x.Instance.CanCollide and x.Instance.Name~="Panel" then c+=1 HIT[x.Instance.Name.." "..tostring(x.Instance.Size).." "..x.Instance:GetFullName():sub(15,60)]=(HIT[x.Instance.Name.." "..tostring(x.Instance.Size).." "..x.Instance:GetFullName():sub(15,60)] or 0)+1 end end return string.format("%s L%.0f cross%d",p.Status.Name:sub(1,4),L,c) end
for _,r in {1,1.5,2,2.5,3} do print("radius",r,"z12",try(Vector3.new(-18,-2,12),Vector3.new(-6,-1,12),r,{Door=6}),"| z0",try(Vector3.new(-18,-2,0),Vector3.new(-6,-1,0),r,{Door=6}),"| nocost",try(Vector3.new(-18,-2,12),Vector3.new(-6,-1,12),r,nil)) end
for z=-3,19,2 do print("z",z,try(Vector3.new(-18,-2,z),Vector3.new(-6,-1,z),1.5,{Door=6})) end
-- all over the map: do routes between random indoor/outdoor markers cross solid walls?
local pts=CS:GetTagged("ZombieSpawn") local rng=Random.new(4) local bad,n,ex=0,0,{} print("spawns",#pts)
if #pts>0 then for i=1,500 do local a=pts[rng:NextInteger(1,#pts)].Position local b=pts[rng:NextInteger(1,#pts)].Position if (a-b).Magnitude<160 and (a-b).Magnitude>10 then local s=try(a-R,b-R,1.5,{Door=6}) n+=1 if s:find("Succ") and not s:find("cross0") then bad+=1 table.insert(ex,tostring(a).." -> "..tostring(b).." "..s) end end end end
print("routes",n,"crossing",bad) for i=1,math.min(6,#ex) do print(ex[i]) end

for k,v in HIT do print("HIT",v,k) end