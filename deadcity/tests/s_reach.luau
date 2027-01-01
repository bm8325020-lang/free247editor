-- every building: can an agent walk from the street to its rooms, and does any route cross a solid wall?
local PFS=game:GetService("PathfindingService") local CS=game:GetService("CollectionService") task.wait(3)
local outs={} for _,m in CS:GetTagged("ZombieSpawn") do if not m:GetAttribute("Indoor") then table.insert(outs,m.Position) end end
local total,okc,cross=0,0,0
for _,i in CS:GetTagged("Interior") do table.sort(outs,function(a,b) return (a-i.Position).Magnitude<(b-i.Position).Magnitude end)
 local good,n,s=0,0,"" for dx=-.3,.3,.3 do for dz=-.3,.3,.3 do local g=(i.CFrame*CFrame.new(i.Size.X*dx,-i.Size.Y/2+1.5,i.Size.Z*dz)).Position
  local rp=OverlapParams.new() local hits=workspace:GetPartBoundsInBox(CFrame.new(g+Vector3.new(0,2,0)),Vector3.new(3,3,3)) local free=true for _,h in hits do if h.CanCollide then free=false end end
  if free then n+=1 local done=false for k=1,2 do local p=PFS:CreatePath({AgentRadius=1.5,AgentHeight=5,AgentCanJump=false,WaypointSpacing=6,Costs={Door=6}}) p:ComputeAsync(outs[k],g) if p.Status==Enum.PathStatus.Success then done=true local w=p:GetWaypoints() for q=2,#w do local x=workspace:Raycast(w[q-1].Position+Vector3.new(0,2,0),w[q].Position-w[q-1].Position) if x and x.Instance.CanCollide and x.Instance.Name=="Wall" then cross+=1 end end break end end if done then good+=1 end end end end
 total+=n okc+=good print("R",i:GetFullName():sub(15),string.format("%.0f,%.0f",i.Position.X,i.Position.Z),good.."/"..n) end
print("rooms reachable",okc,"/",total,"wall crossings",cross)
