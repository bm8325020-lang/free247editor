-- every door: can an agent route from one side to the other?
local PFS=game:GetService("PathfindingService") local CS=game:GetService("CollectionService")
task.wait(4)
local function try(r,cost,a,b) local p=PFS:CreatePath({AgentRadius=r,AgentHeight=5,AgentCanJump=false,WaypointSpacing=6,Costs=cost and {Door=6} or nil}) local t=os.clock() p:ComputeAsync(a,b) return p.Status.Name,#p:GetWaypoints(),(os.clock()-t)*1000 end
local ok,bad=0,0 local all=0
for _,d in CS:GetTagged("Door") do
 local panel=d.Panel all+=1 if all%3==0 or d:IsDescendantOf(workspace.Map.House1) then
 local n=(panel.CFrame.LookVector*Vector3.new(1,0,1)).Unit if panel.Size.X<1 then n=(panel.CFrame.RightVector*Vector3.new(1,0,1)).Unit end
 local a,b=panel.Position+n*6-Vector3.new(0,1,0),panel.Position-n*6-Vector3.new(0,1,0)
 local s="" local best for _,r in {2,1.5,1} do local st,w,ms=try(r,true,a,b) s..=string.format(" r%.1f:%s/%d/%.0fms",r,st,w,ms) best=best or st end
 if best=="Success" then ok+=1 else bad+=1 print(d:GetFullName():sub(15),panel.Position,tostring(d:GetAttribute("Open")),s) end end
end
print("doors ok",ok,"bad",bad,"of",all)
print("road",try(2,true,Vector3.new(0,1,0),Vector3.new(200,1,-230)))
print("END")
