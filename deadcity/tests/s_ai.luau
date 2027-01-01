local Players=game:GetService("Players")
local pl repeat task.wait(.2) pl=Players:GetPlayers()[1] until pl and pl.Character and pl.Character:FindFirstChild("HumanoidRootPart")
local root,hum=pl.Character.HumanoidRootPart,pl.Character.Humanoid
local spawnMin,seen=1e9,0
workspace.Zombies.ChildAdded:Connect(function(m) local r=m:WaitForChild("HumanoidRootPart",1) if r then spawnMin=math.min(spawnMin,(r.Position-root.Position).Magnitude) end end)
task.wait(1) pl.Character:PivotTo(CFrame.new(0,4,20)) task.wait(9)
local function list() return workspace.Zombies:GetChildren() end
local c={} for _,m in list() do local k=m:GetAttribute("Kind").."/"..tostring(m:GetAttribute("State")) c[k]=(c[k] or 0)+1 end
local s="" for k,v in c do s..=k.."="..v.." " end
print("T1 zombies",#list(),"minSpawnDist",math.floor(spawnMin),s)
local p0={} for _,m in list() do p0[m]=m:GetPivot().Position end
task.wait(4)
local moved,under=0,0 for m,p in p0 do if m.Parent then if (m:GetPivot().Position-p).Magnitude>1.5 then moved+=1 end if m:GetPivot().Position.Y<0 then under+=1 end end end
print("T2 patrol moved",moved,"of",#list(),"under ground",under)
local target for _,m in list() do local k,s=m:GetAttribute("Kind"),m:GetAttribute("State") if k=="Walker" and s~="Dormant" and (math.abs(m:GetPivot().Position.X)<30 or math.abs(m:GetPivot().Position.Z)<28) then target=m break end end
for _=1,40 do if target then break end task.wait(.3) for _,m in list() do local h=m:FindFirstChild("HumanoidRootPart") if h and m:GetAttribute("Kind")=="Walker" and m:GetAttribute("State")~="Dormant" and not workspace:Spherecast(h.Position+h.CFrame.LookVector*4,1.5,h.CFrame.LookVector*26) then target=m break end end end print("T target",target and target:GetPivot().Position)
if target then
 local cf=target.HumanoidRootPart.CFrame*CFrame.new(0,0,-26)
 pl.Character:PivotTo(CFrame.new(cf.Position.X,4,cf.Position.Z))
 local t0=os.clock() local st
 local hp=hum.Health
 repeat task.wait(.05) local s=target:GetAttribute("State") if s~=st then st=s print("T3 state",s,string.format("%.1fs d=%.0f",os.clock()-t0,(target:GetPivot().Position-root.Position).Magnitude)) end until hum.Health<hp or os.clock()-t0>12
 print("T4 hp",hum.Health,"after",string.format("%.1f",os.clock()-t0))
 -- flee far: should lose interest
 local away=target:GetPivot().Position pl.Character:PivotTo(CFrame.new(0,4,-420)) t0=os.clock()
 repeat task.wait(.1) local s=target.Parent and target:GetAttribute("State") or "gone" if s~=st then st=s print("T5 state",s,string.format("%.1fs",os.clock()-t0)) end until s=="Wander" or s=="gone" or os.clock()-t0>14
end
print("T end zombies",#list())
